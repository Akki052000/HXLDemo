// Smoke test for the Deal Desk tools against the demo data. Read-only: it only
// calls Get Deal Health, and calls Request Discount inside a rolled-back savepoint.
//   sf apex run --file scripts/try-tools.apex --target-org dealroom-demo

DealHealthAction.Request healthRequest = new DealHealthAction.Request();
healthRequest.opportunity = 'Universal Containers - Platform Expansion';
DealHealthSummary s = DealHealthAction.getDealHealth(new List<DealHealthAction.Request>{ healthRequest })[0].summary;
System.debug('HEALTH ' + s.healthScore + ' ' + s.healthRating + ' | ' + s.riskSummary + ' | next: ' + s.recommendedNextStep);

Savepoint sp = Database.setSavepoint();
for (Decimal pct : new List<Decimal>{ 10, 15, 50 }) {
    DiscountRequestAction.Request r = new DiscountRequestAction.Request();
    r.opportunity = 'Universal Containers - Platform Expansion';
    r.discountPercent = pct;
    r.contractTermYears = 3;
    DiscountDecision d = DiscountRequestAction.requestDiscount(new List<DiscountRequestAction.Request>{ r })[0].decision;
    System.debug('DISCOUNT ' + pct + '% -> ' + d.status + ' | ' + d.message);
    Database.rollback(sp);
}
