# Dawnwatch 0.18 plan: raiding, recruiting, insights, a window that fits every screen

Asked for on 2026-11-24: "take another look at kinfolks features, we need to overhaul ours with similar raiding, and
recruiting features/page. Raiding on dawnwatch is waaaay too basic and manual right now. it should have signups and an easy
to use/understand interface for raid nights, lineup, teams, loot, loot rules, points, etc. In addition to that, we need more
graphs/analytics utilities built into dawnwatch as well, such as 'activity', 'needs', 'guild class makeup' ... thoroughly
test the features, q/a the addon. make sure things are reachable. Another feature i want is for things like font / windows
to be resizable/customizable and dynamically reactive to resizing ... make this addon work on as many different resolutions
as possible."

KinFolk (all rights reserved) was read again for its features only: `UI\RaidsWindow.lua`, `UI\RaidsTour.lua`,
`UI\RaidLootRules.lua`, `UI\RaidPointsPage.lua`, `UI\RaidLootWindow.lua`, `UI\Recruit*.lua`, `UI\InterviewTab.lua`,
`Data\Recruits.lua`, `UI\ActivityTab.lua`, `Features\Activity.lua`, `UI\NeedsTab.lua` (a script listed their function names
and texts). Nothing of its code, wording or art is copied: every line below is written for Dawnwatch.

Status marks: `[ ]` to do, `[x]` done and tested, `[~]` done, not testable outside the game.

**Progress (2026-11-24):** section 1 built and tested (`scenarios_window.lua`, 42 checks; sketches `big-*`,
`text-largest-*`) except charts (with section 5). Section 2 built (Ledger editors, `Features\Sheets.lua`,
`Features\Journal.lua`). Section 3 built and tested (`scenarios_raidteams.lua`, 5 scenarios, 95 checks): Teams, Raid
Nights, Lineup (+ attendance, invite, arrange), Loot Rules, Points, Wishlist, History, the Loot page's "By the loot
rules" hand-out with the raider's notice (`UI\LootAsk.lua`). Not built: the game calendar bridge. Sections 4 (scenarios_recruits.lua) and 5 (scenarios_insights.lua)
built and tested; section 6: the reach test (scenarios_reach.lua), sketches (preview_season.lua), 25 new breaks,
docs, version 0.18.0.

## 0. Rules that hold for all of it

- Everything shared goes over Dawnwatch's own guild addon channel (one message a second, 255 bytes each) and its rules:
  the game names the sender; a record or sheet is only taken from someone allowed to write it; revisions only grow;
  every part is checked before it is kept (Features\Ledger.lua).
- Officers are rank positions (Features\Officers.lua). Raid leaders of a team are named on the team.
- Nothing pops up in a fight. Nothing goes into chat, and nobody is invited, without the player's click.
- Every new page has a /dw word, a place in the sidebar, a right-click menu on its lines, and is reached by a test.
- Whatever the client may not do is said on the page, not hidden.

## 1. A window for every screen (first, because every new page is built on it)

