# Dawnwatch 0.24 to 0.27: plan

Asked on 2026-12-03:

> next, let's make the rally's supressed/quiet when in dungeons/battlegrounds, in middle of auction, etc. (make it have
> a small little notificaiton icon next to minimap or something that they can right click to dismiss or click to open
> the rally call. Let's also setup this toast/notificaiton icon popup when a crafter gets a request and they get to a
> main city with a bank. (obviously these will all need options so that the user can turn these features/settings on
> and off). Let's also add 3d view to the gear screen, enchants, a way to view your raid Pre-Bis, bis, tier 0.5 set,
> etc. (get the info about prebis, bis, tier 0.5 from atlast loot, and wowhead.) dont go low effort on this part i want
> it to be easy to look at recommended prebis, top 10 items below prebis, bis, top 5 below bis, tier 0.5 sets, pvp
> sets, etc. so that a person can make their own loadouts as well, (see atlasloot, wow forever, for good references on
> how to handle this section). Make a plan to do all of the above make no mistakes and start iterating

Four releases, each tested, previewed, packaged and installed on its own, smallest first:

| Release | What | New files (full game restart) |
|---|---|---|
| 0.24.0 | A. Quiet calls when busy, and the notice bell by the minimap. B. The crafter's reminder in a capital. | yes (the bell's picture, `Features\Notices.lua`) |
| 0.25.0 | C. The Gear page: a 3D model, enchants, empty enchant slots. Built 2026-12-03. | yes (`Data\Enchants.lua`, `UI\GearModel.lua`) |
| 0.25.1 | Not of this plan: Add Member at the hub's bottom right, asked for the same day (`docs\dawnwatch.md`, 0.25.1). | yes (`Features\Invites.lua`, `UI\InviteDialog.lua`, `UI\InvitesTab.lua`) |
| 0.26.0 | D. The gear data: every item, set, source, recommendation and ranking, built by tools, and a report. Built 2026-12-03. | none in the game: the data enters with 0.27.0 |
| 0.27.0 | E. The Gear Guide page: pre-raid BiS, BiS by phase, the next best, sets, PvP sets, loadouts of your own. Built 2026-12-03. | yes (`Data\GearGuide.lua`, `Features\Guide.lua`, `UI\GuideTab.lua`) |

Nothing below is guessed where it can be checked: every API, event and map number used was looked up in this build
(`refs\wow-ui-source`, version 1.60.1.71037, and its data tables at wago.tools). What can only be seen in the game is
marked so, and gets a step in the in-game checklist.

## A. Quiet calls when busy (0.24.0)

A call that arrives while the player is busy does not pop up or sound. It goes to **the bell**, and the chat line
follows the Chat Box choice (Calls for help) as now.

| Busy | How Dawnwatch knows (all in this build's documentation) | Default |
|---|---|---|
| In a dungeon or raid | `IsInInstance()`: `party`, `raid` | on |
| In a battleground or arena | `IsInInstance()`: `pvp`, `arena` | on |
| At the auction house | `AUCTION_HOUSE_SHOW` / `AUCTION_HOUSE_CLOSED` | on |
| At the mailbox | `MAIL_SHOW` / `MAIL_CLOSED` | on |
| At the bank or the guild vault | `BANKFRAME_OPENED`/`_CLOSED`, `GUILDBANKFRAME_OPENED`/`_CLOSED` | on |
| Trading, or at a vendor | `TRADE_SHOW`/`TRADE_CLOSED`, `MERCHANT_SHOW`/`MERCHANT_CLOSED` | on |
| In combat | `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` | off (a call in a fight is often the one that matters) |

- **When the moment passes** (auction house, mailbox, bank, trade, vendor, combat: the ones that end in minutes): if
  the call is still open, its banner comes then, once. Its own switch, on. Not for instances: nobody leaves a dungeon
  for a call by surprise, and the bell keeps it.
- **A quiet sound** instead of the warning, or none: a choice (soft click / none), soft click as installed.
- The death offer and the secure offer already wait out fights; they are left as they are.

### The bell

A small round button beside the minimap with a count on it, Dawnwatch's own picture (drawn by
`tools\dawnwatch_art.py`). It shows only while something waits.

