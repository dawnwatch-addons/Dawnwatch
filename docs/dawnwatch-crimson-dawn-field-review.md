# Crimson Dawn field paths, uniforms and class themes

- Open Rally > Patrols with `/dw patrols`. Officers publish Crimson Path PvE or gold-farming assignments. Officers set the goal, orders, level range and expiration.
- New patrol rewards scale by level: 1–19 earns 5 points, 20–29 earns 10, 30–39 earns 15, 40–49 earns 20, 50–54 earns 25, and 55–60 earns 30. Presets use their suggested minimum; custom PvE, gold, destination, and Overlord patrols use their configured minimum. PvP campaigns have officer-configured rewards. Published patrols keep their recorded rewards.
- Members submit a completion report. Describe the PvE objective completed, the route and gold earned, or the contribution at an Overlord objective. Dawnwatch can record a visit when the client exposes reliable coordinates. Officers judge contribution and gold-farming claims in Officers > Field Reviews (`/dw fieldreviews`).
- PvE, gathering, gold farming and destination visits award Crimson Points. PvP and Overlord-only assignments award Dawn Points. Custom assignments with both legs divide the total evenly, with any odd point going to Dawn. To publish a custom mixed assignment, select **Includes a PvE leg**, describe it in the orders, and review the member's report on both legs.
- Rally > Guild Leaderboard (`/dw leaderboard`) displays both balances and ranks current guild characters by total, Crimson or Dawn Points. Each approved assignment pays once per character. Older approved awards are split when their original assignment is available. Equal scores share a rank.
- Character > Uniforms (`/dw uniforms`) has Scarlet Crusade-inspired cloth, leather, mail and plate proposals with the Guild Tabard, item sources and outfit links. In-game tabard rendering uses the game’s guild design when available. The browser preview may show a generic tabard.
- Settings > Look > Window style offers all nine named class themes and My class, which follows the current character. The palette applies after `/reload`. Keep Picture on Window style default to use the selected theme’s banner.

## Artwork

The eight new TGA banners live in `addons/Dawnwatch/Media` alongside the existing Rogue rooftops artwork. Built-in image generation created the source contact sheet. It used original dark medieval paintings, a dim left side for the hub labels, and a character on the right. The scenes were a bronze-red warrior, gold paladin, green hunter with wolf, storm shaman, violet warlock, ice mage, lantern-bearing priest and forest druid. The source tiles were packed into 1024 x 128 WoW banner textures.

## Live review

Install the branch on two guild clients. Publish a Crimson Path assignment, submit a report, approve it on the other client, and compare the leaderboard after reload. Repeat with a standalone report for an Overlord objective. View the tabard on a guilded character and inspect the class banner at both the smallest and usual window sizes.

## Draft patrol routes

Rally > Patrols > Start Patrol has five Starter Patrols and ten Kalimdor PvE proposals. Each supplies draft rally, creature and regroup pins. Officers can adjust the rally on the route's zone map. Check the draft locations and creatures in the Forever client before selecting **Confirmed in Forever** and publishing.

Use Rally > Overlord Reports (`/dw overlordreport`) to enter the zone, objective name, and a description of what you completed. The form works without an assigned patrol or an Overlord addon connection. An officer can approve it for 25 Dawn Points, once per character, objective and server day.

Older presets with an Overlord leg are archived. Officers can publish the PvE version from the same preset picker. Existing awards and submitted reports stay on record.

Members pick a published patrol and click **Start Patrol**. Dawnwatch opens its numbered map pins, using OpenMap when available. **My Patrol** shows the kill goal and progress, and **Show Objective on Map** focuses the creature pin. For a new preset, readable kills attributed to the player's party or raid count toward the goal. Dawnwatch submits the report as soon as the required counts are reached. An officer still reviews the report before awarding points.

For custom PvE kill patrols, enter a creature name or name fragment and a goal count. Older published routes keep their existing report workflow. If WoW hides the creature or killer identity, players can submit a manual completion note. The full combat log is restricted by WoW Forever; this feature uses the standalone PARTY_KILL event.

Paths & Promotions shows approved Starter Patrols as participation evidence and progress toward Dawn Rider. The Crimson Guard to Dawn Rider step requires the existing level and primary PvP criteria plus two distinct approved Overlord objectives. Reporting the same objective again does not add a distinct objective. Promotion remains an officer action.

Map reference for the draft routes: [ForeverDB world map](https://foreverdb.net/help/world-map). The draft positions and creature availability need a live WoW Forever check.