What the client offers (this build's API documentation): `Frame:SetResizable`, `SetResizeBounds(minW, minH, maxW, maxH)`,
`StartSizing`, `StopMovingOrSizing`, the script `OnSizeChanged`, `SetScale`, `GetEffectiveScale`, `SetClampedToScreen`,
`FontString:SetFont`, `SetTextScale`; the events `UI_SCALE_CHANGED` (UIManagerDocumentation) and `DISPLAY_SIZE_CHANGED`
(VideoDocumentation); the game's own corner grip images `Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up/Down/Highlight`
(SharedUIPanelTemplates.xml, PanelResizeButtonTemplate). How it works in WoW: the screen is 768 / UI scale units high,
its width follows the screen's shape (1024 at 4:3, 1365 at 16:9, 1792 at 21:9 for scale 1); a window's own scale
multiplies that.

- [ ] The hub gets a grip in its bottom-right corner: drag to make it bigger (at least today's 958 x 622, at most the
      screen); pages are laid out again as it grows. Size is kept (`hub.w`, `hub.h`).
- [ ] Zoom stays (Look, "Window size"), and Ctrl + mouse wheel on the grip zooms too.
- [ ] Fit to the screen: whatever the zoom, the window is never larger than the screen. Worked out again on login and when
      the UI scale or the screen's size changes; the Look page says when the window is shown smaller than chosen.
- [ ] Text size (Look): Smaller, Normal, Larger, Largest; every Dawnwatch text follows at once, no reload.
- [ ] "Reset window" (Look and `/dw reset window`): size, zoom and place back to the start.
- [ ] Kit.List grows: more rows when it is taller, wider rows when it is wider.
- [ ] Every page (all 30) laid out to the page's edges, so a bigger window shows more lines.
- [ ] The small windows (scanner, farm list, notices, rally draft) are kept on the screen and follow the text size.
- [ ] Charts for the new pages: bars, columns, a heat map (Kit.Bars, Kit.Columns, Kit.Heat), drawn with plain textures.

## 2. Shared data underneath

- [ ] Ledger: a record may name others who may change it (`editor(sender, record)`): officers, and a team's raid leaders
      for its nights.
- [ ] Sheets (`Features\Sheets.lua`): a shared document in parts (teams, lineups, loot rules, recruits). The newest whole
      revision wins; only an allowed editor's is taken; editors answer when someone who logged in asks.
- [ ] Journal (`Features\Journal.lua`): points and attendance as lines that are only ever added (an undo is a line too),
      each signed by the officer who wrote it, numbered per officer. Lines missing on a client are asked for by number
      and sent by any officer who has them. Everyone who sums the same lines gets the same standings.

## 3. Raids (section Raids)

Pages, in order: Raid Nights, Lineup, Teams, Loot, Loot Rules, Points, Reserves, Attunements, Gear. Every raider sees
nights, lineups, teams, loot rules, points and history; making and changing them is for officers and a team's leaders.

- [ ] Teams: name, size (10/20/25/40), raid days in words, raid leader and co-leaders, role targets (tanks, healers,
      damage), members as Core / Trial / Backup / Social, a member's role for this team. Add from the guild list.
- [ ] Raid Nights: officers and team leaders make a night (raid, date, time, team or whole guild, size, note), move it,
      cancel it. Everyone answers: Coming, Late, Tentative, Can't come; role (from the profile) and main or off spec for
      that night; a short note. A board of who answered what, with role counts against the team's targets, and team
      members who have not answered. Reminder badge for a night the player has not answered.
- [ ] Lineup: groups of five (2 to 8 by size), a bench, the signed-up not yet placed. Click a name, then click where it
      goes (or right-click it: Group n, Bench, Out). Fill from sign-ups (by role targets; the bench is whoever sat out
      least), Clear, Lock, Checks (missing roles, open seats, tentative or offline players), Invite the lineup (one click:
      online ones only), Arrange groups in the raid (leader or assistant), Take attendance. Names from a pasted
      Discord list (the old Sign-ups paste) can be added to it.
- [ ] Loot Rules, per team and for the whole guild: the system (Soft reserves and roll, Need and greed, Loot council,
      DKP, EPGP) and its settings: reserves a raider, +1 for main-spec wins, an attendance floor for main spec, items a
      night; DKP minimum bid and whether bids are open; EPGP base GP, minimum EP, default GP and off-spec share; points
      for being on time, each boss, the end of the night; late and left-early penalties; decay. House rules in words.
      Copy rules to another team.
- [ ] Points: standings for a DKP or EPGP team (with attendance over six weeks), the point history with who wrote each
      line, officers give a night's points in one click, add or take for one player with a reason, decay, undo a line,
      bring standings in from a paste (Name,DKP or Name,EP,GP), copy standings out as text.
- [ ] Attendance: taken from the raid (in raid now + bench) into the journal; shown on Points, Teams and the night board.
- [ ] Loot: the drops of the raid with, for each, who reserved it, whose wishlist holds it, and the ranking by the team's
      system. The loot master starts a drop; raiders with Dawnwatch answer in a small notice (never in a fight; queued
      until it ends): Need / Greed / Pass, a bid, or a note for the council; Need and greed roll for them. The loot master
      gives it: the log, +1 and the points charge follow by themselves; raid chat only on a click. Council members vote.
      History by raid night and by player.
- [ ] Wishlist: up to 10 items each character wants most, in order (shift-click an item into the box, or pick from items
      seen in our raids). Shared with the guild, shown to the loot master at a drop.
- [ ] The game calendar (if time allows, last): put a night into the calendar as a guild sign-up event from a click, and
      read the calendar's answers for those without Dawnwatch. The functions are in this build's documentation;
      `AddEvent` is marked as restricted. Unverified.

## 4. Recruiting (section Officers, officers only)

- [ ] Recruits: a record per recruit (name, class, level, role, spec, professions, time zone, where found, recruiter,
      date contacted, status Contacted / Talking / Invited / Trial / Member / Not a fit, trial start and length, check-in
      date and whether done, red flags, interview summary) and notes that are only ever added (name and time on each).
      Shared among officers. Note: like everything Dawnwatch sends, it goes over the guild's addon channel, which every
      guildmate's game receives; Dawnwatch shows it to officers only.
- [ ] A list grouped by status with search, check-ins due on top (and as a badge), joined guildmates moved to Trial by
      themselves, Use my target, Look up (level, class, zone from the target), Whisper, "/ginvite name" put in the chat
      box for the officer to send, copy a record or the list out as text.
- [ ] Interview: the guild's questions (officers write them); Ask puts one in a whisper to the recruit (sent only with
      Enter); a whisper from a recruit switches the page to them.

