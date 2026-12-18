# Demo script: Your Team's AI Coworker (Slackbot Skills and Tasks)

About 12 minutes, no code on stage. Each scene shows one idea: **teach it once, catch problems, automate it, share it.**

## Before you go on stage

- [ ] Reset Salesforce: `sf apex run --file salesforce/seed-demo-data.apex --target-org dealroom-demo`
- [ ] In `#deal-universal-containers`, delete replies left over from rehearsals. Keep seed messages 1–11.
- [ ] Turn Task A (🚨 reaction) on. Check Task B (Monday drift check) is there.
- [ ] Start a new Slackbot conversation.
- [ ] Open Salesforce on the **Universal Containers - Platform Expansion** opportunity, on the **Activity** tab.
- [ ] Have the backup video ready.

---

## Scene 1 (3 min): Teach Slackbot once

**Show:** the **Deal Brief** skill in the Skills tab: description, apps (Salesforce), steps and output. Point out that it's written in plain English.

**Prompt to Slackbot:**
> Prep me for my call with Universal Containers.

**Expected:** Slackbot picks the Deal Brief skill on its own and creates a canvas: snapshot, buying committee, what Universal Containers cares about, top risks labelled Salesforce or Slack, open tasks, talking points and next step.

**Say:** "I didn't write a long prompt. My team wrote the process once as a skill, and now everyone gets the same brief, in the same format, every time."

---

## Scene 2 (3 min): Catch the drift between Salesforce and Slack

**Prompt to Slackbot:**
> Is Salesforce up to date for the Universal Containers deal?

**Expected:** the **CRM Drift Check** skill returns a numbered table, for example:

| # | Field | Salesforce says | Slack says | Suggested update |
|---|---|---|---|---|
| 1 | Close date | 3 January | Decision committee meets end of January | Move to 31 January |
| 2 | Amount | $250,000 | Budget capped at $215K | Review pricing, or add a note |
| 3 | Open tasks | None for legal | Liability cap redlines | Add a task for legal review |

**Then reply:**
> Apply 1 and 3.

**Switch to Salesforce** and refresh: the close date has moved, and a new legal task appears under Activity.

**Say:** "Every sales team has this problem: the CRM says one thing and the conversation says another. Slackbot finds the gaps, but it changes nothing until a human says which fixes to apply."

---

## Scene 3 (3 min): Automate it with a task

**Post in `#deal-universal-containers`** (ideally from a teammate's account):
> Heads up: Universal Containers' CFO wants a second security review before signing.

**Add the 🚨 reaction** to that message.

**Expected:** within a minute, Slackbot replies in the thread: "Logged in Salesforce: Risk: CFO wants a second security review, due <date>", plus a suggested next step. Refresh Salesforce to show the new high-priority task.

**Say:** "Nobody opened Salesforce and nobody wrote a prompt. One emoji from anyone on the team, and the risk is tracked in the CRM."

**Then show the Tasks tab:** Task B runs the drift check every Monday, so the CRM is cleaned up before every forecast call.

---

## Scene 4 (2 min): Share it

**Show:** the **Northpeak Sales Toolkit** skill set, shared with `#deal-universal-containers`, so every new rep gets all three skills on day one.

**Final slide:** links or QR codes so the audience can add the skills to their own Slackbot (if external sharing is allowed).

**Say:** "Skills are how a team's best practices spread. Build them once, share them in a link, and everyone's Slackbot works the way your best rep works."

---

## Close (1 min)

**Say:** "Skills teach Slackbot your process. Tasks make it run on its own. Salesforce keeps the record, with your permissions. And all of it was built with no code."

---

## If something goes wrong

| Problem | Fallback |
|---|---|
| Slackbot doesn't pick the skill | Click **Skills** above the message box and add the skill to the prompt |
| Drift check finds different mismatches | That's fine. Walk through what it found, and check messages 10 and 11 are in the channel |
| 🚨 task doesn't fire | Open Task A in the Tasks tab and run it manually, or ask "Log this as a deal risk" in the thread |
| Salesforce update fails | Check SObject Mutations is added in Slack admin and you're allowed to use write tools |
