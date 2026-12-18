# #deal-universal-containers seed messages

Post these in `#deal-universal-containers`, in order, once. Slackbot uses this conversation as the "real story" behind the Salesforce data.

**Who posts:** each message has a suggested author. If you're the only person in the sandbox, post them all yourself. They're written so they make sense from anyone, and Slackbot reads the content, not the author.

**Dates:** the messages avoid words like "tomorrow" or "this week", because you'll post them days before the event. Salesforce holds the dates, and the data script resets them every time you run it.

**Threads:** messages marked *(thread reply)* go in the thread of the message above them. That checks that Slackbot reads threads too.

---

**1. You (Account Executive)**
> Kicking off the Universal Containers platform expansion. Priya Sharma (VP Operations) is our champion. Their goal is to roll out to all 4 plants before the Q2 plant shutdown.

**2. Raj Mehta (Solutions Engineer)**
> Security discovery call with Dana Lee (CISO) went well. Her hard requirements are SAML SSO and our SOC 2 Type II report. She's sending a security questionnaire and needs it back quickly.

**3. You**
> Proposal v2 is out: $250K per year on a 1-year term. Priya liked it. Tom Becker (Head of Procurement) says it's about 15% over the budget they set.

**4. You**
> Heads up: Tom mentioned Vantix quoted them roughly 20% lower.

**4a. Raj Mehta** *(thread reply on message 4)*
> Vantix has no offline mode for the plant floor. Priya told us offline mode is a must-have for her plants, so that's our strongest point.

**5. Mei Tan (Deal Desk)**
> For Universal Containers: deal desk can approve up to 10% off if they sign a 3-year term. Anything deeper needs VP approval.

**6. Raj Mehta**
> Universal Containers legal sent redlines on the liability cap. Our legal team says it's a standard ask and should take about a week to resolve.

**7. Sam Rivera (Sales Manager)**
> This is a top-3 deal for the quarter. Let's get an executive sponsor meeting with Priya before the pricing call.

**7a. You** *(thread reply on message 7)*
> Agreed. I'll set it up with Priya.

**8. You**
> Pricing call with Tom and Priya is booked. Plan: lead with the 3-year option and the offline mode story.

**9. Sam Rivera**
> Reminder for everyone: update your opportunities in Salesforce before the Friday forecast call.

*Messages 10 and 11 are for the Skills and Tasks concept. They create "drift": Slack now says something Salesforce doesn't.*

**10. Raj Mehta**
> Update from Priya: Universal Containers' decision committee now meets at the end of January, so they won't sign before then.

**11. You**
> Tom confirmed the budget is capped at $215K for this year. Anything above that needs their CFO.

*Messages 12 and 13 are the trigger for the HXL demo. Post them just before the first prompt, so the audience sees why the rep asks.*

**12. Raj Mehta**
> Tom just emailed: "Vantix came in about 20% lower. We need to be closer to $215K, or we'll have to consider them seriously."

**13. Sam Rivera**
> @Akash Universal Containers is half your quarter. Where do we really stand before tomorrow's call? Don't promise Tom anything you can't get approved.

---

## What Slackbot should pick up from this

| Topic | Detail | Where it comes from |
|---|---|---|
| Champion | Priya Sharma, wants offline mode and a Q2 go-live | Slack and Salesforce |
| Budget risk | Proposal is about 15% over budget | Slack |
| Competitor risk | Vantix is about 20% cheaper but has no offline mode | Slack |
| Security | SAML SSO and SOC 2 Type II required. Questionnaire due in 2 days | Slack and a Salesforce task |
| Legal | Liability cap redlines, about a week to resolve | Slack |
| Pricing lever | Up to 10% off for a 3-year term | Slack |
| Deal facts | $250K, Proposal/Price Quote, closes in about 3 weeks | Salesforce |