## 5. Insights (a new sidebar section)

- [ ] Activity: guildmates online by day and hour (counts only, never names), sampled by every Dawnwatch player and
      shared so the week fills in from everyone's hours; busiest hour and day; how many were on in the last day, week,
      month (from the roster's last-online); average online over the last eight weeks; joins and departures a week.
- [ ] Makeup: classes (count and share, in class colours) for everyone, level 60, active this fortnight, or one team;
      levels in bands; roles from profiles and teams; role counts per class.
- [ ] Needs: on My Profile, an opt-in "What I'd like help with" (levelling, gear and dungeons, attunements, professions,
      raiding basics, PvP), Helper, and when I usually play. The page shows tiles of who wants what, helpers online,
      new members without goals, and the guild's own gaps: raid roles short of the teams' targets, professions
      without a master, attunements few have. Whisper and Pair from a click.

## 6. QA, tests, release

- [ ] Scenarios for every feature, with several guildmates (sync, editors, refusals, late joiners, offline officers).
- [ ] Reachability: every page opens from the sidebar, its /dw word and the Go-to menu; every button and menu entry on
      every page is clicked once by a test without an error, as officer and as raider.
- [ ] Pictures of every page at the smallest size, at a large size and with the largest text; nothing runs off a page.
- [ ] Deliberate breaks for the new rules (breaks.py), all caught.
- [ ] Docs: dawnwatch.md (pages, wire kinds, checklist steps), FINDINGS.md (calendar, resize, raid functions),
      changelog, README; version 0.18.0; package; deploy through wf.ps1 after a dry run.

## Choices made here (say if any is wrong)

- Sign-ups live in Dawnwatch, between guildmates who have it; Discord's lists can still be pasted into a lineup.
- Points: one system per team, chosen on Loot Rules; officers write points, team leaders run nights and lineups.
- Lines of the points history are only sent by officers (also when relaying another officer's), as with reserves.
- Recruit records travel on the guild channel like everything else (see the note in 4).
- Activity shares counts per hour, never names.
