DAWNWATCH 0.48.1 (beta)
A guild hub for World of Warcraft: Forever (interface 16001)
Made by Song and Rig, for Crimson Dawn and for any guild that wants it


INSTALL

1. Close the game first. A version with new files needs the game started again: /reload is not
   enough. (0.41.0 to 0.47.0 each have new files: start the game again after unzipping.)
2. Unzip so that these two folders are:
      World of Warcraft\_forever_\Interface\AddOns\Dawnwatch
      World of Warcraft\_forever_\Interface\AddOns\Dawnwatch_Data
   (the folder that holds Dawnwatch.toc must be named exactly "Dawnwatch"). Dawnwatch_Data holds
   every recipe, the Gear Guide, the levelling gear (My Gear) and the consumables; it is loaded only when one of
   those pages is opened, so it costs no memory until then. Without it everything else works.
3. Start the game. Press J, type /dw, or click the sun crest on your minimap.

Dawnwatch needs nothing else. It runs on its own, and reads TrueSpy, Attune, Bagnon, Auctionator,
KinFolk, OpenMap and Gargul only when you have them (see WITH OTHER ADDONS).
Everything happens in the game: it talks only to guildmates who also run it, over the guild's own
addon channel. Nothing leaves the game.


IN A HURRY

  Open it?             J opens and closes Dawnwatch; Shift+J opens the game's guild window.
                       /dw look changes either key, or turns it off.
  Under attack?        /dw rally (or right-click the minimap crest, or the gold button in /dw):
                       the place, the number of enemies in view and the one aiming at you are
                       filled in. Click Send, then again to confirm. Alive or dead.
  Killed twice?        When the same hostile player has killed you twice within 15 minutes, your
                       call goes out by itself from where you fell. You are told, and one button
                       calls it off.
  A guildmate calls?   A banner and a chat line appear.
                       Show on Map   opens your map on their zone with a pin on the spot.
                       Ride to Aid   tells them you are coming.  Stand Down takes it back.
  Fight over?          The caller clicks Area Secured (or types /dw secure). After three quiet
                       minutes Dawnwatch asks the caller.
  Who is riding?       /dw muster

  In a fight the game does not let an addon open your map. The pin is still placed:
  press M, or click the yellow map-pin link in the chat line.


ENEMIES NEAR  (switches: /dw enemies; sounds: /dw sounds)

  Dawnwatch watches for hostile players: anyone you target, point at, or see a nameplate of.
  Watch      a small list of who is near, the most dangerous first, with level and class. It
  window     shows while enemies are near (or always, or only on /dw scan). Click a name to
             target them. Shift-click: kill on sight. Alt-click: ignore. Right-click: more.
             Drag it to move it, its corner to size it, the mouse wheel to scroll it.
  Sounds     one for an enemy, one for a kill-on-sight name, one for a deadly enemy. On
             /dw sounds you choose each sound, test it, switch it off, add sound files of
             your own, and say whose sightings may sound: your own, your group's, your guild's.
  Kill on    /dw kos Name Surname: the reason   (or the button on the Watch page). The newest
  sight      of your list is told to the guild, and guildmates' entries count for you.
             /dw kosguild Guild Name: the reason marks a whole guild.
  Sharing    who you see is told to your party or raid and to your guild, over Dawnwatch (not
             chat); what they see is listed in your watch window.
  Quiet      /dw snooze stills it for 15 minutes. It is quiet by itself in cities, instances
             and on flight paths; a kill-on-sight name is still announced in a city.
  Resting    In battlegrounds and in neutral places (Booty Bay, Ratchet, Gadgetzan, Everlook
             and more) the watch rests altogether and no call goes out by itself. /dw places
             has the switches and the list; /dw safe adds the place you stand in, or takes
             it off. A call you make yourself always goes.
  TrueSpy    /dw enemies has a button that takes over TrueSpy's kill-on-sight list, ignored
             names and wins and losses. TrueSpy's own data is not touched.

  What it cannot do here: this game hides the fight itself from addons. Nothing is known of a
  stealthed player, of what an enemy casts, or of who struck whom; so there is no stealth
  alarm, no enemy cooldowns and no kill feed. A click on a name cannot target them.


WHAT IT DOES BY ITSELF  (each has a switch: /dw automatic)

  Calls      counts the hostile players in view and picks the one aiming at you; calls the guild
             by itself when the same player has killed you twice; keeps your open call's enemy
             count up to date; asks whether the area is secured when it has gone quiet.
             Nothing pops up in a fight, and nothing after a death by creatures. Being asked
             after a death is a choice in Settings, and it starts off.
  Camps      a campfire you light (or a tent or chair you put up) is put on the guild's map where
             you stand, with the fire's grade. A fire you sit down by is put on the map too, also
             one a stranger lit. Your camp is taken off when you walk away from it.
             An addon cannot see a fire in the world: Dawnwatch knows of one when someone who runs
             it lights it or sits by it.
  Crafting   your recipes are read when you open your profession book; the farm list of your plan
             follows your bags; where a material turned up is remembered.
  Bank       the guild bank is read when you open it at a vault.

  Nothing is said in chat or whispered without a click of your own, unless you switch on a line
  for kill-on-sight names (/dw enemies). What goes out by itself goes to guildmates with Dawnwatch
  only (and to your group, for sightings): your camp, your recipes, the bank's stock, the enemies
  you see, a new enemy count for a call you already sent, and the one call above: killed twice by
  the same player. WHAT YOU SHARE below has the whole list.


THE WINDOW

The sections are down the left side. Click one and its pages open under it, one section at a time;
click a page to go there. (Until 0.46.0 the pages were tabs along the top.) Point at a section to see
what it is for and every page in it, or at a page for what it holds and its /dw word. Right-click a
section to go straight to one of its pages.
Find a page, top right: type a page's name, its old name or what you are after (enchants,
Gargul, a recipe) and Enter opens the first page found, or click one (/dw find <words>).
Go To, beside it, lists every section and page.
A small number beside a section or a page means something there waits for you.

