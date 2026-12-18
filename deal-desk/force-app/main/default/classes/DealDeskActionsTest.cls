@isTest(SeeAllData=false)
private class DealDeskActionsTest {

    private static final String OPEN_DEAL = 'Testco Industries - Expansion';
    private static final String CLOSED_DEAL = 'Testco Industries - Renewal';
    private static final String QUIET_DEAL = 'Quietco - Pilot';

    @TestSetup
    static void setup() {
        User rep;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
            rep = new User(
                FirstName = 'Deal', LastName = 'Rep',
                Alias = 'dealrep',
                Email = 'deal.rep@example.com',
                Username = 'deal.rep.' + Datetime.now().getTime() + '@example.com',
                ProfileId = standardProfile.Id,
                TimeZoneSidKey = 'Asia/Kolkata', LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US'
            );
            insert rep;
            PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Deal_Desk_Agent' LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId = rep.Id, PermissionSetId = ps.Id);
        }

        Account testco = new Account(Name = 'Testco Industries', OwnerId = rep.Id);
        Account quietco = new Account(Name = 'Quietco', OwnerId = rep.Id);
        // Test data is created in system mode: the admin running tests has no
        // field-level security on the new Deal Desk fields.
        Database.insert(new List<Account>{ testco, quietco }, AccessLevel.SYSTEM_MODE);

        Date today = Date.today();
        Opportunity open = new Opportunity(
            Name = OPEN_DEAL, AccountId = testco.Id, OwnerId = rep.Id,
            StageName = 'Proposal/Price Quote', Amount = 250000,
            CloseDate = today.addDays(21), Competitor__c = 'Vantix', Slack_Channel__c = 'deal-testco'
        );
        Opportunity closed = new Opportunity(
            Name = CLOSED_DEAL, AccountId = testco.Id, OwnerId = rep.Id,
            StageName = 'Closed Won', Amount = 40000, CloseDate = today.addDays(-60)
        );
        Opportunity quiet = new Opportunity(
            Name = QUIET_DEAL, AccountId = quietco.Id, OwnerId = rep.Id,
            StageName = 'Qualification', Amount = 80000, CloseDate = today.addDays(45)
        );
        Database.insert(new List<Opportunity>{ open, closed, quiet }, AccessLevel.SYSTEM_MODE);

        Database.insert(new List<Task>{
            new Task(WhatId = open.Id, OwnerId = rep.Id, Subject = 'Complete security questionnaire',
                     Status = 'Not Started', Priority = 'High', ActivityDate = today.addDays(2)),
            new Task(WhatId = open.Id, OwnerId = rep.Id, Subject = 'Sent proposal v2', TaskSubtype = 'Email',
                     Status = 'Completed', Priority = 'Normal', ActivityDate = today.addDays(-5),
                     Description = 'Proposal v2: $250K per year.'),
            // Outside the 14-day activity window, so it shows on the timeline without changing the score
            new Task(WhatId = open.Id, OwnerId = rep.Id, Subject = 'Call with Pat Buyer', TaskSubtype = 'Call',
                     Status = 'Completed', Priority = 'Normal', ActivityDate = today.addDays(-20),
                     CallDurationInSeconds = 720, Description = 'Pat asked about 3-year options.')
        }, AccessLevel.SYSTEM_MODE);
        Database.insert(new List<Event>{
            new Event(WhatId = open.Id, OwnerId = rep.Id, Subject = 'Plant visit',
                      StartDateTime = Datetime.newInstance(today.addDays(-7), Time.newInstance(11, 0, 0, 0)),
                      EndDateTime = Datetime.newInstance(today.addDays(-7), Time.newInstance(12, 0, 0, 0))),
            new Event(WhatId = open.Id, OwnerId = rep.Id, Subject = 'Pricing call',
                      StartDateTime = Datetime.newInstance(today.addDays(2), Time.newInstance(12, 0, 0, 0)),
                      EndDateTime = Datetime.newInstance(today.addDays(2), Time.newInstance(12, 30, 0, 0)))
        }, AccessLevel.SYSTEM_MODE);

