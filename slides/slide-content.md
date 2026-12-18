# Slide content and speaker notes

Session: **The UI Is the AI: Salesforce Cards Inside Slackbot with HXL**

| # | Slide | Time |
|---|---|---|
| 1 | The problem | 2 min |
| 2 | How we solve it | 2 min |
| 3 | What is HXL? | 2 min |
| 4 | How HXL works | 3 min |
| 5 | Custom Lightning Types | 3 min |
| 6 | Building widgets (HXL tools) | 2 min |
| 7 | Slack configuration | 3 min |

The live demo follows slide 2 or slide 7, depending on whether you show first or explain first.

---

## Slide 1: The problem

**Headline:** Slack is connected to Salesforce. The answers are still paragraphs.

**Context line:** Since Slackbot became an MCP client, it can read Salesforce. But it answers like a chatbot: in text.

| # | Problem with text answers | What the rep has to do |
|---|---|---|
| 1 | **The key fact is buried** | Read the whole paragraph to find out whether the deal is OK |
| 2 | **Numbers have no context** | Work out alone whether $250,000 is big, safe or at risk |
| 3 | **No priorities** | Decide which of six risks matters and what to do first |
| 4 | **Sources are scattered** | Ask again for calls, again for emails, again for the Slack thread |
| 5 | **No next step to click** | Type another prompt, or open Salesforce to act |
| 6 | **Different every time** | Can't scan it, compare deals or share a standard view with the team |

**One line:** Connected isn't the same as usable.

**Visual:** a real Slackbot text answer about the Universal Containers deal, taken with the standard Salesforce MCP connection. Highlight the one sentence that matters.

**Speaker notes:**
"In the last session you saw Slackbot connect to Salesforce through MCP. That part works. So let's use it. Meet Akash, an account executive at Northpeak Software. It's 9 PM, and tomorrow at 10 he has the pricing call for Universal Containers, the biggest deal of his quarter. Tom from Universal Containers just said Vantix is 20% cheaper. Sam, his VP, wants to know where the deal really stands.
He asks Slackbot, and here's the answer. [Pause.] It's correct. It's also a paragraph. Somewhere in here is whether he should worry, what to fix first and what to say tomorrow. To get the full picture he asks again for calls, again for emails, again for what the team said in Slack. Then he opens Salesforce anyway to do something about it.
The connection is solved. The experience isn't."

---

## Slide 2: How we solve it

**Headline:** One intuitive card instead of a paragraph

| Problem | Card element that solves it | Universal Containers example |
|---|---|---|
| Key fact buried | **Badge and score at the top** | At Risk · 70 |
| Numbers without context | **KPI tiles with captions** | $187,500 weighted (at 75%) · 49% of pipeline · closes in 21 days |
| No priorities | **What to work on, ranked by points** | Security questionnaire +10 · Vantix comparison +20 · "Do these to reach 100" |
| Sources scattered | **Recent activity + From Slack, in one card** | 2 calls, 2 emails, a plant visit, tomorrow's call, and what Raj and Sam said |
| No next step | **Buttons that act** | Request 10% with a 3-year term · Draft follow-up · Open in Salesforce |
| Different every time | **Same layout for every deal** | Green Initech, amber Universal Containers, red Umbrella |

**And for decisions, a second card:** the **Deal Desk Decision** card turns "can I give 15%?" into list price, discount in dollars, net price, contract value and the policy limit.

**Built with:** Salesforce **HXL** (Headless Experience Layer) for the card, a custom MCP server and Apex tools for the data and rules, and Slackbot to show it.

**Tagline:** Same data. One look instead of five prompts.

**Visual:** the text answer from slide 1 next to the Universal Containers Deal Scorecard.

**Speaker notes:**
"Here's the same question, answered with a card. In two seconds Akash sees At Risk, 70. The tiles tell him this deal is nearly half his pipeline. The 'What to work on' list tells him the real blocker is the security questionnaire, not price, and how many points each fix is worth. His calls, emails and what the team said in Slack are all in one place. And the next step is a button, not another prompt.
Every deal gets the same layout, so he can tell a healthy deal from a critical one at a glance. The technology behind this is Salesforce's Headless Experience Layer, HXL. Let's look at what it is."

---

## Slide 3: What is HXL?

**Headline:** Headless Experience Layer: a real UI for AI agents, defined once

- Part of **Salesforce Headless 360** (April 2026). Headless 360 exposes Salesforce as APIs, MCP tools and CLI commands. HXL adds the **experience**.
- You describe a card **once, in declarative JSON**. No HTML, CSS or React.
- About **20 ready-made components**: text, badges, progress bars, tables, Markdown, callouts, collapsible sections, rows, columns and buttons.
- Buttons can **send a message to the agent** or **open a link**.
- **Renders natively** in Agentforce and in MCP clients that support MCP Apps: **Slackbot, Claude and ChatGPT**. Salesforce's Trailhead also lists Microsoft Teams.
- **Status:** beta since August 2026. Needs API version 67.0 or later, and **Headless Experience Layer Settings** turned on in Setup.

