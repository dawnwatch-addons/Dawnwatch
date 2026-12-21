# Findings: WoW Forever client, build 1.60.1.70862 (as first read, 2026-11-09), then 1.60.1.70888 (seen 2026-11-11), now 1.60.1.70959 (seen 2026-11-17, mirror refreshed to match)

Every claim is filed under how it was established. Move items up as the probe confirms them.

- **Observed in-game**: seen on this client while it ran.
- **Found on disk / in client source**: read from the install, or from Blizzard's UI source for
  this exact build (`refs\wow-ui-source`, `version.txt` = `1.60.1.70862`). Paths below are relative
  to `refs\wow-ui-source\Interface\AddOns\` unless they start with a drive letter.
- **Still unverified**: a lead from public docs or inference. Each has a way to settle it.

Last updated: 2026-11-09 (before the first `/wfprobe` run).

## Observed in-game

Nothing from the probe yet. The entries below were recorded on this client by BugGrabber before this
session (`WTF\Account\<account>\SavedVariables\!BugGrabber.lua`, 17 distinct errors). They are real
runtime behaviour of this build, captured during normal play.

| Recorded error (shortened) | Count | What it shows |
|---|---|---|
| `NPCTime.lua:93: bad argument #1 to 'UnitGUID' (... Secret values are only allowed during untainted execution for this argument.)` | 15,792 | Addon code cannot pass a secret unit token to `UnitGUID`. Traced in [example-NPCTime.md](example-NPCTime.md). |
| `IceHUD/libs/LibRangeCheck-3.0/LibRangeCheck-3.0.lua:4081: attempted to index a table that cannot be indexed with secret keys` | 126,616 | A secret value cannot be used as a table key. |
| `TrueSpy/Core.lua:168` and `TrueSpy/Detect.lua:17`: same "secret keys" error | 1,812 / 141 | Same rule. |
| `TrueSpy/Detect.lua:416: attempt to index local 'text' (a secret string value, while execution tainted by 'TrueSpy')` | 122 | A secret string cannot be indexed (no `text:find(...)`). |
| `attempt to perform numeric conversion on a secret number value (execution tainted by 'KinFolk')` | 9 | No arithmetic or `tonumber` on secret numbers. |
| `Blizzard_Menu/Menu.lua:2023: attempt to perform boolean test on a secret boolean value (execution tainted by 'KinFolk')` | 1 | Taint spreads: Blizzard code fails when running tainted by an addon. |
| `Blizzard_DamageMeter/DamageMeterEntry.lua:535: attempt to compare field 'specIconID' (a secret number value, while execution tainted by 'AtlasLootClassic')` | 12,172 | Same: an addon tainted Blizzard's damage meter. |
| `[ADDON_ACTION_BLOCKED] AddOn '<X>' tried to call the protected function '<f>'` for KinFolk, Bagnon (`PutItemInBag`), Questie (`SendChatMessage`, `Button:SetPassThroughButtons`), RXPGuides (`RXPTargetFrame:StartMoving`), MikScrollingBattleText (`Reload`) | 1-2 each | Protected-function blocking is active, and `SendChatMessage` can be protected here. |
| `Questie/Modules/QuestLinks/Link.lua:338: attempt to index local 'dropStart' (a nil value)` | 1 | Ordinary bug. |
| `Lueur/NodeScan.lua:784: 'for' limit must be a number` | 34 | Secret-value bug, not an ordinary one. The recorded locals show `points = <secret number>` returned by `GetNumPoints()` on another addon's frame (`PlaterAuraContainer41ExtraIconRow`), and `type(points)` evaluated to `"number"`. So: `type()` reports the hidden type of a secret, and a numeric `for` over a secret limit fails with this message. Fixed in Fleur, our own build of that addon, see [fleur.md](fleur.md). |

Observed on 2026-11-10 in the locals BugSack recorded for the `NPCTime.lua:93` error (pasted by the user, count now 17,586):

- `GameTooltip:GetUnit()` handed addon code a **secret string for the name and for the unit token** of a world-cursor
  tooltip (stack: `GameTooltip.lua:1011 SetWorldCursor`).
- **A plain truth test on a secret string does not raise**: `if not unit then return end` (line 91) ran with
  `unit = <secret string>`, and only `UnitGUID(unit)` on line 93 failed. (A test on a secret *boolean* does raise, see the
  table above.)
- `isClassic = true` in that addon, so `WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE` holds at run time, as the client source says.

Reported by the user on 2026-11-10 after installing SongCompass (their words, not a diagnostic): "it works good in open world
but it seems to dissapear inside of dungeons". SongCompass hides when `GetPlayerFacing()` gives it no usable number, so
this points to the facing being withheld inside instances on this client. Whether it comes back as nothing or as a
secret value is not known yet (`/songcompass diag`, line "Facing:", tells).

Observed on 2026-11-10 around 20:46 (the user: "now there are green squares on the compass for everything"), with the cause
read from file times: the game had last reloaded at 20:04:37 and was still running the addon from `Interface\AddOns\SkyCompass`,
and that folder had been removed at 20:13:58 when the addon was renamed. **A running client loads an addon's images from disk
when it needs them, so removing (or renaming) the folder of an addon that is still loaded turns its textures into the
missing-texture green square.** The Lua keeps running from memory. `/reload` ends it by loading the folder that is there now.
Rule for this workspace: after removing or renaming an installed addon folder, say "/reload now" in the same breath.
The same evening supports one more thing indirectly: the client was started at 17:41 (`Logs\gx.log`), the SkyCompass folder
was created at 19:26, and after the `/reload` of 19:30 the user reported it "works good", with no green squares until the
folder was removed. So images in a brand-new addon folder do load after a `/reload`, without restarting the game.

Observed on 2026-11-10 from file times and the error log, with the user's words (SongCompass 1.6.0): the game process had been
running since 17:41:41 and was never restarted. Version 1.6.0, which adds two Lua files to the TOC and eighteen images to a
folder the client had already loaded, was copied in at 22:22. The saved settings written at 22:30:56 still lacked every 1.6.0
setting, and those written at 23:03:25 had them all, so 1.6.0 ran from the reload of 22:30 to 23:03. `!BugGrabber.lua`, written
at 23:03:25, holds no entry that names SongCompass, and during that session the user asked to "remove the large circular
animations". **So a `/reload` is enough for Lua files newly listed in a TOC and for image files newly added to a loaded addon's
folder; no restart was needed. And a `Rotation` animation group does turn a texture on this client** (the user saw the round
ornaments turning; indirect, no screenshot).

Observed on 2026-11-11 from file times, the error log and the user's words (SongCompass 1.7.0, deployed 00:12): the settings
saved at 00:27:09 carry 1.7.0's keys, so that version ran in between, and the user wrote of the swinging movement, the curved
bar and the ship's compass "im really liking all of them". `!BugGrabber.lua`, written at the same second, names SongCompass
nowhere. **So `Texture:SetRotation`, `FontString:SetRotation`, `Texture:SetVertexOffset` and `Frame:CreateLine` with its three
setters run on this client without error.** Not confirmed in words: which way a positive rotation turns.

**Observed in-game on 2026-11-11: the first `/songcompass diag` pasted back** (SongCompass 1.9.0; the paste was cut off in the
category table, so its last lines, among them "Height:", are not known):

- `Client: 1.60.1 build 70888, interface 16001, project 18, Lua 5.1`. The client had moved from build 70862 to 70888; the mirror
  in `refs\wow-ui-source` was refreshed to 70888 the same hour (`.\wf.ps1 refs`), and is an exact match again.
- `Secret values on this client: yes`.
- `Facing: 4.180 rad, heading 120.5 (SE)`, outdoors and **in combat**: `GetPlayerFacing` gives a plain number there.
- `World position: available, continent or instance id 0`, `Map: 1434, world conversion ok (id 0)`, map coordinates given.
- Every function the compass looks for was found except a camera direction; no event it registers is unknown.
- `Group and target ok, 4 found` in a party: **`UnitPosition` answers for party members outdoors.**
- `Quests ok, 12 found`, `Questie ok, 38 found`: the game's quest points and Questie's icon tables are read as written.
- `Markers placed: 12 of at most 12 (group 4, questie 34, turnin 5)`: 43 candidates for 12 places, 34 of them Questie objectives.

Also observed: the installed addons `NPCTime`, `Questie` and others register slash commands through
`SlashCmdList` and run on this client, and `Wow.exe` was launched by `Battle.net.exe` with `-uid wowf`.

Observed on 2026-11-09 from what the client saved (no probe report yet):

- **`/reload` discovers a brand-new addon folder.** Fleur was installed at 17:50 into a client running since 16:48; after the
  `/reload` of 17:57 it loaded and ran (its SavedVariables were rewritten at the next reload, 18:05, with changes only its own
  code makes). No restart was needed. New addons are enabled by default.
- **SavedVariables are written only for addons that were loaded**, and a file copied to `<NewName>.lua` beforehand is read as
  that addon's saved variables (this is how Fleur took over Lueur's settings).
- **Plater records other addons' CVar writes and replays them.** `Plater.lua:1597-1599` lists `SoftTargetIconGameObject`,
  `SoftTargetInteract` and `SoftTargetNameplateInteract` among the CVars it stores; it hooks `SetCVar`/`C_CVar.SetCVar`
  (`Plater.lua:2681-2686`) and re-applies its stored values 0.2 s after `VARIABLES_LOADED` (`Plater.lua:2671`, `1701-1727`).
  Its saved profile on this account names `Interface/AddOns/Fleur/Fleur.lua:277` as the last writer of all three and holds the
  values Fleur wrote at logout (`NameplateInteract 0`, `IconGameObject 0`, `Interact 3`). Any addon that manages those three
  CVars shares them with Plater whether it wants to or not.
- `GetLootSourceInfo` exists and returns readable GUIDs for a looted world object (Fleur recorded object 3695 from it).

Observed with `/wfprobe soft` (probe 0.2.0, two 20 s watches, 18:12 inside an instance and 18:31 outside; Fleur and Plater loaded):

- **The game does designate world objects as the interaction target** with mouse and keyboard: `UnitIsGameObject("softinteract")`
  true, `UnitIsInteractable` true, `UnitIsInInteractRange` true or false with distance, while `UnitExists` stays false for an object.
  Settings at the time: `SoftTargetInteract 3`, `Range 15`, `Arc 2`, `NameplateInteract 1`, `IconInteract 1`, `IconGameObject 0`.
- **That object never had a nameplate**: `C_NamePlate.GetNamePlateForUnit("softinteract")` was nil in every snapshot of both
  watches, while units around did get plates (`C_NamePlate.GetNamePlates()` went from 0 to 7). This is why the glow does not show:
  it is drawn on that nameplate.
- **`SoftTargetIconGameObject` read 0 both times**, although Fleur sets it to 1 whenever it wants a nameplate (and re-checks
  every 0.12 s). Explained by the third watch, below.
- **Third watch (probe 0.3.0, 20:56, a Peacebloom, `GameObject` #1618; Fleur and Lueur both disabled on that character):**
  `C_CVar.SetCVar("SoftTargetIconGameObject", "1")` raised no error and returned true, and the value read back at once was
  still `"0"`; the same through the global `SetCVar`. The two writes produced four `CVAR_UPDATE` events for that setting, in the
  order `"0"`, `"1"`, `"0"`, `"1"`. `C_CVar.GetCVarInfo` flags it as stored per account, not locked, not secure, not read-only
  (`SoftTargetInteract`, `SoftTargetInteractRange`, `nameplateGameObjectMaxDistance`, `nameplateMaxDistance` are flagged secure).
  The herb was the interaction target (`Cursor Crosshair_GatherHerbs_64`), in range, and had no nameplate.
  So the client accepts the write and **something sets it back inside the same call**: a `CVAR_UPDATE` handler that writes 0
  explains both the instant read-back and the order of the events (its nested event reaches later listeners before the outer one).
- **What sets it back (found on disk):** the installed addon **Max_Camera_Distance v11.1** (all files dated 2026-11-07 23:27).
  It lists `SoftTargetIconGameObject` among the CVars it manages (`Core.lua:305`, `Functions.lua:118`) and its `CVAR_UPDATE`
  handler writes its own profile value back whenever the setting differs (`Functions.lua:3609-3615`,
  `desired = db.softTargetInteract and 1 or 0`). Its option is "Soft Target Interact Icons" (`/mcd`, Advanced Settings, Visual
  Utility; `Config.lua:1462`), default off because the CVar's default is 0 (`Database.lua:140, 289`); its saved profiles are
  empty, so every character is on that default; it keeps one profile per character. It is enabled on the character used.
  Its own comments say that on Forever `CVAR_UPDATE` is delivered from inside `SetCVar` (`CVarGuard.lua:130`, `Core.lua:601`).
  `SKTools\Fishing.lua:390` also sets this CVar to 1, but only while its fishing mode is on, and does not put it back.
- **Confirmed by the user in game (about 21:10):** with Fleur enabled and that option ticked, the glow shows on herbs again.
  (Reported, not probed: no `/wfprobe soft` run was made afterwards, so the nameplate itself is inferred from the glow.)
- **Identity is secret inside the instance, readable outside.** Inside: name and GUID secret, `C_Secrets.ShouldUnitIdentityBeSecret`
  true, `PLAYER_SOFT_INTERACT_CHANGED` carries secret GUIDs, and `ADDON_RESTRICTION_STATE_CHANGED(0, 1)` fired during the watch.
  Outside: name `"Wooden Chair"`, GUID kind `GameObject`, object number 656753.
- `SetUnitCursorTexture(texture, "softinteract", nil, true)` returns true and leaves a texture whose `GetTexture()` is a name,
  not a file number: `"Cursor Crosshair_Interact_64"`, or `"Cursor Crosshair_UnableInteract_64"` out of range. `GetAtlas()` is nil.
- Blizzard's own code for this flavor manages the same settings: `Blizzard_Gamepad\Core.lua:1-46` sets temporary values for 23
  targeting CVars in gamepad mode (among them `SoftTargetIconGameObject 1`, `SoftTargetNameplateInteract 0`) and removes them in
  mouse-and-keyboard mode; the options panel's "Interact Key Icons" (`Blizzard_SettingsDefinitions_Frame\Accessibility.lua:175-221`)
  sets `SoftTargetIconGameObject 1` only for "Show All".

### SongCompass, 2026-11-11 (said by the user, and read from the saved settings)

- **Said by the user after 1.16.0 and 1.17.0 (evening of 2026-11-11, not probed):** "all markers ahve been super smooth and nice
  looking", with one exception : markers that are "close and moving (like party members running directly next to or in front of
  you)" are "really jumpy still". That is the first word from the game on the per-frame tracking of 1.16.0, and the reason for
  what 1.18.0 does with units that are close.
- **Read from disk (saved variables written 20:19):** 1.17.0 had been loaded ; the user had switched off Questie's creatures to
  kill and creatures that drop an item, left "only what is in your zone" off, and changed overlapping markers from hidden to
  faded.

### SongCompass, 2026-11-12 (said by the user)

- **Said by the user (not probed):** "the grave icon on the traditional (ingame) icons looks to wide(fat)". That is the corpse
  marker with the game's own images, the atlas `poi-graveyard-neutral`. Until 1.19.3 the compass drew every image of the game's
  into a square, so an image the game made taller than wide came out fat. **Not verified : the size the game gives for that
  image.** `/songcompass diag`, line "Image shapes:", says it since 1.19.3 ; if the gravestone is not named there, the game
  gives it as square or hides its size, and the cause is another.

### SongCompass, 2026-11-14 (said by the user)

- **Said by the user (not probed):** "the fade fix when party members are clsoe works for party members, but not quests or
  anything else." Two things in it. First word from the game on what 1.18.0 does with units that are close : the fading works
  for group members. And the wish for the same with every other marker : until 1.19.4 a place was drawn in full however near, on
  purpose. 1.19.5 fades every marker that has a place. **Not yet seen in the game : 1.19.5 itself.**

### SongCompass, 2026-11-21 (a comment on its CurseForge page, a screenshot, the saved settings)

- **The page is live on CurseForge** : the user pasted a comment from it, written about 2026-11-18 by someone else, and their
  own reply as "Tabrune, Author". Which version is offered there was not seen.
- **Said by that commenter (not the user ; nothing of theirs was seen but the words) :** "the background doesn't follow the
  curve when I set it to be curved, and can't be made invis/fully transparent, so can't use the curved option".
- **Read from disk :** the user's screenshot `WoWScrnShot_111926_163229.jpg` (5120 x 1440) shows 1.19.5 with the curved bar
  (width 800, curve 15, scale 1, locked, own theme with background opacity 0.3) : the band lies on the curve from end to end,
  ticks, letters and markers on it. So `Texture:SetVertexOffset` on a plain-colour texture does bend it in this client, and
  1.19.5's place markers were on screen. The saved settings (written 2026-11-20 19:06) say `status.version = "1.19.5"`.
- **Simulated :** the only piece that stays straight and as wide as the bar on a curved bar is the handle's light band, out
  while the compass is unlocked or the game's Edit Mode is open ; no setting changes it. Fixed in 1.19.6. **Not confirmed :**
  that this is what the commenter saw. If they still see it locked, ask for a screenshot and `/songcompass diag`.

### Dawnwatch, 2026-11-20 (read from the disk ; nothing said by the user)

- **Read from disk :** the saved variables written at 13:10 hold Dawnwatch 0.6.0's data, schema 1 (deployed at 10:42
  that day). The character's file : one profession record with `full = true` (Alchemy, skill 241 of 300, 41 recipes,
  each with a name and materials) ; 34 entries under `watch.players`. The account's file : the guild's tables, the
  player's own recipes mirrored into `artisans`, 41 entries in `recipeBook`, an empty self-check (`/dw diag` was not
  run). `!BugGrabber.lua`, written the same minute, names Dawnwatch nowhere. No name from these files is recorded here.
- **What that shows :** the addon loads and both kinds of saved variables are written ; `C_TradeSkillUI.GetAllRecipeIDs`
  exists and answers on this client (a read is marked full only when that list was the source), and `GetRecipeInfo`
  and `GetRecipeSchematic` give names and materials ; a hostile player's name, read from target, mouseover or
  nameplate, is not always hidden.