WHERE EVERYTHING IS (0.48.0)

  Home              the guild at a glance
  Me                My Gear, Gear Guide, Consumables, Wishlist, My Loot, Attunements, My Profile, Uniforms
  Guild             Roster, Guild Chat, Board, Polls, News, Guild Gear, Activity, Classes & Roles, Nearby,
                    Paths & Promotions
  Hiscores          Kill on Sight, Patrol Points, Speedruns, Achievements
  Events & Groups   Events, Forming Now, Help Wanted, Guild Loot
  Crafting & Bank   Crafters, Plan, Crafting Requests, Coverage, Vault, Item List, Bank Requests,
                    Vault Ledger
  War               Calls, Watch, KOS List, Avoid List, Camps, Patrols, Overlord Reports
  Officers          Notices & Profile, Promotions, Field Reviews, Paths Setup, Guild History, Guild Info,
                    Raid Planner (officers only)
  Recruiting        Invites; Post for the ranks that may invite; Prospects, Recruits, Interview (officers)
  Settings          General, Sharing, Look, Chat Box, Notices, Automatic, Sounds, Enemy Watch, Watch Window, Places

WHAT THE PAGES DO

  Home       the guild at a glance: message of the day, open calls and camps, officers' notices and
             board posts, who is online, and a box to find who makes something.
  Me         My Gear (/dw mygear): what you wear, scored for your spec at your level, weak spots,
             and easy upgrades: your bags and bank, your quest log, dungeons near your level,
             guildmates' crafts, cheap auctions. Ctrl-click tries an item on.
             Gear Guide (/dw guide): raid and pre-raid best in slot for your spec (more below).
             Guild Gear (under Guild): what you and your guildmates wear, with enchants and a 3D model.
             Attunements: who in the guild is attuned to each raid and key.
             Wishlist: the items you want most. Achievements (under Hiscores): masters of each profession, Two
             Masteries, level 60. My Profile: your role, what you enjoy (PvP as your main interest,
             Inquisitor service), which character is your main. Your Characters (/dw alts): your
             other characters on this account in the guild, linked as one player with a click.
  Guild Chat guild chat in the window. Type and press Enter; click a name to whisper, an item to
             see it (shift-click puts it in your chat line).
  Guild      Roster: the guild in columns you can sort and filter, and a card for the member you
             select (rank, where they are or how long away, what they shared, main or alts,
             professions, notes) with Whisper, Invite and Their Recipes.
             News: who joined, left, changed rank or gained a level, with Congratulate and
             Welcome buttons.
             Nearby: guildmates who share their location on your zone map.
             Activity: when guildmates are on, by day and hour.
             Speedruns (under Hiscores, /dw speedruns): fastest to 60 and to each ten levels by time played, and
             who is levelling now; shared only with "Share my levelling times".
             Classes & Roles: classes, levels,
             roles. Invites (under Recruiting): guildmates' requests to invite someone (to invite, type /ginvite
             Name in chat; see ADD A MEMBER below).
             Paths & Promotions: the guild's ranks; click one for what it means, who holds it, how
             it is reached and where it leads; how far along you are, and asking the officers for
             your next rank (see PATHS AND PROMOTIONS below).
  Board      short guild posts, with the officers' notices first. Polls: a question, up to four
             answers, one vote each. Help Wanted: who would like help with what, the helpers,
             and the guild's gaps.
  War        Calls: every call, who rides and roughly how soon they could be there, how long ago. Calls close when the caller marks the area
             secured, or 15 minutes after the caller's last update.
             Watch: hostile players you targeted, moused over or saw a nameplate of. Stays on your
             character; never sent to anyone.
             Camps: field camps on the guild's map: campfires guildmates lit or sat down by, and
             camps reported by hand (/dw camp).
             Enemy Watch and Places (under Settings): how the enemy watch looks out, and where it rests.
  Crafting   Crafters: open your own profession book once and Dawnwatch reads your recipes. Then
             search any recipe or material to see who makes it and what it takes. Tick Show
             unlearned for every recipe of the game's professions, those nobody in the guild has
             learned too, with what they take: plan them before somebody learns them. Choose a
             profession (or Every Recipe under it) to list all its recipes by the skill they are
             learned at; "~" where that is not known (the skill it turns yellow at).
             Plan: the recipes you mean to make, and what they take (see below).
             Crafting Requests: ask a crafter, or everyone who knows the recipe, to make you something.
             Crafters say "I'll make it"; you mark it done.
             Coverage: which professions the guild has, what only one crafter can make, what
             nobody has learned yet.
  Bank       Vault: the guild bank tab by tab, slot by slot, as the game's own bank window shows it,
             as last read by a guildmate standing at the vault (everyone with Dawnwatch gets the
             newest reading from whoever holds it, shortly after logging in). Point at an item for its tooltip;
             click it to ask for it (never more than the bank holds; one open request an item);
             shift-click links it in chat. Item List: the same in one list (/dw stock).
             Bank Requests: officers, and a guild rank named Banker, answer; you mark it received.
             With KinFolk, its bank requests show here too (answered in KinFolk).
  Events & Groups (was Events & Loot until 0.46.0; /dw raids still opens it)
             Events: guild events with sign-up: Going, Maybe, Not Going, and your role.
             My Loot (under Me): what you looted and won in dungeons and raids, and every roll you made.
             Guild Loot (was Loot History): what guildmates got there, and Gargul's raid awards,
                        and who looted items were traded to
             (see LOOT WITHOUT GARGUL and LOOT HISTORY below).
  Officers   (officers only) who counts as an officer, the guild's profile, notices to the guild;
             Versions (developer mode). Promotions: members' requests and who meets a step, each
             member's record, your word on them, Promote and Say No. Guild History: who joined,
             who invited them, rank changes and departures. Paths Setup: what each rank means.
             Guild Info (also for any rank the game lets set the message of the day): the message
             of the day, the guild information, the game's guild news.
  Recruiting Post: the guild's ads, posted in a channel with a click (officers, and since 0.40.0
             every member whose rank may invite to the guild: they post the officers' ads as they
             are; only officers write, change, move and remove them). For officers only:
             Prospects: players without a guild found with /who. Recruits: a record for each
             recruit, trial check-ins, notes. Interview: the questions.
  Settings   every switch: General, Look, Chat Box, Notices, Automatic (what Dawnwatch does without
             being asked), Sounds, Enemy Watch, Watch Window, Places.

