# Dawnwatch: how to add to it

For whoever writes the next feature. `docs\dawnwatch.md` says what the addon is and what the client allows;
this says how the code is put together and what a new part must keep to. Read `Features\Board.lua` and
`UI\BoardTab.lua` first: they are the smallest complete feature.

## Ground rules

- **Original code and art only.** Other addons (Kinfolk included) are read for what they do, never copied.
- **Lua 5.1**, tabs for indentation, no libraries, no XML, no frame templates, nothing secure or protected, with
  three exceptions, each the game's `SecureActionButtonTemplate` running a slash command the player's click sends,
  for what this client refuses to addon code:
  - Invite to Guild (0.25.1, `UI\InviteDialog.lua`, /ginvite), and Promote and the message of the day (0.32.0,
    `UI\GameButton.lua`, /gpromote and /gmotd). Each lives in its own small window, which never opens in a fight
    and closes as one starts.
  - The watch window's names (0.35.0, `UI\Scanner.lua`, /targetexact and /startattack). That window may stay up in
    a fight, so it holds still there: no Show, Hide, SetPoint, SetSize or SetAttribute on it, its buttons or
    anything they hang from until PLAYER_REGEN_ENABLED (a test records ADDON_ACTION_BLOCKED as an error).
  Never put a secure frame in the hub or a page: they would become protected too (no showing, hiding or moving
  them in combat).
- **Every file** starts `local ADDON, ns = ...`. One global per saved-variable table, per named window, and the
  slash command; nothing else is written to `_G` (a test checks this).
- **Comments** say why, in plain sentences. No banners of asterisks, no history.
- **User-facing text**: plain English, sentence case for sentences, Title Case for buttons, no jargon, no emoji.
  Never em dashes.
- **Text is bytes.** Never use Lua's `%c %s %S %w %a %l %u %p` classes or `string.lower/upper` on player text:
  under this Windows locale they cut multi-byte letters in half. Use `U.Clean`, `U.Trim`, `U.Fold`,
  `U.Contains`, `U.Letters`, `U.Bytes` (`Core\Util.lua`) and explicit byte sets like `[ ]` or `[0-9A-Za-z]`.
- **Hidden ("secret") values.** Anything read from a unit, a chat event, the map or the roster may be a value that
  raises when compared, joined or indexed. Test with `Compat.IsSecret(v)` / `Compat.Plain(v)` before use and treat
  a hidden value as absent. Never send or store one.
- **Ask the client through `Core\Compat.lua`.** A function or event may be missing: look it up
  (`type(f) == "function"`), call it with `Compat.Try(f, ...)` (returns nothing on error), register events with
  `ns.OnEvent` (an unknown event is refused quietly and listed in `ns.refusedEvents`). Never register
  `COMBAT_LOG_EVENT_UNFILTERED`. Client facts go in `docs\FINDINGS.md` with how they were established
  (client source with file:line from `refs\wow-ui-source`, observed in game, or a lead from another addon).
- **Nothing happens to the player without a click**: whispers and chat lines are drafted or sent from the
  player's own key press or click, never from a timer or an incoming message. One exception was asked for by
  the user (0.10.1): the call after two deaths to the same player, on the addon channel only.
- **Nothing asks in a fight.** No offer, question or note of Dawnwatch's own is shown or left on screen in
  combat (0.10.0 tried one; the user found it in the way). A guildmate's call arriving is the one thing that
  shows.
- **Opt-in for anything personal** (location, profile): off by default, a clear switch, and say what is shared.

## The spine (`Core\Core.lua`)

```lua
local Thing = ns.Part("Thing")        -- also ns.Thing ; may define Thing.Init(), Thing.Login(), Thing.Ready()
```
- `Init` runs when saved data is loaded, `Login` at PLAYER_LOGIN, `Ready` once the guild's name is known (only
  then may guild data be read or messages sent). A character without a guild never gets `Ready`.