- **What it does not show :** anything about guild messages (no other guildmate's data is in the file), the map,
  the windows, or what the self-check would print. Whether the full list also names recipes not learned is not
  known : 0.6.0 kept learned ones only.

### Dawnwatch, 2026-11-22 (said by the user, from the game)

- **Said by the user**, the first word from the game about Dawnwatch (0.10.0, deployed 2026-11-21 17:49) : "now
  the addon pops up to ask if i want to make a rally innappropriately, during combat, its very annoying. if
  anything it should just spawn a call after dying to same person twice".
- **What that shows :** 0.10.0 loads and runs. Its offer "... Call the guild for backup?" is raised from one
  place only (`UNIT_COMBAT` for the player with "WOUND", or the start of combat a moment after it, and a
  hostile player counted in view), so that event reaches addon code in a fight ; and at that moment the client
  either said a hostile player was aiming at the player, or would not say while it counted at least one hostile
  player's nameplate, target or recent sighting. A frame of the DIALOG strata shown by addon code appears in
  combat.
- **What it does not show :** which of those two it was ; whether a hostile player really was fighting the user
  ("inappropriately" may mean the fight was theirs to handle, or that only creatures were on them) ; anything
  about messages, the map, camps or the plan. Not asked : the answer changes nothing in what was decided.
- **What was done :** 0.10.1. The offer in a fight is gone ; nothing of Dawnwatch's asks or stays on screen in a
  fight ; killed twice by the same hostile player sends the call (`docs\dawnwatch.md`, "What Dawnwatch does by
  itself"). `/dw diag` has a line "Last death" that says how many were known to be on the player.
- **Said by the user, later the same day :** "it was popping up even during npc deaths sometimes".
- **Read from disk after that** (the two saved-variable files of Dawnwatch and the error catcher's, written by
  0.10.0 before 0.10.1 was loaded ; counts, shapes and times only, no name printed or recorded) :
  - Settings : `deathOffer = "always"`, `attackOffer = true`. So 0.10.0 asked after **every** open-world death,
    creature or player. That is the pop-up at "npc deaths".
  - 30 deaths remembered, the 20 newest with 0.10.0's count of hostile players about : 0 at four of them, 1 to 11
    at the rest. An aimer known at 2 of the 20. **So in a fight this client seldom lets an addon see who aims at
    the player**, and 0.10.0's offer in a fight mostly came from its other path ("the client will not say, and a
    hostile player is in view") : in a crowded zone that is most fights with creatures.
  - **The death recap is readable** : every one of the 30 deaths has `recap = true`, which 0.6.0 to 0.10.1 set only
    when `C_DeathRecap.GetRecapEvents()` (no id) gave at least one event with a readable `sourceName`, 0.6 s
    after `PLAYER_DEAD`. But at none of the 30 did the killing blow's name equal a listed hostile player's (no
    death was ever counted against anyone), though some of those deaths had up to 11 hostile players about. So
    either every one was a creature's kill, or the recap writes a player's name in another form than `UnitName`
    does. Not known which.
  - 212 hostile players on the Watch list, 195 seen in the last 30 hours. They are players : nine classes, the
    races Undead, Orc, Tauren, Troll and "Windshaper Skyborne" ; 167 with class and race, 45 with neither (36 of
    those by nameplate), none with a class and no race, which is what a creature would show. Seen by nameplate
    137, mouseover 53, target 22. "First blow" worked out for 76 : you 25, them 2, unknown 49.
  - **Names.** All 212 listed names are one word. The player's own name from `UnitName("player")` is one word
    (0.6.0's self-check). Guild chat senders (300 lines) and guild news (162) are two words. The character's
    folder under `WTF` is one word with a hyphen. So `UnitName` gives the first name only here, or gives
    "First-Last" and `Util.Name` cuts it at the hyphen (it was written to cut a realm off) : not known which.
    Either way Dawnwatch knows hostile players, and the player, by first name, and guildmates in chat by both.
    Two players with one first name would be one to it.
  - `DawnwatchDB.told.campAuto` is set : in 0.10.0 a camp reported itself at least once (a campfire cast or the
    sitting countdown was recognised). Which of the two, and which spell, is not on disk.
  - The error catcher kept 47 errors over those sessions ; none names Dawnwatch.
  - The one saved self-check is 0.6.0's, 52 hours old : "Messages held by the game now: yes (out of combat)",
    "sent 0, received 0, taken 0, waiting 2", no guildmate answered. The character's own name "as the game gives
    it on the channel" was never learned (`me` is unset), which happens when the player's own hello comes back
    under another name than `UnitName` gave ; so either it came back under the same name, or never. **Whether
    one Dawnwatch message has ever gone round the guild channel on this client is not known.**
- **What was done with it :** 0.10.2. "Killed twice" rests on the recap ; each death keeps what its recap gave
  as numbers (`death.rc` : blows, by players, by creatures, by pets, hidden, how many names were on the list,
  the longest name in words, whether the client said what a source is, the newest blow's age), so the next
  reading of the disk settles the form of a player's name and whether the recap is the death's own.

### Dawnwatch, 2026-11-22, evening (said by the user ; two of their screenshots read)

- **Said by the user**, having seen the hub in the game : "it looks kind of square, basic, made by AI. we need
  something that uses blizzard textures, frames buttons,etc but maintains our style". So the windows of 0.10.x
  were drawn by the game as built (flat colour, one-pixel lines) : they open and show.
- **Read from the user's `Screenshots` folder** (two files of 2026-11-21 and 2026-11-22, 5120 x 1440 ; no name
  from them is recorded here) : the game's own art on this client is the retail engine's with classic-style
  frames ; the addon TrueSpy's small list window stands at the bottom left with two hostile players in it,
  each under **two names** (first name and surname), a level and a class. No window of Dawnwatch is in either.
- **What that decided :** 0.11.0, the windows made of the game's own parts ; and whole names (below).

### Dawnwatch, 2026-11-22, night : nothing was ever sent (found from the user's report of two names)

- **Said by the user :** "theres a bug where its showing 'song' and 'song sky' as two seperate characters".
- **Read from disk** (written minutes before, by the session that ended when the game was restarted for
  0.12.0 ; shapes and counts only) : the guild's recipe catalog holds one entry, under a one-word key : the
  player's own recipes under their first name, as 0.6.0 to 0.10.2 kept them. With 0.11.0 the player is known
  by first name and surname, the catalog gets a second entry, and one character shows as two crafters.
- **Found in client source, looking for why the player's channel name was never learned :**
  `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` is documented "Returns false if addons are allowed to
  send outgoing chat messages. This is controlled on a realm-by-realm basis (tournament realms allow it), and
  the ability for addons to receive comms is controlled separately." (`ChatInfoDocumentation.lua:11-13`). The
  game's own code asks it once, to decide whether to load its cooldown broadcaster
  (`Blizzard_Game\Mainline\EventImplementation.lua:921`). `C_ChatInfo.InChatMessagingLockdown` is the other
  question : "Returns true if API security restrictions regarding chat messaging are in effect" (`:293-295`).
  The installed addon KinFolk, which the guild uses and which does send, asks only the second.
- **What that means :** Dawnwatch asked both and held every message when either said yes
  (`Compat.MessagingHeld`, 0.6.0 to 0.12.0). On this realm the first says "restricted" all the time : 0.6.0's
  saved self-check reads "Messages held by the game now: yes (out of combat)" and "sent 0, received 0, taken
  0, waiting 2". **So Dawnwatch never sent one addon message here**, in any version : no call, camp, recipe
  list or sighting left the user's computer. That is also why the player's name as the channel gives it was
  never learned from an echo, and why no guildmate's data is in the file. Every earlier line of this file and of
  `docs\dawnwatch.md` that says something "is told to the guild" was true of the test stand-in only, which
  answered "not restricted" by default.
- **What was done :** 0.12.1. Only the passing lockdown holds messages ; the send's own answer decides the
  rest ; the stand-in is an ordinary realm (restricted) unless a test says `tournament` ; the self-check prints
  the two answers on two lines. And for the two names : the first-name entry is removed once the roster is
  read ; an echo under the first name alone does not rename the player ; `Roster.Canon` reads a sender named by
  first name as the one guildmate whose it is.
- **Not known still :** what `SendAddonMessage` answers here ; in which form the sender of an addon message
  arrives ; whether messages are held in a fight. All of it will happen for the first time with 0.12.1.

### SongMacros, 2026-11-20 (read from the disk ; nothing said by the user)

- **Read from disk :** the game process had been started at 08:52 that day, after the deploy of 2026-11-18, so it had
  every file of 2.1.0. The saved variables written at 13:10 hold, for one druid, `ran = true` and 18 texts under
  `made` (Bear, Cat, Decurse, FF, Heal, Lacerate, Maul, NoForm, Poison, Prowl, Rake, Regrowth, Rejuv, Rez, Shred,
  Swipe, Taunt, Travel), nothing under `off` or `own` ; the account-wide file holds an empty `own`. `!BugGrabber.lua`,
  written the same minute, names SongMacros nowhere.
- **What that shows :** `CreateMacro` from an addon works outside a fight on this client ; the saved variables of
  both kinds are written ; the spellbook answers (Lacerate, a talent, is written only when the spellbook has it).
- **What it does not show :** whether a macro does what it says when pressed (the `[@mouseover]` question stays
  open), how the window looks, anything about another class. Moonfire, Roots and Innervate are not among the 18 :
  not ticked, or shown as "not learned" ; which of the two is not known.

## Found on disk / in client source

### Install
- Running client: `G:\World of Warcraft\_forever_\Wow.exe -launcherlogin -uid wowf` (parent `Battle.net.exe`).
- `G:\World of Warcraft\_forever_\.flavor.info` = `wowf`; `G:\World of Warcraft\.build.info`: version `1.60.1.70862`, product `wowf`.
- `Wow.exe` file version `1.60.1.70862`, valid Authenticode signature from Blizzard Entertainment, Inc.
- `Logs\gx.log` identifies the engine as `World of Warcraft Retail x86_64 1.60.1.70862`.
- `Interface\` contains only `AddOns\`. No FrameXML or `BlizzardInterfaceCode` export exists on disk.
- SavedVariables: `WTF\Account\<account>\SavedVariables\<AddOn>.lua` (CRLF, unindented, arrays as `"value", -- [n]`).
- BugGrabber and BugSack are installed. `!BugGrabber\BugGrabber.lua:573-574` replaces the error handler, so
  Blizzard's error window does not pop up while it is enabled. `/bugsack` opens the list (`BugSack\core.lua:277`).

### Flavor identity
- `Blizzard_ProjectConstants\ProjectConstants.lua:1-2`: `WOW_PROJECT_MAINLINE = 1`, `WOW_PROJECT_CLASSIC = 2`.
- `Blizzard_ProjectConstants\Camelot\ProjectConstants.lua:1-2`: `WOW_PROJECT_CAMELOT = 18`, `WOW_PROJECT_ID = WOW_PROJECT_CAMELOT`.
  So on this client `WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE`, and `WOW_PROJECT_ID ~= WOW_PROJECT_CLASSIC`.
- `Blizzard_GlueParent\Mainline\GlueParent.lua:193`: "WOW_PROJECT_CAMELOT is only defined when the camelot game type is loaded."
- No `WOW_PROJECT_FOREVER` exists in Blizzard's code for this build. One installed addon references it.

### TOC handling
- Game type token is `camelot`: 406 TOC lines in Blizzard's addons name it in a load condition (259 allow, 147 exclude).
  The word `forever` appears in none of Blizzard's 350 TOCs.
- `camelot` belongs to the `mainline` family: lines such as `Blizzard_ChatFrame\Blizzard_ChatFrame.toc:26`
  (`Mainline\ChatConfigFrameOverrides.lua [AllowLoadGameType mainline] [ExcludeLoadGameType camelot]`) only make sense if it does.
- Path variables: `[Family]` (743 uses) and `[Game]` (246 uses), e.g. `Blizzard_AchievementUI.toc:7-8`. Blizzard's addons
  have 97 `Mainline` and 61 `Camelot` subfolders, so for this client `[Family]` = Mainline and `[Game]` = Camelot.
- 347 of Blizzard's 350 TOCs have no file-name suffix; they gate files with inline conditions instead.
- Installed third-party addons use: `## Interface: 16001`, `## AllowLoadGameType: camelot` (ilvlForever),
  inline `[AllowLoadGameType camelot]` (BugSack), and file suffixes `_Camelot.toc` and `_Forever.toc` (Questie ships both).

### Lua and API (from `Blizzard_APIDocumentationGenerated\`)
- 398 Lua files across installed addons parse with the reference Lua 5.1 parser; `goto`, `//` and `&` are rejected by it.
- `BuildDocumentation.lua:10-21`: `GetBuildInfo()` returns `buildVersion, buildNumber, buildDate, interfaceVersion, localizedVersion, buildInfo`.
- Secret-value API, `FrameScriptDocumentation.lua`: `canaccessallvalues` (20), `canaccesssecrets` (37), `canaccesstable` (48),
  `canaccessvalue` (65), `dropsecretaccess` (148), `hasanysecretvalues` (253), `issecrettable` (270), `issecretvalue` (287),
  `scrubsecretvalues` (374), `secretwrap` (426).
- `UnitDocumentation.lua:1241-1254`: `UnitGUID` has `SecretArguments = "AllowedWhenUntainted"` and `SecretWhenUnitIdentityRestricted = true`.
- `UnitDocumentation.lua:3296-3309`: `UnitTokenFromGUID` has `SecretArguments = "AllowedWhenTainted"` and `SecretWhenUnitIdentityRestricted = true`.
- Frame geometry can be secret. `SimpleScriptRegionResizingAPIDocumentation.lua`: `GetPoint` and `GetPointByName` carry
  `SecretWhenAnchoringSecret = true`; `SimpleScriptRegionAPIDocumentation.lua`: so do `GetLeft`, `GetBottom`, `GetCenter`, `GetWidth`,
  `GetHeight`, `GetSize`, `GetRect`, `IsMouseOver`, and `IsAnchoringSecret()` exists to ask first. `GetNumPoints` carries no flag
  there, yet it returned a secret in game (see the Lueur error above): the documentation flags are a floor, not a complete list.
- Methods flagged `IsProtectedFunction = true` in the widget documentation (`SetPoint`, `ClearAllPoints`, `AdjustPointsOffset`,
  `EnableMouse`, `EnableMouseWheel`, `SetMouseClickEnabled`, `SetMouseMotionEnabled`, `SetParent`, `Show`, `Hide`, `SetScale`, ...)
  are refused on protected frames during combat. `SetAlpha` is not among them.
- `Blizzard_Minimap\Mainline\Minimap.xml:56`: the `Minimap` frame is not declared protected. `Minimap.lua:279-282`: its tooltip is
  `GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")` then `SetMinimapMouseover()`, every frame while the mouse is on it.
- `tools\apiaudit.py <addon folder>` lists these flags for every API an addon uses.
- `AddOnsDocumentation.lua:165-178`: `C_AddOns.GetAddOnMetadata(name, variable)`.
- `EventUtilsDocumentation.lua:26`: `C_EventUtils.IsEventValid`.

### What changed between builds (mirror history, fetched 2026-11-09)
`refs\wow-ui-source` now holds the last 13 commits of the mirror's `forever` branch (one per build, plus one housekeeping
commit). The recent builds: 70707 (11-02), 70755 (11-03), 70790 (11-04), 70840 (11-06), 70862 (11-07, the installed build
and still the newest).
Compare any two with `git -C refs\wow-ui-source diff --stat <older> <newer>`.

- 70790 -> 70840 and 70840 -> 70862 (the three days before 2026-11-09): 5 files each, none in `Blizzard_APIDocumentationGenerated`,
  none in nameplates, tooltips, minimap or unit code (character select, social toast, subscription screen, barber shop, gamepad navigation).
- Whole week 70707 -> 70862: 72 files. API documentation changed in 7 files, all on 11-03/11-04: `UNIT_COMBAT`'s `amount` became a
  secret value, three title-icon texture functions gained a `subIcon` argument, plus action bar, Battle.net, expansion, paper doll
  and roleset entries. Nothing that soft targeting, nameplates, `SetUnitCursorTexture`, tooltips or the minimap API depend on.
- So no Lua-visible API changed in the last three days. A behaviour change made inside the client or by a server-side hotfix would
  not show here; the only one on record is the addon author's own note in `NodeScan.lua` that from 70862 the minimap tooltip no
  longer answers for `Minimap:UpdateMouseoverAtPoint` (the documentation still lists that method).

### Macros (looked up 2026-11-12, for the user's druid)
- **Found in client source.** `Blizzard_APIDocumentationGenerated\MacroConstantsDocumentation.lua:10-11`: 120 macros for the account,
  30 per character. `Blizzard_MacroUI\Blizzard_MacroUI.xml:123`: the text box takes 255 letters.
- **Found in client source.** `Blizzard_ChatFrameBase\Shared\SlashCommands.lua:365-376`: `/cast` calls `CastSpellByName` only when
  `C_Spell.DoesSpellExist(action)` ; otherwise it tries an item of that name, and otherwise does nothing (no error of its own).
  `:348-356` `/startattack` and `:414-418` `/cancelform` both go through `SecureCmdOptionParse`, so both take conditions.
  `Blizzard_ChatFrameBase\Mainline\ChatFrameUtilOverrides.lua:33`: with the macro window open, a shift-click on a spell writes
  `/cast <its exact name>` into the macro.
- **Found on disk.** The account's macro file holds three macros, all made by addons (RareScanner one, RXPGuides two). No
  character has macros of its own.
- **From an installed addon's data, not verified here.** `KinFolk\Data\Builds\Druid.lua` (a build book its authors checked on
  2026-11-11 against Blizzard's notes and Icy Veins): level cap 60, talent trees in the Classic manner with changes. No Tiger's
  Fury, no Berserk. Shifting Power (Cat, gives Energy for mana), Primal Bite (the renamed Mangle, Bear only) and Lacerate are
  talents. Feral Charge works in Cat Form too. Faerie Fire, Barkskin and potions work in forms. Swipe is Bear only. The other
  classes have a file each beside it : the place to look before answering anything about a class in this game.
- **From the web, not verified.** kami-labs.fr's macro page : form numbers follow the order learned, 1 bear (Dire Bear takes
  its place), 2 aquatic, 3 cat, 4 travel ; one "Faerie Fire" for every form ; a spell "Revive" exists.
- **Unverified, to hear from the user.** Cat's place on the form bar ; whether one press goes from Bear to Cat ; whether
  `Revive` exists ; whether the bar changes again while prowling.
- **Found in client source (for the addon that writes the macros).** The game's own macro window calls
  `CreateMacro(name, icon, body, isCharacterMacro)` (`Blizzard_MacroUI\Blizzard_MacroIconSelector.lua:109`),
  `EditMacro(index, nil, nil, body)` (`Blizzard_MacroUI.lua:364`), `DeleteMacro(index)` (`:317`),
  `name, texture, body = GetMacroInfo(index)` (`:299`), `numAccount, numCharacter = GetNumMacros()` (`:182`) ; a character's
  macros start after `MAX_ACCOUNT_MACROS` (`:173`). The form bar : `texture, isActive, isCastable, spellID =
  GetShapeshiftFormInfo(i)` (`Blizzard_ActionBar\Shared\StanceBar.lua:70`). Documented : `C_Spell.DoesSpellExist` is true
  "regardless of whether the player has learned it" (`SpellDocumentation.lua:46-49`), so it does not say what is learned ;
  `C_SpellBook.FindSpellBookSlotForSpell(name)` leaves out spells not yet learned unless asked (`SpellBookDocumentation.lua:73-85`) ;
  `C_SpellBook.IsSpellKnown(spellID)` (`:738-751`) ; `C_Spell.GetSpellIDForSpellIdentifier` takes a name (`SpellDocumentation.lua:399-412`).
- **Simulated only.** `addons\SongMacros` 1.0.0 (deployed 2026-11-12) writes the macros on `/songmacros` from the form bar and
  the spellbook it finds ; `tests\songmacros` : 29 scenarios, 420 checks, 50 of 50 deliberate breaks caught. Nothing of it has
  run in the game yet : whether the game takes `CreateMacro` from an addon here is likely (RareScanner and RXPGuides made the
  three macros in the account's file) but not seen for this addon. Superseded by 2.0.0, next section.

### Macros for every class (looked up 2026-11-17, for SongMacros 2.0.0 ; build 1.60.1.70959)
- **Found in client source.** `Blizzard_ChatFrameBase\Shared\SlashCommands.lua` registers, each through `SecureCmdOptionParse`
  (so each takes conditions) : `/startattack` (:348), `/stopattack` (:358), `/cast` (:365), `/use` (:378), `/stopcasting` (:390),
  `/cancelaura` (:402, by name or number), `/cancelform` (:414), `/equip` (:420), `/targetenemy` (:499), `/focus` (:581),
  `/clearfocus` (:595), `/petattack` (:661, takes a target), `/petfollow` (:671), `/petpassive` (:690), `/stopmacro` (:714) ;
  `CastSequenceManager.lua:248` `/castsequence`. A command is left out when the game mode's list excludes it (`:315-322`) :
  which this client's mode keeps is not readable from Lua source.
- **Found in client source.** The spellbook can be read whole : `C_SpellBook.GetNumSpellBookSkillLines()`,
  `GetSpellBookSkillLineInfo(i)` (`itemIndexOffset`, `numSpellBookItems`, `offSpecID`), `GetSpellBookItemInfo(slot, bank)`
  (`name`, `itemType`, `isOffSpec`, `isPassive`), `HasPetSpells()` (count, or nothing without a pet) :
  `SpellBookDocumentation.lua:137, :290, :486, :502, :1012-1040` ; `Enum.SpellBookItemType` Spell 1, FutureSpell 2, PetAction 3,
  Flyout 4 and `Enum.SpellBookSpellBank` Player 0, Pet 1 (`SpellBookConstantsDocumentation.lua:20-45`). The game's own
  spellbook walks it the same way (`Blizzard_PlayerSpells\Camelot\SpellBook\Blizzard_SpellBookFrame.lua:118-119`).
- **Found in client source.** The game has its own mouseover casting : CVar `enableMouseoverCast` and a key for it
  (`Blizzard_ClickBindingUI\Blizzard_ClickBindingUI.lua:646, :786-790`).
- **Not found.** Which macro conditions exist (`[stance:N]`, `[stealth]`, `[nochanneling:X]`, `[equipped:Shields]`, `[pet]`,
  `[@cursor]`) : they are parsed inside the client, and `SecureCmdOptionParse` is not in the generated documentation.
  `/songmacros check` asks the client for the ones SongMacros uses.
- **From an installed addon's data, not verified here.** KinFolk's build books for the nine classes (checked by its authors
  2026-11-07 for Paladin and Rogue, 2026-11-11 for the rest), read in full on 2026-11-17. What bears on macros :
  *Warrior* : Overpower, Sweeping Strikes and Spearing Strike need Battle Stance ; Thunder Clap works in Battle and Defensive ;
  Whirlwind in Berserker ; Taunt needs Defensive ; Charge needs Battle Stance and no fight, Defensive too with the Vanguard
  talent ; Shield Wall, Retaliation and Recklessness no longer share a cooldown ; Victory Rush at 20 ; no interrupt, Intercept
  or Disarm is named. *Rogue* : Garrote is the usual opener, Sap leaves Stealth on, Shank (off-hand, from 24), Death Mark ;
  Kick, Blind and Distract are not named. *Hunter* : Survival is a melee spec (Raptor Strike, Mongoose Bite, Strider Kick) ;
  traps work in a fight and are laid where the hunter stands, all on one 30 s cooldown ; the 8 yard dead zone is still there ;
  Summon Hawk shares a cooldown with Arcane Shot. *Mage* : Arcane Blast, Arcane Wrath, Frostfire Bolt (40), Ice Lance shares
  a cooldown with Fire Blast ; Counterspell, Polymorph, Evocation and mana gems are not named. *Priest* : a heal begun in
  Shadowform drops the form by itself ; Penance, Prayer of Mending, Shadow Word: Death ; Devouring Plague is every priest's ;
  Psychic Scream and a resurrection are not named. *Paladin* : Judgement leaves the Seal on and is off the global cooldown,
  with Seal of Fury it taunts ; Holy Strike from 6 ; Purify ; Light's Vigil, Oath of Light ; Hammer of Justice, Cleanse and a
  resurrection are not named. *Shaman* : Call of the Elements / Spirits / Ancestors lay a saved set of four totems, Totemic
  Recall, Totemic Call ; the shocks share a cooldown ; Lightning Mastery (was Elemental Mastery) ; Lava Burst removed ;
  Enhancement fights two-handed ; Purge, the cures and a resurrection are not named. *Warlock* : Bane of Agony / Doom / Havoc
  beside the Curses ; Wrack ; Felhunter has Spell Lock and Devour Magic ; Shadowburn still needs a Soul Shard ; Fear, Banish,
  Seduction and the soulstone are not named. *Druid* (beyond 2026-11-12) : no Tree Form or Lifebloom "for now" ; Swiftmend
  leaves the heal over time on ; Nature's Swiftness also makes Wild Growth instant ; Barkskin works in forms.
- **From an installed addon's notes, not verified, and contradicted below.** `Manners\Prompt\Macro.lua:116-121` : "conditional
  targeting does not resolve on that client at all ([@unit], [@focus], [@mouseover] and the secure unit attribute all fail)" ;
  `Manners\Core.lua:1193-1198` calls the same thing an assumption and says `[@Name]` resolves only for group members.
- **From the web, not verified.** A Blizzard forum thread of 2026-09-30 (beta) : a `/use [@mouseover, help] Renew` macro worked
  for one player, a cast-time heal "will not work unless I have the friendly player targeted", and the game's own Mouseover
  Cast option "works incredibly well". Two guides (wow4ever.quest 2026-09-28, chaosboost.com 2026-11-11 / 17), neither saying
  it tested its macros in the client : `[@mouseover]`, `[@focus]`, `[@player]`, `[@cursor]`, `[stance:N]`, `[noform:N]`,
  `[nochanneling:X]`, `[equipped:shields]` and the `!` prefix all appear in their macros ; focus exists ; Mouseover Cast
  answers the keyboard and not mouse buttons ; Cat Form and Prowl take two presses ; a line naming a renamed or removed spell
  is skipped ; renames : Curse of Agony / Doom to Bane of ..., Faerie Fire (Feral) to Faerie Fire, Feral Charge to Feral
  Charge (Bear) with a Cat one beside it, Judgment to Judgement, Strider's Kick to Strider Kick ; "Remove Lesser Curse at
  level 18" ; the wand macro is `/cast !shoot` ; `Call Pet`, `Revive Pet`, `Counterspell`, `Polymorph`, `Hammer of Justice`
  are used by name.
- **Simulated only.** `addons\SongMacros` 2.0.0 (2026-11-17) : a core plus one plan per class (`Classes\*.lua`), 8 to 26 macros
  a class ; a spell is written only when the spellbook has it, asked three ways ; spells no source of this game names (marked
  `?` in the code, with the talents) are never written on a guess. `tests\songmacros` : 45 scenarios, 2857 checks, 75 of 75
  deliberate breaks caught. `docs\songmacros.md` has the macros and the list of what to look at in the game. Nothing of it
  has run in the game.

### A window for macros (looked up 2026-11-18, for SongMacros 2.1.0 ; build 1.60.1.70959)
- **Found in client source.** The game's own macro window bounds what one types : the text box `letters="255"` with
  `countInvisibleLetters="true"` (`Blizzard_MacroUI\Blizzard_MacroUI.xml:123`), the name box `letters="16"`
  (`Blizzard_SharedXML\Mainline\SharedUIPanelTemplates.xml:1845`), and quotes are dropped from a name
  (`Blizzard_MacroUI\Blizzard_MacroIconSelector.lua:106`). It reads again on the event `UPDATE_MACROS`
  (`Blizzard_MacroUI.lua:112, :133` ; documented, no payload, `UIMacrosDocumentation.lua:70`).
- **Found in client source.** A macro's chosen picture : when a macro is edited, the game's window asks
  `C_Macro.GetSelectedMacroIcon(index)` (`Blizzard_MacroIconSelector.lua:78` ; documented, returns a file number,
  `UIMacrosDocumentation.lua:26-39`), and shows `GetMacroInfo`'s texture elsewhere (`Blizzard_MacroUI.lua:299-303`). **From
  memory of other versions of the game, not verified here** : under a question mark `GetMacroInfo` gives the picture of
  whatever the macro casts. SongMacros asks `C_Macro.GetSelectedMacroIcon` when it keeps a macro, so it does not depend on that.
- **Found in client source.** Documented for this build and used by the window : the events `SPELLS_CHANGED`,
  `UPDATE_SHAPESHIFT_FORMS`, `UNIT_PET`, `PLAYER_REGEN_DISABLED` / `ENABLED` ; the box methods `SetMaxLetters`,
  `SetCountInvisibleLetters`, `SetMultiLine`, `SetEnabled`, `SetTextInsets`, `SetTextColor` (`SimpleEditBoxAPIDocumentation.lua`) ;
  the script `OnCursorChanged`, which the game's own scrolling boxes use to keep the typed line in view
  (`Blizzard_SharedXML\SecureScrollTemplates.xml:150`). `## AddonCompartmentFunc` is read by
  `Blizzard_Minimap\Mainline\AddonCompartment.lua`.
- **Found in client source, and left unused on purpose.** `ShowMacroFrame()` opens the game's macro window
  (`Blizzard_MacroUI\Blizzard_MacroUI_Bootstrap.lua:7`). An addon calling it would load Blizzard's window from addon
  code ; whether that taints it is not known here, so SongMacros only says "/macro" and leaves the opening to the player.
- **Simulated only.** `addons\SongMacros` 2.1.0 (2026-11-18) : `/songmacros` opens a window (list, boxes to tick, an editor,
  macros of the player's own kept per character or per class). Built from plain frames the way SongCompass's options
  window is. `tests\songmacros` : 66 scenarios, 3373 checks, 166 of 166 deliberate breaks caught ; the mock now refuses
  any widget method or event name this build's documentation does not list. Nothing of it has run in the game.
- **Unverified, and guarded against.** Whether a reload reads an addon's TOC anew is not known here (the README treats a
  restart as what new files need). 2.1.0 adds two files : should a reload run the new `SongMacros.lua` without them, the
  command only says that the game must be closed and started again.

### Events (documented payloads for this build)
| Event | Payload |
|---|---|
| `ADDON_LOADED` | `addOnName`, `containsBindings` |
| `PLAYER_ENTERING_WORLD` | `isInitialLogin`, `isReloadingUi` |
| `PLAYER_LOGIN`, `PLAYER_LOGOUT`, `VARIABLES_LOADED`, `LOADING_SCREEN_DISABLED`, `SPELLS_CHANGED` | none |
| `ADDONS_UNLOADING` | `closingClient` |
| `SAVED_VARIABLES_TOO_LARGE` | `addOnName` |
| `CONSOLE_MESSAGE` | `message`, `colorType` |
| `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN` | `isTainted`, `function` |
| `LUA_WARNING` | `warningText` |
| `ADDON_RESTRICTION_STATE_CHANGED` | `type`, `state` |

### Conventions the client supports
- Event handlers: `frame:SetScript("OnEvent", function(self, event, ...) end)` (used throughout Blizzard's code, e.g.
  `Blizzard_ScriptErrorsFrame\Blizzard_ScriptErrorsFrame.lua:47`).
- Slash commands: global `SLASH_<NAME>1 = "/cmd"` plus `SlashCmdList["<NAME>"] = fn`. `Blizzard_ChatFrameBase\Shared\SlashCommandsRegistry.lua:8-17`
  keeps these tables global for addons; `RegisterNewSlashCommand` (line 42) does the same thing for insecure callers.
- Debug commands defined in `Blizzard_ChatFrameBase\Shared\SlashCommands.lua`: console (840), script (1224), event trace (1384),
  table inspect (1399), plus dump, reload, frame stack and api. Script, dump and table inspect are disabled when
  `C_GameRules.IsGameRuleActive(Enum.GameRule.UserScriptsDisabled)` or `C_AddOns.GetScriptsDisallowedForBeta()` is true (1229-1230, 1400-1401).
- Errors: `Blizzard_ScriptErrorsFrame\Blizzard_ScriptErrorsFrame.lua:43` registers `AddLuaErrorHandler`; the window shows only when
  the cvar `scriptErrors` is on (lines 25-31, 130); `LUA_WARNING` is displayed the same way (48-50).
- Tooltips: `Blizzard_SharedXMLGame\Tooltip\TooltipDataHandler.lua:199` defines `TooltipDataProcessor.AddTooltipPostCall`.
- UI templates the probe uses exist: `Blizzard_SharedXML\SecureScrollTemplates.xml:44` (`UIPanelScrollFrameTemplate`, marked deprecated),
  `Blizzard_SharedXML\Backdrop.xml:5` (`BackdropTemplate`).
- A terminal-style text window: Blizzard's own console sets up its `ScrollingMessageFrame` with `SetFading(false)`,
  `SetFontObject`, `SetJustifyH("LEFT")`, `SetHyperlinksEnabled(true)`, `SetTextCopyable(true)`
  (`Blizzard_Console\Blizzard_Console.xml:311-315`). The frame is a Lua mixin (`Blizzard_SharedXML\ScrollingMessageFrame.lua`):
  dragging over copyable text calls `CopyToClipboard` on mouse-up (line 403; a click without a drag selects nothing, `GatherSelectedText`, line 513),
  `SetOnTextCopiedCallback` reports it. `SetFont` on it goes through `FontableFrameMixin` and re-lays the text out.
  Claude Console (`docs\claude-console.md`) uses exactly this setup.
- `C_UI.Reload` is documented with no restriction flag (`UIManagerDocumentation.lua:65`).
- `FontString:SetFont` and `EditBox:SetFont` return `success`; a `Font` object's `SetFont` documents no return value
  (`SimpleFontStringAPIDocumentation.lua:500`, `SimpleEditBoxAPIDocumentation.lua:677`, `SimpleFontAPIDocumentation.lua:199`).
  To learn whether a font file loads, ask a font string.
- `GameTooltip` is only partly documented (`FrameAPITooltipDocumentation.lua`, 9 functions); `SetOwner` is not in the
  documentation but Blizzard's shared code calls it (`Blizzard_SharedXML\Mainline\SharedUIPanelTemplates.lua:958`).
- `Bindings.xml` in an addon's folder: the installed Pawn and Leatrix_Maps ship one and do not list it in their TOC,
  so the client loads it by itself (found on disk; that their bindings show up in game is not observed here).
- No `GetCurrentKeyBoardFocus` in the documentation or in the shared UI code of this build.

### Position, facing and what can be located (read 2026-11-10 for SongCompass)

All from `Blizzard_APIDocumentationGenerated\` of this build; none of it observed in the game yet.

- `PlayerScriptDocumentation.lua:828`: `GetPlayerFacing()` returns one nilable number and carries no restriction flag.
- `UnitDocumentation.lua:2714`: `UnitPosition(unit)` returns `positionX, positionY, positionZ, mapID`, no restriction flag.
  The installed HereBeDragons 2.0 (minor 35, `TomTom\libs`, which knows `WOW_PROJECT_CAMELOT`) reads it as
  `y, x, z, instanceID` (`HereBeDragons-2.0.lua:663`): the first number grows north, the second grows west.
- `MapDocumentation.lua:437` and `:49`: `C_Map.GetPlayerMapPosition` and `GetBestMapForUnit` are documented with
  "Only works for the player and party members."
- `MapDocumentation.lua:506`: `C_Map.GetWorldPosFromMapPos(uiMapID, mapPosition)` returns `continentID, worldPosition`.
- `UnitDocumentation.lua`: `ClosestUnitPosition(creatureID)` and `ClosestGameObjectPosition(gameObjectID)` exist and return
  `xPos, yPos, distance`, but are flagged `SecretReturns = true`: addon code receives values it cannot compute with.
  Blizzard's own delve code calls the first (`Blizzard_DelvesCompanionConfiguration.lua:70`).
- No function returns a world position for an arbitrary unit (target, focus, mouseover, nameplate unit).
  `C_NamePlate.GetNamePlates` returns frames; `NAME_PLATE_UNIT_ADDED` carries a unit token.
- `VignetteInfoDocumentation.lua`: `C_VignetteInfo.GetVignettes`, `GetVignetteInfo`, `GetVignettePosition(guid, uiMapID)` carry
  no restriction flag. `VignetteInfo` has `objectGUID`, `name`, `isDead`, `atlasName`, `type` (`Enum.VignetteType`:
  Normal 0, PvPBounty 1, Torghast 2, Treasure 3, FyrakkFlight 4).
- The only `GetCameraFacing` is a model-widget method (`SimpleModelAPIDocumentation.lua`). No function returns the
  direction of the world camera.
- `UnitName` is `SecretWhenUnitNameIdentityRestricted`, `UnitGUID` `SecretWhenUnitIdentityRestricted`, `UnitIsUnit`
  `SecretWhenUnitComparisonRestricted` and `RequiresComparableUnitTokens`. `UnitExists`, `UnitCanAttack`, `UnitIsFriend`,
  `UnitIsPlayer`, `UnitClassification`, `UnitIsDeadOrGhost` carry no secret-return flag.
- `FontString:SetText` is `SecretArguments = "AllowedWhenTainted"`: a secret string may be shown, though not joined to other text.
- `SimpleTextureBaseAPIDocumentation.lua`: `SetGradient(orientation, minColor, maxColor)` takes two colour objects.
- `Blizzard_ColorPickerFrame.toc` loads `[Family]\ColorPickerFrame.lua`, here the Mainline one:
  `ColorPickerFrame:SetupColorPickerAndShow(info)` and `:GetColorRGB()`.
- Every event SongCompass registers has a `LiteralName` entry in the documentation (checked by `tests\songcompass`).
- `Blizzard_Minimap\Camelot\Minimap.lua:1-60`: with the CVar `rotateMinimap` on, this client swaps the minimap frame for
  `UI-HUD-Minimap-Frame-Pointer` on the global texture `MinimapCompassTexture`, over a fixed underlay, "to achieve the effect
  of having the directional indicator rotated around a fixed circular frame". No Blizzard Lua rotates it (and none calls
  `GetPlayerFacing`), so the engine does.
- `SimpleTextureBaseAPIDocumentation.lua`: `Texture:GetRotation()` is `SecretReturnsForAspect = Rotation` and
  `ChecksForbiddenAspects = QueryRotation`; `ForbiddenAspectConstantsDocumentation.lua:25` describes that aspect as
  "Restricts APIs that query texture rotation." Whether the minimap's pointer carries it is not visible in the Lua source.
- `Texture:SetRotation` is `SecretArguments = "AllowedWhenTainted"`: an addon may turn a texture by a secret angle.
  (User decision, 2026-11-10: taking the heading from the rotating minimap is off the table. SongCompass 1.1.1 does not look
  at `MinimapCompassTexture`; whether its rotation can be read by addons was never tried in the game.)

### Packaging problems found by `wf.ps1 check -Installed`
- `AtlasLootClassic_Options`: `AtlasLootClassic_Options_Camelot.toc` (from line 12) and `AtlasLootClassic_Options.toc` together hold
  20 references to `Locales\constants.*.lua` files that do not exist in that folder (they exist in `AtlasLootClassic\Locales\`).
- Casing mismatches that load on Windows only: BagBrother `libs\Sushi-3.2\classes\classes.xml` (`misc\Glowbox.lua` vs `GlowBox.lua`),
  EasyExperienceBar `Localization\Locales.xml` (`deDE.lua` vs `deDe.lua`), RareScanner `Core\Core.xml`, RXPGuides (19).

### Images: what the client says about a file it does not have (read 2026-11-10 for SongCompass 1.6.0)

- `SimpleTextureBaseAPIDocumentation.lua`: `SetTexture(textureAsset, ...)` returns `success` (bool).
- `Blizzard_GroupFinder\Shared\LFGFrame.lua:726`: `if ( not LFGDungeonReadyDialog.background:SetTexture(backgroundTexture) ) then --We haven't added this texture yet.`
  So Blizzard's own code relies on `false` for a file that is not there. SongCompass uses the same answer to leave out
  a frame or an ornament whose image is not loaded, instead of drawing the green square (`Media.Has`).
- `SimpleAnimRotationAPIDocumentation.lua`: a `Rotation` animation has `SetDegrees`, `SetRadians`, `SetOrigin`.
- Read 2026-11-11 for SongCompass 1.7.0: `Texture:SetRotation(radians, normalizedRotationPoint)` and
  `FontString:SetRotation(radians)` are documented; so are `Frame:CreateLine` with `SetStartPoint`, `SetEndPoint`,
  `SetThickness`, and `Texture:SetVertexOffset(vertexIndex, x, y)`. `Blizzard_FrameXMLBase\Constants.lua:591` numbers
  the corners `UPPER_LEFT_VERTEX = 1`, `LOWER_LEFT_VERTEX = 2`, `UPPER_RIGHT_VERTEX = 3`, `LOWER_RIGHT_VERTEX = 4`, and
  `Blizzard_ArtifactUI\Blizzard_ArtifactPerks.lua:568` moves corners with it to join line pieces.
  `PLAYER_STARTED_MOVING` and `PLAYER_STOPPED_MOVING` are documented events.

### A reference copy of the game's interface art (fetched 2026-11-11 for SongCompass 1.12.0)

- This client has no exported art on disk (`BlizzardInterfaceArt` does not exist under the client folder). The game's own
  way to get one is the console command `ExportInterfaceFiles art`, typed at the login screen of a client started with
  `-console`; that was not done (the game was running, and whether this client accepts it is unverified).
- Instead, 18 sheets were downloaded from the public mirror https://github.com/Gethe/wow-ui-textures (branch `live`, commit
  `d23deaf`, which is retail **9.2.7 build 45114** from 2022, not this client) into `refs\wow-ui-textures`: raid markers,
  role icons, quest and gossip signs, map signs. They are a reference to look at, nothing more: `refs\` is not in Git, and
  no file from it goes into an addon. The mirror has no licence file; the images are Blizzard's.
- How: a blob-less clone gave the list of its 110 505 files without downloading them; `git checkout` of single paths then
  failed ("unable to read sha1 file"), so the 18 files were fetched one by one from raw.githubusercontent.com.
- `tools\.venv` now also holds Pillow 13.0.0 (installed with pip), used by `tools\songcompass_icons.py` and for reference sheets.

### A report that could not be pinned down from the disk (2026-11-11, SongCompass 1.12.0)

- **Reported by the user, not seen by me:** after the `/reload` that loaded 1.12.0 the compass "looks exactly the same", and there
  were "black boxes behind" the icons.
- **From the disk:** the saved settings and the error log were written at 02:07:11, about a minute after the deploy (snapshot
  `20261111-020618`), so that reload did load 1.12.0. The files hold the state of the session that ended there (1.11.0: saved
  format 3, icons from the game, style as in the game, round frame on); the error log names SongCompass nowhere. The game had
  been running since 2026-11-10 17:41 without a restart. The installed images read back as 32-bit with clear corners.
- **From the disk, later:** the game was closed at 02:22:14. What it saved then is the state of the 1.12.0 session: saved format 4,
  `iconSource = set` (the move from the game's images had run), `iconFrame = none` and `iconStyle = gradient` (both changed by the
  user in that session: the dark disc switched off, the styles tried). The error log of that session names SongCompass nowhere.
  So the dark disc was one of the things disliked, and the styles were looked at and found wanting.
- **Not known:** whether the 296 image files added by 1.12.0 were found by that reload (earlier, 18 new images were), and which
  pieces looked like black boxes. Since 1.13.0 the first is recorded: `SongCompassDB.status = { version, icons, iconsOf }` is
  written at login and lands in the saved-variables file at the next `/reload`.
- A nineteenth reference sheet (the class icons) was fetched into `refs\wow-ui-textures` the same way as the other eighteen.

### Parchment, icons, a banner (looked up 2026-11-23, for Dawnwatch 0.13.0)

- **Found in client source** (this build's `refs\wow-ui-source`): `Fonts\MORPHEUS.TTF` (`Blizzard_Fonts_Shared`);
  `Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal` (16 uses) and `UI-Achievement-Category-Background`
  (`Blizzard_AchievementUI\Mainline\Blizzard_AchievementUI.xml:642`, 170 x 32, TexCoords 0 to 0.6640625);
  `GetClassAtlas(className)` returns `"classicon-" .. className` (`Blizzard_SharedXML\SharedConstants.lua:45`);
  `C_Item.GetItemIconByID` (`ItemDocumentation.lua:611`) and `C_Spell.GetSpellTexture` (`SpellDocumentation.lua:595`);
  `Interface\Icons\INV_Misc_QuestionMark` (29 uses), `INV_Shirt_GuildTabard_01`, `INV_Misc_PocketWatch_01`, `INV_Misc_Wrench_01`,
  `Spell_Holy_SealOfSacrifice`, `INV_Misc_Coin_02`.
- **Lead only** (retail 9.2.7's file list from the public mirror, not this build's code): the other icons Dawnwatch
  names (`Trade_*`, `Spell_Arcane_TeleportTheramore`, `Ability_Warrior_BattleShout`, ...) and `Interface\COMMON\Indicator-Green` /
  `-Gray`. Every one is set through `SetTexture`, whose `false` (above) puts a question mark or a painted dot instead.
- `C_TradeSkillUI.GetTradeSkillTexture` is **not** in this build's API documentation: profession icons are named by file.
- Retail has Theramore pictures (`Glues\LoadingScreens\LoadScreenTheramoreAlliance` / `Horde`, 1024 x 1024): the
  Mists of Pandaria scenario of Theramore's fall, not usable as a garrison's banner. Looked at from the mirror only.

| Question | Evidence so far | How to settle it |
|---|---|---|
| Does this client have the icons and lights Dawnwatch names | retail's file list ; `SetTexture` says false when not | `/dw crafters` and the sidebar: a question mark marks one it lacks (acceptance step 96) |
| Is the parchment readable with dark ink in the game | **the user, 2026-11-23: "some of the fonts are hard to see on the new backgrounds"** (0.13.0, which fonts not said) ; 0.13.1 darker ink, the rim cropped, a light wash | step 100 |
| Is Lockpicking skill line 633 on this client, readable by `C_SkillInfo.GetSkillLineInfoByID` | `SkillInfoDocumentation.lua` documents the call ; `PaperDollFrame.lua:730` (Camelot) uses it for weapon skills ; 633 is classic's number | `/dw diag` on a rogue, line "Lockpicking" (step 98) |
| Are the camp placeables' "put it down" spells the 13071xx-13073xx numbers (Iron Oven 1307226 ...) | ForeverAuras `SpellNameData.lua` lists each name with its numbers ; the tent, chair and fires known before follow the same pattern ; AtlasLootClassic_Crafting names the lower numbers as recipes | put one down, `/dw diag` lists the cast (step 101) |
| Does `C_GameRules.GetForeverExperiencePreset` tell Classic from Enhanced on the user's realm, and is that (with Hardcore and faction) what separates auction houses | `GameRulesDocumentation.lua` documents it (Enum Classic 0, Enhanced 1) and `IsHardcoreActive` ; the user asked for "the same server type" | `/dw diag`, line "Prices" (step 103) |
| Is Bagnon's saved data as read (realm `forever`, characters "First Last") | BagBrother `core\api\owners.lua:51-58` (realm 'forever' when `Addon.IsForever`, `name .. ' ' .. surname`) ; the user's saved file holds two characters' banks | `/dw diag`, Bagnon "this character's bank read" (step 102) |
| Does `C_TradeSkillUI.GetRecipeSchematic` answer for a recipe the player does not know (its `outputItemID`) | retail's crafting orders call it with another player's recipe (`ProfessionsUtil.lua:157`) ; the user saw a "W" icon on potions in 0.14.0, where the recipe's spell icon was shown | step 105 |
| Do an addon's list rows take hyperlinks (`SetHyperlinksEnabled`, `OnHyperlinkEnter`) on this client | `SimpleFrameAPIDocumentation.lua:1341` documents `SetHyperlinksEnabled` ; `GameTooltip:SetHyperlink` is called by `Blizzard_AuctionHouseUI\Classic\Blizzard_AuctionHouseSharedTemplates.lua:53` | step 106 |
| Are the professions' skill lines the classic numbers (182 Herbalism, 186 Mining, 393 Skinning, 171 Alchemy ...) on this client | this build's profession books number Blacksmithing 164, Tailoring 197, Cooking 185 (as classic) ; `GetSkillLineInfoByID` is documented | `/dw diag`, line "Achievements: your skills" (step 107) |
| Is Attune's saved data as read (`Attune_DB.toons`, "First Last", `attuned` percents) | Attune 16001-45 `Attune.lua:656` (`Attune_CharacterKey`: "name extra" on Forever), `:9518` (a surveyed guildmate's record) ; the user's saved file: 8 characters, 5 heard from others | step 109 |
| Does `GetInventoryItemLink("player", slot)` give the item string with enchant and suffix on this client | the client's own `ChatFrameUtil.lua:1223` calls it | step 110 |
| Does `Texture:SetTexture` return false for a picture that is not on disk (a player's own banner) | `SimpleTextureBaseAPIDocumentation.lua:604-619` says it returns `success`; what it returns for a missing loose file is not seen | step 112 |
| Is a loose picture in a folder under `Interface\AddOns\` that holds no addon (`DawnwatchBanner`) found after a restart | lead: what addon authors say of loose files | step 112 |
| Does Auctionator take a shopping list from another addon | Auctionator 352 `Source\API\v1\ShoppingLists.lua:22,35,48,76` in the client's AddOns (read for its interface only) | step 113 |
| Does `GLOBAL_MOUSE_DOWN` reach an addon's frame (it closes Dawnwatch's menus) | documented (`SystemDocumentation.lua:66`) | right-click a line, click elsewhere : the menu closes (step 99) |

### A guild hub: messages, the map, deaths, professions (looked up 2026-11-20, for Dawnwatch 0.6.0 ; build 1.60.1.70959)

Everything here is from the client's source or from other addons' code; none of it has been seen in the game by
Dawnwatch yet. `docs\dawnwatch.md` has the full table with what the addon does about each.

- **Found in client source.** `C_ChatInfo.SendAddonMessage(prefix, message, chatType, target)` takes no secret values and
  returns `Enum.SendAddonMessageResult` (`ChatInfoDocumentation.lua:516`, `ChatConstantsDocumentation.lua:147`): Success 0,
  AddonMessageThrottle 3, ChannelThrottle 8, NotInGuild 10, **AddOnMessageLockdown 11**, TargetOffline 12.
  `RegisterAddonMessagePrefix` returns Success 0, DuplicatePrefix 1, InvalidPrefix 2, MaxPrefixes 3 (`:133`).
  `CHAT_MSG_ADDON` : prefix, text, channel, sender, target, zoneChannelID, localID, name, instanceID (`:801`).
  `C_ChatInfo.InChatMessagingLockdown()` is documented (`:293`) ; `AreOutgoingAddonChatMessagesRestricted()` is not, and
  Blizzard's own code calls it (`Blizzard_Game\Mainline\EventImplementation.lua:921`). `Enum.AddOnRestrictionType` has
  Combat 0, Encounter 1, ChallengeMode 2, PvPMatch 3, Map 4, Chat 5 (`RestrictedActionsConstantsDocumentation.lua:19`).
- **Found in client source.** An addon cannot open a game panel in a fight : `ShowUIPanel` returns early when
  `InCombatLockdown() and not issecure()` and shows the "interface action failed" line
  (`Blizzard_UIParentPanelManager\Shared\UIParentPanelManager.lua:854-888`). `OpenWorldMap(mapID)` goes through it
  (`Blizzard_WorldMap\Blizzard_WorldMap.lua:1413`, `QuestLogOwnerMixin.lua:101`). `WorldMapFrame` itself is not declared
  protected (`Blizzard_WorldMap.xml:67`).
- **Found in client source.** Waypoints exist on this client : `C_Map.SetUserWaypoint`, `CanSetUserWaypointOnMap`,
  `GetUserWaypointHyperlink`, `GetUserWaypointFromHyperlink` (`MapDocumentation.lua:11-599`),
  `C_SuperTrack.SetSuperTrackedUserWaypoint` ; the world map adds `WaypointLocationDataProviderMixin`
  (`Blizzard_WorldMap.lua:222`) and has a pin button (`Camelot\Blizzard_WorldMap.lua:8`). The `worldmap` link in chat is
  handled by the game's own code : `LinkUtil.RegisterLinkHandler(LinkTypes.WorldMapWaypoint, ...)` sets the waypoint and
  calls `OpenMapToUserWaypoint()` (`Blizzard_UIPanels_Game\Mainline\ItemRefHandlers.lua:219` ; the TOC loads `[Family]`,
  here Mainline). The `addon` link kind hands the click to `EventRegistry` as "SetItemRef"
  (`Shared\ItemRefHandlersShared.lua:279`).
- **Found in client source.** `C_Map.GetMapWorldSize` is documented as "the size in yards of the area represented by the
  map" (`MapDocumentation.lua:420`). `MapCanvasMixin:GetCanvas`, `OnMapChanged`, `OnCanvasScaleChanged`
  (`Blizzard_MapCanvas\Blizzard_MapCanvas.lua:758, :803, :809`).
- **Found in client source.** The combat log is restricted : `COMBAT_LOG_EVENT_UNFILTERED` carries `HasRestrictions`
  (`CombatLogDocumentation.lua:130`), and the only place `CombatLogGetCurrentEventInfo` is named is a deprecation file
  that says some functions "have been relocated to the secure environment" (`Blizzard_DeprecatedCombatLog`).
  `C_DeathRecap.GetRecapEvents / HasRecapEvents` are documented without a restriction flag ; the game's own recap reads
  `sourceName` from each event (`Blizzard_DeathRecap\Mainline\Blizzard_DeathRecap.lua:202, :317`).
- **Found in client source.** The profession book is the retail one. It lists recipes with
  `C_TradeSkillUI.GetFilteredRecipeIDs()` (`Blizzard_ProfessionsTemplates\Blizzard_Professions.lua:847`) ; neither that
  function nor `GetAllRecipeIDs` is in the generated documentation, and no Blizzard Lua of this build calls
  `GetAllRecipeIDs`. `GetRecipeInfo` gives `learned` and `name` ; `GetRecipeSchematic` gives `reagentSlotSchematics[]`
  with `reagents[].itemID` and `quantityRequired` (`TradeSkillUITypesDocumentation.lua:243-281, :388`).
- **Found in client source.** A whisper is aimed by setting the chat box's attributes : `SetTellTarget`, `SetChatType`
  (`Blizzard_ChatFrameBase\Shared\ChatFrameEditBox.lua:18-50`), then `ChatFrameUtil.OpenChat` (`ChatFrameUtil.lua:448`) ;
  the game's own Battle.net whisper does exactly this (`:405-413`). `ChatFrame_OpenChat` and `ChatFrame_SendTell` exist
  only when the CVar `loadDeprecationFallbacks` is on (`Blizzard_DeprecatedChatInfo\Deprecated_ChatFrame.lua:4, :74`).
- **From installed addons' code and notes, not verified here.** KinFolk 0.18.21 : names are "First Last" with no realm
  (`Util\Names.lua:3`) and "/w First Last" whispers "First" (`:108`) ; one addon message a second is what arrives
  (`Features\Community.lua:20`) ; some players' messages are accepted and never delivered (`:145`) ;
  `C_TradeSkillUI.GetAllRecipeIDs()` works and gives unlearned recipes too (`Features\Crafting.lua:209, :219`) ; right
  after switching books the new profession's name comes with the old list (`:189`) ; roster positions name 1, rank 2,
  level 4, zone 6, online 9, class 11 (`Data\Members.lua:177`) ; its prefixes are `KinFolk`, `KinFolkC`, `KinFolkL`.
  TrueSpy 1.5.7 : asking for the combat log on Forever pops the game's dialog, so it does not ask
  (`Detect.lua:979-990`). ForeverAuras : spells named "Basic Campfire" are 818, 1290, 1229737, 1307227
  (`SpellNameData.lua:304`) ; AtlasLoot lists 1229737 as the Cooking recipe for the kit (`data-forever.lua:2714`).
- **Simulated only.** `addons\Dawnwatch` 0.6.0, deployed 2026-11-20 (snapshot `backups\Dawnwatch\20261120-102950`, a
  folder the deploy created). `tests\dawnwatch` : 32 scenarios, 599 checks, 43 of 43 deliberate breaks caught, several
  simulated guildmates at once. Nothing of it has run in the game.
- **Observed in the test harness (real Lua 5.1 under Python on this Windows), not in the game.** Lua's character
  classes follow the process's language setting : `%c` matched the bytes 0x9D and 0x98 inside a four-byte letter, so
  text cleaned with `gsub("%c", " ")` came out with letters cut in half. KinFolk's notes say the game's own
  `string.lower` / `string.upper` do the like (`Util\Safe.lua:101`). Whether the game's Lua is set up the same way is
  not known ; Dawnwatch names spaces, control codes and capitals byte by byte and uses none of `%c %s %S %w %a` on text.

### A guild hub, second round: chat, the guild log, notes, invitations, the bank (looked up 2026-11-20, for Dawnwatch 0.7.0 ; build 1.60.1.70959)

Paths are under `refs\wow-ui-source\Interface\AddOns`. Nothing below has been seen running in the game through
Dawnwatch. `docs\dawnwatch.md` says what the addon does about each.

- **Saying a line in guild chat.** `C_ChatInfo.SendChatMessage(message, chatType, languageID, target)` has
  `HasRestrictions = true`, `RestrictedForMacroChatMessages = true`, `SecretArguments = "AllowedWhenUntainted"` and
  documents no return value (`Blizzard_APIDocumentationGenerated\ChatInfoDocumentation.lua:564-577`) : an addon cannot
  learn from the call whether the line went out. The macro restriction "only applies during instance encounters for
  messages initiated from macros" (`ChatConstantsDocumentation.lua:237-239`). The game's own box sends with the same
  function from `OnEnterPressed` (`Blizzard_ChatFrameBase\Shared\ChatFrameEditBox.lua:295-325`). The global
  `SendChatMessage` exists only as a fallback behind a CVar (`Blizzard_DeprecatedChatInfo\Deprecated_ChatInfo.lua:4-10`).
- **Being told of a refusal.** `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN` are documented as synchronous
  events with the addon's name and the function's name (`RestrictedActionsDocumentation.lua:75-95`). Observed earlier
  on this client for another addon's `SendChatMessage` (this file, "Observed in-game").
- **Hearing guild chat.** `CHAT_MSG_GUILD` is `SecretInChatMessagingLockdown` ; text 1, sender 2, specialFlags 6,
  discordInfo 18 (`ChatInfoDocumentation.lua:1621-1647`). `CHAT_MSG_SYSTEM` the same (`:2452-2478`). Lines relayed from
  Discord carry the flag "DISCORD" (`ChatFrameUtil.lua:339`) and the game shows `discordInfo.lastOnlineName`
  (`:1100-1107`, structure in `DiscordConstantsDocumentation.lua:108-122`).
- **May the player speak.** `C_GuildInfo.CanSpeakInGuildChat()` (`GuildInfoDocumentation.lua:29`) ; the game asks it
  before sending to the guild stream (`Blizzard_Communities\CommunitiesChatFrame.lua:128-133`).
- **The game's guild log.** `GetGuildEventInfo(i)` gives type, player1, player2, rank, year, month, day, hour
  (`Blizzard_Communities\GuildInfo.lua:165-170`), types invite, join, promote, demote, remove, quit (`:177-188`). The
  four numbers are time elapsed, going by `TimeUtil.GetRecentTimeDate` (`Blizzard_SharedXML\TimeUtil.lua:24-44`). Asked
  for with `QueryGuildEventLog()` (`GuildInfo.xml:451`), answered by `GUILD_EVENT_LOG_UPDATE`
  (`GuildInfoDocumentation.lua:471`).
- **The game's sentences for joins and leaves** (`ERR_GUILD_JOIN_S` and its kin) are not in the mirror : it has no
  global strings file. The names Dawnwatch looks for are from the retail client ; one that is missing is skipped.
- **Officer notes.** `C_GuildInfo.CanViewOfficerNote()` returns a bool and carries no restriction flag
  (`GuildInfoDocumentation.lua:38`) ; the game's guild window asks it before showing the note
  (`Blizzard_Communities\GuildRoster.lua:186`).
- **Inviting to a group.** `C_PartyInfo.InviteUnit(targetName)` (`PartyInfoDocumentation.lua:357-367`) is not marked
  protected ; it has `RequiresValidInviteTarget` and `SecretArguments = "AllowedWhenUntainted"`. The game calls it from
  plain click handlers with a name (`Blizzard_Communities\GuildRoster.xml:118`,
  `Blizzard_UnitPopup\Mainline\UnitPopupUtils.lua:100`). There is no global `InviteUnit` in this source.
- **`GetGuildRosterInfo` and `GetGuildRosterLastOnline` are in no file of this build's UI source.** The game's own
  guild window reads `C_Club` member records instead (`lastOnlineYear/Month/Day/Hour`, `ClubDocumentation.lua:1833-1836`).
  That the two globals exist and answer is a lead only : KinFolk calls both on this client (`Data\Members.lua:177-267`,
  notes at positions 7 and 8, rank position at 3), and an older beta's API list names them
  (`refs\forever-addon-kit\data\forever_api.json`). **Dawnwatch's roster, and its recognising of officers by rank
  position (0 is the Guild Master), rest on this lead.**
- **The guild bank.** The game's own bank window reads `GetNumGuildBankTabs`, `GetGuildBankTabInfo(tab)` (name, icon,
  viewable, can deposit, withdrawals, remaining), `GetGuildBankItemInfo(tab, slot)` (texture, count, locked, filtered,
  quality), `GetGuildBankItemLink(tab, slot)`, and asks for a tab with `QueryGuildBankTab(tab)`
  (`Blizzard_GuildBankUI\Mainline\Blizzard_GuildBankUI.lua:59-62, :186-204, :295`) ; 98 slots a tab (`:1`), at most 8
  tabs (`Blizzard_FrameXMLBase\Constants.lua:293`). `GUILDBANKFRAME_OPENED`, `GUILDBANKFRAME_CLOSED` and
  `GUILDBANKBAGSLOTS_CHANGED` are documented (`GuildBankDocumentation.lua:68-82`), as is
  `C_GuildBank.IsGuildBankEnabled` (`:11`). Lead : KinFolk asks for every tab from addon code when the bank opens
  (`Features\Bank.lua:234-237`) ; Bagnon_GuildBank is installed.
- **The player's group.** The game's raid frames read `IsInRaid()`, `GetNumGroupMembers()` and
  `GetRaidRosterInfo(i)` = name, rank, subgroup, level, class, class file, zone, online, dead, role, master looter
  (`Blizzard_CompactRaidFrames\Blizzard_CompactRaidFrameContainer.lua:366-396`). `C_PartyInfo.ConvertToRaid` is
  documented with `HasRestrictions` (`PartyInfoDocumentation.lua:134`). (For Dawnwatch 0.8.0.)
- **Loot.** `Enum.LootMethod` : Freeforall 0, Roundrobin 1, Masterlooter 2, Group 3, Needbeforegreed 4, Personal 5
  (`LootConstantsDocumentation.lua:6-18`) ; the master-looter list is in the mainline roll file
  (`Blizzard_UIPanels_Game\Mainline\GroupLootFrame.lua:188-308`, `OPEN_MASTER_LOOT_LIST`). The roll window reads
  `GetLootRollItemInfo(rollID)` (`:317`) on `START_LOOT_ROLL` (rollID, rollTime, lootHandle ; `LootDocumentation.lua:404`) ;
  the loot window reads `GetNumLootItems`, `GetLootSlotLink`, `GetLootSlotInfo` (`Mainline\LootFrame.lua:69, :227`).
  `GetLootRollItemLink` appears in no Blizzard file of this build. `C_LootHistory.GetSortedInfoForDrop` gives
  `itemHyperlink`, `winner` (`playerName`, `roll`, `state`), `rollInfos` (`LootHistoryDocumentation.lua:59-170`) ;
  `LOOT_HISTORY_UPDATE_DROP` (encounterID, lootListKey) says when a drop changes. (For Dawnwatch 0.8.0.)
- **Rolls.** `/roll` calls `RandomRoll(low, high)` (`Blizzard_ChatFrameBase\Shared\SlashCommands.lua:1251`). The
  sentence of the result (`RANDOM_ROLL_RESULT`) is not in the mirror. (For Dawnwatch 0.8.0.)
- **Simulated only.** `addons\Dawnwatch` 0.7.0 : every mechanism above runs against stand-ins in `tests\dawnwatch`
  (`mock_chat.lua`, `mock_roster.lua`, `mock_bank.lua`, `mock_officers.lua`), which answer the way installed addons use
  these functions, not the way the game does.

### Three installed addons and what they offer another addon (read 2026-11-20, for Dawnwatch 0.9.0)

Read from the installed copies in `Interface\AddOns`. Leads about those addons, not about the game ; each can change
in its next version.

- **OpenMap v0.8.10** (MIT ; `## X-Curse-Project-ID: 1735937`) has a public interface, `OpenMapAPI` (`API.lua` ;
  `major = 1`, `version = 4` ; "nothing in it is changed or taken away without a new major version"). Used by
  Dawnwatch : `IsStitched()`, `WorldFromMap(uiMapID, x, y)` -> u, v on its stitched Azeroth, `MapFromWorld(uiMapID, u, v)`
  -> x, y (beyond 0..1 where the view shows past the map), `ArtTopLevel()`, `ShowWorld(u, v, zoom)`,
  `RegisterCallback(owner, event, fn)` (CallbackHandler ; `OpenMap_StitchedChanged`, `OpenMap_ViewChanged`),
  `RegisterMenuToggle(owner, { id, label, get, set, icon })`. The map underneath the stitched view is
  `WorldMapFrame:GetMapID()` (`Map\WorldMap.lua:1549`). It still uses the game's own `WorldMapFrame`, so opening
  the map in a fight is no easier with it.
