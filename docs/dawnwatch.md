# Dawnwatch

A guild hub for World of Warcraft: Forever, made for the guild Crimson Dawn. Version 0.37.0, wire protocol 1.

- Addon: `addons\Dawnwatch` (original Lua, layouts and art; no libraries, no dependencies)
- Installed at: `G:\World of Warcraft\_forever_\Interface\AddOns\Dawnwatch`
- Recipes and the Gear Guide's data: `addons\Dawnwatch_Data` (load on demand since 0.31.0; installed beside Dawnwatch)
- For guildmates: `dist\Dawnwatch-0.37.0.zip` (the folders `Dawnwatch` and `Dawnwatch_Data` at its root; `Dawnwatch\README.txt` is the quick-start)
- Tests: `tests\dawnwatch` (190 scenarios, 3807 checks; 969 of 969 deliberate breaks caught; 98% of the addon's lines run at 0.7.0)
- Pictures of every page, drawn from the addon's own frames: `docs\dawnwatch-preview\*.png`

**Until 0.12.0 Dawnwatch never sent a message on the user's realm** (found 2026-11-22, see 0.12.1 below): every call,
camp and answer waited in a queue that never emptied. Whatever this file says was "told to the guild" before that
version was told to nobody there.

**State on 2026-11-24: 0.20.0 is built and tested in the mock client. Guildmates have now used it together (two bug reports, 0.18.4 above), so calls do go round the guild channel. The user played with 0.10.0 and said two
things from the game (2026-11-22): the offer of a call came up in fights where it was not wanted, and it came up
"even during npc deaths sometimes". The saved data of those two days was then read (FINDINGS, "Dawnwatch,
2026-11-22"): 0.10.0 ran through fights and 30 deaths without an error in the game's error catcher, the death
recap is readable, the hostile players it listed are players. Nothing else of 0.7.0 to 0.10.2 has been reported
seen; whether a single message has gone round the guild channel is not known. Nothing has been uploaded
anywhere.** Everything marked "needs the game" below is unverified until the checklist at the end is run.

What the disk shows of 0.6.0 (read 2026-11-20 ; nothing said by the user): the game wrote Dawnwatch's two
saved-variable files at 13:10, schema 1. The character's file holds one profession read marked **full** (Alchemy
241 of 300, 41 recipes with names and materials), so `C_TradeSkillUI.GetAllRecipeIDs` answers on this client ;
and 34 hostile players on the Watch list, so target, mouseover and nameplate reads give names here. The
account's file holds the guild's tables with the player's own recipes mirrored. The self-check was never run (no
lines saved). BugGrabber's file, written the same minute, names Dawnwatch nowhere. This shows 0.6.0 loads,
saves, reads a profession book and sees enemies ; it shows nothing about messages, the map, or any window.

0.6.0 was the rally slice with Watch, Roster, Artisans, Board and Camps. 0.7.0 is the guild hub around it,
after a look at what Kinfolk offers and what the guild uses of it: a sidebar of sections, Home, guild chat, guild
news, a full roster with member cards and mains and alts, crafting requests and coverage, the guild bank's stock
and requests, events and group runs with sign-up, polls, officers' notices and the guild's profile, a minimap
button. Kinfolk was read for what it does, never for how it is written: no code, layout or art of it is here.
An addon called "cK Forever" was asked about and not found, installed or published; nothing was taken from it.

0.8.0 adds raids the way the guild runs them (said by the user, 2026-11-20): loot by **soft reserves**, sign-ups
through **Raid-Helper** on Discord, with MEE6 as the server's third integration (roles; nothing for the game).
An addon cannot reach Discord, so the two lists come into the game by copy and paste. See "Raids".

0.8.1 is 0.8.0 made ready to be published on CurseForge as a beta (asked for 2026-11-20): the window names the
player's own guild instead of Crimson Dawn's for everyone, the license files travel with the addon, the packer
writes the shape CurseForge takes. The page's texts, the pictures and what is still open are in
`docs\dawnwatch-publishing.md`.