- **Left-click**: opens the newest notice: a call shows its banner and opens Muster on it; requests open Crafting,
  Requests on the ones you can make.
- **Right-click**: dismisses the newest. **Shift + right-click**: dismisses all.
- **Pointed at**: lists what waits, newest first, each with its age, and says what the clicks do.
- **Drag** (Shift + drag, so a click is never a move): anywhere on the screen; the place is saved; a reset on the page.
- It glows softly for a few seconds when something new comes, never flashes.
- Things leave by themselves: a call that is secured or expires, requests once none is left for you.
- **Its own frame, not the minimap's child**: parented to the screen and anchored beside the minimap, so minimap
  button collectors (MinimapButtonButton is installed here) do not swallow it, and it does not hide with the minimap
  button.
- A switch to have no bell: a call that arrives while busy then waits for "when the moment passes", and the chat line.
- Built as a general `ns.Notices` (add, open, dismiss, expire), so later parts can use it.

## B. The crafter's reminder (0.24.0)

When there are crafting requests **you can make** (asked of you, or asked of the guild for a recipe you know, not
taken by someone else, or taken by you and not done) and you **arrive in a capital with a bank**, the bell says
"3 requests you can make". Click: Crafting, Requests. Right-click: dismissed until your next arrival.

- Capitals, by this build's map numbers (`UiMap`): Stormwind City 1453, Orgrimmar 1454, Ironforge 1455, Thunder Bluff
  1456, Darnassus 1457, Undercity 1458. Arriving: `ZONE_CHANGED_NEW_AREA` and logging in there
  (`C_Map.GetBestMapForUnit("player")`), and also opening your bank anywhere (`BANKFRAME_OPENED`).
- Once per arrival; not again within 30 minutes unless a new request comes. Nothing while busy in an instance.
- The same for **bank requests** for officers and bankers, when they open the guild vault or reach a capital.
- Switches: "Remind me of requests I can make in a capital", "... when I open my bank", "Bank requests (officers)".

### Where the switches live (A and B)

A new Settings page, **Notices** (`/dw notices`): "Keep calls quiet when" with the seven situations, "When the moment
passes, show the call", the quiet sound, the bell (show it, reset its place), and the reminders. The page row fits
the window since 0.23.0.

### Tests for A and B

Stand-in events for each busy moment; a call while busy (no banner, no warning sound, the bell has it, the chat line as
chosen); the banner when the moment passes and not after the call closed; each switch off; the bell's clicks and
Shift-drag; expiry; arrival in each capital by map number; once per arrival; the 30-minute gap; a new request lifting
it; the bank-open reminder; bank requests for officers only. Deliberate breaks for each rule. Pictures of the bell
(alone, with a count, its tooltip) and the Notices page.

## C. The Gear page: 3D and enchants (0.25.0)

- **A 3D model** beside the slot list (`DressUpModel`, documented in this build): you as you are (`SetUnit("player")`);
  a guildmate in your group and in sight, as they are (`SetUnit` on their group unit); any other guildmate, their gear
  tried on your own character (`Undress`, then `TryOn(link, slot, enchant)` per slot), and the page says so: this build
  has nothing to give the model someone else's race. Drag to turn, wheel to zoom, a button to reset, weapons drawn or
  sheathed.