- **A lead about the game, from OpenMap** (`Map\Compat.lua:1-20, :58`) : "a frame level change on the map is
  restricted" in combat ; OpenMap waits for the fight's end before lifting other addons' icons above its art.
  Not seen here ; Dawnwatch now leaves its pins' frame levels alone in a fight.
- **TrueSpy 1.5.7** has no interface for other addons : its namespace is private, it makes no global table, and it
  tells of a contact only through `WeakAuras.ScanEvents` (`Detect.lua:167-168, :368, :963`). Its saved data is the
  global `TrueSpyDB` : `realms[GetRealmName()] = { history = { [name] = { wins, losses, class, level, ... } },
  kos = { [name] = { reason, added } }, deaths, kills, ... }` (`Core.lua:147-165`, `Detect.lua:361-364`). Names are
  "First Last" (`Core.lua`, `T.UnitFullName`). Its window opens with `SlashCmdList["TRUESPY"]("")` (`Core.lua:1103`).
  No license file.
- **KinFolk 0.18.21** has no interface for other addons either (no global but its saved data and its compartment
  function ; "All rights reserved"). Its saved data is the global `KinFolkDB` : `guilds[key]`, the key being
  `GuildName .. "@" .. realm` (`Features\Access.lua:42-48`), holds `crafters[nameKey] = { name, professions =
  { [professionName] = { skill, max, recipes = { recipe names }, details } } }` (`Features\Crafting.lua:214-262,
  :366-391, :668`).

