/**
 * Shared helpers for the Deal Desk MCP tools (Get Deal Health, Request Discount).
 *
 * Every read runs in USER_MODE, so the signed-in user's object permissions,
 * field-level security and sharing rules apply. The hosted MCP server runs these
 * tools as the user who signed in from Slackbot.
 */
public with sharing class DealDeskSupport {

    public class DealDeskException extends Exception {}

    private static final Integer MAX_MATCHES_SHOWN = 5;

    /**
     * Resolves each key (an opportunity ID or name) to one opportunity the user can see.
     * Exact name or ID matches win. Otherwise a partial name match is used if it is
     * unique, preferring a single open opportunity when several match.
     */
    public static Map<String, Opportunity> resolveOpportunities(List<String> keys) {
        Set<Id> ids = new Set<Id>();
        Set<String> names = new Set<String>();
        for (String key : keys) {
            String trimmed = key == null ? '' : key.trim();
            if (String.isBlank(trimmed)) {
                throw new DealDeskException('Provide an opportunity name or ID.');
            }
            Id possibleId = toOpportunityId(trimmed);
            if (possibleId != null) {
                ids.add(possibleId);
            } else {
                names.add(trimmed);
            }
        }

        Map<String, Opportunity> resolved = new Map<String, Opportunity>();
        Map<String, List<Opportunity>> exactByName = new Map<String, List<Opportunity>>();
        Map<Id, Opportunity> byId = new Map<Id, Opportunity>();
        for (Opportunity opp : [
            SELECT Id, Name, StageName, Amount, CloseDate, Probability, NextStep, IsClosed,
                   OwnerId, AccountId, Account.Name, Competitor__c, Discount_Percent__c,
                   Discount_Status__c, Contract_Term_Years__c, Slack_Channel__c
            FROM Opportunity
            WHERE Id IN :ids OR Name IN :names
            WITH USER_MODE
        ]) {
            byId.put(opp.Id, opp);
            String nameKey = opp.Name.toLowerCase();
            if (!exactByName.containsKey(nameKey)) {
                exactByName.put(nameKey, new List<Opportunity>());
            }
            exactByName.get(nameKey).add(opp);
        }

        List<String> unmatched = new List<String>();
        for (String key : keys) {
            String trimmed = key.trim();
            Id possibleId = toOpportunityId(trimmed);
            if (possibleId != null && byId.containsKey(possibleId)) {
                resolved.put(key, byId.get(possibleId));
            } else if (exactByName.containsKey(trimmed.toLowerCase())) {
                resolved.put(key, pickOne(trimmed, exactByName.get(trimmed.toLowerCase())));
            } else {
                unmatched.add(trimmed);
            }
        }
        if (unmatched.isEmpty()) {
            return resolved;
        }

        // Partial name matches, in one query for all unmatched keys.
        List<String> patterns = new List<String>();
        for (String term : unmatched) {
            patterns.add('%' + escapeLike(term) + '%');
        }
        List<Opportunity> candidates = [
            SELECT Id, Name, StageName, Amount, CloseDate, Probability, NextStep, IsClosed,
                   OwnerId, AccountId, Account.Name, Competitor__c, Discount_Percent__c,
                   Discount_Status__c, Contract_Term_Years__c, Slack_Channel__c
            FROM Opportunity
            WHERE Name LIKE :patterns
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
        for (String key : keys) {
            if (resolved.containsKey(key)) {
                continue;
            }
            String term = key.trim().toLowerCase();
            List<Opportunity> matches = new List<Opportunity>();
            for (Opportunity opp : candidates) {
                if (opp.Name.toLowerCase().contains(term)) {
                    matches.add(opp);
                }
            }
            if (matches.isEmpty()) {
                throw new DealDeskException(
                    'No opportunity you can access matches "' + key.trim() + '". Check the name and try again.'
                );
            }
            resolved.put(key, pickOne(key.trim(), matches));
        }
        return resolved;
    }

    /** Returns the single match, or the single open match, or explains the ambiguity. */
    private static Opportunity pickOne(String key, List<Opportunity> matches) {
        if (matches.size() == 1) {
            return matches[0];
        }
        List<Opportunity> openMatches = new List<Opportunity>();
        for (Opportunity opp : matches) {
            if (!opp.IsClosed) {
                openMatches.add(opp);
            }
        }
        if (openMatches.size() == 1) {
            return openMatches[0];
        }
        List<String> shown = new List<String>();
        for (Integer i = 0; i < matches.size() && i < MAX_MATCHES_SHOWN; i++) {
            shown.add(matches[i].Name);
        }
        throw new DealDeskException(
            'More than one opportunity matches "' + key + '": ' + String.join(shown, '; ')
            + '. Use the exact opportunity name.'
        );
    }

    private static Id toOpportunityId(String value) {
        if (value.length() != 15 && value.length() != 18) {
            return null;
        }
        try {
            Id candidate = Id.valueOf(value);
            return candidate.getSObjectType() == Opportunity.SObjectType ? candidate : null;
        } catch (Exception e) {
            return null;
        }
    }

    private static String escapeLike(String value) {
        return value.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_');
    }

    public static String recordUrl(Id recordId) {
        return URL.getOrgDomainUrl().toExternalForm() + '/lightning/r/Opportunity/' + recordId + '/view';
    }

    public static String formatDate(Date value) {
        if (value == null) {
            return '';
        }
        return Datetime.newInstance(value, Time.newInstance(0, 0, 0, 0)).format('d MMM yyyy');
    }

    public static String formatPercent(Decimal value) {
        return value == null ? '0' : value.stripTrailingZeros().toPlainString();
    }

    /** Whole-dollar amount for display, such as "$187,500". */
    public static String formatMoney(Decimal value) {
        Decimal amount = value == null ? Decimal.valueOf(0) : value;
        return '$' + amount.setScale(0).format();
    }

    /** Makes a value safe for a Markdown table cell. */
    public static String cell(String value) {
        return value == null ? '' : value.replace('|', '/').replace('\n', ' ').trim();
    }

    /** Shortens text for a card, adding an ellipsis when it was cut. */
    public static String truncate(String value, Integer maxLength) {
        if (value == null) {
            return '';
        }
        String trimmed = value.trim();
        return trimmed.length() <= maxLength ? trimmed : trimmed.left(maxLength - 1).trim() + '…';
    }

    /** "Today", "Tomorrow", "Yesterday", "In 3 days" or "5 days ago". */
    public static String relativeDay(Date day, Date today) {
        Integer diff = today.daysBetween(day);
        if (diff == 0) {
            return 'Today';
        }
        if (diff == 1) {
            return 'Tomorrow';
        }
        if (diff == -1) {
            return 'Yesterday';
        }
        return diff > 1 ? 'In ' + diff + ' days' : Math.abs(diff) + ' days ago';
    }
}