Gone in 0.31.0: the raid tools (Raid Nights, Discord Sign-ups, Lineup, Teams, Loot, Loot Master,
Loot Rules, Reserves, Points) and group runs on Events. The guild hands out loot with Gargul and
plans raids on Discord; Dawnwatch keeps the loot history.

Moved or renamed in 0.47.0 (every /dw word is as it was): see WHERE EVERYTHING IS above. Gear is
Guild Gear, Guild Leaderboard is Kill on Sight and Patrol Points, and the page Officers is Notices & Profile. Find a
page still finds them by their old names.


THE PLAN AND THE FARM LIST

  1. On Crafters search a recipe and click Add to Plan (tick Show unlearned for one nobody in the
     guild has learned yet); or on Plan type part of a recipe's name and click Add. Plus and minus
     set how many.
  2. The right side adds up what your recipes take: what you have (bags and bank), what is still to
     get, and what the guild bank held when it was last read (Ask Bank posts a bank request).
     A material you can make yourself is broken down into what it takes: bolts into cloth.
  3. While something is short, a small farm list on screen shows your count beside each material
     and follows your bags. You are told when a material is complete, and when everything is.
  4. Where a material turned up is remembered ("found before in ..."), so you know where to go.
  5. Say in Guild Chat says what you are short of in one line, at your click.

  Add a material no recipe asks for: type its name, or click into the box and shift-click the item.
  /dw farm shows or hides the farm list. The plan is your character's own and is sent to nobody.


CLASS STYLES, CRIMSON HALL, UNIFORMS, FORMING NOW AND THE RAID PLANNER (0.39.0, by Rig)

  1. Settings, Look, Window style: besides Dark stone and Parchment, My class (it follows the
     character you play) or any of the nine classes, each with its own colours and its own
     banner across the top (Picture: Window style default). It changes at the next /reload.
  2. Crimson Hall (Settings, Look; on as installed): crimson standards down both sides of the
     window and a gold frame round the pages; the guild's crest stays in the corner. The window
     is 80 pixels wider; Compact gives back the old width. It changes at the next /reload.
     (0.39.3: the frame's top edge runs above the page; before, it ran
     through the first row of every page, the search box and the check boxes on it.)
  3. Me, Uniforms (/dw uniforms): five Crimson Dawn uniforms, one for each kind of armour
     and the Theramore Harbor Marshal, on your own character in 3D (0.45.0), with where each
     piece comes from and a link to the look on the web (copy it into your browser).
  4. Events & Groups, Forming Now (/dw forming): post a group for questing, a dungeon, world PvP or
     RP, with where, the role you need and the open spots. Guildmates ask to join, and you
     invite them through the game. A post ends after 30 minutes. Guild groups listed in the
     game's Group Finder show here too once you have browsed it there: Dawnwatch only reads what
     the Group Finder found, and never searches, lists or applies for you.
  5. Guild, Roster: filters for role, rank and mains only, and for officers, families away 14,
     30, 60 or 90 days or more. Export puts the rows shown in a box to copy, as text or CSV
     (no notes, zones or last-online times). On Makeup, click a class or a role to open the
     roster with it.
  6. Bank, Vault Ledger (/dw bankledger; officers and bankers): the guild's balance and the
     bank's own log of what went in and out, read when you open the guild bank and kept on your
     computer. None of it is sent.
  7. Officers, Raid Planner (/dw raidplanner): lay out raids of 10, 20 or 40 by dragging
     guildmates in (filters for level 60 and online), with a spec, a role, a status and a note
     for each, and a bench. Plans stay on your computer and are not shared with other officers.
     Import Forgewatch copies the plans of Rig's Forgewatch addon once, when it is turned on.
  8. Calls: the open calls come first, the nearest first, with how many yards away each is.


PATROLS, CRIMSON AND DAWN POINTS, AND THE GUILD LEADERBOARD (0.38.0, by Rig)

  1. War, Patrols (/dw patrols): officers publish patrols, each with orders, a level range and an
     end date. A patrol can be a PvE route with a kill goal, gold farming, a visit to a place, an
     Overlord objective or a PvP campaign. Start Patrol has starter routes and Kalimdor routes
     to begin from; check their pins and creatures in the game before publishing one.
  2. A member picks a patrol and clicks Start Patrol: its numbered pins open on the map (on OpenMap
     too when you have it). My Patrol shows the goal and how far along you are. Kills your party
     or raid makes count towards a kill goal, and the report goes by itself once the goal is
     reached. Otherwise, write what you did and send the report.
  3. Officers, Field Reviews (/dw fieldreviews): an officer approves or denies each report (never
     their own).
     PvE, gathering, gold and visits earn Crimson Points; PvP and Overlord objectives earn Dawn
     Points. Patrols pay 5 to 30 points by level; a patrol pays once per character.
  4. War, Overlord Reports (/dw overlordreport): report an Overlord objective you helped with,
     without a patrol. Approved, it is worth 25 Dawn Points, once per objective a day.
  5. Hiscores, Patrol Points (/dw points): the guild ranked by Crimson, Dawn or both,
     counting what was approved in the last 90 days. Patrols, reports and reviews are kept for 90
     days.
  6. Paths Setup can add "two approved Overlord objectives" to a step of a path. Approved starter
     patrols show on Paths & Promotions.


LOOT WITHOUT GARGUL: MY LOOT AND GUILD LOOT (0.37.0)

  1. Nothing to set up: Dawnwatch reads the game's own loot lines in a dungeon or a raid (who got
     what, every Need, Greed, Disenchant and Pass with its roll, who won, everyone passed) and the
     boss that died just before. Gargul is not needed.
  2. Me, My Loot (/dw myloot): what this character looted or won there, and every roll
     you made, won or lost, with who won and everyone's rolls. By run, every roll, or everything;
     uncommon and better, rare and better, or epics; a search. Kept on this character for a year.
  3. Events & Groups, Guild Loot (/dw loot): the rare and better items guildmates got in dungeons
     and raids, how (Need 97, looted, from the loot master), where and from which boss, with what
     Gargul awarded. By run, or by member and item; raids, dungeons or both. Each member's
     Dawnwatch sends their own; one who saw a guildmate without Dawnwatch get something sends it.
  4. Settings, Sharing: "My rare finds" off sends nothing of yours.