### Camping, enemies in view, and the bags (looked up 2026-11-21, for Dawnwatch 0.10.0)

Nothing below has been seen running in the game through Dawnwatch. `docs\dawnwatch.md` says what the addon does
about each.

- **This game has a camping system of its own.** Leads, from three installed addons :
  - AtlasLootClassic's Cooking list for Forever names three recipes : "Expert Campfire Kit" (spell 1291341, skill
    40), "Journeyman Campfire Kit" (1283400, skill 18), "Basic Campfire Kit" (1229737, skill 4)
    (`AtlasLootClassic_Crafting\data-forever.lua:2698-2714`). So a kit is *made* by a cast with a campfire's name.
  - ForeverAuras' table of spell names (`SpellNameData.lua`) : "Basic Campfire" 818, 1290, 1229737, 1307227 ;
    "Journeyman Campfire" 1283400, 1307252 ; "Expert Campfire" 1291341, 1307237 ; "Bright Campfire" 7359, 7361,
    25085 ; "Welcoming Campfire" 1229739, 1289723 ; "Camp Tent" 1229432, 1229487, 1255248, 1307230 ; "Camp Chair"
    1229517, 1255250, 1307229 ; "Camping" 1290211, 1304323, 1308027, 1308302, 1310090 ; "Cozy Fire" 7353, 7358,
    1232234. Which of a name's numbers is the cast a player makes when using a kit is not in that table. **My
    guess, nothing more : the 13072xx batch** (1307227, 1307229, 1307230, 1307237, 1307252), because it holds one
    number for each placeable thing and none of the three recipe numbers.
  - The addon social_diary watches campfires. Its author's notes (`Features\Campfire\Capture.lua:1-60`, "probe, 14
    Oct") : sitting near a campfire puts a one-minute countdown on the player, the aura "Welcoming Campfire",
    spell 1229739 ; when it runs out the camp's benefits land, and a new minute starts a few seconds later if the
    player still sits ; other players' auras are open to addons out of combat ; the aura calls "raise errors
    rather than lie" while auras are secret. It asks `C_Secrets.ShouldAurasBeSecret()` first, then
    `C_UnitAuras.GetPlayerAuraBySpellID` on `UNIT_AURA` for the player. Read for what it found out ; no code of it
    is in Dawnwatch.
  - Attune counts a statistic "Times camped" (64222, `AttuneData.lua:3423`), and RXPGuides has quests "Camping
    101: <profession>" and a step "Use the /sit emote near the campfire" (`RestedXP-Skyborne.lua:1907-2093`).
