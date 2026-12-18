/**
 * MCP tool: Request Discount (governed write).
 *
 * Applies the deal desk discount rules. The agent can't skip them:
 *   - Up to 5%: approved on any contract term.
 *   - Up to 10%: approved with a contract term of 3 years or more.
 *   - Up to 30%: needs VP approval. The tool records the request and creates
 *     an approval task. The discount is not approved.
 *   - Above 30%: rejected. Nothing changes in Salesforce.
 *
 * Security design:
 *   - Reads run in USER_MODE, so the user must be able to see the opportunity.
 *   - The user must have edit access to the record (checked with UserRecordAccess).
 *   - Discount %, Discount Status and Contract Term are read-only for users through
 *     field-level security. Only this tool writes them, in SYSTEM_MODE, after the
 *     checks above. So a generic record-update tool can't change a discount directly.
 *   - Approval tasks are created in USER_MODE.
 */
global with sharing class DiscountRequestAction {

    public static final Decimal MAX_ANY_TERM = 5;
    public static final Decimal MAX_MULTI_YEAR = 10;
    public static final Integer MULTI_YEAR_MIN_TERM = 3;
    public static final Decimal MAX_WITH_VP_APPROVAL = 30;
    static final Integer MAX_TERM_YEARS = 10;

    public static final String STATUS_APPROVED = 'Approved';
    public static final String STATUS_PENDING = 'Pending VP Approval';
    public static final String STATUS_REJECTED = 'Rejected';

    static final String APPROVAL_SUBJECT_PREFIX = 'Approve ';
    static final String APPROVAL_SUBJECT_MARKER = '% discount: ';

    /** True for the approval tasks this tool creates. */
    public static Boolean isApprovalTask(String subject) {
        return subject != null && subject.startsWith(APPROVAL_SUBJECT_PREFIX) && subject.contains(APPROVAL_SUBJECT_MARKER);
    }

    global class Request {
        @InvocableVariable(
            label='Opportunity name or ID'
            description='The opportunity that needs the discount. Use the exact name, such as "Universal Containers - Platform Expansion", or its Salesforce ID.'
            required=true
        )
        global String opportunity;

        @InvocableVariable(
            label='Discount percent'
            description='Requested discount as a percentage, for example 10 for 10%.'
            required=true
        )
        global Decimal discountPercent;

        @InvocableVariable(
            label='Contract term in years'
            description='Contract length in years, for example 3. Leave empty to keep the current term, or 1 year if none is set.'
        )
        global Integer contractTermYears;

        @InvocableVariable(
            label='Reason'
            description='Optional business reason for the discount, for example "Match competitor pricing".'
        )
        global String reason;
    }

    global class Result {
        @InvocableVariable(
            label='Discount decision'
            description='Outcome (Approved, Pending VP Approval or Rejected), the rule that decided it, the discount now on the record, and a message for the sales rep.'
        )
        global DiscountDecision decision;
    }

    @InvocableMethod(
        label='Request Discount'
        description='Requests a discount on a Salesforce opportunity and applies the deal desk rules: up to 5% is approved on any term, up to 10% is approved with a 3-year or longer term, up to 30% needs VP approval (an approval task is created), and more than 30% is rejected. This is the only way to change a discount. Report the returned message to the user exactly; never claim a discount was approved unless the status is Approved.'
        category='Deal Desk'
    )
    global static List<Result> requestDiscount(List<Request> requests) {
        List<String> keys = new List<String>();
        for (Request request : requests) {
            keys.add(request.opportunity);
        }
        Map<String, Opportunity> opportunities = DealDeskSupport.resolveOpportunities(keys);

        Set<Id> oppIds = new Set<Id>();
        Set<Id> ownerIds = new Set<Id>();
        for (Opportunity opp : opportunities.values()) {
            oppIds.add(opp.Id);
            ownerIds.add(opp.OwnerId);
        }
        Set<Id> editable = new Set<Id>();
        for (UserRecordAccess access : [
            SELECT RecordId, HasEditAccess
            FROM UserRecordAccess
            WHERE UserId = :UserInfo.getUserId() AND RecordId IN :oppIds
        ]) {
            if (access.HasEditAccess) {
                editable.add(access.RecordId);
            }
        }
        Map<Id, Id> approverByOwner = new Map<Id, Id>();
        Map<Id, String> approverNameByOwner = new Map<Id, String>();
        for (User owner : [SELECT Id, Name, ManagerId, Manager.Name FROM User WHERE Id IN :ownerIds]) {
            approverByOwner.put(owner.Id, owner.ManagerId != null ? owner.ManagerId : owner.Id);
            // No manager set in Salesforce: the request still gets a task, and the message says "your VP".
            approverNameByOwner.put(owner.Id, owner.ManagerId != null ? owner.Manager.Name : null);
        }

        Map<Id, Opportunity> updates = new Map<Id, Opportunity>();
        List<Task> approvalTasks = new List<Task>();
        List<DiscountDecision> taskDecisions = new List<DiscountDecision>();
        List<Result> results = new List<Result>();

        for (Request request : requests) {
            Opportunity opp = opportunities.get(request.opportunity);
            DiscountDecision d = decide(opp, request, editable.contains(opp.Id));
            if (d.status == STATUS_PENDING) {
                d.approverName = approverNameByOwner.get(opp.OwnerId);
                d.message = DealDeskSupport.formatPercent(d.requestedDiscountPercent)
                    + '% is NOT approved yet. It needs VP approval, so '
                    + (d.approverName == null ? 'an approval request was created for your VP' : 'an approval request was sent to ' + d.approverName)
                    + '. Tip: up to ' + DealDeskSupport.formatPercent(MAX_MULTI_YEAR)
                    + '% is approved right away with a ' + MULTI_YEAR_MIN_TERM + '-year term.';
            }
            addLabels(d);
            if (d.recordChanged) {
                updates.put(opp.Id, new Opportunity(
                    Id = opp.Id,
                    Discount_Percent__c = d.requestedDiscountPercent,
                    Contract_Term_Years__c = d.contractTermYears,
                    Discount_Status__c = d.status,
                    NextStep = d.status == STATUS_APPROVED
                        ? 'Send ' + d.contractTermYears + '-year pricing with ' + DealDeskSupport.formatPercent(d.requestedDiscountPercent) + '% discount'
                        : 'Waiting for VP approval of ' + DealDeskSupport.formatPercent(d.requestedDiscountPercent) + '% discount'
                ));
            }
            if (d.status == STATUS_PENDING) {
                approvalTasks.add(new Task(
                    WhatId = opp.Id,
                    OwnerId = approverByOwner.get(opp.OwnerId),
                    Subject = APPROVAL_SUBJECT_PREFIX + DealDeskSupport.formatPercent(d.requestedDiscountPercent)
                        + APPROVAL_SUBJECT_MARKER + opp.Name,
                    Priority = 'High',
                    Status = 'Not Started',
                    ActivityDate = Date.today().addDays(1),
                    Description = 'Requested by ' + UserInfo.getName() + ' through the Request Discount tool.\n'
                        + 'Discount: ' + DealDeskSupport.formatPercent(d.requestedDiscountPercent) + '%\n'
                        + 'Contract term: ' + d.contractTermYears + ' year(s)\n'
                        + 'Reason: ' + (String.isBlank(request.reason) ? 'Not given' : request.reason)
                ));
                taskDecisions.add(d);
            }
            Result result = new Result();
            result.decision = d;
            results.add(result);
        }

        // Rule-controlled fields are read-only for users, so this write runs in
        // system mode, only for records the user can edit (checked above).
        if (!updates.isEmpty()) {
            Database.update(updates.values(), true, AccessLevel.SYSTEM_MODE);
        }
        if (!approvalTasks.isEmpty()) {
            Database.insert(approvalTasks, true, AccessLevel.USER_MODE);
            for (Integer i = 0; i < approvalTasks.size(); i++) {
                taskDecisions[i].approvalTaskId = approvalTasks[i].Id;
            }
        }
        return results;
    }

    @TestVisible
    static DiscountDecision decide(Opportunity opp, Request request, Boolean canEdit) {
        DiscountDecision d = new DiscountDecision();
        d.opportunityId = opp.Id;
        d.opportunityName = opp.Name;
        d.accountName = opp.Account?.Name;
        d.recordUrl = DealDeskSupport.recordUrl(opp.Id);
        d.requestedDiscountPercent = request.discountPercent;
        d.annualAmount = opp.Amount;
        d.recordChanged = false;

        Integer term = request.contractTermYears;
        if (term == null && opp.Contract_Term_Years__c != null) {
            term = opp.Contract_Term_Years__c.intValue();
        }
        if (term == null) {
            term = 1;
        }
        d.contractTermYears = term;
        Decimal pct = request.discountPercent;

        if (pct == null || pct < 0 || pct > 100) {
            return reject(d, 'Discount must be between 0 and 100 percent.', 'Invalid discount value');
        }
        if (term < 1 || term > MAX_TERM_YEARS) {
            return reject(d, 'Contract term must be between 1 and ' + MAX_TERM_YEARS + ' years.', 'Invalid contract term');
        }
        if (opp.IsClosed) {
            return reject(d, 'Closed opportunities can\'t get a new discount.', 'Opportunity is closed');
        }
        if (!canEdit) {
            return reject(d, 'You don\'t have edit access to this opportunity, so the discount wasn\'t requested.', 'No edit access');
        }

        String pctText = DealDeskSupport.formatPercent(pct);
        if (pct <= MAX_ANY_TERM) {
            return approve(d, 'Up to ' + DealDeskSupport.formatPercent(MAX_ANY_TERM) + '% is approved on any contract term.',
                pctText + '% discount on a ' + term + '-year term is approved and saved on the opportunity.');
        }
        if (pct <= MAX_MULTI_YEAR && term >= MULTI_YEAR_MIN_TERM) {
            return approve(d, 'Up to ' + DealDeskSupport.formatPercent(MAX_MULTI_YEAR) + '% is approved with a contract term of '
                + MULTI_YEAR_MIN_TERM + ' years or more.',
                pctText + '% discount on a ' + term + '-year term is approved and saved on the opportunity.');
        }
        if (pct <= MAX_WITH_VP_APPROVAL) {
            d.status = STATUS_PENDING;
            d.statusVariant = 'warning';
            d.recordChanged = true;
            d.appliedDiscountPercent = null;
            d.ruleApplied = 'More than ' + DealDeskSupport.formatPercent(MAX_MULTI_YEAR) + '% (or more than '
                + DealDeskSupport.formatPercent(MAX_ANY_TERM) + '% on a term shorter than ' + MULTI_YEAR_MIN_TERM
                + ' years) needs VP approval.';
            d.message = pctText + '% is NOT approved yet. It needs VP approval, so an approval task was created. '
                + 'Tip: up to ' + DealDeskSupport.formatPercent(MAX_MULTI_YEAR) + '% is approved right away with a '
                + MULTI_YEAR_MIN_TERM + '-year term.';
            return d;
        }
        return reject(d,
            pctText + '% is above the ' + DealDeskSupport.formatPercent(MAX_WITH_VP_APPROVAL)
                + '% maximum, so it was rejected. Nothing was changed in Salesforce.',
            'Discounts above ' + DealDeskSupport.formatPercent(MAX_WITH_VP_APPROVAL) + '% are never allowed.');
    }

    /** Display labels, money impact and policy position for the Discount Decision card. */
    public static void addLabels(DiscountDecision d) {
        d.requestedLabel = d.requestedDiscountPercent == null ? 'Not given' : DealDeskSupport.formatPercent(d.requestedDiscountPercent) + '%';
        d.appliedLabel = d.appliedDiscountPercent == null ? 'None' : DealDeskSupport.formatPercent(d.appliedDiscountPercent) + '%';
        Integer term = d.contractTermYears == null ? 1 : d.contractTermYears;
        d.termLabel = term + (term == 1 ? ' year' : ' years');

        Decimal pct = d.requestedDiscountPercent;
        Boolean validPct = pct != null && pct >= 0 && pct <= 100;
        d.discountCapPercent = MAX_WITH_VP_APPROVAL;
        d.discountProgressValue = validPct ? Math.min(pct, MAX_WITH_VP_APPROVAL) : Decimal.valueOf(0);
        d.discountVsCapLabel = (validPct ? DealDeskSupport.formatPercent(pct) : '0') + '% requested of the '
            + DealDeskSupport.formatPercent(MAX_WITH_VP_APPROVAL) + '% maximum';
        d.policyLimitLabel = term >= MULTI_YEAR_MIN_TERM
            ? 'Auto-approved up to ' + DealDeskSupport.formatPercent(MAX_MULTI_YEAR) + '% on a ' + MULTI_YEAR_MIN_TERM + '+ year term'
            : 'Auto-approved up to ' + DealDeskSupport.formatPercent(MAX_ANY_TERM) + '% on terms under ' + MULTI_YEAR_MIN_TERM + ' years';
        if (d.status == STATUS_APPROVED) {
            d.policyLabel = 'Within policy';
        } else if (d.status == STATUS_PENDING) {
            d.policyLabel = 'Needs VP approval';
        } else if (d.status == STATUS_REJECTED) {
            d.policyLabel = 'Not allowed';
        } else {
            d.policyLabel = d.status;
        }

        if (d.annualAmount == null) {
            d.listPriceLabel = 'Not set';
            d.discountAmountLabel = 'Not set';
            d.netPriceLabel = 'Not set';
            d.netPriceCaption = '';
            d.contractValueLabel = 'Not set';
            d.contractValueCaption = '';
            return;
        }
        Boolean applies = validPct && (d.status == STATUS_APPROVED || d.status == STATUS_PENDING);
        Decimal discountValue = applies ? d.annualAmount * pct / 100 : Decimal.valueOf(0);
        Decimal net = d.annualAmount - discountValue;
        d.listPriceLabel = DealDeskSupport.formatMoney(d.annualAmount);
        d.discountAmountLabel = applies ? DealDeskSupport.formatMoney(discountValue) + ' per year' : 'No discount applied';
        d.netPriceLabel = DealDeskSupport.formatMoney(net);
        if (d.status == STATUS_PENDING) {
            d.netPriceCaption = 'per year, if approved';
        } else if (d.status == STATUS_APPROVED) {
            d.netPriceCaption = 'per year';
        } else {
            d.netPriceCaption = 'per year, no discount';
        }
        d.contractValueLabel = DealDeskSupport.formatMoney(net * term);
        d.contractValueCaption = 'over ' + d.termLabel;
    }

    private static DiscountDecision approve(DiscountDecision d, String rule, String message) {
        d.status = STATUS_APPROVED;
        d.statusVariant = 'success';
        d.recordChanged = true;
        d.appliedDiscountPercent = d.requestedDiscountPercent;
        d.ruleApplied = rule;
        d.message = message;
        return d;
    }

    private static DiscountDecision reject(DiscountDecision d, String message, String rule) {
        d.status = STATUS_REJECTED;
        d.statusVariant = 'error';
        d.recordChanged = false;
        d.appliedDiscountPercent = null;
        d.ruleApplied = rule;
        d.message = message;
        return d;
    }
}