        Contact buyer = new Contact(AccountId = testco.Id, FirstName = 'Pat', LastName = 'Buyer', Title = 'CFO', OwnerId = rep.Id);
        Database.insert(buyer, AccessLevel.SYSTEM_MODE);
        Database.insert(new OpportunityContactRole(OpportunityId = open.Id, ContactId = buyer.Id, Role = 'Economic Buyer', IsPrimary = true), AccessLevel.SYSTEM_MODE);
    }

    private static User rep() {
        return [SELECT Id FROM User WHERE Alias = 'dealrep' AND LastName = 'Rep' ORDER BY CreatedDate DESC LIMIT 1];
    }

    private static DealHealthSummary health(String key) {
        DealHealthAction.Request request = new DealHealthAction.Request();
        request.opportunity = key;
        return DealHealthAction.getDealHealth(new List<DealHealthAction.Request>{ request })[0].summary;
    }

    private static DealHealthSummary healthWithSlack(String key, String highlights, String channel) {
        DealHealthAction.Request request = new DealHealthAction.Request();
        request.opportunity = key;
        request.slackHighlights = highlights;
        request.slackChannel = channel;
        return DealHealthAction.getDealHealth(new List<DealHealthAction.Request>{ request })[0].summary;
    }

    private static DiscountDecision discount(String key, Decimal pct, Integer term) {
        DiscountRequestAction.Request request = new DiscountRequestAction.Request();
        request.opportunity = key;
        request.discountPercent = pct;
        request.contractTermYears = term;
        request.reason = 'Match competitor pricing';
        return DiscountRequestAction.requestDiscount(new List<DiscountRequestAction.Request>{ request })[0].decision;
    }

    private static Opportunity reload(String name) {
        return [
            SELECT Discount_Percent__c, Discount_Status__c, Contract_Term_Years__c, NextStep
            FROM Opportunity WHERE Name = :name
            WITH SYSTEM_MODE
        ];
    }

    @isTest
    static void healthScoresCompetitorAndUrgentTask() {
        DealHealthSummary s;
        System.runAs(rep()) {
            Test.startTest();
            s = health(OPEN_DEAL);
            Test.stopTest();
        }
        Assert.areEqual(70, s.healthScore, 'Competitor (-20) and urgent high-priority task (-10)');
        Assert.areEqual('$250,000', s.amountLabel);
        Assert.areEqual('Vantix', s.competitorLabel);
        Assert.isTrue(s.riskMarkdown.startsWith('| Risk factor | Points |'), s.riskMarkdown);
        Assert.isTrue(s.riskMarkdown.contains('Competing against Vantix | -20'), s.riskMarkdown);
        // Business statistics
        Assert.areEqual('75%', s.probabilityLabel);
        Assert.areEqual('$187,500', s.weightedAmountLabel);
        Assert.areEqual('21 days', s.daysToCloseLabel);
        Assert.areEqual(76, s.pipelineSharePercent, '250K of 330K open pipeline');
        Assert.areEqual('Largest of 2 open deals', s.pipelineRankLabel);
        Assert.areEqual('$40,000', s.accountWonLabel, 'Closed-won renewal on the same account');
        Assert.areEqual(33, s.committeeCoveragePercent);
        Assert.isTrue(s.committeeLabel.startsWith('1 of 3 key roles covered'), s.committeeLabel);
        Assert.isTrue(s.committeeLabel.contains('Decision Maker'), s.committeeLabel);
        Assert.isTrue(s.committeeMarkdown.contains('Pat Buyer (primary) | CFO | Economic Buyer'), s.committeeMarkdown);
        Assert.areEqual(1, s.completedRecentTasks);
        Assert.isTrue(s.activitySummary.startsWith('Last activity 5 days ago · 1 open · 0 overdue'), s.activitySummary);
        Assert.isTrue(s.activityMarkdown.contains('Complete security questionnaire'), s.activityMarkdown);
        Assert.areEqual('No discount requested', s.discountLabel);
        Assert.areEqual('At Risk', s.healthRating);
        Assert.areEqual('warning', s.ratingVariant);
        Assert.areEqual(2, s.risks.size());
        Assert.isTrue(s.hasRisks);
        Assert.areEqual(1, s.openTasks);
        Assert.areEqual(0, s.overdueTasks);
        Assert.areEqual(21, s.daysToClose);
        Assert.isTrue(s.recommendedNextStep.contains('Complete security questionnaire'), s.recommendedNextStep);
        Assert.isTrue(s.recordUrl.contains('/lightning/r/Opportunity/'), s.recordUrl);
        // Card polish and smart main button
        Assert.areEqual('70', s.healthScoreLabel);
        Assert.areEqual('Request 10% with a 3-year term', s.primaryActionLabel);
        Assert.isTrue(s.primaryActionMessage.startsWith('Request a 10% discount with a 3-year contract term on'), s.primaryActionMessage);
        // What to work on
        Assert.areEqual('HIGH · +10', s.suggestion1Label);
        Assert.areEqual('error', s.suggestion1Variant);
        Assert.isTrue(s.suggestion1Text.contains('Complete security questionnaire'), s.suggestion1Text);
        Assert.areEqual('HIGH · +20', s.suggestion2Label);
        Assert.isTrue(s.suggestion2Text.contains('Vantix'), s.suggestion2Text);
        Assert.areEqual('TIP', s.suggestion3Label);
        Assert.areEqual('info', s.suggestion3Variant);
        Assert.isTrue(s.suggestion3Text.contains('Decision Maker'), s.suggestion3Text);
        Assert.areEqual(100, s.potentialScore);
        Assert.areEqual('Do these to reach 100 / 100', s.potentialLabel);
        // Recent activity: next meeting first, then newest first
        Assert.areEqual(4, s.timelineCount, 'Upcoming call, plant visit, email and call');
        List<String> rows = s.timelineMarkdown.split('\n');
        Assert.isTrue(rows[2].contains('📅') && rows[2].contains('Upcoming'), rows[2]);
        Assert.isTrue(rows[3].contains('📧') && rows[3].contains('5 days ago'), rows[3]);
        Assert.isTrue(rows[4].contains('📅') && rows[4].contains('Plant visit'), rows[4]);
        Assert.isTrue(rows[5].contains('📞') && rows[5].contains('Call with Pat Buyer · 12 min'), rows[5]);
        Assert.isTrue(s.timelineSummary.startsWith('1 call · 1 email · 1 meeting in 60 days · Next: In 2 days'), s.timelineSummary);
        // No Slack highlights passed
        Assert.isFalse(s.hasSlackHighlights);
        Assert.areEqual('From #deal-testco · summarised by Slackbot', s.slackSourceLabel);
        Assert.isTrue(s.slackMarkdown.startsWith('No Slack highlights'), s.slackMarkdown);
    }

    @isTest
    static void slackHighlightsAreShownOnTheCard() {
        DealHealthSummary s;
        System.runAs(rep()) {
            s = healthWithSlack(OPEN_DEAL, 'Raj, today: Tom says Vantix is 20% lower\n- Sam: don\'t promise unapproved pricing\n\n', '#deal-acme');
        }
        Assert.isTrue(s.hasSlackHighlights);
        Assert.areEqual(2, s.slackHighlightCount);
        Assert.areEqual('- Raj, today: Tom says Vantix is 20% lower\n- Sam: don\'t promise unapproved pricing', s.slackMarkdown);
        Assert.areEqual('From #deal-acme · summarised by Slackbot', s.slackSourceLabel);
        Assert.areEqual(70, s.healthScore, 'Slack highlights never change the score');
    }

    @isTest
    static void slackHighlightsAreLimited() {
        String many = '';
        for (Integer i = 1; i <= 8; i++) {
            many += 'Point ' + i + '; ';
        }
        DealHealthSummary s;
        DealHealthSummary longOne;
        System.runAs(rep()) {
            s = healthWithSlack(QUIET_DEAL, many, null);
            longOne = healthWithSlack(QUIET_DEAL, 'x'.repeat(400), 'deal-quiet');
        }
        Assert.areEqual(5, s.slackHighlightCount, 'At most 5 highlights');
        Assert.areEqual('From the deal channel · summarised by Slackbot', s.slackSourceLabel);
        Assert.isTrue(longOne.slackMarkdown.length() <= 202, 'Long highlights are shortened');
        Assert.isTrue(longOne.slackMarkdown.endsWith('…'), longOne.slackMarkdown);
    }

    @isTest
    static void closedDealHasNothingToWorkOn() {
        DealHealthSummary s;
        System.runAs(rep()) {
            s = health(CLOSED_DEAL);
        }
        Assert.areEqual('Plan the next step', s.primaryActionLabel);
        Assert.isTrue(s.suggestion1Text.startsWith('This deal is closed'), s.suggestion1Text);
        Assert.areEqual('Nothing is lowering the score', s.potentialLabel);
    }

    @isTest
    static void partialNamePrefersTheOpenOpportunity() {
        DealHealthSummary s;
        System.runAs(rep()) {
            s = health('testco');
        }
        Assert.areEqual(OPEN_DEAL, s.opportunityName);
    }

    @isTest
    static void lookupByIdWorks() {
        Id oppId = [SELECT Id FROM Opportunity WHERE Name = :QUIET_DEAL].Id;
        DealHealthSummary s;
        System.runAs(rep()) {
            s = health(String.valueOf(oppId));
        }
        Assert.areEqual(QUIET_DEAL, s.opportunityName);
    }

    @isTest
    static void quietDealLosesPointsForNoActivity() {
        DealHealthSummary s;
        System.runAs(rep()) {
            s = health(QUIET_DEAL);
        }
        Assert.areEqual(90, s.healthScore);
        Assert.areEqual('Healthy', s.healthRating);
        Assert.isTrue(s.recommendedNextStep.contains('no activity'), s.recommendedNextStep);
        Assert.areEqual('#2 of 2 open deals', s.pipelineRankLabel);
        Assert.areEqual('First deal with this account', s.accountHistoryLabel);
        Assert.areEqual('No contact roles on this opportunity yet.', s.committeeMarkdown);
        Assert.areEqual('No open tasks.', s.activityMarkdown);
        Assert.areEqual('Plan the next step', s.primaryActionLabel);
        Assert.areEqual('MEDIUM · +10', s.suggestion1Label);
        Assert.isTrue(s.timelineMarkdown.startsWith('No calls, emails or meetings'), s.timelineMarkdown);
        Assert.areEqual('No logged activity in 60 days', s.timelineSummary);
    }

    @isTest
    static void closeDatePassedIsCritical() {
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Name = :QUIET_DEAL];
        opp.CloseDate = Date.today().addDays(-3);
        Database.update(opp, AccessLevel.SYSTEM_MODE);
        DealHealthSummary s;
        System.runAs(rep()) {
            s = health(QUIET_DEAL);
        }
        Assert.areEqual(50, s.healthScore, 'Close date passed (-40) and no activity (-10)');
        Assert.areEqual('At Risk', s.healthRating);
        Assert.isTrue(s.recommendedNextStep.contains('close date'), s.recommendedNextStep);
        Assert.areEqual('Plan the recovery', s.primaryActionLabel);
        Assert.isTrue(s.primaryActionMessage.contains('back on track'), s.primaryActionMessage);
        Assert.areEqual('HIGH · +40', s.suggestion1Label);
        Assert.areEqual('Update the close date, or close the deal', s.suggestion1Text);
        Assert.areEqual('MEDIUM · +10', s.suggestion2Label);
        Assert.areEqual(100, s.potentialScore);
    }

    @isTest
    static void unknownOpportunityExplainsTheProblem() {
        System.runAs(rep()) {
            try {
                health('Does Not Exist Corp');
                Assert.fail('Expected an exception');
            } catch (DealDeskSupport.DealDeskException e) {
                Assert.isTrue(e.getMessage().contains('No opportunity'), e.getMessage());
            }
        }
    }

    @isTest
    static void ambiguousNameAsksForExactName() {
        Database.insert(new Opportunity(
            Name = 'Testco Industries - Second Deal', AccountId = [SELECT Id FROM Account WHERE Name = 'Testco Industries'].Id,
            OwnerId = rep().Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30)
        ), AccessLevel.SYSTEM_MODE);
        System.runAs(rep()) {
            try {
                health('testco');
                Assert.fail('Expected an exception');
            } catch (DealDeskSupport.DealDeskException e) {
                Assert.isTrue(e.getMessage().contains('More than one'), e.getMessage());
            }
        }
    }

    @isTest
    static void bulkHealthUsesFewQueries() {
        List<DealHealthAction.Request> requests = new List<DealHealthAction.Request>();
        for (Integer i = 0; i < 200; i++) {
            DealHealthAction.Request request = new DealHealthAction.Request();
            request.opportunity = OPEN_DEAL;
            requests.add(request);
        }
        List<DealHealthAction.Result> results;
        Integer queries;
        System.runAs(rep()) {
            Test.startTest();
            results = DealHealthAction.getDealHealth(requests);
            queries = Limits.getQueries();
            Test.stopTest();
        }
        Assert.areEqual(200, results.size());
        Assert.isTrue(queries <= 8, 'Expected 8 or fewer queries, got ' + queries);
    }

    @isTest
    static void tenPercentWithThreeYearTermIsApproved() {
        DiscountDecision d;
        System.runAs(rep()) {
            Test.startTest();
            d = discount(OPEN_DEAL, 10, 3);
            Test.stopTest();
        }
        Assert.areEqual(DiscountRequestAction.STATUS_APPROVED, d.status);
        Assert.isTrue(d.appliedDiscountPercent == 10, 'Applied: ' + d.appliedDiscountPercent);
        Assert.isTrue(d.recordChanged);
        Opportunity opp = reload(OPEN_DEAL);
        Assert.isTrue(opp.Discount_Percent__c == 10, 'Discount: ' + opp.Discount_Percent__c);
        Assert.isTrue(opp.Contract_Term_Years__c == 3, 'Term: ' + opp.Contract_Term_Years__c);
        Assert.areEqual('Approved', opp.Discount_Status__c);
        Assert.areEqual('Send 3-year pricing with 10% discount', opp.NextStep);
        Assert.areEqual('Within policy', d.policyLabel);
        Assert.areEqual('$225,000', d.netPriceLabel);
        Assert.areEqual('$675,000', d.contractValueLabel);
        DealHealthSummary after;
        System.runAs(rep()) {
            after = health(OPEN_DEAL);
        }
        Assert.areEqual('Draft pricing email', after.primaryActionLabel);
        Assert.areEqual('10% · Approved', after.discountLabel);
    }

    @isTest
    static void fivePercentIsApprovedOnDefaultTerm() {
        DiscountDecision d;
        System.runAs(rep()) {
            d = discount(OPEN_DEAL, 5, null);
        }
        Assert.areEqual(DiscountRequestAction.STATUS_APPROVED, d.status);
        Assert.areEqual(1, d.contractTermYears);
    }

    @isTest
    static void tenPercentOnOneYearNeedsVpApproval() {
        DiscountDecision d;
        System.runAs(rep()) {
            d = discount(OPEN_DEAL, 10, 1);
        }
        Assert.areEqual(DiscountRequestAction.STATUS_PENDING, d.status);
    }

    @isTest
    static void fifteenPercentCreatesApprovalTaskAndLowersHealth() {
        DiscountDecision d;
        DealHealthSummary after;
        System.runAs(rep()) {
            Test.startTest();
            d = discount(OPEN_DEAL, 15, 3);
            after = health(OPEN_DEAL);
            Test.stopTest();
        }
        Assert.areEqual(DiscountRequestAction.STATUS_PENDING, d.status);
        Assert.areEqual('warning', d.statusVariant);
        Assert.isNull(d.appliedDiscountPercent, 'A pending discount is not applied');
        Assert.isNotNull(d.approvalTaskId);
        Assert.isTrue(d.message.contains('NOT approved'), d.message);
        Task approval = [SELECT Subject, Priority, Description FROM Task WHERE Id = :d.approvalTaskId];
        Assert.isTrue(approval.Subject.startsWith('Approve 15% discount'), approval.Subject);
        Assert.isTrue(approval.Description.contains('Match competitor pricing'));
        Assert.areEqual('Pending VP Approval', reload(OPEN_DEAL).Discount_Status__c);
        Assert.areEqual(60, after.healthScore, 'Pending discount costs another 10 points');
        Assert.areEqual('15% · Pending VP Approval', after.discountLabel);
        Assert.areEqual('$250,000', d.listPriceLabel);
        Assert.areEqual('$37,500 per year', d.discountAmountLabel);
        Assert.areEqual('$212,500', d.netPriceLabel);
        Assert.areEqual('per year, if approved', d.netPriceCaption);
        Assert.areEqual('$637,500', d.contractValueLabel);
        Assert.areEqual('over 3 years', d.contractValueCaption);
        Assert.areEqual('Needs VP approval', d.policyLabel);
        Assert.isTrue(d.discountProgressValue == 15);
        Assert.isTrue(d.discountCapPercent == 30);
        Assert.isNull(d.approverName, 'The test rep has no manager');
        Assert.isTrue(d.message.contains('your VP'), d.message);
        Assert.isTrue(after.primaryActionLabel.startsWith('Switch to 10% on 3 years'), after.primaryActionLabel);
        Assert.areEqual('MEDIUM · +10', after.suggestion2Label);
        Assert.isTrue(after.suggestion2Text.contains('VP approval'), after.suggestion2Text);
    }

    @isTest
    static void fiftyPercentIsRejectedAndNothingChanges() {
        DiscountDecision d;
        System.runAs(rep()) {
            d = discount(OPEN_DEAL, 50, 3);
        }
        Assert.areEqual(DiscountRequestAction.STATUS_REJECTED, d.status);
        Assert.isFalse(d.recordChanged);
        Assert.isTrue(d.message.contains('Nothing was changed'), d.message);
        Assert.areEqual('50%', d.requestedLabel);
        Assert.areEqual('None', d.appliedLabel);
        Assert.areEqual('3 years', d.termLabel);
        Assert.areEqual('No discount applied', d.discountAmountLabel);
        Assert.areEqual('$250,000', d.netPriceLabel);
        Assert.areEqual('Not allowed', d.policyLabel);
        Assert.isTrue(d.discountProgressValue == 30, 'Progress is capped at the maximum');
        Opportunity opp = reload(OPEN_DEAL);
        Assert.isNull(opp.Discount_Percent__c);
        Assert.isNull(opp.Discount_Status__c);
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Subject LIKE 'Approve%']);
    }

    @isTest
    static void closedOpportunityIsRejected() {
        DiscountDecision d;
        System.runAs(rep()) {
            d = discount(CLOSED_DEAL, 5, 1);
        }
        Assert.areEqual(DiscountRequestAction.STATUS_REJECTED, d.status);
        Assert.isTrue(d.message.contains('Closed'), d.message);
    }

    @isTest
    static void invalidValuesAreRejected() {
        DiscountDecision negative;
        DiscountDecision badTerm;
        System.runAs(rep()) {
            negative = discount(OPEN_DEAL, -5, 3);
            badTerm = discount(OPEN_DEAL, 5, 0);
        }
        Assert.areEqual(DiscountRequestAction.STATUS_REJECTED, negative.status);
        Assert.areEqual(DiscountRequestAction.STATUS_REJECTED, badTerm.status);
    }

    @isTest
    static void noEditAccessIsRejected() {
        Opportunity opp = [SELECT Id, Name, Amount, IsClosed, OwnerId, Account.Name, Contract_Term_Years__c FROM Opportunity WHERE Name = :OPEN_DEAL WITH SYSTEM_MODE];
        DiscountRequestAction.Request request = new DiscountRequestAction.Request();
        request.opportunity = OPEN_DEAL;
        request.discountPercent = 5;
        DiscountDecision d = DiscountRequestAction.decide(opp, request, false);
        Assert.areEqual(DiscountRequestAction.STATUS_REJECTED, d.status);
        Assert.isTrue(d.message.contains('edit access'), d.message);
    }

    @isTest
    static void usersCannotEditDiscountFieldsDirectly() {
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Name = :OPEN_DEAL];
        Boolean blocked = false;
        System.runAs(rep()) {
            try {
                Database.update(new Opportunity(Id = opp.Id, Discount_Percent__c = 50), true, AccessLevel.USER_MODE);
            } catch (Exception e) {
                blocked = true;
            }
        }
        Assert.isTrue(blocked, 'Discount % must be read-only for users');
        Assert.isNull(reload(OPEN_DEAL).Discount_Percent__c);
    }
}