- **Found in client source.** `UNIT_AURA` (`UnitAuraDocumentation.lua:647`). `NAME_PLATE_UNIT_ADDED` and
  `NAME_PLATE_UNIT_REMOVED` with a unit token (`NamePlateManagerDocumentation.lua:118-145`).
  `C_Item.GetItemCount(itemInfo, includeBank, includeUses, includeReagentBank, includeAccountBank)` returns a
  number and carries no restriction flag but `SecretArguments = "AllowedWhenUntainted"`
  (`ItemDocumentation.lua:451-468`). `BAG_UPDATE_DELAYED` (`ContainerDocumentation.lua:677`). Open and close
  events for the windows through which items arrive : `MERCHANT_SHOW` / `MERCHANT_CLOSED`, `MAIL_SHOW` /
  `MAIL_CLOSED`, `BANKFRAME_OPENED` / `BANKFRAME_CLOSED`, `TRADE_SHOW` / `TRADE_CLOSED`, `AUCTION_HOUSE_SHOW` /
  `AUCTION_HOUSE_CLOSED`, `TRADE_SKILL_SHOW` / `TRADE_SKILL_CLOSE`, each in its own documentation file.
- **The client was patched to 1.60.1.71037** (seen 2026-11-21 in `.\wf.ps1 status`). `.\wf.ps1 refs -DryRun` did
  not dry-run : it moved `refs\wow-ui-source` to 71037 (`734f065`, from `3d8abb1`). The patch is eight files, 63
  lines added and 49 removed : `BattleNetDocumentation.lua`, the friends list, `TargetFrame.lua`,
  `UnitPopupSharedUtils.lua`, `SmartNavigation.lua` and four lines of `Blizzard_WorldMap.lua` about gamepad
  focus. None of the API documentation files named in this file changed. File and line references written
  before this date are 70959's and were not checked again one by one.
- **Not possible, as far as is known.** Seeing a campfire (or any object) in the world from an addon : no function
  lists objects ; a world object had no nameplate here and its tooltip's name was a secret value (this file,
  "Observed in-game", 2026-11-09). Knowing who struck the player : the combat log is closed (above).
- **Simulated only.** `addons\Dawnwatch` 0.10.0 : camps that report themselves, the enemy count, the offers, the
  plan and its farm list run against `tests\dawnwatch\mock_auto.lua`, which answers the way the notes above say
  the game does.

### The game's own window parts, names, sounds (looked up 2026-11-22 for Dawnwatch 0.11.0 ; build 1.60.1.71037)

- **Found in client source : which template files this client loads.** `Blizzard_SharedXML.toc` lists
  `[Family]\SharedUIPanelTemplates.xml` (:193), `[Family]\NineSliceLayouts.lua` (:30) and, for this game alone,
  `[Game]\NineSliceLayoutOverrides.lua [AllowLoadGameType camelot]` (:31), whose comment says "the art made for
  Camelot doesn't match the exact size of the Mainline Standard art". With `[Family]` the Mainline folder (as
  for the colour picker, above), the templates are the retail client's, drawn with this game's art.
- **Found in client source : the parts Dawnwatch uses** (`Blizzard_SharedXML\Mainline\SharedUIPanelTemplates.xml`
  unless said) : `PortraitFrameTemplate` (keys `NineSlice`, `PortraitContainer.portrait`,
  `TitleContainer.TitleText`, `CloseButton`, `Bg` = `Interface\FrameGeneral\UI-Background-Rock`) ;
  `DefaultPanelTemplate` (the same without portrait and close button) ; `InsetFrameTemplate` (`Bg` =
  `UI-Background-Marble`) ; `UIPanelCloseButton` (atlas `RedButton-Exit`) ; `UIPanelButtonTemplate` (`Left`,
  `Middle`, `Right` = the file `Interface\Buttons\UI-Panel-Button-Up`, swapped for `-Down` and `-Disabled` by
  `SecureUIPanelTemplates.lua:36-79`) ; `UICheckButtonTemplate` (`Shared\Button\CheckButtonTemplates.xml` :
  the files `UI-CheckBox-Up`, `-Down`, `-Highlight`, `-Check`) ; `InputBoxTemplate` and `SearchBoxTemplate`
  (`Shared\InputBox\InputBoxTemplates.xml` : `Common-Input-Border`, atlas `common-search-magnifyingglass`) ;
  `TooltipBackdropTemplate` (`SharedTooltipTemplates.xml`, layout `TooltipDefaultLayout`, with
  `SetBackdropColor` and `SetBackdropBorderColor`) ; `WowStyle1DropdownTemplate`'s arrow, atlas
  `common-dropdown-a-button` (`Blizzard_Menu\Mainline\MenuTemplates.xml`).
- A window's `NineSlice` child has a level of its own (no `useParentLevel`, `:467`, `:484`) and draws its
  pieces in the BORDER layer (`NineSlice.lua:168`) ; an inset's and a tooltip plate's use the parent's level
  (`:333`, `SharedTooltipTemplates.xml:19`). So what Dawnwatch lays on a window sits in a child frame, with
  its grounds in BACKGROUND and its words in OVERLAY.
- Other classic image files still named by this build's files : `UI-QuestTitleHighlight` (19 places),
  `UI-ScrollBar-Knob` (27), `UI-Common-MouseHilight` (93), `UI-PlusButton-Up`, `UI-MinusButton-Up`,
  `UI-TooltipDivider-Transparent`.
- **Names.** Lead (the installed addon TrueSpy 1.5.9, its author's notes at `Core.lua:26-46`, read for what
  they found ; no code of it is used) : "On World of Warcraft: Forever a character has a first name and a
  surname, and UnitName hands them back as two values (the second value is the realm on every other
  client)" ; and the sender of an addon message is written "as the chat system writes it (a realm after a
  hyphen, and on Forever the surname too)", which that addon tests in two forms, "First Last" and
  "First-Last". Borne out by Dawnwatch's own data (above : 212 hostile players under one word, guild chat
  under two, the character's folder hyphenated) and by the user's screenshots. Until 0.10.2 Dawnwatch read
  the first value alone and cut every name at its first hyphen : hostile players and the player were known
  by first name. That is why its bridge to TrueSpy's kill-on-sight list (whole names) can never have
  matched, and likely why no death recap name ever equalled a listed one.
- **Sounds.** `Blizzard_SharedXML\Mainline\SoundKitConstants.lua` names the game's sounds (`SOUNDKIT`) :
  among them `RAID_WARNING` 8959, `READY_CHECK` 8960, `ALARM_CLOCK_WARNING_1/2/3` 18871, 12867, 12889,
  `PVP_THROUGH_QUEUE` 8459, `PVP_ENTER_QUEUE` 8458, `IG_PVP_UPDATE` 4574, `RAID_BOSS_EMOTE_WARNING` 12197,
  `IG_PLAYER_INVITE` 880, `TELL_MESSAGE` 3081, `UI_BNET_TOAST` 18019, `MAP_PING` 3175,
  `IG_QUEST_LIST_COMPLETE` 878, `TUTORIAL_POPUP` 7355. `PlaySound(soundKitID, channel, ...)` returns
  `success` and a handle (`SoundDocumentation.lua:52-70`) ; Blizzard's own code passes the channel as a word
  ("SFX"). `C_VoiceChat.SpeakText(voiceID, text, rate, volume, overlap)` (`VoiceChatDocumentation.lua:864`).
  Whether the sound data behind a number is in this client is not in the interface files.
- **The addon TrueSpy 1.5.9, read for what it does** (2026-11-22, for Dawnwatch 0.12.0 ; no licence file, so
  nothing of it is copied). Its English text file is the list of what it offers (`Locales\enUS.lua`, 925 lines).
  Leads from it about this client : it detects by `NAME_PLATE_UNIT_ADDED`, `PLAYER_TARGET_CHANGED` and
  `UPDATE_MOUSEOVER_UNIT` and says in its own text that "this client keeps the combat log closed to addons" ;
  it speaks through `C_VoiceChat.SpeakText` ; its sounds are `READY_CHECK`, `RAID_WARNING`,
  `ALARM_CLOCK_WARNING_3` and the number 8212, and whatever LibSharedMedia holds ; its windows use
  `UIPanelButtonTemplate`, `InputBoxTemplate`, `UICheckButtonTemplate`, `UIPanelScrollFrameTemplate`,
  `BackdropTemplate` and classic image files (`UI-DialogBox-Border`, `UI-Tooltip-Border`,
  `UI-QuestTitleHighlight`), which fits what this build's own files name. Its saved data : `TrueSpyDB.realms[realm]`
  with `kos[name] = { reason, added }`, `history[name]` (`wins`, `losses`), `ignore[name] = true`, `deaths`.
- **Simulated only.** Dawnwatch 0.12.0's watch, sounds, group channel and wins run against
  `tests\dawnwatch\mock_spy.lua` ; the group's addon channel ("PARTY", "RAID") is assumed to work as the guild's.
- **A fault of Dawnwatch's own, found by a test of the new look** : the hub took a key that names both a page
  and its section (Settings, Board) for the section, and a section opens on its page last looked at. So the
  tab "Settings" on the Automatic page led to the Automatic page, since 0.10.0. Mended in 0.11.0.

## Still unverified

Added 2026-11-20 with Dawnwatch 0.6.0 (the steps are in `docs\dawnwatch.md`, "In-game acceptance") :

| Question | Evidence so far | How to find out |
|---|---|---|
| Are addon messages to the guild held back during open-world combat | the lockdown result and both lockdown questions exist ; when they are true is not readable from Lua source | step 12 : call in a fight ; `/dw diag` in a fight, line "Messages held by the game now" |
| Does this client take a waypoint on its zone maps (`CanSetUserWaypointOnMap`) and draw it | the API and the map's provider are there | `/dw diag`, line "Game waypoint on this map" ; step 7, look at the map |
| Do Dawnwatch's own pins show on the world map at the right place, and stay the right size when the map is zoomed | built the way the game places pins ; other addons draw pins here | step 3 and step 7 |
| What does `UnitName("player")` give, the full "First Last" or one word | KinFolk's notes | `/dw diag`, line "You" : it shows both when they differ |
| Is a hostile player's name readable when targeted in the open world, in and out of combat | readable outside instances for a world object (2026-11-09) | step 15 |
| May an addon read names from `C_DeathRecap.GetRecapEvents` | documented without a flag | die to anything, then `/dw diag`, line "Death recap for addons" |
| Does `C_TradeSkillUI.GetAllRecipeIDs` exist and give the whole list | KinFolk calls it here | open a profession book, `/dw diag`, lines "Profession book" and "Last profession read" |
| Does the map-to-world conversion agree with `UnitPosition` and with `GetMapWorldSize` (yards) | conversion "ok" on 2026-11-11 ; the width was never compared | `/dw diag`, line "Distance in yards" |
| Which spell number does lighting a campfire report | four candidates in an installed addon's data | step 26 ; `/dw diag`, line "Camp cast recognised" |
| Does a whisper drafted by setting the box's target send to a two-word name | the game's own code does the same for Battle.net whispers | step 21 or 24 : press Enter on the draft |
| Does `C_Spell.IsSpellHarmful` answer for the player's own casts | documented | Watch tab : cast on an enemy before being hit, "First blow" reads "You struck first" |

Added 2026-11-21 with Dawnwatch 0.10.0 :

| Question | Evidence so far | How to find out |
|---|---|---|
| Which spell number does using a campfire kit report (and a tent, a chair) | names and numbers in ForeverAuras ; the three recipe numbers in AtlasLoot | light one, `/dw diag`, line "Camp casts seen" : every cast with "camp" or "tent" in its name, with its number |
| Does crafting a kit report a cast Dawnwatch takes for a fire | the recipe numbers are excluded ; a recipe of the open book is excluded | craft one : nothing must be reported (step 65) |
| Is the countdown aura 1229739, and readable by `GetPlayerAuraBySpellID` | social_diary's notes | sit by a fire, `/dw diag`, line "Sitting by a campfire" |
| How long does a campfire burn, and does its kind change what sitting gives | none | watch one ; decides whether 30 minutes and "packed up when left" are the right lifetimes |
| In a fight : are nameplate units' player and attackable flags readable, and who they aim at | names were readable out of combat (0.6.0's saved data) | `/dw diag` in a fight with hostile players in view, line "Enemies in view" |
| Does `C_Item.GetItemCount` answer addon code, with the bank counted in | documented without a restriction | `/dw diag`, line "Bag counts" |
| Does `GetRecipeSchematic` give `outputItemID` and `quantityMin` here | documented | plan a recipe with a material you can make : it must be broken down (step 71) |
| Is a shift-clicked item handed to `ChatFrameUtil.InsertLink` (so that the Plan page can catch it) | the game's own code inserts links through it | step 74 |