LOOT HISTORY (0.31.0, with Gargul)

  1. The loot master hands out loot with Gargul, as usual. Each item Gargul awards in a raid led by a
     guildmate is written down by the loot master's Dawnwatch: what, to whom, when, in which raid,
     and whether it went off spec, to a soft reserve or to the disenchanter.
  2. The awards of a boss go to the guild together, a few seconds after the last of them. Anyone in
     the guild with Dawnwatch has them, and someone who logs in later gets them from whoever is on.
  3. A loot master who has Gargul but not Dawnwatch: the guildmates in the raid who have both write
     the awards down instead (the first of them, after a short wait).
  4. An award Gargul edits (another winner, off spec) or takes back changes here too. An officer
     can take a wrong one out: right-click it, Take Out of the Record.
  5. Events & Groups, Guild Loot: by run (each run's items and how many got something), or by
     member and item, with a search. Ninety days are kept. Right-click an item to put it on your
     wishlist. Awards Gargul made before Dawnwatch listened (in Gargul's own saved history) are
     taken in a minute after logging in.

  Gargul is only listened to, through the events it opens to other addons; nothing of Gargul's is
  changed. Settings, Automatic, Loot: switch it off and your Dawnwatch writes nothing down
  (you still see what guildmates recorded). A raid led by someone from another guild is not written
  down.


A MEMBER'S RECORD, AND GUILD HISTORY (0.36.0)

  1. Officers, Promotions: pick a member and the panel on the right is their record, to help you
     decide: the step they are on and what is met; when they joined and who invited them; whom they
     brought in themselves and how many stayed; every rank change and who made it; what they did in
     the last 30 days (calls they rode to, crafts made for others, event sign-ups, board posts, raid
     loot, levels); when they were last online, their alts, profile and notes. Scroll it with the
     mouse wheel. The list says who invited each member.
  2. Where it comes from: the game's guild log (who invited whom, joins, promotions and demotions
     with who did them, who left or was removed). The game keeps only its latest events; Dawnwatch
     now keeps them for good. With KinFolk enabled, its record of the weeks before is read too.
     What members did is what your own Dawnwatch saw while you were online, from 0.36.0 on.
  3. With KinFolk: click Import from KinFolk (top right of Promotions) once, so officers without
     KinFolk see the same join days, inviters and rank changes.
  4. Officers > Guild History (/dw guildhistory): every join, invitation, rank change and departure,
     newest first; search by name, filter by kind; who brings members in and how many stay. Pick a
     line and Their Record opens that member on Promotions.


THE AVOID LIST (0.46.0)

  War > Avoid List (/dw avoid): players and guilds of your own side the officers ask the guild to
  avoid, and why. When one of them is in your group or invites you, you get a window, a line in chat
  and a sound, once; in a fight the window waits until it is over. Their tooltip says it too.
  Switch it off, or press Test, on the page; the sound is chosen on /dw sounds.
  Officers add a name on the page, by right-clicking a player, or with
  /dw avoid Name Surname: the reason. The whole guild can read the list and the reasons.
  A player's guild is known only while they are near you, so a guild on the list may be noticed late.

KILL ON SIGHT: A WHOLE GUILD (0.48.0)

  Mark an enemy guild and everyone in it counts as kill on sight, for you and for your guildmates:
  the sound, the line in chat, and points on the board (3, or 1 when only you marked the guild).
  Three ways: War > KOS List, "Mark a whole guild"; right-click an enemy (their portrait, the Watch
  page, or the watch window); /dw kosguild Guild Name: the reason. /dw unkosguild takes it off.
  Up to 10 guilds each; a guildmate's mark on a guild lasts 90 days. Guildmates need 0.48.0 for it.
  An enemy's guild is known once they have been in sight of you, or of a guildmate who told you.

EVERY KILL-ON-SIGHT MARK (0.46.0)

  War > KOS List (/dw kos): every enemy the guild has marked, by whom, why and when. Each
  guildmate shares their newest 25 marks, and a mark lasts 30 days.


CONSUMABLES (0.45.0)

  1. Me, Consumables (/dw consumables): every kind of consumable your character can use
     (flask, an elixir for each stat, food, drink, weapon oil or stone, scroll, potions, runes)
     with the best of it for your class, spec and race, and how many you carry.
  2. Click one: the next best for it, best first, with what each gives and where it comes from.
     Shift-click links it in chat; a right click offers more.
  3. The order comes from what each item gives in the game's own tables at level 60, weighed for
     the spec. What Method.gg's guide for the spec names is marked. A race seldom changes the
     order: few racials change what a stat is worth.
  4. Any class, spec and race can be chosen: the same choice as in the Gear Guide.


THE KILL-ON-SIGHT BOARD (0.44.0)

  1. Hiscores > Kill on Sight (/dw kosboard): who in the guild kills the
     enemies on its kill-on-sight lists, the most points first, alts counted with their main.
  2. A kill counts when you fought someone on a list and saw them fall (Dawnwatch's usual win).
     On a guildmate's list: 3 points. Only on your own list, or one of your alts': 1 point, so
     marking someone just to score pays little. The same enemy scores for you once an hour.
     Everyone who fought them and saw them fall scores: the game tells no addon who struck last.
  3. Your kills are said in chat with what they scored; guildmates' kills too, unless you untick
     "Say guildmates' kills in chat" on the board.
  4. A count is each player's own Dawnwatch's word, like every shared figure in Dawnwatch.


THE WATCH WINDOW: CLICK TO TARGET (0.35.0)

  1. Click a name in the watch window: they become your target, as if you had clicked them.
     Settings > Watch Window can make it target and attack, or open the Watch page as before.
     The game targets only players near enough to be drawn; a name further away says so.
  2. In a fight the game freezes the window's target buttons: the names stay where they are and
     still target, and whoever comes near in the fight is listed after them, clickable once the
     fight ends. Moving, sizing and closing it wait for the end of the fight too.
  3. Drag its bottom-right corner to make it bigger, scroll it with the mouse wheel. Settings >
     Watch Window (/dw watchwindow): text size, order, background, columns, shrink to the names,
     lock, first size and place.


FROM KINFOLK, AND GUILD ANNIVERSARIES (0.34.0)

  1. Officers: with KinFolk still enabled, open Officers > Paths Setup (/dw kinfolk) and click Import
     from KinFolk once. It takes what your KinFolk recorded of everyone in the roster: the day each
     joined, the officers' hellos to new members, the last change to their rank, and KinFolk's path
     steps (trial passed, first raid, gifts to the bank ...). It goes to the whole guild and stays
     after KinFolk is removed. Importing again replaces it.
  2. "Two weeks in the guild" then counts from the real join day, for everyone, and says so:
     "joined 5 Nov (KinFolk's record)". Promotions shows the rest under a member's request.
  3. News (/dw anniversaries) shows today's guild anniversaries first, at 1, 3 and 6 months and then
     every year; Congratulate says one line in guild chat, once. A line in chat once a day tells them.


GEAR GUIDE WITH THE RAIDS (0.33.0)

  1. The Gear Guide opens on Raid BiS: the best with the loot The Barrow Deeps, Hyjal Summit and
     Onyxia's Lair are known to drop (as AtlasLoot lists it, and where the loot tables of
     wowtbc.gg and Method.gg agree), and tier 1 from the raids' tokens, as the items are since the
     raid rework of 14 December 2026. The pick for each slot and the next 5, by Dawnwatch's own
     score. Since 0.39.2 the Guide button also lists Wowhead's raid sets for the spec (22 of its
     28 guides had one on 16 December 2026; some have two or three, such as Balanced, Offensive
     and Defensive): the set's item for each slot, then the next 5 by score. A set may name an
     item no boss is confirmed to drop yet; such an item can score over 100. Each phase keeps the
     guide you chose for it. Click Raid BiS to choose Pre-raid. /dw guide raid and /dw guide pre
     do the same.
  2. The picks are made for your race (the button beside the weapons): a Dwarf needs 1% less hit
     from gear, a Human's Spirit, a Gnome's Intellect, a Tauren's Stamina count more. Hit counts
     only up to the spec's aim; a pick marked "hit at the aim" in gold left a higher score aside
     because the rest already brings the hit there.
  3. Only your side's items show: no Horde-only gear for the Alliance, and the other way round. A
     guide's pick for the other side shows as your side's version. (0.39.2: the Princess quest's
     rings too: Thrall's Resolve and the Eye of Orgrimmar are the Horde's, handed in to Thrall;
     the Songstone of Ironforge and Magni's Will the Alliance's.)
  4. Shift-click links now always reach the chat line: the game's own link goes in, a chat line
     opens if none is, and an item the game has not shown you yet goes in a moment later.
  5. Sets: tier 1 first, each piece with its token and the boss known to drop it.