- **Enchants**: under each item, the enchant's name, from this build's `SpellItemEnchantment` table (a generated table
  of the permanent enchants); a slot that takes an enchant but has none says "no enchant" in a dim red. Which slots
  take one: head and legs (arcanums, librams), shoulder (Zul'Gurub, Argent Dawn), back, chest, wrist, hands, feet, weapons,
  shield, ranged (scopes).
- Tests: the model is told the right unit or items; enchant names from links; "no enchant" only for enchantable slots.
  In game: the model's look (checklist).

## D. The gear data (0.26.0): built 2026-12-03

**Nothing changes in the game with 0.26.0**: the addon stays at 0.25.0. Two tools build the data and a report for the
user to read; the data moves into the addon with the page that reads it (0.27.0), because Dawnwatch's packer wants
every Lua file in the addon named by the TOC.

| Built | What |
|---|---|
| `tools\dawnwatch_hotfix.py` | Reads the rows WoW Forever's server sends on top of the build's tables, from the client's cache (`DBCache.bin`), into `tools\data\wowf-71139\hotfix\*.csv`. WoW Forever reworked 1,736 of Classic's items and added 5,364 of its own that are only there. Plain `python -I`; `--check`. |
| `tools\dawnwatch_gear.py` | Everything else. **Needs lupa: run it with `tools\.venv\Scripts\python.exe -I`** (the venv from `.\wf.ps1 setup`); `--check`. |
| `tools\data\gear-guides\method-wowf.txt` | The recommended lists, transcribed from Method.gg's WoW Forever guides: 27 specs, 889 lines, credited. Corrections carry their reason in the file (`N|` lines). |
| `tools\data\gear-guides\wowhead-wowf.txt` | Wowhead's WoW Forever guides, 28 specs (Method's 27 and Discipline Priest), read 2026-12-03 in the user's own Chrome (the pages draw by script): per slot table, the rank (BiS, Great, Good, Option or the guide's words), the item number and the cell's further words (a random enchantment's suffix, "+1% Hit"). Taken out of the page through the clipboard (a button put on the page, clicked; the user's clipboard saved and put back), so nothing was retyped. Same checks as Method's; the tool stops on any failure. |
| `tools\data\gear-guides\wowhead-tooltips.txt` | What Wowhead's WoW Forever tooltips show for 27 items and 11 set bonuses; the tool works each out from the tables and stops on any difference not marked known (two are: a shield's block value, Benediction's damage). |
| `tools\data\gear-guides\GearGuide.lua` | `ns.Data.GEARGUIDE`: 28 specs; per spec and slot Method's picks and alternatives, Wowhead's ranked list (and its other tabs), the guides' words and suffixes, the best 30 by score (picks included: the page shows the 10 best the chosen guide does not list) and a PvP top 5; the guides' own tables; 191 sets with their bonuses in words; 3,320 items with slot, item level, quality, source and a random-enchantment mark. Checked: Lua 5.1 syntax, loaded in Lua, every item it names has an entry. About 500 KB. |
| `docs\dawnwatch-gear-data.md` | The report: sources, checks, how the lists are made, weights with reasons, each spec's picks and top five, sets, questions. |
| `docs\dawnwatch-gear-lists.md` | Each spec's full lists. |

Where the plan above changed, and why:

- **Recommendations come from two guides, Method.gg's and Wowhead's, side by side** (the page lets you choose).
  Wowhead's guide pages are drawn by script, so they were read in the user's Chrome; its tooltips serve for the checks.
  WoW Forever has more specs than Classic (Wowhead's 19 in the plan above were Classic's): Method has 27, Wowhead 28
  (with Discipline Priest, which gets Holy's weights).
- **Random enchantments** ("Master's Hat of Shadow Wrath"): the build's tables do not say which items take their stats
  from a suffix; an uncommon or better item with no stats or effects of its own does. Such items get no score, stay out
  of the score lists and show the suffix the guide names.
- **Classic's dungeon-set items have no class lock in WoW Forever** (Method's Beast Mastery list names the rogue's
  Shadowcraft Boots), so any class that can wear the armour gets them; WoW Forever's own per-role versions keep theirs.
- **Phases: pre-raid only.** WoW Forever's first raids (The Barrow Deeps, Hyjal Summit, Onyxia's Lair) open on
  9 December 2026 by the news sites, not seen in game; nobody has published their loot and the server has not sent
  it. Raid lists come when it has: both tools run again. Zul'Gurub and Ahn'Qiraj items (and their factions) are left
  out of the lists: their items are in the data, the raids are not announced. The user decides (question 2 in the
  report).
