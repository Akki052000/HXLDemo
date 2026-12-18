# Concept 1: No-code AI coworker with Slackbot Skills and Tasks

**Session title:** Your Team's AI Coworker: No-Code Slackbot Skills and Tasks on Top of Salesforce

**Idea:** teach Slackbot your sales process once (a **skill**), let it run on its own (a **task**), and share it with the whole team, or with the audience, in one link.

Based on Slack's help pages [Browse, share and create Slackbot skills](https://slack.com/help/articles/51448833927187-Browse-share-and-create-Slackbot-skills) and [Automate recurring tasks with Slackbot](https://slack.com/help/articles/56644676445715-Automate-recurring-tasks-with-Slackbot). The "CRM Drift Check" skill is inspired by the Drift skill in Slack's [shared skills roundup](https://slack.com/blog/news/slackbot-shareable-skills).

## What you need first

- [ ] Slack sandbox with Slackbot (done).
- [ ] Salesforce connected to Slack (done).
- [ ] **SObject Reads** and **SObject Mutations** MCP servers added in Slack admin (Salesforce → MCP servers), with you allowed to use them.
- [ ] Demo data reset: `sf apex run --file salesforce/seed-demo-data.apex --target-org dealroom-demo`
- [ ] `#deal-universal-containers` has the seed messages from `slack/deal-acme-messages.md`, **plus messages 10 and 11** (they create the "drift" between Slack and Salesforce).

## How to create each skill

Slackbot → **Skills** tab → **Add skill** → **Create a skill** → **Build from scratch**. Then copy each field below into the form:

- **Name:** click "[New Skill]" and type the name.
- **Description:** Slackbot uses this to decide when to use the skill.
- **Apps:** click **Add** and pick the Salesforce MCP servers listed.
- **Steps:** add one step per numbered line.
- **Output:** the format Slackbot should return.

Click **Use skill** to test it.

---

## Skill 1: Deal Brief

**Name**
```
Deal Brief
```

**Description**
```
Prepares a one-page brief for a customer deal by combining the Salesforce opportunity with the deal's Slack channel. Use it when someone asks to prep for a customer call, catch up on a deal, or brief a teammate.
```

**Apps:** SObject Reads

**Steps**
```
1. Identify the deal. Find the open Salesforce opportunity by name, for example "Universal Containers - Platform Expansion". If several match or none match, list what you found and ask which one.
```
```
2. From Salesforce, get the stage, amount, close date, next step, competitor, contact roles (name, title, role), open tasks with due dates, and the next scheduled event.
```
```
3. Read the deal's Slack channel (named deal-<account>, for example #deal-universal-containers) for the last 30 days, including threads. Note customer concerns, budget and pricing, competitors, security and legal items, and decisions.
```
```
4. Use only facts from Salesforce and Slack. If something is missing, write "Not found" instead of guessing. Label each fact with its source: Salesforce or Slack.
```
```
5. Write the brief in the output format, keep it to one screen, and post a link to it in the deal channel.
```

**Output**
```
A canvas titled "Deal Brief: <opportunity name>" with these sections: Snapshot (stage, amount, close date, days to close), Buying committee, What the customer cares about, Top 3 risks with their source, Open tasks, Three talking points, Suggested next step.
```

---

## Skill 2: CRM Drift Check

**Name**
```
CRM Drift Check
```

**Description**
```
Compares what Salesforce says about a deal with what the team is saying in Slack, flags where they disagree, and offers to fix Salesforce. Use it before forecast calls or when someone asks whether the CRM is up to date.
```

**Apps:** SObject Reads, SObject Mutations

**Steps**
```
1. Identify the deal. Find the open Salesforce opportunity by name. If several match or none match, list what you found and ask which one.
```
```
2. From Salesforce, get the stage, amount, close date, next step, competitor and open tasks.
```
```
3. Read the deal's Slack channel for the last 30 days, including threads.
```
```
4. Compare them: the close date against any timeline mentioned in Slack, the amount against budget or pricing in Slack, the next step against the latest plan in Slack, the competitor, and any risks or blockers discussed in Slack that have no open Salesforce task.
```
```
5. List each mismatch with a number: the field, what Salesforce says, what Slack says (with a link to the message), and a suggested update. If there are no mismatches, say so.
```
```
6. Ask which numbered updates to apply. Do not change anything in Salesforce until the user replies with the numbers. Then apply only those updates and report exactly what changed.
```

**Output**
```
A message with a numbered table (Field, Salesforce says, Slack says, Suggested update), followed by: "Reply with the numbers you want me to apply in Salesforce."
```

---

## Skill 3: Log Deal Risk

**Name**
```
Log Deal Risk
```

**Description**
```
Turns a Slack message about a deal problem into a Salesforce follow-up task on the right opportunity, and confirms in the thread. Used by the 🚨 reaction task.
```

**Apps:** SObject Reads, SObject Mutations

**Steps**
```
1. Read the message that triggered the skill and its thread.
```
```
2. Work out which open opportunity it's about from the channel name (deal-universal-containers means Universal Containers) and the message text. If you're not sure, reply in the thread and ask instead of guessing.
```
```
3. Summarise the risk in one short sentence of no more than 80 characters.
```
```
4. Create a Salesforce task on that opportunity: Subject "Risk: <summary>", Priority High, Status Not Started, due date 2 business days from today, and a description with the message text, its author and a link to it.
```
```
5. Reply in the message's thread with the task subject, its due date, and one suggested next step.
```

**Output**
```
A short reply in the thread of the original message.
```

---

## Skill 4: Deal Health Check (HXL demo)

Makes Slackbot read the deal channel first, then show the Deal Scorecard card with the Slack highlights inside it.

**Name**
```
Deal Health Check
```

**Description**
```
Shows the Deal Scorecard for one customer deal, combining Salesforce with the deal's Slack channel. Use it when someone asks where a deal stands, whether it is on track or will close this quarter, what is putting it at risk, or how to get ready for a customer or pricing call.
```

**Apps:** Deal Desk (the custom Salesforce MCP server)

**Steps**
```
1. Identify the account and deal from the request. The deal's Slack channel is named deal- followed by the account's short name, for example #deal-universal-containers for Universal Containers.
```
```
2. Read that channel for the last 30 days, including threads. Pick the 3 to 5 most important points about price, competitors, budget, risks, decisions and timeline. Write each as one short line that starts with who said it and when, for example "Raj, today: Tom says Vantix is 20% lower".
```
```
3. Call the Deal Desk Get Deal Health tool with the opportunity name, the highlights in slackHighlights (one per line), and the channel name in slackChannel.
```
```
4. Show the card the tool returns. Below it, add at most two sentences that answer the user's question. Don't repeat the card's numbers and never invent numbers.
```

**Output**
```
The Deal Scorecard card from the Get Deal Health tool, followed by at most two sentences.
```

**Turn the Deal Brief skill off during the HXL demo.** Its description also covers call prep, so Slackbot could pick it instead of this one.

---

## Task A: 🚨 reaction logs a risk in Salesforce

Slackbot → **Tasks** → **Add task** → **Create with Slackbot**, then paste:
```
When anyone adds the :rotating_light: reaction to a message in #deal-universal-containers, use the Log Deal Risk skill on that message. Keep running until I stop it.
```
Review the draft Slackbot creates, check the trigger is **emoji reaction in #deal-universal-containers**, then click **Create task**.

## Task B: Monday drift check

```
Every Monday at 9:00 AM, use the CRM Drift Check skill for the Universal Containers - Platform Expansion opportunity and post the result in #deal-universal-containers. Keep running until I stop it.
```
On stage you'll run it manually from the **Tasks** tab instead of waiting for Monday.

Slack's help page says tasks can run automatically up to 15 times, and you can always run them manually. Rehearse sparingly.

## Skill set: Northpeak Sales Toolkit

Skills tab → **New skill** → **Create a skill set**:
- **Name:** `Northpeak Sales Toolkit`
- **Description:** `Deal brief, CRM drift check and risk logging for the sales team.`
- **Skills:** Deal Brief, CRM Drift Check, Log Deal Risk
- **Share** with `#deal-universal-containers`.

Optional: for each skill, use **three dots → Create external link** and put the links on your last slide, so the audience can add the skills to their own Slackbot. Check the admin setting allows external sharing in the sandbox, and remove any company-specific details from the skills first.