PATHS AND PROMOTIONS (0.32.0)

  1. Guild, Paths & Promotions lists the guild's ranks from the lowest up, with what each means and
     how many hold it; your own rank says (you), the next ones (next). Click a rank for all of it on
     the right (0.40.0): what it means, who holds it, how it is reached, where it leads, and where it
     stands for you. It opens on your own rank: your path, the next rank and what it asks, each with
     the game's tick, cross or waiting mark and why. A next rank shows what it asks of you; one
     further up, your way there; officers also see who asked for it and who meets what it asks.
  2. Crimson Dawn's standard paths, until the officers change them:
       Initiate > Guardsman             two weeks in the guild
       Guardsman > Crimson Guard        runs Dawnwatch, and helpful in an officer's word
       Crimson Guard > Crimson Templar  raid ready, in an officer's word
       Crimson Guard > Dawn Rider       level 60, and PvP as the main interest (My Profile)
     Ranks are matched by name, capitals aside: a guild without those names sees no steps until its
     officers write their own on Paths Setup.
  3. Two weeks count from the first time your computer saw the member online at their rank, or from
     an earlier day an officer recognised. "Runs Dawnwatch" means heard from in the last two weeks;
     an officer can confirm it by hand. PvP as the main interest counts when shared on My Profile.
  4. When you think you are ready, ask for your next rank (with a word if you like): Ask for
     Guardsman, say. Only the next rank on your path can be asked for, never one past it (0.40.0).
     Where your rank leads to two (Crimson Guard to Crimson Templar or Dawn Rider, or any branch the
     officers write on Paths Setup), click the one you want, then ask for it. One request at a time,
     for two weeks. Officers see it, with the rank asked for, on their bell and their Promotions page,
     where Promote names that rank.
  5. Officers, Promotions: requests first, then members who meet a step, then everyone else on a
     path. Pick one for their path; Yes or Not Yet for helpful and raid ready, Dawnwatch: Confirm,
     and Days In the Guild for an earlier start. These words are shared with the guild's Dawnwatch.
  6. Promote opens a small window with the game's own button: your click runs the game's /gpromote,
     as if you typed it, one rank a click (Crimson Guard to Dawn Rider is two clicks, through Crimson
     Templar). Dawnwatch says promoted only when the roster shows it; if it has not in 20 seconds it
     says so and only watches two more minutes, without asking the game again. Say No answers the
     request with your word; no rank changes.
  7. Dawnwatch never changes a rank by itself, and the game only lets you promote to a rank below
     your own. A tick on the roster (and Ready, beside its filters) shows who meets a step.