- **AtlasLoot is run, not read line by line.** Its lists choose WoW Forever's content as they load (`isForever`), so
  the tool runs the files the `_Camelot.toc` files load, in a closed Lua 5.1, once per faction, with stand-ins for
  what they ask of AtlasLoot and the game.
- **Crafted from raid materials** (Fiery Core, Lava Core, Primal Bat Leather, Bloodvine, Souldarite) counts as raid
  loot for the ranking; a guide's pick of one (the Flarecore pieces) stays, marked.
- **PvP gear** (a rank on the item, AtlasLoot's rank lists, or WoW Forever's "Premier" gear) has a list of its own per
  slot instead of crowding the pre-raid lists.
- **Dungeon set pieces**: Classic's item numbers for tier 0.5 are one role's version of WoW Forever's pieces (the
  others are new numbers, all counting towards one set). They carry no class lock in this data, so a set's class is
  taken from its name.
- **Hunters'** ranged slot: bows, guns and crossbows only.
- **Scores leave out** procs, use effects, set bonuses, class effects, bonuses against one creature kind or in some
  zones, caps and a shield's block value; the report says so, and the guide's order wins where they matter
  (trinkets).

## E. The Gear Guide page (0.27.0)

A new page in the Raids section, **Gear Guide** (`/dw guide`), modelled on what reads well in AtlasLoot (lists you
scan by slot and source) and the character pane (a paper doll), with Dawnwatch's own look:

- **At the top**: class and spec (yours to start), the phase ("Content open"), and three views: **Best in slot**,
  **Sets**, **My loadouts**.
- **Best in slot**: a paper doll of the 17 slots with the recommended items' icons, the 3D model in the middle wearing
  them all; click a slot for the list on the right: the recommended item (pre-raid BiS or the phase's BiS), then the
  next 10 (pre-raid) or 5 (raid phases), each with icon, name (the game's tooltip), item level, a score bar against
  the best, where it comes from, and marks: **worn** (green), **in your bags or bank** (Bagnon), **a guildmate can
  make it** (Dawnwatch's crafters), **guildmates wearing it**. Shift-click links it in chat. Right-click: add to a
  loadout, ask a crafter, put its materials on your plan, try it on.
- **Sets**: dungeon sets 1 and 2 (T0, T0.5 with how the upgrade quests work), T1 to T3, Zul'Gurub, AQ20, AQ40, PvP sets
  (rank 7-10, 12-13), crafted sets, for your class or any: pieces, sources, set bonuses, try the whole set on, "make a
  loadout from it".
- **My loadouts**: start empty, from the BiS, the pre-raid BiS, a set or what you wear; pick each slot from the ranked
  lists or by name; name it; keep several per character; see the totals, what is missing and where to get it, try it
  on; copy it out as text and paste one in.
- **On the Gear page**: each slot of yours marked against the chosen guide (better than, at, or below the BiS).

Built as (2026-12-03, `docs\dawnwatch.md`, 0.27.0): all of the above for the pre-raid phase, the one there is.
Not yet, because nothing is known of them: a raid phase's BiS with the 5 below it, and T1 to T3 (the raids open on 9
December 2026); Zul'Gurub and AQ stay out by the user's answer. The phase choice is a line, not a list, until there is
a second phase. Loadouts are shared as a line of text (Copy Out, Paste In), not over the guild's channel.

## Order of work

1. A and B (0.24.0), now.
2. C (0.25.0).
3. D (0.26.0): the tools and the report, done 2026-12-03. The user's answers (2026-12-03): weights judged in the
   game on the page; Zul'Gurub and Ahn'Qiraj stay out; "Pre-raid" until the raids (9 December) have known loot;
   Wowhead's lists read through the user's Chrome and shown beside Method's.
4. Wowhead's lists into the data (a second guide per spec), before the page, so the page is built for both.
5. E (0.27.0).

## Open questions (none blocks A to C)

- Which raids WoW Forever has opened: none yet; three are reported for 9 December 2026 (see D). The guide's
  "Content open" defaults to what is open.
- Whether to send loadouts to guildmates (a later step; copying as text comes first).