**Quote:** "Here, the UI is the AI." (Marc Benioff, Claudeforce announcement, August 2026)

**Visual:** one card with arrows to the Slackbot, Claude, ChatGPT and Agentforce logos.

**Speaker notes:**
"HXL stands for Headless Experience Layer. In April, Salesforce announced Headless 360: everything in Salesforce available as an API, an MCP tool or a command, so agents can use it without opening Salesforce. But agents still answered in text. HXL fills that gap. You describe a card once in JSON, from about twenty components, and each app draws it in its own style: Slackbot, Claude, ChatGPT or Agentforce.
It's beta, which is why most people haven't seen it running yet. And notice the buttons: they don't write data. They send a message back to the agent, which matters a lot for safety."

---

## Slide 4: How HXL works

**Headline:** From a question to a card in six steps

1. The rep asks Slackbot: "Where do we stand on Universal Containers?"
2. Slackbot reads `#deal-universal-containers` and calls the **Get Deal Health** tool on our **Deal Desk MCP server**.
3. Salesforce runs the **Apex tool as the rep**, with their permissions, sharing and field security.
4. The tool returns the data, and the server tells Slackbot **"this tool has a card"**.
5. A **Custom Lightning Type** maps each data field onto the card.
6. **Slackbot draws the card.** Clicking a button sends a new request, and the cycle repeats.

**The five layers:**
```
5  Surface        Slackbot · Claude · ChatGPT · Agentforce     draws the card
4  Delivery       Custom MCP server: tool ──▶ card link         serves tools and cards
3  Presentation   Widget: layout JSON + inputs                  what it looks like
2  Contract       Custom Lightning Types + renderer             which data goes where
1  Data & logic   Apex action, runs as the signed-in user       facts and rules
```

**Key message:** data, rules and permissions stay in Salesforce. Slack only draws the result.

**Speaker notes:**
"Under the hood there are five layers. At the bottom, an Apex action calculates the facts and applies the rules, running as the person who asked, so they never see data they couldn't see in Salesforce. Above it, a Custom Lightning Type, which I'll explain next, connects that data to the card. The widget is the layout, pure JSON. The MCP server delivers the tool and tells Slackbot it has a card. And Slackbot draws it.
The important part for your security team: Slack never decides anything. It draws what Salesforce returned. And when you click a button, the request goes back through the same tool and the same rules."

---

## Slide 5: Custom Lightning Types

**Headline:** The contract between your data and your card

**Visual:** Apex action (the data) ─▶ **Custom Lightning Type** ◀─ Widget (the layout). Below it: Agentforce uses one type, MCP clients use two.

- A **Custom Lightning Type** describes a data shape (`schema.json`) and how to show it (`renderer.json`).
- **Agentforce** reads the Apex output directly, so it needs **one type**.
- **MCP clients** (Slackbot, Claude, ChatGPT) get the result inside an envelope, so they need **two types**:

| Type | Our file | Role |
|---|---|---|
| Payload | `dealHealthOutputValues/schema.json` | Points to the Apex output class `DealHealthSummary` |
| Result wrapper | `dealHealthResult/schema.json` + `renderer.json` | The envelope: `actionName`, `isSuccess`, `outputValues`. Only this type has a renderer |

**The mapping in `renderer.json`:**
```json
"healthScoreLabel":    "{!$attrs.outputValues.summary.healthScoreLabel}",
"weightedAmountLabel": "{!$attrs.outputValues.summary.weightedAmountLabel}",
"suggestion1Text":     "{!$attrs.outputValues.summary.suggestion1Text}"
```

**Lessons from building it:**
- The Apex output must be a top-level `global` class with `@AuraEnabled` fields.
- Format in Apex, lay out in JSON: send "$187,500", not 187500.
- Once a widget is deployed, you can't remove a field from it. Plan your fields carefully.

**Speaker notes:**
"This is the piece people find confusing, so here's the simple version. The Apex action is the data. The widget is the layout. The Custom Lightning Type sits in the middle and says which piece of data goes where.
For Agentforce, one type is enough. For Slackbot, Claude and ChatGPT, the result arrives wrapped in an envelope, so you need two: one for the envelope and one for the data inside it. Only the envelope type gets the renderer file, and that's where you map, for example, the weighted value onto the 'Weighted value' tile.
Three lessons from building this: use a top-level global Apex class, do the formatting in Apex, and plan your fields, because Salesforce won't let you remove one from a deployed widget."

---

## Slide 6: Building widgets (HXL tools)

