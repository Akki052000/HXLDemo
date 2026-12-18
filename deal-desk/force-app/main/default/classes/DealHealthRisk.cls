/**
 * One factor that lowered a deal's health score. Used as a table row in the
 * Deal Health card, so it is a top-level global class with @AuraEnabled fields.
 */
global with sharing class DealHealthRisk {
    @AuraEnabled global String factor;
    @AuraEnabled global Integer points;

    global DealHealthRisk() {}

    global DealHealthRisk(String factor, Integer points) {
        this.factor = factor;
        this.points = points;
    }
}
