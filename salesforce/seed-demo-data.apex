// Deal Room demo data for a free Salesforce Developer Edition org.
//
// What it creates (all dummy data, dates relative to today so the demo never goes stale):
//   4 accounts, 8 contacts, 5 opportunities, 7 contact roles,
//   calls, emails and open tasks, plus a past plant visit and tomorrow's pricing call.
//
// Expected Deal Scorecards right after a reset:
//   Universal Containers - Platform Expansion  At Risk 70   (the story deal, ~49% of pipeline)
//   Initech Systems - Data Migration       Healthy 90   (green contrast)
//   Umbrella Logistics - Fleet Rollout     Critical 25  (red contrast)
//   Globex Industries - Analytics Pilot    Healthy 90   (background pipeline)
//
// Safe to re-run: it first deletes the demo accounts and their opportunities (and with them
// their contacts, tasks, events and any discount approval tasks). Re-run it before every
// rehearsal and on the morning of the event.
//
// Always run it with an explicit target org, never your default org:
//   sf apex run --file salesforce/seed-demo-data.apex --target-org dealroom-demo
// Needs the deal-desk project deployed (Competitor, Slack Channel fields) and the
// Deal_Desk_Agent permission set assigned to you.

class DemoSeedException extends Exception {}

// Guard: stop unless this is a Developer Edition org. This blocks production,
// sandbox and work orgs even if the wrong --target-org is passed by mistake.
Organization org = [SELECT Name, OrganizationType, IsSandbox FROM Organization LIMIT 1];
if (org.IsSandbox || org.OrganizationType != 'Developer Edition') {
    throw new DemoSeedException(
        'Stopped: this script only runs in a Developer Edition org. Current org: '
        + org.Name + ' (' + org.OrganizationType + ', sandbox = ' + org.IsSandbox + ')'
    );
}

Date today = Date.today();

// 1. Remove earlier demo data. Opportunities go first, because Salesforce won't
//    delete an account that still has a Closed Won opportunity.
Set<String> demoAccountNames = new Set<String>{ 'Universal Containers', 'Globex Industries', 'Initech Systems', 'Umbrella Logistics',
    // Earlier names of the main demo account, so old copies are cleaned up too
    'Acme Corporation', 'Summit Retail Group', 'Summit Retail Group:' };
delete [SELECT Id FROM Opportunity WHERE Account.Name IN :demoAccountNames];
delete [SELECT Id FROM Account WHERE Name IN :demoAccountNames];

// 2. Accounts
Account acme = new Account(
    Name = 'Universal Containers', Type = 'Customer - Direct', Industry = 'Manufacturing',
    AnnualRevenue = 850000000, NumberOfEmployees = 12000, Website = 'https://universalcontainers.example.com', BillingCity = 'Chicago',
    Description = 'Shipping container manufacturer with 4 plants. Support customer since 2023. '
        + 'Now evaluating the full platform for all plants before their Q2 shutdown.'
);
Account globex = new Account(
    Name = 'Globex Industries', Type = 'Prospect', Industry = 'Retail',
    AnnualRevenue = 320000000, NumberOfEmployees = 4500, Website = 'https://globex.example.com', BillingCity = 'Austin'
);
Account initech = new Account(
    Name = 'Initech Systems', Type = 'Prospect', Industry = 'Technology',
    AnnualRevenue = 150000000, NumberOfEmployees = 1800, Website = 'https://initech.example.com', BillingCity = 'Seattle'
);
Account umbrella = new Account(
    Name = 'Umbrella Logistics', Type = 'Prospect', Industry = 'Transportation',
    AnnualRevenue = 210000000, NumberOfEmployees = 2600, Website = 'https://umbrella.example.com', BillingCity = 'Denver'
);
insert new List<Account>{ acme, globex, initech, umbrella };

// 3. Contacts
Contact priya = new Contact(AccountId = acme.Id, FirstName = 'Priya', LastName = 'Sharma', Title = 'VP Operations',
    Email = 'priya.sharma@universalcontainers.example.com', Description = 'Champion. Cares most about plant-floor offline mode and a Q2 go-live.');
Contact tom = new Contact(AccountId = acme.Id, FirstName = 'Tom', LastName = 'Becker', Title = 'Head of Procurement',
    Email = 'tom.becker@universalcontainers.example.com', Description = 'Owns the budget. Pushing for a lower price.');
Contact dana = new Contact(AccountId = acme.Id, FirstName = 'Dana', LastName = 'Lee', Title = 'Chief Information Security Officer',
    Email = 'dana.lee@universalcontainers.example.com', Description = 'Must approve security. Requires SAML SSO and a SOC 2 Type II report.');
