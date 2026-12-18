# Deal Room demo: Slackbot + Salesforce MCP

A no-code demo for a 30-minute Slack and Salesforce community session. Slackbot reads the deal conversation in Slack, reads and updates the deal in Salesforce through Salesforce's hosted MCP servers, and warns the team when a risk appears.

## Files

| File | What it's for |
|---|---|
| `README.md` | This setup guide |
| `salesforce/seed-demo-data.apex` | Creates the dummy Salesforce data. Re-run it to reset the demo |
| `slack/deal-acme-messages.md` | Messages to post in `#deal-universal-containers` |
| `demo/demo-script.md` | Prompts, expected results and talking points for each scene |

## Names used in the demo

- **Your company (the seller):** Northpeak Software. Slack domain `northpeak-dealroom.enterprise.slack.com`.
- **Customer:** Universal Containers. Priya Sharma (VP Operations, champion), Tom Becker (Head of Procurement), Dana Lee (CISO).
- **Competitor:** Vantix.
- **Teammates:** Raj Mehta (Solutions Engineer), Mei Tan (Deal Desk), Sam Rivera (Sales Manager).

## Rules

- Use only the dummy data in this folder. Don't use company orgs, client data or your company's Slack workspace.
- Always pass `--target-org dealroom-demo` to the Salesforce CLI. The script also refuses to run in anything other than a Developer Edition org.
- Use the **same email address** for the Slack sandbox and the Salesforce org, so Slack can map your accounts automatically.

---

## Phase 1: Slack developer sandbox (30 min)

- [ ] Join the [Slack Developer Program](https://api.slack.com/developer-program).
- [ ] **Provision Sandbox**: name `Northpeak Software`, domain `northpeak-dealroom`, authentication **Password-free**, event code blank, **empty sandbox** (not the template).
- [ ] Log in to the sandbox.
- [ ] **Go/no-go check 1:** Slackbot appears at the top of the sidebar (or under **More**) and replies to "Hello, what can you do?"
- [ ] Create a public channel `#deal-universal-containers`.
- [ ] Optional: invite 1 or 2 colleagues to play teammates. A sandbox allows up to 8 full members.

## Phase 2: Salesforce Developer Edition org (20 min)

- [ ] Sign up at [developer.salesforce.com/signup](https://developer.salesforce.com/signup) with the same email as the Slack sandbox. Verify the email and set a password.
- [ ] Note your My Domain URL: **Setup → My Domain → Current My Domain URL**. You need it to connect Slack.
- [ ] Log in from the terminal:
  ```bash
  sf org login web --alias dealroom-demo
  ```
- [ ] Load the demo data:
  ```bash
  cd ~/Desktop/SlackbotDealRoomDemo
  sf apex run --file salesforce/seed-demo-data.apex --target-org dealroom-demo
  ```
- [ ] Check it worked:
  ```bash
  sf data query --target-org dealroom-demo \
    --query "SELECT Name, StageName, Amount, CloseDate FROM Opportunity WHERE Account.Name = 'Universal Containers'"
  ```
  You should see **Platform Expansion** (Proposal/Price Quote, 250000) and **Support Renewal** (Closed Won).

## Phase 3: Connect Salesforce and Slack (30–60 min)

From Slack's help page [Connect Salesforce and Slack](https://slack.com/help/articles/30754346665747-Connect-Salesforce-and-Slack). The sandbox is an Enterprise org, so some menus may sit under **Organisation settings** rather than the workspace menu.

**Step 1, in Slack: request the connection**
- [ ] Click the workspace name, then **Tools & settings → Manage Salesforce organisations**.
- [ ] Click **Connect Salesforce org** and enter your My Domain URL.
- [ ] Account mapping field: **Email**. Leave **Automatic account mapping** on.
- [ ] Click **Request connection**, then **OK**.

**Step 2, in Salesforce: approve it**
- [ ] **Setup →** under Platform Tools, **Slack → Manage Slack connection**.
- [ ] Under User configuration, choose the mapping field (Email).
- [ ] Tick the terms box and click **Approve**.

**Step 3, in Slack: activate it**
- [ ] **Tools & settings → Manage Salesforce organisations**, then select the pending connection and click **Activate**.

- [ ] **Go/no-go check 2:** the connection shows as active, and your user appears on the **Users** tab. If not, add yourself with **Add individually**.

## Phase 4: Add the Salesforce MCP servers in Slack (20 min)

From Slack's help page [Connect Slackbot to Salesforce with MCP](https://slack.com/help/articles/52462858006675-Connect-Slackbot-to-Salesforce-with-MCP).

- [ ] Click the org name, then **Tools & settings → Organisation settings → Salesforce → MCP servers**.
- [ ] **Add MCP Server → SObject Reads → Add**. Review the tools, choose the workspace, set **Who can use** to yourself, and click **Connect**.
- [ ] Repeat for **SObject Mutations** (create and update).
- [ ] **Don't add SObject All or SObject Deletes**, so Slackbot can't delete records on stage.
- [ ] On each server's **Permissions** tab, set read-only tools to everyone with server access and write tools to only specific people (you). Take a screenshot for the trust slide.
- [ ] If no servers appear, or tool calls fail later: in Salesforce, go to **Setup → Quick Find "MCP Servers"** and turn on SObject Reads and SObject Mutations. They can take a couple of minutes to activate.

## Phase 5: Slack content (20 min)

- [ ] Post the messages from `slack/deal-acme-messages.md` in `#deal-universal-containers`, including the two thread replies.

## Phase 6: First test (15 min)

- [ ] **Go/no-go check 3:** ask Slackbot:
  > In Salesforce, what is the stage and amount of the Universal Containers - Platform Expansion opportunity?

  Expected: **Proposal/Price Quote** and **$250,000**. If Slackbot asks you to connect your Salesforce account, sign in.
- [ ] Create the scene 3 Slackbot task (the prompt is in `demo/demo-script.md`).
- [ ] Run each scene from `demo/demo-script.md` once.

## Phase 7: Rehearse

- [ ] Run the full demo 2–3 times, resetting the data before each run.
- [ ] Record a backup video of all scenes.

---

## Troubleshooting

| Problem | What to try |
|---|---|
| No Slackbot in the sidebar | Look under **More**. Check that Slackbot is turned on in the org's admin settings |
| Connection request fails | Check the My Domain URL. Slack notes that Salesforce IP restrictions can block the connection |
| Slackbot says it can't access Salesforce | Check your user mapping (Phase 3) and who can use the MCP server (Phase 4) |
| Updates fail | Check the write tool permissions on SObject Mutations, and that your Salesforce user can edit opportunities |
| Wrong stage value | Use the exact picklist value, such as `Negotiation/Review` |
| Data looks stale or changed by rehearsals | Re-run the seed script |
| Seed script says "Stopped" | You targeted the wrong org. Use `--target-org dealroom-demo` |