- `ns.OnEvent("EVENT", fn)` game events; `ns.OnPlayerEvent("UNIT_X", fn)` unit events for the player only.
- `ns.Listen("SIGNAL", fn)` / `ns.Fire("SIGNAL", ...)` the addon's own signals (e.g. `ROSTER_CHANGED`,
  `GUILD_CHANGED`, `SETTING_CHANGED`). A feature fires `<NAME>_CHANGED` when its data changes.
- `ns.After(seconds, fn)`, `ns.Every(seconds, fn)`; `ns.Now()` realm clock (seconds, shared by all guildmates,
  use it for anything dated); `ns.Uptime()` for pacing; `ns.Random(low, high)`.
- `ns.Me()` the player's name as guildmates see it; `ns.Guild()` the guild's name or nil; `ns.Print(text)`.
- `ns.Safely(fn, ...)` runs fn and reports an error without stopping the caller.

## Saved data (`Core\Store.lua`)

- `Store.Settings()`, `Store.Setting(key)`, `Store.Set(key, value)` (fires `SETTING_CHANGED`). New settings get a
  default in `ns.DefaultSettings` (`Core\Config.lua`).
- `Store.GuildPart("name")` a table of the guild's data (account-wide, per guild), nil without a guild. Bind it
  in `Ready` and again on `GUILD_CHANGED`. `Store.CharPart("name")` the same for the character.
- Whatever is loaded from disk may be broken or old: check shapes when binding and drop what is not sound.
- `Store.NextRev(key)` a number that only grows and follows the realm clock, for revisions.
- Numbers and names worth changing live in `ns.Config` (`Core\Config.lua`), each with a comment.

## Guild messages (`Net\Protocol.lua`, `Net\Comms.lua`)

```lua
local P = ns.Protocol
P.Define("PL", { { "id", P.Id, P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED }, { "title", P.Text(60) } })
ns.Comms.On("PL", function(data, sender) ... end)
ns.Comms.Send("PL", { id = id, rev = rev, title = "..." }, { prio = 2, key = "PL:" .. id })
```
- Field kinds: `P.Int(low, high, default)`, `P.Flag`, `P.Coord`, `P.Enum(default, ...)`, `P.Text(letters)`,
  `P.Word(length)`, `P.Id`, `P.Body(bytes)`, `P.Class`. Required fields first; a message is at most 255 bytes
  (free text gives way when it is too long). Text arrives cleaned of pipes and control codes.
- **Who a message is from is the `sender` argument, never a field.** An id carries its owner's name
  (`P.MakeId(ns.Me(), ns.Now(), nonce)`, `P.OwnerOf(id)`): only take a record from the sender who owns it.
- Every change carries a revision; ignore an older or equal one. Decide what is final (a closed thing stays closed).
- One message a second leaves the queue. `prio` 1 is for rally calls only; use 2, or 3 for bulk. Give repeats a
  `key` so a newer one replaces a waiting one. Never broadcast a whole data set at login: tell a fingerprint or
  wait to be asked (`Q` with a scope letter; answer with a delay and at most once in a few seconds).
- Own messages come back as `COMMS_ECHO`, not through `Comms.On`.
- A message still waiting in the queue is taken back with `ns.Comms.Unsend(key, prefix)`.

## Something a guildmate writes and others answer (`Features\Ledger.lua`)

A request, an event, a poll, a notice: do not write the rules again. Describe it and get them:

```lua
local book = ns.Ledger.New({
	name = "requests", kind = "CR", scope = "T",           -- saved table and signals ; wire kind ; its letter in a sync
	fields = { { "item", P.Text(48), P.REQUIRED }, { "amount", P.Int(1, 99, 1) } },
	closed = { "D", "X" }, life = 3 * 86400, keep = 86400, maxOwn = 5,
	answer = { kind = "CT", fields = { { "take", P.Flag, P.REQUIRED } },
	           accept = function(sender, record) return ns.Officers.IsOfficer(sender), "not an officer" end },  -- optional
	accept = function(sender, data) return true end,      -- optional : refuse a record
})
book:Create(values)   book:Change(id, values, status)   book:Close(id, status)   book:Answer(id, values)
book:List(keep, withClosed)   book:Get(id)   book:Answers(record)   book:MyAnswer(record)   book:IsOpen(record)
```
- Signals: `<NAME>_CHANGED (id, what)`, `<NAME>_NEW (id)`, `<NAME>_ANSWERED (id, who)` for the writer.
- Scope letters in use: `R B C` (rallies, board, camps), `T E V N K` (requests, events, polls, notices, bank
  requests), `I` (invite requests, 0.25.1), `O` (officers' settings and profile). Kinds in use are listed in `docs\dawnwatch.md`.
- Who may do something is asked of `ns.Officers` (`IsOfficer(name)`, `Am()`, `AmMaster()`), which reads the rank
  position from the game's roster for the *sender*. Never trust a rank or a role written inside a message.

## Windows (`UI\Kit.lua`, `UI\Hub.lua`)

```lua
ns.Hub.AddTab({ key = "polls", title = "Polls", section = "guild", order = 4,
	build = function(page) ... end, refresh = Draw, tick = function() ... end, badge = function() return 2 end })
```
- Sections (0.47.0; `SECTIONS` in `UI\Hub.lua`): `home character` (Me) `guild hiscores raids` (Events & Groups) `crafting`
  (Crafting & Bank) `rally` (War) `officers recruiting settings`. One is open at a time, its pages listed under it by
  `order`; there is no tab row and there are no groups. The rows move closer together when a section has more pages than fit. `was = "Old Name"` keeps
  a renamed page's old name in its tooltip and for Find. `visible = function()
  return bool end` makes a page (and a section with no other page) show for some players only. A page is
  `ns.Hub.PAGE_WIDTH` x `ns.Hub.PAGE_HEIGHT`; build once, draw in `refresh`; call `ns.Hub.Refresh("key")` when data
  changes. `badge` returns a count of things waiting for the player, or nil.
- Kit: `Kit.Panel(parent, colour, border)`, `Kit.Text(parent, size, colour, justify, flags)`,
  `Kit.Heading(parent, text)`, `Kit.Button(parent, label, w, h, style)` (styles gold, crimson, plain, danger;
  `:SetLabel`, `:SetOn(bool)`, `:SetStyle`), `Kit.Check(parent, label, onChange)` (`:Set`, `:Get`),
  `Kit.Edit(parent, w, h, tag, hint, letters)` (`.dwOnEnter`, `.dwOnChange`; `tag` names the box for tests),
  `Kit.Choice(parent, w, options, onPick)` (`:Set`, `:Get`, `:SetOptions`),
  `Kit.List(parent, w, h, rowHeight, build, fill)` (`:SetItems(items, emptyText)`, `.onSelect`, `:Select(key)`,
  `:Selected()`; items carry `key`; a row's own texts must not be called `item`, which is the list's),
  `Kit.Paste(parent, w, h, tag, hint)` (many lines: `:GetText`, `:SetText`, `:Select`),
  `Kit.Lines(parent, w, h, tag, hint, letters)` (0.19.1: one long line shown wrapped, as on Post; Enter is its
  `.dwOnEnter` and never a line break, a paste's breaks become spaces; `.dwOnChange(text, typed)`, `:GetText`,
  `:SetText`, `:HasFocus`, `:SetFocus`, `:ClearFocus`, `:Insert(text)` at the cursor, `:SetHint`; the box itself
  is `.dwBox`, tagged `tag`),
  `Kit.Tip(widget, title, body)`, `Kit.Colour(text, name)`, colours in `Kit.C`.
- Give every text a width (`SetWidth`) so it cannot run over its neighbour. Give a window its own strata and
  `SetFrameLevel` right after creating it.
- `ns.Commands.Add("word", fn, "help line")` adds `/dw word`.
- A whisper is drafted with `ns.Roster.Whisper(name, text)`; a place is shown with `ns.Geo.Show(site, key, title)`.
- **Since 0.18.0 the window can be made bigger** (its grip), never smaller than `PAGE_WIDTH` x `PAGE_HEIGHT`. Lay a
  page out for that first size, then lay what should grow to the page's edges: `ns.Hub.Grow(frame, page, x, y,
  w, h, wide, tall)` (wide : grows to the right ; tall : downwards), `ns.Hub.Right(...)` / `ns.Hub.Below(...)` for
  what stands beside or under it, `Kit.Stretch(frame, parent, left, top, right, bottom)` for any frame. A
  `Kit.List` laid so shows more rows by itself; a row's text that should widen is anchored to the row's right.
  Anything worked out from the page's size goes in the page's `OnSizeChanged` (Home's columns). Texts are made
  with `Kit.Text` / `Kit.Font` only, so the player's text size reaches them. Charts: `Kit.Bars`, `Kit.Columns`,
  `Kit.Heat` (`:SetData`, they follow their frame's size). A line to click on parchment: `Kit.Slot`.
- **Shared documents several may write** (teams, lineups, rules, recruits): `ns.Sheets.New({ name, kind, scope,
  editor = function(name, sheet, fields, id) end, encode, decode, keep, lapsed, merge, word })`; `book:Write(id or
  nil, fields)`, `book:Delete(id)`, `book:Get(id)`, `book:List()`. Pack fields with `Sheets.Pack` and read them
  with `Sheets.Text/Num/List/Pairs`. **Lines that are only ever added** (points): `ns.Journal.Write(entries)`.
  Ledger records may name editors (`editor(name, record)`). Scope letters added: `D M L U Y Z` and the queries
  `DQ` (sheets) and `JQ` (journal).
- Never mark a message `unique` when two clients could send the same text (an empty list): the echo check would
  take a guildmate's name for the player's. A message's body field takes 220 bytes at most.
- **Since 0.18.2**: scope letter `X` (the version on CurseForge, `DV`, `Features\Versions.lua`); kind `AW`
  (attunements' names and next steps in words). Compare versions with `ns.Versions.Compare(a, b)`, never as text.
  **Dawnwatch must work with none of the other addons installed**: read them only through `Features\Bridges.lua`
  (each `Has...()` false and each read empty when the addon is missing), give every page an answer for that case,
  and keep `tests\dawnwatch\scenarios_reach.lua` running without them.
- **Since 0.18.3 every page needs a one-line description**: add it to `ABOUT` in `UI\Hub.lua` (or `about` in
  `Hub.AddTab`); the sidebar's and the tabs' tooltips show it, and `scenarios_tips.lua` fails without it. A new
  section needs `about` and a `group` in `SECTIONS` (a group is one of `GROUPS`). `Kit.Tip(widget, title, body)`: body may be a function giving a text or
  lines (`{ text, colour name }`). Tests point at a widget with `client:hover(widget or label)` (its lines).
- **Since 0.27.0**: `Data\GearGuide.lua` is written by `tools\dawnwatch_gear.py` (the venv's python, it needs lupa;
  about 5 s; `--check` says whether the file is current): run it again when a guide changes or the raids' loot is
  known, never edit the file. Every item of the pre-raid and PvP pools is in it with its classes, for Find by name.
  In tests: `client.talents = { { "Arms", 31 }, ... }` (the talent trees), `sim.itemStats[id] = { ITEM_MOD_..._SHORT
  = n }`; `Client:at` counts a `DressUpModel` that takes the mouse. Checks look the data's lists up rather than
  naming items, so that they hold when the tool runs again.
- **Since 0.25.0**: `Data\Enchants.lua` is written by `tools\dawnwatch_enchants.py`: run it again (or `--check`)
  when `tools\data\wowf-71037` is fetched for a newer build. A model in a page: `CreateFrame("DressUpModel")` (see
  `UI\GearModel.lua`); in tests it keeps `_unit`, `_tried`, `_undressed`, `_sheathed`, `_rotation`, `_zoom`;
  `client.near[name] = true` puts a party member in sight, `client.modelNotReady = true` holds the player's model.
- **Since 0.24.1**: every client asks for the guild bank once after logging in (`BQ`), and asks again on hearing
  a guildmate hold newer tabs. In a test where a newcomer must hold nothing until it is handed parts by `client:hear`,
  hold its messages (`client.lockdown = true`), or it fetches the bank itself.
- **Since 0.24.0**: something that waits for the player, and would interrupt them now, goes on the bell:
  `ns.Notices.Add({ key, kind, text, open = function, dismiss = function })`. The key is its own (one added with the
  same key replaces it), `open` runs on a click, `dismiss` on a right-click, and the part that added it takes it away
  when it no longer holds (`Notices.Remove`). Ask `ns.Notices.Busy()` before anything loud; `NOTICES_FREE` says when
  the player is free again. Tests: `client:fire("AUCTION_HOUSE_SHOW")` and the other windows' events,
  `client.instance`, `client.battleground`, `client.combat`, `client:moveTo(1453, x, y)` then
  `ZONE_CHANGED_NEW_AREA` for a capital (`mock_notices.lua`), `ns.Bell.Frame():Click("LeftButton")`.
- **Since 0.23.0**: two ways to say something in chat. `ns.Print(text)` answers what the player just did (a click,
  a command) and goes to the tab in front. `ns.Notify(kind, text)` is for **every line nobody asked for**: a message
  from a guildmate, something Dawnwatch did by itself, a timer's news. Give it one of `ns.Chatbox.KINDS` (`calls`,
  `enemies`, `asks`, `news`, `own`, `updates`); a new kind needs an entry there, a `chat...` default in
  `Core\Config.lua` and its place on the Chat Box page. A line whose own switch exists (`eventNotice`, `spyChat` ...)
  keeps it; the kind only says where. Tests: `client:openTab(name)`, `closeTab(index)`, `renameTab(index, name)`,
  `front(index)`, `saidIn(index, text)` and `client.tabs[index]` (`mock_chatbox.lua`); `client:said` still finds a
  line in any tab.
- **Since 0.22.0**: `UI\Sleigh.lua` (Santa's sleigh) is driven by `Christmas.Refresh` (`Sleigh.Set(window, on,
  level)`) and `Stop`. It takes the three levels over the window's edge (the garland is at edge + 5 now). Two square
  `ModelScene`s with the same camera: change `UNIT`, `DISTANCE` or `SCENE` together, and the pictures' boxes
  (`SLEIGH_BOX`, `REINS_BOX`) are in window units from the scenes' middle, flying right. The display numbers are in
  FINDINGS ("Dawnwatch 0.22.0"); `Christmas.Flying()` beside `Snowing()`, five choices in `MOVES`. An actor is drawn
  at its place times its scale: give `SetPosition` the place divided by the scale (`DRIVER`).
- **Since 0.21.0**: `UI\Christmas.lua` lays frames of its own over the hub (`Christmas.Attach(window)`, last in
  `Hub.Build`; it hooks OnShow, OnHide and OnSizeChanged). Anything laid over the window's edge goes above `NineSlice`
  (level 500 in `PortraitFrameTemplate`), lifts the close button and `TitleContainer` (510) above itself, and takes no
  mouse. Animations: `frame:CreateAnimationGroup()`, `group:CreateAnimation("Alpha" or "Translation")`; stop every
  group when the window hides. Its pictures come from `tools\dawnwatch_christmas.py`.
- **Since 0.20.1**: in this client a frame given an OnEnter, OnLeave, OnMouseDown or OnMouseUp script takes the mouse
  without `EnableMouse` (FINDINGS, "Dawnwatch 0.20.1"). A frame lying on a button or row that should only be looked
  at must call `EnableMouse(false)` **after** its scripts are set; `Kit.Icon` does, until `SetLink`. To keep members
  out of a box, `Kit.ReadOnly(box, true)`, never `EnableMouse(false)` (that takes its tooltip too). In tests,
  `client:at(x, y)` is the frame that takes the mouse at a point and `client:pointAt(widget, dx, dy)` points there;
  the reach scenario points at the middle of every tooltip on every page.
  Window styles: `look` is `stone` (the default) or `game` (parchment); `Kit.Paper()` says which this session drew.
  There is no player's plain style any more (`Kit.flat` is gone); `Kit.Make` still makes a plain frame where the
  client refuses a template. Scenarios run on dark stone; to test parchment, `Store.Set("look", "game")` and reload.
- **Since 0.20.0**: kind `BV` (a bank tab slot by slot: tab, rev, part, total, name, "slot:item:count" in base 36),
  told before `BS`, which stays for older copies; a `BV` is taken over a summary of the same rev, a `BS` after its `BV`
  is passed over without a reject. `Bank.View(tab)`, `Bank.TabNumbers()`, `Bank.MayAnswer(name)`, `Bank.AmBanker()`,
  `Bank.KinRequests()`; what the pages read goes through `Shown()` (the guild's tabs, or KinFolk's where newer),
  worked out again after `Touch()` (call it wherever `vault.tabs` changes) or a fresh KinFolk read.
  `Bridges.KinFolkBank()` reads KinFolk's bank every 30 s at most; KinFolk's tables are found in `community` first,
  then `guilds`. Page keys: `bank` is the Vault, `bankstock` the Item List.
- **Since 0.46.0**: scope letter `W` and kind `AV` (the guild's avoid list, `Features\Avoid.lua`: one sheet per name, written
  by officers); signals `AVOID_CHANGED`, `AVOID_WARN (hits, "group" | "invite" | "test")`, `AVOID_GROUP (hits)`,
  `AVOID_INVITE_GONE`, `OPEN_AVOID (kind, name, class)`. A sheet book may set `answers`, the most sheets one answer sends
  (30 otherwise). `Compat.GroupUnits`, `GroupMember`, `Friend`, `ByGUID`, `OnUnitMenu(fill)` (the game's right-click
  menus), `OnUnitTooltip(fill)`. `Spy.AllKos()` has every kill-on-sight mark, one entry per enemy.
- **Since 0.45.0**: `Dawnwatch_Data\Consumables.lua` is written by `tools\dawnwatch_consumables.py` (it shares the tables,
  weights and racials of `tools\dawnwatch_gear.py`, so run it again after changing those; `--check` compares).
- **Since 0.44.0**: scope letter `A` and kind `KB` (the kill-on-sight board, `Features\KosBoard.lua`: one record per
  player that never expires, `alive` always true, `maxOwn` 1); signals `KOSBOARD_CHANGED`, `KOSBOARD_SCORED (enemy,
  points)`, `OPEN_KOSBOARD`. Its view (`UI\KosBoardTab.lua`, `ns.KosBoardView.Build(parent, top)` and `.Draw()`) lives
  in the Guild Leaderboard (Rank by, Kill on sight): (the pages of a section were tabs then, and Rally's row was full).
- **Since 0.19.0**: scope letter `G` (the officers' recruiting texts, `RT`), kind `RP` (where an ad was posted); signal
  `MEMBER_JOINED (name)` from News for a join seen live; `Compat.Channels`, `SendChannelChat`, `DraftChannelChat`,
  `WhoState`, `AskWho`, `WhoResults`, `SetKeys`, `KeyAction`; the global `DawnwatchKeyButton` (a key binding names a
  button by its global name). A link an addon prints in chat is `|Haddon:Dawnwatch:<action>:<n>|h`: each part's
  handler must take only its own actions (Alert's took every one until 0.19.0).
- **Since 0.18.5**: `Kit.Links(frame, open)`: with `open` a plain click on a link runs `Kit.OpenLink` (`SetItemRef`).
  Text that will be said in chat links items only with `Compat.ItemLink(id)` (the client's own link, nil until the
  item is loaded); `Kit.ItemLink` writes a link for Dawnwatch's own texts and must never go into a chat message.

## Tests (`tests\dawnwatch`)

```powershell
tools\.venv\Scripts\python.exe -I tests\dawnwatch\run.py --quiet [--only <text>]   # every scenario, or those named
tools\.venv\Scripts\python.exe -I tests\dawnwatch\breaks.py [--only <text>]        # deliberate breaks must be caught
tools\.venv\Scripts\python.exe -I tests\dawnwatch\preview.py [--only <text>]       # pictures: docs\dawnwatch-preview
.\wf.ps1 check Dawnwatch                                                            # TOC, files, Lua 5.1 syntax
```
- A feature brings `scenarios_<feature>.lua` (joined to `scenarios.lua`; use its `scenario`, `Guild`, `Draft`,
  `Count`, `GUILD`), and where it needs more of the client, `mock_<feature>.lua`:
  `local sim = ... ; sim.extend(function(client, env) env.SomeGameFunction = function() ... end end)`.
  Pictures of its pages go in `preview_<feature>.lua` (`shot(name, client, "DawnwatchHub")`; it shares
  `preview.lua`'s guild: `folk`, `A`, `B`, `C`, `D`). Look at the pictures you make.
- A scenario makes guildmates (`sim.client(name, { guild = GUILD, class = ..., level = ... })`), lets time pass
  (`sim.advance(seconds)`, `sim.jump(seconds)`), and checks (`check(ok, "what must hold", detail)`). Clients:
  `:slash("/dw ...")`, `:click("Button Label")`, `:button(label)`, `:type(tag, text)`, `:enter(tag)`, `:sees(text)`,
  `:said(text)` (chat), `:hear(sender, wireText)` (a forged or stray message), `:fire(event, ...)`, `:reload()`,
  `:logout()`, `:login()`, `:unit(token, {...})`, `:die()`, `:moveTo(map, x, y)`, `:hoverAll()`, `:wheel(widget, d)`,
  `.sent` (messages out), `.chat`, `.chatBox`, `.ns` (the addon's namespace), `.env` (its globals), `.errors`.
- The mock refuses widget methods and events this build's documentation does not list, frames with templates, and
  any use of a hidden value (`sim.secret("string")`).
- Check names are sentences that must hold ("a guildmate cannot close another's post"). Test the rule being
  broken as well as kept: forged messages, repeats, late arrivals, reload, a character without a guild.
- Add a line to `BREAKS` in `breaks.py` for each rule a feature must keep.
- Animations (since 0.21.0): the stand-in has animation groups and Alpha, Translation, Rotation and Scale animations
  (`client.animationGroups`); `group:Play()` only marks a group playing, nothing moves; `sim.loop(client)` fires OnLoop
  once for every playing group that repeats. `client.today = { month = 12, day = 2 }` puts a client's calendar on a
  day (`date("*t")` without a time; `mock_zzchristmas.lua`, named to load after the mocks that replace `date`).
  `preview.py` draws a texture's vertex colour and alpha, ADD blending and mirrored texture coordinates.
- Model scenes (since 0.22.0): `CreateFrame("ModelScene")` and `scene:CreateActor()`; an actor keeps its display,
  place, turn, scale and animation (`actor._display`, `_position`, `_yaw`, `_scale`, `_animation`, `_played`). A
  model is there at once unless `client.models[display] = false` (never) or `client.slowModels = true` (until
  `sim.loadModels(client)`). `sim.frames(seconds, step)` lets time pass a step at a time and runs every shown
  frame's OnUpdate after each step (`sim.advance` runs timers only). `client.screenTop` is the screen's top (900 if
  not set; every other widget's top is 700). `preview.py` draws known actors as rough stand-in shapes.