ADD A MEMBER (0.25.1; 0.40.0; 0.40.2; off since 0.43.1)

  To invite someone, type /ginvite and their name in chat and press Enter, for instance
  /ginvite Kael Dawn. The game takes a guild invite only when you type it yourself, never from
  an addon or a macro. Your rank must be allowed to invite (the game's own rank setting).

  The Add Member button, the Add a Member window and the Invite buttons on the Invites page,
  on recruits and in the Prospects menu are off since 0.43.1: Dawnwatch's press of the game's
  Invite Members button did not work in the game. Their places say what to type instead, and
  /dw invite [name] says it in chat. When the game answers "You have invited ...", Dawnwatch
  still counts it: a guildmate's request is answered, a recruit's record says Invited.

  Requests already made still show on Recruiting > Invites, with Say No for officers.


GUILD INFO (0.32.0, officers)

  Officers, Guild Info changes what the game itself shows the whole guild:
  * Message of the day: type it and click Set Message of the Day. A small window gives the line
    /gmotd with your text: Copy the Line, Ctrl+C, then paste it in chat with Ctrl+V and press Enter
    (the game takes /gmotd only from you, not from an addon or a macro: 0.40.0). It says when the
    game shows the new one.
  * Guild information: the game lets no addon change it, and has no slash command for it. Dawnwatch
    shows it and keeps a draft: Start From Current, edit, Copy (then Ctrl+C), and Open the Game's
    Guild Window (it presses the game's own guild button, as Shift+J: 0.40.2): there, Info, Edit,
    paste over the text and Accept.
  * The game's guild news: pin a piece to the top for everyone, or unpin it (ranks that may set the
    message of the day).


WITH OTHER ADDONS

  Dawnwatch needs none of these and uses each when you have it (Settings has a switch for each).
  Every page works without them:
  OpenMap    Dawnwatch's pins show over OpenMap's stitched world map, and its menu gets a switch
             for them. Show on Map glides the map to the place.
  TrueSpy    enemies on your TrueSpy kill-on-sight list are marked on Watch, in the rally draft and
             on the banner of a guildmate's call. Dawnwatch only reads TrueSpy's list.
  KinFolk    Crafters also names the crafters KinFolk knows of ("via KinFolk"); the Bank pages show
             KinFolk's bank requests, and its reading of the vault where that is newer. Read on your
             own computer only; never sent on.
  Attune     your own attunements. Without it you still see the guild's, as guildmates who have
             Attune tell them.
  Bagnon     your bank and your other characters on the plan. Without it: your bags, and the bank
             while you stand at it.
  Auctionator  prices as it saw them. Without it: prices guildmates who have it tell you.
  Gargul     what it awards in the guild's raids goes into the loot history (see LOOT HISTORY).
             Without it you still see what guildmates' Gargul recorded.
  Addon authors: DawnwatchAPI lets your addon read backup calls and the loot history.


FOR OFFICERS

  The Guild Master and the rank below are officers to begin with. The Guild Master can change how
  far down the ranks that goes, and whether everyone or only officers may start polls.
  Officers write the guild's motto, a few words about it and its link (shown on everyone's Home),
  post notices, and answer bank requests. Dawnwatch tells nobody apart by anything but the rank the
  game's own roster shows, so nobody can make themselves an officer.
  To fill the Bank's pages, someone opens the guild bank at a vault with Dawnwatch running; the guild
  gets it from them, and from anyone holding it when they log in. /dw diag says how much you hold.
  Recruiting: write the guild's ads once on Post (every officer has them; {guild} is the guild's
  name) and click Post beside General, Trade, LookingForGroup or any channel you are in: the ad is
  said as your line. Since 0.40.0 every member whose rank may invite to the guild has Post too:
  they choose one of the officers' ads and post it as it is; writing, changing, moving and removing
  ads, and the two whispers, stay the officers'. Everyone who posts sees where the guild last
  posted, and a second post in the same
  channel within 15 minutes takes a second click. Choose an ad or one of the two whispers on the
  list and change it in the big box below: Enter or Save keeps it for every officer, Undo drops
  what you typed. A text marked * has changes not saved yet; they wait while you edit another.
  Move Up, Move Down and Copy order and copy the ads. Prospects (switch it on first): each Scan asks
  /who about one zone and keeps the players there without a guild, at most 200, each forgotten
  after 21 days unseen; Whisper sends them the officers' text (with Enter), Add Recruit gives them
  a record, Hide takes them off the list. It is kept on your computer only.
  Developer mode (Settings, For officers) adds a Versions page under Officers: which Dawnwatch every guildmate
  runs. After you upload a new version to CurseForge, type its number there (with the page's
  address and a message of the day) and click Tell the Guild: every older Dawnwatch (0.18.2 on)
  asks its player to update when they log in. Dawnwatch cannot look at CurseForge by itself.
  Since 0.40.1 that happens without typing: a copy downloaded from CurseForge (or GitHub) tells
  guildmates its version, and every older Dawnwatch says in chat and on Home that the newer one is on
  CurseForge, and who runs it. An officer's Dawnwatch passes it on as the officers' word, so older
  copies (0.18.2 on) are asked too. A copy built from the workspace never counts.