Contact marcus = new Contact(AccountId = globex.Id, FirstName = 'Marcus', LastName = 'Chen', Title = 'Director of Analytics',
    Email = 'marcus.chen@globex.example.com');
Contact sofia = new Contact(AccountId = initech.Id, FirstName = 'Sofia', LastName = 'Alvarez', Title = 'CTO',
    Email = 'sofia.alvarez@initech.example.com');
Contact ken = new Contact(AccountId = initech.Id, FirstName = 'Ken', LastName = 'Wu', Title = 'VP Finance',
    Email = 'ken.wu@initech.example.com');
Contact lena = new Contact(AccountId = initech.Id, FirstName = 'Lena', LastName = 'Park', Title = 'IT Architect',
    Email = 'lena.park@initech.example.com');
Contact marco = new Contact(AccountId = umbrella.Id, FirstName = 'Marco', LastName = 'Diaz', Title = 'COO',
    Email = 'marco.diaz@umbrella.example.com');
insert new List<Contact>{ priya, tom, dana, marcus, sofia, ken, lena, marco };

// 4. Opportunities (Competitor and Slack Channel come from the deal-desk project)
Opportunity acmeExpansion = new Opportunity(
    AccountId = acme.Id, Name = 'Universal Containers - Platform Expansion', Type = 'Existing Customer - Upgrade',
    StageName = 'Proposal/Price Quote', Amount = 250000, CloseDate = today.addDays(21), LeadSource = 'Partner Referral',
    Competitor__c = 'Vantix', Slack_Channel__c = 'deal-universal-containers',
    NextStep = 'Send revised pricing after the security review',
    Description = 'Roll out the full platform to all 4 Universal Containers plants. Proposal v2 sent: $250K per year on a 1-year term.'
);
Opportunity acmeRenewal = new Opportunity(
    AccountId = acme.Id, Name = 'Universal Containers - Support Renewal', Type = 'Existing Customer - Upgrade',
    StageName = 'Closed Won', Amount = 40000, CloseDate = today.addDays(-60)
);
Opportunity globexPilot = new Opportunity(
    AccountId = globex.Id, Name = 'Globex Industries - Analytics Pilot', Type = 'New Customer',
    StageName = 'Qualification', Amount = 80000, CloseDate = today.addDays(45),
    Slack_Channel__c = 'deal-globex', NextStep = 'Confirm pilot scope with Marcus'
);
Opportunity initechMigration = new Opportunity(
    AccountId = initech.Id, Name = 'Initech Systems - Data Migration', Type = 'New Customer',
    StageName = 'Negotiation/Review', Amount = 120000, CloseDate = today.addDays(10),
    Slack_Channel__c = 'deal-initech', NextStep = 'Final contract review with Sofia'
);
Opportunity umbrellaRollout = new Opportunity(
    AccountId = umbrella.Id, Name = 'Umbrella Logistics - Fleet Rollout', Type = 'New Customer',
    StageName = 'Proposal/Price Quote', Amount = 60000, CloseDate = today.addDays(-5),
    Competitor__c = 'RouteWise', Slack_Channel__c = 'deal-umbrella', NextStep = 'Send revised proposal to Marco'
);
insert new List<Opportunity>{ acmeExpansion, acmeRenewal, globexPilot, initechMigration, umbrellaRollout };

// 5. Buying committees
insert new List<OpportunityContactRole>{
    new OpportunityContactRole(OpportunityId = acmeExpansion.Id, ContactId = priya.Id, Role = 'Decision Maker', IsPrimary = true),
    new OpportunityContactRole(OpportunityId = acmeExpansion.Id, ContactId = tom.Id, Role = 'Economic Buyer'),
    new OpportunityContactRole(OpportunityId = acmeExpansion.Id, ContactId = dana.Id, Role = 'Technical Buyer'),
    new OpportunityContactRole(OpportunityId = initechMigration.Id, ContactId = sofia.Id, Role = 'Decision Maker', IsPrimary = true),
    new OpportunityContactRole(OpportunityId = initechMigration.Id, ContactId = ken.Id, Role = 'Economic Buyer'),
    new OpportunityContactRole(OpportunityId = initechMigration.Id, ContactId = lena.Id, Role = 'Technical Buyer'),
    new OpportunityContactRole(OpportunityId = umbrellaRollout.Id, ContactId = marco.Id, Role = 'Decision Maker', IsPrimary = true)
};

