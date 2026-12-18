/**
 * Output of the Request Discount tool. Top-level global class with @AuraEnabled
 * fields so a Lightning type can reference it.
 */
global with sharing class DiscountDecision {
    @AuraEnabled global String opportunityId;
    @AuraEnabled global String opportunityName;
    @AuraEnabled global String accountName;
    /** Approved, Pending VP Approval or Rejected. */
    @AuraEnabled global String status;
    /** success, warning or error, ready to use as a badge colour. */
    @AuraEnabled global String statusVariant;
    @AuraEnabled global Decimal requestedDiscountPercent;
    /** Discount now stored on the opportunity. Null when nothing changed. */
    @AuraEnabled global Decimal appliedDiscountPercent;
    @AuraEnabled global Integer contractTermYears;
    /** Display labels for the Discount Decision card, such as "15%", "None" and "3 years". */
    @AuraEnabled global String requestedLabel;
    @AuraEnabled global String appliedLabel;
    @AuraEnabled global String termLabel;
    /** The deal desk rule that decided the outcome, in plain words. */
    @AuraEnabled global String ruleApplied;
    /** What happened, written for the sales rep. */
    @AuraEnabled global String message;
    @AuraEnabled global Boolean recordChanged;
    @AuraEnabled global String approvalTaskId;
    @AuraEnabled global String recordUrl;
    /** Who must approve a pending request. */
    @AuraEnabled global String approverName;

    // Money impact and policy position for the Discount Decision card
    /** The opportunity amount (yearly price before discount). */
    @AuraEnabled global Decimal annualAmount;
    @AuraEnabled global String listPriceLabel;
    @AuraEnabled global String discountAmountLabel;
    @AuraEnabled global String netPriceLabel;
    @AuraEnabled global String netPriceCaption;
    @AuraEnabled global String contractValueLabel;
    @AuraEnabled global String contractValueCaption;
    /** Within policy, Needs VP approval or Not allowed. */
    @AuraEnabled global String policyLabel;
    @AuraEnabled global String policyLimitLabel;
    /** Hard maximum discount (30), for the progress bar. */
    @AuraEnabled global Decimal discountCapPercent;
    @AuraEnabled global Decimal discountProgressValue;
    @AuraEnabled global String discountVsCapLabel;
}
