/**
 * Output of the Get Deal Health tool. Top-level global class with @AuraEnabled
 * fields so a Lightning type (and the HXL card) can reference it.
 */
global with sharing class DealHealthSummary {
    @AuraEnabled global String opportunityId;
    @AuraEnabled global String opportunityName;
    @AuraEnabled global String accountName;
    @AuraEnabled global String stage;
    @AuraEnabled global Decimal amount;
    /** Amount formatted for display, such as "$250,000". */
    @AuraEnabled global String amountLabel;
    @AuraEnabled global Date closeDate;
    @AuraEnabled global String closeDateLabel;
    @AuraEnabled global Integer daysToClose;
    @AuraEnabled global Integer healthScore;
    /** Healthy, At Risk or Critical. */
    @AuraEnabled global String healthRating;
    /** success, warning or error, ready to use as a badge or progress colour. */
    @AuraEnabled global String ratingVariant;
    @AuraEnabled global String competitor;
    /** Competitor name, or "None" when there isn't one. */
    @AuraEnabled global String competitorLabel;
    @AuraEnabled global String discountStatus;
    @AuraEnabled global Decimal discountPercent;
    @AuraEnabled global Integer openTasks;
    @AuraEnabled global Integer overdueTasks;
    @AuraEnabled global Boolean hasRisks;
    @AuraEnabled global List<DealHealthRisk> risks;
    @AuraEnabled global String riskSummary;
    /** The risk factors as a Markdown table, for the Deal Health card. */
    @AuraEnabled global String riskMarkdown;
    @AuraEnabled global String recommendedNextStep;
    @AuraEnabled global String recordUrl;

    // Business statistics for the scorecard
    /** Stage probability, for example 75. */
    @AuraEnabled global Decimal probability;
    @AuraEnabled global String probabilityLabel;
    /** Amount x probability, for example "$187,500". */
    @AuraEnabled global String weightedAmountLabel;
    /** For example "Proposal/Price Quote · Closes 3 Jan 2027". */
    @AuraEnabled global String stageAndCloseLabel;
    /** For example "21 days" or "3 days overdue". */
    @AuraEnabled global String daysToCloseLabel;
    /** This deal's share of the owner's open pipeline, 0 to 100. */
    @AuraEnabled global Integer pipelineSharePercent;
    @AuraEnabled global String pipelineShareLabel;
    /** For example "Largest of 9 open deals" or "#2 of 9 open deals". */
    @AuraEnabled global String pipelineRankLabel;
    /** Closed-won revenue with this account so far. */
    @AuraEnabled global String accountWonLabel;
    @AuraEnabled global String accountHistoryLabel;
    /** Share of the key buying roles (Decision Maker, Economic Buyer, Technical Buyer) covered, 0 to 100. */
    @AuraEnabled global Integer committeeCoveragePercent;
    @AuraEnabled global String committeeLabel;
    @AuraEnabled global String committeeMarkdown;
    @AuraEnabled global Integer completedRecentTasks;
    /** For example "Last activity 5 days ago · 2 open · 0 overdue". */
    @AuraEnabled global String activitySummary;
    @AuraEnabled global String activityMarkdown;
    /** For example "15% · Pending VP Approval" or "No discount requested". */
    @AuraEnabled global String discountLabel;

    // Card polish
    /** Health score as text, for example "70" (avoids "70.0" on cards). */
    @AuraEnabled global String healthScoreLabel;
    /** The one action that fits this deal right now, shown as the card's main button. */
    @AuraEnabled global String primaryActionLabel;
    /** The message the main button sends to the agent. */
    @AuraEnabled global String primaryActionMessage;

    // What to work on: the top three actions, from the same rules as the score
    /** For example "HIGH · +10" or "TIP". */
    @AuraEnabled global String suggestion1Label;
    /** Badge colour: error (high), warning (medium) or info (tip). */
    @AuraEnabled global String suggestion1Variant;
    @AuraEnabled global String suggestion1Text;
    @AuraEnabled global String suggestion2Label;
    @AuraEnabled global String suggestion2Variant;
    @AuraEnabled global String suggestion2Text;
    @AuraEnabled global String suggestion3Label;
    @AuraEnabled global String suggestion3Variant;
    @AuraEnabled global String suggestion3Text;
    /** The three actions in one line, for the agent and the recovery button. */
    @AuraEnabled global String suggestionSummary;
    /** Score after doing the three actions, capped at 100. */
    @AuraEnabled global Integer potentialScore;
    /** For example "Do these to reach 100 / 100". */
    @AuraEnabled global String potentialLabel;

    // Recent activity from Salesforce: calls, emails, meetings and Slack-logged risks
    /** For example "2 calls · 2 emails · 1 meeting in 60 days · Next: Tomorrow 10:00". */
    @AuraEnabled global String timelineSummary;
    @AuraEnabled global String timelineMarkdown;
    @AuraEnabled global Integer timelineCount;

    // Slack highlights passed in by Slackbot (never change the score)
    @AuraEnabled global String slackChannel;
    /** For example "#deal-universal-containers". */
    @AuraEnabled global String slackChannelLabel;
    /** For example "From #deal-universal-containers · summarised by Slackbot". */
    @AuraEnabled global String slackSourceLabel;
    @AuraEnabled global String slackMarkdown;
    @AuraEnabled global Boolean hasSlackHighlights;
    @AuraEnabled global Integer slackHighlightCount;
}