// 6. Calls, emails and tasks
insert new List<Task>{
    // Universal Containers: the story behind the deal
    new Task(WhatId = acmeExpansion.Id, WhoId = dana.Id, TaskSubtype = 'Call', CallType = 'Outbound', CallDurationInSeconds = 1800,
        Subject = 'Discovery call with Dana Lee (security requirements)', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-12),
        Description = 'Dana requires SAML SSO and our SOC 2 Type II report before she approves.'),
    new Task(WhatId = acmeExpansion.Id, WhoId = priya.Id, TaskSubtype = 'Email',
        Subject = 'Email from Priya Sharma: offline mode is a must', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-6),
        Description = 'Offline mode on the plant floor is a must-have for all 4 plants. The Q2 go-live date is fixed.'),
    new Task(WhatId = acmeExpansion.Id, WhoId = priya.Id, TaskSubtype = 'Email',
        Subject = 'Email to Priya Sharma: proposal v2', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-5),
        Description = 'Proposal v2: $250K per year on a 1-year term. Priya was positive. Tom flagged the budget.'),
    new Task(WhatId = acmeExpansion.Id, WhoId = tom.Id, TaskSubtype = 'Call', CallType = 'Inbound', CallDurationInSeconds = 720,
        Subject = 'Call with Tom Becker: pricing pushback', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-3),
        Description = 'Tom says we are about 15% over budget and Vantix quoted about 20% lower. Asked about 3-year options.'),
    new Task(WhatId = acmeExpansion.Id, WhoId = dana.Id,
        Subject = 'Complete security questionnaire for Dana Lee', Status = 'Not Started', Priority = 'High',
        ActivityDate = today.addDays(2)),
    new Task(WhatId = acmeExpansion.Id, WhoId = priya.Id,
        Subject = 'Schedule executive sponsor meeting with Priya Sharma', Status = 'Not Started', Priority = 'Normal',
        ActivityDate = today.addDays(7)),

    // Initech: a healthy deal in its last mile
    new Task(WhatId = initechMigration.Id, WhoId = sofia.Id, TaskSubtype = 'Call', CallType = 'Outbound', CallDurationInSeconds = 900,
        Subject = 'Call with Sofia Alvarez: contract review', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-2),
        Description = 'Sofia is happy with the scope. Legal review of the final contract is the last step.'),
    new Task(WhatId = initechMigration.Id, WhoId = sofia.Id,
        Subject = 'Send final contract to Sofia Alvarez', Status = 'Not Started', Priority = 'High',
        ActivityDate = today.addDays(2)),

    // Umbrella: a deal that slipped
    new Task(WhatId = umbrellaRollout.Id, WhoId = marco.Id, TaskSubtype = 'Call', CallType = 'Outbound', CallDurationInSeconds = 600,
        Subject = 'Call with Marco Diaz: proposal feedback', Status = 'Completed', Priority = 'Normal',
        ActivityDate = today.addDays(-20),
        Description = 'Marco wants route optimisation included. RouteWise bundles it for free.'),
    new Task(WhatId = umbrellaRollout.Id, WhoId = marco.Id,
        Subject = 'Send revised proposal to Marco Diaz', Status = 'Not Started', Priority = 'Normal',
        ActivityDate = today.addDays(-4))
};

// 7. Meetings: a past plant visit, and tomorrow's pricing call (the call Akash prepares for)
DateTime visitStart = DateTime.newInstance(today.addDays(-9), Time.newInstance(11, 0, 0, 0));
DateTime callStart = DateTime.newInstance(today.addDays(1), Time.newInstance(10, 0, 0, 0));
insert new List<Event>{
    new Event(WhatId = acmeExpansion.Id, WhoId = priya.Id, Subject = 'Plant visit with Priya Sharma',
        StartDateTime = visitStart, EndDateTime = visitStart.addMinutes(120), Location = 'Universal Containers Chicago plant',
        Description = 'Connectivity drops in 2 of the 4 plants, so offline mode is critical.'),
    new Event(WhatId = acmeExpansion.Id, WhoId = tom.Id, Subject = 'Pricing call with Universal Containers',
        StartDateTime = callStart, EndDateTime = callStart.addMinutes(30), Location = 'Video call',
        Description = 'Attendees: Tom Becker (Procurement), Priya Sharma (VP Operations).')
};

System.debug('Deal Room demo data created in ' + org.Name
    + '. Main opportunity Id: ' + acmeExpansion.Id
    + ', close date: ' + acmeExpansion.CloseDate);