WHAT YOU SHARE

  Every switch for it is on one page: Settings, Sharing (/dw sharing).

  Everything goes over the game's addon channel of your guild (and of your party or raid, for
  sightings), to those who run Dawnwatch. Nothing is sent anywhere outside the game.

  Off until you turn it on:   your location as you move (Nearby or Settings); your role, interests
                              (with PvP as your main interest and Inquisitor service) and main (My
                              Profile or Settings); a line in guild chat with your
                              call; a line in party or guild chat when a kill-on-sight name comes
                              near (/dw enemies).
  On until you turn it off:   the hostile players you see (name, class, level, and where you
                              stood) and the newest names on your kill-on-sight list (/dw enemies);
                              the recipes and skill levels read from your own profession book, what
                              you wear, and prices from your Auctionator when a guildmate asks
                              (Settings, Sharing); your attunements (Me, Attunements,
                              Share mine); the place of a campfire you light or sit down by, at
                              that moment, and a backup call from where you fell when the same
                              player has killed you twice (/dw automatic).
  Always:                     which version of Dawnwatch you run, and how many guildmates were
                              online each hour (a count, never names); your kill-on-sight board
                              count (kills, how many on your own marks, the last one) once you
                              kill someone on a list.
  Never shared:               your Watch list, the potential members a /who found, the notes you
                              write about members, the recipes your own book lists as not learned,
                              your plan and farm list, where you found things, the Vault
                              Ledger, the Raid Planner's lineups and a roster you export.
  What you post is seen by the guild: requests, events and sign-ups, your wishlist, polls and votes,
  board posts, camps, what you tick on Help Wanted, a request to the officers for a promotion review
  (and officers' answers, and their words on a member's path: helpful, raid ready, an earlier start).
  Riding to a call sends a rough time to get there, worked out from your distance then. A rally call shares the
  place, the number of enemies and the attacker in the draft when you send it.
  What you read at the guild bank is told to the guild as item numbers, counts and the slots they
  lie in.
  What Gargul awards in a guild raid is told to the guild (item, winner, time, raid, off spec) by
  the loot master's Dawnwatch, or a raider's when the loot master has none (Settings, Automatic).
  The rare and better items you get in a dungeon or a raid are told to the guild (item, how, the
  roll, where, the boss), unless My rare finds is off (Settings, Sharing). Your own rolls and
  everything else on My Loot stay on your computer.
  A patrol or Overlord report goes to the guild (the patrol, the zone, your count and your note),
  and so does an officer's decision on it, with the points.
  A group you post on Forming Now goes to the guild for 30 minutes (what, where, the role it needs
  and the open spots), and so does asking to join one, with your role.
  Guild chat typed in Dawnwatch is ordinary guild chat, and so is a line said with one of the
  "Say in Guild Chat" buttons.


COMMANDS

  /dw                  open or close the hub
  /dw rally            call for backup
  /dw muster (calls)   the Calls page: every call and who rides
  /dw secure           mark your call secured
  /dw camp             report or update a field camp by hand
  /dw farm             show or hide the farm list
  /dw forget Tailoring take a profession you no longer have off your list (it goes by itself too)
  /dw find <words>     find a page by its name, its old name or what it holds
  /dw home | character | guide | consumables | gear | attunements | wishlist | achievements | profile
  /dw chat | roster | news | nearby | activity | makeup | invites | board | polls | needs
  /dw watch | camps | enemies | places | artisans | plan | requests | coverage
  /dw avoid | kos      the guild's avoid list; every kill-on-sight mark of the guild
  /dw kosboard         the kill-on-sight board (Hiscores)
  /dw kosguild <guild>: <reason>   a whole guild on your kill-on-sight list (/dw unkosguild <guild>)
  /dw bank (the vault) | stock | bankrequests | events | myloot (rolls) | loothistory (loot, gargul, guildloot)
  /dw officers | versions (officers, developer mode) | settings | look | chatbox | notices | automatic | sounds
  /dw paths (ranks)    the guild's ranks and your path; /dw promotions, /dw pathrules (officers)
  /dw patrols | overlordreport | leaderboard   patrols and the guild's points; /dw fieldreviews (officers)
  /dw uniforms | forming (groups, lfg)   guild uniforms, groups forming now
  /dw bankledger (ledger)  the Vault Ledger (officers and bankers); /dw raidplanner (officers)
  /dw guildinfo | motd the message of the day, the guild information and news (officers)
  /dw post | prospects | recruits | interview   recruiting (officers; post also for ranks that may invite)
  /dw guide [raid|pre|sets|loadouts]  the Gear Guide
  /dw keys             which keys open Dawnwatch and the guild window
  /dw christmas        the Christmas look on or off; /dw christmas snow or sleigh: the falling snow
                       or Santa's sleigh on or off; /dw christmas fly: the sleigh across now
  /dw newyear          the New Year look on or off; /dw newyear confetti or fireworks: each on or
                       off; /dw newyear fire: some fireworks now
  /dw sound on|off     the sound of an incoming call
  /dw share on|off     sharing your location
  /dw test             a made-up call on your computer only (nothing is sent)
  /dw diag             what the game allows Dawnwatch to do; say what it prints if something is wrong
  /dw help