0.10.0 (asked for 2026-11-21: "a lot of dawn watch is currently manual, like the spotting of fires, should be
automatic", "recipe planning/farming", "automatically chose how many enemies are nearby", "the option to
announce in guild chat") makes the addon do by itself what the client lets it see, and adds the plan. See "What
Dawnwatch does by itself" and, under the pages, "Crafting › Plan". How I read the four wishes, since they were
one sentence: fires are this game's campfires (the Camps page) ; the count of enemies is the rally draft's ;
saying it in guild chat is offered for a call, a camp and the plan's missing materials.

0.10.1 (the user, from the game, 2026-11-22: "now the addon pops up to ask if i want to make a rally
innappropriately, during combat, its very annoying. if anything it should just spawn a call after dying to same
person twice") takes the offer in a fight out altogether and puts that rule in its place: killed twice by the same
hostile player, the call goes out by itself. How I read it, since it was one sentence: "spawn a call" is the call
sent, not a question asked; and "if anything" covers the offer after every death too, which was on since 0.6.0
and is now a choice in Settings that starts off. Nothing of Dawnwatch's pops up or stays on screen in a fight
any more, except a guildmate's call arriving.

0.10.2 (the user, the same day: "it was popping up even during npc deaths sometimes"). The saved data explains
it: 0.10.0 asked after every open-world death, whoever killed the player (`deathOffer` was "always"), and its
offer in a fight needed only a hostile player's nameplate in view where the client would not say who aimed at
whom, which in a crowded zone is most fights with creatures. Both were gone in 0.10.1 already. What 0.10.2
changes is what "killed twice" rests on: the saved data shows the game's death recap readable at all 30
remembered deaths, and "who aims at the player" known at 2 of the 20 that 0.10.0 recorded. So the recap
decides: a death counts as a player's doing only when a hostile player is among its last blows, and a death by
creatures counts towards nothing, whoever stood by.

0.11.0 (the user, the same day, having seen the windows in the game: "we need to work heavily on the GUI of
dawnwatch. it looks kind of square, basic, made by AI. we need something that uses blizzard textures, frames
buttons,etc but maintains our style"; in the same message: "take all of the features from truespy", with more
say over sounds, which is the next version's work). The windows are now made of the game's own parts: see
"The look". Two things were found and mended on the way: a character's name here is first name and surname,
of which Dawnwatch kept the first alone for hostile players and for the player (see "Names" in the client
facts); and the tab of a page named like its section (Settings, Board) led back to the section's last page, so
there was no way from Automatic back to Settings.

0.12.0 is the other half of that message: "take all of the features from truespy, except i want more
customizations such as the ability to change the sounds, turn sounds on/off for party/guild/personal". The addon
TrueSpy (1.5.9, installed) was read for what it does; it has no licence file, so none of its code or wording is
used. See "The watch for hostile players". Not all of it is here, and some of it cannot be on this client: the
table there says which.

0.12.1 (the user, 2026-11-22: "theres a bug where its showing 'song' and 'song sky' as two seperate characters").
Until 0.10.2 the player was known by first name alone, and their own recipes stood in the guild's catalog under
it; 0.11.0 began to know them by their whole name and left the old entry standing beside the new. It is taken
out once the roster is read (unless a guildmate really bears that one name); an echo of the player's own
message under their first name can no longer rename them; and a sender the channel names by first name alone is
read as the one guildmate whose first name it is (`Roster.Canon`).

**The fault found while looking: Dawnwatch had never sent a message on this realm.** `Compat.MessagingHeld` asked
two things of the client and held everything when either said yes. One of them,
`C_ChatInfo.AreOutgoingAddonChatMessagesRestricted`, is not about addon messages: it says whether addons may
write chat on this realm ("controlled on a realm-by-realm basis (tournament realms allow it)"), and on an
ordinary realm its answer is "restricted", always. So every message since 0.6.0 waited for a moment that never
came. The saved data had said so all along (0.6.0's self-check: "Messages held by the game now: yes (out of
combat)", "sent 0 ... waiting 2"; the name the channel gives the player never learned), and the test stand-in
answered "not restricted" by default, which no realm the guild plays on does. Since 0.12.1 only the client's
passing lockdown holds messages, the send's own answer says the rest, the stand-in is an ordinary realm, and
the self-check shows the two questions apart. **Everything that travels between guildmates is therefore new to
the game as of 0.12.1**: nothing of it has ever run there.

0.12.2 (the user, 2026-11-23: "the crafting page is a little confusing. let's copy kinfolks crafting page to make it
a bit more readable and understandable"). The Artisans page is now **Crafters** (`/dw crafters`; the key stays
`artisans`), laid out after KinFolk's page, read for how it reads; KinFolk's code is all rights reserved and none of
its code, wording or art is used. From the top: a heading "Who can make it?" and one line on how to use the page;
five numbers (crafters, online now, professions, recipes, requests for you, the last one a link to Requests); the
player's own professions in the top right corner (recipes and skill, "partly read" where so); the search with the
profession filter and "Crafter online"; and one list. **Nothing typed:** the professions, primary then secondary,
each with how many make it and how many are online; a click opens one onto a table (crafter, skill, recipes,
offline, Whisper), and a click on a crafter shows what they make (Back returns). **Something typed:** each matching
recipe as a card: its name, profession and how many of its crafters are online, Add to Plan and Ask the Guild;
what it takes, each material green when the player has enough (bags and bank) or with "you have N"; then its
crafters with Request and Whisper. Nothing matching still offers Ask the Guild for what was typed. KinFolk's
amount box and "bring or supply the mats" choice are not copied: Requests has its own amount and note.

0.13.1 (the user, 2026-11-23: "make it report lockpicking from rogues as well., also the list of my professions
should be scrollable, and everything should be right clickable and have some sort of selection/index menu
depending. Also some of the fonts are hard to see on the new backgrounds."):

- **Lockpicking.** Read with `C_SkillInfo.GetSkillLineInfoByID(633)` (the call the client's own character pane
  uses for weapon skills; 633 is classic's number for Lockpicking, a lead), at login and on `SKILL_LINES_CHANGED`,
  else by walking the skill lines for skill 633 or the name "Lockpicking". Kept as a profession of one recipe,
  Pick Lock (spell 1804), so it is told in the hello, listed under the secondary professions ("opens lockboxes"),
  and found by searching "lock" or "lockbox"; its card says to bring the box, its whisper asks to open one, and it
  cannot be planned. `/dw diag`, line "Lockpicking".
- **Your professions** in the Crafters corner are a list that turns with the mouse wheel; a click shows that
  profession's crafters.
- **Right-click menus** (`Kit.Menu`, `Kit.RowMenu`, `Hub.Index`). A line of any list: what a left click does,
  its own buttons, and what its page adds (Crafters: invite, ask, a request to each crafter by name, search;
  Roster: whisper, invite, their recipes). A line with nothing to offer: the section's pages. A section in the
  sidebar or a tab: its pages. The window anywhere else: every section and the pages of the one on screen. Also
  the scanner's enemies (Watch page, kill on sight, ignore) and a chat line's sender. A click elsewhere
  (`GLOBAL_MOUSE_DOWN`) or Escape closes a menu.
- **Camp placeables** (the user: "automatically update the campfire if a guild member with dawnwatch puts something
  down, example, 'iron oven'"). This game lets a player put down some 35 things at a camp besides the fire (iron
  oven, anvil, master forge, loom, tanning rack, mana well, fishing hut ...). Each is known by the spell that puts
  it down (`Config.CAMP_THINGS`, 13071xx to 13073xx like the tent and the chair; from ForeverAuras' spell-name list,
  a lead) or by its name; the recipes that make them never count (`CAMP_NOT_CASTS`, from AtlasLootClassic_Crafting's
  recipe list, and the open book). At the player's own camp it joins "ready"; at a guildmate's camp a message `CA`
  goes to the guild: every copy shows "<thing> (put down by <name>)" at once and the camp's owner writes it into the
  camp (and is told who put it down); where no camp stands it makes one. A better fire lit at a guildmate's camp
  raises its grade the same way.
- **Readability on parchment:** darker ink (the faint colours most), colours written into a text darkened to a
  lower brightness, no light shadow under the letters, nothing smaller than 11 on parchment, the parchment's dark
  rim cropped off and a light wash over it, lighter cards.

0.14.0 (the user, 2026-11-23: "integrate with auctioneer and bagnon to check for mats inside of bank, and also to
look at prices. When fetching prices, prefer the most up to date price, from any dawnwatch user using the addon
(should only apply to those on the same server type)"). Installed here is **Auctionator** (version 352), not
Auctioneer; the bridge is to Auctionator.

- **Bagnon** (`Bridges.BagnonCount`): BagBrother's saved data `BrotherBags[realm][character][bag].items[slot]` =
  `"item"`, `"item;count"` or `"item:...;count"`; on Forever the realm key is `forever` and characters are
  "First Last". Bags 0-4 are bags; -1, -3 and above 4 the bank; keys ending in `*` (a guild's bank) are skipped.
  The plan's "have" (and the Crafters cards' "you have") adds this character's bank as Bagnon last saw it when
  the game counts less (never at the bank, where the game's count is live; read again a second after the bank
  closes). The player's other characters (all of them under `forever`, whatever their realm) are shown beside,
  never counted. Read only; never sent.
- **Auctionator** (`Bridges.AuctionPrice`): its public API `Auctionator.API.v1.GetAuctionPriceByItemID` and
  `GetAuctionAgeByItemID` (days since seen, nil over 21: taken as 22). A price's freshness is its day.
- **Shared prices** (`Features\Prices.lua`, messages `PQ`/`PA`): a page that shows materials asks, a moment later,
  for those not priced today (12 per question, not again within 10 minutes), over the guild and the party or
  raid. Whoever's own Auctionator has a fresher day answers after 1-4 s, leaving out what another answer already
  told; everyone on the channel keeps what they hear. The freshest wins; on the same day the player's own. Each
  message carries the **server type** `<rules>-<hardcore>-<faction>` (`C_GameRules.GetForeverExperiencePreset`:
  C Classic / E Enhanced; `IsHardcoreActive`; Alliance/Horde): another type is neither answered nor believed.
  Heard prices are kept per server type, account-wide, 30 days, at most 3000. Settings: "Bagnon", "Auctionator"
  (Other addons) and "Auction prices" (What you share). `/dw diag`, line "Prices".
- Shown: the plan's rows ("2 to get (9s)", "in your bank 6", "your other characters 7", a tooltip with the price,
  its day and who saw it), the plan's summary ("about 11s to buy"), a Crafters card ("about 11s to buy the rest").

0.14.1 (the user, 2026-11-23: "why are the potion icons not popping up when i am looking through all of the
craftable items? i only see the reagents, when i look at hte potions, its just a W icon"). 0.13.0 showed a recipe's
own spell icon (`C_Spell.GetSpellTexture`), which for many profession recipes is no picture of the product (the
"W" was most likely such a spell's placeholder icon; not seen by me). Now `Artisans.OutputOf(recipe)`: the item
the player's own book said it makes (`outputItemID`, now kept in the recipe book), else
`C_TradeSkillUI.GetRecipeSchematic(recipe, false).outputItemID` for any recipe (the client's own crafting orders
ask it about recipes the player does not know: `Blizzard_FrameXMLUtil\ProfessionsUtil.lua:157`), else the item of
the recipe's name if the client knows it; the spell's icon only when none of these says.

0.14.2 (the user, 2026-11-23: "we also need them to show the tooltip of the item when moused over, the name should
also be in [ ]"). Recipe and material names on the Crafters page and the Plan page are item links
(`Kit.ItemLink`: `[Name]` in the quality's colour from `C_Item.GetItemQualityByID`; `Kit.SpellLink` for a recipe
whose product is not known). Rows take hyperlinks (`Kit.Links`: `SetHyperlinksEnabled`, `OnHyperlinkEnter` shows
`GameTooltip:SetHyperlink`, a shift-click puts the link in chat with `ChatFrameUtil.InsertLink`). A recipe's icon
carries the same link (`icon:SetLink`), and a right click on it is its line's. A plan row's tooltip is the item's
own with the price and counts under it (`Kit.LinkTip`). `GameTooltip:SetHyperlink` is not in this build's API
documentation but its own auction house calls it; the test harness now accepts tooltip methods Blizzard's code
calls anywhere in this build.

0.15.0 (the user, 2026-11-23: "lets add achievements, and icons/markers for master crafters such as 300 herb, 300
alchemny, etc."). `Features\Achievements.lua`, `UI\AchievementsTab.lua` (Guild, Achievements).

- **Skills** of every profession, gathering ones included, from `C_SkillInfo.GetSkillLineInfoByID(line)` (skill
  lines 171 Alchemy, 164 Blacksmithing, 333 Enchanting, 202 Engineering, 182 Herbalism, 165 Leatherworking, 186
  Mining, 393 Skinning, 197 Tailoring, 755, 773, 185 Cooking, 129 First Aid, 356 Fishing, 633 Lockpicking: classic's
  numbers, a lead), at login and on `SKILL_LINES_CHANGED`. Told beside the hello in a message of their own, `SK`
  ("171:300,182:300"; the hello is near the size limit), only while "My recipes" is shared; heard ones kept in the
  guild's saved data. A guildmate on an older Dawnwatch: the skills of their recipe lists stand in.
- **Achievements**: Master <profession> at 300 (`Config.MASTER_SKILL`; titles Master Alchemist, Herbalist, Miner,
  Skinner, Cook, Angler, Field Medic, Lockpicker ...), Two Masteries (two primary professions at 300), Level 60
  (`Config.MAX_LEVEL`, from the roster). Each is tri-state per member (earned, known not earned, unknown); one that
  turns earned while known not earned before is told in chat ("<name> earned Master Miner!", setting
  `achieveNotice`); one first seen already earned is only noted.
- **Marks**: the profession's icon in a ring of gold (`Kit.Marks`, `Kit.Icon`) after a master's name on the roster,
  beside the name on their card, after a master among a profession's crafters (Crafters), and "N masters" on the
  profession's bar. Pointing at one names it.
- A bug the deliberate breaks found while building it: `x and false or nil` is always nil in Lua, so "known not to
  have it" had read as "unknown" and a first mastery in a new profession would never have been told.

0.37.0 (the user, 2026-12-13: "we also need to work on the raid loot page, it needs to show loot history, even if
gargul isnt installed, it should show loot/roll history for personal (your dungeon,raids) and then guild-wide (different
tabs)"). A new file (`Features\Drops.lua`): the game must be started again.

- **Where it comes from, without Gargul**: the game's own loot lines in chat (`CHAT_MSG_LOOT`). Its documentation gives it
  no `SecretInChatMessagingLockdown`, where `CHAT_MSG_GUILD` and `CHAT_MSG_SYSTEM` (the /roll lines) have it
  (`ChatInfoDocumentation.lua:1623, 1816, 2454`): of the three, only the loot lines are sure to reach an addon inside an
  instance. Read with the client's own wordings (`LOOT_ITEM`, `LOOT_ITEM_SELF`, `LOOT_ROLL_WON`,
  `LOOT_ROLL_ROLLED_NEED`, the `_NO_SPAM_` "won" lines that carry the roll, `LOOT_ROLL_ALL_PASSED` ... read from `_G`,
  the English ones where a client lacks one), each turned into a pattern that keeps the arguments' order ("%2$s").
  The boss: `ENCOUNTER_END` (no secret flag either) within ten minutes in the same place, or the game's loot history
  (`C_LootHistory.GetSortedInfoForDrop`, `GetInfoForEncounter`) where this client keeps one; that history also gives
  everyone's rolls, and its end and the chat's "won" line are one (matched by the item's number: the two may write the
  link differently). Only in a dungeon or a raid (`GetInstanceInfo`: `party`, `raid`).
- **My Loot** (Raids & Events, `/dw myloot`, also `/dw rolls`): what this character got there and every roll it made,
  kept on the character (`DawnwatchCharDB`, `loot.list`; uncommon and better, 1000 at most, a year): how it was got
  ("won on Need 93", "looted", "from the loot master"), or how the roll went ("rolled Need 41; won by Brann Oakheart
  (Need 88)", "passed; everyone passed"), the boss, everyone's rolls (Need first, by first name). By run (a place,
  each within two hours of the one before), every roll, or everything; a quality choice and a search; the last 30
  days counted at the foot.
- **Guild Loot** (Loot History until now; `/dw loot`, `loothistory`, `guildloot`): the rare and better items
  guildmates got in dungeons and raids, with Gargul's awards; an item found and awarded within half an hour is one
  (the award, with the find's place and boss). By run or by member and item; raids, dungeons or both. Each member's
  Dawnwatch sends their own at once; a guildmate the roster does not show running Dawnwatch is sent by one who saw
  it, after 25 to 70 seconds, if nobody has. The same item to the same member within a quarter of an hour is listed
  once. An officer can take one out. Settings › Automatic › Loot: "Share my finds with the guild" (`shareLoot`).
- **How it travels**: a sheet book like the loot history's (`GD`, scope `L`), one sheet an hour (UTC), `D<yyyymmddhh>`
  then `b`, `c` ...; a find `key:item:to:at:how:roll:place:boss:flags:revision` (base 36; how `n` Need, `g` Greed,
  `d` Disenchant, `l` looted, `m` from the loot master; flags `r` raid, `x` taken out); its key the item, the member and
  the five minutes, so two who saw it write the same. Ninety days kept. Older versions do not know `GD` and ignore it.
- **Also**: a page's tooltip says the version that renamed it (`wasIn`); `/dw diag` has a line "Loot and rolls" (lines
  heard and read, rolls, ends, the game's history, bosses, what is kept and waiting); `Drops` is among the parts that
  need a restart. A loop found while building: the book's own signal is `DROPS_CHANGED`, so the page signal is
  `FINDS_CHANGED`.
- **Tests**: `mock_loot.lua` prints the game's loot lines (choices as made, then the rolls, who won, "receives loot"),
  in the client's own wording, with the game's option of no line per roll; a dungeon; a boss's death. Three scenarios
  (a dungeon's rolls and loot on My Loot and Guild Loot; a guildmate without Dawnwatch, Gargul's award and the find as
  one, raids and dungeons, taken out, sharing off; another language, the roll in the won line, the game's loot history
  not counted twice, a sheet that does not read), 20 deliberate breaks.

0.36.0 (the user, 2026-12-13: "the promotions setup seems really weak, its not giving me any info from kinfolk about
people, it's also not really helping me, I need it to be a tool that helps officers decide whether or not a guildie
deserves promotion, is there any way to use teh guild history to see when they joined, who invited them, etc.").
Two new files (`Features\History.lua`, `UI\HistoryTab.lua`): the game must be started again.

- **Why Promotions showed nothing of KinFolk**: 0.34.0's import had never been run on the user's computer (no
  `sheet_pathkin` in the saved data), and its button sat on Paths Setup. Now the officer's own KinFolk is read
  directly at login (nothing to click), and Import from KinFolk is on Promotions itself, top right, with a gold line
  over the record until it has been done.
- **The game's guild log** (`GetGuildEventInfo`: invite, join, promote, demote, remove, quit, with both names and the
  time elapsed to the hour) says who invited whom, who joined, who promoted or demoted whom, who left and who removed
  whom. It holds only its latest events, and News kept 300 lines without the invitations or the "by". Dawnwatch now
  keeps all of it (`Features\History.lua`, see "Guild history" below), on every member's computer, read at login and
  on each `GUILD_EVENT_LOG_UPDATE`.
- **KinFolk's record** (the user's saved data, 2026-12-13, key names and counts only): 223 members, former ones
  included; the inviter for 211; joins (181 from the game's log, 30 KinFolk saw come); 462 changes of rank (134 up,
  328 down; 179 name the officer); 69 left (14 removed); a log of 1234 lines since 5 Nov. 272 of the demotions name
  nobody and came in four bursts of 22 to 171 within minutes: the guild's ranks being reordered (KinFolk records every
  member's rank number moving), not demotions. A change nobody is named for, among 8 or more within ten minutes
  (`History.RESHUFFLE`), is left out; on the user's data that keeps 125 + 9 promotions and 54 + 2 demotions.
- **Batches**: the named demotions came in batches too (27 within ten minutes, 18 by one officer). They are real, so
  they are kept, but a rank given to many at once says nothing about one member: the record says "demoted to Initiate
  by <officer>, with 17 others at once" and does not show it red (`History.Together`, `History.BATCH` = 4).
- **What members do**, as this computer sees it from 0.36.0 on, while it is online: calls for backup made and ridden
  to, crafts made for others (the taker of a request the asker marked done), guild events put up and signed up for
  (Going), board posts. Each thing once, kept 120 days.
- **Promotions** (`UI\PromotionsTab.lua`): the list says "invited by <first name>" and the days since the join ("seen
  N days" where only this computer's first sight is known). Picking a member shows their record, a scrolling list:
  the step and what is met; IN THE GUILD (since when and how known, invited by, left or removed and came back, whom
  they brought in and how many stayed, the rest from KinFolk); RANKS (the current one since when, up to 6 changes,
  who made each); LAST 30 DAYS (what was seen, raid loot won, levels); ABOUT THEM (online or last seen, alt of or
  alts, profile, notes, officer note, the recruit sheet). Whisper beside the name. Below it, the officers' word,
  Promote and Say No as before, set closer together. `ns.Hub.OpenRecord(name)` opens a member's record.
- **Officers › Guild History** (`UI\HistoryTab.lua`, `/dw guildhistory`, also `/dw guildlog`, `/dw joins`,
  `/dw departures`; `/dw record` opens Promotions): every join, invitation, rank change and departure kept, newest
  first, coloured by kind; a search by name and a choice of kind; the last 30 days counted; who brought members in
  the last 90 days and how many are still here; where it comes from. Their Record opens the picked member on
  Promotions; Read the Guild Log asks the game for its log again. Within the same hour (the log tells no closer) a
  member's story reads in order: left, rank, joined, invited.
- **The import** (`PK`) now also sends who invited each member and the latest 3 rank changes that name an officer, in
  a field `x` of its own: 0.34.0 and 0.35.0 read the members' lines (`m`, exactly 8 parts each) as before and skip
  `x`. "Imported N members: X join dates, Y inviters, Z welcomes, W path steps; sent to the guild in K parts."
- **Two weeks in the guild** also count from the first join the guild's history knows ("joined 6 Dec (the guild
  log)"), the earliest of every source as before.
- **Tests**: `sim.logEvent` writes the stand-in game's guild log; the KinFolk stand-in carries inviters, officers'
  names on rank changes, a removal and a reordering of eight members. Three scenarios (the history from the log and
  KinFolk with the reordering left out and a batch said; the record, Import from KinFolk on the page and Guild
  History, and the page after a /reload that left History.lua out; the import's field `x` for an officer without KinFolk, and a member's forged one), 19 deliberate breaks. `History` is among the parts `/dw` says need a restart.
  A bug found while building: a local `items` in the record's loot count hid the list's own `items`.

0.35.0 (the user, 2026-12-12: "for the watch window, let it be scrollable, let targets be clickable, (so that they can
easily be clicked from the watch list and targetted in-game and attacked) Let it be resizable, and just more
customizable in general."). No new file: a `/reload` is enough.

- **A click targets** (`UI\Scanner.lua`): over each name in the watch window (`DawnwatchScanner`, "the scanner" in the
  code) lies one of the game's own secure buttons (`SecureActionButtonTemplate`) running `/targetexact <whole name>`,
  as if typed; with "Targets them and attacks" chosen, `/startattack [harm,nodead]` after it. Only a plain left
  click runs it (`type1`): shift-click (kill on sight), alt-click (ignore) and right-click (the menu) stay
  Dawnwatch's own and target nobody. Registered for press and release with `useOnKeyDown` false, so the game acts
  once, on the release, whatever "cast on key down" says. The game targets only players drawn near: a click that
  finds nobody gets the game's "Unknown unit." (filtered for a second after Dawnwatch's own click, as TrueSpy does)
  and Dawnwatch's own line instead, once in 5 s per name. `/targetexact` and `/target` are this build's secure
  commands (`SlashCommands.lua`); TrueSpy's rows do the same (read for the fact only).
- **In a fight** the game lets no addon show, hide, move, size or re-point a secure button or the window holding it.
  So the window holds still: each button keeps its name where it was (one out of sight is shown "gone"), whoever
  comes near in the fight takes the places left, on a panel below the window when it has no room (`tail`, not
  protected), and becomes clickable when the fight ends; "+N" in the head counts those with no place. Moving,
  sizing, scrolling, showing and hiding wait for `PLAYER_REGEN_ENABLED`, and say so. "Opens the Watch page" keeps
  the window free in fights: no button is made (once made in a session, they stay until `/reload`). A client
  without the template lists as before and says a click cannot target.
- **Scrolls and sizes**: the mouse wheel over it scrolls by a name (a thin mark at the right shows where); its
  bottom-right corner (`Kit.Grip`, which now takes `may()`) sizes it from 170 to 560 wide and up to 820 tall; up to
  40 names; width and height kept (`hub.scanW`, `hub.scanH`).
- **Settings, Watch Window** (a page of its own beside Enemy Watch; `/dw watchwindow`, `/dw scanner`): when it
  shows (moved from Enemy Watch), what a click does, text size (small, normal, large), order (most dangerous, newest,
  highest level, by name; kill on sight first and reports after in each), background (solid, faint, none), columns
  (threat mark, level, class or reporter, how long ago), shrink to the names listed, lock (no drag, no corner), First
  Size and Place, Show or Hide It. Settings `scannerClick`, `scannerText`, `scannerSort`, `scannerBack`, `scannerFit`,
  `scannerPip`, `scannerLevel`, `scannerClass`, `scannerAge`.
- **Tests**: the mock's secure button now picks its attribute by keys and mouse button as the game does
  (`SecureButton_GetModifiedAttribute`); `mock_target.lua` targets by whole name, says "Unknown unit." through chat
  filters, and attacks. One scenario (clicks, keys, attack, wheel, corner, every choice, the page, a fight, page
  mode, a client without the template; 46 checks), 27 deliberate breaks. The bank scenario "one ask is enough" now pins
  its two waits: since 0.34.0 more random draws elsewhere had moved them apart and hidden a break.

0.34.0 (the user, 2026-12-12: "we need to import data from kinfolk, if its useful data, for example our guild is over a
month old and we have used kinfolk almost the whole time. but I want to replace kinfolk with dawnwatch, so I need all of
the saved anniversaries, check ins, etc. to carry over from kinfolk and affect the new promotions/advancements
section"). No new file: a `/reload` is enough.

- **What KinFolk holds** (read from the guild's own saved data, 2026-12-12, key names and counts only; KinFolk 0.18.36's
  code read for what its fields mean, nothing copied): an officer's KinFolk keeps a record per member (`guilds`:
  `members[key].joined` from the game's guild log, a typed date or its own first sight, `joinSource`, `firstSeen`,
  `ranks` = each change of rank with its time, `contacted`), the officers' tasks (its "Say hello to ..." follow-ups,
  done or missed: KinFolk's check-ins of new members) and, in `community`, its guild path's ticks (`pathAuto`, with
  officers' changes in `pathSet`). For the guild's 138 members then: 135 join dates (121 from the game's log, 14
  KinFolk saw come), 3 there before KinFolk first looked, 57 last changes of rank, 9 welcomes (the other done hellos
  were for members since gone), 45 path ticks (trial passed 15, first raid 12, three gifts to the bank 11, a
  profession at 300 7). Recruits' own check-ins (`checkInDone`) were never used. KinFolk's anniversaries are worked
  out from the join dates, so they come with them.
- **The import** (Officers, Paths Setup: Import from KinFolk; `/dw kinfolk`): an officer with KinFolk enabled reads
  it (`Bridges.KinFolkMembers`: members in the roster now, by whole name; the join from the game's log or a typed
  date, else KinFolk's first sight marked "already there"; the rank they hold now since their last move to it; the
  first welcome; KinFolk's path steps with officers' changes) and sends it to the guild as one to eight sheets
  `kin1`.. (`PK`, scope `D`, 3600 letters of members each; about 5.5 KB, two sheets, for 138), all of one import
  stamp. Another import replaces it whole and removes parts it no longer needs. Only officers' sheets are taken.
  It stays after KinFolk is removed: KinFolk itself need not stay.
- **Two weeks in the guild** count from the earliest of: KinFolk's join, an officer's date, a join this computer's
  guild news saw (`News.Joined`: the game's guild log, its chat line, the roster), and the first sight at the rank as
  before. A member KinFolk found already there is "in the guild by" KinFolk's first look. The member's path and
  Promotions say where the date comes from ("joined 5 Nov (KinFolk's record)").
- **Promotions** shows the rest under the request: "From KinFolk: welcomed by X, 14 Dec; Guardsman since 20 Nov;
  first raid, 6 Dec; gave 3 items to the guild bank, 6 Jan." As evidence for the officers' word: Dawnwatch does not
  turn KinFolk's ticks into Helpful or Raid ready by itself.
- **Guild anniversaries** (News: at the top of All, and "Anniversaries today"; `/dw anniversaries`): 1, 3 and 6 months
  and every year from the join date (`Paths.JoinedAt`: KinFolk's, an officer's, the guild news'; not an "already
  there" date), on the day of the month they joined, the month's last day when it is shorter. Congratulate says
  "Happy 1 month in the guild, Name!" in guild chat, once (kept 400 days). One chat line a day, Guild news kind:
  "Guild anniversaries today: Name (1 month), ... Congratulate them on the News page: /dw news". The day the import
  was read there were two.

0.33.0 (the user, 2026-12-11: "sometimes when linking from gear guide, things dont actually link to chat. Also horde
only items should not show for alliance characters, vice versa. Also, we should perhaps take into account character
racials too, when consiering bis, pre-bis, etc. since the raids are out now, we want to have a 'bis' (from the new
bosses (confirmed loot)) and then pre-bis for people gearing up for raids"). Only `Dawnwatch_Data\GearGuide.lua`
changed of the data, no new file: a `/reload` is enough.

- **Links into chat** (`Kit.ChatLink`, every page): the link that goes in is now the game's own (`C_Item.GetItemInfo`
  on the item string, as the bags give it; a spell's from `C_Spell.GetSpellLink`), never the one Dawnwatch drew (its
  own colour, a short item string, and "item 1234" in white when the client had not the item yet), which the chat
  line took and the server did not pass on. An item the client has not loaded is asked for and goes in when it comes
  (`GET_ITEM_INFO_RECEIVED`, within `Kit.LINK_WAIT` = 5 seconds; one the game does not know is said so). With no chat
  line open, one is opened with the link in it (`ChatFrameUtil.OpenChat`), as the game's own shift-click in the bags
  does; before, `InsertLink` did nothing then. A bare `item:N` (an icon with no text of its own) links too now.
- **Raid BiS** (the guide opens on it; Pre-raid a choice away, kept per character; `/dw guide raid`, `/dw guide pre`):
  the best with the loot WoW Forever's raids are known to drop, The Barrow Deeps, Hyjal Summit and Onyxia's Lair as
  AtlasLoot v3.2.0-fix8 lists them for Forever, and since 0.39.2 the 76 drops more that wowtbc.gg's and Method.gg's
  loot tables agree on item for item (`tools\data\gear-guides\raid-loot-forever.txt`; every boss has loot now, the
  Barrow Deeps' prison wing only in part; Hyjal Summit's trash too): 359 items with tier 1. Tier 1: 18 sets, 108 pieces, each bought with a
  "Corrupted <slot> of the Warden/Sentinel/Harbinger" token; 72 have a token a boss is known to drop (the gloves' and
  leggings' tokens are not placed yet). 49 items that came with the raids' build and that no list places stay out,
  of pre-raid too. Numbers as build 1.60.1.71427 and the server's hotfixes had them on 16 December 2026 (the raid
  rework of 14 December: most raid loot to item level 68-72, tier helms 70). By Dawnwatch's score, or (0.39.2)
  **Wowhead's raid sets**: read in the user's own Chrome on 16 December 2026 (`tools\data\gear-guides\wowhead-raid-wowf.txt`,
  the whole read in `research-2026-12-16\wowhead-raw-2026-12-16.txt`), 22 of its 28 guides had one, 29 sets (Holy
  Priest, the rogues, Restoration Shaman and Demonology still pre-raid). The Guide choice lists them after Dawnwatch's
  score ("Wowhead: True BiS"); each phase keeps its own choice (`raidGuide` beside `guide`); a set's item no boss is
  confirmed to drop scores against the raid best and may pass 100. Wowhead's per-slot lists stay the 3 December read
  (about half now mix raid loot in). Method.gg had raid lists for 3 of its 27 specs then, not in Dawnwatch. No pick of
  Dawnwatch's puts on more of an equip limit than the game allows (one of The Watchers' signets, one crafted tier
  piece). The Princess quest's rings have a side now (Thrall's Resolve, Eye of Orgrimmar: Horde; Songstone of
  Ironforge, Magni's Will: Alliance). The pick and the next 5 (the user's "bis, top 5 below bis"); no PvP rewards in that phase.
  The tool's report: `docs\dawnwatch-gear-data.md`.
- **Sides**: an item only the other side may have is not shown (lists, picks, Find by name, sets). The side is the
  game's own (`Flags_1` 0x1 Horde, 0x2 Alliance; `AllowableRace`; the reputation it asks for, under Alliance or Horde
  Forces: Theramore Expeditionary Force, Darkspear Raiders, the battlegrounds), else AtlasLoot's Alliance and Horde
  lists, else a PvP set named for one side's rank (WoW Forever's own Champion's and Lieutenant Commander's sets carry
  no side in the data): 346 items for the Alliance only, 370 for the Horde. A guide's pick for the other side becomes
  this side's version (`OppositeFactionItemID`, else the same name and slot: the two Ironbark Staffs). 100 is the best
  the player's side may have.
- **Racials** (the race choice beside the weapons; the player's own to start, `UnitRace`'s third answer; only their
  side's races that may be the class): Dawnwatch's picks are made per race by the tool from the game's own racials
  (passive spells of the race's skill line): Human, Spirit 10% more; Gnome, Intellect 5% more for a class with mana;
  Tauren, Stamina (health) 5% more; Dwarf, 1% hit (attacks and spells), so 1% less from gear. The others' passives
  (crit, dodge, haste by percent) and every cooldown change nothing about which gear is best; WoW Forever's races have
  no weapon-skill racials. Hit counts only up to the spec's aim (Method.gg: 8% for melee, ranged and tanks, 17% for
  casters; none for healers), less the race's own; a pick passed over a higher score for that is marked "hit at the
  aim". Before the raids, Method.gg's and Wowhead's lists are as they were; the race counts for Dawnwatch's score.
- **The tool** (`tools\dawnwatch_gear.py`, build 1.60.1.71346): two fixes its tooltip checks found, a chest's armour
  (it read row 20 of `ArmorLocation`, all zeros) and a set bonus's sum (`${$m1/-1000}` kept the sign: "by -30 sec.").

0.32.0 (the user, 2026-12-11, in the Claude Doc made from a guide someone else wrote for a "0.28.2-maps" build: every
item of Paths & Promotions "Build using in-game icons", rough ETA "Build", the icons "Build using in-game icons", the
rest skipped or later; then "need somewhere for officers to change the MOTD, news, etc that are integrated in teh
default game"). The guide was read for what it asks, nothing of that build was installed or copied. **New files**:
restart the game.

- **Paths & Promotions** (Members, `/dw paths`): the game's ranks lowest first (`GuildControlGetRankName`, or the
  ranks someone holds), what each means, how many hold it ; the player's path with the game's ready-check marks
  (`UI-LFG-ReadyMark` / `DeclineMark` / `PendingMark`, `Kit.Mark`) and why ; Notify an Officer. See "Paths and
  promotions" below.
- **Promotions** and **Paths Setup** (Officers): the inbox, the officers' word, Promote, Say No ; the paths as typed
  lines. **Guild Info** (Officers, also any rank the game lets set the message of the day): the message of the
  day by the game's `/gmotd`, the guild information drafted for the game's own window, the game's news pinned.
- **The game's own button** (`UI\GameButton.lua`): one window shared by Promote (`/gpromote`) and the message of the
  day (`/gmotd`), the same way as Add a Member's `/ginvite` (0.25.1). `C_GuildInfo.Promote` is not marked restricted
  in this build's documentation but `Invite`, not marked either, was refused ; `SetMOTD`, `SetInfoText`,
  `SetNote` and `SetGuildRankOrder` are marked. Dawnwatch calls none of them; the mock refuses them all.
- **My Profile**: "Inquisitor service" and "PvP is my main interest" (which ticks PvP ; clearing PvP clears it), two
  flags at the end of the hello (`svc`, `pvpmain`), shared only with Share my profile.
- **Roster**: the game's ready tick beside a member who meets a step, a Ready filter, a line on the card.
- **Rally, a rough time** (D4): Ride to Aid sends `eta` (seconds, 1..7200) at the end of the `A` message, worked out
  from `Geo.Yards` to the call and the speed (the mount ridden, else 11.2 yd/s from level 40, else 7): nothing when
  the distance cannot be trusted (another continent, an instance). Receivers count it down; the rider's own is
  worked out afresh. Calls and the banner say "about N min (rough)" ; nobody is ever said to have arrived.
- **Icons** (E2, the user's pick: the game's own): Paths `INV_Misc_Map_01`, Notify `INV_Letter_02`, Promote
  `Spell_ChargePositive`, Say No `Spell_ChargeNegative`, rough time `INV_Misc_PocketWatch_01`, the message of the
  day `INV_Scroll_03`, news `INV_Misc_Note_02`, eligible the ready-check atlas (`Kit.GAME_ICON`). The guide's
  Route went with its maps (skipped) ; Character keeps its sidebar icon.

0.31.0 (the user, 2026-12-10/11: "why is the dawnwatch addon using so much memory", then "yes" to the three fixes
proposed, and "we are going to remove raid singups and only have like a loot history, and we will probably just use
gargul for loot and discord for raid planning"; asked which: remove raid planning, loot handling, reserves and
points; "I still want a loot history to know which people recieved what armor when we do raids"; Gargul's awards
shared with the guild; "remove dungeon runs, keep events"). **New files and a new addon folder**: restart the game.

- **Memory** (measured in the mock with the user's own saved data): what the files build at login
  went from about 9.2 MB to 3.4 MB; saved data is unchanged at about 2.3 MB (the client counts both).
  - `Achievements.Check` made about 730 KB of garbage a run (every member's skill lines rebuilt); it now asks
    `Artisans.MemberSkill` for the one line it needs: 4 KB a run.
  - The Artisans index was dropped on every roster change (and rebuilt on the next look, about 700 KB); it is now
    dropped only when what it is made of changes (a guildmate's recipes, KinFolk's crafters).
  - `Data\Recipes.lua` and `Data\GearGuide.lua` (about 4.8 MB built) moved to a companion addon,
    **Dawnwatch_Data** (`## LoadOnDemand: 1`, `## Dependencies: Dawnwatch`). `Compat.BigData(key)` loads it the
    first time Show unlearned, the Plan's recipe names or the Gear Guide need it, takes `DawnwatchData` into
    `ns.Data` and clears the global. Without the folder those pages say so and everything else works.
    `tools\dawnwatch_recipes.py` and `tools\dawnwatch_gear.py` write into it.
- **The raid tools went** (moved, not deleted, to `attic\dawnwatch-0.30-raid-tools\` with their tests, previews and
  a README): Raid Nights, Discord Sign-ups, Lineup, Teams, Loot (roll-offs, by the loot rules), Loot Master (0.29.0),
  Loot Rules, Reserves, Points and the raid journal; group runs on Events (guild events stay; an older client's
  group run is not shown). Ledger editors went with them (only the owner changes a record now) and so did
  `Kit.ReadOnly`. Raid Tools left the sidebar; LEADING is shown to officers only. A one-time cleanup drops the
  removed parts' saved data (`db.raidToolsGone`). Classes & Roles and Help Wanted lost their team choices; a
  member's role comes from their profile (`Roster.RoleOf`).
- **Loot history from Gargul** (`Features\LootLog.lua`, Raids & Events › Loot History). See "Loot history" below.
- **DawnwatchAPI version 2**: `GetLootHistory(who, itemID, since)` and the event `Dawnwatch_LootChanged`;
  `GetReservers` answers an empty list; the reserve events are accepted and never called.
- Packaging: `tools\dawnwatch_package.py` packs both folders into one zip and checks both TOCs give one version.

0.30.0 (the user, 2026-12-05: "in the crafting part, we should make it to where every recipe shows when a checkbox
is clicked 'show unlearned' or something like that. so that people can plan crafts even if the guild crafter is
lacking"). **A new file** (`Data\Recipes.lua`): restart the game once, a `/reload` does not load it.

- **The data**: `tools\dawnwatch_recipes.py` writes `Data\Recipes.lua` (`ns.Data.RECIPES`, 2,493 recipes of 12
  professions, 2,433 item names, about 300 KB) and the report `docs\dawnwatch-recipes-data.md`. Which recipes WoW
  Forever has, their profession and skill: AtlasLoot's table for WoW Forever (`PROFESSION_DATA.FOREVER`, GPL v2,
  read as data and credited in the README; its 26 Poisons left out). Materials, the item made, names: the game's
  own tables of build 71139 with WoW Forever's hotfixes (`SpellReagents`, `SpellEffect`, `SpellName`,
  `ItemSparse`); they differ from AtlasLoot's for 9 recipes, and the game's are kept. WoW Forever moved some
  recipes (Major Healing Potion is First Aid's, recipe 1244436).
- **The skill to learn**: AtlasLoot's WoW Forever table says 1 for about 1,100 recipes: a trainer's skill to learn
  is the server's and in no table of the client. Known for 1,780 (WoW Forever's number above 1, or Classic's where
  WoW Forever kept the recipe's yellow and grey levels); for the other 713 the page shows the skill it turns yellow
  at, marked `~` (it is learned at or below it). KinFolk's own copy of these levels was only read to understand
  AtlasLoot's columns (it is all rights reserved and not used).
- **Crafters page**: a **Show unlearned** box beside Crafter online (the two untick each other: nobody makes an
  unlearned recipe). Ticked: a search also finds every recipe nobody in the guild has learned, by its name or a
  material, after the guild's ("Engineering, skill 1, not learned in the guild", "uses Thorium Bar"), with what it
  takes and Add to Plan (no Ask the Guild, Request or Whisper: nobody to ask). Nothing typed: the professions
  nobody has show too, every bar says how many recipes the profession has and how many are not learned, an open
  one has **Every Recipe**; a profession chosen lists all its recipes (up to 800) by the skill they are learned at,
  the guild's with their crafters among them; one the data does not know goes last. Unticking it puts the
  profession filter back to every profession when the chosen one is nobody's.
- **Each recipe once**: one the guild has (by number, or KinFolk's by profession and name) is not listed again.
  The player's own book's unlearned recipes are listed too; for one the data does not know (one the game adds
  later) the scan reads what it takes (`record.unlearnedMats`, this computer only).
- **Names**: the game's own come first (a German client shows German names); the data's stand in until the game
  has loaded an item, also on the Plan page. Auctionator's shopping list still takes the game's names only.
- **What it makes**: the game's answer first, then the data's, then the item of the recipe's name.
- **Plan**: an unlearned recipe is planned like any other; its line says "not learned in the guild".
- **Cost**: in the mock, the first tick 11 ms, the first search 23 ms (each recipe's search text worked out
  once), later searches and redraws 3 ms, Leatherworking's 592 recipes listed in 3 ms.
- **Tests**: two scenarios (36 checks), 21 deliberate breaks. Older scenarios gave real recipes made-up items, or
  checked what is shown of a recipe nobody knows with a real recipe the data now answers for: the whisper check
  uses the real items (2852, 2853); five recipes in four scenarios took numbers the data does not have (993319,
  992963, 992538, 992664; 990001 for an unknown material). The full break run found three old breaks gone quiet
  that way (the item found by the recipe's name, the own book's item, the name in news of a new recipe), and one
  stale after the scan's rewrite; all 875 are caught again.
- **Only the game can show**: the names and icons of items the client has not seen (step 192).

0.29.1 (the user, 2026-12-05: "figur out why thee attunement page is so laggy"). No new files: a `/reload` takes it.

- **Why**: one look at the Attunements page (By attunement) asked `Attunements.Of` for every member on every row:
  3,528 times with 141 members and 22 raids and keys. For a member known from Attune's survey or from their quests,
  each answer read Attune's whole list again (`Bridges.AttuneList`, 72 attunements): 1,427 reads a look. Every look
  also read Attune's 2,780 steps again. Timed in the mock client with the guild's sizes (141 members, 8 known from
  their Dawnwatch, 17 from their quests) and Attune's own data files: **457 ms a look** (By attunement), 680 ms with
  Everything, 48 ms for the redraw a roster read (at most one a second) or a guildmate's message brings, all on one
  frame of the game.
- **The fix**: Attune's list and steps are read once (`Bridges.AttuneList`, `Bridges.AttuneSteps`), and again only
  when Attune's tables are other ones; what a member's progress is (`Attunements.Of`) is worked out once a moment
  and again when a message, a roster read or a new read of Attune's characters changes it. The same look: **10 ms**
  (By attunement), 6 ms (Everything), 4 ms a redraw.
- **Tests**: a scenario (11 checks: the lists read once and again when replaced, a member worked out once a moment,
  again after a roster read with a new level and a moment later); 7 deliberate breaks.
- **Only the game can show**: whether the page now opens and scrolls without a stutter (step 191).
- **Found while deploying it**: at 12:01 that day the CurseForge app installed its project "DawnWatch Official"
  (1821260) into `Interface\AddOns\Dawnwatch`, with files byte for byte the 0.28.0 build, over the 0.29.0 deployed the
  night before (its log: `%LOCALAPPDATA%\Overwolf\Log\Apps\CurseForge`). Until the project's file is newer, the app
  can do that again to any `wf.ps1 deploy`: check `.\wf.ps1 status` before asking for a test in the game.

0.29.0 (the user, 2026-12-04, after a raid night with the Loot page: "we just tested it, and it worked okay, but
we need it to actually distribute loot, and do everything... look at gargul to see how they do verything". The plan,
and how Gargul does it in Dawnwatch's own words: `docs\dawnwatch-0.29-plan.md`. The user's answers: the loot master is
the group's leader, or whoever the game's own Master Looter names; rare and epic items; whether reserved items skip
the loot master is chosen per team; whether this game offers Master Looter is not known, so Group Loot comes first.)
New files: `Features\LootMaster.lua`, `UI\LootMasterTab.lua` (a full restart of the game).

- **Who is the loot master** (`ns.LootMaster`; Raid Tools, Loot Master; `/dw lootmaster`, `lm`, `ml`, `handout`,
  `trades`): the group's leader, by Be the Loot Master; under the game's Master Looter (method 2), the looter the game
  names. A group on Free for All or Round Robin is put on Group Loot when the leader starts (`C_PartyInfo.SetLootMethod`,
  from the click). It stops by Stop, when the player no longer leads or is named, when the method leaves Master Looter,
  Group Loot and Need before Greed, and when the group ends.
- **The call** (`MA` on the group's channel, `MJ` the answers): a guildmate's Dawnwatch joins by itself (`lootJoin`,
  Settings, Automatic, Raid loot) or asks in a notice (Join / No; it waits out a fight). Who joins the group later hears
  the call once. The page lists the group: joined, said no, asked, silent (no Dawnwatch: they pass by hand), offline,
  out of sight.
- **The rolls** (`START_LOOT_ROLL`; quality 3 and 4, no quest items, no legendaries): a joined raider's Dawnwatch
  passes and closes the roll window (`GroupLootContainer_RemoveFrame`), only while the loot master is in the group and
  in sight (`UnitIsVisible`); otherwise the raider rolls as usual and the loot master is told (`MW`). The loot
  master's rolls Need, Greed where Need is not allowed, and answers "will bind" (`CONFIRM_LOOT_ROLL`,
  `ConfirmLootRoll`). A win by the loot master is held, "with you: to decide" on the Loot page; anyone else's win of a
  covered item is named to the loot master with the two hours they have to trade it over.
- **Reserved items skip the loot master** (loot rule `srDirect`, soft-reserve teams, Loot Rules page): the reservers
  in the group roll Need, everyone else who joined passes, the loot master Greeds, so the game gives the item to a
  reserver and keeps it when no reserver rolls.
- **Handing out**: an Award on the Loot page (or Ask in Turn on the Loot Master page: the team's rules for each held
  item in turn) makes the item owed (`MO`); the winner gets a notice, Trade <first name> or Later. Any trade between
  the two puts what is owed into the window, one item a quarter second, six at most, the copy with the least time left
  first; "Trade complete" (`ERR_TRADE_COMPLETE` in `UI_INFO_MESSAGE`) marks delivered what was in the window; a trade
  closed without it delivers nothing. Undo on the Loot page takes the gift back. The loot master clicks Trade
  (`AcceptTrade` is the game's).
- **Trade time** (`Compat.TradeTimeLeft`): read from the item's tooltip by a hidden tooltip and the game's own
  sentence (`BIND_TRADE_TIME_REMAINING`), not `C_TooltipInfo` (Gargul found it fails on Forever). Shown on the page;
  a warning at 30 and at 10 minutes. Full bags (5 slots or fewer) are warned at the start.
- **The game's Master Looter**: an Award while the loot window holds the item gives it from there (`GiveMasterLoot`;
  the candidate by whole name, or by first name when only one matches).
- **`/dw diag`**, "Loot master": the methods the game offers, the method now and its threshold, the player's part,
  and each step once it has been seen working (a pass, a Need, a win, a trade time read, a trade filled, a trade
  complete, a gift from the loot window).
- Gargul (All Rights Reserved) was read for how it does this, "master loot through group loot" on Classic Era;
  nothing of its code, wording or layout is used.
- **Tests**: `mock_zloot.lua` (group loot rolls with Need over Greed and bind-on-pickup questions, one bag, a scan
  tooltip, trades, the game's Master Looter), `scenarios_lootmaster.lua` (three scenarios), `preview_lootmaster.lua`
  (`lootmaster-*.png`), 31 deliberate breaks.
- **Only the game can show** (steps 181-190): which loot methods it offers, whether an addon may roll, confirm and
  close the roll window without a click, whether the trade fills and "Trade complete" comes, and the tooltip's trade
  time.

0.28.0 (the user, 2026-12-04: "i feel like some sections are hard to find, such as the gear page under raids, can we
think of a better categorization system"; three layouts were drawn up, `docs\dawnwatch-layouts\index.html`, and the
user chose "b with the search option added"). No new files: a `/reload` takes it. The window is 22 pixels wider.

- **The sidebar in three groups** (`UI\Hub.lua`: `GROUPS`, each section's `group`): YOU (Home, Character), GUILD (Chat,
  Members, Board, Rally, Crafting, Bank, Raids & Events), LEADING (Raid Tools, Officers, Recruiting); Settings at the
  foot, outside them. A group's name (small capitals) stands above its first section the player may see. LEADING
  folds: folded at first for a player who is not an officer (its name says Show), open for an officer (Fold); a click
  on the name changes it, kept in `Store.db.hub.groups`. A folded group still shows the section on screen, and counts
  what waits in its folded sections beside its name. The sidebar is 160 wide (138 before): "Raids & Events" and a
  count beside it did not fit.
- **Where each page went** (each page's own `Hub.AddTab`, section and order): Character (new): Gear Guide, Gear,
  Attunements, Wishlist, Achievements, My Profile. Members (the key stays `guild`): Roster, News, Nearby, Activity,
  Classes & Roles, Invites. Board: Board, Polls, Help Wanted. Rally: Calls, Watch, Camps, Enemy Watch, Places. Raids &
  Events (key `raids`): Raid Nights, Events, Reserves, Lineup, Points, Loot History. Raid Tools (new, `raidtools`):
  Loot, Teams, Loot Rules, Discord Sign-ups. Officers: Officers, Versions. Settings: General, Look, Chat Box,
  Notices, Automatic, Sounds. The sections Events, Loot, Insights and Camps are gone; 51 pages, as before.
- **New names** (`was` in `Hub.AddTab`; a renamed tab's tooltip says "Called Muster before Dawnwatch 0.28.0."):
  Muster: Calls; the two Requests: Crafting Requests, Bank Requests; Discord List: Discord Sign-ups; History: Loot
  History; Makeup: Classes & Roles; Needs: Help Wanted; Enemies: Enemy Watch; the first page of Settings: General.
  The texts that sent the player to a page's old place name the new one; a call's chat link reads Calls.
- **Find a page** (on the band, left of Rally for Backup; `Hub.Find`, `Hub.Search`, `/dw find <words>`): every word
  typed must match somewhere. The start of a page's name counts most, then its name, its old name and /dw words (its
  key and `Commands.ALIAS`), its section's name, and what it holds (`Hub.About`: "enchant" finds Gear); a name typed
  whole comes first ("gear": Gear, then Gear Guide). At least two letters; up to 8 pages the player may see, in a list
  under the box with the first marked. Enter opens the first, a click any of them, Escape empties the box; another
  page, a click elsewhere or closing the window closes the list. The box never takes the keyboard by itself.
- **Go To** (beside Find): the menu that only a right click on the window opened before (`Hub.Index`), with the
  groups as headings.
- **Every /dw word works as before.** New: `character`, `raidtools`, `find`; `insights` opens Activity; `members`,
  `roles`, `helpwanted`, `discord`, `bis`, `general`, `char`, `me`, `tools`, `leading`, `enemy` in `Commands.ALIAS`.
  `/dw help` lists the words by the new sections.
- **Tests**: `scenarios_layout.lua` (two scenarios, 69 checks: every page's place in order, an officer's and a
  member's sidebar read from the screen, the fold kept and counted, the old words; Find's matching and ranking, the
  box, Enter, Escape, a click, Go To); the scenarios that clicked or named the old places updated;
  `preview_layout.lua` (`layout-*.png`: an officer, a member, Find, Go To); 22 new deliberate breaks.
- **Only the game can show**: whether the box on the band takes and lets go of the keyboard as it should, how the
  group names and the wider sidebar read at the game's font, and the Find list over a page (steps 176-180).

0.27.0 (the user, 2026-12-03: "a way to view your raid Pre-Bis, bis, tier 0.5 set, etc. ... i want it to be easy to
look at recommended prebis, top 10 items below prebis, bis, top 5 below bis, tier 0.5 sets, pvp sets, etc. so that a
person can make their own loadouts as well"; part E of `docs\dawnwatch-0.24-plan.md`). New files:
`Data\GearGuide.lua`, `Features\Guide.lua`, `UI\GuideTab.lua` (a full restart of the game). 0.26.0 was the data's
tools and report only (`docs\dawnwatch-gear-data.md`), never a release of the addon.

- **The data** (`Data\GearGuide.lua`, `ns.Data.GEARGUIDE`, written by `tools\dawnwatch_gear.py`; what it stands on:
  `docs\dawnwatch-gear-data.md`): 28 specs; for each slot Method.gg's picks and alternatives, Wowhead's ranked list
  (and each of its guide's tabs), the 30 best by Dawnwatch's score (`KEPT`), the 5 best PvP rewards; 191 sets (no raid
  sets); 5169 items: every item of the pre-raid pool (4070) and of the PvP pool (961), each with the classes that can
  wear it (the tool's own rules: armour, weapons, `DUAL_WIELD`), so that the page finds any of them by name. About
  630 KB of file and about 2.5 MB of memory once loaded (measured with Lua 5.1 outside the game). **Pre-raid only**:
  the first raids open on 9 December 2026 and nobody knows their loot yet; Zul'Gurub and Ahn'Qiraj stay out (the
  user's answer). When the loot is known, the tool runs again and the page gets raid phases (BiS, the next 5 below it).
- **Raids, Gear Guide** (`UI\GuideTab.lua`, `/dw guide [raid|pre|sets|loadouts]`; 0.33.0: the phase, Raid BiS or
  Pre-raid, under the heading; the race beside the weapons; the player's side's items only): class, spec, guide (Method.gg; Wowhead and
  each of its tabs, "Wowhead: Full melee"; Dawnwatch's score; with the raids Dawnwatch's score and each of Wowhead's
  raid sets, "Wowhead: True BiS", 0.39.2) and three views. The spec starts as the talent tree with
  the most points (`C_SpecializationInfo.GetSpecializationInfo(i)`, 7th return), else the class's first; a choice is
  kept per character (`Store.CharPart("guide")`). The line under the choices names the phase and the guide's writer
  and date.
  - **Best in Slot**: a paper doll of 17 slots with the guide's picks, and the player's own character in 3D wearing
    them (`UI\GearModel.lua`, mode "guide": undressed, every pick tried on). Where the guide names nothing for a slot,
    Dawnwatch's best by score stands in, marked so. Weapons: a two-hander, or a main hand and an off hand, as the guide
    has them; a button shows the other where the lists have both. Beside the doll every slot's pick, then "Still to
    get", the set bonuses and the stats added up (`C_Item.GetItemStats`). Click a slot for its list, in sections: the
    guide's own (Method.gg's pick and alternatives; Wowhead's list with its ranks BiS, Great, Good, Option and its
    words), the next 10 by Dawnwatch's score that the guide does not list, PvP rewards, the guide's further tables. A
    click on an item tries it on the model; the slot's right-click menu takes it off again.
  - **Every item**: icon, name (the game's tooltip), item level, a score bar (100: the best the spec can wear there
    before the raids; "eff." where its worth is an effect the score leaves out; "var." for stats from a random
    suffix), where it comes from (AtlasLoot's lists, as data), and marks: you wear it, in your bags, in your bank, a
    guildmate makes it (the Crafters' recipes, by the item's name), worn by a guildmate (their Dawnwatch's gear).
    Shift-click links it; right-click: put it in a loadout, Ask a Crafter to Make It, Put Its Materials on My Plan,
    See X's Gear, Link It in Chat.
  - **Find by name**: a box beside a slot's list: any item of the data the spec's class can wear in that slot, listed
    or not, best by score first, at most 40; an item beyond the 30 best has no score, and says so. Names the game has
    not given yet are asked for (`C_Item.RequestLoadItemDataByID`) and come in as they arrive. Emptied when another
    slot, view or loadout shows.
  - **Sets**: tier 1 (0.33.0: bought with the raids' tokens; the token and the boss known to drop it under each piece),
    dungeon set 2 (tier 0.5), dungeon set 1 (tier 0), PvP, crafted, other; the class's, or every class's.
    WoW Forever's tier 0.5 sets have a version of a piece for each role, all counting towards the one set: the version
    that scores best for the spec is marked "best for ...", and the set of the same name with Classic's numbers is
    told apart ("Classic's numbers"). The pieces with where each comes from, the bonuses (green as far as you wear
    them), the set on a model, Make a Loadout (the set's pieces, the other slots from the guide).
  - **My Loadouts**: up to 20 per character (`Store.CharPart("loadouts")`); New: from the guide's picks, from what you
    wear, from a set, or empty. Click a slot and an item to put it in (a two-hander empties the off hand, an off-hand
    item takes the two-hander's place), Empty Slot, the name box (Enter renames; a ; becomes a ,), Copy Out (one line:
    `Dawnwatch loadout 1;spec;slot=item,...;name`), Paste In (a line from a newer Dawnwatch, or anything else, is
    refused), Delete with two clicks within 5 seconds. Its totals: slots filled, what you have, average item level,
    set bonuses, the stats added up.
- **The Gear page**: the player's own gear at level 60 is marked under each slot's word against the chosen guide:
  "BiS" in green, the guide's rank word ("alt." for an alternative), or "score N". Guildmates' gear is not marked.
- The guild's out-of-date recipe lists are asked for when the Gear Guide is looked at (as on Crafters and Coverage),
  so that "makes it" is current. Nothing of the guide or the loadouts is sent to the guild.
- `/dw diag`: "Gear Guide: 28 specs, 5491 items, 193 sets (data of 2026-12-11); shown: <spec>, <phase>, <guide>, for a
  <race>; loadouts: N" (0.33.0).
- **Tests**: `scenarios_guide.lua` (five scenarios: the lists, the page and its marks, loadouts with Find by name,
  sets, the Gear page's marks); `mock_guide.lua` (`client.talents = { { name, points } }`, `sim.itemStats[id]`); the
  mock's hit test now counts a 3D model that takes the mouse, as the game does (the reach test found the Gear
  Guide's model "covered" without it); `preview_guide.lua` (seven pictures, `guide-*.png`); 22 new deliberate breaks.
- **Only the game can show**: whether WoW Forever's talent trees answer `GetSpecializationInfo` with their points;
  the picks on the model; `GetItemStats`' keys and their labels; how fast the names of 5000 items arrive (steps
  169-175). The scores are Dawnwatch's own weights, to be judged in the game (the user's answer).

0.25.1 (the user, 2026-12-03: "also need a way to invite guild members in the interface, with an add member button
thats easily visible to all members on the bottom right of the window"). New files: `Features\Invites.lua`,
`UI\InviteDialog.lua`, `UI\InvitesTab.lua` (a full restart of the game).

- **Add Member**, bottom right of the hub on every page, for everyone in a guild (left of the grip; the version moved
  left of it). It reads "Add Member (N)" while N requests wait for a player whose rank can invite. Click: the Add a
  Member window; right click: Guild, Invites. `/dw invite [name]` opens the window too.
- **The Add a Member window** (`UI\InviteDialog.lua`): the name (the target's, when it is a player outside the guild),
  and by the player's rank (`CanGuildInvite`, through `Compat.CanInvite`; when the client will not say, the game
  decides at the click):
  - **Invite to Guild**, for a rank that may invite. This client refuses the guild invite to addon code, and refuses a
    `/ginvite` line an addon wrote into the chat box (a lead from KinFolk's author: `docs\FINDINGS.md`, 0.25.1). So
    the button is the game's own secure action button (`SecureActionButtonTemplate`) with "/ginvite First Last" as
    its macro, laid over a Dawnwatch button: the player's click runs the game's `/ginvite`. Dawnwatch writes the name
    into it out of combat and never calls the invite. Attribute `useOnKeyDown` false, the release registered: one
    action a click whatever "cast on key down" says. After the click (`PostClick`) the window says the game was
    asked, shows the game's answer (a system line naming the player within 15 seconds), and answers a request for
    that player. A guildmate's name, or none: no macro, the button greyed.
  - **Ask Someone Who Can**, for a rank that may not: an invite request with a word (60 letters).
  - **Invite** (0.40.2; the user, 2026-12-18: "i didnt mean to literally make people copy/paste it"): 0.40.0's
    `/ginvite` line to type or copy stays under it. The game takes an invite from its own Add Member box only when
    its own code opened the box: the Accept reads the box's `which`, written by whoever showed it
    (`StaticPopup.lua:695-731`), so an addon's `StaticPopup_Show` would make the Accept the addon's. Invite is
    Dawnwatch's button with the game's secure action button of the "click" kind laid over it
    (`GameButton.Overlay`; `SECURE_ACTIONS.click`, `SecureTemplates.lua:557-564`): the player's click presses the
    guild window's own Invite Members (`CommunitiesFrame.InviteButton`), and the game's code opens its box. After
    the click (`PostClick`) Dawnwatch writes the name into the box (`Compat.GuildInviteBox`: the box's
    `OnTextChanged` writes nothing the Accept reads) and steps aside; the player presses Accept, and the game's
    "You have invited" answer counts as before. Invite Members is on only while the guild window is open on the
    guild (`CommunitiesFrame.lua:1520-1540`): until then the same button says Open the Guild Window and presses
    the game's guild micro button (`GuildMicroButton`, as Shift+J); on another community the window says to choose
    the guild. The window looks at the game's guild window four times a second while it is open. The overlay hangs
    from UIParent, so the window still opens in a fight; it goes as a fight starts and Invite waits. When the game
    turns the press down (no box, or no guild window, after the click), the window says so and points at the line.
  - A fight: the window does not open (a line says to wait) and closes at `PLAYER_REGEN_DISABLED`, because a frame
    that holds a secure button cannot be shown, hidden or changed by addon code in combat. Nothing in it is touched
    while hidden or in a fight.
- **Invite requests** (`Features\Invites.lua`, a ledger: kind `IR`, answers `IA`, scope letter `I`): who (48
  letters), a word; open 3 days (`Config.INVITE_LIFE`), five open each, one open request a name; closed `D` (in the
  guild: the writer's client closes it when the roster shows the player) or `X` (withdrawn). Answers: `I` "sent the
  invitation" (from anyone: no client can read another's rank permission, and it is only a word; the request ends
  when the roster shows the player), `N` "said no" (counted from officers only). The asker is told in chat (Chat Box:
  Requests and polls).
- **The bell**, for a rank that may invite (Settings, Notices: "Of invite requests (if my rank can invite)",
  `remindInvites`, on): "N invite requests wait", when one comes; click: Guild, Invites. Its count follows.
- **Guild, Invites** (`UI\InvitesTab.lua`): everyone's requests, open first; for one whose rank may invite Invite
  Them (the window with the name; "Invite Again" after a click this session), officers Say No with a word, the asker
  Withdraw Request, Whisper the asker; Add Member below. A badge counts the requests waiting for the player.
- **Recruiting**: a recruit's Invite (was Show /ginvite) and the prospects' menu Invite to the Guild open the same
  window; the record says Invited after the click on Invite to Guild, no longer when the line was written.
- `/dw diag`: "Invites: may invite: yes; requests: N open, N waiting for you; the game's secure button: made".

0.25.0 (the user, 2026-12-03: "Let's also add 3d view to the gear screen, enchants, ..."; part C of
`docs\dawnwatch-0.24-plan.md`). New files: `Data\Enchants.lua`, `UI\GearModel.lua` (a full restart of the game).

- **Enchants** (`Features\Gear.lua`): a link carries the enchant's number only, and this build gives an addon no call
  for its name. `tools\dawnwatch_enchants.py` writes `Data\Enchants.lua` (`ns.Data.ENCHANTS`, 280 names) from this
  build's own tables at wago.tools (`tools\data\wowf-71037`): every enchant a spell applies for good (SpellEffect
  `Effect` 53, `EffectMiscValue_0`), named as its tooltip names it (SpellItemEnchantment `Name_lang`), the game's
  placeholders filled in: `$k1`..`$k3` from the enchant's own `EffectPointsMin_0..2`, `$123456M1`/`s2` from that
  spell's effect (`EffectBasePointsF`); WoW Forever's three Tinker enchants are named `$@spelldescN`, a whole spell
  description, and get that spell's name ("Tinker: Teleport"). `--check` says whether the file is current.
  `Gear.EnchantName(n)`, `Gear.TakesEnchant(slot, item)` (head, shoulder, back, chest, wrists, hands, legs, feet and
  main hand always; the off hand when a shield or weapon, not a held thing; ranged when a bow, gun or crossbow by
  `GetItemInfoInstant`'s class 2 and subclass 2/3/18, not a wand, thrown weapon or relic; nil when the game has not
  described the item), `Gear.Enchanted(name)` (done, of).
- **The page** (`UI\GearTab.lua`): rows two lines tall, the enchant under the item in the tooltip's green; "no
  enchant" in dim red where the slot takes one, from level 60 (`Config.MAX_LEVEL`) only; an enchant not in the list by
  its number; the sub line "Enchanted N of M"; an empty shirt or tabard slot gets no line; the member list 236 wide.
- **The model** (`UI\GearModel.lua`, a `DressUpModel`): the player as they are (`SetUnit("player")`); a guildmate in
  the group, online and in sight (`Compat.UnitInSight`: `UnitIsConnected`, `UnitIsVisible`) as they are
  (`SetUnit("party2")`); anyone else's gear tried on the player's own character (`SetUnit("player", false)`,
  `Undress`, `TryOn("item:...", "MAINHANDSLOT"/"SECONDARYHANDSLOT", enchant)`), the caption saying which. Not dressed
  again for the same person in the same gear; waits (up to 10 s) while `IsUnitModelReadyForUI("player")` is false.
  Drag turns it (`SetRotation`, 0.010 rad a pixel, the game's own constant), the wheel zooms (`SetPortraitZoom`, 0 to
  0.8 by 0.15), Reset, Sheathe/Draw (`SetSheathed`). `/dw diag`: "N enchant names known; 3D model: can be drawn".
- **Tests**: `scenarios_gear3d.lua` (three scenarios); the stand-in has a `DressUpModel` checked against this build's
  documentation (SimpleModel, CharacterModelBase, DressUpModel), `UnitIsVisible` (`client.near[name]`),
  `IsUnitModelReadyForUI` (`client.modelNotReady`), `sim.itemKinds[id] = { equip, class, subclass }`; the picture
  tool draws a plain figure for a model (`gear-enchants.png`, `gear-weapons.png`); 19 new deliberate breaks.
- **Only the game can show**: how the model looks and turns, whether `TryOn` takes an item string with its enchant
  (the weapon's glow), whether a guildmate close by is drawn as themselves (steps 161-164).

0.24.1 (the user, 2026-12-03: "guild bank is only showing for characters that opened the gbank themselvves, its not
being shard across the whole guild").

- **Why.** A reading of the bank went out at the vault only, and only for the tabs that changed; anyone else got a
  copy only by opening the Vault page (`BQ`, at most every two minutes) while someone holding one was online. Whoever
  was offline when the bank was read, or looked when no holder was online, never got it, and nobody asked again.
- **Now** (`Features\Bank.lua`): every client asks once after logging in (`Bank.AskFresh("hello")`, after the hello
  and `Config.BANK_HELLO` more seconds), with how fresh its own copy is, tab by tab. Holders of newer tabs answer as
  before (one holder a tab, to the whole guild, at most every minute a tab). And the other way round: a client that
  hears an ask showing tabs **newer than its own** asks in turn, within `BANK_BEHIND_MIN`..`MAX` (2-12) seconds,
  unless meanwhile someone no fresher than it asked (the answer reaches the whole guild, so one ask does for all), at
  most every `BANK_BEHIND_FLOOR` (30) seconds. So when an officer holding the bank logs in, everyone online behind them
  gets it within a minute or so, without opening anything. A guildmate up to date asks once and is sent nothing.
- **An ask inside the minute** after a holder sent a tab (`ANSWER_FLOOR`) was dropped, not put off: with the reader
  the only holder online, a guildmate logging in just after the reading got nothing. Now the answer waits for the
  minute to pass.
- `/dw diag`: "Guild bank held here: N tabs, the newest read 2 h ago" or "nothing yet" (`Bank.Held()`).
- **Tests**: `scenarios_vaultshare.lua`, three scenarios (a guildmate offline when the bank was read, a newcomer who
  looked while nobody held it, then an officer logging in; nothing sent to one up to date; two behind, one ask, tab 1
  sent once; an ask inside the minute, the reader the only holder online); older scenarios whose newcomer had to hold nothing until handed parts now hold their own messages
  (`client.lockdown = true`); 6 new deliberate breaks.

0.24.0 (the user, 2026-12-03: "make the rally's supressed/quiet when in dungeons/battlegrounds, in middle of auction,
etc. (make it have a small little notificaiton icon next to minimap or something that they can right click to dismiss or
click to open the rally call. Let's also setup this toast/notificaiton icon popup when a crafter gets a request and they
get to a main city with a bank."). The plan for this and for the gear work asked for with it: `docs\dawnwatch-0.24-plan.md`.

- **Busy** (`Features\Notices.lua`, `Notices.Busy()`): seven moments, each with its switch on the new Settings page,
  Notices: a battleground or arena, a dungeon or raid (`IsInInstance()`), in combat (`InCombatLockdown`; off as
  installed, since a call in a fight is often the one that matters), the auction house, the mailbox, the bank or the
  guild vault, trading or at a vendor (each by the events that open and close its window, and also by the interaction
  manager's `PLAYER_INTERACTION_MANAGER_FRAME_SHOW`/`_HIDE` with the window's type: this build's own mailbox and auction
  house open that way, and no code of the game's listens to `MAIL_SHOW`). A window the game never said closed counts as
  closed after 15 minutes (`Config.BUSY_STALE`); a loading screen closes them all.
- **A call while busy** (`UI\Alert.lua`, `Alert.Hold`): no banner, no warning sound; a soft click instead
  (`bellSound`), and it waits on the bell. Its chat line goes where Chat Box says, as before. After a moment that
  passes (a window closed, a fight over: the signal `NOTICES_FREE`) the newest call still open shows its banner, once
  (`quietLater`). A dungeon, raid or battleground is not such a moment: the bell keeps the call. A call dismissed from
  the bell, secured or expired is not waited for, and leaves the bell. (A caller's second call while their first is
  open updates the first, as always: it makes no new notice.) `/dw test` while busy goes the same way.
- **The bell** (`UI\Bell.lua`): a 28-pixel button, Dawnwatch's own bell and count (`Media\bell.tga`,
  `Media\badge.tga`, drawn by `tools\dawnwatch_art.py`), on the minimap's rim just clockwise of the Dawnwatch minimap
  button, but its own frame on `UIParent`, so collectors of minimap buttons leave it alone. It shows only while
  something waits (`bell`). Click: the newest opens; right-click: dismissed; Shift + right-click: all; Shift + drag:
  moved, the place kept (`Store.db.hub.bellX`, `bellY`; Put it back on the page). A soft glow for four seconds when
  something new comes; pointed at, it lists what waits with its age. What waits is kept for the session only.
- **`ns.Notices`**: `Add({ key, kind, text, open, dismiss })`, `Reword`, `Remove`, `Open`, `Dismiss`, `DismissAll`,
  `List`, `Count`, `Chime`; signals `NOTICES_CHANGED` (key, new) and `NOTICES_FREE`. For anything else that should wait
  for the player.
- **Reminders**: the requests the player can make (`Requests.ToMake()`: asked of them, taken by them and not done, or
  asked of the guild for a recipe they know and taken by nobody), told by the bell on arriving in a capital with a
  bank, known by this build's map numbers (`Config.CAPITALS`: Stormwind City 1453, Orgrimmar 1454, Ironforge 1455,
  Thunder Bluff 1456, Darnassus 1457, Undercity 1458; on `ZONE_CHANGED_NEW_AREA`, a loading screen and login), and on
  opening the bank anywhere (`remindCity`, `remindBank`). Not again within 30 minutes (`Config.REMIND_GAP`) unless a
  request is new; the count follows the requests while it waits. Officers and bankers: the bank requests nobody has
  answered (`Bank.ToAnswer()`), at the guild vault or in a capital (`remindVault`). With the bell off, a chat line
  instead (kind Requests and polls).
- **Settings, Notices** (`/dw notices`, also `/dw bell`): "Keep calls quiet when", "When I am done, show the call",
  the bell and its click, Show me the bell, Put it back, and the three reminders.
- `/dw diag`: "Notices: busy: no; in a capital: no; the bell: nothing waits".
- **Tests**: `mock_notices.lua` adds the six capitals to the stand-in world; five scenarios (`scenarios_notices.lua`):
  each busy moment by its events, a call kept quiet and shown after, dismissed or secured while waiting, dungeons and
  battlegrounds, the bell's clicks, count and drag, each switch, the reminders in every capital, the half hour, a new
  request, the count following, bank requests for officers and bankers only; 41 new deliberate breaks. `bell.png` and
  `notices.png` show the bell and the page.

0.23.0 (the user, 2026-12-03, passing on a guildmate's wish: "an option to limit the in-chatbox notifications that pop
up, or add a way to categorize them, or move them to a different tab, like u can do with other chat channels in wow").

- **Two sorts of chat line.** Every line went through `ns.Print` into `DEFAULT_CHAT_FRAME` (the main tab). Now:
  - `ns.Print(text)`: the **answer to what the player just did** (a click, a command, a link clicked). It goes to the
    chat tab **in front** (`SELECTED_CHAT_FRAME`), where they look; before, a player reading another tab never saw it.
  - `ns.Notify(kind, text)`: a line **nobody asked for**. It goes where the player sent that kind on the new page, or
    nowhere. 37 lines in 18 files were moved to it; the other 135 calls of `ns.Print` answer the player.
- **Six kinds** (`ns.Chatbox.KINDS`, `Core\Core.lua`):

  | Kind | Setting | Its lines |
  |---|---|---|
  | Calls for help | `chatCalls` | a call coming in, old calls open at login, who rides to yours, secured, expired, your call's enemy count following what is seen, the call after two deaths |
  | Enemies near | `chatEnemies` | enemy near and kill on sight near, what the group and guild see, kill on sight added by a guildmate or by Dawnwatch (killed twice), fights won |
  | Requests and polls | `chatAsks` | crafting requests you can make, bank requests (officers), answers to your own requests, polls |
  | Guild news | `chatNews` | events and group runs, raid nights, someone joining (Welcome Them), a recruit's record going to Trial, achievements |
  | Your camp, plan and loot | `chatOwn` | a camp put on or taken off the map by itself, things put down at your camp, a plan material complete, a profession gone, something reserved dropping, a key that did not take |
  | Dawnwatch updates | `chatUpdates` | out of date, the officers' message of the day, a guildmate on a newer version |

  Kill on sight is the one line of both sorts: put there by the player it answers them (`ns.Print`), put there by
  Dawnwatch after two deaths it is a notice of the watch (`Spy.Kos(name, reason, quiet, auto)`).
- **Each kind** is `"main"` (as installed: the main tab, so nothing changes until a player chooses), `"off"` (nowhere),
  or **the name of a chat tab**. Kept by name, not by window number: a tab that is closed, renamed, or that another
  character does not have sends its lines to the main tab, and never into whatever tab now has that number. The name
  is matched whatever its capitals. The combat log (`ChatFrame2`) is never offered.
- **Settings, Chat Box** (`/dw chatbox`; `UI\SettingsTab.lua`), a new page between Look and Automatic: for each kind a
  heading, "Show in" with the main tab, every other open tab by name, and Nowhere, and under it the switches of its
  lines. The five "Tell me in chat when" switches moved here from the Settings page (which says where they went);
  "Print a line in chat" (calls), the enemy lines (Enemies page), welcomes and achievements and the plan (Automatic)
  are on both pages, the same settings. A chosen tab that is not open shows as "Dawnwatch (not open: General)". The
  page is drawn again when the game says the chat windows changed (`UPDATE_CHAT_WINDOWS`). Nowhere silences only the
  chat line: sounds, banners, badges and the pages stay.
- **No button to make the tab.** `FCF_OpenNewWindow` would make one from the addon, but it sets the chat box's last
  active window and the selected dock frame from addon code, which can taint the edit box where `/cast` lines are
  typed. The page says how: right-click a chat tab, Create New Window, name it, pick it.
- **The page row fits the window**: with the officers' Versions page the Settings section has eight pages, which ran
  past the window's right edge. The row now narrows its buttons, then its gaps, to fit, and fits again when the window
  is resized (`UI\Hub.lua`, `Strip`).
- `/dw diag` says where each kind goes ("Chat lines: Calls for help: General; Guild news: Dawnwatch (not open:
  General); ...").
- **Tests**: `mock_chatbox.lua` gives the stand-in client ten chat windows, opened, closed and renamed as in the game,
  and a tab in front; two scenarios (`scenarios_chatbox.lua`) send real lines of five kinds (a call, a poll, a group
  run, an enemy, kill on sight both ways, a newer version) and every kind through `ns.Notify`; 21 new deliberate breaks.
  `chatbox.png` shows the page.

0.22.0 (the user, 2026-12-03, after seeing 0.21.0 in the game: "add a reindeer sleigh with santa that flies by once
every 10-30 seconds / use the in-game assets for reindeer and a dwarf santa if possible").

- **Santa's sleigh** (`UI\Sleigh.lua`): while the Christmas look is on and the hub is open, every 10 to 30 seconds (from
  one start to the next) Great-father Winter's sleigh crosses above the window in about 7.5 seconds, pulled by four
  reindeer in two pairs, the lead pair higher, in a gentle arc with a little bob, each crossing the other way from the
  one before. Great-father Winter waves as it comes in and again as it passes the middle. Where the screen has
  little room above the window, it flies lower, so the whole team stays on the screen.
- **The game's own models**, as asked: two `ModelScene` frames with actors made by display number. The numbers come
  from this client's own data (the public copy of build 1.60.1.71037's tables at wago.tools): **15903** is the
  full-size reindeer (`creature\reindeer\reindeer.m2`; 15902 is the harnessed mount version), **13369** is Great-father
  Winter of Ironforge, a dwarf man in his own outfit (`CreatureDisplayInfoExtra`: race dwarf, male); which NPC uses
  which display is not in the client, so it was read from AzerothCore's open database (NPC 13444 -> 13369; 13445,
  Orgrimmar's, -> 13370, which this build's tables make an orc). The reindeer run (animation 5), Great-father Winter
  waves (67). **This client has no sleigh model** (`creature\sleigh\*` and the festival sleigh doodad came with later
  expansions and are not in its tables), so the sleigh and the reins are drawn for Dawnwatch
  (`tools\dawnwatch_christmas.py`: `xmas_sleigh.tga`, `xmas_reins.tga`).
- **How it is put together**: Great-father Winter in the scene behind, the sleigh picture over him (hiding him below the
  waist), the reins, then the reindeer's scene in front (hiding the reins' ends). Both scenes are 320 square with the
  same camera, 25 yards away, looking back (yaw pi), so a yard is 16 window units across and up whichever way the
  game measures the field of view, and the pictures are placed from that. The whole of it lies three levels over the
  window's edge and under the garland (lifted from edge + 3 to edge + 5), so it flies behind the hat and the bows.
  No frame of it takes the mouse. Code runs each frame (OnUpdate) only during a crossing.
- **Until the game has the models** (`actor:IsLoaded()`), no crossing starts: an empty sleigh never flies.
  `/dw diag` then says "waiting for the game's reindeer (15903) and Great-father Winter (13369)".
- **The choice** on Settings, Look, "Christmas look", now has five entries: Snow and Santa's sleigh (`snow`, as
  installed), Falling snow only (`flakes`), Santa's sleigh only (`sleigh`), Nothing falling or flying (`still`), Off.
  0.21.0's `snow` (on with falling snow) now brings the sleigh too, so a player who kept the default sees it; 0.21.0's
  `still` (no falling snow) brings no sleigh. `/dw christmas snow` and `/dw christmas sleigh` turn each on or off;
  `/dw christmas fly` sends the sleigh across now (opening the window, putting the sleigh back if it was left out).
- **Great-father Winter off his seat** (the user, from the game, the same night: "santa isnt in the right spot"): the
  game draws an actor at its place *times its scale* (Blizzard's own shop does the same sum,
  `Blizzard_CatalogShop_Model.lua`), so at scale 1.5 he stood 7.8 yards behind the lead reindeer, not 5.2, about 40
  window units behind his seat. His place is now divided by his scale; the reindeer (scale 1) never moved. A check
  works out where the game draws him (over the seat in the picture, his feet under its rim), with a break to match,
  and the preview's stand-ins are placed the same way. Whether he now sits right in the game: not seen yet.
- **A gap the tests found**: when the next crossing's timer came due while the sleigh was still crossing (frames
  running slower than the clock), the chain of crossings ended for good. Such a timer now sets the next one for just
  after it lands.
- **Tests**: three new scenarios (the crossings, their timing, direction, height and landing; waiting for the models and
  a screen with little room; `/dw christmas fly`), the switch scenario redone for five choices, 19 new deliberate
  breaks. The stand-in client gained model scenes and actors (a model there at once, never, or late), `sim.frames`
  (runs OnUpdate each step) and a screen top (`client.screenTop`). `christmas-sleigh.png` shows it half-way across,
  the models standing in as rough shapes (the game draws its own there).

0.21.0 (the user, 2026-12-02: "for dawnwatch, similar to kinfolk lets add a little animated christmas theme/framing for
the window. (optional of course)"). KinFolk's December look gave the idea only; none of its code, wording or art is
used. Every picture is drawn for Dawnwatch by `tools\dawnwatch_christmas.py` (`Media\xmas_*.tga`; all of them on one
sheet in `docs\dawnwatch-christmas-art.png`).

- **What it is** (`UI\Christmas.lua`): over the hub's edge, a pine garland in swags across the top, from the portrait
  to the close button, with a red bow at each joint, a bauble under the inner bows and soft coloured lights along it;
  a strand of pine down each side with five small lights, holly and a bauble at its end; a Santa hat on the crest; a
  pile of gifts outside each bottom corner; snow falling in a band round the window (204 flakes and stars, each with
  a fall and a sway of its own, never on the window itself).
- **When**: from 1 December to 6 January by the computer's calendar (`Compat.DateParts`), looked at each time the hub
  opens. `/dw christmas now` shows it out of season until logout.
- **Optional**: setting `christmas`: `snow` (as installed), `still` (all of it but the falling snow) or `off`. On
  Settings, Look, "Christmas look", and `/dw christmas [on|off|snow]` (also `/dw xmas`). A saved value it does not know
  reads as `snow`. On the player's screen only: nothing is sent.
- **Moving only while seen**: the snow and the lights are animation groups (`CreateAnimationGroup`: a flake's fall
  repeats and is placed anew at each loop, a light's glow bounces). They stop when the hub closes and start again when
  it opens. Each light brightens and softens over 1.3 to 2.1 seconds, starting at a random moment, and never goes
  out: nothing flashes.
- **Out of the way**: none of its frames takes the mouse (`EnableMouse(false)`, no scripts), so the close button, the
  title bar's drag and every page work under it. The garland lies 3 levels above the window's edge (`NineSlice`) and
  lifts the close button and the title above itself; the snow lies under the edge. The garland is laid again when the
  window is resized, always in an odd number of swags so that one dips under the title. A window made of plain parts
  (the client refused the template) has no portrait, so no hat.
- `/dw diag`: "Christmas look: on, with falling snow; 204 of 204 flakes falling, N lights glowing" (or off, or waiting
  for 1 December).
- **Tests**: `scenarios_christmas.lua` (5 scenarios: the season's days, the switch and the commands across a reload,
  levels and the mouse, the window's width, a plain window) and 14 deliberate breaks. The stand-in client gained
  animation groups and a calendar day per client (`client.today`). The pictures `christmas.png` and
  `christmas-look.png` in `docs\dawnwatch-preview` show it on 2 December.

0.20.1 (the user, 2026-12-01, from the game: "the guild bank page tooltips arent working correctly, they dont show up
unless you mousover on a precise section of the item"). The first thing of 0.20.0 reported seen in the game.

- **Why**: each Vault slot is a button with the item's tooltip, and its icon a frame of its own lying over 30 of its
  34 pixels (`Kit.Icon`). The icon has OnEnter, OnLeave and OnMouseUp scripts (for an icon with a link of its own)
  and was never told `EnableMouse`; the report shows this client gives such a frame the mouse anyway, so the icon took
  it and showed nothing, and only the slot's 2-pixel rim showed the tooltip (FINDINGS, "Dawnwatch 0.20.1").
- **Mended in `Kit.Icon`**: an icon is a picture only, the mouse going through it, until `SetLink` gives it a tooltip
  of its own. The same held for every icon without a link of its own: the sidebar's section icons (`Kit.Nav`: their
  tooltip and glow were missing over the icon; a click still went through, the icon passing it on), the class and
  bar icons on Crafters and Gear, the rows of Achievements and Attunements. Icons with a link (Crafters' recipes, the
  Plan, Loot, Gear's items, the item chosen on the Vault) take the mouse as before and show their item.
- **Found by the new test, same family**: a member's read-only boxes on Teams and Loot Rules ("Tanks wanted", "Soft
  reserves a raider" ...) were kept from typing by turning their mouse off, which took their tooltips with it.
  `Kit.ReadOnly(box, on)` keeps the mouse and gives the keyboard straight back when clicked.
- **Tests**: the stand-in client now gives the mouse as this client does (a button or box takes it; a frame takes it
  when told, or when given a mouse script) and can say which frame takes it at a point of the screen (`Client:at`,
  `Client:pointAt`: on top by strata, frame level, then the frame made last). The Vault scenario points at a slot's
  middle and corner; the reach scenario points at the middle of every widget with a tooltip on every page, as officer
  and as member, at both sizes, and asks that it, or something on it with a tooltip of its own, takes the mouse; it
  also points at each sidebar section's icon. `SetFocus` and `ClearFocus` now fire the focus scripts as the game's do.
- **Dark stone the default, the plain style gone** (the user, the same day: "id also like to disable the 'plain' theme
  completely and make the dark theme be the default"). `look` defaults to `stone`; the Look page offers Dark stone,
  then Parchment. The setting had been written into every saved file at the first load, so a default alone would have
  reached new installs only: at its first load 0.20.1 moves every saved style to Dark stone once (`lookStoneOnce`,
  `Store.Load`), and Parchment chosen afterwards is kept. A saved Plain, from before or from an older copy run since,
  reads as Dark stone. `Kit.flat` and the player's plain look are gone from `Kit.lua`; the plain parts made where the
  client refuses one of the game's templates stay (a safety net, not a style). `/dw diag`: "Windows: the game's own
  parts, dark stone" (or "pages on parchment").
- **Tests for the new default**: every scenario now runs on dark stone, as players will see it; the checks that read
  parchment's ink in chat, news and the Muster board read the plain colours. Parchment keeps its own: the look
  scenario chooses it (and checks ink on the chat page), and the reach scenario goes through every page a third time
  on parchment.

0.20.0 (the user, 2026-11-24: "lets work on the guild bank screen, let's make it show the actual items in the bank in an
interface, and give the ability to rqeuest items just like kinfolk, and also it should import the data from kinfolk such
as requests"). KinFolk 0.18.30 was read for behaviour only (`Features\BankRequests.lua`, `GuildBank.lua`,
`UI\GuildBankTab.lua`); none of its code, wording or art is used.

- **Vault** (`/dw bank`, the Bank section's first page, `UI\BankTab.lua`): the bank tab by tab, slot by slot, where the
  game's own bank window puts each slot (seven columns of fourteen, each two slots wide: `Blizzard_GuildBankUI`).
  Tabs down the left, a search that dims what does not match and counts matches per tab, each slot with its icon,
  count and the game's tooltip ("N in the bank"), shift-click links it in chat. Click an item: it is chosen below the
  grid with how many the bank holds, an amount and a reason, and Ask the Bank. The old list is now **Item List**
  (`/dw stock`).
- **Slot by slot on the wire** (`Features\Bank.lua`): each tab is kept as `slots[slot] = { i, c }` beside the summary,
  and told as a new kind `BV` (tab, rev, parts, "slot:item:count" in base 36). The summary `BS` is still told after it,
  for Dawnwatch before 0.20.0; a tab heard only as a summary is shown packed by name ("the order in the vault is not
  known") until its `BV` arrives, which is taken over a summary of the same reading. A move in the vault counts as a
  change. A layout naming a slot twice or past 98 is refused.
- **Asking as in KinFolk**: a request for an item the bank is known to hold asks for no more than it holds; a player
  has one open request an item. **Bankers**: a rank whose name says Banker answers requests as officers do (KinFolk
  counts its bankers so), on the channel too (`Bank.MayAnswer`).
- **KinFolk's bank, imported** (`Features\Bridges.lua`, read only, on this computer only, never sent on): KinFolk
  0.18.30 keeps what guildmates told it in `KinFolkDB.community[guild]`, no longer in `guilds` (so **the recipe bridge
  had found nothing since that version: mended**). From there: `bankLayout` (the vault slot by slot, from a banker or
  officer with KinFolk), used for a tab where it is newer than the guild's Dawnwatch reading; `bankStock` (its list),
  used as one more tab "KinFolk's list" only when nothing else is known; `bankRequests`, listed on Requests after
  Dawnwatch's (open ones, and those closed within a day) with KinFolk's own states, a Whisper button and no answer
  buttons ("answered in KinFolk"); a waiting one counts in the badge of an officer or banker who has KinFolk.
  `/dw diag` says what was read.

0.19.1 (the user, 2026-11-24: "make the guild ad page easier to edit and manipulate, one textbox line for a guild
message isnt a lot of room"). The Post page's left half, `UI\RecruitingTab.lua`:

- **One list of the guild's texts**: the ads, then the two whispers (to a potential member, to a new member), which had
  boxes of their own one line long. The chosen one is edited below in **a box of several lines** (`Kit.Lines`: a
  multi-line EditBox that holds one line: Enter saves, a pasted text's line breaks become spaces; the game may report
  Enter as `OnEnterPressed`, as a line break typed, or both, and each is taken once a key press). A whisper has no
  title; Insert {name} works for whispers only.
- **What was typed waits** while another text is chosen (in memory, until a reload), marked * on the list and "Not saved
  yet" under the box; Save and Undo work on the chosen one. Post with changes not saved saves them first, so what goes
  out is what every officer has.
- **Move Up / Move Down** (`Posting.MoveAd`, for every officer), **Copy** (a new ad from the chosen one, saved only
  with Save; one new ad at a time), **Insert {guild}** / **Insert {name}** at the cursor, the same on a line's
  right-click menu with Undo Changes and, for a whisper, Put Dawnwatch's Own Back.
- The count and "As it will read" follow the typing, with the guild's name filled in (`Posting.Length`; a whisper's
  {name} counted at 12 letters and shown as "(their name)").
- Buttons renamed: Save Ad is Save, Remove Ad is Remove.

0.19.0 (the user, 2026-11-24: "lets work on the recruiting section for our officers. I want it to be easy to post
messages to General, Trade, Looking For Guild, etc. and then I'd like it to be easy to welcome new members for all users
of dawnwatch, (optionally) In addition to the recruitment stuff. I'd also like a potential member view, that scans /who
for guildless characters in different zones, and keeps them in history as potential members. (make sure this doesnt use
too much memory, it should be a light feature and can be turned on and off)"; mid-build: "rebind /dw to J and make guild
shift+J, (this will also have to overwrite kinfolk if kinfolk has already replaced that keybind)").

- **A Recruiting section** in the sidebar, officers only: Post, Prospects, and Recruits and Interview moved there from
  Officers (`/dw recruiting`, `/dw post`, `/dw prospects`).
- **Post** (`Features\Posting.lua`, `UI\RecruitingTab.lua`): up to five ads, the whisper to a potential member and the
  whisper to a new member, all in one sheet officers write (`RT`, sync letter `G`), with Dawnwatch's own texts until
  an officer saves one; `{guild}` and `{name}` are filled in. The channels are whichever public ones the player has
  joined, read from the game's own channel list (`GetNumDisplayChannels`/`GetChannelDisplayInfo`), since names differ
  by zone and realm; the saved chat settings on disk hold channels by number only (1, 2, 22, 42, 46, 47), so none is
  assumed. Post says the chosen ad in that channel from the click (`C_ChatInfo.SendChatMessage(text, "CHANNEL", nil,
  number)`); when the game refuses it from an addon it waits in the chat box aimed at the channel, and counts as posted
  when the player's own line is heard there. Officers tell each other where an ad went (`RP`: channel, ad), and a
  post in a channel the guild posted in within 15 minutes needs a second click. A channel not open here (Trade outside
  a city) cannot be posted in.
- **Prospects** (`Features\Prospects.lua`): off until switched on. Scan asks `/who` once per click (the game takes a
  `/who` only from one), for the next zone in turn or the zone the player is in, from a chosen level (10 by default),
  in the game's own form `z-"Zone" low-high`; at most one every 5 s, given up after 8 s. The zones are the game's own
  list (`C_Map.GetMapChildrenInfo` from the world map, as its who window does) or Dawnwatch's 40 classic zones.
  Answers are asked to come as `WHO_LIST_UPDATE` (`SetWhoToUi(true)`), the game's who window that opens itself with
  one is closed again when it was Dawnwatch's question, and answers go back to chat afterwards. Kept: players with no
  guild, not in ours, at or above the level, one short line each (`level|class|zone|first|last|times|state`), 200
  at most, forgotten after 21 days unseen; one seen in a guild or joining ours is dropped. A `/who` of the player's own
  is read too while it is on. Whisper (the officers' text), Add Recruit (a record with class, level, "/who in
  <zone>"), Hide (not interested, kept so a scan does not bring them back), Show /ginvite, Forget, Clear History.
  Nothing is sent to anyone.
- **Welcome** (`Features\Welcome.lua`), everyone, switch on Settings, Automatic (on by default): when Dawnwatch sees
  someone join (the game's line or the roster; News fires `MEMBER_JOINED`), a chat line with **Welcome Them**, which
  says the player's welcome in guild chat with one click ("Welcome to {guild}, {name}!" or their own line), once.
  Officers' lines also carry **Whisper the Guild's Welcome** (the officers' text, drafted). News has a Welcome button on
  joins of the last three days. Nothing is said without the click, and it is only a chat line, in a fight too.
- **Keys** (`Features\Keys.lua`): J opens Dawnwatch and Shift+J the game's guild window (`TOGGLEGUILDTAB`), each
  changeable or None on Settings, Look (`/dw keys`). They are the game's temporary bindings (`SetOverrideBindingClick`
  on a hidden button `DawnwatchKeyButton`, `SetOverrideBinding`), never written into the player's own; set 2 s after
  login and 1 s after every loading screen so that they come after KinFolk's J option (which sets its own at login, read
  for behaviour only), and after a fight when changed in one. Which of two temporary bindings on one key wins is
  modelled as "the newest" in the tests and is unverified here: `/dw keys` and the self-check say whether J is
  Dawnwatch's, and name KinFolk when it holds it.

0.18.7 (the user, 2026-11-24: "poisonmaking shouldnt be a thing in profession planning/crafting coverage either").
The saved data on disk (profession names and numbers only) showed the rogue's Poisons read as profession **40**,
"Poisons", from its window, which opens like a profession book. `Artisans.IsProfession(id, name)` (40, "Poisons",
"Poisonmaking") now keeps it out everywhere: the window is not read (the self-check's last scan says why); a hello,
a whole list (`AR`) or a few new recipes (`AN`) from an older Dawnwatch are left out (and never asked for); KinFolk's
are not listed; what was kept before is dropped at login (the player's own, guildmates', their recipes in the recipe
book) and poisons on a plan go; none can be planned. Lockpicking stays (asked for in 0.13.1).

0.18.6 (the user, 2026-11-24: "no jewelcrafting isnt in wow forever"): Jewelcrafting (skill line 755, Master
Jewelcrafter) is out of `Achievements.LINES` and Kit's profession icons, as Inscription was in 0.18.5.

0.18.5 (the user, 2026-11-24: "INSCRIPTION isnt in wow forever, the master icons on the guild roster cover peoples
names. we should show icons of materials in the plan interface, we should show icons of gear in the gear interface. we
should let linked itemms be clicked on in guild chat. we should link items/materials in whisper when asking a crafter
for something").

- **Inscription** (skill line 773, Master Scribe) is out of `Achievements.LINES` and Kit's profession icons. Whether
  WoW Forever has **Jewelcrafting** (755) was asked: it has not (0.18.6).
- **The roster's marks**: the name's width now leaves room for its marks (up to three, 15 px each) and the marks stand
  right after the name's text, never inside it; the Name column is 126 px (Lvl and Class gave 8). `Kit.Marks` is as
  wide as the marks it shows (it was always eight wide, which reached past the member card).
- **Icons**: the Plan's recipes (what they make: `Artisans.OutputOf`, else the recipe's spell) and materials, each
  with its link's tooltip; the farm list's materials inline; Gear's icons 22 px (were 18). `Kit.ItemIcon` now falls
  back on `GetItemInfoInstant` (the client's own item data) when `GetItemIconByID` gives nothing or the question mark.
  Nothing in game says the Gear icons were missing before; the user asked for them, they were small.
- **Links in the window's guild chat**: `Kit.Links(view, true)`: pointed at, the game's tooltip; clicked, `SetItemRef`
  (what the game's own chat does on a click: the item's window, a ctrl-click to try it on); shift-clicked, into the
  chat line. Before, the lines' links could not be clicked at all (the chat page never called `Kit.Links`).
- **The whisper to a crafter** (`Artisans.WhisperText`) uses the game's own links (`Compat.ItemLink`:
  `C_Item.GetItemInfo`'s link, so the server takes it; a link is never written by hand) for the item made and its
  materials. If that is longer than a chat line: the item linked and the materials named; then names only; then the
  item alone. An item the client has not loaded is named, and the game is asked to fetch it.

0.18.4 (2026-11-24: two bugs guildmates found in the game, passed on by the user from Discord; their names are not
kept here). **The first report from guildmates using Dawnwatch together**: two of them saw a pin from someone's call,
so at least the call (`R`) went round the guild channel on the user's realm.

- **"little pin deosnt go away after ending rally"** (two guildmates). Dawnwatch's own pin is drawn only while a call is
  open, and its ring is taken off when the call closes (tested since 0.6). What stayed is, as far as can be told
  from here, **the game's own waypoint**: Show on Map sets it (setting "Show on Map also sets the game's map pin", on by
  default), and so does the game's own code when the yellow map-pin link in a call's chat line is clicked; it shows on
  the map, on the minimap and as the tracked marker on screen, and nothing took it away. Now `Geo.ClearWaypointAt(site)`
  takes it away when it still stands on a call's place (same map, within 0.002 of the map's size: the chat link rounds
  to 1/10000) as the call is secured or runs out, when it is dropped from history, and on login (at once and again 15 s
  later, as the game may put a waypoint back late). A waypoint elsewhere is left alone. The same for a camp packed up
  or run out. That the pin they saw was the waypoint is a lead (the words "little pin"); the existing test had checked
  only Dawnwatch's own pin.
- **"I went from herb and tailoring to mining and BS. Addon picked up my new ones but also kept the old."** A read of a
  profession book only ever adds, and nothing ever took away a profession the character had dropped (`Artisans.Forget`
  existed and nothing called it), so its recipes went on being told in every hello. Skills (`SK`) already followed the
  game, but a guildmate's recipe lists stand in for skills not told, so Tailoring stayed there too. Now when
  `Achievements.ReadSkills` reads the game's skill lines (login, `SKILL_LINES_CHANGED`) and the read works (it found at
  least one profession), a profession of the player's list missing from it is forgotten once a second read at least 30
  seconds later agrees (one is planned). The player is told in chat; the next hello leaves it out and guildmates drop
  it (they always dropped what a hello no longer tells). By hand: Crafters, Your Professions, right-click, I No Longer
  Have It; or `/dw forget <profession>`. Opening the book again reads it back. If the skill lines say nothing on this
  client (unverified: checklist step 107), nothing is forgotten by itself and only the by-hand ways work.

0.18.3 (the user, 2026-11-24: "lets add tooltips to the sidebar tabs (home, watch, etc.) and give brief description of
categories are in each section. It's kind of hard to find some tabs such as 'achievements' when they are hidden behind
another tab. and its not clear as to which tab achievements are under until you explore the whole interface by hand").

- **The sidebar's tooltips**: pointing at a section shows what it is for (`about` in `SECTIONS`, `UI\Hub.lua`), then
  every page of it the player may see, each with one line on what it holds and its count of things waiting
  ("Requests (1): ..."), then what a click and a right-click do. A section of one page gives its `/dw` word instead.
- **The tabs' tooltips**: what the page holds and its `/dw` word.
- One line per page in `ABOUT` (`UI\Hub.lua`), or `about` in `Hub.AddTab`; `Hub.About(key)`. A test fails for a page
  with neither. `Kit.Tip` now takes a body worked out when pointed at (a function giving a text or lines).
- The tooltips are the game's own `GameTooltip` with wrapped lines; the sketches do not draw tooltips, so how wide they
  come out in the game is unseen.

0.18.2 (the user, 2026-11-24: "add a dev mode in settings that allows officers and up to view what version of
dawnwatch everyone is running. and also we should add in a motd to dawnwatch that checks version and asks people to
update if the curseforge version is newer than their installed version"; and, while it was built: "I would like all
of these features to run standalone, without all of those additional addons ... DawnWatch should be the standalone
hub for all of our guilds info").

- **Developer mode** (setting `devMode`, off; Settings, "For officers"): an officer with it on gets the **Versions**
  page in the Settings section (`UI\VersionsTab.lua`, `/dw versions`). It lists every member of the roster with
  the version their hello last told (every Dawnwatch since the first sends `ver` in `H`, so old copies show too),
  the old ones first and marked "old", when each was heard, "none heard" for the rest; bars of how many run each
  version; Ask Everyone Now (a hello that asks for one back). Right-click: Whisper: Please Update. A member with
  the switch on gets nothing.
- **The version on CurseForge**: an addon cannot reach the internet, so it cannot read CurseForge. An officer types
  the version that is up there, its page's address and a message of the day, and Tell the Guild sends `DV`
  (`Features\Versions.lua`; rev, version, link, motd; an officer's newest word wins, a member's is refused and
  counted). It is kept in the guild's saved data; a player who logs in asks (`Q` scope `X`) and an officer who holds
  it repeats it. Every Dawnwatch older than it prints at login "Your Dawnwatch is out of date: you have A, B is on
  CurseForge. Update it from <address>, then restart the game." and Home shows it with the address in the link
  box; the message of the day is printed once a session and shown on Home. Chat lines only, never a pop-up.
  Versions compare part by part as numbers ("0.18.10" after "0.18.9"; "0.18.2-beta" before "0.18.2").
  **Only copies with this code (0.18.2 on) can show the notice**; older ones still show their version on the page.
- **Released copies tell it themselves** (0.40.1; asked for on 2026-12-17: "a version check, and lets people know
  when theres an update on curseforge"). The release workflow packs with `tools\dawnwatch_package.py --release`,
  which writes `ns.RELEASED = true` into the zip's `Core\Config.lua` (the workspace's says false, and the packer
  refuses anything else), so only the zip that goes to GitHub and CurseForge is marked; a deploy from the workspace
  or a zip packed by hand never is. A marked copy adds `rel` 1 to its hello. Every copy keeps the newest marked
  version heard (guild's saved data, `heardRelease`: version, who, when); the newer of it and the officers' word is
  "the version on CurseForge", and an older copy says "... B is on CurseForge (<name> runs it). Update it ..." once
  a session, on Home too. An officer's Dawnwatch that hears a marked copy newer than the officers' word sends that
  word itself (`DV`, with the word's address and message kept) 3 to 15 s later, never before the hello round after
  its login has passed, unless another officer did first: copies from 0.18.2 on read `DV`, and officers repeat it
  at logins. Trust: a guildmate's hello is believed (the guild channel only carries guildmates); the notice names
  them, and an officer can set the word back on the Versions page.
- **Standalone**: Dawnwatch needs none of TrueSpy, Attune, Bagnon, Auctionator, KinFolk or OpenMap (all six are
  `OptionalDeps` in the TOC, which only orders loading). The test client has none of them unless a scenario adds
  one, so every scenario not about a bridge runs without them; the click-every-button test now checks that none is
  there. **Attunements were the one page that was empty without Attune**: the list of attunements and their steps
  are Attune's data. Now a guildmate who tells their progress also tells, for the raids and keys they have started,
  the attunement's name, short name, group and next step in words (`AW`, in parts). A player without Attune sees the
  guild's progress from that ("Without Attune here: what N guildmates with Attune told"); only their own progress
  needs Attune. Prices without Auctionator come from guildmates who have it; Bagnon only adds the bank and other
  characters to counts the game's own bags give.
- **A fix the new test found**: when a recruit joined, only the officer whose Dawnwatch moved the record to Trial was
  told. Every officer is now told once.

0.18.1 (the user, 2026-11-24: "for the attune section, I should be able to view all of my guild member's attunement
status' too. and basically be able to view coverage of who's attuned for what, and how far along the
questline/attunement they are").

- **Why guildmates were missing**: Attune knows guildmates only from its own guild survey. Read from the maker's
  disk (counts only): Attune held 10 characters, 7 of them the player's own, and the 3 guildmates had never been
  surveyed (no steps, only Attune's defaults).
- **Each player's Dawnwatch tells the guild what their own Attune knows** of them (message `AU`, in parts: each
  attunement's percent and its next step, from `Attune_DB.toons[name].attuned` and `.next`), beside the hello and
  when the numbers change (checked every five minutes). Setting `shareAttune` (on), a "Share mine" box on the page.
- **Guildmates with Dawnwatch and without Attune**: the page's viewer asks the guild (`AK`, at most every ten
  minutes, with the quest numbers of the raids' and keys' attunements taken from the viewer's own Attune) and they
  answer which of those quests they have turned in (`AB`, a bit a quest, `C_QuestLog.IsQuestFlaggedCompleted`).
  Their progress is worked out here: every step up to the furthest quest done, the level steps their level
  passes, and the whole attunement once its last quest is turned in. Everyone who hears the answers keeps them.
  It is an estimate (items and kills between two quests are not seen) and the page says where each number came from.
- **Where a guildmate's progress comes from**, best first: their own Dawnwatch telling Attune's numbers; Attune's
  own survey; their quests. A guildmate with neither Dawnwatch nor Attune cannot be seen.
- **The page has three views**: By attunement (as before, now with every source, and each name's next step when
  pointed at), By member (one guildmate's every attunement as bars, and their next steps in Attune's own words:
  "Kill <npc> (<place>)", "Turn in <quest>", from `AttuneLang` "Q1_", "N1_", "I_"), and Table (members down,
  attunements across, colour by how far). Whom: everyone, level 55 and up, only those known, or a raid team.
- Attune's steps are read as it counts them (`Attune_Data.steps` without spacers and follow-on steps).

0.18.0 (the user, 2026-11-24: "take another look at kinfolks features, we need to overhaul ours with similar
raiding, and recruiting features/page ... signups and an easy to use/understand interface for raid nights, lineup,
teams, loot, loot rules, points, etc. ... more graphs/analytics ... 'activity', 'needs', 'guild class makeup' ...
thoroughly test the features, q/a the addon. make sure things are reachable ... font / windows to be
resizable/customizable and dynamically reactive to resizing ... as many different resolutions as possible"). The plan,
with what was read of KinFolk (features only, nothing copied) and every choice made: `docs\dawnwatch-0.18-plan.md`.

- **A window for every screen.** A grip in the hub's bottom-right corner (the game's own chat-window grip images,
  `Interface\ChatFrame\UI-ChatIM-SizeGrabber-*`) drags it bigger, down to the size every page was laid out for
  (958 x 622) and up to the screen; `SetResizable`, `SetResizeBounds`, `StartSizing` (SimpleFrameAPIDocumentation).
  Every page is laid to its edges (`Hub.Grow`, `Kit.Stretch`): lists show more rows and wider ones (`Kit.List`
  makes rows as it grows), the band's picture is drawn larger rather than stretched past 1024. Zoom (Look, and
  Ctrl + mouse wheel on the grip, 5% a step, 60% to 160%); **fit to the screen**: worked out on login, on
  `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`, the window's own size gives way first and then the zoom, so it never
  leaves the screen at any resolution or UI scale (the Look page says "Shown at N%" when it had to). **Text size**
  (Look, `/dw text`): Smaller, Normal, Larger, Largest (-1 to +2 points), every Dawnwatch text at once
  (`Kit.Font` keeps each text's own size). Reset Window (`/dw reset window`). The small windows and menus are
  kept on the screen. The test harness now works out sizes from anchors as the client does, fires
  `OnSizeChanged`, and drags grips (`Client:resize`, `Client:screen`).
- **Shared data underneath.** Ledger records may have editors (`editor(name, record)`: officers, a team's raid
  leaders): their change is taken, the record keeps its writer, `by` names the last sender and both repeat it.
  **Sheets** (`Features\Sheets.lua`): documents several may write (teams, lineups, loot rules, recruits, the
  interview questions) in parts, newest whole revision wins, only from someone allowed to write it as held;
  someone who logs in sends a count and a fingerprint per book (`DQ`) and an editor who holds something else
  answers; a book may merge what only grows (recruit notes). **Journal** (`Features\Journal.lua`): raid points as
  lines only ever added, numbered per officer (`PJ`), asked for by number (`JQ`) and passed on by any officer;
  undo is a line; standings are their sum, so every client agrees.
- **Raids** (sections Raids and Loot): Raid Nights (`RN`/`RA`: make, move, cancel; answer Coming, Late, Tentative,
  Can't come with role, spec and note; the board with role counts against the team's targets; a badge for nights
  not answered), Lineup (`LU`: groups of five, bench, out, roles for the night, click a name then a place, Fill from
  Sign-ups by role targets and who sat out most, Lock, Checks, Invite, Arrange Groups, Take Attendance twice for
  late and left early, the night's loot record), Teams (`TS`: Core, Trial, Backup, Social, leaders, targets, lock),
  Loot Rules (`LR`: SR, need and greed, council, DKP, EPGP, +1, attendance floor, items a night, prices, points for
  a night, penalties, decay, house rules, copy to a team), Points (standings with attendance, history, a night's
  points, by hand, decay, undo, import, export), Wishlist (`WL`, ten items), History (by night or raider), and the
  Loot page's **By the loot rules**: the loot master starts a drop on the group's channel (`LS`), raiders answer in
  a notice that never opens in a fight (`LA`; need and greed roll for them), council members vote (`LV`), the
  answers are ranked by the rules, Give records it in the night's lineup and charges the points (`LG` closes the
  notices). The pasted Discord list stays (Raids, Discord List).
- **Recruiting** (its own section since 0.19.0, officers only): Post (`RT` the officers' ads and whispers, `RP` where an ad went), Prospects (`/who`, kept on this computer), Recruits (`RC`: a record per recruit, status, trial and check-in,
  red flags, interview summary, notes kept from both officers when written at once, Look Up from the target,
  /ginvite drafted in the chat box, copy out; a recruit who joins goes on trial by itself; a badge for check-ins
  due) and Interview (`RQ`: the guild's questions; a click puts one in a whisper; a recruit's whisper picks them).
  Records travel on the guild channel like everything else; Dawnwatch shows them to officers only.
- **Insights**: Activity (`AC`: online counts by hour of the realm's week from every Dawnwatch player, one teller an
  hour; a heat map in the player's clock, busiest hour and day, eight weeks' averages with joins and departures,
  last-on from the roster), Makeup (classes, levels, roles; everyone, level 60, on this fortnight, or a team),
  Needs (`GL`: goals ticked on the page, helpers, a whisper to a helper drafted; the guild's gaps: roles short of
  the teams' targets, professions without a master, attunements). Charts: `Kit.Bars`, `Kit.Columns`, `Kit.Heat`.
- **QA.** A scenario opens every page from its word and the sidebar, clicks every button on it (left and right)
  as officer and as member, and again at a big size with the largest letters: nothing raises. Bugs the tests found
  while building it: a sheet with a short id (`guild`, `questions`) made parts longer than the message's body
  field takes (a long rules text would never have been sent); an empty wishlist marked "unique" made a client take
  a guildmate's name as its own (every message from then on would have been refused); `Lineup.Get` gives two
  values, the second slipping into an editor check as a name; a row field called `item` again.

0.17.0 (the user, 2026-11-23: "things on the setting menu are cutoff. we should be able to customize the banner image,
and the guild name / garrison name", then "lets add another feature to the plan area, to add to auctionator shopping
list").

- **Settings fits again.** The page had grown past its bottom (Auctionator's and KinFolk's ticks and the command
  help ran over the footer). The window's size, style and minimap button moved to a new page, **Look**
  (`/dw look`), beside Settings. Two headings of the Enemies page that ran into the next column were shortened,
  a sound's long path shows its end, and the Plan page's cost line has its whole width.
- **The sketches now say what runs off a page**: `preview.py` prints "N part(s) run off the page X" for anything
  visible that reaches past a page's bottom or right edge (each page frame carries `dwPage`, its key).
- **The band's picture** (Look): Theramore at dawn, the crimson sunrise of the first versions (`Media\header`), no
  picture, or the player's own. Own: a file name alone is looked for in `Interface\AddOns\DawnwatchBanner\` (a
  folder of its own, so that updating Dawnwatch does not delete it), a folder and file in `Interface\AddOns\`, a
  path from `Interface\` as typed, or a number for one of the game's own files. The player says its shape (8:1,
  4:1, 2:1, 16:9, 4:3, square, or stretched) as an addon cannot ask a texture's size; it is laid as wide as the
  band and the chosen part (top to bottom) shows. Darken: none, 0.2, 0.4, 0.6 (vertex colour) so the names stand
  out. A file the game refuses (`SetTexture` returning false, `SimpleTextureBaseAPIDocumentation.lua:604-619`)
  falls back to Theramore and the page says so. Settings `bannerArt`, `bannerFile`, `bannerShape`, `bannerShift`,
  `bannerShade`; all change at once.
- **The names over the band** (Look): the guild's name and a garrison or hall, kept per guild in `bannerNames`
  (a character in another guild shows that guild's own name). Empty name: the guild's; empty garrison: none;
  Defaults: the guild's name and, for Crimson Dawn, Theramore Garrison. Enter in either box keeps both (keeping
  one draws the page again, which had refilled the other box and lost what was typed there; found by a test).
  Only on this computer: nothing of it is sent.
- **Auctionator shopping list** (Plan): the button Auctionator List makes Auctionator's shopping list "Dawnwatch
  plan" from what the plan is short of, each by its exact name with how many; right-click a material: Add to
  Auctionator's Shopping List puts that one on it beside what the list holds (the same item replaced, not
  doubled). Through Auctionator's interface for other addons (Auctionator 352 `Source\API\v1\ShoppingLists.lua`:
  `ConvertToSearchString`, `ConvertFromSearchString`, `GetShoppingListItems`, `CreateShoppingList`; read for its
  interface only). Making a list replaces one of the same name; at the auction house Auctionator starts searching
  it at once. Every call is wrapped in `pcall` (its errors are `error()` calls). Without those functions, no button.

0.16.0 (the user, 2026-11-23: "intergrate it with 'attune' addon and add an attunement coverage section, as well as a
gear coverage section to see all the gear that people are wearing"). Two pages in the Raids section.

- **Attunements** (`Features\Attunements.lua`, `UI\AttunementsTab.lua`): Attune (CixiDelmont, 16001-45, no
  licence: read for its data's layout only) keeps `Attune_DB.toons["First Last"].attuned[id] = percent` for the
  player and every guildmate its own guild survey heard, and lists its attunements in `Attune_Data.attunes`
  (ID, NAME, SHORT, GROUP via `AttuneLang`, FACTION, ICON). Dawnwatch reads both (never writes) and shows, per
  attunement of the player's side, who of the roster is attuned (100) and who is on the way (percent), out of
  how many Attune knows. Views: raids and keys, dungeon quests, everything. Nothing travels on Dawnwatch's
  channel (Attune has its own). Setting `useAttune`.
- **Gear** (`Features\Gear.lua`, `UI\GearTab.lua`): each Dawnwatch reads its own player's 19 slots
  (`GetInventoryItemLink`: item, enchant, random suffix) and tells the guild in message `GE`
  ("slot.item.enchant.suffix" in base 36, in parts; part 1 starts a fresh picture), beside the hello and 10 s
  after `PLAYER_EQUIPMENT_CHANGED`; setting `shareGear` (on). The page: guildmates whose gear is known with average
  item level (`C_Item.GetDetailedItemLevelInfo`, shirt and tabard left out), the one picked slot by slot as
  item links with their real tooltips, and a search for who wears an item. "Their Gear" in a roster member's
  right-click menu. An addon cannot see a far-off guildmate's gear: it is known only from their own Dawnwatch.
- **The window** (`UI\Hub.lua`; 0.28.0): the sidebar in three groups, YOU, GUILD and LEADING (folded at first for
  members), Find on the band (any page by its name, old name or what it holds) and Go To (every section and page).
- **Gear Guide** (`Features\Guide.lua`, `UI\GuideTab.lua`, `Data\GearGuide.lua`; 0.27.0): pre-raid best in slot for
  28 specs by Method.gg's and Wowhead's WoW Forever guides and by Dawnwatch's own score, on a paper doll and the
  player's character in 3D; each slot's next 10 by score, PvP rewards, any item found by name; sets with a version
  per role; loadouts kept per character, copied out and pasted in as a line. Read-only data; nothing is sent.
- A field name clash found by the tests while building it: a Kit.List row's `item` is the line's data, so a
  row's own text may never be called `item`.

## The watch for hostile players

`Features\Spy.lua` (threat, announcements, kill on sight, sharing, wins, the import), `Features\Sounds.lua` (every
sound and who may make one), `UI\Scanner.lua` (the small list), `UI\SoundsTab.lua` (the Sounds and Enemies pages of
Settings), the buttons on the Watch page.

| | What it does | Settings (default) |
|---|---|---|
| Seeing | A hostile player is known when they are the target, the focus, under the mouse, or have a nameplate in view (`Features\Watch.lua`, signal `ENEMY_SEEN`). | `spy` (on) |
| Threat | 1 to 100: 25, plus five for each level they are above the player (minus for below; 15 when the level is hidden), plus 30 on a kill-on-sight list, plus 8 for each fight lost to them (to 24), minus 5 for each won (to 15). Low under 35, caution, serious from 55, deadly from 75. | |
| Announcing | When one comes near and was not announced in the last minute: a sound (contact, kill on sight, or deadly), a chat line (kill on sight always; others only if chosen), the game's voice if chosen. | `spyChat` (off), `speech` (off) |
| Quiet | Listed in silence: in cities and inns, in instances, far below the player's level (9 levels), only-kill-on-sight mode. A kill-on-sight name is announced in all of those. Nothing at all: on a flight path, with the player's flag down (if chosen), ignored names, 15 minutes after `/dw snooze`. | `spyQuietRest`, `spyQuietInstance`, `spyQuietTaxi`, `spyGrey` (on); `spyQuietUnflagged`, `spyKosOnly` (off) |
| Resting | Asked for on 2026-11-22 ("the spy watch/calling for help should be disabled during battlegrounds/neutral areas such as ratchet, booty bay, etc. (customizable)"). In a battleground or arena, in what the game calls a sanctuary, and in the neutral towns on the player's list (told by the place's name), **the watch rests altogether**: nobody is announced, not even a kill-on-sight name; nothing is told to group or guild or taken from them; the scanner does not come up; nobody is put on the Watch list unless targeted. **And no call goes out by itself**: a death there counts towards no "killed twice" and nothing asks after it. A call the player makes themselves with Rally for Backup always goes (my reading of "calling for help": what the addon does unasked). The list starts with Booty Bay, Ratchet, Gadgetzan, Everlook, Steamwheedle Port, Mudsprocket, Nighthaven, Cenarion Hold, Light's Hope Chapel, Thorium Point; Settings has a Places page (the list, Add Where I Stand, add by name, The List as Installed), and `/dw safe` adds or removes the place the player stands in. | `spyOffBattleground`, `spyOffNeutral`, `rallyOffSafe` (on); `safePlaces` |
| The watch window (the scanner) | `DawnwatchScanner`: who is near (seen within 45 s or in view), kill-on-sight names first, then by threat (or newest, level, name); after them what group and guild report ("via <name>"), kept 5 minutes. Click: target (since 0.35.0, the game's secure button with `/targetexact`; or target and attack; or the Watch page); shift-click: kill on sight; alt-click: ignore; right-click: a menu. Scrolls with the wheel, sized by its corner, holds still in a fight. Shown while enemies are near, always, or only by `/dw scan`. Closed by hand it stays closed until nobody is near. Its own Settings page, Watch Window. | `scanner` (near), `scannerLock`, `scannerClick` (target), `scannerText`, `scannerSort`, `scannerBack`, `scannerFit`, `scannerPip`, `scannerLevel`, `scannerClass`, `scannerAge` |
| Kill on sight | The player's own list (`DawnwatchDB.kos`, 300 names, a reason each): Watch page button, `/dw kos Name Surname: reason`, shift-click in the scanner. The newest 25 are told to the guild as a ledger (`KS`, each entry its writer's own); guildmates' entries count as kill on sight, announced with whose list it is; a guildmate's new entry is said once in chat. Whoever kills the player twice (0.10.1's rule) goes on the list. TrueSpy's list still counts where TrueSpy is installed. | `kosShare`, `kosGuild`, `kosAuto` (on) |
| A line in chat by itself | When a kill-on-sight name comes near: one line in party or raid chat, or guild chat. **Off as installed**: it is a chat line nobody clicked for, and the one place Dawnwatch has such a thing. A line the game refuses is dropped, not left in the chat box. | `kosSayGroup`, `kosSayGuild` (off) |
| Sharing sightings | Who the player sees goes to the guild (`W` on the guild channel) and to the party or raid (`W` on the group's addon channel): name, class, level, kill on sight, and where the player stood. Not twice for one enemy in two minutes, not more than one sighting in five seconds. What comes in is listed in the scanner; it gets a chat line and a sound only for the zone the player is in (a kill-on-sight name gets its line anywhere). The group's channel carries sightings and nothing else: a group may hold strangers. | `spyTell`, `spyHearGroup`, `spyHearGuild`, `spyHeardChat` (on) |
| Wins and losses | A win: a hostile player the player attacked within 30 s lies dead as their target (once in two minutes each). A loss: the death recap gives them the killing blow. Both on the Watch page ("Won / lost") and in the threat. | |
| Sounds | Six kinds (a guildmate's call, a rider, secured, an enemy, kill on sight, deadly), each with a switch, a sound and a Test button; three sources for enemy sounds (own on, group's on, guild's **off**); one switch over all; the channel (Master, sound effects, dialog); 15 of the game's own sounds to choose from, sound files of the player's own by path, and sounds other addons registered with LibSharedMedia by name. Test says so when the game reports it played nothing. | `sound`, `soundChannel`, `snd_*`, `sndOn_*`, `sndFrom_*`, `soundFiles` |
| TrueSpy's lists | One button (Rally, Enemy Watch): its kill-on-sight names with reasons, its ignored names, its wins and losses are copied. Nothing of the player's own is overwritten; TrueSpy's saved data is read, never written. | |

**What TrueSpy has that is not here, and why.**

| TrueSpy | Here |
|---|---|
| Stealth siren, enemy cooldowns and interrupts, crowd-control DR, healer marks, battleground kill feed, after-action reports (opener, damage, time to die) | **Cannot be done on this client**: each needs the combat log, which is closed to addons (TrueSpy's own text says so: "detection runs on nameplates, target, focus and mouseover"). |
| Click a name to target them | **Built in 0.35.0** with the game's secure buttons, as TrueSpy does: in a fight the window holds still, and names that come then are clickable when it ends. |
| Map marks (death skulls, enemy marks, victory stars), minimap pins, the direction arrows, TomTom waypoints | Not built yet. Dawnwatch has map pins for calls and camps (`Map\Pins.lua`) to build on. |
| The Intel Center (tables, search, filters, export, statistics), session debrief, nemesis ledger, kill highlights, revenge contracts, guild bounty board, guild leaderboard | Not built yet. The Watch page is the table for now. |
| Danger radar (screen-edge glow), battleground objective calls and "incoming" calls, auto-inspect, WeakAuras kit, settings profiles and export strings | Not built yet. |
| Auto-open and auto-hide by threat, opacity, text size, accent colours, header layouts, names-only window | The watch window has three ways of showing, a lock, size, text size, background, columns and order (0.35.0). Auto-open by threat and accent colours not yet. |

## The look

`UI\Kit.lua` makes every widget, so the look is decided there and in the hub's frame (`UI\Hub.lua`).

| Part | Made of (the game's own) | Crimson Dawn's own |
|---|---|---|
| The hub | `PortraitFrameTemplate`: metal frame, title bar, close button, round portrait, stone ground | the crest in the portrait (`Media\portrait.tga`), a crimson cast over the stone, **the banner: Theramore at a crimson dawn** (`Media\banner.tga`, 1024 x 128, painted for Dawnwatch by `tools\dawnwatch_banner.py`; the old rising-sun band stands in until the game is restarted), the guild's name in the game's Morpheus letters |
| The pages (since 0.13.0) | `Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal` (the achievement book's parchment) | dark ink for every text on it; a colour written into a text is darkened to read there (`Kit.Ink`, `Kit.Darker`: class colours keep their hue); headings in Morpheus and crimson ink; lists and panels on a page are cards of lighter parchment with a brown line |
| Headings across a list (Crafters' professions) | `Interface\AchievementFrame\UI-Achievement-Category-Background`, as the achievement book crops it | light words on the dark bar |
| Icons | `Interface\Icons\*` by file (sidebar sections, professions), `C_Item.GetItemIconByID` (materials, written into the text), `C_Spell.GetSpellTexture` (recipes), atlas `classicon-<class>` (crafters) | a thin dark frame; a question mark where the client has no such file |
| Online lights | `Interface\COMMON\Indicator-Green` / `-Gray` (retail's files; not named by this build's own code) | a painted dot where the client lacks them |
| The draft, the camp report | `DefaultPanelTemplate` | the cast over the stone |
| Banners, notices, the farm list, menus (anything not on a page) | `TooltipBackdropTemplate` | dark crimson ground, a line of gold |
| The sidebar (and lists in windows of their own) | `InsetFrameTemplate` over the game's marble, darker for the sidebar since 0.13.0 | the cast ; rows glow with the game's quest-title highlight, the chosen one is crimson with a gold edge |
| Buttons | `UIPanelButtonTemplate` (the red button) | the word in gold ; the one that is "on" keeps the game's highlight |
| Tick boxes | `UICheckButtonTemplate` | |
| Boxes to type in | `InputBoxTemplate` ; `SearchBoxTemplate` for a box that searches | the hint text |
| A choice | the red button with the game's dropdown arrow (atlas `common-dropdown-a-button`) | |
| A list's scroll mark | `Interface\Buttons\UI-ScrollBar-Knob` | |

Rules it keeps: every part is asked of the client by name inside `pcall` and made plain (the look of 0.6.0 to
0.10.2) if the client refuses it, part by part; every word is a text of Dawnwatch's own, so nothing depends on
how a template names its label; an image is set by file and the client's answer decides whether a colour
stands in; nothing secure is used, so every window still opens and works in a fight. Settings, Look has "Window
style": Dark stone (the pages of 0.11.0 to 0.12.2; the default since 0.20.1) or Parchment (the default from 0.13.0
to 0.20.0). The Plain style a player could choose was taken out in 0.20.1; plain parts remain only where the client
refuses one of the game's. `/dw diag` has a line "Windows" saying which style this session drew and naming any part
the client refused.

From 1 December to 6 January (0.21.0) a Christmas look lies over the hub: a garland with lights and bows across the
top, strands of pine down the sides, a Santa hat on the crest, gifts at the bottom corners and snow falling round the
window (`UI\Christmas.lua`; the pictures by `tools\dawnwatch_christmas.py`). Since 0.22.0 Santa's sleigh flies by
every 10 to 30 seconds: the game's own reindeer and Great-father Winter in a drawn sleigh (`UI\Sleigh.lua`).
Settings, Look, "Christmas look": snow and Santa's sleigh (the default), falling snow only, the sleigh only, nothing
falling or flying, or off. See 0.21.0 and 0.22.0 above.

After 0.48.1 (the user, 2026-12-30: "lets transition everyones clients from a christmas theme, to a new years theme,
via the world of warcraft fireworks and whatnot"), Christmas ends on 26 December and **the New Year look** runs from
27 December to 6 January, by each computer's calendar. Nothing is sent: a guildmate sees it once their Dawnwatch has
this version.

- The same pieces in the same places with other pictures (`tools\dawnwatch_newyear.py`, `Media\newyear_*.tga`): gold
  tinsel, hanging stars, rosettes, a party hat, a crate of rockets, confetti in five colours. A window already made is
  dressed again when it opens on the 27th; no `/reload`.
- **Fireworks** (`UI\Fireworks.lua`) for the sleigh: three to five shells, 1.6 to 2.6 seconds apart, then 10 to 25
  seconds' rest, bursting over the top or beside the window, on frames behind it. They are the game's models by file
  number: 166165 to 166170 (`Spells\Fireworks_*`, all six in this client's SpellVisualEffectName, build 1.60.1.71619).
  Read from the files: the rocket climbs 8.33 yards and 2.78 forward in 1.5 s, bursts, sparks live 3 s, the animation
  is 3 s long; so a shell is faded from 2.9 s and put away at 4.2, before a second burst at 4.5.
- Behind each a soft burst drawn for Dawnwatch, alone and in full where the game has not loaded its model after a second.
- No sound. The setting is `christmas`, the same one: its choices read "Confetti and fireworks" and so on while the New
  Year look is on. `/dw newyear [on|off|confetti|fireworks|fire|now]`.

0.13.0 (the user, 2026-11-23: "can we update the interface even more to use wow icons, and have a wallpaper of
theramore garrison (header/banner) it looks a bit better since the last update but we need it to really look nice",
with a screenshot of another guild addon's crafting page as "a real reference"). From that picture the building
blocks were taken, never its art: parchment pages, dark ink, the game's icons everywhere, Morpheus headings, red
buttons, green online lights, dark category bars. The game's own Theramore pictures were looked at first (retail's
`LoadScreenTheramoreAlliance` / `Horde` are the Mists of Pandaria scenario screens of Theramore's fall, with a crater
or a mana bomb and the expansion's logo; the Dustwallow warboard card shows a marsh path), and none fits a
garrison's banner, so the banner is painted. The user's 36 screenshots were looked at as one contact sheet: all are
level-ups with the interface on, none of Theramore. **A screenshot of Theramore with the interface hidden (Alt+Z)
would make a truer banner**; `tools\dawnwatch_banner.py` is where it would be fitted.

**What is not known:** how any of it looks in the game. The templates and images are named by this build's own
interface files (FINDINGS), but the pictures in `docs\dawnwatch-preview` are sketches of them drawn by the test
harness, not the game's art. A screenshot from the game decides (the user's `Screenshots` folder can be read).

There was no earlier Dawnwatch on this machine before 0.6.0. Messages that are not protocol 1 are dropped whole,
and saved data without a schema number is set aside under `legacy`.

## Where to change what

| To change | File |
|---|---|
| Every number and name: rally lifetime, pacing, time limits, camp tiers, the campfire spell | `Core\Config.lua` |
| What is saved, defaults, migration | `Core\Store.lua` |
| Anything asked of the client (and how its absence or a hidden value is handled) | `Core\Compat.lua` |
| The wire format, and `P.Define` for a feature's own message kinds | `Net\Protocol.lua` |
| Sending and receiving, pacing, holds, floods | `Net\Comms.lua` |
| Positions, distances, the game's waypoint, opening the map | `Map\Geo.lua` |
| Dawnwatch's own pins on the world map | `Map\Pins.lua` |
| Rally rules | `Features\Rally.lua` |
| The rules every "someone writes it, others answer it" feature keeps | `Features\Ledger.lua` |
| The guild's history of its members (the game's log kept, KinFolk's record, what members did) | `Features\History.lua` |
| Loot and rolls from the game's loot lines; the guild's finds | `Features\Drops.lua` |
| My Loot, Guild Loot, Wishlist | `UI\LootHistoryTab.lua` |
| A member's record on Promotions; Guild History | `UI\PromotionsTab.lua`; `UI\HistoryTab.lua` |
| Crafting requests, events, polls (each a ledger) | `Features\Requests.lua`, `Outings.lua`, `Polls.lua` |
| Who is an officer, notices, the guild's profile | `Features\Officers.lua` |
| The bank's stock and bank requests | `Features\Bank.lua` |
| Guild chat, guild news | `Features\Chat.lua`, `Features\News.lua` |
| The loot history from Gargul | `Features\LootLog.lua`, `UI\LootHistoryTab.lua` |
| Watch, Roster, Artisans, Coverage, Board, Camps, self-check | `Features\*.lua` |
| What is done without being asked: counting enemies; the call after two deaths to the same player; camps that report themselves; a call kept up to date | `Features\Watch.lua` (`Near`, `Recap`, `Twice`); `Features\Rally.lua` (`Hunted`); `Features\Camps.lua` ("A camp that reports itself"); `Features\Rally.lua` (`Follow`, `Tick`); the offers in `UI\RallyDraft.lua` |
| The plan, what it takes, the farm list | `Features\Plan.lua`, `UI\PlanTab.lua`, `UI\FarmList.lua` |
| Every recipe of the game (Show unlearned): the list, the skill to learn, names | `tools\dawnwatch_recipes.py` (writes `Data\Recipes.lua` and `docs\dawnwatch-recipes-data.md`); `Features\Artisans.lua`, `UI\ArtisansTab.lua` |
| The switches of everything automatic | `UI\SettingsTab.lua` (the Automatic page), defaults in `Core\Config.lua` |
| Where chat lines go: answers (`ns.Print`), lines nobody asked for by kind (`ns.Notify`, `ns.Chatbox`); the Chat Box page | `Core\Core.lua`; `UI\SettingsTab.lua` |
| When the player is busy, calls kept quiet, the bell and what waits on it, the reminders in a capital; the Notices page | `Features\Notices.lua`; `UI\Alert.lua` (`Hold`); `UI\Bell.lua`; `UI\SettingsTab.lua` |
| Colours, fonts, buttons, lists | `UI\Kit.lua` |
| The window, its sidebar (groups, sections), page tabs, Find and Go To; where a page sits is its own `Hub.AddTab` (section, order) | `UI\Hub.lua`, `UI\*Tab.lua` |
| The pages and the smaller windows | `UI\*Tab.lua`, `UI\RallyDraft.lua`, `UI\Alert.lua`, `UI\MinimapButton.lua` |
| What is used of other addons; what is offered to them | `Features\Bridges.lua`; `Features\API.lua` |
| Slash commands | `Commands.lua` |
| The images | `tools\dawnwatch_art.py` (writes `Media\*.tga` and `docs\dawnwatch-art.png`) |

How to add a feature (a page, a message kind, a ledger, tests, a picture) is in `docs\dawnwatch-dev.md`.

## What this client allows

Build `1.60.1.71037`, interface `16001` (client folder and the UI source mirror agree; `.\wf.ps1 status`). The table was
written against build 70959; the client moved to 71037 on 2026-11-21, a patch of eight files (friends list,
target frame, unit menus, map navigation by gamepad) none of which Dawnwatch reads or calls, and the tests pass
against the new build's documentation. Line numbers below are 70959's.
"Client source" means Blizzard's UI source for this exact build in `refs\wow-ui-source`. "Lead" means another
addon's code or notes: worth knowing, not proof. "Needs the game" is settled by the line of `/dw diag` named.
File and line references for the second half of the table are in `docs\FINDINGS.md`.

| Mechanism | What is established | How | What Dawnwatch does |
|---|---|---|---|
| Guild addon messages | `C_ChatInfo.SendAddonMessage(prefix, text, "GUILD")` returns a result number: 0 sent, 3 or 8 throttled, 10 not in a guild, 11 lockdown. `CHAT_MSG_ADDON` carries prefix, text, channel, sender. | Client source (`ChatInfoDocumentation.lua:516, :801`, `ChatConstantsDocumentation.lua:147`) | Queue, one message per 1.05 s, calls first. Throttled: wait 3 s. Lockdown: hold and retry every 2 s. |
| Messages held back | `C_ChatInfo.InChatMessagingLockdown()` and `AreOutgoingAddonChatMessagesRestricted()` exist (`Blizzard_Game\Mainline\EventImplementation.lua:921` calls the second). **When they are true is not known**: in open-world combat? | Client source; **needs the game** (`/dw diag`: "Messages held by the game now", run in a fight) | The queue waits and goes on by itself. The draft and the hub's footer say so. |
| Pace and delivery | One message a second is what gets delivered; faster ones went missing. Some players' messages are accepted and never delivered. | Lead (KinFolk `Community.lua:20, :145`) | Pace above. A few receivers answer each call with a receipt, so the caller sees "Reached the guild: N confirmed" or "no guildmate has confirmed it yet". |
| Names | Characters are "First Last" with no realm; the realm is not reported the same way for everyone. | Lead (KinFolk `Names.lua:3`, `Sync.lua:955`) | Anything after a hyphen is dropped on both ends. The realm's own spelling of the player's name is learned from the echo of the player's own message. |
| Hidden ("secret") values | Text, names, numbers can be hidden; comparing or joining one raises. | Observed (FINDINGS, BugGrabber); client source | Every value read from a unit, a chat event, the roster, the bank or the map is tested first; a hidden one counts as absent. Nothing hidden is ever sent. |
| Player position | `C_Map.GetBestMapForUnit`, `GetPlayerMapPosition` give map and 0..1 position outdoors, in combat too. | Observed 2026-11-11 (SongCompass diag: map 1434, in combat) | Calls carry map number and position to four decimals. No position inside instances: no call there. |
| Opening the world map | `OpenWorldMap(map)` ends in `ShowUIPanel`, which **refuses addon code during combat** and prints "interface action failed". | Client source (`UIParentPanelManager.lua:854-888`, `Blizzard_WorldMap.lua:1413`) | Out of combat: opens the map on the call's zone. In combat: does not ask; places pin and waypoint, says "press M", and offers the game's own link. |
| The game's waypoint | `C_Map.SetUserWaypoint`, `CanSetUserWaypointOnMap`, `C_SuperTrack.SetSuperTrackedUserWaypoint`; the map draws it (`Blizzard_WorldMap.lua:222`). **Whether this client takes a waypoint on its zone maps is not known.** | Client source; **needs the game** (`/dw diag`: "Game waypoint on this map") | Set when the map takes one and the setting is on. Never the only pin. |
| Map-pin link in chat | The `worldmap` link is handled by the game's own code (`Mainline\ItemRefHandlers.lua:219`), so clicking it opens the map even in combat. | Client source | Each incoming call's chat line carries one, written after the pattern of a link the client itself made. |
| Dawnwatch's own pin | Plain frames on `WorldMapFrame:GetCanvas()`, placed like the game places pins (`Blizzard_MapCanvas.lua:758, :803, :809`); nothing is added to the game's pin machinery. | Client source; lead (KinFolk and TomTom draw pins on this client) | Drawn on every map the client knows, whether or not it takes a waypoint; also on the continent map, through the world position. |
| Distance in yards | `C_Map.GetWorldPosFromMapPos`; `C_Map.GetMapWorldSize` is documented as "size in yards". | Client source; conversion observed working 2026-11-11; **needs the game** (`/dw diag`: "Distance in yards") | Trusted only after two checks at the player's position. Otherwise the camp range limit is not applied and the Camps page says so. |
| Combat log | `COMBAT_LOG_EVENT_UNFILTERED` is restricted; asking for it pops a dialog on this client. | Client source (`CombatLogDocumentation.lua:130`); lead (TrueSpy `Detect.lua:979`) | Never asked for. Enemies are seen through target, focus, mouseover and nameplates only. |
| Death | `PLAYER_DEAD` is documented. `C_DeathRecap.GetRecapEvents` is documented; **whether an addon may read names from it is not known.** | Client source; **needs the game** (`/dw diag` after a death: "Death recap for addons") | The place is taken at `PLAYER_DEAD`. A recap name counts a death only when it is the killing blow and a hostile player already seen. |
| Profession book | The game's own book reads `C_TradeSkillUI.GetFilteredRecipeIDs` (`Blizzard_Professions.lua:847`). `GetAllRecipeIDs` is in neither the documentation nor Blizzard's Lua for this build, **and answers on this client** (0.6.0's saved data holds a read marked full). **Whether the full list names recipes not learned is not known.** | Client source; observed from the disk 2026-11-20; **needs the game** for the not-learned part (`/dw diag`: "Last profession read") | Full list first, filtered list otherwise (read marked partial). A read only ever adds learned recipes. What the full list shows as not learned is kept on this computer for Coverage. |
| Guild roster | `GetNumGuildMembers` is called by the game (`MailFrame.lua:107`). **`GetGuildRosterInfo` and `GetGuildRosterLastOnline` are in no file of this build's UI source**; the game's guild window reads `C_Club` records. KinFolk reads both globals on this client: name 1, rank 2, rank position 3, level 4, zone 6, note 7, officer note 8, online 9, class 11. | Lead (KinFolk `Data\Members.lua:177-267`); **needs the game** (`/dw diag`: "Guild rank") | Read through `Compat.Roster`; asked for at most every 10 s. A missing or hidden field is blank. |
| Who is an officer | Rank position 0 is the Guild Master, larger is lower. | Lead (as above) | Position 0 and 1 are officers unless the Guild Master sets otherwise. It is read from the game's roster for the *sender* of a message, so nobody can claim it. |
| Officer notes | `C_GuildInfo.CanViewOfficerNote()` is what the game's guild window asks. | Client source | The officer note is read only when it says yes. Never sent. |
| Inviting | `C_PartyInfo.InviteUnit(name)` is not protected and is called by the game from plain clicks. | Client source; lead (KinFolk does it with a "First Last" name) | Only from the Invite button on a member's card, only for someone online. |
| Whisper drafts | `ChatFrameUtil.ChooseBoxForSend`, the box's `SetTellTarget` and `SetChatType`, `ChatFrameUtil.OpenChat` (`ChatFrameUtil.lua:448`, `ChatFrameEditBox.lua:18-50`). "/w First Last" would whisper "First". | Client source; lead (KinFolk `Names.lua:108`) | The target is set on the box, the text put in 0.1 s later. No whisper is ever sent by Dawnwatch. |
| Saying a guild-chat line | `C_ChatInfo.SendChatMessage` has restrictions and returns nothing; the game's own box calls it from Enter. A refusal is told through `ADDON_ACTION_BLOCKED` / `_FORBIDDEN`. **Whether the game takes the call from an addon's own box is not known.** | Client source; lead (KinFolk does it; another addon's automated call was blocked here); **needs the game** | Called only from the player's Enter or click. Not called while the game holds chat back. A line the game refuses goes into the game's own chat box, set to guild chat, and the direct way is not tried again until the next login or reload. |
| Hearing guild chat | `CHAT_MSG_GUILD` (text 1, sender 2, flags 6, Discord record 18); hidden while the game locks chat. | Client source | Kept per guild, last 300 lines. Hidden lines are not kept. Lines relayed from Discord are marked. |
| Guild log | `QueryGuildEventLog`, `GUILD_EVENT_LOG_UPDATE`, `GetGuildEventInfo` (type, two names, rank, time elapsed). The game's join and leave sentences (`ERR_GUILD_JOIN_S` and kin) are not in the mirror. | Client source; **needs the game** (`/dw diag`: "Guild news") | News comes from three sources: the roster changing between reads, the game's sentences in system chat, the guild log. The same thing told twice is one entry. |
| Guild bank | The game's bank window reads `GetNumGuildBankTabs`, `GetGuildBankTabInfo`, `GetGuildBankItemInfo`, `GetGuildBankItemLink` and asks for a tab with `QueryGuildBankTab`; the three bank events are documented. Slots are given only at a vault, and only for a tab that was asked for. **Whether addon code may ask for every tab is not known.** | Client source; lead (KinFolk `Features\Bank.lua:234`); **needs the game** (`/dw diag`: "Guild bank") | When the bank opens, each viewable tab is asked for, one after another; a tab counts as read only when the game answered for it. Nothing is ever moved. |
| The player's group | `IsInRaid`, `GetNumGroupMembers`, `GetRaidRosterInfo(i)` (name 1, rank 2, class file 6, online 8) are what the game's raid frames read (`Blizzard_CompactRaidFrameContainer.lua:366-396`). `C_PartyInfo.ConvertToRaid` is documented, with restrictions. | Client source | Read through `Compat.Group`; a member whose name the game hides is left out. A party is made a raid only from the player's click. |
| Drops | `START_LOOT_ROLL` (roll number, time) and `GetLootRollItemInfo(rollID)` (name 2, quality 4) are what the game's roll window uses (`GroupLootFrame.lua:317`); `LOOT_OPENED`, `GetNumLootItems`, `GetLootSlotLink`, `GetLootSlotInfo` (quality 5) what its loot window uses (`LootFrame.lua:69, :227`). `GetLootRollItemLink` is called by no Blizzard file of this build. Loot methods in the enum: free for all, round robin, master looter, group, need before greed, personal. **Which of them this game offers is not known.** | Client source; **needs the game** (`/dw diag`: "Raids") | A drop is taken from the roll window and from the loot window the player opens, whichever comes; by the link when there is one, by the item's name otherwise. |
| Rolls | `/roll` runs `RandomRoll` (`SlashCommands.lua:1251`); the result is a system line built from the game's sentence `RANDOM_ROLL_RESULT`, which is not in the mirror (it has no strings file). | Client source; **needs the game** (`/dw diag`: "Raids ... the game's roll sentence") | The sentence is read from the client at run time and turned into a reader, whatever its language or the order of its parts; the English sentence stands in when the client has none. |
| The game's own roll results | `C_LootHistory.GetSortedInfoForDrop(encounter, key)` gives the item's link and the winner (name, roll); `LOOT_HISTORY_UPDATE_DROP` says when (`LootHistoryDocumentation.lua:59-113, :147-170`). | Client source; **needs the game** | A winner the game names is written into the log once. |
| A line to the group | The same call as guild chat, with "RAID" or "PARTY". | As "Saying a guild-chat line" | Only from the leader's click; a refused line goes to the game's own chat box, set to the group's chat. |
| The game's calendar | `C_Calendar.GetNumGuildEvents`, `GetGuildEventInfo`. | Lead; **needs the game** | Listed read-only on the Events page when the client gives them. |
| Text in several bytes | Lua's classes for space, control and letter, and its upper and lower case, follow the computer's language setting. | Observed in the test harness; lead for the game (KinFolk `Safe.lua:101`) | None of those classes is used on text: spaces, control codes and capitals are named byte by byte (`Core\Util.lua`). |
| Campfire casts | This game has campfire kits in three grades, made by Cooking (Basic at 4, Journeyman at 18, Expert at 40), and camp tents and chairs. Spell names in an installed addon's data: "Basic Campfire" 818, 1290, 1229737, 1307227; "Journeyman Campfire" 1283400, 1307252; "Expert Campfire" 1291341, 1307237; "Camp Tent" 1229432, 1229487, 1255248, 1307230; "Camp Chair" 1229517, 1255250, 1307229. Another addon's crafting list has 1229737, 1283400 and 1291341 as the Cooking recipes that *make* the kits. **Which number the player's cast reports when a kit is used is not known**; the 13072xx batch is my guess. | Lead (ForeverAuras `SpellNameData.lua`, AtlasLoot `data-forever.lua:2698-2714`); **needs the game** (`/dw diag`: "Camp casts seen" names every cast with "camp" or "tent" in its name, known or not) | `Config.CAMP_CASTS` by number, `CAMP_CAST_NAMES` by English name; the three recipe numbers, and any recipe of the open profession book, are never taken for a fire. `/dw camp` always works. |
| Sitting by a campfire | Sitting near a campfire puts a one-minute countdown aura on the player, "Welcoming Campfire", spell 1229739, whoever lit the fire; when it runs out the camp's benefits land and a new minute starts. Auras are readable by addons out of combat (`C_Secrets.ShouldAurasBeSecret`), and the aura calls raise while they are not. `UNIT_AURA` and `C_UnitAuras.GetPlayerAuraBySpellID` are documented. | Lead (the addon social_diary's notes of its author's own probe, `Features\Campfire\Capture.lua:1-60`); client source for the functions; **needs the game** (`/dw diag`: "Sitting by a campfire") | `Compat.HasAura` asks only when the client says auras are open; "will not say" changes nothing. The countdown appearing is "a fire burns where the player stands". |
| Seeing a fire in the world | No function lists the objects around the player. A world object has no nameplate here, and its tooltip's name reached addon code as a secret value (FINDINGS, 2026-11-09). | Observed earlier; client source | Not attempted. A fire is known when someone with Dawnwatch lights it or sits by it. |
| Enemies in view | `NAME_PLATE_UNIT_ADDED` and `NAME_PLATE_UNIT_REMOVED` carry a unit token (`NamePlateManagerDocumentation.lua:118-145`); `UnitIsPlayer`, `UnitCanAttack`, `UnitFactionGroup`, `UnitIsUnit(token .. "target", "player")` answer for it or return a secret. 0.6.0's saved data holds 34 hostile players by name, so names are readable at least out of combat. **What is hidden in a fight is not known.** | Client source; seen on disk; **needs the game** (`/dw diag`: "Enemies in view", in a fight) | Counted from nameplates (one whose name is hidden counts without a name), the target and focus, and anyone targeted or pointed at in the last 20 s. The most counted is remembered 90 s. |
| Being hurt | `UNIT_COMBAT` for the player with the word "WOUND" (used since 0.6.0 for "who struck first"). It says nothing of who struck. | Client source; **observed in game 2026-11-22** in so far as the offer 0.10.0 raised from it came up in the user's fights (FINDINGS) | Since 0.10.1 only "who struck first" on the Watch page. The offer it led to in 0.10.0 was in the way and is gone. |
| Counting items | `C_Item.GetItemCount(item, includeBank, includeUses, includeReagentBank, includeAccountBank)` (`ItemDocumentation.lua:451-468`); `BAG_UPDATE_DELAYED` (`ContainerDocumentation.lua:677`); the vendor, mail, bank, trade, auction, guild bank and profession windows each have a documented open and close event. `C_Item.GetItemInfoInstant` is documented. | Client source; **needs the game** (`/dw diag`: "Bag counts") | The plan counts bags and bank together. A hidden count reads as none. |
| What one making gives | `GetRecipeSchematic` gives `outputItemID` and `quantityMin` (`TradeSkillUITypesDocumentation.lua`). | Client source; **needs the game** | Kept with the player's own recipes; decides how many makings a broken-down material takes. |

## Rally calls

Lifetime: **15 minutes after the caller's last update** by default. Reasoning: a world-PvP skirmish is decided in
a few minutes and riders need a few more to arrive; after a quarter of an hour without a word from the caller, a
call is stale. The one place it is set is `Config.RALLY_LIFETIME`; a caller may choose 5 to 60 minutes in
Settings, and the length travels inside the call, so every client ends it at the same moment. Closed calls stay
on the board 30 minutes (`Config.RALLY_HISTORY`).

Rules, each covered by a test and a deliberate break:

- The owner of a call is the name inside its id, and a call is only taken from the sender of that name. Nobody
  can open, change or secure a call in another's name.
- A response belongs to its sender. The caller cannot answer their own call.
- Every change carries a revision that follows the realm's clock and only grows. An older or equal revision is
  ignored. Secured is final.
- Nobody sends "expired"; every client works it out from the last revision and the lifetime.
- One open call per caller: calling again updates it. A newer call id from the same caller closes the older.
- A call dated more than 3 minutes ahead, or older than its lifetime plus history, is refused.
- At most one announcement per caller every 20 s. An exact repeat within 3 s is dropped. A sender who floods is
  cut off.
- After a reload, calls come back from saved data. After a login, a client asks once; the caller's client
  repeats the open call and riders repeat their answer (at most once per 8 s, however many ask).
  **Limit:** a newcomer gets a call only while its caller is still online, because only the caller may speak for it.

## What Dawnwatch does by itself

Asked for on 2026-11-21. Each item has its own switch on the Automatic page (`/dw automatic`); the defaults are in
the table. The lines that are kept: **no chat line or whisper goes out without a click of the player's own, and
nothing pops up in a fight.** What goes out by itself goes on the addon channel only, to guildmates with
Dawnwatch. Until 0.10.0 no call went out without a click either; since 0.10.1 one does, by the user's own rule
("killed twice", below).

| What | When | Default | The rule |
|---|---|---|---|
| The draft's enemy count and attacker | the draft opens, and while it is open | on (`rallyCount`) | The count is the hostile players in view; it only grows while the draft is open. The attacker is the one aiming at the player, or the only one seen. After a death: the count and the one aimer noted at the moment of death. Whatever the player sets by hand stays; an attacker taken out is not picked again. A death is counted against an attacker only when the player chose or typed them. |
| Killed twice: the call goes out | the player dies in the open world, and the same hostile player was on them at an earlier death within 15 minutes (`Config.REPEAT_WINDOW`) | on (`rallyRepeat`) | "Was on them" (0.10.2): **the game's death recap shows them among the last blows before the death** (the killing blow's first), or the player named them for the earlier death. A source in the recap is a player when the client says so (its GUID or combat-log flags, used only if they are there) or when its name is a hostile player's on the Watch list (a fuller name is tried by its first word, against someone seen in the last three minutes). **A recap with no player in it makes the death nobody's kill**: it counts towards nothing, whoever was aiming at the player. Only where the recap gives nothing at all (no recap, or every source hidden) does "seen aiming at the player in the fight or at the moment of death" stand in. The call is sent from the place of this death with that player's name, how many were about, and the note "Killed twice by the same player." The player is told in chat and by a bar with Call It Off (20 s; it closes the call for everyone). Each death belongs to one pair: the second, fourth, sixth death calls. Not with a call of the player's own open, not while the draft is open, not in an instance, not without a guild. Never said in guild chat. No death is counted against the player it names. Where the client will not say who aims at whom and gives no recap, nobody is guessed and nothing is sent. |
| Asked after a death | the player dies in the open world, once the recap has been read (0.6 s) | **off** (`deathAsk` = never; `seen` "Only when players killed me"; `always`. On the Settings page) | The offer of 0.6.0 to 0.10.0: "You fell at ... Call the guild for backup?" with Call Now, Rally for Backup, Not Now. `seen`: only when the recap shows a hostile player among the last blows, never after a death by creatures; where the recap gives nothing, when hostile players were seen. A draft opened from the place of a death by creatures names nobody. On in every version before 0.10.1; an existing install starts at "never" too (the setting has a new name so that the old default does not linger). |
| In a fight | | | Nothing asks. 0.10.0 offered a call when the player was hurt with a hostile player on them; the user found it in the way (2026-11-22) and it is gone, switch and all. A bar that is on screen when a fight starts is hidden. |
| An open call's count | more enemies in view than the call says | on (`rallyFollow`) | The call is sent again with the new number, at most every 30 s and never within the 20 s between announcements. Upwards only. |
| "Is the area secured?" | the player's call is open, no enemy seen for 3 minutes, not in a fight, not dead | on (`secureOffer`) | Asked once a call, for 2 minutes: Area Secured, or Not Yet. Hidden when a fight starts, and not asked again for that call. |
| A call said in guild chat | the click that sends a call | **off** (`rallyChat`; a box in the draft) | One plain line, for guildmates without Dawnwatch. The update that follows a count says nothing in chat. |
| One click to send | | **off** (`rallyQuick`) | Send sends at the first click. |
| A camp from a cast | the player lights a campfire, or puts up a tent or a chair | on (`campAuto` = auto; `ask` opens the report as before; `off`) | Reported where the player stands; tier = the fire's grade, "ready" = fire, tent, chair. More casts at the same camp update it; a lesser fire does not lower it. Nothing at a guildmate's standing camp. |
| A camp from sitting | the campfire countdown appears on the player | on (`campSpot`) | A fire nobody reported (no standing camp within 40 yards) is reported, marked "found burning". The player's own camp is renewed every 5 minutes while they sit by it. Two who sat down at once: the one who lit it keeps the pin, else the earlier report; exactly one packs up. |
| Packing up | the owner has been further than 150 yards from a camp that reported itself for 3 minutes | on (`campLeave`) | Packed up, and said. A camp reported or changed by hand is the player's own to pack up. Inside an instance the clock stands still. |
| The farm list | the plan is short of something | on (`farmTracker`, `farmNotice`) | See "Crafting › Plan". |

The first time a camp reports itself the player is told so, with where to change it. `how` travels at the end of
the camp message (L lit, S sat by), so a 0.9.0 client reads the camp as before.

**What this tells the guild that 0.9.0 did not, without a click:** where the player is at the moment they light a
fire or sit down by one. The README, the page text and the Automatic page say so.

**What cannot be done here:** see a fire nobody with Dawnwatch has lit or sat by; know who hit the player; tell a
hostile player standing by from one attacking, except by whom they aim at.

## Ledgers: requests, events, polls, notices, bank requests

Five features are the same thing underneath: a guildmate writes a record, the guild sees it, others answer it,
its writer closes it. `Features\Ledger.lua` is that, once, with the rules a rally keeps:

- A record belongs to the name inside its id and is taken only from the sender of that name.
- An answer belongs to its sender. Where only some may answer (bank requests: officers), anyone else's is refused.
- Revisions only grow; older or equal ones are ignored; a closed record stays closed; one dated ahead is refused.
- An answer that arrives before its record waits for it, and the record is asked for.
- After a login a client asks once; writers repeat their open records and answerers their own answers.
- What is loaded from disk is checked, and what is not sound is dropped.
- **Limit**, as for rallies: a record reaches a latecomer only while its writer is online.

| Ledger | Record | Answers | Lives | Each guildmate may have open |
|---|---|---|---|---|
| Crafting requests | item, amount, recipe number, who brings materials, the crafter asked (or anyone), a note | "I'll make it" / dropped | 3 days | 5 |
| Events | kind, time, title, place, note | Going / Maybe / Not going, with a role | until 2 hours after its time | no limit set |
| Polls | question, 2 to 6 answers (the page offers 4) | one choice each, the writer too | 7 days | 2 |
| Officers' notices | title, text | none | 14 days | 3 |
| Bank requests | item, amount, item number, a note | officers: will get it / sent / no, with a word | 7 days | 5 |

## Officers

An officer is whoever stands at or above a rank position in the game's own roster: position 0 (the Guild Master)
and 1 by default. The Guild Master alone moves that line and decides whether everyone or only officers may start
polls; that setting is taken only from a sender the roster shows at position 0. Officers write the guild's
profile (motto, a few words, a link) and notices, and answer bank requests; each of those is taken only from a
sender the roster shows as an officer, and a notice or an answer stops counting the moment its writer no longer
is one. A sender the roster does not show at all is refused, and the roster is asked for again.

Everything officers write travels on the guild channel, so every guildmate's client can read it. Nothing private
belongs there, and the Officers page says so. An officers-only channel (for recruit notes and the like) would have
to go by whisper between officers; it is not built.

## Other addons

Asked for 2026-11-20: Dawnwatch should work together with KinFolk, OpenMap and TrueSpy, all three installed on
this computer. What each offers was read from its installed files (`docs\FINDINGS.md`). Dawnwatch needs none of
them (nor Attune, Bagnon or Auctionator, read since; tested without any, 0.18.2); `Features\Bridges.lua` uses each when it is there, checks everything it reads, and calls into another
addon only in a way that turns an error over there into "nothing found" here. Settings has a switch for each.

| Addon | What it offers | What Dawnwatch does |
|---|---|---|
| OpenMap v0.8.10 | A public interface, `OpenMapAPI` (major 1, version 4), MIT | Asks it where a place lies on its stitched world map (`WorldFromMap`, then `MapFromWorld` for the map underneath), so pins show over all of it and above its art (`ArtTopLevel`). Show on Map glides the map there (`ShowWorld`). One switch in OpenMap's menu (`RegisterMenuToggle`) bound to the setting "Show Dawnwatch's pins on the world map". Pins are placed again when its view or mode changes (its callbacks). |
| TrueSpy 1.5.7 | Nothing for other addons: no global table, no events (it only tells WeakAuras). Its saved data is a global, `TrueSpyDB` | **Reads, never writes**, `TrueSpyDB.realms[realm].kos[name]` and `.history[name]` (wins, losses). Enemies on the kill-on-sight list are marked on Watch, in the rally draft, and on the banner and chat line of a guildmate's call that names them. A button runs TrueSpy's own slash command to open its window. Nothing read from it is sent to the guild. |
| KinFolk 0.18.21 | Nothing for other addons. Its saved data is a global, `KinFolkDB` | **Reads, never writes**, `KinFolkDB.guilds["Guild@Realm"].crafters[key] = { name, professions = { [profession] = { skill, recipes = { names } } } }`. Artisans adds those crafters and recipes to its own, marked "via KinFolk": a recipe both know is one entry; one only KinFolk knows has no number and no materials. Coverage counts them. Nothing read from it is sent on Dawnwatch's channel. |

Reading another addon's saved data is brittle: its layout is that addon's own and can change in any version. Where
it is not as expected the bridge finds nothing, quietly, and `/dw diag` ("Other addons") says "found, nothing
readable". KinFolk's code and data are "all rights reserved"; nothing of either is copied, only read at run time
on the player's own computer.

**A lead from OpenMap's code**: the game restricts frame-level changes on the map during a fight (its
`Map\Compat.lua` waits for the fight's end to lift other addons' icons). Dawnwatch's pins are plain frames on that
canvas, and a call for backup is exactly when the map is opened in a fight. So a dozen pin frames are now made
ahead, outside a fight, at the level they need; in a fight a pin keeps the level it has, and levels are put right
when the fight ends. Whether the restriction exists on this client is unverified.

**For other addons' authors**: `DawnwatchAPI` (`Features\API.lua`, documented in `docs\dawnwatch-api.md`) gives
read access to backup calls, the loot history, officer rank and who runs Dawnwatch, opens a page, and tells of
changes through callbacks. It hands out copies and sends nothing.

## Loot history

Since 0.31.0 the guild hands out loot with Gargul and plans raids on Discord; Dawnwatch keeps who got what. Since
0.37.0 also without Gargul, from the game's loot lines (`Features\Drops.lua`, see 0.37.0 above): the character's own
loot and rolls (My Loot) and the guild's finds in dungeons and raids, shown with Gargul's awards (Guild Loot). What
follows is Gargul's part.

- **Where it comes from**: Gargul's own events for other addons (`Gargul.Events:register`, the names
  `GL.ITEM_AWARDED`, `GL.ITEM_AWARD_EDITED`, `GL.ITEM_UNAWARDED`; read in Gargul 8.1.5, nothing of it copied).
  Gargul fires the first on the loot master's computer and on every raider with Gargul who hears the award. An
  award gives a checksum, the item, the winner and awarder (whole names with the realm), the time, off spec and
  soft reserve; a disenchanted item is "awarded" to `||de||`.
- **Who writes it down**: the loot master's Dawnwatch, at once. When the loot master has Gargul but not
  Dawnwatch (not heard in two weeks), each raider with both waits 25 to 70 seconds and writes it down only if
  nobody has yet. A raid whose loot master is not in the guild's roster is not the guild's: nothing is kept.
  Settings › Automatic › Loot ("Record what Gargul hands out", `useGargul`) off: nothing is written down.
- **How it travels**: a sheet book (`Features\Sheets.lua`, kind `GA`, scope `H`), one sheet an hour (UTC) per
  writer, `A<yyyymmddhh>` then `b`, `c` when one is full (160 awards). A boss's awards wait 12 seconds after the
  last (45 at most) and go as one message. Merging is a union by award: a newer revision wins, a taken-out one wins
  a tie, so an old copy brings nothing back. Ninety days are kept; sheets lapse after that.
- **Edits and take-backs**: Gargul's edit (another winner, off spec) changes the record; its take-back marks it
  gone. Gargul's export window fires the take-back with no award: ignored. An officer can take a wrong one out.
- **What Gargul held before**: a minute and a half after login, the loot master's own Gargul history of the last
  ninety days (at most 400) is taken in, for raids the log does not already hold.
- **The page** (Guild Loot since 0.37.0): By run (a place, each within two hours of the one before) with the items,
  the winners in class colours, off spec, soft reserved, disenchanted; or By member or item with a search. The
  wishlist's "Found by the guild lately" reads it too, with the guild's finds.

Not built: anything that hands out loot (Gargul does); reserves and raid sign-ups (Discord);
points. Gargul's own award history on the user's computer was empty when this was built, so its real shapes
are known from its code only.

## Paths and promotions

0.32.0. A member's rank is the game's, read from its roster ; Dawnwatch never changes one by itself.

- **The paths** are an officers' sheet (`PR`, scope `P`, the one sheet `rules`): what each rank means
  (`rank:words`, at most 20) and the steps (`from:to:letters`, at most 12). Until officers write one, Crimson Dawn's
  standard paths stand (`Paths.DEFAULT`, from the guide the user ticked ; no guildmate's name in them). Ranks are
  matched by name, capitals aside ; a step whose ranks the game does not have, or that does not go up, is left out,
  and Paths Setup names them. Letters: `F` two weeks in the guild, `I` runs Dawnwatch, `H` helpful and `R` raid
  ready (an officer's word), `L` level 60, `P` PvP as the main interest. A step with no letters is the officers'
  choice alone, never marked ready.
- **Two weeks** count from this computer's first sight of the member online at their rank (`paths_seen` in the
  guild's saved data ; reset when the rank changes, forgotten three months after they leave), or from an earlier
  day an officer recognised, whichever is earlier. Each computer has its own first sight: an officer's word makes
  it the same everywhere. Since 0.34.0 also KinFolk's join (imported, `PK` below) and a join in the guild news,
  since 0.36.0 the first join in the guild's history (below), the earliest of all.
- **KinFolk's records** (0.34.0): sheets `kin1`..`kin8` (`PK`, scope `D`), written by an officer's import, one
  stamp `t` for all parts, `n` parts; each member `name:joined:how:rank:rankAt:welcomedAt:welcomedBy:ticks`
  (dates base 36; how `g` game's log, `t` typed, `s` KinFolk saw them come, `f` already there; ticks a capital and
  a date each: `T` trial, `E` first event, `V` two events, `R` first raid, `N` three raid nights, `G` raid regular,
  `P` profession 300, `B` three bank gifts, `C` a needed craft, `O` My goals). Readers take the newest stamp only.
  Since 0.36.0 a field `x` of its own: per member `name:inviter:changes`, each change `at` (base 36), `+` up or `-`
  down, the rank given and the officer, joined by `*` (the latest 3 that name an officer, `Paths.KIN_CHANGES`).
  Older versions read `m` as before and skip `x`.
- **The officers' word** is a sheet per member (`PF`, scope `F`), merged fact by fact, the newest winning:
  `H`/`R` 1 yes or 0 not yet, `I` 1 confirmed by hand, `F` a date. Written only by officers, taken only from one.
  It travels on the guild channel: every member's Dawnwatch can read it (said on the Promotions page).
- **Requests** are a ledger (`PN`, scope `J`): rank asked from, a word ; life 14 days, kept 30, one open each,
  only from a rank with a step out of it, five minutes after an officer's answer before another. Answers `PD`
  (verdict `P` promoted / `N` not this time, a word) count only from officers. The member's own Dawnwatch closes
  the request (`D`) when the roster shows them risen, whoever promoted them and however, and says so.
- **Promote**: allowed when the player is an officer, the game's `CanGuildPromote` does not say no, the target rank
  is below the player's own and above the member's, and the step is met. The window's button is the game's
  secure button running `/gpromote First Last` (one rank). Promoted is said only when the roster shows the rank ;
  after 20 s without it the attempt is "unconfirmed" and the button stays off while the roster is watched two
  more minutes. A step of two ranks (Crimson Guard to Dawn Rider) is two clicks through the rank between, allowed
  because the step was met when it began.

## Guild history

0.36.0, `Features\History.lua`, for the officers' Promotions record and Guild History page. Kept per guild on each
computer (`Store.GuildPart("history")`), by whole name; nothing of it is sent to the guild.

- **From the game's guild log** (`Compat.GuildLog`): joins, invitations (who invited), rank changes (the rank given,
  up or down, who made it) and departures (left, or removed and by whom). The log gives the time elapsed to the hour,
  in years, months, days and hours: the time kept is now less that, less half an hour; the same event read again
  within 2 days (`History.SAME`) plus 3 days a month and 6 a year of the log's own vagueness is one. Read at login, on
  `GUILD_EVENT_LOG_UPDATE`, and when Read the Guild Log is clicked.
- **From KinFolk** on this computer (`Bridges.KinFolkHistory`, read only): every member record, former members too,
  read once after the first roster. Its invitation is taken as a minute before the join. A change nobody is named for
  among `History.RESHUFFLE` (8) or more within ten minutes (counted with the ten minutes either side) is the ranks
  reordered and left out. The same event from the log and KinFolk is one; the second only fills in who made it.
- **From an officer's import** (`Paths.KinOf`): the inviter and the latest rank changes, added when a record is read,
  not kept here.
- **What members did** (`d`): calls made (`call`) and ridden to (`ride`), crafts made for others (`craft`, once the
  asker marks the request done), events put up (`host`) and signed up for (`event`), board posts (`post`); each
  thing once by its id, at most 60 per member, kept 120 days. Seen only while this computer is online.
- **Limits**: per member 4 joins, 4 invitations, 12 rank changes, 4 departures. After the first roster read: things
  done older than 120 days go, a former member 400 days after the last thing known of them, and at most 2000 members.
- **Asked of it**: `History.Of(name)` (joined, first joined, invited by and when, ranks newest first, left, came back,
  where known from), `FirstJoined`, `Events()` (all, newest first, built once per change), `Invited(name)`,
  `Recruiters(since)`, `Together(name, change)` (others given the same by the same officer within ten minutes),
  `Deeds(name, days)` and `DeedWords(name, days)`. `HISTORY_CHANGED` when anything is added.

## Guild Info

0.32.0, Officers › Guild Info (`/dw guildinfo`, `/dw motd`), seen by officers and by any rank the game lets set the
message of the day or the guild information (`CanEditMOTD`, `CanEditGuildInfo`).

- **The message of the day**: typed (128 letters, cleaned of `|` and line breaks so the macro is one command), set by
  the game's button running `/gmotd text`. It is called done when `GUILD_MOTD` brings the same text ; after ten
  seconds without it a chat line says to look in the game's guild window.
- **The guild information**: `GetGuildInfoText` shown ; a draft box (500 letters counted), Copy (selects it for
  Ctrl+C), and Open the Game's Guild Window: until 0.40.1 `ToggleGuildFrame` called by Dawnwatch, so the window ran
  as Dawnwatch's and its own Invite Members could then be refused; since 0.40.2 the game's guild micro button,
  pressed by a secure "click" button laid over it (`GameButton.Overlay`; in a fight a chat line says Shift+J).
  Neither an addon nor a slash command may change it here.
- **The game's guild news**: `GetNumGuildNews`, `C_GuildInfo.GetGuildNewsInfo` (headers left out ; the game's
  `GUILD_NEWS_FORMAT<kind>` sentence where it has one ; an item's link kept for its name), `QueryGuildNews`,
  `GUILD_NEWS_UPDATE`. Pin / Unpin is the game's `GuildNewsSetSticky(index, 1/0)`, offered only where
  `CanEditMOTD` says yes, as in the game's own news menu.

## My Gear (0.41.0)

The user, 2026-12-19: "instead of 'bis and pre-bis' being the first thing that comes up, i want current gear to be
the first thing that comes up, and then i want there to be a potential/easy upgrades section, that is dynamic and
based on the players level/talents/situation". Character opens on **My Gear** (`/dw mygear`); the Gear Guide and the
guild's Gear page follow it.

- **Left:** what the player wears, slot by slot, each scored for the spec at the level: 100 is the best item the
  data holds that the character may wear now in that slot. A red `!` marks a weak spot (an empty slot an easy
  upgrade fills, or from level 15 an item more than 6 item levels below the level; from level 50 a missing
  enchant is marked too); a gold
  `+` marks a slot with an easy upgrade. A click on a slot shows it alone with all of its upgrades.
- **Right:** the easy upgrades by where to get them, easiest first: **Already yours** (bags, and the bank as last
  seen), **Your quest log** (choices and rewards of the quests in it), **Dungeons near your level** (bosses' drops
  of required level up to ten below; inside a dungeon its own drops come first; trash drops are left out),
  **A guildmate crafts it** (only with a guildmate whose recipe list has it), **Cheap on the auction house**
  (bind on equip, green or blue, a price Auctionator saw at or under level² × 50 copper, a gain of 20 (10 from
  level 40), one per slot, at most 3/5/8 by level). World drops are never offered.
- The spec: the one chosen, else the talents', else the class's usual levelling spec (Arms, Retribution, Beast
  Mastery, Combat, Shadow, Enhancement, Frost, Affliction, Feral). Weights are the Gear Guide's level-60 ones with
  stamina, armour and (for casters) spirit and intellect raised for levelling.
- Proficiencies: mail for hunters and shamans and plate for warriors and paladins from level 40; Dual Wield for
  rogues from 10, warriors and hunters from 20. "Next 2 levels too" (on as installed) adds items marked "at N".
- Data: `addons\Dawnwatch_Data\Levelling.lua`, written by `tools\dawnwatch_levelling.py` from the Gear Guide's
  sources (AtlasLoot, the game's item tables of build 71427): 4457 items of quality 2 to 4 up to level 60, about
  330 KB in the load-on-demand data addon. Quest rewards come only from the player's own quest log: a quest
  reward that binds on pickup has no source in AtlasLoot, so it is not in the data.
- The draft's paper doll and 3D model were left out: with the upgrades beside it the page has not the room. The
  Gear page shows the player in 3D; Ctrl-click (or the menu's Try It On) puts an item on in the game's dressing room.

## Who loot was traded to (after 0.48.1, no version set yet)

The user, 2026-12-29: "dawnwatch should also track master looted loot, and who it was traded to". A new file
(`Features\Trades.lua`): the game must be started again.

- What the loot master hands out from the loot window was tracked already ("receives loot" under Master Looter: "from the
  loot master"). New: what someone takes themselves and trades on.
- **Where it comes from**: the game's trade window. `TRADE_SHOW` and `UnitName("NPC")` give the partner,
  `GetTradePlayerItemLink` / `GetTradeTargetItemLink` slots 1 to 6 what is in it, read when a side accepts
  (`TRADE_ACCEPT_UPDATE`), and `UI_INFO_MESSAGE` with `ERR_TRADE_COMPLETE` that it is done. The same calls as the game's
  own TradeFrame.lua; **the order of the last events is not known from the game**, so both orders are allowed for.
- **Only loot**: given, when the character got it in a dungeon or a raid in the last seven days; received, when the other
  was seen getting it or the guild's finds say so.
- **Who writes it down**: the giver's Dawnwatch; the receiver's when the giver is a guildmate without Dawnwatch. A trade
  between two without Dawnwatch cannot be seen by anyone else. Rare and better, under "My rare finds".
- **Guild Loot**: the member shown is who has it now; "traded by Song, then Brann, from the loot master". The search finds
  the givers too. Gargul's award, the find and the trade of one item are one row. An officer's Take Out of the Record takes
  the trades with it. **My Loot**: "master loot; traded to Brann Oakheart", and "traded by Song Sky" for the receiver.
- **How it travels**: a sheet book of its own (`GT`, scope `Q`). 0.48.x refuses a `GD` sheet with anything new in it, but
  ignores a kind it does not know.

## The Raid Planner closing by itself (after 0.48.1, no version set yet)

The user, 2026-12-30: "raid planner keeps auto closing on me".

- It closed on `OFFICERS_CHANGED`, which `Features\Officers.lua` fires after every read of the roster; opening the planner
  asks for a read itself. It now closes on that signal only when the roster shows the player below the officers.
- It still closes when a fight starts and when the player's guild changes. Plans are kept either way.

## A promotion told again and again (0.48.1)

The user, 2026-12-27: "after promoting, the message that checks to see if the person was promoted, keeps repeating".

- `Settle` (`Features\Paths.lua`) runs at every read of the roster and told a promotion each time it saw the new rank. It
  now stops once the promotion is told.
- The same kept state held the Promote window shut for that member's next step until a `/reload`: it said "promoted" for the
  step before. It says so now only while the member holds the rank the window is for.

## Kill on sight for a whole guild (0.48.0)

The user, 2026-12-26: "we need ability to add KOS to a whole guild".

- Any player may mark a guild, as with players: 10 at most, kept in `DawnwatchDB.kosGuilds`, told to the guild in a ledger
  of its own (`kosguild`, message KG, 90 days). An older Dawnwatch ignores that message; in the players' ledger it would
  have taken the guild for a player.
- `Spy.IsKos` gives a mark on the name first, then one on the guild; `whose` is "you" only for the name itself, because the
  buttons that take a name off go by it. The guild is the fourth value.
- The enemy's guild comes from `GetGuildInfo(unit)` while they are in sight, and may come after the name
  (PLAYER_GUILD_UPDATE), so someone announced as a stranger is announced again once. **Not known: whether this client
  tells the guild of an enemy at all.** `/dw diag` says "guild known of N of M enemies". A sighting (W) carries it too.
- Kills score as for a marked player: 3 on a guildmate's mark, 1 on the player's own.
- The enemy right-click menu is `MENU_UNIT_ENEMY_PLAYER` (Blizzard_UnitPopupShared).

## Two boards, achievements by member, one Sharing page (0.48.0)

Three of the layout notes in `docs\dawnwatch-layouts\sections.html`, offered after 0.47.0.

- **Kill on Sight** and **Patrol Points** are two pages of Hiscores; they were one behind "Rank by". Kill on Sight is
  first, and `/dw leaderboard` opens it (the user wanted that board to come up first). `/dw points` opens the other.
- **Achievements** opens on the members with the most, alts counted with their main and an achievement counted once a
  player (`Achievements.Board`). Show: Achievements has the old list.
- **Settings, Sharing** (`/dw sharing`): every switch for what goes to the guild. General and Automatic lost theirs; the
  ones on Speedruns, Attunements, Nearby, My Profile and Enemy Watch stay there too. Nothing's default changed.

## One list down the side (0.47.0)

The user, 2026-12-25: "there's a lot of tabs inside of the tabs ... right now its hard to find a lot of stuff and i have a
hard time figuring it out myself or even explaining it to others", with a section for guild-wide hiscores. Three layouts
were shown (`docs\dawnwatch-layouts\sections.html`, pictures in `previews.html`); the user chose C.

- A section opens in the sidebar with its pages under it; opening another closes it. The tab row is gone, and pages are
  30 pixels taller. The groups You, Guild and Leading, and folding Leading, are gone too.
- New: Hiscores. Chat, Board and Bank are no longer sections of their own. The enemy watch's switches are under Settings.
- Renamed: Gear is Guild Gear, Guild Leaderboard is KOS & Points, the page Officers is Notices & Profile. Every /dw word
  works as before, and Find knows the old names. New words: `/dw hiscores`, `/dw war`.
- The sidebar is 12 pixels wider, and so is the window.
- Not done, suggested on the same page: layout changes within pages (Patrols' own buttons, one Sharing page, and others).

## Avoid list, KOS list, and the boards (0.46.0)

The user, 2026-12-25: the speedrun board does not work; the kill-on-sight board should come up first, and be checked; is
there a place to see every kill-on-sight mark of the guild; and a guild-wide avoid list for officers, for characters and
guilds of the same faction, with the sound and warning SKTools has.

- **Avoid list** (War > Avoid List since 0.47.0, `/dw avoid`; `Features\Avoid.lua`, `UI\AvoidTab.lua`, `UI\AvoidWarning.lua`):
  officers write, every guildmate reads and is warned. SKTools was read for what it does; no code or wording was taken.
  Warned once per person while they stay in the group: window, chat line, sound (its own kind, the raid warning as
  installed). Not in battlegrounds; in a fight the group is looked at when it ends. An invitation from a listed player
  warns at once, its window lower than the game's own. Tooltips say it too. Officers get two entries in the game's
  right-click menus, which open the page with the name filled in: nothing is added without Add to List.
- **Limits**: a member's guild is known only while they are in sight, so a listed guild may be noticed late, and an
  invitation from afar only by the player's name. The list and its reasons can be read by the whole guild.
- **KOS List** (War > KOS List since 0.47.0, `/dw kos`): the marks were kept but shown nowhere. One line per enemy with everyone who
  marked them. Each guildmate shares their newest 25; a mark lasts 30 days.
- **Kill-on-sight board**: first in Rank by. Two gaps closed: a record is told again beside every hello (before, a
  guildmate offline at the kill and logged in while the killer was away never heard of it), and a fallen target is
  looked for every 0.3 s in a fight instead of every second.
- **Speedruns**: the user's saved data had their own time and nobody else's: sharing is off until ticked, as decided in
  0.43.0 and unchanged. The board also showed only the character being played: now every character of the account that
  logged in since this version. New first board, Everyone, so a character that missed 10, 20 ... shows as well.

## Consumables, and the uniforms in 3D (0.45.0)

The user, 2026-12-24: "there's a problem with the uniform 3d preview. it's not working. We should also add a section for
bis consumables for class, each consumable slot, and when clicked it should show the next best consumable for that slot
for their class/spec/race combo".

- **Uniforms**: the page never had a model, only links to dressing rooms on the web. Now each uniform is tried on the
  player's own character (`GearModel`'s `Wear`, as in the Gear Guide) with the Guild Tabard; the links stay. The Dawn
  Rider's mask is Defias Enforcer's Mask, the same model as the rogue-only Red Defias Mask.
- **Late items** (`UI\GearModel.lua`, so the Gear and Gear Guide models too): `TryOn` answers `DataPending` for an item the
  client has not loaded. The model is dressed again once a second, ten times at most, until every piece is there.
- **Character > Consumables** (`/dw consumables`), `Features\Consumables.lua` and `UI\ConsumablesTab.lua`: left, every kind
  with its best; right, the kind clicked, best first. Class, spec and race are the Gear Guide's choices. Nothing is
  shared with the guild.
- **The data** (`Dawnwatch_Data\Consumables.lua`, written by `tools\dawnwatch_consumables.py`, `--check` says whether it is
  up to date): effects from the game's tables, weighed with the Gear Guide's spec weights and racials. An elixir kind
  counts its own stat; crit counts on one elixir only, as two do not add up. Kinds without a number (poisons, runes,
  potions of health and mana, bombs) are in a written order. Method.gg's picks are marks, and break ties only.
- **Race** seldom changes an order: only racials that change a stat's worth or the hit needed count (Human, Gnome,
  Tauren, Dwarf).
- **Not certain**: that flasks and elixirs stack this way is players' knowledge, not a statement of Blizzard's; three
  cooked foods are in the game's files but not confirmed in the game, and are listed last.

## Kill-on-sight board (0.44.0)

The user, 2026-12-23: "I want a scoreboard of people who kill kos marks, this can probably be abused, but maybe we can
make the points worth less for people who mark their own kos". **Rally > Guild Leaderboard, Rank by: Kill on sight**
(`/dw kosboard`), `Features\KosBoard.lua` and `UI\KosBoardTab.lua`.

- A kill is Dawnwatch's usual win (`SPY_WIN`: a hostile player the player attacked lies dead as their target) against
  someone on a kill-on-sight list: the player's own, TrueSpy's on their computer, or a guildmate's shared entry (`KS`).
  Every guildmate whose Dawnwatch saw the win scores: the combat log is closed, so the killing blow is unknown.
- Points: `Config.KOS_POINTS` (3) on a guildmate's mark; `Config.KOS_POINTS_OWN` (1) when the only marks are the
  killer's own or an alt's (same WoW account, or a main claimed on My Profile or by the alt link). Marked by an alt
  and by someone else: the other's mark stands.
- The same enemy scores for the player once in `Config.KOS_SCORE_GAP` (an hour), all of an account's characters
  together (`guilds[guild].kosscore`), so a willing victim is no farm. The kill is still a win on the Watch list.
- Shared: one ledger record per player (`KB`, scope `A`, never expires): kills, own-mark kills, the last kill (whom,
  whose mark, when). Points are worked out from the counts by every copy. A record is taken only from its writer;
  one with more own kills than kills, or a kill dated ahead, is refused. The board leaves out who left the guild
  and adds alts to their main's line; two records of one owner (saved data lost) count the bigger.
- Chat: the player's own kill with its points; a guildmate's kill heard within two minutes of it (switch
  `kosBoardChat`, on: "Say guildmates' kills in chat" on the board). Older ones arrive quietly.
- Not done: officers striking a cheat's count, seasons, a mark needing to be some minutes old. A count is each
  player's own Dawnwatch's word, like every shared figure here.
- Why a view and not a page: Rally's nine tabs only just fit the window's first width; a tenth ran past its edge.

## Add Member off (0.43.1)

The user, 2026-12-22: "lets disabel add member button and invite buttons sicne they are broken, and then maybe state
that you must do /ginvite 'name'". `Config.CLICK_INVITE = false`: the hub's Add Member button, the Invites page's Add
Member and Invite Them, a recruit's Invite and the Prospects menu's Invite to the Guild are gone; each place says to
type `/ginvite Name` (`InviteDialog.HowTo`), and `InviteDialog.Open` (also `/dw invite`) prints that line instead of
opening the window. A `/ginvite` the player types still counts when the game answers "You have invited ...": the
request for that name is answered and a recruit's record says Invited. The window's code (0.40.2's secure press of the
game's Invite Members) stays: its scenarios run with the switch on. Why it failed in the game is not known: the saved
file held no `gamePresses` on 2026-12-22, so the secure overlay never took a click. Members whose rank cannot invite
can no longer send an invite request from Dawnwatch (the Ask button was in the window).

## Alts linked by Dawnwatch (0.42.0)

The user, 2026-12-19: "automatic alt tracking/linking (if they have dawnwatch and it is detected that they are an alt
in the same guild)". DawnwatchDB is one file for every character of a WoW account: each character writes itself into
`DawnwatchDB.characters` (name, guild, class, level, when; forgotten after 180 days). When another of the account's
characters is in the same guild, a window asks once a session (never in a fight): **Link** (the main chosen;
suggested: the most time played, else the highest level), **Not Now**, **Never**. `/dw alts` and My Profile's
**Your Characters** open it any time; once linked it offers **Unlink**.

- A link is the same claim a player types on My Profile: each alt says "I am an alt of ..." of itself, on its own
  next login, and the guild hears it with that alt's profile while "Share my profile" is on. No account is named or
  sent, and nobody's Dawnwatch says it of another character.
- A claim typed by hand that differs from the link is not overwritten: the window asks which stands. Unlinking takes
  back only the claims the link set.
- The family's choices live per guild in the account's file (`guilds[guild].family`); the claim the link set, per
  character (`DawnwatchCharDB.alts.auto`).
- The account's own characters are never recruiting prospects.
- Only alts on the same WoW account are found: others are still claimed by hand.

## Levelling speedruns (0.43.0)

The user, 2026-12-19: "speedrunning leaderboards based on user's /played". **Members > Speedruns**
(`/dw speedruns`): fastest to 60 and to each ten levels, and **Levelling now** (time played per level since first
seen, below 60, heard from in two weeks); by class; all time or the officers' season.

- Dawnwatch asks the game for the time played (RequestTimePlayed) 8 seconds after login and 2 seconds after each
  level up. The answer's total less its time at this level is the time played when the level was reached: exact,
  read at that level. Levels reached before Dawnwatch watched have no time: a character is on the boards from the
  first level it was seen at ("seen from level N"), never with a guess.
- The game's "Total time played" line stays out of the chat for Dawnwatch's own questions only: the chat windows
  stop listening for that one answer (their TIME_PLAYED_MSG) and listen again right after it, or after 10 seconds
  without one. A /played the player types shows as always.
- Shared only with **Share my levelling times** (on the page; off as installed), beside the hello (`TP`). The
  player's own line shows on the boards either way, marked "only you see this" while not shared.
- Seasons: an officer starts one (Start a Season) and ends it; its boards hold only characters Dawnwatch first saw
  at level 1 or 2 within it. Times are each player's own Dawnwatch's word, like every other shared stat; times
  beyond the total played are refused.

## Wire protocol, version 1

Prefix `Dawnwatch`, guild channel only. `version ^ kind ^ field ^ field ...`, at most 255 bytes. Text has
`% ^ | , ; : = * + ~` and control codes written as `%XX`, and is stripped of pipes and cut to its limit on
arrival. Missing fields at the end take defaults; extra fields at the end are ignored, so a field added at the
end of a kind is read by older clients as before. A kind a client does not know is dropped whole.

| Kind | From | Fields |
|---|---|---|
| `H` hello | anyone | version, nonce, want-answer, role, pve, pvp, rp, professions (`line:skill:count:fingerprint`, base 36), main (added in 0.7.0), Inquisitor service, PvP as the main interest (0.32.0), packed for a release (0.40.1) |
| `Q` sync | anyone | scope letters, optional id. `R` rallies, `B` board, `C` camps, `T` crafting requests, `E` events, `V` polls, `N` notices, `O` officers' settings and profile, `K` bank requests |
| `P` reach check | anyone | `q` or `a`, token |
| `R` rally | its caller | id, revision, status `O`/`S`, created, lifetime, map, x, y (0..10000), dead, count, level, class, enemy, place, note |
| `A` response | the responder | rally id, revision, riding 1/0, rough time to the call in seconds (0.32.0, optional) |
| `K` receipt | a receiver | rally id |
| `L` location | the sharer | map (0 = stop), x, y |
| `AQ` / `AR` / `AN` | requester / crafter / crafter | recipe request; recipe list in parts with a fingerprint; a few new recipes |
| `B` board post | its author | id, revision, status `O`/`C`, kind `N`/`C`/`G`, created, title, body |
| `C` camp | its owner | id, revision, status `O`/`P`, map, x, y, tier, ready, building, how `L` lit / `S` sat by / `-` (added in 0.10.0) |
| `CR` / `CT` | asker / a crafter | crafting request (id, revision, status `O`/`D`/`X`, created, item, amount, recipe, materials, target, note); take 1/0 |
| `EV` / `ES` | poster / anyone | event (…, type `E`/`G`, when, title, place, note); going `Y`/`M`/`N`, role |
| `PO` / `PV` | asker / anyone | poll (…, question, answers joined by `;`); choice 1..6 |
| `NO` | an officer | notice (id, revision, status `O`/`C`, created, title, body) |
| `GO` | the Guild Master | revision, officer rank position 0..9, polls by `A` anyone / `O` officers |
| `GP` | an officer | revision, motto, about, link |
| `BW` / `BA` | asker / an officer | bank request (…, status `O`/`D`/`X`, item, amount, item number, note); verdict `A`/`S`/`N`, a word |
| `IR` / `IA` | a member whose rank cannot invite / anyone | invite request (…, status `O`/`D`/`X`, who, a word); verdict `I` sent / `N` no (officers), a word |
| `BS` | whoever read the bank | tab 1..8, revision, part, total, tab name, `item:count` pairs in base 36 |
| `BQ` | anyone, once after login, when looking at the Bank pages, and on hearing a guildmate hold newer tabs (0.24.1) | the revision held for each of the 8 tabs |
| `GA` | the loot master's (or a raider's) Dawnwatch | the loot history, a sheet book (0.31.0): `b=` base time, `z=` raid names, `a=` awards `key:item:to:at:flags:revision:raid` (base 36) |
| `GD` | the finder's (or a witness's) Dawnwatch | the guild's finds in dungeons and raids, a sheet book (0.37.0): `b=` base time, `z=` places, `y=` bosses, `a=` finds `key:item:to:at:how:roll:place:boss:flags:revision` (base 36) |
| `GT` | the giver's (or the receiver's) Dawnwatch | looted items traded on, a sheet book (after 0.48.1): `b=` base time, `a=` trades `key:item:from:to:at:flags:revision` (base 36) |
| `PR` | an officer | the guild's paths, a sheet book (0.32.0), the sheet `rules`: `m=` meanings `rank:words`, `s=` steps `from:to:letters` |
| `PF` | an officer | the officers' word on one member (0.32.0): `w=` the member, `f=` facts `letter:value:by:at` (base 36) |
| `PK` | an officer | KinFolk's records imported (0.34.0), a sheet `kin1`..`kin8`: `t=` the import's stamp, `n=` its parts, `m=` members, `x=` inviters and rank changes (0.36.0; see Paths and promotions) |
| `PN` / `PD` | a member / an officer | promotion request (…, status `O`/`D`/`X`, rank asked from, a word) ; verdict `P` promoted / `N` not this time, a word |
| `TP` | anyone with "Share my levelling times" (0.43.0), beside the hello | level, time played in seconds, the time played when it reached each of 10, 20 ... 60 and the first level Dawnwatch saw (`level:seconds`, joined by `,`), the moment it was first seen at level 1 or 2 |
| `SN` | an officer (0.43.0) | the levelling season: revision, name, from, to (0 while it runs); repeated by officers to a newcomer's `Q` with `O` |
| `KB` | anyone who killed someone on a kill-on-sight list (0.44.0), a ledger record (scope `A`), its writer's own | kills, own-mark kills, the last kill's enemy, whose mark (empty: the killer's own), when |

An id is `owner:time36:count36`, for example `Song Sky:t2k9xa:3`.

## The pages, and their limits

The window has a sidebar of sections in three groups (You, Guild, Leading; 0.28.0); a section with several pages
shows them as tabs above the page. Find, on the band, reaches any page by its name or what it holds. A number
beside a section or a tab counts what waits for the player there. A page may be for some players only (Officers).

- **Home**: the message of the day (or the guild's motto), the guild's words about itself and its link in a box to
  copy from (the game lets no addon copy for the player or open a web page), open calls and camps, officers'
  notices and board posts, who is online, and "Who makes..." which searches Artisans.
- **Rally › Calls** (Muster before 0.28.0): every call, who rides, how long ago.
- **Rally › Watch**: hostile players seen through target, focus, mouseover or nameplate, with class, level, when,
  and where the player stood. Kept on the character, never sent. "First blow" says *you* only when the player's
  own attack came before any damage; *they* only when the player was hurt first, exactly one hostile player was
  seen, and that player was aiming at the player; otherwise *unknown*.
- **Members › Roster**: the game's roster in six sortable columns, filters (text, class, online, has Dawnwatch),
  alts grouped under their main, and a card for the selected member: rank, where they are or how long away, what
  they shared, main or alts, professions, public note, officer note when the game allows it, the player's own
  private note (saved per guild, never sent), and Whisper, Invite, Their Recipes.
  **Mains and alts** are each character's own word about itself ("I am an alt of ..."), sent with the profile and
  only when the profile is shared. Nobody can say it of another. It counts while the named main is in the roster;
  a chain ends at its top; claims that run in a ring count for nothing. The main does not confirm it.
- **Members › News**: joins, leaves, removals, rank changes and level-ups, newest first, with a Congratulate button
  for a level-up (one line of guild chat, from the player's click, once). Level-ups are seen only as the roster
  changes while the player is online. A roster that arrives half loaded is not taken for a mass departure.
- **Members › Nearby**: locations are opt-in, sent only while alive and outdoors (every 20 s moving, every 60 s
  standing), kept two minutes, shown only on the same zone map.
- **Character › My Profile**: role, interests, main; a summary of exactly what guildmates are told.
- **Chat**: guild chat with time, sender in class colour, wrapped text, scrolling back, and a box to say a line
  (see "Saying a guild-chat line" above). Links in lines are shown, not clickable. No officer chat. History is
  what this computer heard: there is none on the server.
- **Crafting › Artisans**: the hello carries a fingerprint per profession; lists travel only when someone opens
  Artisans or Coverage or presses Refresh, one request at a time; a crafter answers the same profession at most
  every 3 minutes, on the guild channel so one answer serves everyone online. A list of 120 recipes is about 40
  messages. A few newly learned recipes go out as one small message. Hand-written recipes are supported. Each
  crafter has Whisper and Request; Ask Anyone asks every crafter of the recipe.
- **Crafting › Plan**: recipes to make and how many, from the search box or from Add to Plan on Artisans (any
  recipe whose materials are known here, the player's own or a guildmate's, or since 0.30.0 from `Data\Recipes.lua`
  with Show unlearned). The right side adds up what they
  take: have (bags and bank, as the game counts them), still to get, what the guild bank held at its last reading
  (shown beside, never counted in; Ask Bank posts a bank request for the shortfall, once), and where the
  material turned up before. A material one of the player's **own** recipes makes, and that they are short of,
  is broken down into what it takes, six levels deep at most, by how many one making gives; never into
  something it is itself made into further up (essences). A guildmate's list does not say what a recipe makes,
  so only the player's own recipes break down. Materials can be added by hand (a name among known materials or
  the bank's stock, or the item shift-clicked into the box). The **farm list** on screen shows what is still to
  get and follows `BAG_UPDATE_DELAYED`; a material complete, and everything complete, is said once. "Found
  before in" counts what the bags gained out in the world, by zone, with none of the vendor, mail, bank, trade,
  auction, guild bank or profession windows open. Kept on the character; sent to nobody. Say in Guild Chat says
  the shortfall in one line at the player's click.
  **Limits:** no list of where things drop (there is no such data in the client for an addon; the memory is the
  player's own). It does not buy, craft or move anything.
- **Crafting › Crafting Requests**: see the ledger table. A crafter who can make it, or was asked by name, is told in chat.
- **Crafting › Coverage**: the guild's professions with crafters and best skill; recipes exactly one crafter
  makes; recipes the player's own books list as not learned and no known crafter has; open requests no known
  crafter can fill. The "nobody yet" list is the player's own view, from their own professions only, and is not sent.
- **Bank › Stock**: per tab the newest reading heard, with who read it and when; search; ask for an item from the
  list. A reading is one guildmate's word (any guildmate may send one) and decides nothing. A client asks the
  guild for fresher stock only when its player looks, at most every 2 minutes; one holder answers per tab.
  Money and the bank's log are not read. Nothing is ever taken out or moved by Dawnwatch.
- **Bank › Bank Requests**: see the ledger table. Officers are told in chat of a new request; the asker of each answer.
- **Raids & Events › Events**: guild events with sign-up (group runs went in 0.31.0); the game's own guild calendar is listed read-only when the
  client gives it. Times are shown in each player's own time zone.
- **Raids & Events › Loot History**: see "Loot history".
- **Board › Board**: a post belongs to its author; officers' notices stand first. No moderation: anyone can hide
  a post on their own screen; nobody can change another's. Posts last a week.
- **Board › Polls**: see the ledger table and "Officers".
- **Rally › Camps**: one camp per guildmate, gone 30 minutes after its last update. Camps report themselves (see "What
  Dawnwatch does by itself") or are reported by hand (`/dw camp`). Tiers (`Config.CAMP_TIERS`; only the number
  travels): Campfire, Journeyman Campfire, Expert Campfire, and War Camp for one the guild builds up. A 0.9.0
  client shows tiers 2 and 3 under its own older names. Say in Guild Chat says one line about the selected camp.
- **Officers**: officers only. See "Officers".
- **Settings**: every switch, among them the minimap button and the chat lines for requests, events, polls and
  bank requests. **Settings › Automatic**: the switches of everything done without being asked.

The minimap button is a plain frame on the minimap's rim: click opens the hub, right click the rally draft, drag
moves it round. `/dw` and the game's addon list work without it.

Not built yet, in the order planned: an
officers-only channel and what needs it (recruit notes, tasks); moderation of the board by officers; the bank's
money and log; the Discord relay (out of scope by the brief).

## Tests

```powershell
tools\.venv\Scripts\python.exe -I tests\dawnwatch\run.py --quiet     # 190 scenarios, 3807 checks
tools\.venv\Scripts\python.exe -I tests\dawnwatch\breaks.py          # 969 deliberate breaks; each must be caught
.\wf.ps1 check Dawnwatch                                              # TOC, files, Lua 5.1 syntax
tools\.venv\Scripts\python.exe -I tests\dawnwatch\preview.py         # pictures of every page: docs\dawnwatch-preview\*.png
```

`preview.py` draws the addon's real frames as the mock client holds them (anchors, sizes, colours, text), for a
made-up guild (`tests\dawnwatch\preview*.lua`). It is for seeing a layout before the game is started: overlaps,
text cut off for lack of room (marked in orange), crowding. The font is a stand-in for the game's.

Each simulated guildmate runs the whole addon with globals, saved data and frames of their own; the guild
channel between them can drop, repeat and forge messages. The mock refuses any widget method or event this
build's documentation does not list, and any use of a hidden value. `mock_*.lua` add what a feature needs of the
client (the roster's ranks and notes, guild chat, the guild log, the bank's vault, the minimap, the group with
its loot and rolls, the campfire's countdown, the bags). It is a
simulation: it shows what the addon does with the mock's answers, not what the game answers.

## In-game acceptance

Two characters in Crimson Dawn, each with Dawnwatch, on two computers: **Caller** and **Responder**. For steps
35 to 47 one of them should be an officer (the Guild Master or the rank below) and the other a plain member.
Run `/reload` first on both. Errors are in `/bugsack`.

| # | Do | Expect |
|---|---|---|
| 1 | Both: `/dw` | The hub opens: crimson and gold, crest at the left, sections down the left side with Home selected. A sun crest sits on the minimap's rim. No green squares, no error naming Dawnwatch. |
| 2 | Both: `/dw diag` | "Message prefix: registered". "Client: 1.60.1 build 70959, interface 16001". "Your position" with zone and coordinates. Twelve seconds later "Reach check: answered by" the other character. Note the lines "Game waypoint on this map", "Distance in yards", "Profession book", "Guild rank", "Guild chat", "Guild news", "Guild bank". |
| 3 | Responder alone: `/dw test` | Banner, chat line, no guild traffic. Show on Map opens the map with a sun pin a little north-east of you. |
| 4 | Caller: `/dw rally`, click Send to Guild once | Draft shows your zone and coordinates. After one click nothing is sent; the button reads "Confirm: Call the Guild". |
| 5 | Caller: click the button again | Chat: "Your call is out". Muster opens with the call OPEN. Within seconds "Reached the guild: 1 guildmates confirmed it". |
| 6 | Responder (in another zone) | Banner and warning sound: Caller's name, zone, coordinates. Chat line with links. |
| 7 | Responder: Show on Map | The map opens on the Caller's zone with Dawnwatch's sun pin at the coordinates. If step 2 said waypoints are taken: the game's own pin is there too. **Look at both.** |
| 8 | Responder: Ride to Aid | Caller's chat: "<Responder> rides to your aid." Caller's Muster lists the name. Responder's button reads Stand Down. |
| 9 | Responder: Stand Down | Caller's chat: "<Responder> stands down." |
| 10 | Responder: open `/dw muster`, select the call | No Area Secured button for someone else's call. |
| 11 | Caller: Area Secured | Both boards show SECURED. Responder's chat: "<Caller> marked the area secured." The pin is gone. |
| 12 | Caller: get into a fight, `/dw rally`, send | The hub and draft open and work in combat. Either the call goes out at once, or the draft says the game is holding messages and it goes out when the fight ends. **Write down which.** |
| 13 | Responder in a fight: click Show on Map on a banner | No "interface action failed". Chat says to press M and offers a yellow map-pin link; clicking the link opens the map. |
| 14 | Caller: `/dw settings`, set "After a death, ask me" to "Every open-world death", then die in the open world (as installed nothing asks: check that once too) | A small offer appears: "You fell at ...". Release, then click Rally for Backup: the draft still shows the place of the death. Send with no attacker: the Responder's banner says "has fallen", "Enemy unknown", at the death's coordinates. |
| 15 | Caller: target a hostile player, then `/dw rally` | The enemy is offered as a button with class and level. If the name is hidden by the game, no button appears and the call still sends. |
| 16 | Either: `/reload` during an open call | The call is still on the board, with riders. The Caller can still secure it. |
| 17 | A third guildmate logs in during an open call | Within about 20 seconds their board shows the call and its riders, with a quiet chat line. |
| 18 | Leave a call open for 15 minutes | Both boards show EXPIRED at the same moment. |
| 19 | A character not in the guild, with Dawnwatch | Receives nothing. `/dw` says it is not in a guild. |
| 20 | Caller: open your profession book, then `/dw artisans` | "Your recipes: <profession> <skill>: <n>". `/dw diag` says "full list" or "filtered list", and how many are "listed as not learned". |
| 21 | Responder: `/dw artisans`, wait, search a recipe name, then a material | The Caller's recipes appear; materials show with quantities; Whisper opens the chat box with the request written, target set, nothing sent. |
| 22 | Caller: tick a filter in the profession book that hides recipes, reopen it | The recipe count in Artisans does not go down. |
| 23 | Responder: `/dw nearby`, tick "Share my location with the guild" | On the same zone map the Caller sees the Responder on the Nearby page and as a dot on the map. Untick: gone within seconds. Stand still on another zone map: not shown. |
| 24 | Caller: select the nearby Responder, click "Whisper: Where I Am" | Chat box opens as a whisper to them with "I'm at" and a pin link. Nothing is sent until Enter. |
| 25 | Disable Kinfolk, `/reload`, repeat step 1; enable it again, repeat | Same result both times. |
| 26 | Light a campfire (use a campfire kit) in the open world | Chat: "Your camp is on the guild's map: <zone> <x>, <y>", and the first time how to change that. The Responder's `/dw camps` lists it with the fire's grade. **If nothing happens: `/dw diag` at once, and send me the line "Camp casts seen"**: it names the spell the game reported. |
| 27 | Click the minimap crest; right-click it; drag it | Opens and closes the hub; opens the rally draft; follows the mouse round the rim and stays there after `/reload`. |
| 28 | Both: `/dw roster`, untick "Online only" | Everyone in the guild, with rank, level, class, zone. Offline members show "3 d", "2 mo" under Last online (if all say "offline", the game does not tell: note it). Click a heading: the list sorts. |
| 29 | Caller: select the Responder in the roster | A card: level, class, rank, where they are, "Runs Dawnwatch 0.7.0", the public note as the game's guild window shows it. Type in "My note", `/reload`: the note is still there. The Responder never sees it. |
| 30 | Caller: click Invite on the card | The game's own "you have invited" line; the Responder gets the invitation. No "The game did not take the invitation.", nothing in `/bugsack`. |
| 31 | An alt of the Responder: `/dw profile`, type the main's name, tick "Share my profile with the guild" | "Matched: <main>". Within a minute the Caller's roster shows the alt under the main (Group alts ticked), and the main's card says "Main of <alt>". |
| 32 | Both: `/dw chat`. Caller types a line, Enter. Do it again in a fight. | The line appears once in guild chat and in both windows, with the time and the name in class colour. **If instead the line lands in the game's own chat box, or chat prints "The game refused your last line", write down which.** |
| 33 | Responder: click the Caller's name in the chat page | The chat box opens as a whisper to them. |
| 34 | A character gains a level, or joins or leaves the guild, while the Caller is online | `/dw news` shows it within a minute. Congratulate on a level-up says one line in guild chat and turns to "Congratulated". Also: `/dw diag`, the line "Guild news" names the game's sentences found and the guild log's size. |
| 35 | Officer: `/dw officers`. Member: `/dw officers` | The officer sees the Officers section; the member has none and the command opens nothing. `/dw diag`: "Guild rank: yours is position N". **If the Guild Master is not at position 0, the officer model is wrong here: stop and report.** |
| 36 | Officer: fill in motto, about and link, Save Profile; write a notice, Post Notice | Within seconds the member's Home shows the words and the link in a box, and "FROM THE OFFICERS" with the notice first on Home and on the Board. |
| 37 | Guild Master: set "Polls: officers only". Member: `/dw polls`, try Start Poll | The member is told only officers start polls. Set it back. |
| 38 | Member: `/dw polls`, a question and two answers, Start Poll. Officer: vote. Member: vote, then Close Poll | Both see the count change with each vote; closed, no more votes are taken. |
| 39 | Member: `/dw events`, post a guild event two hours from now. Officer: Going with a role | The officer is told in chat of the new event. The member sees "GOING (1)" with the name and role. The time reads right in both players' own time zones. |
| 40 | Responder: `/dw artisans`, select one of the Caller's recipes, click Request by the Caller's name, then Ask the Guild | The Caller's chat: "<Responder> asks you to make <item>." The Caller clicks "I'll Make It": the Responder is told. The Responder clicks Mark Done: closed for both. |
| 41 | Both: `/dw coverage` | Professions with crafter counts and best skill; "Made by one crafter only" lists recipes with their one crafter; "Learned by nobody yet" lists what your own book shows as not learned and nobody has (empty if the game's list holds learned recipes only: note it). |
| 42 | Officer: open the guild bank at a vault, wait five seconds, close it. `/dw diag` | "Guild bank: functions yes; N tabs read at the last visit". `/dw bank` lists the items with counts and tab names. **If 0 tabs were read, note it: the game did not answer for the tabs.** |
| 43 | Member, far from a vault: `/dw bank` | Within about ten seconds the same list, "read by <officer>". Search narrows it. |
| 44 | Member: select an item, an amount, "Ask the Bank" | The officer's chat: "<Member> asks the bank for <n> <item>." `/dw bankrequests` shows it to both; only the officer has "I'll Get It", "Sent", "Refuse". |
| 45 | Officer: type a word, click Sent. Member: "I Received It" | The member is told in chat with the word; then the request reads "received" for both. |
| 46 | Officer: take something out of the bank while the member watches `/dw bank` | Some seconds after the bank's slots stop changing, the member's count for that item drops. |
| 47 | A member who may not view every bank tab opens the bank | The tabs they cannot view keep the officer's reading; nothing is emptied. |
| 48 | A guildmate still on Dawnwatch 0.6.0, if there is one | They still see rally calls, the board and camps from 0.7.0 clients, and 0.7.0 clients see theirs. The new pages' messages are ignored by 0.6.0 without errors. |

| 49-56 | (the reserve sheet, drops, roll-offs and sign-ups went in 0.31.0) | |
| 57 | With OpenMap: open the world map zoomed out so a call in another zone is in view | Dawnwatch's pin shows there, over the map art. OpenMap's menu has "Dawnwatch: calls, camps and guildmates"; switching it off hides the pins. Show on Map glides the map to the call. |
| 58 | With OpenMap, in a fight: press M after a call | The pin is there, and nothing in `/bugsack` or chat says an action was blocked. |
| 59 | With TrueSpy: put an enemy on its kill-on-sight list, target them, `/dw watch` | The row is marked KOS; selecting it shows TrueSpy's reason and your wins and losses; Open TrueSpy opens its window. A guildmate's call naming them says "On your kill-on-sight list". |
| 60 | With KinFolk: `/dw artisans`, search a recipe a KinFolk-only guildmate makes | The recipe is listed with that crafter "via KinFolk". `/dw diag`: "Other addons: ... KinFolk N profession lists read". |

| 61 | Sit down by your campfire until the game's countdown shows on you; `/dw diag` | "Sitting by a campfire: yes". **If it says no while the countdown is on you, send me the buff's exact name**: the aura's number is a lead. |
| 62 | Responder: sit down by a fire a stranger lit (or one lit with Dawnwatch switched off) | Chat: "The fire you sat down by is on the guild's map". The Caller's Camps page says "A fire found burning: <Responder> sat down by it." |
| 63 | Caller: sit down by the Responder's reported fire | No second camp. |
| 64 | Walk 200 yards from your own self-reported camp and wait three minutes | Chat: "You left your camp at ...". It is gone from both Camps pages. |
| 65 | Craft a campfire kit with Cooking | Nothing is reported. **If a camp appears, tell me**: the recipe's cast was taken for a fire. |
| 66 | With two or three hostile players' nameplates in view: `/dw rally` | The count reads "N seen" with the right N; if one of them has you targeted, they are picked as the attacker. In a fight: `/dw diag`, the line "Enemies in view". **Write down whether the count holds in a fight.** |
| 67 | Fight a hostile player, or creatures with a hostile player near | Nothing of Dawnwatch's pops up during the fight. |
| 67b | Let the same hostile player kill you twice within 15 minutes | After the first death: nothing. After the second: chat says "<name> was on you at your last two deaths: Dawnwatch has called the guild for backup at ...", and a bar with Call It Off. The Responder gets the banner, "has fallen", the name, and "Killed twice by the same player." Call It Off closes it for both. **If no call goes out: `/dw diag` and `/reload`** (the lines "Last death" and "Death recap of it" are then on disk): they say how many of the last blows were players', how many of those names were on the Watch list, and whether the game says what a source is. A third death right after must not call; a fourth does. |
| 67c | Die to creatures twice with a hostile player near | No call, no offer, nothing on screen. `/dw diag`: "Last death: ... by creatures, counts towards nothing". |
| 75 | `/dw` after a full restart or `/reload` | The window is one of the game's own: metal frame, title bar "Dawnwatch", the game's close button, the crest in the round portrait, reddish stone behind. Buttons are the game's red buttons, tick boxes the game's. **Take a screenshot and say what looks wrong**: nothing of this look has been seen in the game. |
| 76 | `/dw diag` | "Windows: the game's own parts" with nothing refused. **If it names a refused part, send the line.** |
| 77 | (0.20.1: the Plain style is gone; see step 144) | |
| 78 | Click through every section in a fight | No "interface action failed", nothing in `/bugsack`. |
| 79 | Target a hostile player, `/dw watch` | They are listed by first name and surname. `/dw diag`, line "You": your own whole name. |
| 80 | `/dw automatic`, then the tab "Settings" | The Settings page shows (it did not until 0.10.2). |
| 81 | With a hostile player's nameplate in view (not in a city) | A sound; the small Watch list appears with their whole name, level and class. **Write down whether the sound played.** `/dw diag`: "Sounds: ... the game played it". |
| 82 | `/dw sounds`: click each Test | Each plays, or chat says "That sound did not play". **Send me the ones that did not**: whether a sound is in this game's data cannot be read from its files. Choose another sound for "A hostile player comes near" and meet an enemy: it is the one heard. |
| 83 | `/dw sounds`: untick "Enemies I see myself", meet an enemy; tick it again | Silent, then loud. |
| 84 | `/dw watch`, select an enemy, type a reason, Kill on Sight | Chat confirms. The Responder's chat: "<you> put <name> on the kill-on-sight list: <reason>". Meeting them again (a minute later): the kill-on-sight sound and a red line, also in a city. |
| 85 | Caller sees a hostile player while the Responder is in the same zone, out of sight | Responder's Watch list shows them "via <Caller>", with a chat line and no sound; with "Enemies my guild reports" ticked, a sound. In a party together (one of you not in the guild if you can): the same over the party, with a sound. |
| 86 | Kill a hostile player you attacked, keep them targeted | "Won against <name>: 1 won, 0 lost." **If nothing is said, note it**: it rests on reading that a hostile target is dead. |
| 87 | With TrueSpy installed: `/dw enemies`, Take Over TrueSpy's Lists | "From TrueSpy: N kill-on-sight names ...". They are on `/dw watch` with the KOS mark. TrueSpy still has its list. |
| 88 | `/dw snooze`; meet an enemy; `/dw snooze` | Silent, listed; then loud again. |
| 89 | `/dw scan` twice; drag the list; tick "Lock it where it stands" (Settings, Watch Window) | It hides and shows; it stays where it was put; locked, it cannot be dragged. |
| 90 | Stand in Booty Bay (or Ratchet, Gadgetzan, Everlook) with the other side's players about; `/dw places` | No sound, no Watch list. The page says "You are in Booty Bay ... A neutral place: the watch rests here". **If it says "Nothing special", send me the line "This place" of `/dw diag`**: the town is told by the name the game gives it, which I have not seen. |
| 91 | In a battleground | No sound, no Watch list, nothing in chat from Dawnwatch about enemies. |
| 92 | `/dw safe` somewhere else, then again | "<place> is a neutral place now"; then it is taken off. |
| 95 | After a **full restart** of the game, `/dw` | The band at the top shows Theramore at dawn (if it shows the old rising-sun band, the game was not restarted: new images are only found at start). Pages lie on parchment with dark writing; the sidebar has an icon by each section. **Take a screenshot.** |
| 96 | `/dw crafters`, open a profession; type part of a recipe | The professions are dark bars with their icons; crafters have a green or grey light and their class's icon; each recipe has its icon and each material a small icon. **Note any question marks**: those are icons this client does not have. |
| 97 | `/dw look`, Window style: Parchment, `/reload`; then Dark stone, `/reload` | The pages on parchment, then dark stone again (the default since 0.20.1). |
| 98 | On a rogue: `/dw diag` | "Lockpicking: Lockpicking N of M, told to the guild" with your real skill. **If it says "not a skill of this character" on a rogue, send me the line**: the skill's number (633) is classic's, unconfirmed here. A guildmate's `/dw crafters`, search "lockbox": your Pick Lock with your skill. |
| 99 | Right-click a crafter, a recipe, a roster member, a section in the sidebar, a tab, the window's empty space | A menu at the mouse each time; a click on one of its lines does it; a click elsewhere closes it. |
| 101 | At a camp (yours or a guildmate's), put down an Iron Oven or an Anvil | The camp's "Ready" on `/dw camps` gains "iron oven"; the camp's owner reads "<you> put down an iron oven at your camp". **If nothing happens, `/dw diag`: the line of last camp casts names what the game called it, send it.** |
| 102 | With Bagnon: visit the bank once, walk away; `/dw plan` | A material in your bank counts ("in your bank N"); materials on your other characters are named beside. |
| 103 | With Auctionator after a scan: `/dw plan` | "N to get (price)" and "about X to buy"; hover a row: the price, the day, "your Auctionator". `/dw diag`, line "Prices": your server type in words. |
| 104 | Two guildmates with Auctionator, one scanned today | The other's plan takes today's price, "seen today by <name>". **Send the "Prices" line of both if not.** |
| 105 | `/dw crafters`, search "potion" | Each potion shows the potion's own icon. **If one still shows a "W" or a question mark, name it.** |
| 106 | `/dw crafters`, search "potion"; point at a name, then at an icon; shift-click a name | Names read [Name] in their colour; the game's own item tooltip shows; the link lands in the chat line. On `/dw plan`, pointing at a material shows its tooltip with the price under it. |
| 107 | After a full restart: `/dw achievements`; `/dw diag` | Your masteries ("You have N of 17"); diag "Achievements: your skills: Alchemy 300, Herbalism 300 ..." with your real skills, Herbalism too. **If the skills line says none, send it.** |
| 108 | A guildmate with Dawnwatch who has a profession at 300 | Their gold-ringed icon after their name on the roster and on their card; among the crafters of that profession; when someone reaches 300 while you are online, a chat line. |
| 109 | With Attune: `/dw attunements` | Each raid and key with who is attuned and who is on the way, "N/M" of those Attune knows. **If it lists nobody, open Attune's window and let it survey the guild, then look again.** |
| 110 | Two guildmates with 0.16.0: `/dw gear` | The other's gear slot by slot, average item level, real tooltips (enchants and "of the Bear" suffixes shown); search an item's name. Change a piece: their page follows within about 10 s. |
| 111 | `/dw settings`, then each tab of the Settings section | Nothing runs past the bottom of a page or into the next column. **Name any page where something is still cut off.** |
| 112 | `/dw look`: Picture, each choice; Darken it; type a guild name and a garrison, Enter | The band changes at once; the names change at once and stay after `/reload`. Own picture: a 1024 x 128 .tga in `Interface\AddOns\DawnwatchBanner\`, **restart the game**, type its name, Use It. **If the band goes black or green instead, say so**: whether the game reports a missing file is unverified. |
| 113 | With Auctionator: `/dw plan` with something short, Auctionator List; at the auction house, Auctionator, Shopping | A list "Dawnwatch plan" with each short material and how many. Right-click one material on the plan, Add to Auctionator's Shopping List: it joins the list. |
| 114 | Drag the grip in the hub's bottom-right corner; Ctrl + mouse wheel on it; `/dw text largest`; `/dw reset window` | The window grows and the lists show more lines; the zoom moves 5% a step; every text grows at once; Reset puts it all back. Change the game's UI scale (or resolution): the window stays on the screen. **Name any page that looks wrong when big.** |
| 115 | Two guildmates with 0.18.0, one an officer: `/dw teams`, New Team, add the other; `/dw nights`, New Raid Night for the team | The other sees the team and the night within seconds, answers Coming; the officer's board shows it with the role. |
| 116 | In a raid group with them: `/dw lineup`, Fill from Sign-ups, Take Attendance; `/dw points` (team on DKP), Give Points | The other sees "You are in Group N" and their points. **Write down whether Arrange Groups moved anyone** (`SetRaidSubgroup` is a lead). |
| 117 | Open a corpse as the leader; `/dw loot`, By the loot rules, Start | The other gets a small notice (not in a fight), answers Need: a /roll line appears; Give: it is in `/dw loothistory` for both. **If no notice comes, say so**: the group's addon channel for this is unverified. |
| 118 | An officer: `/dw recruits`, Add a name, a note; `/dw interview`, click a question | A second officer sees the record and the note; the question waits in a whisper. Show /ginvite: the line waits in the chat box. |
| 119 | `/dw activity`, `/dw makeup`, `/dw needs`, tick a goal | The hour you are on is counted; the classes add up to the roster; the goal shows on a guildmate's Needs page. |
| 120 | Two guildmates with 0.18.1, both with Attune: `/dw attunements`, By member, pick the other; then Table | Their attunements as bars with their next step ("Known from their own Dawnwatch and Attune"). A guildmate with Dawnwatch but no Attune shows "from their quests" after a minute. **Say if a number looks wrong against their own Attune window.** |
| 121 | An officer: Settings, tick Developer mode; `/dw versions` | Every guildmate with the version their Dawnwatch told; old ones first, marked. Ask Everyone Now: those online are heard within half a minute. **Say if anyone you know runs Dawnwatch shows "none heard".** |
| 122 | An officer: on Versions, type a version above yours (say 9.9.9), the address, a message; Tell the Guild. Then a guildmate with 0.18.2 logs in | They get the out-of-date line in chat and on Home, with the address, and the message of the day once. Put the real version back afterwards. |
| 123 | A guildmate without Attune, while one with Attune and Dawnwatch is on: `/dw attunements` | The raids and keys, with the other's progress and next step ("Without Attune here: what 1 guildmates with Attune told"). |
| 124 | Point at each section in the sidebar, then at a tab | Each section's tooltip says what it is for and lists its pages with a line each (Guild names Achievements); a tab's says what the page holds and its /dw word. **Say if a tooltip comes out too narrow or too wide to read.** |
| 125 | A guildmate calls; you click Show on Map (or the yellow map-pin link); the caller clicks Area Secured | The pin goes from your map and minimap, and the marker from your screen, within a few seconds. A waypoint you set somewhere else stays. **Say if any pin stays.** |
| 126 | A character who dropped a profession: log in, wait a minute | "<Profession> is no longer one of your professions" in chat; it is gone from Crafters, Your Professions, and from a guildmate's view of you. If nothing happens: right-click it there, I No Longer Have It. |
| 127 | `/dw roster` with a master in view; `/dw plan`; `/dw gear` | The marks after a name, none over it; icons beside every recipe and material and on the farm list; every piece of gear with its icon. **Say if an icon is a question mark or missing.** |
| 128 | Someone links an item in guild chat; `/dw chat`, click it, then shift-click it | The item's own window opens; shift-click puts the link in your chat line. |
| 129 | `/dw crafters`, a recipe with a crafter online, Whisper, press Enter | The whisper arrives with the item and its materials as links. **If the game refuses the message, say so.** |
| 130 | An officer: `/dw post`, pick an ad, Post beside Trade (in a city) and General | The ad appears in each channel as your line. A second officer's Post page says "the guild posted here just now", and their Post asks twice. **Write down whether it went out directly or waited in your chat box.** |
| 131 | An officer: New Ad, write one with {guild}, Save; a second officer opens Post | The new ad is there for them, with the guild's name in "As it will read". |
| 132 | An officer: `/dw prospects`, tick Keep Potential Members, The Zone I Am In, Scan | "<zone>: N found, M without a guild" and the list. **Say whether the game's who window flashed open, and whether a later `/who` of your own still prints in chat.** |
| 133 | On Prospects: Whisper on one, Add Recruit on another, Hide a third | The whisper waits in your chat box with the officers' text; Recruits has the second with class, level and "/who in <zone>"; the third leaves the list. |
| 134 | Someone joins the guild while you are online | "<Name> joined the guild. [Welcome Them]" in chat (officers also [Whisper the Guild's Welcome]); click it: your welcome in guild chat, once. Guild, News shows Welcomed. |
| 135 | Press J, then Shift+J (with KinFolk's J option on, if you have it) | J opens and closes Dawnwatch; Shift+J opens the game's guild window. `/dw keys` says so. **If J opens KinFolk instead, say so** (which of two addons' keys wins is unverified). |
| 136 | Settings, Look: Opens Dawnwatch, Ctrl+J; then None | Ctrl+J opens it and J does what it did before; None gives every key back. Your own Key Bindings are unchanged. |
| 138 | An officer opens the guild bank at a vault, then `/dw bank` (and a guildmate away from the vault) | Each tab slot by slot as in the game's bank window, items where they lie, counts on the icons; pointing shows the game's tooltip. **Say if any item sits in another place than in the game's window.** |
| 139 | On the Vault: click an item, type 2 and a reason, Ask the Bank; ask more than the bank holds | The request is on Requests for officers and bankers; more than it holds is refused with how many it holds. |
| 140 | A guildmate of a rank named Banker (if the guild has one): `/dw bankrequests` | They see I'll Get It, Sent, Refuse and their answer reaches the asker. |
| 141 | With KinFolk installed: `/dw bankrequests`, `/dw diag` | KinFolk's bank requests listed ("waiting in KinFolk"), the diag line "KinFolk N profession lists read, its bank ..., N bank requests". Crafters names crafters "via KinFolk" again. |
| 142 | With KinFolk, before anyone with Dawnwatch read the bank (or after a banker moved things with KinFolk) | The Vault shows "From KinFolk: read by ..." with KinFolk's slots. |
| 154 | 0.24.0, after a full restart of the game (new pictures): `/dw notices`, Show me the bell | A small crimson bell with a gold bell on it by the minimap, just above the Dawnwatch button, a 1 on it, glowing softly for a few seconds. **Say if it sits on another minimap button, or shows as a square of one colour.** |
| 155 | Point at the bell; Shift + drag it elsewhere; `/reload`; Notices, Put it back | The tooltip lists the test notice and the clicks; it moves only with Shift held, stays where you put it after the reload, and Put it back brings it beside the minimap button. |
| 156 | At the auction house (or the mailbox, the bank, a vendor), type `/dw test` (or a guildmate calls) | No banner, no warning: a soft click and the bell with a 1. Close the window: the call's banner shows. **Say if the banner showed over the auction house, or never came after.** |
| 157 | In a dungeon or battleground, `/dw test` | Only the bell (and the chat line); click it: the banner and the Muster board. Again, then right-click: gone. |
| 158 | With a crafting request you can make waiting, arrive in Stormwind, Ironforge, Orgrimmar or another capital | The bell: "N requests you can make"; click: Crafting, Requests. Leave and come back within half an hour: nothing. **Say if it never comes in a capital** (the map numbers are this build's, not yet seen in the game). |
| 159 | 0.24.1, on every guildmate's computer: log in with a character that never opened the guild bank while one that holds it (it read the bank, or got it) is online; wait a minute; `/dw diag`, then `/dw bank` | "Guild bank held here: N tabs, the newest read ..."; the Vault shows the tabs without anyone opening anything. **Say if it stays "nothing yet" with a holder online.** |
| 160 | Log in first, with nobody holding the bank online; then a holder logs in | Within a minute or two, without opening the Vault page: "Guild bank held here: N tabs". |
| 161 | 0.25.0, after a full restart of the game (new files): `/dw gear`, pick yourself | Beside the list, your character in 3D, "You, as you are". Drag across it: it turns; the mouse wheel: it comes closer; Reset; Sheathe, then Draw. **Say if the box stays empty, or the turning goes the wrong way.** |
| 162 | Pick a guildmate who is not in your group | Your own character wearing their gear, "Their gear, on your own character"; their weapon in hand, with its enchant's glow if it has one (Crusader's, for example). **Say if pieces are missing or the weapon has no glow.** |
| 163 | Group with a guildmate and stand next to them; pick them | Their own character as they are, "As they are: in your group, close by". Walk far away and pick them again: their gear on your character. |
| 164 | A level 60 guildmate's gear | Under each item its enchant in green, as its tooltip says it; "no enchant" in red where a slot could take one; "Enchanted N of M" at the top. **Say if a name differs from the tooltip's.** |
| 165 | 0.25.1, after a full restart of the game (new files), a character whose rank may invite: `/dw`, Add Member (bottom right); type the whole name of someone online and in no guild (or target them first, then Add Member); Invite to Guild | They get the game's guild invitation; chat says "You have invited ..." and the window repeats the game's line. **Say if nothing happens, or the game says it cannot find them** (then try the first name alone, and say which worked). |
| 166 | The same, with "cast on key down" on and off (Options, Combat or the action bars' setting); press and hold on Invite to Guild, then let go | One invitation a click, sent when the button is let go, either way. **Say if an "interface action blocked" message shows.** |
| 167 | With the window open, start a fight (attack something) | The window closes and chat says so; Add Member in the fight says to wait; after it, Add Member opens it again. **Say if an "interface action blocked" message or a Lua error shows.** |
| 168 | A character whose rank cannot invite: Add Member, a name, a word, Ask Someone Who Can; on an officer's computer | The officer's bell: "1 invite request waits"; the hub's button "Add Member (1)"; Guild, Invites shows it with the word; Invite Them, Invite to Guild: the asker is told "... sent the invitation"; when the player joins, the request says "in the guild". |
| 169 | 0.27.0, after a full restart of the game (new files): `/dw guide` | Character, Gear Guide, on your own class and the spec your talents say (the tree with the most points), Method.gg's picks. **Say if the spec is wrong**, and which tree your points are in. |
| 170 | Best in Slot: look at the model; click Head, then an item of the list | Your character in 3D wearing the guide's picks ("Method.gg's picks, on you"); the clicked item goes on the model's head, "(on the model)" beside it. **Say if the model stays as you are, or pieces are missing.** |
| 171 | Scroll a slot's list; shift-click an item; in Find by name type three letters of an item you know | Every row with its name, icon and item level (names may take a few seconds the first time); the game's tooltip on the mouse; the link in chat; the search lists it. **Say if rows read "item 12345" for long.** |
| 172 | My Loadouts, New, From Method.gg's picks; scroll to the bottom of the list | "Their stats, added up": Strength, Agility, Stamina and the rest by the game's own words. **Say if that part is missing, or reads ITEM_MOD_...** |
| 173 | Sets, Dungeon set 2 (tier 0.5): your class's set | Its pieces with where each comes from, the version for your spec marked, the set bonuses as the game's tooltip words them, the set on the model; Make a Loadout. |
| 174 | Character, Gear, pick yourself (level 60) | Under each slot's word: "BiS", the guide's word ("alt."), or "score N". **Say which scores look wrong for your spec**: the weights are Dawnwatch's own (`docs\dawnwatch-gear-data.md`). |
| 175 | A loadout: Copy Out, Ctrl+C; on another character: My Loadouts, Paste In, Ctrl+V, Add | The same loadout, its name and items. |
| 176 | 0.28.0, after a `/reload`: `/dw` on an officer, then on a member | The sidebar in three groups: YOU (Home, Character), GUILD (Chat, Members, Board, Rally, Crafting, Bank, Raids & Events), LEADING (Raid Tools, Officers, Recruiting), Settings at the bottom. The member's LEADING reads Show with nothing under it; a click on it shows Raid Tools, and the next `/reload` keeps it so. **Say if a section's name runs out of the sidebar, or the group names are hard to read.** |
| 177 | Click Character, then Gear | The Gear Guide first, then the tabs Gear, Attunements, Wishlist, Achievements, My Profile; Gear opens your gear. |
| 178 | Click "Find a page" (top right), type `gear`, press Enter; then type `dkp` and click Points | A list under the box, Gear first, then Gear Guide; Enter opens Gear and empties the box. **Say if typing in the box moves your character or opens other windows** (it must take the keys), and whether Escape empties it and gives the keyboard back. |
| 179 | Click Go To | A menu of every section under YOU, GUILD and LEADING, with the pages of the section on screen. |
| 180 | `/dw muster`, `/dw insights`, `/dw events`, `/dw loot`, `/dw find gargul` | Calls, Activity, Events and Loot History open; the last puts "gargul" in the box with Loot History listed. |
| 181-190 | (the loot master went in 0.31.0) | |
| 191 | 0.29.1, after a `/reload`: `/dw attunements`; scroll the list; switch to Everything, By member, Table | No stutter on opening, scrolling or switching. **Say if it still stutters, and where.** |
| 192 | 0.30.0, after a full restart: `/dw artisans`, tick Show unlearned; type `thorium`; then clear it, open Engineering (or any profession nobody has), Every Recipe; Add to Plan on one; `/dw plan` | Recipes nobody has show with "not learned in the guild", their materials and Add to Plan; the profession lists every recipe by skill; the Plan adds the materials up. **Say if names or icons stay blank, or a skill looks wrong.** |
| 193 | 0.31.0, after a full restart (new files, a new folder `Dawnwatch_Data`): `/dw diag`; then the game's addon list, Dawnwatch_Data | No error. Dawnwatch_Data is listed, "load on demand", not loaded yet. **Say what the game's memory count gives Dawnwatch now** (it was about 11.5 MB at login). |
| 194 | `/dw artisans`, tick Show unlearned; `/dw guide` | Every recipe shows as in 0.30.0; the Gear Guide as before. Dawnwatch_Data is loaded now. |
| 195 | Caller (with Gargul): lead a group or raid with Responder; award an item to Responder with Gargul (`/gl award` and shift-click an item from your bags) | Within about 15 s both see it on `/dw loothistory`, under the dungeon's or raid's name, with Responder's name. **Say if nothing comes**: then Gargul's events do not fire here as read. |
| 196 | Caller: award one off spec, one as disenchanted | "off spec"; "(disenchanted)" with no name. |
| 197 | (if a guildmate leads without Dawnwatch but with Gargul) Responder in that raid | About a minute after an award it is on Loot History, written once. |
| 198 | Caller: in Gargul's award history, edit the last award to another winner, then delete one | The page follows: the new winner; the deleted one gone. |
| 199 | Officer: right-click an award, Take Out of the Record | Gone for both, and it does not come back after a `/reload`. |
| 200 | Member: the sidebar; `/dw events` | No Raid Tools and no LEADING; Events posts a guild event only. |
| 201 | 0.32.0, after a full restart (new files): a member, `/dw paths` | The guild's ten ranks from Initiate up, each with its line and count; your path with ticks, crosses or waiting marks. **Say if the marks show as squares or not at all.** |
| 202 | Member: My Profile, tick "PvP is my main interest" | PvP ticks too; untick PvP and both clear. With Share my profile on, an officer's Promotions page shows "PvP first" for you. |
| 203 | Member whose rank has a step: Notify an Officer with a word | "with the officers"; an officer gets the bell and sees it first on Officers › Promotions with the word. |
| 204 | Officer: Promotions, pick a member, Helpful Yes / Raid ready Yes / Days In the Guild | Their path changes on their own Paths page within seconds. |
| 205 | Officer: Promote on a member who meets a step; click the game's button in the small window | **The first real test of `/gpromote` from Dawnwatch's button.** The game moves them up one rank; the window and chat say so when the roster shows it. **Say if the game says the action is blocked, or nothing happens in 20 s.** |
| 206 | Officer: Say No on a request | The member is told with your word; no rank changes; they can ask again after five minutes. |
| 207 | Officer: Paths Setup, change a meaning, Save Paths; then Back to Standard | Members' Paths pages follow both times. |
| 208 | Officer: Guild Info, type a message of the day, Set Message of the Day, click the game's button | **The first real test of `/gmotd` from Dawnwatch's button.** The guild's message changes for everyone ("Done"). |
| 209 | Officer: Guild Info, Start From Current, Copy, Ctrl+C, Open the Game's Guild Window, paste into its info | The game's guild window opens; the info changes there. |
| 210 | Officer: Guild Info, the game's guild news | **Say whether this client has guild news at all**; if it does, Pin to the Top / Unpin works as in the game's own news. |
| 211 | Responder: Ride to Aid on a call on the same continent | Caller's banner: "1 riding, first about N min, roughly"; Calls: "(about N min (rough))" counting down. Another continent: no time. |
| 212 | In a fight with the Promote or message window open | It closes and says so; it does not open in a fight. |
| 213 | 0.33.0, `/reload` (no new file): `/dw guide` | Gear Guide on Raid BiS, "Dawnwatch's score", "Raid BiS: <spec>", "for a <your race>"; the race button beside the weapons says your race. **Say if it names the wrong race.** |
| 214 | Shift-click a slot of the doll with no chat line open | A chat line opens with the item's link in it, coloured as the game colours it; send it to yourself (`/w <you>`) or to guild: **say if the link arrives and can be clicked.** |
| 215 | With the chat line open, shift-click rows of a slot's list, and use Link It in Chat from a right-click | Each link goes in where the cursor is. An item the game had not shown you before may take a moment. **Say if any click puts nothing in.** |
| 216 | Raid BiS, click a few slots | The pick and "The next 5 by score"; items from Hyjal Summit, The Barrow Deeps, Onyxia's Lair, or "Tier 1: Corrupted ..."; a pick with "hit at the aim" in gold explains itself when pointed at. |
| 217 | Click Raid BiS, choose Pre-raid | Method.gg's (or Wowhead's) picks as before; no race button unless Dawnwatch's score is the guide. `/dw guide raid` brings Raid BiS back. |
| 218 | Pre-raid, a slot's PvP rewards; Find by name with a word of the other side's ranks (Alliance: `warlord`, Horde: `marshal`) | Only your side's rewards; the other side's ranks' items are not found. |
| 219 | Sets, Tier 1 (raid tokens) | Your class's tier 1 sets, 6 pieces each, each with its token and, where known, the boss. |
| 220 | 0.34.0, `/reload`, KinFolk still enabled, as an officer: `/dw kinfolk`, click Import from KinFolk | "Imported 138 members: 135 join dates, 9 welcomes, 45 path steps; sent to the guild in 2 parts." (about that). **Say the numbers it gives.** |
| 221 | `/dw promotions`, pick an Initiate who joined over two weeks ago | "In the guild since <day> (KinFolk's record)"; Two weeks in the guild met; "From KinFolk: ..." under the request with what KinFolk had. **Say if a date looks wrong** (KinFolk's own date for them is under Members in KinFolk). |
| 222 | A guildmate with Dawnwatch (not an officer), a minute later: `/dw paths` | Their two weeks counted from their join, "(KinFolk's record)". |
| 223 | `/dw news` | Today's guild anniversaries first ("1 month in the guild today"), Congratulate says one line in guild chat. A line in chat once a day: "Guild anniversaries today: ...". |
| 224 | Disable KinFolk in the game's addon list, restart, `/dw promotions` | Everything from the import still there (it is Dawnwatch's now); Paths Setup says the import, and that KinFolk is not loaded. |
| 225 | 0.35.0, `/reload`, out of a fight with a hostile player in sight: click their name in the watch window | They are your target, as if you had clicked them. **Say if nothing happens, or the wrong one is targeted.** |
| 226 | Settings, Watch Window: A click on a name Does "Targets them and attacks"; click a name in reach | Targeted and auto-attack starts (a caster: only the target). |
| 227 | Click a name the list still holds who has gone out of sight (or one reported by a guildmate far away) | No target; one line "<name> is not near enough to target ...", and no "Unknown unit." **Say if "Unknown unit." shows anyway** (then the game says it elsewhere than in chat). |
| 228 | Shift-click, alt-click and right-click a name | Kill on sight on and off, ignore, the menu; none of them targets. |
| 229 | In a fight: watch a new enemy come near; click an old name; try to drag, size, scroll and close it | The old names stay where they were and still target; the new one is listed after them (below the window if it is full) and says "can be clicked when the fight ends"; drag, corner, wheel and close wait, each saying so. After the fight it does what was asked. **Say if the game shows "Interface action blocked" or the window jumps.** |
| 230 | Out of a fight: drag its bottom-right corner taller and wider; turn the mouse wheel over it with more near than fit | More names fit and it stays that size after `/reload`; the wheel moves the list a name at a time, a thin mark at the right shows where. |
| 231 | Settings, Watch Window: text Large, background Faint, the time column on, order By name, Shrink to the names off, Lock | Each takes effect at once; locked, no corner and no drag. First Size and Place puts it back. **Say which looks wrong.** |
| 232 | Does "Opens the Watch page", `/reload`, then in a fight close and open it with `/dw scan` | It opens and closes at once, as before 0.35.0; a click opens the Watch page. |
| 233 | 0.36.0, restart the game (new files), as an officer with KinFolk still enabled: `/dw promotions` | The list says "invited by ..." under members; a gold line over the record "KinFolk's record on this computer is read here ..." and Import from KinFolk top right. **Say if no member says who invited them.** |
| 234 | Pick a member who has been in the guild a while; scroll the record with the wheel | IN THE GUILD (since when, invited by, whom they brought in), RANKS (each change and who made it; a batch says "with N others at once"), LAST 30 DAYS, ABOUT THEM. **Say if a date or an inviter looks wrong** (KinFolk's Members page has its own). |
| 235 | Click Import from KinFolk | "Imported N members: X join dates, Y inviters, ..."; the button then says Import KinFolk Again and the gold line goes. **Say the numbers.** |
| 236 | Officers › Guild History (`/dw guildhistory`) | Joins, invitations, rank changes, departures, newest first; right: the last 30 days, who brings members in. Type a name in the search; choose Rank changes. **Say if the newest line is older than what the game's own guild log shows** (then the log is not read). |
| 237 | Pick a line, Their Record | Promotions opens on that member's record. |
| 238 | Promote or invite someone with the game's own guild window, then `/reload` and look at Guild History | The new line is there, with your name. |
| 239 | A week later: pick an active member on Promotions | LAST 30 DAYS lists rides to calls, crafts made, event sign-ups, posts your Dawnwatch saw. |
| 240 | 0.37.0, restart the game (new file). In a dungeon with a group, a boss's loot rolled for (Need or Greed) | Raids & Events › My Loot: the run, the item, "rolled Need 41; won by ..." or "won on Need 93", the boss, everyone's rolls. **Say if nothing shows** (then `/dw diag`, line "Loot and rolls": are lines heard? read?). |
| 241 | The same, with the game's option that hides each roll (only "won" lines) | The winner's roll still shown; yours when you won. |
| 242 | Loot a green or better yourself in the dungeon (no roll) | My Loot: "looted"; a grey or white: nothing. |
| 243 | A guildmate with Dawnwatch, not in the group: Raids & Events › Guild Loot, a minute after a blue drops to someone in the group | The item, who, "Need 88" (or "looted"), the dungeon and the boss. **Say if the boss is missing** (then `ENCOUNTER_END` does not fire for that boss here). |
| 244 | A raid with Gargul, an item awarded | Guild Loot shows it once, "Gargul" with the raid and the boss. |
| 245 | Settings › Automatic › Loot: Share my finds off; get a blue | My Loot has it; Guild Loot (yours and others') does not. |
| 247 | 0.39.3, `/reload`, Crimson Hall on (Settings, Look): Members (`/dw roster`), then two or three other pages | The gold frame's top line runs just under the page's tabs (Roster, News, ...), above the search box and the check boxes; its corners sit outside the first row. **Say if a page's first row still touches the line.** |
| 248 | 0.40.0, `/reload`: Members › Paths & Promotions (`/dw paths`) on a character below Crimson Guard | It opens on your own rank: "You are ...", held by whom, your next rank and what it asks with its marks; the next rank in the list says (next). Click Crimson Templar: what it means, who holds it, "YOUR WAY THERE" from your rank, and Ask for Crimson Templar greyed out. Click your next rank: what it asks of you, and Ask for it lit. **Say if a click changes nothing, or a rank's lines run off the panel.** |
| 249 | 0.40.0: on that character, Ask for your next rank (with a word); an officer opens Promotions | "Asked for <rank>" with the word; the path's heading says "- asked for"; Promote names that rank. On Paths & Promotions the officer clicks that rank: "FOR OFFICERS", "Asked for it: <name>". |
| 250 | 0.40.0: a Crimson Guard (or an officer looking at Crimson Guard) | Both next ranks in the list say (next); on your own rank, "click the one you want"; Ask for a Promotion greyed out until Crimson Templar or Dawn Rider is clicked. |
| 251 | 0.40.0: the sidebar | "Events & Loot" where Raids & Events was, the same pages; `/dw raids` and Find "raids & events" still open it. |
| 252 | 0.40.0: a member who is no officer, on a rank the guild lets invite (the game's guild control) | Leading › Recruiting with Post only: the officers' ads, no box to write in, no Save, New Ad or Remove, no whispers. Choose an ad, Post beside General: said as their line; an officer's Post page says "the guild posted here just now, <name>". A rank that may not invite: no Leading at all. |
| 253 | 0.40.0, `/reload`: Add Member (bottom right), a rank that can invite; type a player's name who is online and in no guild | The box under the rank's line reads "/ginvite <name>". Type that line in chat and press Enter (or Copy the Line, Ctrl+C, then in chat Ctrl+V and Enter): the game invites them, with no "blocked" box; the window says "Sent: You have invited ...". **Say if the game still shows a blocked box, or if a line you type yourself is refused after using one of Dawnwatch's Whisper buttons (then a `/reload` should clear it).** |
| 254 | 0.40.0: in that window, type two letters of someone you whispered or grouped with lately, or a prospect or recruit | A list under the box with their names and where each comes from ("online, known to the game", "recruit", "asked by ..."); Down and Enter, or a click, puts the name in. No guildmate is listed. **Say if the game's own names never show.** |
| 255 | 0.40.0: an officer, Officers › Guild Info: type a message of the day, Set Message of the Day | A window with "/gmotd <text>" to copy; sent in chat, the guild's message changes and the window says Done. |
| 256 | After 0.40.1 is released: a guildmate updates from the CurseForge app and logs in while someone on 0.40.0 and an officer with 0.40.1 are online | The 0.40.0 copy prints "Your Dawnwatch is out of date: you have 0.40.0, 0.40.1 is on CurseForge. Update it ..." (an officer's Dawnwatch passed it on); `/dw diag` on the guildmate's copy says "this is 0.40.1 (released)". Copies deployed from the workspace say "(not a release zip)" and never ask anyone to update. |
| 257 | 0.40.2, `/reload`: Add Member, a rank that can invite, the game's guild window closed; type the name of a player online and in no guild | The button says Open the Guild Window: a click opens the game's guild window on the guild, Dawnwatch's main window closes so it can be seen (Add a Member stays), and the button says Invite. Click Invite: the game's own Add Member box opens with the name in it, and Dawnwatch's window goes. Press its Accept: the game invites them, with no "blocked" box, and the chat says "You have invited ...". **Say if nothing opens, if a "blocked" box shows at either click or at Accept, or if the name is not in the box.** If something fails: `/dw diag`, then `/reload`; its line "The game's buttons" says what the guild button allows and what the last press did (also kept in DawnwatchDB.gamePresses). |
| 258 | 0.43.0, full restart (new files): Character | Character opens on **My Gear**: what you wear on the left with a score each, red `!` and gold `+` marks; on the right "Easy upgrades" with Already yours / Your quest log / Dungeons near your level. The info line names your spec and why ("from your talents" or "the class's usual levelling spec"). Click a slot: that slot alone; All Slots goes back. Ctrl-click an upgrade: the game's dressing room puts it on. **Say if an upgrade is offered that your class cannot wear, or one that is plainly worse.** |
| 259 | 0.43.0: at a bank, open it, close it; My Gear | Something in the bank that beats what you wear shows under Already yours, "in your bank". |
| 260 | 0.43.0: log in on another character of the same WoW account that is in the guild | About 12 seconds after login a window "Your Characters" names the other character(s) and asks Link / Not Now / Never. Link: chat says "Linked: this character is an alt of ..."; with Share my profile on, a guildmate's roster shows this character under the main. **Say if the window comes in a fight or more than once a session.** |
| 261 | 0.43.0: after login, wait 10 seconds | No "Total time played" line in chat. `/dw diag`: "Speedruns: yours level N, ... played" and "asked the game 1 times". Type `/played`: the game's line shows as always. **Say if the line shows by itself after login or after a level up, or if `/played` stops showing it.** |
| 262 | 0.43.0: Members › Speedruns, tick Share my levelling times; a guildmate with 0.43.0 opens Speedruns › Levelling now | Your character listed with time per level, "seen from level N". After your next level up, Fastest to <that level> (if a ten) lists it. |
| 263 | 0.43.1, `/reload`: the window's bottom right; Members › Invites; type `/ginvite <name>` in chat for a player online and in no guild | No Add Member button: "To invite: type /ginvite Name in chat" in its place; the Invites page has no Add Member or Invite Them and says what to type. The typed line invites ("You have invited ..."), and a guildmate's request for that name is marked invited. |
| 264 | 0.44.0, full restart (new files): a guildmate puts a Horde player on their kill-on-sight list; you fight that player and kill them | Chat: "Kill on sight: <name>, on <guildmate>'s list: 3 points (3 in all)." The guildmate's chat: "<you> killed <name> (kill on sight, your list): 3 points." Rally > Guild Leaderboard, Rank by: Kill on sight lists you with 3 points. **Say if a kill you made shows nothing, or a kill shows twice.** |
| 265 | 0.44.0: put someone on your own list (`/dw kos Name Surname: reason`) and kill them; kill them again within the hour | First kill: "on your own list: 1 point ... On a guildmate's list they are worth 3." Second: "... scored for you less than 60 minutes ago, so this kill scores nothing." |
| 266 | 0.44.0: `/dw kosboard` | The Guild Leaderboard opens on Kill on sight; the rules line, "Yours: ..." and the board; Rank by another choice brings the points list back. Every Rally tab still fits the window. |
| 267 | 0.45.0, full restart (new files): `/dw uniforms`, choose each of the five | Your own character in 3D at the right, in that uniform with the guild's tabard; drag turns it, the wheel comes closer. **Say which piece is missing or wrong, and whether the tabard shows your guild's crest.** |
| 268 | 0.45.0: `/dw consumables` | Your class, spec and race are chosen. Left: every kind with its best, and how many you carry. Click a few: the right side lists that kind best first. Names and icons fill in within seconds. **Say if an item keeps a red question mark, or if one does not exist in the game.** |
| 269 | 0.45.0: on Consumables, choose another class, spec and race; then open the Gear Guide | The lists follow; the Gear Guide shows the same choice. Every Character tab still fits the window. |
| 285 | After 0.48.1, full restart (new files and pictures), 27 December to 6 January: `/dw`, then `/dw newyear fire` | Gold tinsel, party hat, crates of rockets, confetti; rockets climb and burst behind the window, over its top and beside it. **Say if only a thin drawn burst shows with no rocket climbing to it (the game's model is not drawing), if they burst off-centre from the drawn one, or if they lie over a page.** |
| 284 | After 0.48.1, an officer: open the Raid Planner out of combat and leave it open for five minutes | It stays open. |
| 283 | After 0.48.1, full restart (new file): loot a rare or better item in a dungeon or raid, trade it to a guildmate, wait a minute | My Loot says "traded to <name>"; Guild Loot shows it under them, "traded by <you>". **If not, `/dw diag` and send the "Loot traded" line: it counts trades opened and complete.** |
| 282 | 0.48.1, an officer: promote someone from Promotions, then play on for a few minutes | "<name> is <rank> now" is said once. |
| 280 | 0.48.0: target an enemy who is in a guild, then `/dw diag` | "guild known of" is above 0. **If it stays 0 while you see enemies with a guild name, whole-guild marks cannot work on this client: say so.** |
| 281 | 0.48.0: right-click that enemy's portrait, Kill on Sight: Guild | The guild is on War, KOS List; the next of theirs you see is announced as kill on sight, naming the guild. |
| 278 | 0.48.0: open Hiscores | Kill on Sight comes first, then Patrol Points; Achievements lists members with their icons. **Say if an icon is missing or runs off.** |
| 279 | 0.48.0: `/dw sharing`, tick My levelling times, then open Speedruns | It is ticked there too, and your times are not marked as hidden. |
| 275 | 0.47.0, full restart: open Dawnwatch and click each section | Its pages open under it and the section before closes; the page on screen is marked; no tabs along the top. **Say if a name is cut off or rows overlap, also with larger text (Settings, Look).** |
| 276 | 0.47.0: open Guild as an officer, then drag the window larger | All ten pages stand above Settings. |
| 277 | 0.47.0: type "gear" and "leaderboard" in Find; `/dw hiscores` | Guild Gear and Patrol Points come first (the board's page since 0.48.0); Hiscores opens. |
| 270 | 0.46.0, full restart (new files): `/dw avoid`, then Test | The Avoid List page; Test shows a warning window near the top of the screen and plays the raid warning. |
| 271 | 0.46.0, an officer: right-click a player of your own side (target, party frame, a name in chat) | Under "Dawnwatch": Avoid This Player..., and Avoid This Guild... when they stand near you and are in a guild. A click opens the page with the name in; type why, Add to List. A guildmate sees the entry within seconds. **Say if a menu lacks the entries, or if the game shows an "action blocked" message after using one.** |
| 272 | 0.46.0: group with someone on the list (add a friend for the test), then have them invite you | A window, a chat line and a sound, once; for the invitation the window lies below the game's Accept and Decline. Their tooltip has a red line. |
| 273 | 0.46.0: `/dw kos` | Every enemy the guild marked. **Compare a few with what guildmates have.** |
| 274 | 0.46.0: `/dw leaderboard`, then `/dw speedruns` after logging in on two of your characters | The leaderboard opens on Kill on sight; Speedruns on Everyone, with both characters. |
| 246 | 0.39.2, `/reload`: `/dw guide`, Raid BiS, Guide: "Wowhead: True BiS" (a feral druid; another spec shows its own sets) | The doll and the model wear Wowhead's set; the line under the choices reads "Raid BiS: Wowhead's True BiS (Wowhead, Lexolas, 14 Dec 2026, read on 16 December 2026)"; a slot's list: "Wowhead's True BiS", then the next 5 by score. Choose Pre-raid and back: each keeps its own guide. **Say if a set's item shows a red question mark or no name** (the game has not sent it yet; it should fill in within seconds). |
| 151 | 0.23.0, `/reload`: right-click a chat tab, Create New Window, name it Dawnwatch; then `/dw chatbox` | A Chat Box page between Look and Automatic: six kinds, each "Show in" General (the main tab), every tab you have but the combat log, Nowhere. The row of pages fits the window. |
| 152 | Send Calls for help to Dawnwatch; `/dw test` | The call's line in the Dawnwatch tab, and "That was a test call" in the tab you are reading. **Say if a line lands in the wrong tab.** |
| 153 | Set Guild news to Nowhere; a guildmate posts an event | No line anywhere; the event is on Events with its badge. Close the Dawnwatch tab: its kinds come back to General. |
| 148 | 0.22.0, after a full restart of the game (new pictures): `/dw`, wait half a minute; or `/dw christmas fly` | Santa's sleigh crosses above the window: four reindeer running in two pairs, then the red sleigh with Great-father Winter in it, waving; next time the other way. **Say if the reindeer run backwards or float apart from the reins, if Great-father Winter sits too high or too low in the sleigh, or if any of them is missing.** |
| 149 | With it on: watch two or three crossings; close the window during one | One every 10 to 30 seconds, about 7 seconds each; closing the window takes it away at once. **Say if the game stutters while it crosses.** |
| 150 | Settings, Look, Christmas look: each of the five; `/dw diag` | Snow only: no sleigh; Santa's sleigh only: no snow; Nothing falling or flying: neither; diag "the sleigh: N crossings so far; the game's reindeer and Great-father Winter are there". |
| 145 | 0.21.0, after a full restart of the game (it finds new picture files only when it starts): `/dw` | Across the top a pine garland in swags with red bows, baubles and coloured lights that brighten and soften slowly; a strand of pine down each side; a Santa hat on the crest; gifts at both bottom corners; snow falling round the window. **Say if a picture shows as a square of one colour, if anything sits in the wrong place, or if the lights flash.** |
| 146 | With it on: click the close button, drag the window by its title bar, make it bigger with the grip; close it and open it with J | All of it works as without the look; made bigger, the garland reaches end to end again. **Say if the game slows while the window is open.** |
| 147 | Settings, Look, Christmas look: On, no falling snow; then Off; then `/dw christmas`; `/dw diag` | The snow stops and the rest stays; Off takes all of it away at once; `/dw christmas` brings it back with snow; diag "Christmas look: on, with falling snow; 204 of 204 flakes falling, ...". |
| 144 | 0.20.1, the first `/reload` after installing it: `/dw`, `/dw look`, `/dw diag` | The pages on dark stone, light writing; Window style says Dark stone and offers Parchment, and no Plain; diag "Windows: the game's own parts, dark stone". Choose Parchment, `/reload` twice: it stays Parchment. **Name any text hard to read on the stone.** |
| 143 | 0.20.1: `/dw bank`, point at the middle of an item, then at its edge; point at a section's icon in the sidebar; a member on `/dw lootrules`: point at a number, click it, type | The item's tooltip wherever the mouse is on the slot; the section's tooltip and glow over its icon; the member sees what the number means, and typing goes nowhere. **Say if a tooltip still needs a precise spot.** |
| 137 | An officer, `/dw post`: click into the big box of an ad, type past the end of a line, press Enter; then paste two lines of text (Ctrl+V); change an ad, click another, come back | The text wraps onto the next line; Enter saves it ("Saved for every officer"), with no empty line left in the box; the pasted lines come in as one, joined by a space; the changed ad is marked * and still holds what you typed. **Say if Enter starts a new line instead of saving, or saves twice.** |
| 100 | Read the pages on parchment | **Name any text still hard to read** (which page, which words). |
| 93 | `/dw crafters` with nothing typed | "Who can make it?", five numbers, your professions in the corner, the guild's professions below. Click one: its crafters. Click a crafter: what they make; Back. |
| 94 | Type part of a recipe or a material | Each recipe as a card: what it takes (green where you have enough, "you have N" where not), who makes it with Request and Whisper. |
| 68 | With your call open, let one more hostile player come into view | Within half a minute chat says "Your call now says N enemies", and the Responder's Muster shows it. |
| 69 | Leave the call open with no enemy near for three minutes | "No enemy seen for 3 min. Is the area secured?" Area Secured closes it for both. |
| 70 | Tick "Also say it in guild chat" in the draft, send a call | One plain line in guild chat with the place and the enemy. **Write down whether it went out directly or landed in the game's chat box.** |
| 71 | `/dw artisans`, pick a recipe, Add to Plan; `/dw plan` | The recipe with its materials: your own counts (check two against your bags), "N to get". A material you can make is broken down. The farm list appears at the left of the screen. `/dw diag`: "Bag counts: readable". |
| 72 | Loot or gather one of the missing materials | The count moves on the farm list and the page within a second. At the last piece: "<item>: N of N. That one is complete." Next time the page says "found before in <zone>". Buy one from a vendor: no zone is noted. |
| 73 | With the guild bank read (step 42) and something of your plan in it | "guild bank N" on the row, and Ask Bank posts a bank request the officer sees. |
| 74 | On the Plan page: click into "add a material", shift-click an item in your bags | Its name lands in the box; Add Material puts it on the list. **If nothing lands, note it**: the hook on the game's link insertion is unverified. |

After the tests, `/reload` once more: the self-check and saved data are then on disk for reading back.

## Release checklist, 0.37.0

| Case | Mock client | WoW Forever |
|---|---|---|
| The game's loot lines read in a dungeon and a raid: received, Need/Greed/Disenchant/Pass, rolls, won, everyone passed | passed with the English wordings of GlobalStrings and a stand-in printing them in the game's order | **to do** (step 240): the wordings this client prints, and whether the lines reach an addon inside an instance |
| The "won" line with the roll in it, without a line per roll | passed | **to do** (step 241) |
| The boss from `ENCOUNTER_END` or the game's loot history | passed with stand-ins | **unknown** whether either fires for this game's bosses (step 243) |
| My Loot: by run, every roll, everything; quality; search; counts | passed | **to do** (steps 240-242) |
| Guild Loot: each member's own sent, a witness's for one without Dawnwatch, once; Gargul's award and the find one; raids/dungeons; taken out; sharing off | passed | **to do** (steps 243-245) |

## Release checklist, 0.36.0

| Case | Mock client | WoW Forever |
|---|---|---|
| The game's guild log kept: joins, invitations with who invited, rank changes with who made them, departures; kept after the log moves on | passed (`sim.logEvent` writes the stand-in's log as `GetGuildEventInfo` gives it) | **to do** (steps 236, 238): whether this client's log names who invited |
| KinFolk's record read directly, former members too; the ranks' reordering left out; a batch said | passed with a stand-in in KinFolk 0.18.36's layout; the filter run on the user's own data (counts above) | **to do** (steps 233, 234) |
| The member's record on Promotions; Whisper; Import from KinFolk on the page | passed | **to do** (steps 234, 235) |
| Inviters and rank changes in the import's field `x`, for officers without KinFolk; old versions unaffected | passed | **to do** (step 235, then another officer's Promotions) |
| Officers › Guild History: search, kinds, counts, who brings members in, Their Record | passed | **to do** (steps 236, 237) |
| What members did, counted once each, in the record | passed | **to do** (step 239) |

## Release checklist, 0.35.0

| Case | Mock client | WoW Forever |
|---|---|---|
| A click on a name in the watch window targets them by the game's `/targetexact`, or targets and attacks | passed with a stand-in secure button that picks attributes as the game's code does | **unknown** whether the game runs the button's macro for Dawnwatch here, and whether `/targetexact` takes the whole name with its space (steps 225, 226) |
| A name out of reach: the game's "Unknown unit." left out, Dawnwatch's line once | passed (the stand-in says it in chat through the filters) | **unknown** whether the game says it in chat or on screen (step 227) |
| Shift, alt and right clicks are Dawnwatch's own and target nobody | passed | **to do** (step 228) |
| In a fight: holds still, names that come are listed and clickable after, nothing the game forbids is tried | passed (the stand-in fails a scenario on any forbidden call) | **to do** (step 229) |
| Scroll, size by the corner, kept; the Watch Window page's choices; free in fights with "Opens the Watch page" | passed | **to do** (steps 230-232) |
| KinFolk's records read (join dates, welcomes, rank changes, path ticks, officers' changes) and imported once by an officer for the guild | passed with a stand-in in KinFolk 0.18.36's layout (the user's guild's data read for its layout) | **to do** (step 220) |
| Two weeks in the guild from KinFolk's join on every member's Dawnwatch; Promotions shows the rest | passed | **to do** (steps 221, 222) |
| Guild anniversaries on News, Congratulate once, a chat line a day | passed | **to do** (step 223) |
| The import kept after KinFolk is gone | passed (sheets are Dawnwatch's saved data) | **to do** (step 224) |
| Links into chat: the game's own link, a chat line opened when none is, an item waited for, one too late or unknown | passed (the mock's `InsertLink` does nothing without an open line, as the game's) | **to do** (steps 214, 215): whether the server passes the game's own link on |
| Raid BiS: the raids' known loot and tier 1, the pick and the next 5, kept phase, `/dw guide raid/pre` | passed with the real data | **to do** (steps 213, 216, 217) |
| Crimson Hall's frame round the page, its top edge between the page's tabs and the page (0.39.3) | passed | **to do** (step 247) |
| Paths & Promotions (0.40.0): a click on a rank shows all of it (meaning, holders, how it is reached, where it leads, where it stands for the player); the request names the rank; only a next rank can be asked for; a branch is the member's pick; officers see the rank asked for | passed | **to do** (steps 248-250) |
| Raids & Events renamed Events & Loot (0.40.0), its old name still found | passed | **to do** (step 251) |
| Recruiting's Post for every rank that may invite (0.40.0): the officers' ads read only, posted with a click; only officers write, change, move and remove them | passed (the mock's `CanGuildInvite` answers per client) | **to do** (step 252): who the guild's rank settings let invite |
| Add a Member (0.40.0): no macro (the game refused /ginvite from one); the /ginvite line to type or copy; the game's "You have invited" answer counts as sent (request answered, recruit Invited); names suggested as typed (requests, recruits, prospects, the game's own) | passed (the mock refuses /ginvite and /gmotd in a macro, as the game did) | **to do** (steps 253, 254): whether the game's own names come (`C_AutoComplete`) |
| Message of the day (0.40.0): the /gmotd line to copy and send, no macro | passed | **to do** (step 255) |
| Add Member's Invite (0.40.2): the game's own Invite Members pressed by a secure "click" button over Dawnwatch's, the guild window opened first by the game's guild button, the name written into the game's box, the player's Accept; the line kept for a fight or a refusal; Guild Info opens the guild window by the game's button | passed (the mock refuses the Accept of a box an addon opened, and anything opened from a guild window an addon opened) | **to do** (step 257): whether this client lets a secure button press its Invite Members and guild button |
| Update notice from released copies (0.40.1): a copy from the release zip says so in its hello; older copies are told, an officer passes it on as `DV` | passed (the packer refuses a workspace marked as a release) | **to do** (step 256), once 0.40.1 is released |
| Wowhead's raid sets as guides with the raids (0.39.2): each set a choice, its items on the doll, the next by score, a guide kept per phase, scores over 100 for unconfirmed drops; the Princess rings' sides | passed with the real data | **to do** (step 246) |
| The player's race and its racials in the picks; only the side's races | passed (the mock's `UnitRace` answers as the game's) | **to do** (step 213): whether `UnitRace` gives the race's number here |
| Only the player's side's items: lists, picks, Find, PvP sets; a pick's version for the other side | passed | **to do** (step 218) |
| Tier 1 among the sets | passed | **to do** (step 219) |
| Paths: ranks by name, the player's path, two weeks, officers' words, the ready tick and filter | passed | **to do** (steps 201, 202, 204) |
| A request to the officers, the bell, Say No, the pause | passed | **to do** (steps 203, 206) |
| Promote by the game's `/gpromote` button, one rank a click, roster confirmation, two-rank steps | passed with a stand-in secure button | **unknown**: whether this client runs `/gpromote` from Dawnwatch's button (step 205) |
| The message of the day by the game's `/gmotd` button | passed with a stand-in | **unknown** (step 208) |
| The guild information drafted, the game's guild window opened; the game's news pinned | passed with stand-in news | **to do** / **unknown** whether this client has guild news (steps 209, 210) |
| Paths Setup, back to standard | passed | **to do** (step 207) |
| A rider's rough time on Calls and the banner | passed | **to do** (step 211) |
| Show unlearned: every recipe, by name or material, by profession and skill; planned | passed | **to do** (step 192) |
| Memory: the data addon loads on its first use only, the pages without it, the drop at login | passed (the mock counts loads) | **to do** (steps 193, 194): `/dw diag` and the game's own count |
| Loot history: the loot master's Gargul awards to the guild, raid, off spec, soft reserve, disenchant | passed with a stand-in Gargul written from its code | **unknown**: whether Gargul 8.1.5's events fire here as read (steps 195, 196) |
| A loot master without Dawnwatch: one raider writes it down | passed | **to do** (step 197) |
| Gargul's edit and take-back; an officer takes one out; Gargul's saved history taken in | passed | **to do** (steps 198, 199) |
| Raid tools and group runs gone, their saved data dropped once; LEADING for officers only | passed | **to do** (step 200) |
| Rally, Show on Map, Ride to Aid, Stand Down, Area Secured | passed | **to do** (steps 4-11) |
| A receiver in another zone sees the right pin | passed | **to do** (step 7) |
| The game's own waypoint shows on a zone map | simulated only | **to do**: the acceptance blocker if step 7 shows neither pin |
| Alive and dead callers send, with no attacker | passed | **to do** (steps 4, 14) |
| Releasing the spirit keeps the death site | passed | **to do** (step 14) |
| Reload, late login, repeats, expiry | passed | **to do** (steps 16-18) |
| No guild, no dispatch; nobody closes another's call | passed | **to do** (steps 10, 19) |
| Opening, closing and calling in combat | passed (nothing protected is used) | **to do** (steps 12, 13) |
| Messages go out at all on an ordinary realm | passed since 0.12.1 (the stand-in is one now) | **never yet**: until 0.12.0 nothing was sent. `/dw diag`: "Messages: sent N" with N above 0, and "Messages held by the game now: no" |
| Messages in open-world combat: sent or held | both paths passed | **unknown**: step 12 decides |
| Artisans: by name and by material, quantities, whisper | passed | own read **seen on disk** (full list, 41 recipes); the rest **to do** (steps 20, 21) |
| A partial read keeps earlier recipes | passed | **to do** (step 22) |
| Location sharing off by default, can be turned off, goes stale | passed | **to do** (step 23) |
| With Kinfolk and without | no stray globals, other prefixes ignored | **to do** (step 25) |
| Attacker and death-recap data | passed with stand-in data | recap names **readable** (from disk); in two days no recap name equalled a listed hostile player's, so the form of a player's name there is **unknown** |
| Camp range in yards | passed with stand-in data | **unknown**: `/dw diag` decides; limit off if unverified |
| A campfire lit reports itself with its grade; a kit made does not | passed with the numbers and names of an installed addon's list | **unknown**: which spell a kit's use reports (steps 26, 65) |
| A fire sat by is reported once, renewed, packed up when left | passed with a stand-in aura | **unknown**: the countdown aura is a lead (steps 61-64) |
| The draft counts enemies and picks the attacker; by hand overrides | passed | **unknown**: what the game hides in a fight (step 66) |
| The windows are the game's own parts; plain only where a part is refused (0.20.1: the Plain style is gone, Dark stone is the default, every saved style moved to it once) | passed with stand-in templates | **unknown**: how it looks (steps 75-78, 144) |
| The watch: threat, announcing and when it keeps quiet, the watch window | passed | **to do** (steps 81, 88, 89, 225-232) |
| The watch and the calls rest in battlegrounds, sanctuaries and the listed neutral towns | passed with stand-in place names | **unknown**: what the game names those towns and whether it says "sanctuary" or "pvp" of an instance (steps 90-92) |
| Sounds: each kind chosen, tested, switched off; sources; own files; the voice | passed with a stand-in that plays every sound | **unknown**: which of the game's sounds this client has data for (step 82) |
| Kill on sight: own list, the guild's ledger, twice-killed, the chat line by choice | passed | **to do** (step 84) |
| Sightings shared on the guild's and the group's channel | passed with a stand-in group channel | **unknown**: whether an addon message reaches a party here (step 85) |
| Wins counted from a dead target | passed with a stand-in unit | **unknown** (step 86) |
| TrueSpy's lists taken over | passed against a stand-in of its saved data | **to do** (step 87) |
| A character's whole name: hostile players, the player, senders | passed with stand-in units | **unknown**: the lead is another addon's notes and Dawnwatch's own saved data (step 79) |
| Nothing pops up in a fight; killed twice by the same player calls by itself; a death by creatures counts towards nothing; asked after a death only by choice | passed | the recap is **readable** (read from disk, 30 of 30 deaths); **unknown**: in what form it names a player, and whether it says what a source is (steps 14, 67, 67b, 67c) |
| An open call follows the count; the quiet question | passed | **to do** (steps 68, 69) |
| A call, a camp, the plan's shortfall said in guild chat at a click | sent, held back and refused paths passed | **unknown**: which path this game takes (step 70) |
| The plan: sums, breaking down, the farm list, found before, Ask Bank | passed with stand-in bags | **unknown**: whether bag counts are readable (steps 71-74) |
| The sidebar, every page for a member, an officer and a character without a guild | passed | **to do** (steps 1, 35) |
| Roster: ranks, notes, last online, sorting, card, private note, invite | passed with stand-in roster fields | **unknown**: the roster functions are a lead only (steps 28-30) |
| Mains and alts: own word only, chains, rings | passed | **to do** (step 31) |
| Guild chat: said from the page, refused, held back | all paths passed | **unknown**: step 32 decides which path this game takes |
| News from the roster, the game's sentences and the guild log, told once | passed | **unknown**: which sources exist here (step 34) |
| Officers by rank position; forged settings, profile, notices refused | passed | **unknown**: rank position is a lead only (step 35) |
| Notices and profile on Home and Board | passed | **to do** (step 36) |
| Polls, and polls kept to officers | passed | **to do** (steps 37, 38) |
| Events and sign-up, own time zone (guild events only since 0.31.0) | passed | **to do** (step 39) |
| Crafting requests from Artisans, taken, done | passed | **to do** (step 40) |
| Coverage: thin recipes, nobody yet, unmet requests | passed | **unknown**: whether the game lists recipes not learned (step 41) |
| Bank read tab by tab, told to the guild, fetched by a latecomer from one holder | passed with a stand-in vault | **unknown**: whether the game answers an addon's request for a tab (steps 42, 43, 46, 47) |
| Bank requests: officers answer, member forgeries refused | passed | **to do** (steps 44, 45) |
| A 0.6.0 client beside 0.7.0 | decoder tested | **to do** if anyone still runs 0.6.0 (step 48) |
| OpenMap: pins on the stitched map, the menu switch, the glide | passed against a stand-in written from its API file | **to do** (steps 57, 58) |
| Pins in a fight keep their frame levels | passed | **unknown**: whether the game restricts them at all (step 58) |
| TrueSpy: kill-on-sight marks, records, its window | passed against a stand-in of its saved data | **to do** (step 59) |
| KinFolk: its known recipes in Artisans, never sent on | passed against a stand-in of its saved data | **to do** (step 60) |
| DawnwatchAPI: copies only, callbacks, nothing sent | passed | no addon uses it yet |
| Every page and button with none of the other addons installed | passed | **to do** (any guildmate without them) |
| Versions page, the version on CurseForge told, the update line at login | passed | **to do** (steps 121, 122) |
| Attunements without Attune, from guildmates' words | passed | **to do** (step 123) |
| The sidebar's and the tabs' tooltips: every page described, only the player's own pages, counts | passed | **to do** (step 124): how they look |
| The game's waypoint goes with the call or camp it points at | passed | **reported broken in 0.18.3** by two guildmates; fixed, **to do** (step 125) |
| A dropped profession leaves the player's and guildmates' lists | passed | **reported broken in 0.18.3** by a guildmate; fixed, **to do** (step 126) |
| Roster marks beside names; icons on Plan, farm list, Gear | passed (sketches) | **to do** (step 127) |
| Item links in the window's guild chat open; a crafter's whisper carries links | passed | **to do** (steps 128, 129) |
| Ads in channels: shared texts, Post, asked twice, drafted when refused, a channel not open | passed | **to do** (steps 130, 131): whether the game takes a channel line from an addon's click |
| Prospects: /who per click, the game's form, kept lightly, dropped when in a guild, whisper, recruit, hide | passed with a stand-in /who | **unknown**: whether `SendWho` answers an addon's click here, and how the game's who window behaves (steps 132, 133) |
| Welcome: a link in chat on a join, one click, once, own line, officers' whisper, switched off | passed | **to do** (step 134) |
| J and Shift+J, over KinFolk's J, given back, never in a fight | passed with stand-in bindings ("the newest wins") | **unknown**: which addon's temporary binding wins here (steps 135, 136) |
| The Post page's editor (0.19.1): a box of several lines, Enter saves, typed text waits, Undo, Move, Copy, Insert {guild} | passed | **unknown**: how the game's box of several lines takes Enter and a paste (step 137) |
| The Vault (0.20.0): slot by slot as the game's bank window, told as `BV` beside `BS`, asked for from a slot | passed with a stand-in vault | **seen** in part (the user, 2026-12-01): items drawn, the tooltip showing only at a slot's rim (mended in 0.20.1); where items sit and asking **to do** (steps 138, 139) |
| Bankers by rank name; one open request an item; no more than the bank holds | passed | **to do** (steps 139, 140) |
| KinFolk 0.18.30's bank (layout, list, requests) and recipes read from `community` | passed with a stand-in shaped as the saved data on disk | **to do** (steps 141, 142) |
| Tooltips anywhere on what carries them (0.20.1): icons let the mouse through; members' read-only boxes keep theirs | passed: the stand-in gives the mouse as this client does and points at every tooltip on every page | **to do** (step 143) |
| The Christmas look (0.21.0): 1 December to 6 January, on with snow, without it, off; moves only while the window is open; takes no mouse; follows the window's width | passed (pictures drawn by the harness) | **seen** (the user, 2026-12-02, from the game after a restart: "it looks good"); the switch, resizing and frame rate **to do** (steps 146, 147) |
| Santa's sleigh (0.22.0): the game's reindeer (15903) and Great-father Winter (13369) by display number, a drawn sleigh, every 10 to 30 seconds, never before the models are there, lower where the screen ends | passed with stand-in scenes (no models are drawn there) | **unknown**: whether the scenes show the models as placed, which way they face, how the reins meet them (steps 148-150) |
| Chat lines by kind (0.23.0): six kinds, each to the main tab, a tab by its name, or nowhere; answers in the tab in front; a closed or renamed tab falls back to the main one; the combat log never offered; the page row fits the window | passed | **to do** (steps 151-153) |
| Quiet calls while busy and the bell (0.24.0): seven busy moments with their switches; no banner or warning while busy, the bell has the call, its banner after a window closes or a fight ends; the bell's clicks, count, tooltip and drag; reminders of requests in the six capitals and at the bank, of bank requests for officers and bankers | passed | **to do** (steps 154-158) |
| The bank reaches everyone (0.24.1): an ask once after login, an ask on hearing newer tabs, one ask for all behind, nothing to whoever is up to date, an ask just after a reading answered once the minute passes | passed | **to do** (steps 159, 160) |
| Gear enchants and 3D model (0.25.0): 280 enchant names from this build's tables, which slots take one, "no enchant" from level 60, the count; the model as yourself, a guildmate in sight, anyone's gear on yours; turning, zoom, Reset, Sheathe | passed (the model a stand-in that keeps what it was told) | **to do** (steps 161-164) |
| Add Member (0.25.1): for everyone at the hub's bottom right; Invite to Guild as the game's secure button running /ginvite (never the addon's own call, which this client refuses); its macro set out of combat only, one action a click on the release; the window shut in a fight; requests of those who cannot invite on the bell and the Invites page of those who can; an officer's no only; joining closes it; recruits invited the same way | passed (the mock refuses the addon's call and any change to the secure button in a fight) | **to do** (steps 165-168): whether the secure macro and the name with a space invite in this game is unproven |
| Gear Guide (0.27.0): the data in the addon (28 specs, 5169 items, 191 sets); the spec from the talents; each guide's picks on the doll and the model, a stand-in where the guide names nothing; a slot's lists (the guide's own, the next 10 by score, PvP); Find by name with the class's rules; marks (worn, bags, bank, makes it, wears it); sets with a version per role; loadouts (new four ways, put, two-hander, rename, copy out, paste in, refused lines, two-click delete, 20 at most); totals; the Gear page's marks | passed (talents, stats and names from the mock) | **to do** (steps 169-175): talents, model, stats' labels and the names' arrival are unproven |
| Layout B and Find (0.28.0): every page in its section and order; the groups' names; LEADING folded for members, kept, the section on screen shown, what waits counted on the name; Find (names, old names, /dw words, sections, what a page holds, a whole name first, officers' pages for officers only), Enter, Escape, a click, the list closing; Go To with headings; the old /dw words; the band's name clear of Go To and Find | passed | **to do** (steps 176-180): the keyboard in the box, the sidebar at the game's font |