Added 2026-11-22 with Dawnwatch 0.10.1 :

| Question | Evidence so far | How to find out |
|---|---|---|
| In a fight and at the moment of death : does `UnitIsUnit(token .. "target", "player")` answer for a hostile player's nameplate, and is their name readable | 0.10.0's offer came up in the user's fights, by one of two paths (above) ; names were readable out of combat | die to a hostile player, `/dw diag`, line "Last death" : "N known to be on you". 0 with a player on you means the "killed twice" call cannot work from aiming alone |
| Does the death recap name the killing blow to an addon | **yes, names are readable** (from disk 2026-11-22, 30 of 30 deaths) | settled for names |
| In what form does the recap name a player, and does an event carry `sourceGUID` or `sourceFlags` | the structure is documented without fields ; no recap name equalled a listed player's in 30 deaths | die to a player, `/dw diag`, `/reload` : the line "Death recap of it" and `death.rc` on disk |
| Is the recap read 0.6 s after `PLAYER_DEAD` the recap of that death | it was there at all 30 | `death.rc.age` on disk : the newest blow's age in seconds |
| Has any Dawnwatch message gone round the guild channel | **no, never, until 0.12.0** : it held everything on a wrong reading of `AreOutgoingAddonChatMessagesRestricted` (above). With 0.12.1 : not known yet | `/dw diag` : "Messages: sent N" above 0 ; the hub's bottom line ("Guild link: ... heard you") with a guildmate who has it ; the character's saved `me` and the guild tables after a `/reload` |
| What does `UnitName` give for a player | **lead : first name and surname as two values** (TrueSpy's notes ; fits Dawnwatch's saved data and the user's screenshots) | `/dw diag`, line "You" : since 0.11.0 it shows the whole name and both of the client's values |
| How do the game's own window parts look under Dawnwatch (portrait, cast over the stone, plates, tabs) | the templates and images are named by this build's files | a screenshot of `/dw` (step 75) ; `/dw diag`, line "Windows" |
| What does the game name a neutral town (`GetSubZoneText`, `GetMinimapZoneText`), and does `IsInInstance` say "pvp" in a battleground, `C_PvP.GetZonePVPInfo` "sanctuary" where it should | `GetZonePVPInfo` is documented (`PvpInfoDocumentation.lua:847`, returns `pvpType`) ; the user's screenshots show "Steamwheedle Port" and "Morgan's Vigil" over the minimap | `/dw diag` in Booty Bay and in a battleground, line "This place" (steps 90, 91) |
| Which of the game's named sounds does this client have data for | the names and numbers are in `SoundKitConstants.lua` ; the data is not in the interface files | `/dw sounds`, every Test button (step 82) ; `/dw diag`, line "Sounds" |
| Does an addon message sent to "PARTY" or "RAID" arrive here | the function is the same as for the guild ; TrueSpy shares over it | step 85 |
| Is `UnitIsDeadOrGhost` readable for a hostile target (a win is counted from it) | no secret flag in the documentation (above) | step 86 |
| Does `C_VoiceChat.SpeakText` speak with these arguments | documented : voiceID, text, rate, volume, overlap | tick "Say alerts aloud", meet an enemy |
| In which form does an addon message's sender arrive ("First Last", "First-Last", with a realm) | TrueSpy tests two forms | the character's saved `me` after a session with a guildmate : set only if it differs from the unit's name |

| Question | Lead | How to settle it |
|---|---|---|
| Lua runtime version at run time | static: 5.1 syntax only | `/wfprobe`, section "lua runtime" (`_VERSION` and the syntax tests) |
| `GetBuildInfo()` `interfaceVersion` is 16001 | installed TOCs, wiki | `/wfprobe`, section "client" |
| Which TOC file wins when `X.toc`, `X_Camelot.toc`, `X_Forever.toc`, `X_Mainline.toc` all exist | wiki: game-type suffix, then `_Mainline`, then plain | `/wfprobe`, section "toc handling" (the probe ships all four) |
| Is the token `forever` recognised by `[AllowLoadGameType]`, or just tolerated | wiki says both `camelot` and `forever` are valid | `/wfprobe`, "toc handling": compare `forever` with the made-up control token |
| Hyphenated suffix (`QuestieTrace-Camelot.toc`) is honoured | none | `/wfprobe addon QuestieTrace` |
| Are `/run`, `/dump`, `/tinspect` enabled; current `scriptErrors` value | client source shows the gate | `/wfprobe`, section "debugging support" |
| Do `PLAYER_LOGOUT` and `ADDONS_UNLOADING` both run before SavedVariables are written | none | second `/wfprobe` after one `/reload` ("previous session" line) |
| XML `<Script file>` paths resolve against the addon root as well as the XML's folder | inferred: RXPGuides `DB\forever.xml` uses `DB/shared.lua` and the addon runs | `/wfprobe api RXP` style spot check on a symbol defined in `DB\shared.lua`, or a two-file test addon |
| A UTF-8 BOM in a TOC is harmless | inferred: Pawn and AtlasLootClassic ship one | `/wfprobe addon Pawn` (loaded, not flagged out of date) |
| When exactly unit identity becomes secret (instances, combat, PvP) | NPCTime error counts | see [example-NPCTime.md](example-NPCTime.md), "What to measure next" |
| Developer console and `ExportInterfaceFiles code` work on this client | common on Blizzard clients | launch with `-console`; only needed if the mirror ever lags the client build |
| Does `==`/`~=` between a secret and `nil`, or a plain `if secret then`, raise an error | recorded errors show ordering comparisons, boolean tests of secret booleans and table keys do | treat as "raises": test with `issecretvalue()` first. Settle with a throwaway addon if it ever matters |
| Is the `Minimap` frame protected on this interface (another addon tying a secure frame to it would make it so) | client source: not declared protected | `/wfprobe api Minimap.IsProtected` shows only that the method exists; ask in game with `/run print(Minimap:IsProtected())` if `/run` is enabled |
| Do `GetLootSourceInfo`, `MuteSoundFile`, `UnmuteSoundFile`, `IsMouselooking`, `GetCameraZoom` exist here | neither documented nor called by Blizzard's Lua for this build; Lueur guards each | `/wfprobe api GetLootSourceInfo MuteSoundFile UnmuteSoundFile IsMouselooking GetCameraZoom` |
| Can an addon call `C_UI.Reload()` from an edit box's Enter handler | documented without restrictions | Claude Console: Enter on an empty line with a message queued must reload the UI |
| Does an addon-created `ScrollingMessageFrame` copy dragged-over text (`CopyToClipboard` has `HasRestrictions`) | Blizzard's console does it from Blizzard code | Claude Console: drag over a line; the footer should say "copied N characters" |
| Does a one-line `EditBox` take a paste of several thousand characters whole, in one `OnTextChanged` or many | none | Claude Console: Ctrl+V of a long reply; it must appear complete |
| Do plain Up/Down recall `AddHistoryLine` entries with `SetAltArrowKeyMode(false)` | API exists | Claude Console: type two lines, press Up |
| Does a static TrueType font shipped in an addon folder load (`JetBrainsMono-Regular.ttf`) | Plater ships fonts the same way | Claude Console: the text is monospace; if not, the addon fell back to the game font |
| Does an edit box given focus at `PLAYER_LOGIN` keep it once the loading screen ends | none; the addon focuses again 0.3 s after `PLAYER_ENTERING_WORLD` | Claude Console: after sending, the cursor should be in the prompt without a click |
| Does a new file the bridge writes into an addon folder get read at the next `/reload` when its content changed while the game was running | `/reload` re-reads edited Lua files (README) | Claude Console: `/fetch` must show a reply that was not pasted |

Added 2026-11-10 with SongCompass 1.6.0:

| Question | Evidence so far | How to find out |
|---|---|---|
| Does `SetTexture` return `false` for an addon's own missing image, as it does for a game file | client source (above) | same line; and `/songcompass diag`, last line |
| Which way does `SetRotation` turn, and does it turn the shape of a plain coloured texture and of a text | documented, direction not stated; SongCompass counts a positive angle as counter-clockwise, as the game's minimap ring does | the ship's compass and the curved bar: see "Still to be seen" in `docs\songcompass.md` |
| Does `Minimap:GetCenter()` give plain numbers an addon may use to stand a frame beside the minimap | not looked up; other addons anchor to `Minimap` freely | SongCompass 1.8.0: `/songcompass dial` puts the ship's compass beside the minimap; if the chat or the result says otherwise, it did not |
| Does `UnitPosition` give a real height as its third value (`positionZ` in this client's documentation) or a flat 0 | documented; older clients gave 0 | `/songcompass diag`, line "Height:" (SongCompass 1.9.0) |
| Does `UnitGroupRolesAssigned` give TANK, HEALER or DAMAGER on this client, or always NONE | documented | in a party, Markers page, "Party and raid icons" = by role: shield, cross, sword, or the group's circle for everyone |
| Is `C_QuestLog.ReadyForTurnIn` / `IsComplete` true for a finished quest in the log | documented | a finished, watched quest shows a gold question mark on the compass |
| Is `GetStringWidth` right for a transparent font string that was never drawn | documented | a framed heading (any such theme): the frame is wide enough for the text |

Added 2026-11-17 with SongMacros 2.0.0:

| Question | Evidence so far | How to find out |
|---|---|---|
| Do targets written into a macro (`[@mouseover]`, `[@player]`, `[@pet]`, `[@focus]`) work on this client | an installed addon's notes say no ; a beta forum thread and two guides say yes (Macros for every class, above) | `/songmacros check` : `[@player]` should answer "yes on player" ; then any friend macro with nothing targeted should land on yourself |
| What does the client make of a condition it does not know | a guide : "treated as always true" | `/songmacros check`, the `[nosuchword]` entry |
| Do `[stance:N]`, `[nochanneling:X]`, `[equipped:Shields]`, `[pet]` / `[nopet]` exist here | used in guides' macros for this game | a warrior's stance macro outside its stance ; Missiles pressed twice ; `/songmacros check` |
| Does `C_SpellBook.FindSpellBookSlotForSpell` take a name, and does the whole-book walk give the learned spells | documented | `/songmacros list` : no line "The game would not say which spells you know", and the left-out list names only spells the character lacks |
| Do passive talents (Vanguard) show in the spellbook | none | a warrior with Vanguard : the Charge macro reads `[stance:1/2]` |
| Does a pet's spell (Spell Lock) show in the pet's bank of the spellbook | documented (`HasPetSpells`, bank 1) | a warlock with the Felhunter out : the `/songmacros` window offers SpellLock (`/songmacros add` writes it) |
| Do the spells no source of this game names exist under their old names (Kick, Blind, Counterspell, Polymorph, Pummel, Shield Bash, Intercept, Hammer of Justice, Cleanse, Purge, Fear, Banish, the resurrections, Shoot) | older versions of the game ; some used by name in guides | `/songmacros list` on a character of the class : a macro written means the name is right, one left out for a spell the character has means it is not |
| Is there a stance bar for a warrior with one stance, and for a rogue or priest | none | `/songmacros list` : the line "Stances on your bar" |

Added 2026-11-18 with SongMacros 2.1.0 (the window):

| Question | Evidence so far | How to find out |
|---|---|---|
| Does the window look right and take clicks : the list, the boxes, the editor, the buttons | built like SongCompass's options window ; simulated | `/songmacros` on any character |
| Does the text box of many lines take the keyboard on a click anywhere in it, grow with its text and scroll | the same construction as SongCompass's text sheet ; `OnCursorChanged` documented | select a macro, click in the text, type a dozen lines |
| Does a tick write the macro, and an untick delete it, outside a fight | `CreateMacro` / `DeleteMacro` are what the game's own window calls ; other addons have made macros in this install ; **writing : yes** (2026-11-20, from the disk : 18 macros written on a druid, see "Observed in-game") ; deleting not seen | tick Cat, look in `/macro` on the character's tab ; untick it |
| Does `EditMacro(index, name, nil, body)` rename a macro from an addon | the game's own window calls it with a name (`Blizzard_MacroIconSelector.lua:112`) | keep a macro of your own, rename it in the window, Save : the one in `/macro` should carry the new name |
| Does `UPDATE_MACROS` reach an addon when a macro is changed in the game's own window | documented ; the game's window listens for it | with both windows open, change a macro in `/macro` : the SongMacros list should follow within a moment |
| Does `C_Macro.GetSelectedMacroIcon` give the picture the player chose | documented ; used by the game's window | keep a macro that has a picture of your choosing, untick it, tick it : same picture |
| Is the account-wide file (`SongMacrosDB`) shared by another character of the class | the TOC line is the standard one | keep a macro "for every druid", log in on a second druid, `/songmacros` |
| Does the game's list of addons (the compartment by the minimap) and its options list show SongMacros | the TOC line and `Settings.RegisterCanvasLayoutCategory`, as SongCompass has them | look for SongMacros in both |

Added 2026-11-20 with Dawnwatch 0.7.0 (the steps are in `docs\dawnwatch.md`, "In-game acceptance") :

| Question | Evidence so far | How to find out |
|---|---|---|
| Do `GetGuildRosterInfo` (rank position at 3, notes at 7 and 8) and `GetGuildRosterLastOnline` exist and answer as KinFolk reads them | lead only ; neither is in this build's UI source | `/dw roster` : ranks, notes and "Last online" filled in ; the Officers section shows for the Guild Master |
| Does the game take a guild-chat line from an addon's own box on Enter | KinFolk does it on this client ; another addon's automated call was blocked | `/dw chat`, type a line, Enter, in and out of a fight : the line appears once, no "blocked" notice |
| What a refusal looks like : noticed during the call, or a moment later | both paths simulated | the page says the line is in the game's chat box, or chat prints "The game refused your last line" |
| Is `C_ChatInfo.InChatMessagingLockdown()` true in open-world combat | not known (asked since 0.6.0) | `/dump C_ChatInfo.InChatMessagingLockdown()` in a fight |
| Do `ERR_GUILD_JOIN_S`, `ERR_GUILD_LEAVE_S`, `ERR_GUILD_REMOVE_SS`, `ERR_GUILD_PROMOTE_SSS`, `ERR_GUILD_DEMOTE_SSS` exist | names from the retail client ; no strings file in the mirror | `/dump ERR_GUILD_JOIN_S, ERR_GUILD_LEAVE_S, ERR_GUILD_REMOVE_SS` |
| Does the guild log answer, and are its numbers "ago" | client source for the shape | `/run QueryGuildEventLog()` then `/dump GetNumGuildEvents()`, `/dump GetGuildEventInfo(1)` |
| Does `C_PartyInfo.InviteUnit` take the roster's "First Last" name from a click | client source ; KinFolk does it | Roster, select someone online, Invite : the game's own "invited" line |
| May addon code ask the bank for every tab (`QueryGuildBankTab`) and read the slots that arrive | client source for the functions ; KinFolk does it | open the guild bank, then `/dw diag` : "Guild bank: ... N tabs read at the last visit" ; `/dw bank` lists the items |
| Does the full recipe list include recipes not learned (`learned == false`) | the full list answers here (seen on disk, 0.6.0) ; whether it holds unlearned ones is not known | open a profession book, `/dw diag` : "Last profession read ... N listed as not learned" |
| Does the minimap button sit on the rim and drag round it | plain frame on `Minimap` ; simulated | look, drag |
| Does a 0.6.0 client still read the hello of 0.7.0 (one more field at the end) | decoder tested only | one client on each version |
| What does the soft-reserve sheet's export look like (heading names, quotes) | not found documented ; Dawnwatch 0.8.0 reads by heading names (Name, Item, ItemId, Plus) and plain lines | paste a real export into `/dw reserves` ; the page names what it could not read |
| What does a Raid-Helper event export look like | not found documented ; other addons take its CSV, its JSON or plain names (search summaries) ; Dawnwatch reads all three by field names | paste a real export into `/dw signups` |
| Which loot methods does this game offer, and which events come with a drop | the enum and both windows are in the client source | loot in a group, then `/dw diag` : "Raids" ; `/dw loot` lists the drop or not |
| Does `RANDOM_ROLL_RESULT` exist, and does a `/roll` arrive as `CHAT_MSG_SYSTEM` in a raid | retail does both | `/dump RANDOM_ROLL_RESULT` ; a roll-off on `/dw loot` shows the rolls |
| Does the game take a raid-chat line from an addon's click | as for guild chat : not known | Announce and Take Rolls : in raid chat, or in the game's chat box |
| Does `C_LootHistory` name winners here | documented | after a need/greed roll, the log on `/dw loot` |
| Are frame levels on the world map restricted in a fight | a lead from OpenMap's code | with OpenMap or without : a call in a fight, press M, look for the pin and for a "blocked" notice |
| Do Dawnwatch's pins sit right on OpenMap's stitched map | its API file ; simulated | steps 57 and 58 of `docs\dawnwatch.md` |
| Do TrueSpy's and KinFolk's saved data have the layout read here, in the versions installed when it is tried | their installed code | `/dw diag` : "Other addons" |


## Public sources consulted

Leads only. The installed client and its matching UI source decide.

| Source | Client version it describes | Used for | Status |
|---|---|---|---|
| https://www.curseforge.com/wow/addons/raid-list-inviter , https://www.curseforge.com/wow/addons/raid-helper-bridge , https://www.curseforge.com/wow/addons/raidplanninghelper , https://www.curseforge.com/wow/addons/raid-helper-helper , https://www.curseforge.com/wow/addons/softres-tracker (search summaries, 2026-11-20) | other games' versions | how other addons take Raid-Helper sign-ups (its CSV download, its event JSON, plain names ; statuses Absence, Bench, Tentative, Late ; Discord names mapped to characters) and that a soft-reserve sheet's CSV export can be pasted into an addon | leads only ; no export layout was shown, and none of these addons was read or installed |
| https://github.com/Gethe/wow-ui-source (branch `forever`, commit `9dc84f0d`) | `version.txt` = 1.60.1.70862 | Blizzard UI source and API documentation | Same build as the installed client; treated as client source. Blizzard's code, reference only, not committed. |
| https://github.com/funkydude/SexyMap (branch `master`, fetched 2026-11-10; eight files in `refs\SexyMap`) | its TOC lists interface 16001 and it ships `Init_Camelot.lua` (`isForever = true`) | how a successful addon builds its themes: a stack of tinted, blended, turning images, and a backdrop behind its zone text | License in its TOC: "All Rights Reserved: You are free to fork and modify on GitHub, please ask us about anything else". Studied only; no code, preset or image is in SongCompass. Its presets name game textures by file number, which is a lead that those exist on this client, not a confirmation |
| https://warcraft.wiki.gg/wiki/TOC_format | says Camelot/Forever game type and suffix arrived in patch 1.60.1; lists Forever interface 16001 | TOC suffix priority, game-type tokens, `/reload` rescans, 1024-character lines | Tokens `camelot`/`mainline` confirmed in client source; suffix priority, `forever` token and `/reload` discovery still unverified |
| https://wowforeverguides.com/addons/api-cheatsheet , https://wowforeverguides.com/addons/patterns , https://wowforeverguides.com/addons/developers | Forever beta (interface 16001 described as the beta value) | seen as search summaries only | `WOW_PROJECT_CAMELOT = 18` matches client source; nothing else relied on |
| https://github.com/Shtian/bff-wow/issues/3 | Forever beta | search summary: both `_Forever` and `_Camelot` suffixes read; CurseForge packager knows only `_Camelot` | unverified |
| https://github.com/wowsims/exporter/pull/73 | Forever (unspecified build) | search summary: "Forever runs on the retail client" | consistent with `gx.log` and the mainline-family evidence |
| https://github.com/VulcanWL/WarLegendRaidTool/issues/22 | UI source 1.60.1 (70862) | pointed at the mirror commit | confirmed by cloning |
| https://github.com/Atraeau/WoW-Addons (`docs\`, commit `466be5e` of 2026-11-10 ; cloned to `refs\forever-api-exports`) | Forever API export | checked that the functions Dawnwatch calls are listed (`C_Map`, `C_ChatInfo`) | a lead ; the installed client's own source decides |
| https://github.com/Thunderz96/forever-addon-kit (commit `8dc2976` of 2026-09-25, MIT ; cloned to `refs\forever-addon-kit`) | Forever beta 1.60.1.69893 to 70009 | its findings page (retail API on interface 16001, restricted combat log, registering an unknown event raises) and its captured API list `data\forever_api.json` (6045 globals : `GetGuildRosterInfo`, `GetProfessions`, `OpenWorldMap`, `C_TradeSkillUI.GetAllRecipeIDs` are in it) | a lead for an older build ; its "saved variables are never loaded" was a beta bug, saved variables load on this client (observed 2026-11-09) |
| https://github.com/sjdodge123/mailworthy (commit `0f84c77` of 2026-11-18 ; cloned to `refs\mailworthy`) | Forever 1.60.1.70790 | how it reads the profession book (`TierCheck.lua` : `GetBaseProfessionInfo`, `GetRecipeInfo`, `GetRecipeSchematic`, the filtered list) ; it says `GetAllRecipeIDs` "is not in Forever's Lua", which is true of the source and contradicted by KinFolk's use of the function | studied, nothing copied |
| https://us.forums.blizzard.com/en/wow/t/mouse-over-macro-healing-help-needed/2367341 | Forever beta, 2026-09-30 | players' reports on mouseover macros and the game's Mouseover Cast option (read as a summary, 2026-11-17) | unverified ; no Blizzard post in the thread |
| https://support.curseforge.com/en/support/solutions/articles/9000197279 (moderation policies, last changed 2026-10-22), https://support.curseforge.com/en/support/solutions/articles/9000196615-known-issues , https://blog.curseforge.com/how-to-pass-moderation-review-on-curseforge-2/ (2025-02-09) | CurseForge, not the game | read 2026-11-20 for SongMacros's page : avatars 400 x 400 and not WebP, a summary of one sentence that does not copy the description, a zip with one root folder named as the TOC, a file of the type Release for the project to show in the app | CurseForge's own pages ; the list of "file processor" rejections (9000210425) was read only as a search summary |
| https://wowforeverinfo.com/guides/addons/ ("Updated 9 Nov") | Forever | says CurseForge marks files for this game "Forever (game version 1.60.1)" | a players' guide ; not seen on CurseForge's own pages |
| https://wow4ever.quest/en/articles/macros-wow-forever | Forever, article of 2026-09-28 | macro conditions and commands it uses ; says spell names are from the client, does not say the macros were tested (read as a summary) | unverified |
| https://www.chaosboost.com/articles/wow-forever-macros-for-all-classes | Forever, 2026-11-11, updated 2026-11-17 | renamed spells, the Mouseover Cast option, example macros per class ; a boosting site quoting Method, Icy Veins, forum posts (read as a summary) | unverified |

### Dawnwatch 0.18.0 (2026-11-24): window size, raid groups, rolls, the chat box

| What | Kind | Source |
|---|---|---|
| A frame can be made resizable and sized by the mouse within bounds: `SetResizable`, `SetResizeBounds(minW, minH, maxW, maxH)`, `StartSizing`, `StopMovingOrSizing`; `OnSizeChanged` tells a new size | client source | `SimpleFrameAPIDocumentation.lua:1437-1458, 1559` |
| The UI scale and the screen's size changing are told: `UI_SCALE_CHANGED`, `DISPLAY_SIZE_CHANGED` | client source | `UIManagerDocumentation.lua:91`, `VideoDocumentation.lua:137` |
| The game's own resize grip images `Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up/Down/Highlight` | client source | `SharedUIPanelTemplates.xml:1642-1653` (PanelResizeButtonTemplate) |
| Moving raid members between groups: `SetRaidSubgroup(index, group)`, `SwapRaidSubgroup(a, b)` | lead | called by this build's `Blizzard_RaidUI.lua:601-607` and `RaidFrameSocialView.lua:374-381`; not in its API documentation; unverified in game |
| `/roll` for the player: `RandomRoll(low, high)` | client source | `PlayerScriptDocumentation.lua:1590` |
| A line put in the chat box for the player to send (`/ginvite name`): `ChatFrameUtil.OpenChat` or `ChatFrame_OpenChat` | lead | the same call `Compat.DraftWhisper` has used since 0.6.0; unverified in game |
| Guild invites from an addon: `C_GuildInfo.Invite` exists, KinFolk says only the player may invite | lead | `GuildInfoDocumentation.lua:170`; Dawnwatch never calls it. Until 0.25.1 it drafted /ginvite in the chat box, which KinFolk's author found refused too: see 0.25.1 |
| The game calendar: `C_Calendar.CreateGuildSignUpEvent`, `EventSetTitle/Date/Time`, `AddEvent` (marked HasRestrictions), `EventGetInvite` | client source | `CalendarDocumentation.lua:11-14, 185, 246`; **not used**: sign-ups are Dawnwatch's own (the calendar bridge is left for later) |
| Raid nights, lineups, points, loot answers, recruits, activity: everything between guildmates | unverified | the mock client only; checklist steps 114-119 |

### Dawnwatch 0.18.1 (2026-11-24): attunements of the whole guild

| What | Kind | Source |
|---|---|---|
| Attune keeps per character `attuned[id] = percent`, `done["attune-step"]` and `next["attune-step"]` (the steps to do next), `survey` (when its survey last heard them) | observed | the maker's `Attune.lua` saved data, read for key names and counts only: 10 characters, 7 the player's own with done steps, 3 guildmates never surveyed (`survey` 0, no steps) |
| Attune's steps: `Attune_Data.steps` = `{ ID_ATTUNE, ID, TYPE, STEP, LOCATION, ID_WOWHEAD, FOLLOWS, STAGE, FOLLOW }`; its words for them `AttuneLang["Q1_<quest>"]`, `["N1_<npc>"]`, `["I_<item>"]` | client source (an installed addon) | Attune 16001-45 `AttuneData.lua:101`, `Attune.lua:1396-1418, 2342, 2429, 2484`; read for the layout only (no licence) |
| Whether a quest was turned in: `C_QuestLog.IsQuestFlaggedCompleted(questID)` | client source | `QuestLogDocumentation.lua:916`; Attune uses it too (`Attune.lua:721`) |
| Attunement progress told between guildmates (`AU`, `AK`, `AB`) | unverified | the mock client only; checklist step 120 |

### Dawnwatch 0.18.2 (2026-11-24): versions, the update notice, standalone

| What | Kind | Source |
|---|---|---|
| An addon cannot read a web page (CurseForge included): the game gives addons no way onto the internet | lead | how addons work in every client of this family; this client's API documentation was not searched for it. So the version on CurseForge is typed by an officer and told on the guild channel (`DV`) |
| Every Dawnwatch since the first sends its version in its hello (`H`, field `ver`) | observed in our own code | `Features\Roster.lua`, `Roster.Hello`; read back by the Versions page |
| `## OptionalDeps` only orders loading: an addon listed there that is missing does not stop Dawnwatch loading | lead | how the field works in this client family; not seen on this client with one of them missing |
| The version message (`DV`), Ask Everyone, attunement words (`AW`) between guildmates | unverified | the mock client only; checklist steps 121-123 |

### Dawnwatch 0.18.4 (2026-11-24): what guildmates reported from the game

| What | Kind | Source |
|---|---|---|
| A guildmate's call reaches others on the user's realm: two guildmates saw its pin | observed (guildmates' report) | Discord messages the user passed on, 2026-11-24 (names not kept); the first sign that a Dawnwatch message went round the guild channel there |
| The pin that stayed after the call ended was the game's own waypoint (Show on Map or the map-pin link set it) | lead | their words "little pin"; Dawnwatch's own pin leaves with the call in every test, the waypoint was never taken away before 0.18.4 |
| A guildmate's Dawnwatch read their new professions' books (Mining, Blacksmithing) | observed (guildmate's report) | same messages: "Addon picked up my new ones but also kept the old" |
| Dropped professions forgotten from the game's skill lines (`C_SkillInfo.GetSkillLineInfoByID`) | unverified | whether this client answers it is still checklist step 107; the by-hand ways do not need it |

### Dawnwatch 0.18.5 (2026-11-24): icons and links

| What | Kind | Source |
|---|---|---|
| The rogue's Poisons window is read as a profession book: number 40, name "Poisons" | observed (saved data) | Dawnwatch's saved data on the user's disk, read 2026-11-24 for profession names and numbers only; left out since 0.18.7 |
| WoW Forever has no Inscription and no Jewelcrafting | observed (the user) | the user's messages, 2026-11-24 (ForeverAuras' texture lists name both, so they proved nothing) |
| `SetItemRef(link, text, button)` from an addon opens a link as a click in chat does | lead | what the game's chat frames call on a click; not seen on this client |
| A whisper carrying `C_Item.GetItemInfo`'s own item links is taken by the server | lead | links made by the client are the ones chat sends; hand-made links are not used. Checklist step 129 |
| `GetItemInfoInstant(itemID)` gives an item's icon from the client's own data, without the server | lead | its fifth value, as the API has long had it; used only when `GetItemIconByID` gives nothing |

### Dawnwatch 0.19.0 (2026-11-24): recruiting, welcomes, keys

| What | Kind | Source |
|---|---|---|
| The saved chat settings hold the joined channels by number only (1, 2, 22, 42, 46, 47 for one character), not by name | observed (saved data) | `WTF\...\chat-cache.txt`, section CHANNELS, read for its shape only; so Dawnwatch reads channel names from the game at run time |
| The game's channel list: `GetNumDisplayChannels`, `GetChannelDisplayInfo(i)` = name, header, collapsed, number, count, active, category (`CHANNEL_CATEGORY_WORLD` ...) | client source | `Blizzard_Channels\Mainline\ChannelList.lua:59`, `ChannelFrame.lua:552, 1057` |
| A channel line: `C_ChatInfo.SendChatMessage(text, "CHANNEL", language, number)`; the chat box is aimed with `SetChatType("CHANNEL")` and `SetChannelTarget(number)` | client source | `Blizzard_ChatFrameBase\Shared\SlashCommands.lua:1119-1122`, `ChatFrameEditBox.lua:30-42` |
| Whether the game takes a channel line from an addon's click (other realms restrict public channels to a hardware event) | unverified | an addon's `SendChatMessage` was seen blocked here for Questie (this file, "Observed in-game"); a refusal drafts the line in the chat box. Checklist step 130 |
| `/who`: `C_FriendList.SendWho(text, origin, filters)` carries `HasRestrictions`; `GetNumWhoResults`, `GetWhoInfo(i)` (fullName, fullGuildName, level, classStr, area, filename), `SetWhoToUi(bool)`, event `WHO_LIST_UPDATE` | client source | `FriendListDocumentation.lua:171-217, 330-342, 395-404, 641, 685-698` |
| A realm can turn `/who` off: `Enum.GameRule.IngameWhoListDisabled` | client source | `SlashCommands.lua:1106-1117` |
| The game's own default `/who` is `z-"<zone>" <low>-<high>` (`WHO_TAG_ZONE`) | client source | `Blizzard_FriendsFrame\Camelot\FriendsFrame.lua:1441-1450` |
| On this client the who list is a tab of the group finder (`LFGParentFrame`), and it shows itself on every `WHO_LIST_UPDATE` once loaded | client source | `Camelot\FriendsFrame.lua:1357-1364`, `Blizzard_GroupFinder_VanillaStyle\Mainline\WhoList.lua:198-276`; its TOC loads it on demand for `camelot` |
| Its zone filter lists the world's zones from `C_Map.GetMapChildrenInfo`, walking down from the world map | client source | `WhoList.lua:412-483` |
| Whether `SendWho` from an addon's click is answered here, and whether closing that window again (`HideUIPanel`) after Dawnwatch's own question works | unverified | checklist step 132 |
| Temporary key bindings: `SetOverrideBinding`, `SetOverrideBindingClick`, `ClearOverrideBindings`; the game's guild window binding is `TOGGLEGUILDTAB` (`ToggleGuildFrame()`) | client source | `Blizzard_GamepadSharedUtility\InputBindingStack\InputButtonBinding.lua:28`, `InputActionBinding.lua:22`; `Blizzard_FrameXML\Bindings_Camelot.xml:1244` |
| KinFolk's J option takes J with a priority temporary binding at `PLAYER_LOGIN` (and Shift+J for the guild window) | lead (an installed addon, read for behaviour only) | KinFolk `UI\JKey.lua` |
| Which of two priority temporary bindings on one key wins (Dawnwatch counts on the newest) | unverified | the mock models "the newest"; `/dw keys` says which holds J. Checklist step 135 |
| (0.19.1) A multi-line EditBox with an `OnEnterPressed` script gets Enter there and no line break: the game's own scrolling edit box puts the `"\n"` in itself from that script (`if editBox:IsMultiLine() then self:Insert("\n")`) | client source (lead until seen) | `Blizzard_SharedXML\Shared\Scroll\ScrollTemplates.lua:63-68`. Dawnwatch's ad box (`Kit.Lines`) saves on `OnEnterPressed` and also takes a typed line break as Enter, once a key press, so either way works. Checklist step 137 |

### Dawnwatch 0.20.0 (2026-11-24): the vault slot by slot, KinFolk's bank

| What | Kind | Source |
|---|---|---|
| The game's bank window puts a tab's 98 slots in seven columns of fourteen: slot n is in column ceil(n/14), button ((n-1) mod 14)+1; buttons 1-7 go down the column's left side, 8-14 down its right | client source | `Blizzard_GuildBankUI\Mainline\Blizzard_GuildBankUI.lua:1-37`, `Blizzard_GuildBankUI.xml:19-96` (Button8 anchored to the right of Button1) |
| KinFolk 0.18.30 keeps what guildmates told it in `KinFolkDB.community["<guild>@<realm>"]` (crafters, bankLayout, bankStock, bankRequests, ...); `KinFolkDB.guilds[...]` holds the guild's setup and settings, and no crafters any more | observed (saved data on disk, shape and counts only: 17 crafters, 2 bank requests, 68 items listed, 1 tab laid out) and lead (its `Features\Community.lua:55-67`, `Data\Database.lua:150-186`) | so Dawnwatch's recipe bridge, written against 0.18.21's `guilds`, found nothing; 0.20.0 reads `community` first |
| Its shapes: `bankLayout = { at, by, tabs = { [n] = { tab, name, used, slots = { [slot] = { l = link, c = count } } } } }`; `bankStock = { at, by, items = { [item name] = { id, c, t } } }`; `bankRequests[id] = { id, by, item, itemID, amount, reason, state, at, rev, seenAt, history = { { s, b, at } } }`, plus decider, decidedAt, note once decided | observed (field names and value types on disk) | the same file; nothing of its values was printed |
| KinFolk's request rules: only an item the bank holds, no more than it holds (and at most 200), a reason, one waiting request an item; bankers are the Guild Master and the rank below, a rank whose name holds "banker", or officers when there is none, or named bankers; waiting, approved, given, declined (with a reason), cancelled; closed ones kept 90 days | lead (an installed addon, read for behaviour only) | KinFolk `Features\BankRequests.lua:1-38, 178-235, 429-540` |
| KinFolk shares the slot-by-slot layout only among officers, the Guild Master and bankers; everyone gets its list | lead | KinFolk `Features\GuildBank.lua:76`, `:243-245`; `BankRequests.lua:73-78`. So on a member's computer Dawnwatch finds KinFolk's list, not its layout |
| Whether the vault page's places match the game's window, and KinFolk's data on a member's computer | unverified | checklist steps 138, 142 |

### Dawnwatch 0.20.1 (2026-12-01): tooltips that need a precise spot

| What | Kind | Source |
|---|---|---|
| 0.20.0's Vault page draws items in the game, and pointing at one can show its tooltip | observed in game (the user's report; nothing said yet of where the items sit) | the user, 2026-12-01: "the guild bank page tooltips arent working correctly, they dont show up unless you mousover on a precise section of the item" |
| A frame never told `EnableMouse`, but given OnEnter, OnLeave and OnMouseUp scripts, takes the mouse in this client. Each Vault slot is a button carrying the tooltip with an icon frame (`Kit.Icon`, those three scripts) over 30 of its 34 pixels; the tooltip showed only on "a precise section", the rim the icon leaves | observed in game; the cause inferred from it (the icon frame is the only frame over the slot; textures and texts take no mouse) | the report above; `UI\Kit.lua` `Kit.Icon` as of 0.20.0 |
| Which of the scripts turns the mouse on (motion for OnEnter/OnLeave, clicks for OnMouseDown/OnMouseUp, or both), and whether `HookScript` does it too | unverified; the stand-in client turns it on for any of the four, set or hooked | mended in 0.20.1 whichever it is: `EnableMouse(false)` after the scripts. Checklist step 143 |

### Dawnwatch 0.21.0 (2026-12-02): the Christmas look

| What | Kind | Source |
|---|---|---|
| A frame's `CreateAnimationGroup`; a group's `CreateAnimation`, `SetLooping` ("REPEAT", "BOUNCE"), `Play`, `Stop`, `IsPlaying` and OnLoop; an animation's `SetDuration`, `SetStartDelay`, `SetOrder`, `SetSmoothing`; Alpha's `SetFromAlpha` and `SetToAlpha`; Translation's `SetOffset` | found in client source (this build's API documentation) | `Blizzard_APIDocumentationGenerated\SimpleAnimatableObjectAPIDocumentation.lua`, `SimpleAnimGroupAPIDocumentation.lua`, `SimpleAnimAPIDocumentation.lua`, `SimpleAnimAlphaAPIDocumentation.lua`, `SimpleAnimTranslationAPIDocumentation.lua` |
| The Christmas look drawn in the game: its pictures, places and animations | observed in game (the user's verdict, no detail) | the user, 2026-12-02, after a full restart: "it looks good" |
| How they play in the game in detail: the cost of 204 falling flakes and about 30 glowing lights, whether a flake placed anew in OnLoop starts its next fall from the new place | unverified | Dawnwatch checklist step 146 |
| `PortraitFrameTemplate`'s edge (`NineSlice`) at frame level 500, its title (`TitleContainer`) at 510 | found in client source | `Blizzard_SharedXML\Mainline\SharedUIPanelTemplates.xml:381` (`NineSlicePanelTemplate`), `:600` (`PortraitFrameBaseTemplate`) |
| A texture's `SetBlendMode("ADD")`, used for the lights' glow | found in client source; its look unverified | `SimpleTextureBaseAPIDocumentation.lua` |

### Dawnwatch 0.22.0 (2026-12-03): Santa's sleigh, with the game's own models

| What | Kind | Source |
|---|---|---|
| This build's creature models include `creature\reindeer\reindeer.m2` (CreatureModelData 2232) and `reindeermount.m2` (2233), and no flying reindeer and no sleigh (`creature\sleigh\*`, `stag2sleigh*` and `10xp_xmassleigh` appear in no row) | found in client data (the public copy of build 1.60.1.71037's tables) | wago.tools, `CreatureModelData`, `CreatureDisplayInfo` for `wowf` 1.60.1.71037 |
| Display 15903 is the reindeer at full size, 15902 the harnessed mount version, 15901 and 15904 small ones (the "Winter Reindeer" pet is 15904) | found in client data | `CreatureDisplayInfo` (ModelID 2232 / 2233, scale), `Creature` (15706 "Winter Reindeer") |
| Display 13369 is a dwarf man (`CreatureDisplayInfoExtra` 9140: race 3, sex 0, a baked texture, an outfit in `NPCModelItemSlotDisplayInfo`); 13370 is an orc man in the same outfit | found in client data | the same tables |
| Great-father Winter of Ironforge (NPC 13444) uses display 13369; Orgrimmar's (13445) uses 13370 | read from an open server database (the client does not hold which NPC has which display) | AzerothCore, `data/sql/base/db_world/creature_template_model.sql` |
| Animation 5 is Run and 67 Wave; Fly (135) falls back to 42 (swimming) for a model without it | found in client data | `AnimationData` |
| `ModelScene` and its actors: `CreateActor`, `SetModelByCreatureDisplayID`, `SetAnimation`, `SetPosition`, `SetYaw`, `SetScale`, `IsLoaded`; the camera by `SetCameraPosition`, `SetCameraOrientationByYawPitchRoll`, `SetCameraFieldOfView` (radians); lights `Directional` = 0, `Point` = 1 | found in client source | `FrameAPIModelSceneFrameDocumentation.lua`, `FrameAPIModelSceneFrameActorBaseDocumentation.lua`, `FrameAPIModelSceneFrameSharedDocumentation.lua` |
| A camera of yaw pi stands on +x looking back (position = target minus distance along the yaw's normal), so +y is the screen's right and an actor of yaw pi/2 faces right | found in client source (the camera); the screen's right inferred from a right-handed world | `ModelSceneCameras\OrbitCameraMixin.lua` (`CalculatePositionByDistanceFromTarget`), `Vector3D.lua` |
| An actor is drawn at its place multiplied by its scale (`SetPosition(x, y, z)` at scale 1.5 stands at 1.5 x, 1.5 y, 1.5 z) | found in client source, and seen in game (Great-father Winter at scale 1.5 stood behind his seat, the user 2026-12-03) | `Blizzard_CatalogShop_Model.lua` (actor position times `GetScale()`, "through experimentation") |
| How the scenes show the models in the game: which way they face, their size, whether the reins and the sleigh meet them, whether the wave loops | unverified | Dawnwatch checklist steps 148-150 |

### Dawnwatch 0.24.0 (2026-12-03): calls kept quiet while busy, the bell, reminders in a capital

| What | Kind | Source |
|---|---|---|
| `AUCTION_HOUSE_SHOW`/`_CLOSED`, `MAIL_SHOW`/`_CLOSED`, `BANKFRAME_OPENED`/`_CLOSED`, `GUILDBANKFRAME_OPENED`/`_CLOSED`, `TRADE_SHOW`/`_CLOSED`, `MERCHANT_SHOW`/`_CLOSED`, `PLAYER_REGEN_ENABLED`, `ZONE_CHANGED_NEW_AREA` are events of this build | found in client source | the build's API documentation; `tests\dawnwatch\run.py` refuses an event that is not in it |
| The mailbox and the auction house of this build open through the interaction manager (`RegisterPlayerInteraction(Enum.PlayerInteractionType.MailInfo / .Auctioneer)`); no Lua of the game's listens to `MAIL_SHOW`. `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` and `_HIDE` carry the window's type: TradePartner 1, Merchant 5, Banker 8, GuildBanker 10, MailInfo 17, Auctioneer 21, CharacterBanker 67, AccountBanker 68 | found in client source | `Blizzard_MailFrame\MailFrame.lua:127`, `Blizzard_AuctionHouseUI\Shared\Blizzard_AuctionHouseUI_Bootstrap.lua:28`, `PlayerInteractionManagerDocumentation.lua:101-119`, `PlayerInteractionManagerConstantsDocumentation.lua` |
| Whether `MAIL_SHOW` still fires beside the interaction manager in this game | unverified in this game (Dawnwatch listens to both) | Dawnwatch checklist step 156 |
| `IsInInstance()` says `party`, `raid`, `pvp` or `arena` as its second value | found in client source | the build's API documentation (already used for battlegrounds since the watch) |
| The capitals' map numbers: Stormwind City 1453, Orgrimmar 1454, Ironforge 1455, Thunder Bluff 1456, Darnassus 1457, Undercity 1458 | from this build's data | wago.tools `UiMap`, build 1.60.1.71037 (`tools\data\wowf-71037\UiMap.csv`) |
| `GameTooltip:GetOwner()` tells which frame the tooltip shows for | found in client source | `Blizzard_ActionBar\Shared\ActionButton.lua:655` |
| `C_Map.GetBestMapForUnit("player")` gives the capital's own map inside a capital, not its zone's | unverified in this game | Dawnwatch checklist step 158 |
| A caller's new call while their own is open updates it under the same id: receivers hear no new call | Dawnwatch's own rule, met again in the tests | `Features\Rally.lua` (`Rally.Call`) |

### Dawnwatch 0.23.0 (2026-12-03): chat lines by kind, to a tab of the player's choice

| What | Kind | Source |
|---|---|---|
| The chat code this client loads is the `mainline` family's (`camelot` belongs to it): `Blizzard_ChatFrameBase\Mainline\FloatingChatFrame.lua` | found in client source | `Blizzard_ChatFrameBase.toc` (`[Family]` paths), the 0.12 finding on `camelot` |
| `FCF_IsChatWindowIndexActive(i)` (shown, or docked), `FCF_GetChatWindowInfo(i)` (name first, shown 7th, docked 9th), `FCF_GetChatFrameByID(i)` (`ChatFrame<i>`) | found in client source | `Shared\FloatingChatFrame.lua:5`, `Mainline\FloatingChatFrame.lua:448`, `:1069` |
| Ten chat windows | found in client source | `ChatConstantsDocumentation.lua`: `ChatFrameConstants.MaxChatWindows = 10` |
| `ChatFrame2` is the combat log | found in client source | `Blizzard_CombatLog\Mainline\Blizzard_CombatLog.lua:22` (`COMBATLOG = ChatFrame2`) |
| `SELECTED_CHAT_FRAME` is the docked tab in front (set when a tab is selected) | found in client source | `Mainline\FloatingChatFrame.lua:1726` (`FCF_SelectDockFrame`) |
| `UPDATE_CHAT_WINDOWS` is an event of this build | found in client source | `ChatInfoDocumentation.lua:2826` |
| `FCF_OpenNewWindow(name, noDefaultChannels)` makes a tab, but sets `ChatFrameUtil.SetLastActiveWindow` and the dock's selection from the caller: from addon code that may taint typed secure commands, so Dawnwatch does not call it | found in client source; the taint is inferred, not seen | `Mainline\FloatingChatFrame.lua:706` |
| A line added with `AddMessage` to a tab other than the main one shows there and only there | unverified in this game | Dawnwatch checklist steps 151-153 |

### Dawnwatch 0.25.1 (2026-12-03): Add Member, the guild invite

| What | Kind | Source |
|---|---|---|
| `C_GuildInfo.Invite(name)` exists (`GuildInvite` is its old name); its documentation marks only `SecretArguments = "AllowedWhenUntainted"`, no restriction flag | found in client source | `GuildInfoDocumentation.lua:170-177`, `Blizzard_DeprecatedGuildScript\Deprecated_GuildScript.lua:9` |
| **An addon's call to the guild invite is refused** on this client ("only available to the Blizzard UI"), from a click too, and **a `/ginvite` line an addon wrote into the chat box is refused as well** when the player sends it | lead (KinFolk's author, from the game, 5 and 21 November 2026, in KinFolk's `Features\Access.lua:333-336`; read for what it found, no code used) | Dawnwatch's own "Show /ginvite" (0.18.0-0.25.0) did exactly that and was never seen working in the game: replaced in 0.25.1 |
| A secure action button with `type` "macro" and `macrotext` runs the text through `C_Macro.RunMacroText` from the game's own code (`RunMacroText` itself `HasRestrictions`); addon code may set the attributes out of combat | found in client source | `Blizzard_FrameXML\SecureTemplates.lua:450-462`, `SecureTemplates.xml:4-10`, `UIMacrosDocumentation.lua:41-50` |
| The secure button acts on the press or the release by its `useOnKeyDown` attribute, else the "cast on key down" setting (`ActionButtonUseKeyDown`); an addon's button gets no `isSecureAction`, so the setting decides unless the attribute does. Dawnwatch sets it false and registers the release only | found in client source | `SecureTemplates.lua:792-820` |
| `/ginvite` passes what follows it to `C_GuildInfo.Invite`, or the target's `GetUnitName("target", true)` when nothing follows | found in client source | `Blizzard_ChatFrameBase\Shared\SlashCommands.lua:1082-1091` |
| This flavor's whole name is first name, a space, surname: `NameUtil.FormatUnitNameForDisplay` joins `UnitName`'s two values with `CHARACTERNAME_SURNAME_SEPARATOR`, and the slash code calls that separator "a space" | found in client source | `Blizzard_FrameXMLUtil\Camelot\NameUtil.lua:4-12`, `SlashCommands.lua:1163-1167` |
| `CanGuildInvite()` says whether the player's rank may invite; the game's own menu asks it before offering an invite | found in client source | `Blizzard_UnitPopup\WoWHack\UnitPopupButtons.lua:157-158`, `Blizzard_Communities\CommunitiesMemberList.lua:144` |
| Whether the Invite to Guild button invites in the game (the secure macro, the whole name with a space) | **unverified in this game** | Dawnwatch checklist steps 165-166 |
| What the game prints back (invited, not found, already in a guild, declined) | unverified: this mirror has no global strings file; Dawnwatch shows any system line naming the player's first name within 15 seconds | Dawnwatch checklist step 165 |
| A frame with a protected child, or one a protected frame is anchored to, cannot be shown, hidden or moved by addon code in combat; `PLAYER_REGEN_DISABLED` comes before the lockdown | the game's known rules, not read in this source | the window opens only out of combat and closes at `PLAYER_REGEN_DISABLED`; checklist step 167 |

### Dawnwatch 0.27.0 (2026-12-03): the Gear Guide

| What | Kind | Source |
|---|---|---|
| `C_SpecializationInfo.GetSpecializationInfo(index)` returns `pointsSpent` 7th (specId, name, description, icon, role, primaryStat, pointsSpent, ...) | found in client source | `SpecializationInfoDocumentation.lua:254`; the game's own `Deprecated_Specialization_Cata.lua:16` reads it in that order |
| Whether WoW Forever's talent trees answer it, by index 1 to 3, with their names ("Feral Combat") and points | **unverified in this game** | Dawnwatch checklist step 169; without an answer the Gear Guide starts on the class's first spec |
| `C_Item.GetItemStats(itemLink)` returns a table of stat keys and values; may return nothing | found in client source | `ItemDocumentation.lua:1004` |
| Its keys are the `ITEM_MOD_..._SHORT` names, their labels the global strings of the same name | unverified in this game (the mirror has no global strings file) | Dawnwatch checklist step 172; a key with no label is shown as the key |
| The Gear Guide's data (5169 items, 191 sets, 28 specs' lists) takes about 2.5 MB once loaded | measured outside the game | Lua 5.1 (lupa), `collectgarbage("count")` before and after loading `Data\GearGuide.lua` |

### Dawnwatch 0.29.0 (2026-12-04): the loot master, on Group Loot

| What | Kind | Source |
|---|---|---|
| `RollOnLoot`, `ConfirmLootRoll`, `ConfirmLootSlot`, `GiveMasterLoot`, `GetMasterLootCandidate`, `InitiateTrade`, `GetTradePlayerItemLink`, `ClickTradeButton`, `GetLootThreshold` and `GroupLootContainer_RemoveFrame` exist on this client; there is no global `GetLootMethod`, only `C_PartyInfo.GetLootMethod` (method, master looter's party and raid index) | found in the client's global dump | `refs\forever-api-exports\docs\api.json` |
| `C_PartyInfo.GetAvailableLootMethods`, `IsLootMethodAvailable(method)`, `SetLootMethod(method, lootMaster)` (the last `HasRestrictions`); `Enum.LootMethod` 0 Free for All, 1 Round Robin, 2 Master Looter, 3 Group, 4 Need before Greed, 5 Personal | found in the client's global dump | `api.json`; `tools\apiaudit.py` |
| `AcceptTrade` is restricted: the player clicks Trade | found in the client's global dump | `api.json` |
| `C_TooltipInfo.GetBagItem` fails on Forever; a hidden tooltip with `SetBagItem` and its text lines works | lead (Gargul's code, read for what it found, no code used) | Dawnwatch reads the trade time that way, from the game's `BIND_TRADE_TIME_REMAINING` sentence |
| A trade's end comes as `UI_INFO_MESSAGE` with `ERR_TRADE_COMPLETE`, after `TRADE_CLOSED` | lead (Gargul) | Dawnwatch marks delivered only on that line |
| The roll window stays until `CANCEL_LOOT_ROLL` unless removed with `GroupLootContainer_RemoveFrame` | lead (Gargul) | Dawnwatch closes it after passing |
| Which loot methods this server offers | **unverified in this game** | `/dw diag`, "Loot master"; Dawnwatch checklist step 181 |
| Whether an addon may `RollOnLoot`, `ConfirmLootRoll` and close the roll window without a click here | **unverified in this game** | Dawnwatch checklist step 183 |
| Whether `C_Container.UseContainerItem` puts an item into an open trade from an addon here | **unverified in this game** | Dawnwatch checklist step 186 |
| Whether the tooltip's trade-time line reads here, and in what words | **unverified in this game** | Dawnwatch checklist step 184 |
| Whether `GiveMasterLoot` gives from the loot window here | **unverified in this game**, only if Master Looter is offered | Dawnwatch checklist step 190 |

### Dawnwatch 0.37.0 (2026-12-13): loot and rolls without Gargul

| Finding | How known | Where |
|---|---|---|
| `CHAT_MSG_LOOT` carries no `SecretInChatMessagingLockdown`; `CHAT_MSG_GUILD` and `CHAT_MSG_SYSTEM` (the /roll results) do | client documentation | `ChatInfoDocumentation.lua:1623, 1816, 2454` |
| `ENCOUNTER_END` (encounterID, encounterName, difficultyID, groupSize, success, encounterUnitStatus) has no secret flag | client documentation | `EncounterInfoDocumentation.lua:40-49` |
| `C_LootHistory`: `GetAllEncounterInfos`, `GetInfoForEncounter` (encounterName), `GetSortedDropsForEncounter`, `GetSortedInfoForDrop` (winner, rollInfos with state and roll, allPassed); `LOOT_HISTORY_UPDATE_DROP` | client documentation | `LootHistoryDocumentation.lua` |
| The `LOOT_*` wordings (`LOOT_ITEM`, `LOOT_ROLL_WON_NO_SPAM_NEED` ...) are in no Lua file of the client's interface: they are GlobalStrings, read from `_G` at run time | searched `refs\wow-ui-source` | Dawnwatch's English copies are the fallback |
| Which wordings this client prints, whether the loot lines reach an addon inside an instance, whether `ENCOUNTER_END` and the loot history fire for this game's bosses | **unverified in this game** | `/dw diag`, "Loot and rolls"; Dawnwatch checklist steps 240-245 |

### Dawnwatch 0.40.0 (2026-12-17): Add a Member without the macro, names suggested

| What | Kind | Source |
|---|---|---|
| **The game refuses `/ginvite` run by a secure action button's macro**: "A macro script has been blocked from an action only available to the Blizzard UI" (Dawnwatch 0.25.1-0.39.3's Invite to Guild) | **seen in this game** (the user, 2026-12-17) | the box is `MACRO_ACTION_FORBIDDEN` (`RestrictedActionsDocumentation.lua:121`, `Blizzard_Game\Classic\EventImplementation.lua:140`) |
| Why: `/ginvite` is registered with `SlashCommandUtil.CheckAddSlashCommand`, not `CheckAddSecureSlashCommand`; so is `/gmotd`. `/gpromote` and `/gdemote` are secure | found in client source | `Blizzard_ChatFrameBase\Shared\SlashCommands.lua:778, 786, 1083, 1094` |
| The game's own invites: only the typed `/ginvite` and its Add Member box (`ADD_GUILDMEMBER`, opened by the guild window's Invite Members button), whose Accept calls `C_GuildInfo.Invite` | found in client source | `GameDialogDefs.lua:936-946`, `CommunitiesInvitationFrame.lua:111-117`, `CommunitiesUtil.lua:240-251` |
| The game's Add Member box takes its Accept's trust from whoever showed it: `StaticPopup_OnClick` reads `dialog.which`, written by `StaticPopup_Show`; shown from addon code, the Accept (`C_GuildInfo.Invite`) runs as the addon's | found in client source | `Blizzard_StaticPopup\StaticPopup.lua:309-345, 695-731`, `GameDialogDefs.lua:936-946` |
| Writing into that box's name leaves its Accept the game's: the edit box's `OnTextChanged` (run by `SetText`, `userInput` false) only reads; the Accept and Enter take the name from the box with `GetText`. The game itself fills it so when a player's name is Shift-clicked in chat | found in client source | `Blizzard_StaticPopup\SharedTemplates.lua:44-79`, `Blizzard_AutoComplete\AutoComplete.lua` (`AutoCompleteEditBox_OnTextChanged`), `Blizzard_UIPanels_Game\Mainline\ItemRefHandlers.lua:9-29` |
| A secure action button of type "click" presses the button in its `clickbutton` attribute from the game's code, unless that button has access constraints or forbids scripted input (`Enum.ForbiddenAspect.ScriptedInput`); no Blizzard XML or Lua sets that aspect on the guild window's buttons | found in client source | `Blizzard_FrameXML\SecureTemplates.lua:557-564`, `ForbiddenAspectConstantsDocumentation.lua:13-27` |
| The guild window (`CommunitiesFrame`, loaded at start: its toc has no LoadOnDemand) has `InviteButton`, on only while the club chosen in it is the guild and `CanGuildInvite()` (and the guild is not full); it opens `ADD_GUILDMEMBER`, or `ADD_GUILDMEMBER_WITH_FINDER_LINK` for a guild with a Guild Finder listing. The chosen club is the last one (CVar `lastSelectedClubId`). `GuildMicroButton` opens the window (`ToggleGuildFrame`). The unit menus have no guild invite on this client (only the guild's own entry in the window's list) | found in client source | `CommunitiesFrame.lua:465-490, 1520-1540, 1472`, `CommunitiesInvitationFrame.lua:111-117`, `CommunitiesUtil.lua:240-251`, `MainMenuBarMicroButtons.lua:1317-1325`, `UnitPopupSharedMenus.lua:382-392` |
| Dawnwatch 0.32.0-0.40.1's Guild Info opened the guild window with `ToggleGuildFrame` from addon code: the window's `OnShow` then ran as Dawnwatch's, so the club it chose could make its own Invite Members refused until `/reload` | lead (from the source; never seen) | 0.40.2 presses `GuildMicroButton` instead |
| The game's guild window has no frame strata of its own (MEDIUM), below Dawnwatch's hub (HIGH): opened while the hub is open, it can open behind it. The user's first try (2026-12-19): "open the guild window doesnt work", cause not yet known; since then the press closes the hub when the window opened, and keeps what the game showed after it | found in client source | `Blizzard_Communities\CommunitiesFrame.xml:303`, `Blizzard_UIParentPanelManager\Mainline\UIPanelWindows.lua:34` (area left) |
| **Whether this client lets a secure "click" button press its Invite Members and its guild micro button, and takes the Accept after Dawnwatch wrote the name** (Dawnwatch 0.40.2's Invite) | **unverified in this game** | Dawnwatch checklist step 257 |
| KinFolk's author also found that a chat box an addon wrote into blocks the player's own `/ginvite` afterwards; Dawnwatch's Whisper buttons write whisper drafts into the chat box. The source agrees: `ChatFrameUtil.OpenChat` keeps the line in the box's own fields (`editBox.text`, `editBox.setText`), and the box's OnUpdate reads them to write it, so the line and the box count as the addon's (2026-12-19: why Dawnwatch cannot put `/ginvite name` in the chat box for Enter) | lead (KinFolk 0.18.49 `Features\Access.lua:333-336`); source `ChatFrameUtil.lua:492-495`, `ChatFrameEditBox.lua:375-386` | **unverified in this game**: Dawnwatch checklist step 253 asks; `/reload` should clear it |
| The game's Add Member box suggests names with `C_AutoComplete.GetAutoCompleteResults(name, numResults, cursorPosition, allowFullMatch, includeFlags, excludeFlags)` and `AUTOCOMPLETE_LIST.GUILD_INVITE` (online, not in the guild, no Battle.net); results `{ name, priority, bnetID }`; marked only `SecretArguments = "AllowedWhenUntainted"` | found in client source | `AutoCompleteDocumentation.lua:35-53, 80-88`, `AutoComplete.lua:39-42, 97`, `GameDialogDefs.lua:941-942` |
| Whether `C_AutoComplete` answers an addon here, and what names it knows (friends, group, those met lately) | **unverified in this game** | Dawnwatch checklist step 254 |
| `ERR_GUILD_INVITE_S` ("You have invited %s to join your guild.") is the game's line for a sent invite; Dawnwatch reads it as a pattern and falls back to that English text | the game's known string; this mirror has no global strings file | Dawnwatch checklist step 253 |