GOOD TO KNOW

  * The windows are made of the game's own window frame, dark stone, buttons and tick boxes,
    with Crimson Dawn's crest and colours, Theramore at dawn across the top, and the game's own
    icons. /dw look has "Window style": Dark stone (as installed), Parchment (the pages on
    the game's parchment in dark ink), My class or one of the nine classes; it changes at the
    next /reload. After installing a new version with new pictures, restart the game once: it
    only finds new picture files when it starts.
  * Your own look (/dw look): the picture across the top (the window style's own, Theramore at
    dawn, the crimson sunrise, none, or your own) and your guild's name and garrison over it.
    Your own picture: 1024 x 128 pixels (or 256 or 512 high), .tga or .blp, in a folder of its own,
    Interface\AddOns\DawnwatchBanner\ (updates leave it alone). Restart the game, then type
    its name on the Look page.
  * Christmas: from 1 to 26 December the window dresses up: a garland with soft lights
    and bows across its top, a strand of pine down each side, a Santa hat on the crest, gifts
    at its bottom corners and snow falling round it. Every 10 to 30 seconds Santa's sleigh flies
    by above the window: the game's own reindeer and Great-father Winter, waving, in a sleigh
    drawn for Dawnwatch. The lights brighten and soften slowly and never flash. /dw look has
    "Christmas look": snow and Santa's sleigh (as installed), falling snow only, Santa's sleigh
    only, nothing falling or flying, or off; /dw christmas does the same. Only on your screen,
    and all of it stands still while the window is closed.
  * New Year: from 27 December to 6 January the same pieces turn to gold tinsel, stars, a party
    hat, a crate of rockets and confetti, and the game's own fireworks go up behind the window,
    a few every 10 to 25 seconds, without sound. It follows the choice you made for Christmas:
    whoever turned that off sees nothing new. /dw look or /dw newyear changes it.
  * Chat lines (/dw chatbox): what Dawnwatch tells you without being asked comes in six kinds,
    calls for help, enemies near, requests and polls, guild news, your camp, plan and loot, and
    Dawnwatch updates. Settings, Chat Box sends each kind to the chat tab you choose, or nowhere,
    and has the switches of each kind's lines. For a tab of Dawnwatch's own: right-click a chat
    tab, Create New Window, name it, then pick it there. Answers to what you click or type show
    in the chat tab in front.
  * Quiet calls and the bell (/dw notices): a call that comes while you are in a dungeon, raid,
    battleground or arena, at the auction house, the mailbox, the bank or the guild vault, trading
    or at a vendor (and, if you choose, in a fight) has no banner and no warning sound: it waits
    on a small bell by the minimap, which shows how many things wait. Click the bell: the newest
    opens (a call's banner and the Calls page). Right-click: dismiss it; Shift + right-click:
    all of them. Shift + drag: move the bell. When you close the auction house, mailbox, bank,
    trade or vendor, or a fight ends, the newest call still open shows its banner. Arriving in
    Stormwind, Ironforge, Darnassus, Orgrimmar, Thunder Bluff or Undercity, or opening your bank,
    the bell says how many crafting requests you can make (officers and bankers: how many bank
    requests wait). Settings, Notices has a switch for each.
  * Any screen: drag the grip in the window's bottom-right corner to make it bigger (the pages
    show more), hold Ctrl and turn the mouse wheel on it to zoom. /dw look has Zoom, Text size
    and Reset Window. The window is never larger than your screen, at any resolution or UI scale.
  * Right-click: a line of any list offers what can be done with it (whisper, invite, request,
    show their recipes ...); a section or a tab, the pages there; the window (or Go To, top right), every section.
  * Rogues: your Lockpicking skill is told to the guild like a profession. On Crafters, search
    "lockbox" to find who can open one.
  * Bagnon: your bank counts on the plan even away from the bank, as Bagnon last saw it, and
    the plan says what your other characters carry. Auctionator: what a material costs.
    Dawnwatch users on the same server type share prices on request; the freshest is used.
    On the plan, Auctionator List puts what you are short of on Auctionator's shopping list
    "Dawnwatch plan" (right-click a material for just that one).
  * Me, Attunements: who in the guild is attuned to each raid and key, who is on the way and
    their next step; By member (one guildmate's every attunement) and Table (everyone against
    every attunement). Guildmates are seen when their own Dawnwatch tells what their Attune knows,
    or (without Attune) which attunement quests they have done. Without Attune on your own
    computer you see what guildmates with Attune told. Guild, Guild Gear: what guildmates wear, slot
    by slot with the game's tooltips, each item's enchant by name ("no enchant" marked from level
    60 where a slot takes one), their average item level, who wears an item, and the one picked in
    3D: you as you are, a guildmate in your group close by as they are, anyone else's gear tried
    on your own character. Drag to turn it, the mouse wheel to come closer.
  * Me, Gear Guide (/dw guide): raid best in slot (since 0.33.0, for your race and side) and
    pre-raid best in slot for every spec, by Method.gg's and
    Wowhead's WoW Forever guides (their writers and dates under the choices; with the raids,
    Wowhead's raid sets, read on 16 December 2026) or by Dawnwatch's own
    score, on a paper doll and on your character in 3D. Click a slot: the guide's picks, the next
    10 by score, PvP rewards, or any item you can wear found by name. Marks: you wear it, in your
    bags or bank, a guildmate makes it or wears it. Sets: tier 0.5 (a version per role), tier 0,
    PvP, crafted. My Loadouts: 20 of your own per character, from the picks, your gear or a set;
    Copy Out and Paste In share one as a line of text. Where items come from: AtlasLoot's lists,
    read as data; raid loot AtlasLoot does not list yet, where the loot tables of wowtbc.gg and
    Method.gg agree item for item (0.39.2, with thanks).
  * Crafters, Show unlearned: which recipes WoW Forever has, their profession and skill come from
    AtlasLoot's list for WoW Forever (read as data, with thanks); what they take, what they make
    and their names from the game's own data.
  * Achievements (Hiscores, Achievements), by member (the most first, alts with their main) or by
    achievement: Master of each profession at 300 (Herbalism, Mining and
    Skinning too), Two Masteries, Level 60. A master is marked with the profession's icon in
    a ring of gold on the roster and among the crafters. Your Dawnwatch tells the guild your
    skills, with your recipes (Settings, Sharing).
  * Camps: an iron oven, an anvil, a loom or any other camp piece put down at a camp is added
    to it by itself, also when a guildmate puts it down at your camp (or you at theirs).
    /dw diag says what the windows are made of and names any part the game refused.
  * This game hides the combat log from addons. Dawnwatch cannot see who hits you. It sees that you
    are hurt, and which hostile players you targeted, moused over or saw a nameplate of, and who of
    them is aiming at you. What it can read is the game's death recap: the last blows before you
    died, by name. The call that goes out by itself needs the same hostile player among those
    blows at both deaths. A death by creatures counts towards nothing, whoever stood by. You can
    always type a name, change the count, or send with no attacker at all.
  * If a campfire you light is not reported, type /dw diag right after lighting it and pass on the
    line "Camp casts seen": it names the spell the game reported, which Dawnwatch may not know yet.
  * A call, request, event or poll reaches guildmates who are online with Dawnwatch. Someone who
    logs in later gets what is still open from its writer's own game, so only while the writer is
    online.
  * Guild messages go out one a second. In places where the game holds addon messages back, your
    call waits and goes out by itself the moment it may; the draft and the hub's bottom line say so.
  * If the game will not take a chat line from Dawnwatch, the line is put in the game's own chat
    box, set to guild chat: press Enter there.
  * Nothing leaves the bank by itself, and nobody is invited, whispered or spoken for in chat
    without your own click or key press (the one exception is yours to switch on: a line in party
    or guild chat when a kill-on-sight name comes near).
  * New members: when someone joins, a line in your chat says so with [Welcome Them]; one click
    says your welcome in guild chat, once. Write your own welcome ({name} is their first name),
    or switch the line off, on /dw automatic.
  * Keys: J and Shift+J are set while Dawnwatch runs, over the game's and over KinFolk's J option;
    your own key bindings are never changed, and None on /dw look gives a key back.
