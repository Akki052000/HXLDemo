/**
 * MCP tool: Get Deal Health (read-only).
 *
 * Builds the Deal Scorecard for one opportunity:
 *   - a 0 to 100 health score from simple, explainable deal desk rules,
 *   - business statistics (weighted value, pipeline share, buying committee),
 *   - the top three things to work on, with the points each one wins back,
 *   - recent calls, emails, meetings and Slack-logged risks from Salesforce,
 *   - optional Slack highlights that Slackbot reads from the deal channel,
 *   - one main action that fits the deal right now.
 * Runs as the signed-in user: reads use USER_MODE and nothing is written.
 */
global with sharing class DealHealthAction {

    @TestVisible static final Integer HEALTHY_MIN = 75;
    @TestVisible static final Integer AT_RISK_MIN = 50;

    static final Integer PENALTY_CLOSE_DATE_PASSED = 40;
    static final Integer PENALTY_CLOSING_SOON_EARLY_STAGE = 20;
    static final Integer PENALTY_PER_OVERDUE_TASK = 15;
    static final Integer MAX_OVERDUE_PENALTY = 30;
    static final Integer PENALTY_PER_URGENT_TASK = 10;
    static final Integer MAX_URGENT_PENALTY = 20;
    static final Integer PENALTY_COMPETITOR = 20;
    static final Integer PENALTY_DISCOUNT_PENDING = 10;
    static final Integer PENALTY_NO_RECENT_ACTIVITY = 10;

    static final Integer CLOSING_SOON_DAYS = 14;
    static final Integer URGENT_TASK_DAYS = 3;
    static final Integer RECENT_ACTIVITY_DAYS = 14;
    /** Stages below this probability count as "early" (Negotiation/Review is 90). */
    static final Decimal LATE_STAGE_PROBABILITY = 90;

    static final Integer TIMELINE_DAYS = 60;
    static final Integer TIMELINE_PAST_ROWS = 5;
    static final Integer NOTE_LENGTH = 90;
    static final Integer MAX_SLACK_LINES = 5;
    static final Integer MAX_SLACK_LINE_LENGTH = 200;
    static final Integer SUGGESTION_SLOTS = 3;
    /** Tasks created by the Log Deal Risk skill from a Slack message start with this. */
    static final String SLACK_TASK_PREFIX = 'Risk:';

    static final String HIGH = 'HIGH';
    static final String MEDIUM = 'MEDIUM';
    static final String TIP = 'TIP';

    static final List<String> KEY_ROLES = new List<String>{ 'Decision Maker', 'Economic Buyer', 'Technical Buyer' };

    global class Request {
        @InvocableVariable(
            label='Opportunity name or ID'
            description='The opportunity to score, by name or Salesforce ID. Part of the name, such as "Universal Containers", also works: if several opportunities match, the open one is used.'
            required=true
        )
        global String opportunity;

        @InvocableVariable(
            label='Slack highlights'
            description='Optional. Before calling, read the deal\'s Slack channel (for example #deal-universal-containers for Universal Containers) for the last 30 days and pass 3 to 5 short highlights, one per line, each starting with who said it and when, for example "Raj, today: Tom says Vantix is 20% lower". Shown on the card as a summary from Slack. Does not change the score.'
        )
        global String slackHighlights;

        @InvocableVariable(
            label='Slack channel'
            description='Optional. The Slack channel the highlights came from, for example deal-universal-containers.'
        )
        global String slackChannel;
    }

    global class Result {
        @InvocableVariable(
            label='Deal scorecard'
            description='Health score from 0 to 100 (75 or more is Healthy, 50 to 74 is At Risk, below 50 is Critical), key deal statistics, the top three things to work on, recent calls, emails and meetings, Slack highlights and a recommended next step.'
        )
        global DealHealthSummary summary;
    }

    @InvocableMethod(
        label='Get Deal Health'
        description='Read-only. Returns a deal scorecard for one Salesforce opportunity: a 0 to 100 health score from the deal desk rules, weighted value, pipeline share, buying committee, the top things to work on, recent calls, emails and meetings, and the next step. Use it when someone asks where a deal stands, whether it is on track or will close this quarter, what is putting it at risk, or is getting ready for a customer or pricing call. If you can, first read the deal\'s Slack channel (for example #deal-universal-containers for Universal Containers) and pass 3 to 5 short highlights in slackHighlights.'
        category='Deal Desk'
    )
    global static List<Result> getDealHealth(List<Request> requests) {
        List<String> keys = new List<String>();
        for (Request request : requests) {
            keys.add(request.opportunity);
        }
        Map<String, Opportunity> opportunities = DealDeskSupport.resolveOpportunities(keys);

        Set<Id> oppIds = new Set<Id>();
        Set<Id> ownerIds = new Set<Id>();
        Set<Id> accountIds = new Set<Id>();
        for (Opportunity opp : opportunities.values()) {
            oppIds.add(opp.Id);
            ownerIds.add(opp.OwnerId);
            if (opp.AccountId != null) {
                accountIds.add(opp.AccountId);
            }
        }
        Date today = Date.today();

        // Statistics context, one query each for all requests.
        Map<Id, List<Decimal>> openAmountsByOwner = new Map<Id, List<Decimal>>();
        for (Opportunity o : [
            SELECT OwnerId, Amount FROM Opportunity
            WHERE OwnerId IN :ownerIds AND IsClosed = false
            WITH USER_MODE
            LIMIT 2000
        ]) {
            if (!openAmountsByOwner.containsKey(o.OwnerId)) {
                openAmountsByOwner.put(o.OwnerId, new List<Decimal>());
            }
            openAmountsByOwner.get(o.OwnerId).add(o.Amount == null ? Decimal.valueOf(0) : o.Amount);
        }
        Map<Id, Decimal> wonByAccount = new Map<Id, Decimal>();
        if (!accountIds.isEmpty()) {
            for (AggregateResult ar : [
                SELECT AccountId accountId, SUM(Amount) total FROM Opportunity
                WHERE AccountId IN :accountIds AND IsWon = true
                WITH USER_MODE
                GROUP BY AccountId
            ]) {
                Decimal total = (Decimal) ar.get('total');
                wonByAccount.put((Id) ar.get('accountId'), total == null ? Decimal.valueOf(0) : total);
            }
        }
        Map<Id, List<OpportunityContactRole>> rolesByOpp = new Map<Id, List<OpportunityContactRole>>();
        for (OpportunityContactRole r : [
            SELECT OpportunityId, Role, IsPrimary, Contact.Name, Contact.Title
            FROM OpportunityContactRole
            WHERE OpportunityId IN :oppIds
            WITH USER_MODE
            ORDER BY IsPrimary DESC, Contact.LastName ASC
        ]) {
            if (!rolesByOpp.containsKey(r.OpportunityId)) {
                rolesByOpp.put(r.OpportunityId, new List<OpportunityContactRole>());
            }
            rolesByOpp.get(r.OpportunityId).add(r);
        }
        Date timelineStart = today.addDays(-TIMELINE_DAYS);
        Map<Id, List<Task>> tasksByOpp = new Map<Id, List<Task>>();
        for (Task t : [
            SELECT Id, WhatId, Subject, ActivityDate, Priority, IsClosed, TaskSubtype,
                   Description, CallDurationInSeconds, CreatedDate, Who.Name
            FROM Task
            WHERE WhatId IN :oppIds
              AND (IsClosed = false OR ActivityDate >= :timelineStart)
            WITH USER_MODE
            ORDER BY ActivityDate ASC NULLS LAST
            LIMIT 2000
        ]) {
            if (!tasksByOpp.containsKey(t.WhatId)) {
                tasksByOpp.put(t.WhatId, new List<Task>());
            }
            tasksByOpp.get(t.WhatId).add(t);
        }
        Datetime eventsFrom = Datetime.newInstance(timelineStart, Time.newInstance(0, 0, 0, 0));
        Map<Id, List<Event>> eventsByOpp = new Map<Id, List<Event>>();
        for (Event e : [
            SELECT Id, WhatId, Subject, StartDateTime, Description, Who.Name
            FROM Event
            WHERE WhatId IN :oppIds AND StartDateTime >= :eventsFrom
            WITH USER_MODE
            ORDER BY StartDateTime ASC
            LIMIT 2000
        ]) {
            if (!eventsByOpp.containsKey(e.WhatId)) {
                eventsByOpp.put(e.WhatId, new List<Event>());
            }
            eventsByOpp.get(e.WhatId).add(e);
        }

        List<Result> results = new List<Result>();
        for (Request request : requests) {
            Opportunity opp = opportunities.get(request.opportunity);
            List<Task> tasks = tasksByOpp.containsKey(opp.Id) ? tasksByOpp.get(opp.Id) : new List<Task>();
            DealContext ctx = new DealContext();
            List<Decimal> amounts = openAmountsByOwner.get(opp.OwnerId);
            if (amounts != null) {
                ctx.openDeals = amounts.size();
                for (Decimal a : amounts) {
                    ctx.pipelineTotal += a;
                    if (opp.Amount != null && a > opp.Amount) {
                        ctx.rank++;
                    }
                }
            }
            if (opp.AccountId != null && wonByAccount.containsKey(opp.AccountId)) {
                ctx.accountWon = wonByAccount.get(opp.AccountId);
            }
            if (rolesByOpp.containsKey(opp.Id)) {
                ctx.roles = rolesByOpp.get(opp.Id);
            }
            if (eventsByOpp.containsKey(opp.Id)) {
                ctx.events = eventsByOpp.get(opp.Id);
            }
            Result result = new Result();
            result.summary = score(opp, tasks, today, ctx);
            addSlackHighlights(result.summary, request.slackHighlights, request.slackChannel, opp);
            results.add(result);
        }
        return results;
    }

    /** Pipeline, account, buying-committee and meeting facts used for the scorecard. */
    @TestVisible
    class DealContext {
        public Decimal pipelineTotal = 0;
        public Integer openDeals = 0;
        public Integer rank = 1;
        public Decimal accountWon = 0;
        public List<OpportunityContactRole> roles = new List<OpportunityContactRole>();
        public List<Event> events = new List<Event>();
    }

    @TestVisible
    static DealHealthSummary score(Opportunity opp, List<Task> tasks, Date today) {
        return score(opp, tasks, today, new DealContext());
    }

    @TestVisible
    static DealHealthSummary score(Opportunity opp, List<Task> tasks, Date today, DealContext ctx) {
        DealHealthSummary s = new DealHealthSummary();
        s.opportunityId = opp.Id;
        s.opportunityName = opp.Name;
        s.accountName = opp.Account?.Name;
        s.stage = opp.StageName;
        s.amount = opp.Amount;
        s.amountLabel = opp.Amount == null ? 'Not set' : '$' + opp.Amount.setScale(0).format();
        s.closeDate = opp.CloseDate;
        s.closeDateLabel = DealDeskSupport.formatDate(opp.CloseDate);
        s.daysToClose = opp.CloseDate == null ? null : today.daysBetween(opp.CloseDate);
        s.competitor = opp.Competitor__c;
        s.competitorLabel = String.isBlank(opp.Competitor__c) ? 'None' : opp.Competitor__c;
        s.discountStatus = opp.Discount_Status__c;
        s.discountPercent = opp.Discount_Percent__c;
        s.recordUrl = DealDeskSupport.recordUrl(opp.Id);

        List<Task> overdue = new List<Task>();
        List<Task> urgent = new List<Task>();
        Integer openCount = 0;
        Boolean recentActivity = false;
        Integer completedRecent = 0;
        Date lastActivity = null;
        List<Task> openTasks = new List<Task>();
        for (Task t : tasks) {
            if (t.IsClosed) {
                if (t.ActivityDate != null && t.ActivityDate >= today.addDays(-RECENT_ACTIVITY_DAYS) && t.ActivityDate <= today) {
                    recentActivity = true;
                    completedRecent++;
                    if (lastActivity == null || t.ActivityDate > lastActivity) {
                        lastActivity = t.ActivityDate;
                    }
                }
                continue;
            }
            openCount++;
            openTasks.add(t);
            // A pending discount is already scored through Discount Status, so the
            // VP's approval task doesn't count again as an urgent or overdue task.
            if (t.ActivityDate == null || DiscountRequestAction.isApprovalTask(t.Subject)) {
                continue;
            }
            if (t.ActivityDate < today) {
                overdue.add(t);
            } else if (t.Priority == 'High' && today.daysBetween(t.ActivityDate) <= URGENT_TASK_DAYS) {
                urgent.add(t);
            }
        }
        s.openTasks = openCount;
        s.overdueTasks = overdue.size();

        Boolean closingSoonEarly = !opp.IsClosed && s.daysToClose != null && s.daysToClose >= 0
            && s.daysToClose <= CLOSING_SOON_DAYS
            && (opp.Probability == null || opp.Probability < LATE_STAGE_PROBABILITY);

        List<DealHealthRisk> risks = new List<DealHealthRisk>();
        if (!opp.IsClosed && s.daysToClose != null && s.daysToClose < 0) {
            risks.add(new DealHealthRisk('Close date passed ' + Math.abs(s.daysToClose) + ' days ago', -PENALTY_CLOSE_DATE_PASSED));
        } else if (closingSoonEarly) {
            risks.add(new DealHealthRisk('Closes in ' + s.daysToClose + ' days but is still at ' + opp.StageName, -PENALTY_CLOSING_SOON_EARLY_STAGE));
        }
        if (!overdue.isEmpty()) {
            Integer penalty = Math.min(overdue.size() * PENALTY_PER_OVERDUE_TASK, MAX_OVERDUE_PENALTY);
            risks.add(new DealHealthRisk(overdue.size() + ' overdue task(s), oldest: ' + overdue[0].Subject, -penalty));
        }
        List<Task> urgentCounted = new List<Task>();
        for (Integer i = 0; i < urgent.size() && (i + 1) * PENALTY_PER_URGENT_TASK <= MAX_URGENT_PENALTY; i++) {
            urgentCounted.add(urgent[i]);
            risks.add(new DealHealthRisk(
                'High-priority task due ' + DealDeskSupport.formatDate(urgent[i].ActivityDate) + ': ' + urgent[i].Subject,
                -PENALTY_PER_URGENT_TASK
            ));
        }
        if (String.isNotBlank(opp.Competitor__c)) {
            risks.add(new DealHealthRisk('Competing against ' + opp.Competitor__c, -PENALTY_COMPETITOR));
        }
        if (opp.Discount_Status__c == DiscountRequestAction.STATUS_PENDING) {
            risks.add(new DealHealthRisk(
                DealDeskSupport.formatPercent(opp.Discount_Percent__c) + '% discount waiting for VP approval',
                -PENALTY_DISCOUNT_PENDING
            ));
        }
        if (!opp.IsClosed && !recentActivity && openCount == 0) {
            risks.add(new DealHealthRisk('No activity in the last ' + RECENT_ACTIVITY_DAYS + ' days', -PENALTY_NO_RECENT_ACTIVITY));
        }

        Integer total = 100;
        List<String> factorTexts = new List<String>();
        List<String> tableRows = new List<String>{ '| Risk factor | Points |', '| --- | ---: |' };
        for (DealHealthRisk risk : risks) {
            total += risk.points;
            factorTexts.add(risk.factor + ' (' + risk.points + ')');
            tableRows.add('| ' + DealDeskSupport.cell(risk.factor) + ' | ' + risk.points + ' |');
        }
        s.healthScore = Math.max(0, Math.min(100, total));
        s.healthScoreLabel = String.valueOf(s.healthScore);
        s.risks = risks;
        s.hasRisks = !risks.isEmpty();
        s.riskSummary = risks.isEmpty() ? 'No risk factors found.' : String.join(factorTexts, '; ');
        s.riskMarkdown = risks.isEmpty() ? 'No risk factors found.' : String.join(tableRows, '\n');

        if (s.healthScore >= HEALTHY_MIN) {
            s.healthRating = 'Healthy';
            s.ratingVariant = 'success';
        } else if (s.healthScore >= AT_RISK_MIN) {
            s.healthRating = 'At Risk';
            s.ratingVariant = 'warning';
        } else {
            s.healthRating = 'Critical';
            s.ratingVariant = 'error';
        }

        List<String> missing = missingRoles(ctx.roles);
        s.recommendedNextStep = nextStep(opp, s, overdue, urgent, recentActivity, openCount);
        addStatistics(s, opp, ctx, today, openTasks, overdue.size(), completedRecent, lastActivity, missing);
        addSuggestions(s, opp, overdue, urgentCounted, closingSoonEarly, recentActivity, openCount, missing);
        addTimeline(s, tasks, ctx.events, today);
        setPrimaryAction(s, opp);
        return s;
    }

    private static List<String> missingRoles(List<OpportunityContactRole> roles) {
        Set<String> covered = new Set<String>();
        for (OpportunityContactRole r : roles) {
            if (r.Role != null && KEY_ROLES.contains(r.Role)) {
                covered.add(r.Role);
            }
        }
        List<String> missing = new List<String>();
        for (String role : KEY_ROLES) {
            if (!covered.contains(role)) {
                missing.add(role);
            }
        }
        return missing;
    }

    /** Business statistics for the scorecard. None of these change the health score. */
    private static void addStatistics(
        DealHealthSummary s, Opportunity opp, DealContext ctx, Date today,
        List<Task> openTasks, Integer overdueCount, Integer completedRecent, Date lastActivity, List<String> missing
    ) {
        Decimal probability = opp.Probability == null ? Decimal.valueOf(0) : opp.Probability;
        s.probability = probability;
        s.probabilityLabel = probability.setScale(0).format() + '%';
        s.weightedAmountLabel = opp.Amount == null ? 'Not set' : DealDeskSupport.formatMoney(opp.Amount * probability / 100);
        s.stageAndCloseLabel = opp.StageName + ' · Closes ' + s.closeDateLabel;
        if (s.daysToClose == null) {
            s.daysToCloseLabel = 'No close date';
        } else if (s.daysToClose < 0) {
            s.daysToCloseLabel = Math.abs(s.daysToClose) + ' days overdue';
        } else {
            s.daysToCloseLabel = s.daysToClose + ' days';
        }

        if (!opp.IsClosed && opp.Amount != null && ctx.pipelineTotal > 0) {
            s.pipelineSharePercent = (opp.Amount * 100 / ctx.pipelineTotal).setScale(0).intValue();
            s.pipelineShareLabel = s.pipelineSharePercent + '%';
            s.pipelineRankLabel = ctx.rank == 1
                ? 'Largest of ' + ctx.openDeals + ' open deals'
                : '#' + ctx.rank + ' of ' + ctx.openDeals + ' open deals';
        } else {
            s.pipelineSharePercent = 0;
            s.pipelineShareLabel = 'n/a';
            s.pipelineRankLabel = opp.IsClosed ? 'Closed deal' : 'No open pipeline';
        }

        s.accountWonLabel = DealDeskSupport.formatMoney(ctx.accountWon);
        s.accountHistoryLabel = ctx.accountWon > 0 ? 'Won before with this account' : 'First deal with this account';

        List<String> roleRows = new List<String>{ '| Name | Title | Role |', '| --- | --- | --- |' };
        for (OpportunityContactRole r : ctx.roles) {
            roleRows.add('| ' + DealDeskSupport.cell(r.Contact?.Name) + (r.IsPrimary ? ' (primary)' : '')
                + ' | ' + DealDeskSupport.cell(r.Contact?.Title) + ' | ' + DealDeskSupport.cell(r.Role) + ' |');
        }
        Integer coveredCount = KEY_ROLES.size() - missing.size();
        s.committeeCoveragePercent = coveredCount * 100 / KEY_ROLES.size();
        s.committeeLabel = coveredCount + ' of ' + KEY_ROLES.size() + ' key roles covered'
            + (missing.isEmpty() ? '' : ' (missing: ' + String.join(missing, ', ') + ')');
        s.committeeMarkdown = ctx.roles.isEmpty() ? 'No contact roles on this opportunity yet.' : String.join(roleRows, '\n');

        s.completedRecentTasks = completedRecent;
        String last;
        if (lastActivity == null) {
            last = 'No activity in the last ' + RECENT_ACTIVITY_DAYS + ' days';
        } else {
            Integer daysAgo = lastActivity.daysBetween(today);
            last = 'Last activity ' + (daysAgo == 0 ? 'today' : daysAgo + ' days ago');
        }
        s.activitySummary = last + ' · ' + openTasks.size() + ' open · ' + overdueCount + ' overdue';
        if (openTasks.isEmpty()) {
            s.activityMarkdown = 'No open tasks.';
        } else {
            List<String> taskRows = new List<String>{ '| Open task | Due | Priority |', '| --- | --- | --- |' };
            for (Task t : openTasks) {
                taskRows.add('| ' + DealDeskSupport.cell(t.Subject) + ' | ' + DealDeskSupport.formatDate(t.ActivityDate)
                    + ' | ' + DealDeskSupport.cell(t.Priority) + ' |');
            }
            s.activityMarkdown = String.join(taskRows, '\n');
        }

        s.discountLabel = String.isBlank(opp.Discount_Status__c)
            ? 'No discount requested'
            : DealDeskSupport.formatPercent(opp.Discount_Percent__c) + '% · ' + opp.Discount_Status__c;
    }

    // ---------- What to work on ----------

    private class Suggestion {
        public String priority;
        public Integer points;
        public String text;
        public Suggestion(String priority, Integer points, String text) {
            this.priority = priority;
            this.points = points;
            this.text = text;
        }
    }

    /**
     * Turns each risk into an action, in order of urgency, and keeps the top three.
     * Every penalty in the score has a matching action, so the points always add up.
     */
    private static void addSuggestions(
        DealHealthSummary s, Opportunity opp, List<Task> overdue, List<Task> urgentCounted,
        Boolean closingSoonEarly, Boolean recentActivity, Integer openCount, List<String> missing
    ) {
        List<Suggestion> items = new List<Suggestion>();
        if (opp.IsClosed) {
            items.add(new Suggestion(TIP, 0, 'This deal is closed. No action needed.'));
            items.add(new Suggestion(TIP, 0, 'Share what worked on this deal with your team'));
            items.add(new Suggestion(TIP, 0, 'Look for an expansion opportunity with ' + (opp.Account?.Name ?? 'this account')));
        } else {
            if (!overdue.isEmpty()) {
                Integer points = Math.min(overdue.size() * PENALTY_PER_OVERDUE_TASK, MAX_OVERDUE_PENALTY);
                String more = overdue.size() > 1 ? ' (and ' + (overdue.size() - 1) + ' more)' : '';
                items.add(new Suggestion(HIGH, points, 'Complete the overdue task "' + overdue[0].Subject + '"' + more));
            }
            if (s.daysToClose != null && s.daysToClose < 0) {
                items.add(new Suggestion(HIGH, PENALTY_CLOSE_DATE_PASSED, 'Update the close date, or close the deal'));
            }
            for (Task t : urgentCounted) {
                items.add(new Suggestion(HIGH, PENALTY_PER_URGENT_TASK,
                    'Finish "' + t.Subject + '" by ' + DealDeskSupport.formatDate(t.ActivityDate)));
            }
            if (opp.Discount_Status__c == DiscountRequestAction.STATUS_PENDING) {
                items.add(new Suggestion(MEDIUM, PENALTY_DISCOUNT_PENDING,
                    'Get VP approval for the ' + DealDeskSupport.formatPercent(opp.Discount_Percent__c) + '% discount, or switch to '
                    + DealDeskSupport.formatPercent(DiscountRequestAction.MAX_MULTI_YEAR) + '% on a '
                    + DiscountRequestAction.MULTI_YEAR_MIN_TERM + '-year term'));
            }
            if (String.isNotBlank(opp.Competitor__c)) {
                items.add(new Suggestion(HIGH, PENALTY_COMPETITOR, 'Prepare a competitive comparison against ' + opp.Competitor__c));
            }
            if (closingSoonEarly) {
                items.add(new Suggestion(HIGH, PENALTY_CLOSING_SOON_EARLY_STAGE,
                    'Confirm the decision timeline: the deal closes in ' + s.daysToClose + ' days at ' + opp.StageName));
            }
            if (!recentActivity && openCount == 0) {
                items.add(new Suggestion(MEDIUM, PENALTY_NO_RECENT_ACTIVITY,
                    'Schedule a follow-up: no activity in the last ' + RECENT_ACTIVITY_DAYS + ' days'));
            }
            if (!missing.isEmpty()) {
                items.add(new Suggestion(TIP, 0, 'Engage the missing buying roles: ' + String.join(missing, ', ')));
            }
            if (String.isNotBlank(opp.NextStep)) {
                items.add(new Suggestion(TIP, 0, 'Follow the plan in Salesforce: ' + opp.NextStep));
            }
            items.add(new Suggestion(TIP, 0, 'Confirm the decision date with your champion'));
            items.add(new Suggestion(TIP, 0, 'Book the next meeting before this call ends'));
            items.add(new Suggestion(TIP, 0, 'Log today\'s conversation in Salesforce so the team has the context'));
        }

        Integer gained = 0;
        List<String> summary = new List<String>();
        for (Integer i = 0; i < SUGGESTION_SLOTS; i++) {
            Suggestion item = items[i];
            String label = item.priority + (item.points > 0 ? ' · +' + item.points : '');
            String variant = item.priority == HIGH ? 'error' : (item.priority == MEDIUM ? 'warning' : 'info');
            if (i == 0) {
                s.suggestion1Label = label;
                s.suggestion1Variant = variant;
                s.suggestion1Text = item.text;
            } else if (i == 1) {
                s.suggestion2Label = label;
                s.suggestion2Variant = variant;
                s.suggestion2Text = item.text;
            } else {
                s.suggestion3Label = label;
                s.suggestion3Variant = variant;
                s.suggestion3Text = item.text;
            }
            gained += item.points;
            summary.add(item.text + (item.points > 0 ? ' (+' + item.points + ')' : ''));
        }
        s.potentialScore = Math.min(100, s.healthScore + gained);
        s.potentialLabel = gained == 0 ? 'Nothing is lowering the score' : 'Do these to reach ' + s.potentialScore + ' / 100';
        s.suggestionSummary = String.join(summary, '; ');
    }

    // ---------- Recent activity ----------

    private class TimelineItem implements Comparable {
        public Date day;
        public Datetime at;
        public String icon;
        public String title;
        public String notes;
        public Boolean isMeeting = false;
        public Boolean upcoming = false;

        /** Newest first. */
        public Integer compareTo(Object other) {
            TimelineItem o = (TimelineItem) other;
            if (day != o.day) {
                return day > o.day ? -1 : 1;
            }
            if (at == o.at) {
                return 0;
            }
            if (at == null) {
                return 1;
            }
            if (o.at == null) {
                return -1;
            }
            return at > o.at ? -1 : 1;
        }
    }

    /** Calls, emails, meetings and Slack-logged risks from the last 60 days, plus the next meeting. */
    private static void addTimeline(DealHealthSummary s, List<Task> tasks, List<Event> events, Date today) {
        Datetime now = Datetime.now();
        Date start = today.addDays(-TIMELINE_DAYS);
        List<TimelineItem> past = new List<TimelineItem>();
        TimelineItem next = null;
        Integer calls = 0;
        Integer emails = 0;
        Integer meetings = 0;
        Integer fromSlack = 0;

        for (Task t : tasks) {
            Boolean slackLogged = t.Subject != null && t.Subject.startsWith(SLACK_TASK_PREFIX);
            if (!t.IsClosed && !slackLogged) {
                continue;
            }
            Date day = slackLogged ? t.CreatedDate.date() : t.ActivityDate;
            if (day == null || day < start || day > today) {
                continue;
            }
            TimelineItem item = new TimelineItem();
            item.day = day;
            item.at = t.CreatedDate;
            String title = t.Subject;
            if (slackLogged) {
                item.icon = '💬';
                fromSlack++;
            } else if (t.TaskSubtype == 'Call') {
                item.icon = '📞';
                calls++;
                if (t.CallDurationInSeconds != null && t.CallDurationInSeconds > 0) {
                    title += ' · ' + Math.max(1, (t.CallDurationInSeconds + 59) / 60) + ' min';
                }
            } else if (t.TaskSubtype == 'Email' || t.TaskSubtype == 'ListEmail') {
                item.icon = '📧';
                emails++;
            } else {
                item.icon = '✅';
            }
            item.title = withWho(title, t.Who?.Name);
            item.notes = slackLogged ? 'Logged from Slack' : DealDeskSupport.truncate(DealDeskSupport.cell(t.Description), NOTE_LENGTH);
            past.add(item);
        }
        for (Event e : events) {
            if (e.StartDateTime == null) {
                continue;
            }
            TimelineItem item = new TimelineItem();
            item.day = e.StartDateTime.date();
            item.at = e.StartDateTime;
            item.icon = '📅';
            item.isMeeting = true;
            item.title = withWho(e.Subject, e.Who?.Name);
            item.notes = DealDeskSupport.truncate(DealDeskSupport.cell(e.Description), NOTE_LENGTH);
            if (e.StartDateTime >= now) {
                // Events are sorted by start time, so the first future one is the next meeting.
                if (next == null) {
                    item.upcoming = true;
                    next = item;
                }
            } else if (item.day >= start) {
                past.add(item);
                meetings++;
            }
        }
        past.sort();

        List<String> rows = new List<String>{ '|  | When | Activity | Notes |', '| --- | --- | --- | --- |' };
        if (next != null) {
            rows.add(timelineRow(next, today));
        }
        for (Integer i = 0; i < past.size() && i < TIMELINE_PAST_ROWS; i++) {
            rows.add(timelineRow(past[i], today));
        }
        s.timelineCount = rows.size() - 2;
        s.timelineMarkdown = s.timelineCount == 0
            ? 'No calls, emails or meetings logged in the last ' + TIMELINE_DAYS + ' days.'
            : String.join(rows, '\n');

        List<String> parts = new List<String>();
        if (calls > 0) {
            parts.add(plural(calls, 'call'));
        }
        if (emails > 0) {
            parts.add(plural(emails, 'email'));
        }
        if (meetings > 0) {
            parts.add(plural(meetings, 'meeting'));
        }
        if (fromSlack > 0) {
            parts.add(fromSlack + ' from Slack');
        }
        String summary = (parts.isEmpty() ? 'No logged activity' : String.join(parts, ' · ')) + ' in ' + TIMELINE_DAYS + ' days';
        if (next != null) {
            summary += ' · Next: ' + whenLabel(next, today);
        }
        s.timelineSummary = summary;
    }

    private static String timelineRow(TimelineItem item, Date today) {
        String notes = item.upcoming
            ? 'Upcoming' + (String.isBlank(item.notes) ? '' : ': ' + item.notes)
            : item.notes;
        return '| ' + item.icon + ' | ' + whenLabel(item, today) + ' | ' + DealDeskSupport.cell(item.title) + ' | ' + notes + ' |';
    }

    private static String whenLabel(TimelineItem item, Date today) {
        String label = DealDeskSupport.relativeDay(item.day, today);
        return item.isMeeting ? label + ' ' + item.at.format('HH:mm') : label;
    }

    private static String withWho(String title, String who) {
        if (String.isBlank(who) || (title != null && title.contains(who))) {
            return title;
        }
        return title + ' · ' + who;
    }

    private static String plural(Integer count, String word) {
        return count + ' ' + word + (count == 1 ? '' : 's');
    }

    // ---------- Slack highlights ----------

    /**
     * Shows the highlights Slackbot read from the deal channel. They are labelled as a
     * Slackbot summary, shortened and capped, and never change the score.
     */
    @TestVisible
    static void addSlackHighlights(DealHealthSummary s, String highlights, String channel, Opportunity opp) {
        String ch = String.isNotBlank(channel) ? channel : opp.Slack_Channel__c;
        ch = ch == null ? null : ch.trim().removeStart('#').trim();
        s.slackChannel = String.isBlank(ch) ? null : ch;
        s.slackChannelLabel = String.isBlank(ch) ? 'the deal channel' : '#' + ch;

        List<String> lines = new List<String>();
        if (String.isNotBlank(highlights)) {
            List<String> raw = highlights.replace('\r', '').split('\n');
            if (raw.size() == 1 && highlights.contains('; ')) {
                raw = highlights.split('; ');
            }
            for (String r : raw) {
                String line = r.trim();
                while (line.startsWith('-') || line.startsWith('•') || line.startsWith('*')) {
                    line = line.substring(1).trim();
                }
                if (String.isBlank(line)) {
                    continue;
                }
                lines.add('- ' + DealDeskSupport.truncate(line, MAX_SLACK_LINE_LENGTH));
                if (lines.size() == MAX_SLACK_LINES) {
                    break;
                }
            }
        }
        s.slackHighlightCount = lines.size();
        s.hasSlackHighlights = !lines.isEmpty();
        s.slackSourceLabel = 'From ' + s.slackChannelLabel + ' · summarised by Slackbot';
        s.slackMarkdown = lines.isEmpty()
            ? 'No Slack highlights were included. Ask Slackbot to include what the team said in ' + s.slackChannelLabel + '.'
            : String.join(lines, '\n');
    }

    // ---------- Main action and next step ----------

    /**
     * Picks the card's main button so it always fits the deal:
     *   closed deal                                 -> plan the next step
     *   overdue task or close date passed           -> plan the recovery
     *   pending discount above the multi-year limit -> switch to the auto-approved option
     *   approved discount                           -> draft the pricing email
     *   competitor and no discount yet              -> request the auto-approved option
     *   otherwise                                   -> plan the recommended next step
     */
    @TestVisible
    static void setPrimaryAction(DealHealthSummary s, Opportunity opp) {
        String maxPct = DealDeskSupport.formatPercent(DiscountRequestAction.MAX_MULTI_YEAR);
        Integer minTerm = DiscountRequestAction.MULTI_YEAR_MIN_TERM;
        String autoApproved = 'Request a ' + maxPct + '% discount with a ' + minTerm + '-year contract term on ' + opp.Name;
        if (opp.IsClosed) {
            s.primaryActionLabel = 'Plan the next step';
            s.primaryActionMessage = 'This opportunity is closed. What should I do next with ' + (opp.Account?.Name ?? opp.Name) + '?';
        } else if ((s.overdueTasks != null && s.overdueTasks > 0) || (s.daysToClose != null && s.daysToClose < 0)) {
            s.primaryActionLabel = 'Plan the recovery';
            s.primaryActionMessage = 'Help me get ' + opp.Name + ' back on track. What to work on: ' + s.suggestionSummary;
        } else if (opp.Discount_Status__c == DiscountRequestAction.STATUS_PENDING
                   && (opp.Discount_Percent__c == null || opp.Discount_Percent__c > DiscountRequestAction.MAX_MULTI_YEAR)) {
            s.primaryActionLabel = 'Switch to ' + maxPct + '% on ' + minTerm + ' years (no approval needed)';
            s.primaryActionMessage = autoApproved + ' instead of the pending request';
        } else if (opp.Discount_Status__c == DiscountRequestAction.STATUS_APPROVED) {
            Integer term = opp.Contract_Term_Years__c == null ? 1 : opp.Contract_Term_Years__c.intValue();
            s.primaryActionLabel = 'Draft pricing email';
            s.primaryActionMessage = 'Draft a short pricing email to the buying committee for ' + opp.Name + ' with the approved '
                + DealDeskSupport.formatPercent(opp.Discount_Percent__c) + '% discount on a ' + term + '-year term';
        } else if (String.isNotBlank(opp.Competitor__c)) {
            s.primaryActionLabel = 'Request ' + maxPct + '% with a ' + minTerm + '-year term';
            s.primaryActionMessage = autoApproved;
        } else {
            s.primaryActionLabel = 'Plan the next step';
            s.primaryActionMessage = 'Help me plan this next step for ' + opp.Name + ': ' + s.recommendedNextStep;
        }
    }

    private static String nextStep(
        Opportunity opp, DealHealthSummary s, List<Task> overdue, List<Task> urgent,
        Boolean recentActivity, Integer openCount
    ) {
        if (opp.IsClosed) {
            return 'This opportunity is closed. No action needed.';
        }
        if (!overdue.isEmpty()) {
            return 'Complete the overdue task "' + overdue[0].Subject + '".';
        }
        if (s.daysToClose != null && s.daysToClose < 0) {
            return 'Update the close date, or close the opportunity.';
        }
        if (!urgent.isEmpty()) {
            return 'Finish "' + urgent[0].Subject + '" by ' + DealDeskSupport.formatDate(urgent[0].ActivityDate) + '.';
        }
        if (opp.Discount_Status__c == DiscountRequestAction.STATUS_PENDING) {
            return 'Follow up with your VP on the ' + DealDeskSupport.formatPercent(opp.Discount_Percent__c) + '% discount approval.';
        }
        if (String.isNotBlank(opp.Competitor__c)) {
            return 'Prepare a competitive comparison against ' + opp.Competitor__c + '.';
        }
        if (s.daysToClose != null && s.daysToClose <= CLOSING_SOON_DAYS) {
            return 'Confirm the decision timeline. The deal closes in ' + s.daysToClose + ' days.';
        }
        if (!recentActivity && openCount == 0) {
            return 'Schedule a follow-up. There has been no activity for ' + RECENT_ACTIVITY_DAYS + ' days.';
        }
        return String.isNotBlank(opp.NextStep) ? opp.NextStep : 'Keep the deal moving: confirm the next meeting.';
    }
}
