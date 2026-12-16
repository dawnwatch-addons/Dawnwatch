# Dawnwatch : what goes on its CurseForge page

Everything needed to put Dawnwatch on CurseForge, and what is still open. Written 2026-11-20 for version 0.10.0,
made ready for release with 0.19.1 on 2026-11-24, brought to 0.20.0 the same day, to 0.20.1 on 2026-12-01, to 0.21.0 on 2026-12-02, and to 0.22.0, 0.23.0, 0.24.0, 0.24.1, 0.25.0, 0.25.1 and 0.27.0 on 2026-12-03, and to 0.28.0 and 0.29.0 on 2026-12-04, and to 0.29.1 and 0.30.0 on 2026-12-05. The rules below are the ones read for SongCompass and SongMacros
(see `docs\FINDINGS.md`, "Public sources consulted"). **Nothing has been uploaded from here: the upload is yours.**

## Uploads from main (set up 2026-12-16, with 0.39.1)

When `main` moves up to `dev`, `.github/workflows/release.yml` makes the GitHub release and then sends the same zip
to the CurseForge project DawnWatch Official (1821260) with `.github/scripts/curseforge-upload.ps1`. The file's
changelog is `docs/dawnwatch-curseforge-changelog-<version>.md`. What it needs, done once by Song:

1. On CurseForge, make an API token (your account's settings, **API Tokens**), named for example "Dawnwatch GitHub".
2. On GitHub: the Dawnwatch repository, **Settings > Secrets and variables > Actions > New repository secret**. The
   name is `CF_API_TOKEN` and the value is the token. Paste it there only, never in a chat, an issue or a file.
3. Not needed, on the same page's **Variables** tab:
   - `CF_RELEASE_TYPE` = `beta` or `alpha`. As set, files go up as Release, the type the CurseForge app updates people to.
   - `CF_GAME_VERSION`, if the first run says it cannot tell which game version is WoW Forever's.

Without the secret, the release is still made, and the run says nothing went to CurseForge. If CurseForge refuses a
file, run **release** by hand from the Actions tab on `main` with "Send to CurseForge only" ticked: it sends that
version's zip again and makes no second release. Pull requests, from forks or not, never run this workflow and
never see the secret.

## Where it stands (2026-11-24)

- Guildmates run it together: a call's pin was seen by others (reported on Discord), so messages do go round the
  guild channel on the realm. The old rule "do not upload before two of you have seen a call arrive" is met.
  Their two bug reports (a waypoint that stayed, a dropped profession that stayed) were fixed in 0.18.4.
- 143 test scenarios pass in the stand-in client, and every deliberate break is caught (counts in `docs\dawnwatch.md`).
- Much of 0.17 to 0.19 has not been seen in the game (raid nights, loot rules, recruiting, prospects, welcomes, the
  J key, the ad editor): the checklist at the end of `docs\dawnwatch.md` (steps 100 to 143) lists what to look at.
  The page says "beta" and asks for `/dw diag` in a comment when something is wrong.

### The last look before the upload (ten minutes)

1. Unzip `dist\Dawnwatch-0.24.0.zip` over the installed copy, or keep the deployed one (they are the same files).
   Close the game fully and start it again.
2. Press J (or `/dw`): the window opens, your guild's name under the title, no error.
3. Click through every section once. `/bugsack` (or the game's error window) names Dawnwatch nowhere.
4. `/dw test`: the banner shows; Show on Map opens the map with a pin.
5. Take the screenshots below while you are there.

If step 2 or 3 shows an error, tell me what it says before uploading: a release that raises an error at login is
the one thing it should not do.

## The fields

| Field | What to enter |
|---|---|
| Project name | `Dawnwatch` |
| Summary | see below (one sentence) |
| Avatar | `docs\dawnwatch-avatar-400.png` (400 x 400 PNG) |
| Description | `docs\dawnwatch-curseforge.md`, pasted as Markdown (delete the `<!-- SCREENSHOT n -->` marks you do not fill) |
| Main category | Guild |
| More categories | Chat & Communication, PvP, Professions (from memory of the site's list ; pick what it offers, three or four at most) |
| License | MIT License |
| Game version of the file | the one the site offers for this client ; a players' guide says it is listed as "Forever (game version 1.60.1)" |
| File | `dist\Dawnwatch-0.30.0.zip` |
| Release type | Beta (recommended, see "Beta, and the CurseForge app" below) |
| File's display name | `Dawnwatch 0.30.0 (beta)` |
| Changelog | see "For the first release's notes" below |

A search on 2026-11-20 found no other addon called Dawnwatch on CurseForge ; that is a search summary, not the
site's own answer, so the site will say for certain when the project is made.

## The one-line summary

CurseForge's moderation wants one sentence that does not repeat the description (the description opens with
"Your guild in one window, and help on the way when you call for it."). The one to use, 155 characters :

    A guild hub: backup calls with map pins, roster, guild chat, crafting, bank stock, events, raid nights and loot, and recruiting, shared between guildmates.

## Pictures

| File | Size | For |
|---|---|---|
| `docs\dawnwatch-avatar-400.png` | 400 x 400, a full tile | The project's avatar : the crest on a dark ground with a sunburst. CurseForge's policy asks for exactly 400 x 400, and not WebP |
| `docs\dawnwatch-avatar-400-clear.png` | 400 x 400, clear ground | The other way to do it : the crest alone |
| `docs\dawnwatch-logo.png` | 512 x 512, clear ground | A README, a Discord post |
| `docs\dawnwatch-banner.png` | 1280 x 360 | A header picture, if the page has room for one ; also good at the top of a Discord announcement |
| `docs\dawnwatch-logo-preview.png` | | Both avatars at 400, 128, 64 and 32 on three grounds, to judge them by |

All of them are drawn by `tools\dawnwatch_logo.py` from the same crest `tools\dawnwatch_art.py` draws for the
game. Original drawings. The banner's lettering is Constantia, a font that comes with Windows.

### Screenshots still to take

These have to come from the game. The pictures in `docs\dawnwatch-preview\` are drawn by the test harness from
the addon's frames, with made-up guildmates and a stand-in font : they are for checking layouts, and must not
go on the page as screenshots. The description marks four places `<!-- SCREENSHOT n -->` ; put the pictures
there or delete the marks. The game saves a screenshot with Print Screen, in its `Screenshots` folder.
**Blur or crop guildmates' names unless they are happy to be shown.**

1. **The hub on the Home page**, in the open world. The first picture anyone sees.
2. **A rally banner** on screen with the world map open on the pin (use `/dw test`: nobody else is involved).
3. **The Roster** with a member's card open (your own card works).
4. **A raid night's lineup**, or the Loot page during a roll-off.
5. Optional : Crafters with a recipe selected ; the Post page with the guild's ads.

## The license

The same split as SongCompass : MIT for the code ; all rights reserved for the crest. **This is my reading of
what you chose before ; say so if Dawnwatch should be otherwise.**

| File | What it is |
|---|---|
| `addons\Dawnwatch\LICENSE` | The MIT license, word for word, holder "Song" |
| `addons\Dawnwatch\LICENSE-ART.txt` | The notice for the crest (`Media\crest.tga`, `Media\icon.tga`, the published pictures, the two scripts that draw them) |

The packer refuses to pack if the TOC's `## Author` and the two files do not name the same holder.

## The name on the page

The addon says "Made by Song". CurseForge shows the account that owns the project as its author (the one that
owns SongCompass), whatever the description says.

## Made ready for release (0.19.1, 2026-11-24)

- `README.txt`'s "What you share" now lists everything that is sent: sightings and kill-on-sight names, recipes
  and skills, gear, attunements, prices on request, camps, the call by itself, the version and the hourly online
  count. The promise "nothing said in chat without a click" names its one exception, which is off as installed
  (a line in party or guild chat for a kill-on-sight name).
- The description (`docs\dawnwatch-curseforge.md`) was rebuilt from the addon as it is: raids and loot, recruiting,
  welcomes, keys, insights and achievements each in their place (several had been filed under Crafting), the
  other addons it uses (Attune, Bagnon, Auctionator too), the same sharing list as the README, today's commands.
- Two code comments used a real handle as an example name; they use an invented one now.
- The zip holds the addon only (112 files: the TOC, `Commands.lua`, `README.txt`, the two licenses, `Core`, `Net`,
  `Map`, `Features`, `UI`, `Media`); no tests, tools or documents.

## What changed in the addon for a public release (0.8.1)

- The line under the window's title is the player's own guild. Crimson Dawn keeps "Crimson Dawn - Theramore
  Garrison" and its motto ; another guild sees its own name and nothing of Crimson Dawn's ; a character without
  a guild sees "No guild".
- The TOC's note says what the addon does, not whose it is.
- `LICENSE` and `LICENSE-ART.txt` travel with the addon.

## The zip

    tools\.venv\Scripts\python.exe -I tools\dawnwatch_package.py

writes `dist\Dawnwatch-<version>.zip` : one folder `Dawnwatch` at the root, named as the TOC, no file at the top
level, an entry for every folder. That is the shape CurseForge takes ("Archive contains root level files" is
what it says of any other). The zip is read back and compared with the folder before the script says it is done.

## Beta, and the CurseForge app

From CurseForge's pages as read for SongMacros : a project shows in the CurseForge app once it has a file of
the type **Release**. With beta files only, people get it from the website's Files tab (or by turning on beta
files for the addon in the app, where the app offers that). Two ways to go :

- **Beta now** (my recommendation) : honest about how much has been seen in the game ; guildmates download the
  zip from the page, and a later file can be marked Release.
- **Release now** : it shows in the app and updates reach people by themselves ; strangers will expect it to be
  finished.

## For the first release's notes

Dawnwatch 0.30.0 (beta), the first public version :

- Backup calls for world PvP : a draft that counts the enemies and picks the attacker, a call that goes out by itself when the same player has killed you twice, a banner for guildmates, a pin on the map, Ride to Aid, Area Secured, a muster board ; a call can be said in guild chat too
- A watch for hostile players near : a small list of who is there and how dangerous, a sound for each kind with your own choice of sound, a kill-on-sight list shared with the guild, sightings shared with party and guild, wins and losses
- Roster with member cards, mains and alts, private notes, invitations ; guild news with Congratulate and Welcome ; guild chat in the window with clickable items
- One-click welcomes for new members, and J to open the window (Shift+J for the game's guild window)
- Crafters (who makes what, by recipe or material), crafting requests, coverage, master crafters' marks and guild achievements
- A recipe plan : what your recipes take, what you have, what is still to get, with a farm list on screen that follows your bags and remembers where things turned up ; Bagnon and Auctionator counted in when you have them
- The guild bank tab by tab and slot by slot, read at the vault and shared with every guildmate when they log in, with items asked for in one click and answered by officers and bankers
- Raid nights with sign-ups, lineups, teams, loot rules (soft reserves, need and greed, council, DKP or EPGP), points, wishlists and loot history ; soft-reserve sheets and Discord sign-up lists pasted in ; attunements and gear across the guild
- A loot master who hands loot out on Group Loot : raiders who joined pass on rare and epic items, the loot master wins them, decides by the team's rules, and trading a winner puts their items in the window ; the time left to trade each item, reserved items that can skip the loot master, and the game's own Master Looter where the server offers it
- Recruiting for officers : the guild's ads posted in any channel with a click, a light /who scan for players without a guild, recruit records and interview questions
- Events and group runs with sign-up ; polls ; a guild board with officers' notices ; insights on when the guild plays and what it needs
- Field camps that report themselves : a campfire you light or sit down by is on the guild's map, and off it when you walk away
- Officers by guild rank ; the guild's motto, description and link ; a versions page and update notice
- Works with OpenMap, TrueSpy, KinFolk, Attune, Bagnon and Auctionator when you have them, and needs none of them
- `DawnwatchAPI` for other addons' authors
- A minimap button ; one page with a switch for everything the addon does by itself ; `/dw diag` for when something is wrong
- Its chat lines in six kinds, each sent to the chat tab you choose, or nowhere ; answers to your own clicks in the tab you are reading
- Calls kept quiet in dungeons, battlegrounds, at the auction house, the mailbox, the bank, a trade or a vendor : a small bell by the minimap holds them, and the banner comes when you are done ; the bell also reminds crafters of requests they can make when they reach a capital
- Windows made of the game's own frames, buttons and dark stone, with the guild's crest and colours, resizable, with your own banner picture ; pages on the game's parchment for whoever prefers it
- A Christmas look from 1 December to 6 January : a garland with soft lights and bows, a Santa hat on the crest, gifts and falling snow round the window, and Santa's sleigh flying by with the game's own reindeer and Great-father Winter ; each part can be left out on Settings, Look

## The other addons named on the page

The description names OpenMap, TrueSpy, KinFolk, Attune, Bagnon and Auctionator and says what Dawnwatch does
with each. TrueSpy and KinFolk offer nothing for other addons : Dawnwatch reads their saved data. That is said on
the page, and `docs\dawnwatch-api.md` ends with a note to their authors. **It would be a courtesy to tell them
before the page goes up** ; if either asks for the reading to stop, the switch for it comes out with one line
each (`Features\Bridges.lua`). `docs\dawnwatch-api.md` is what to send an author who asks about `DawnwatchAPI`.

## After it is approved

- Tell me the project's number and address: they go into the TOC (`## X-Curse-Project-ID: <number>`,
  `## X-Website`), and the next version is packed with them.
- An officer ticks Developer mode (Settings, For officers), types the uploaded version, the page's address and a
  message on Versions, and clicks Tell the Guild: every older Dawnwatch (0.18.2 on) asks its player to update.
- Post `docs\dawnwatch-quickstart-discord.md` in the guild's Discord with the banner.

## Still open, and yours to decide

- **Beta or Release** for the first file (Beta recommended).
- **The screenshots**, from the game.
- **A word to TrueSpy's and KinFolk's authors** before the page goes up (a courtesy).
- **What strangers' guilds start with.** As installed, these are on for everyone: a campfire put on the guild's
  map (`campAuto`), the call that goes out by itself after two deaths to one player (`rallyRepeat`), sightings told
  to group and guild (`spyTell`), and gear, attunements and prices shared (`shareGear`, `shareAttune`,
  `sharePrices`). Each tells guildmates something, and each is a switch the page names. If any should start off,
  it is one word in `Core\Config.lua`.
- **The license split** (crest reserved, as for SongCompass) and **the avatar** (the tile, or the crest on a clear
  ground).
- **One real export each** of the reserve sheet and of a Raid-Helper event (names blanked), so the two readers
  can be checked against the real thing before raiders rely on them.
