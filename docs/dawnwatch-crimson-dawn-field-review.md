# Crimson Dawn field paths

- Open Rally > Patrols with `/dw patrols`. Officers publish Crimson Path PvE or gold-farming assignments. Officers set the goal, orders, level range and expiration.
- New patrol rewards scale by level: 1–19 earns 5 points, 20–29 earns 10, 30–39 earns 15, 40–49 earns 20, 50–54 earns 25, and 55–60 earns 30. Presets use their suggested minimum; custom PvE, gold, destination, and Overlord patrols use their configured minimum. PvP campaigns have officer-configured rewards. Published patrols keep their recorded rewards.
- Members submit a completion report. Describe the PvE objective completed, the route and gold earned, or the contribution at an Overlord objective. Dawnwatch can record a visit when the client exposes reliable coordinates. Officers judge contribution and gold-farming claims in Officers > Field Reviews (`/dw fieldreviews`).
- PvE, gathering, gold farming and destination visits award Crimson Points. PvP and Overlord-only assignments award Dawn Points. Custom assignments with both legs divide the total evenly, with any odd point going to Dawn. To publish a custom mixed assignment, select **Includes a PvE leg**, describe it in the orders, and review the member's report on both legs.
- Rally > Guild Leaderboard (`/dw leaderboard`) displays both balances and ranks current guild characters by total, Crimson or Dawn Points. Each approved assignment pays once per character. Equal scores share a rank.

## Live review

Install the branch on two guild clients. Publish a Crimson Path assignment, submit a report, approve it on the other client, and compare the leaderboard after reload. Repeat with a standalone report for an Overlord objective.

## Draft patrol routes

Rally > Patrols > Start Patrol has five Starter Patrols and ten Kalimdor PvE proposals. Each supplies draft rally, creature and regroup pins. Officers can adjust the rally on the route's zone map. Check the draft locations and creatures in the Forever client before selecting **Confirmed in Forever** and publishing.

Use Rally > Overlord Reports (`/dw overlordreport`) to enter the zone, objective name, and a description of what you completed. The form works without an assigned patrol or an Overlord addon connection. An officer can approve it for 25 Dawn Points, once per character and objective per UTC day.

Members pick a published patrol and click **Start Patrol**. Dawnwatch opens its numbered map pins, using OpenMap when available. **My Patrol** shows the kill goal and progress, and **Show Objective on Map** focuses the creature pin. For a new preset, readable kills attributed to the player's party or raid count toward the goal. Dawnwatch submits the report as soon as the required counts are reached. An officer still reviews the report before awarding points.

For custom PvE kill patrols, enter a creature name or name fragment and a goal count. If WoW hides the creature or killer identity, players can submit a manual completion note. The full combat log is restricted by WoW Forever; this feature uses the standalone PARTY_KILL event.

Paths & Promotions shows approved Starter Patrols as participation evidence and progress on configured promotion requirements. Officers can add the Overlord criterion to a promotion step in Paths Setup. The default Crimson Guard to Dawn Rider requirements are unchanged. Reporting the same objective again does not add a distinct objective. Promotion remains an officer action.

Map reference for the draft routes: [ForeverDB world map](https://foreverdb.net/help/world-map). The draft positions and creature availability need a live WoW Forever check.

Assignments, reports and reviews are kept for 90 days after closing or expiry, submission, and review, respectively. The leaderboard counts Crimson Points and Dawn Points approved in the last 90 days.