**Headline:** Four ways to build a widget

| Tool | Where | Best for | How it works |
|---|---|---|---|
| **HXL Widget Builder** (beta) | Salesforce Setup → Widgets → New Widget | Admins, low-code | Visual canvas. Start from a template, describe the widget to Agentforce, or add components yourself. Map a Custom Lightning Type's fields, preview other locales, then save and activate |
| **HXL Playground** | Browser: headlessexperiencelayer.com | Learning and prototyping | JSON editor with a live preview for each surface, plus templates and a component catalog. Copy the JSON into your project |
| **Agentforce Vibes** | VS Code | Developers | Generates the widget, Lightning type files and Apex from a prompt. Linking the tool to its card is still done in the MCP server metadata |
| **Salesforce CLI + JSON** (what we used) | Your Salesforce project | Repeatable, tested builds | Hand-written files in source control, deployed with Apex tests |

**Tips:**
- Playground work is saved in your browser, so copy the JSON into your project.
- Don't put real customer data in Playground share links.

**Speaker notes:**
"You don't have to write JSON by hand like I did. Salesforce gives you three ways in. Widget Builder, in Setup, is a visual canvas: start from a template or ask Agentforce to draft the card, then map your data and activate it. The HXL Playground is a website where you edit JSON and instantly see how it looks in each app, which is great for learning. And Agentforce Vibes in VS Code can generate the widget, the types and the Apex from a prompt.
We used plain files and the Salesforce CLI, because we wanted tests and source control. My advice: prototype in the Playground or Widget Builder, then keep the final version in your project."

---

## Slide 7: Slack configuration

**Headline:** A one-time admin setup, then a skill for the team

**Admin, once:**

| # | Where | Step |
|---|---|---|
| 1 | Slack: Tools & settings → Manage Salesforce organisations | Connect the Salesforce org and map users by email |
| 2 | Salesforce Setup → MCP Servers | Activate the custom **Deal Desk** server, with its tools linked to their cards |
| 3 | Slack: Organisation settings → Salesforce → MCP servers | **Add MCP Server → Deal Desk**, and choose who can use it |
| 4 | The server's **Permissions** tab (Enterprise plans) | Read-only tools (Get Deal Health) for everyone with access. Write tools (Request Discount) for selected people |

**For the team: a Slackbot skill**

**Deal Health Check** (Slackbot → Skills):
1. Find the deal's channel, for example `#deal-universal-containers`.
2. Read the last 30 days and pick 3–5 highlights.
3. Call the Deal Desk **Get Deal Health** tool with those highlights.
4. Show the card, plus at most two sentences.

**Optional task:** a 🚨 reaction on a message in `#deal-universal-containers` logs a risk in Salesforce, and it appears in the card's Recent activity with 💬.

**Good to know:**
- The card is **personal**: it appears in your own Slackbot conversation, built with your Salesforce access.
- Slackbot uses each person's own Slack and Salesforce permissions.
- You can try it for free: a Slack developer sandbox includes Slackbot at the Enterprise tier, and a Salesforce Developer Edition org is free.

**Speaker notes:**
"On the Slack side, an admin does four things once: connect the Salesforce org, activate the custom server in Salesforce, add it in Slack, and decide who can use which tools. Reading a scorecard is open to everyone with access. Requesting a discount can be limited to the sales team.
Then the team gets a skill. A skill is a saved process for Slackbot. Ours tells it to read the deal channel first, then call our tool with what it found, so the card shows Salesforce and Slack together.
And the card is personal by design: it shows only what you can see in both systems. That's the slide your security team will want a photo of."

---

## Sources

- [Introducing Salesforce Headless 360](https://www.salesforce.com/news/stories/salesforce-headless-360-announcement/) (April 2026)
- [Salesforce and Anthropic announce Claudeforce](https://www.salesforce.com/news/press-releases/2026/08/26/salesforce-and-anthropic-announce-claudeforce/) (August 2026)
- [HXL Playground](https://developer.salesforce.com/docs/platform/hxl/guide/playground.html) and [HXL Widget Builder](https://developer.salesforce.com/docs/platform/hxl/guide/hxl-builder.html) (Salesforce developer docs)
- [Deploy and manage multi-surface AI apps](https://trailhead.salesforce.com/content/learn/modules/unified-agentic-app-development-lifecycle/deploy-and-manage-apps-across-any-surface) (Trailhead, lists Microsoft Teams)
- [Connect Slackbot to Salesforce with MCP](https://slack.com/help/articles/52462858006675-Connect-Slackbot-to-Salesforce-with-MCP) and [Slackbot skills](https://slack.com/help/articles/51448833927187-Browse-share-and-create-Slackbot-skills) (Slack help)
- [Developer sandboxes](https://docs.slack.dev/tools/developer-sandboxes) (Slack docs)
