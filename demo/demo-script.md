# Demo script: Deal Room with Slackbot + Salesforce MCP

About 12 minutes. Each scene proves one idea from the theory section, so say the link out loud.

Copy the prompts exactly. Slackbot is an AI model, so its wording changes between runs, but exact record names and picklist values keep the results consistent.

---

## Before you go on stage

- [ ] Reset the Salesforce data: `sf apex run --file salesforce/seed-demo-data.apex --target-org dealroom-demo`
- [ ] Delete the Slackbot replies and test messages left in `#deal-universal-containers` from rehearsals. Keep the seed messages.
- [ ] Start a new Slackbot conversation so old rehearsal chats don't show.
- [ ] Turn the Slackbot task for scene 3 on.
- [ ] Open two windows: Slack (the sandbox) and Salesforce, on the **Universal Containers - Platform Expansion** opportunity.
- [ ] Turn on Do Not Disturb, close other apps, and zoom Slack to about 125%.
- [ ] Have the backup video ready to play.

---

## Scene 0 (optional, 1 min): Slackbot on its own

**Prompt to Slackbot:**
> Summarise the latest discussion in #deal-universal-containers.

**Expected:** a summary of the Slack conversation only.

**Say:** "Slackbot already understands our conversations. But the deal facts (stage, amount, close date, tasks) live in Salesforce. Let's connect the two."

---

## Scene 1 (4 min): Prepare. The agent combines CRM and conversation

**Prompt to Slackbot:**
> Prep me for my pricing call with Universal Containers. Use the Universal Containers - Platform Expansion opportunity in Salesforce, its contact roles and open tasks, and the discussion in #deal-universal-containers. Give me the deal status, who's involved, the top risks, and three talking points.

**Expected:**
- Deal status: Proposal/Price Quote, $250,000, closes in about 3 weeks.
- People: Priya Sharma (Decision Maker), Tom Becker (Economic Buyer), Dana Lee (Technical Buyer).
- Risks: about 15% over budget, Vantix about 20% cheaper, security questionnaire due in 2 days, liability cap redlines.
- Talking points: the 3-year option with up to 10% off, offline mode (which Vantix lacks), SSO and SOC 2 Type II ready.

**Say:** "Slackbot used the Salesforce SObject Reads MCP server for the CRM data and Slack search for the conversation. It only sees what I'm allowed to see in both systems." *(Theory: context and grounding.)*

**If it misses Salesforce data:** ask "What does Salesforce say about the Universal Containers - Platform Expansion opportunity?" and continue.

---

## Scene 2 (4 min): Act. The agent updates Salesforce

**Prompt to Slackbot:**
> Update the Universal Containers - Platform Expansion opportunity in Salesforce: set Stage to Negotiation/Review and Next Step to "Send 3-year pricing with 10% discount". Then create a Salesforce task for me due next Tuesday with the subject "Send revised 3-year pricing to Tom Becker", related to that opportunity.

**Expected:** Slackbot uses the SObject Mutations MCP server. If it asks you to confirm, point that out: it's the human-in-control moment.

**Then switch to Salesforce** and refresh the opportunity:
- Stage is Negotiation/Review, and Next Step is updated.
- The new task appears under Activity.
- Last Modified By shows **your** name, because the change ran as you.

**Say:** "Admins decide who can use write tools, every change runs as the signed-in user, and Salesforce logs it." *(Theory: actions and guardrails.)*

**Trust shot (optional, 30 sec):** show the MCP server's **Permissions** tab in Slack admin, with read-only and write tools set separately.

---

## Scene 3 (3 min): Alert. The agent acts on its own

**Set up before the session** (Slackbot → **Tasks** → **Add task** → **Create with Slackbot**):
> When someone posts a new message in #deal-universal-containers about pricing, a competitor, or a delay, look up the Universal Containers - Platform Expansion opportunity in Salesforce and reply in that message's thread with: the current stage, amount and close date; why the new message matters for the deal; and one suggested next step.

**On stage, post this in #deal-universal-containers** (ideally from a teammate's account):
> Just heard from Tom: their CFO wants to push the decision to next quarter.

**Expected:** Slackbot replies in the thread with the deal status, the risk to the close date, and a next step.

**Follow-up prompt to Slackbot** (optional, closes the loop):
> Move the close date of the Universal Containers - Platform Expansion opportunity out by 30 days and set Next Step to "Executive sponsor call with Universal Containers CFO".

**Say:** "Nobody asked Slackbot anything. It noticed a risk in the conversation, checked the CRM, and told the team." *(Theory: proactive agents.)*

**Backup if the task doesn't trigger:** open the task in the **Tasks** tab and run it manually, or ask Slackbot directly: "Which risks in #deal-universal-containers affect the Universal Containers close date?"

**Limit:** Slack's help page says tasks run automatically up to 15 times, and you can always run them manually. Rehearse scene 3 sparingly.

---

## Close

**Say:** "Two MCP connections, Slack and Salesforce, and no code. Admins control the tools, the agent runs as me, and the team works with it in the same channel."
