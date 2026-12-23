**Updating from 0.43.1 or older?** Close the game and start it again once: 0.44.0 brings new files, and a `/reload` doesn't load new files. Installing by hand? Since 0.31.0 the download has two folders, **Dawnwatch** and **Dawnwatch_Data**: put both in your AddOns folder.

## 0.44.0: the kill-on-sight board
- **Rally > Guild Leaderboard, Rank by: Kill on sight** (`/dw kosboard`): who in the guild kills the enemies on its kill-on-sight lists, the most points first. Alts count with their main.
- A kill counts when you fought someone on a list and saw them fall. On a guildmate's list it's worth **3 points**. On only your own list, or an alt's, it's worth **1 point**, so marking someone just to score pays little.
- The same enemy scores for you once an hour, so nobody can farm a friend from the other side.
- Everyone who fought them and saw them fall scores. The game doesn't tell addons who struck the last blow.
- Your kills are said in chat with what they scored. Guildmates' kills are too, unless you untick **Say guildmates' kills in chat** on the board.

## 0.43.1: type /ginvite to invite
- **Add Member and the Invite buttons are off for now.** Dawnwatch's press of the game's Invite Members button didn't work in the game. To invite someone, type `/ginvite Name` in chat and press Enter. Your rank must be allowed to invite.
- Where the buttons were (bottom right of the window, the Invites page, a recruit's record, the Prospects menu), Dawnwatch now says what to type. `/dw invite Name` says it in chat.
- An invite you type still counts: when the game says "You have invited ...", a guildmate's request to invite that player is answered, and a recruit's record says Invited.
- A `/reload` is enough after updating from 0.43.0.

## 0.43.0: levelling speedruns by time played
- New **Members > Speedruns** (`/dw speedruns`): the guild's fastest to 60 and to each ten levels, by the time played (/played), and **Levelling now**: who is levelling and how long each level takes them. Filter by class.
- Dawnwatch reads your time played after login and after every level up. The game's "Total time played" line stays out of your chat for those reads; a `/played` you type shows as always.
- A level only gets a time when Dawnwatch read it at that level, so a character shows "seen from level N" for levels it reached before. No guesses.
- Nothing is shared until you tick **Share my levelling times** on the page. Your own times show for you either way.
- Officers can **Start a Season**: its boards hold only characters Dawnwatch first saw at level 1 or 2 during the season.

## 0.42.0: your alts linked for you
- Log in on another character of the same WoW account in the same guild, and Dawnwatch asks once: **Link** them as one player (pick your main; the one with the most time played, else the highest level, is suggested), **Not Now** or **Never**. Rosters then show your alts under your main.
- Each alt says "I am an alt of ..." of itself, exactly as when you type it on My Profile, and only while **Share my profile** is on. Your account is never named or sent.
- Already typed a different main on My Profile? Dawnwatch doesn't overwrite it: it asks which stands.
- `/dw alts`, or **Your Characters** on My Profile, links or unlinks them any time. Alts on another WoW account are still linked by typing on My Profile.

## 0.41.0: My Gear, with easy upgrades for your level
- **Character** now opens on **My Gear** (`/dw mygear`): what you wear, each item scored for your spec at your level, with red marks on weak spots (an empty slot, an item far below your level) and gold ones where an easy upgrade is known.
- Beside it, **easy upgrades** by where to get them, easiest first: something already in your bags or bank, a reward of a quest in your quest log, a boss drop in a dungeon near your level (inside a dungeon, its own drops first), something a guildmate crafts, and cheap green or blue items on the auction house (with a price Auctionator saw, under a cap that grows with your level). World drops are never suggested.
- The spec comes from your talents; before you have any, your class's usual levelling spec. You can choose another. Plate and mail wait for level 40, and off-hand weapons for Dual Wield.
- Click a slot to see only its upgrades. Ctrl-click an item to try it on in the game's dressing room; right-click to link it or ask a crafter.
- The Gear Guide (raid and pre-raid BiS) and the guild's Gear page are still there, next to My Gear.

## 0.40.2: Add Member invites with a click
- **Invite** is back in Add a Member, without typing or copying a line. It presses the game's own Invite Members button for you: the game's Add Member box opens with the name already in it, and you press its **Accept**. (The game takes a guild invite only from its own buttons or a line you type, so Dawnwatch presses its button rather than inviting itself.) The game's guild window has to be open for that: if it isn't, the button says **Open the Guild Window** first, and Invite comes next.
- The `/ginvite` line stays under it, for a fight (when Dawnwatch can't press the game's buttons) or if the game turns the press down.
- **Open the Game's Guild Window** on Officers > Guild Info now presses the game's own guild button too, as Shift+J does. Before, Dawnwatch opened the window itself, and the game could then refuse its own Invite Members until a `/reload`.
- When either button opens the game's guild window, Dawnwatch's main window closes so you can see it: the game's window sits in a lower layer and would open behind Dawnwatch's. Add a Member stays open. J brings Dawnwatch back.
- A `/reload` is enough after updating from 0.39.1 or later.

## 0.40.1: told when a newer Dawnwatch is on CurseForge
- **Update notices without anyone typing a version.** Dawnwatch can't look at CurseForge itself, so from 0.40.1 a copy downloaded from CurseForge tells guildmates its version. When a guildmate runs a newer one than yours, you're told once in chat and on Home: "0.41.0 is on CurseForge (Mira runs it)". An officer's Dawnwatch passes the version on to older copies (0.18.2 on) as well, so officers no longer have to type it on the Versions page.
- A `/reload` is enough after updating from 0.39.1 or later.

## 0.40.0: click a rank on Paths & Promotions, ask for your next rank, Add Member fixed, Events & Loot, and more ranks can post ads
- **Paths & Promotions** (Members): click any rank to see all of it on the right: what it means, who holds it (and how many are online), how it's reached, where it leads, and where it stands for you. The page opens on your own rank, with your path and what your next rank asks. Your next ranks are marked **(next)** in the list, or **(next: ready)** when you meet everything they ask.
- A request now names the rank you're asking for (**Ask for Guardsman**, for instance), and you can only ask for the next rank on your path, never one past it. Click a rank further up and it shows the way there instead.
- Where your rank leads to two (Crimson Guard to Crimson Templar or Dawn Rider, or any branch officers write on **Paths Setup**), click the one you want, then ask for it. A branch officers add before the game has the rank shows up by itself once the rank exists.
- Officers see the rank asked for on **Promotions**, where Promote names it, and on Paths & Promotions under **For officers**: who asked for a rank and who meets everything it asks. Requests sent from 0.39.3 or older show as a review, as before.
- **Raids & Events** is now called **Events & Loot**. Its pages are the same, `/dw raids` still opens it, and Find a page still knows the old name.
- **Recruiting > Post** is now open to every member whose rank can invite to the guild (the game's own rank setting), not only officers: they pick one of the officers' ads and post it in a channel with a click. Only officers write, change, move and remove ads, and the two whispers stay theirs. Everyone who posts sees where the guild posted last, so nobody posts twice in a row.
- **Add Member** works again. The game refused its Invite to Guild button with "A macro script has been blocked from an action only available to the Blizzard UI": it takes a guild invite only when you type `/ginvite` in chat yourself, never from an addon or a macro. The window now gives you the line, `/ginvite` and the name: type it in chat, or click **Copy the Line**, press Ctrl+C, then paste it in chat with Ctrl+V and press Enter. When the game answers "You have invited ...", a guildmate's request is answered and a recruit's record says Invited.
- The name box in Add a Member now **suggests names as you type**: guildmates' invite requests, the officers' recruits, players /who found without a guild, and the game's own list (online players it knows who aren't in your guild). Up and Down or Tab mark one; Enter or a click takes it. Guildmates are never suggested.
- **Set Message of the Day** (Officers > Guild Info) works the same way now: the game won't take `/gmotd` from a macro either, so the window gives the `/gmotd` line to copy and send in chat.
- A `/reload` is enough after updating from 0.39.1 or later.

## 0.39.3: the Crimson Hall frame no longer runs through the page
- With **Crimson Hall** on (as installed), the gold frame round the pages now starts just under the page's tabs. Before, its top line ran through the first row of every page: on **Members** the search box, the check boxes and the filter buttons sat on it.
- A `/reload` is enough after updating from 0.39.1 or 0.39.2.

## 0.39.2: the Gear Guide caught up with the raid gear rework
- **Wowhead's raid sets** are new choices under **Guide** in Raid BiS, after Dawnwatch's score: 22 of Wowhead's 28 WoW Forever guides had one on 16 December, some two or three (such as Balanced, Offensive and Defensive). Pick one to see the set on the doll and on your character, with Dawnwatch's next 5 by score under each slot. Raid BiS and Pre-raid each remember the guide you chose.
- **Raid BiS** uses the raid items as they are since Blizzard's rework on 14 December: new item levels (most raid loot is now 68 to 72, tier 1 helms 70) and new stats.
- Every raid boss now has known loot, the Barrow Deeps' prison wing too (only part of its loot is known), and so does Hyjal Summit's trash. 76 drops that AtlasLoot doesn't list yet were added where the loot tables of wowtbc.gg and Method.gg agree item for item: 359 raid items in all, up from 285.
- The picks never put on two items the game won't let you wear together: one of The Watchers' signets at a time, and one crafted tier piece. Before, Protection Warriors and Paladins, among others, were told to wear two signets.
- Thrall's Resolve and the Eye of Orgrimmar now count as Horde-only (their quest is handed in to Thrall), and the Songstone of Ironforge and Magni's Will as Alliance-only, so an Alliance feral tank is no longer offered Thrall's Resolve.
- Tier 1 gloves and leggings stay out of Dawnwatch's Raid BiS until a boss is known to drop their tokens. A Wowhead set may still name them, or an item whose boss isn't confirmed yet: such an item can score over 100.
- A `/reload` is enough after updating from 0.39.1.

## 0.39.1: the guild crest back in its corner, standards fixed
- The guild crest is back in the round portrait in the window's top-left corner, with Crimson Hall too. In 0.39.0 Crimson Hall moved it into a medallion in the banner and left the corner's ring empty.
- With the Christmas look on, Santa's hat sits on the crest there again.
- The crimson standards down both sides keep their shape: in 0.39.0 they were squeezed narrow and stretched long. They're redrawn at the size they're shown, with a round sun and a swallowtail end.
- Restart the game once after updating so it loads the new standard picture.

## 0.39.0: class styles, Crimson Hall, uniforms, Forming Now and the Raid Planner (by Rig)
- **Settings > Look > Window style** now offers **My class**, which follows the character you play, and each of the nine classes, with its own colours and its own banner across the top (Picture: **Window style default**).
- New **Crimson Hall** look, on as installed: crimson standards down both sides, a larger guild crest and a gold frame round the pages. It makes the window 80 pixels wider; choose **Compact** on the Look page for the old width.
- New **Character > Uniforms** (`/dw uniforms`): five Crimson Dawn uniforms, one per armour type plus the Theramore Harbor Marshal, with where each piece comes from and a dressing-room link to copy into your browser.
- New **Raids & Events > Forming Now** (`/dw forming`): post a group for questing, a dungeon, world PvP or RP, with where, the role you need and the open spots. Guildmates ask to join and you invite them through the game. Posts end after 30 minutes. Guild groups listed in the game's Group Finder show here too once you've browsed it there; Dawnwatch only reads them and never searches, lists or applies for you.
- **Roster**: filter by role, rank or mains only; officers can also list families away for 14 to 90 days or more. **Export** gives the rows shown as text or CSV to copy (no notes, zones or last-online times). On **Makeup**, click a class or role to open the roster with it.
- New **Bank > Vault Ledger** (`/dw bankledger`, officers and bankers): the guild's balance and the bank's own log of what went in and out, read when you open the guild bank and kept on your computer only.
- New **Officers > Raid Planner** (`/dw raidplanner`): drag guildmates into 10-, 20- or 40-player lineups, filter for level 60 and online, and set each player's spec, role, status and a note, with a bench. Plans stay on your computer and aren't shared with other officers. **Import Forgewatch** copies plans from Rig's Forgewatch addon.
- **Calls** lists open calls first, nearest first, with how many yards away each one is.

## 0.38.0: patrols, Crimson and Dawn Points, and the guild leaderboard (by Rig)
- New **Rally > Patrols** (`/dw patrols`): officers publish patrols with orders, a level range and an end date. A patrol can be a PvE route with a kill goal, gold farming, a visit to a place, an Overlord objective or a PvP campaign. Starter routes and Kalimdor routes are ready to start from.
- Members pick a patrol and click **Start Patrol**: its numbered pins open on the map, on OpenMap too if you have it. **My Patrol** shows the goal and your progress. Kills by your party or raid count toward a kill goal, and the report sends itself once the goal is reached. For other patrols, write what you did and send the report.
- New **Officers > Field Reviews** (`/dw fieldreviews`): officers approve or deny reports, never their own. PvE, gathering, gold and visits earn **Crimson Points**; PvP and Overlord objectives earn **Dawn Points**. A patrol pays 5 to 30 points depending on its level, once per character.
- New **Rally > Overlord Reports** (`/dw overlordreport`): report an Overlord objective you helped with, no patrol needed. Once approved, it's worth 25 Dawn Points, once per objective a day.
- New **Rally > Guild Leaderboard** (`/dw leaderboard`): the guild ranked by Crimson Points, Dawn Points or both, counting the last 90 days.
- **Paths Setup** can require two approved Overlord objectives for a step. Approved starter patrols show on **Paths & Promotions**.

## 0.37.0: loot and roll history, with or without Gargul
- New **Raids & Events > My Loot** (`/dw myloot`): what you looted and won in dungeons and raids, and every roll you made, won or lost. Each entry shows who won with what roll, everyone's rolls, and the boss. View it by run, as every roll, or as everything, filter by quality, and search it.
- **Loot History is now Guild Loot** (`/dw loot`): the rare and better items guildmates got in dungeons and raids, with how they got them (Need 88, looted, from the loot master), where, and from which boss, together with Gargul's raid awards. View it by run or by member and item, for raids, dungeons or both.
- No Gargul needed: Dawnwatch reads the game's own loot lines. Each member's Dawnwatch shares their own finds. When a guildmate without Dawnwatch gets something, someone who saw it shares it.
- Settings > Automatic > **Share my finds with the guild** turns sharing off. My Loot stays on your own computer either way.

## 0.36.0: a record of each member for promotions, and the guild's history
- Officers, **Promotions**: picking a member now shows their record: when they joined and who invited them, who they brought in and how many stayed, every rank change and which officer made it, what they did in the last 30 days (calls for backup they rode to, crafts made for others, event sign-ups, board posts, raid loot, levels), when they were last on, their alts, profile and notes. A rank change given to many members at once says so.
- New **Officers > Guild History** (`/dw guildhistory`): every join, invite, promotion, demotion and departure, newest first. Search it by name, filter by kind, and see who brings members in and how many stay. **Their Record** opens that member on Promotions.
- The game's guild log only keeps its latest events. Dawnwatch now keeps them for good.
- With KinFolk, its record is read straight away, earlier members included. **Import from KinFolk** now sits at the top right of Promotions and also shares who invited whom and the latest rank changes with officers who don't have KinFolk.
- "Two weeks in the guild" also counts from a join in the guild log.

## 0.35.0: click an enemy in the watch window to target them
- Click a name in the watch window (the small list of enemies near you) to target that player, as if you had clicked them in the world. In **Settings > Watch Window** (`/dw watchwindow`) a click can target **and attack** instead, or open the Watch page as before.
- Drag its bottom-right corner to resize it, and scroll it with the mouse wheel when more enemies are near than fit.
- New settings on the same page: text size, which columns show, order, background, shrink to the names listed, lock in place, and back to the first size and place.
- In a fight the game freezes the window's target buttons. Names already listed still work; anyone who shows up mid-fight is listed below and becomes clickable when the fight ends. Moving, resizing and closing the window also wait until then.
- The game only targets players near enough to be drawn. For anyone farther away, Dawnwatch says so in one line.

## 0.34.0: KinFolk history carries over
- Officers can import what KinFolk recorded: join dates, the hellos sent to new members, rank changes and KinFolk's path steps. One click on **Officers > Paths Setup** (`/dw kinfolk`), done once while KinFolk is still enabled. It is shared with the whole guild and stays after KinFolk is removed.
- "Two weeks in the guild" on **Paths & Promotions** now counts from the day someone actually joined.
- **News** shows today's guild anniversaries (1, 3 and 6 months, then every year) with a one-click congratulation (`/dw anniversaries`).

## 0.33.0: raid BiS in the Gear Guide, for your race and your side
- The **Gear Guide** opens on **Raid BiS**: the best gear from the known loot of The Barrow Deeps, Hyjal Summit and Onyxia's Lair, plus tier 1 from the raid tokens, with the next 5 under each pick. **Pre-raid** is one click away (`/dw guide raid`, `/dw guide pre`).
- Picks are made for **your race** (racials count) and show **only your side's items**.
- Shift-click links from the Gear Guide now always reach chat, even with no chat line open.
- Method.gg and Wowhead haven't published raid lists yet, so Raid BiS uses Dawnwatch's own score. Three Barrow Deeps bosses have no known loot yet.

## 0.32.0: Paths & Promotions, and Guild Info for officers
- New **Members > Paths & Promotions**: every guild rank, what it means and what the next one asks (time in the guild, having Dawnwatch, being helpful, raid ready, or level 60 with PvP as your main interest). See how far along you are, and **Notify an Officer** when you think you are ready.
- Officers get **Promotions** (requests, who is ready, Yes or Not Yet, Promote, Say No), **Paths Setup** and **Guild Info** (message of the day, guild information, pinned guild news). Promote and the message of the day go through the game's own buttons; Dawnwatch never changes a rank by itself.
- Riding to a call shows roughly how soon you could be there.

## 0.31.0: lighter, with a loot history from Gargul
- **Removed:** the raid tools (Raid Nights, Discord Sign-ups, Lineup, Teams, Loot, Loot Master, Loot Rules, Reserves, Points). Use **Gargul** for loot. Events keeps guild events; group runs are gone.
- New **Raids & Events > Loot History**: everything Gargul awards in a guild raid is written down and shared with the guild (who got what, in which raid, off spec, soft reserved or disenchanted). Look it up by raid, or by raider and item. At least one raider needs both Dawnwatch and Gargul.
- Much less memory. The download now has two folders, **Dawnwatch** and **Dawnwatch_Data**.

## 0.30.0: plan crafts nobody has learned yet
- **Crafting > Crafters > Show unlearned** lists every recipe of every profession, also the ones nobody in the guild knows, with their materials and **Add to Plan**. Search by recipe or material, or browse a profession by skill. A "~" before a skill means about that skill.
- The recipe list comes from AtlasLoot's list for WoW Forever, the materials from the game itself. Thanks, AtlasLoot.

## 0.29.1
- The **Attunements** page no longer lags when opening, scrolling or switching views.

## 0.29.0: Loot Master (removed again in 0.31.0)
- A loot master who handed out rare and epic loot on Group Loot. Gargul does this job since 0.31.0.

## 0.28.0: pages easier to find
- The sidebar comes in three groups: **You** (Home and your Character pages), **Guild** (Chat, Members, Board, Rally, Crafting, Bank, Raids & Events) and **Leading** (for officers; folded for members).
- A **Find a page** box at the top right (type, press Enter), or **Go To** for the full list. Every `/dw` command still works.
- New names: Muster is now **Calls**, Needs is **Help Wanted**, Makeup is **Classes & Roles**, History is **Loot History**.
