# Dawnwatch 0.29 and 0.30: loot that is actually handed out

Written 2026-12-04 after the guild's first loot test. Raids open on 9 December.

## What the test showed (4 December, 15:13 to 16:15)

- Dawnwatch logged 201 items, all of them won by the game's own Need roll. The group was on **Group Loot**,
  and Dawnwatch watched and wrote things down. It decided nothing and handed nothing over.
- No Dawnwatch error came from the test. The two Dawnwatch errors in the error catcher are older: a chat box one
  from 23 November and a guild message one from 1 December.
- Gargul is installed but has never given anything here: its award history and its sessions are empty.

## How Gargul does it

Gargul 8.1.4's license is "All Rights Reserved". It was read to learn how it works. None of its code, words or
layout go into Dawnwatch, and the README credits it as the inspiration only.

1. **Master loot through Group Loot ("Gargul Master Loot").** There is no real master looter. The leader asks the
   group to join, and everyone's Gargul says yes; it can also say yes by itself when the asker is in the same
   guild. After that:
   - When a roll window opens for a "covered" item, each raider's Gargul passes and hides the window.
   - The master looter's Gargul rolls Need, or Greed when Need is not allowed, and confirms the bind-on-pickup
     question.
   - So the master looter wins every covered item and hands it out by trade.
   - **Covered items:** at or above the group's loot threshold. Not covered: quest items, recipes, legendaries
     and a fixed list of items that cannot be traded.
   - **Safety:** a raider who cannot see the master looter (offline, or too far away) does not pass, because then
     everyone passing would leave the item on the corpse.
   - **What the master looter is warned about:**
     - who rolled when they should have passed (read from the game's loot lines);
     - whose pass never showed up;
     - who has gone silent;
     - full bags;
     - late joiners.
   - **Ending:** the session ends when the loot method changes or the master looter leaves. It survives a
     /reload.
2. **Filling the trade window.** After an award, Gargul opens a trade with the winner. When any trade window
   opens, it puts every item still owed to that person in, one item a frame, using the bag item while the trade
   window is open. It marks them received when the game says the trade is complete.
3. **Trade timers.** It reads "You may trade this item ... for the next 1 hour 20 min" from each bag item's
   tooltip. On this client the modern tooltip call errors, so Gargul falls back to a hidden tooltip of its own.
   It shows bars that turn yellow and then red over the two hours.
4. **Awards.**
   - Each award records the item, who got it, how, and whether it has been received.
   - The award is announced in raid chat or raid warning and shared with the group's Gargul.
   - The winner gets the game's own "You won" pop-up.
   - Awards can be undone or edited.
5. **Roll-offs.**
   - Announced in raid warning, with a countdown.
   - /roll 1-100 counts as main spec and /roll 1-99 as off spec.
   - Order: soft reserves first, then fewest +1s, then the highest roll. Ties are flagged.
   - Raiders get buttons that /roll for them.
6. **PackMule.** Rules that roll Need, Greed or Pass by themselves on chosen items or qualities (greens,
   materials).

## What this client allows

| What | Status | Where it comes from |
| --- | --- | --- |
| `RollOnLoot`, `ConfirmLootRoll`, `GiveMasterLoot`, `GetMasterLootCandidate`, `ClickTradeButton` exist | found | the API dump in `refs\forever-api-exports` |
| An addon may roll Pass or Need for the player without a click | lead | Gargul does it on this client; not yet seen with Dawnwatch |
| Which loot methods the server offers (is there a Master Looter?) | **unknown** | the game asks the server (`C_PartyInfo.GetAvailableLootMethods`); nothing in the client source or in Gargul says |
| Putting a bag item into an open trade (`C_Container.UseContainerItem`) | lead | not protected (API docs); Gargul does it |
| Opening a trade (`InitiateTrade`) | lead | not protected; the other player must be close by |
| Accepting the trade (`AcceptTrade`) | restricted | the loot master clicks Trade themselves |
| The trade time on an item's tooltip | lead | `C_TooltipInfo.GetBagItem` errors here (Gargul); a hidden tooltip works |
| Group chat lines from an addon without a click | likely refused | the client refused another addon's automatic chat line; Dawnwatch already speaks only from clicks |
| Roll and loot lines during a boss fight | secret | `CHAT_MSG_SYSTEM` is secret during a fight; rolls happen after the boss dies |

## The plan

### Two ways the item reaches the winner

1. **The loot master holds it (Group Loot).** This is the main way and works for every loot system Dawnwatch
   has (soft reserves, need and greed, council, DKP, EPGP). Items are handed out by trade.
2. **Master Looter.** Only if the server offers it. The game gives the item straight from the loot window, with
   no trades. Dawnwatch finds out and says so in `/dw diag`.

There is also an optional shortcut for soft-reserve nights: **"reservers roll, everyone else passes."** When a
reserved item drops, the reservers' Dawnwatch rolls Need and everyone else's passes. The game rolls among the
reservers and hands the item over itself, so nobody trades. Unreserved items go to the loot master as usual.

### A night, step by step (the main way)

1. **Start.** The leader or an assistant clicks "Be the Loot Master" on the Loot page. If the group is not on
   Group Loot, Dawnwatch offers to switch it (leader only, from that click).
2. **Raiders join.**
   - A raider's Dawnwatch joins by itself when the loot master is a guildmate who leads the group or is an
     officer. Otherwise the raider gets a one-click notice.
   - The Loot page lists everyone: joined, asked, no Dawnwatch, offline, or out of sight.
   - Raiders without Dawnwatch can still raid. They must Pass by hand, and the loot master sees who they are.
3. **The boss dies.** For each covered item:
   - every joined raider's Dawnwatch passes and hides the roll window;
   - the loot master's Dawnwatch rolls Need, or Greed, and answers the bind-on-pickup question.
   - If a raider cannot see the loot master, their Dawnwatch does not pass and tells the loot master why.
4. **The items queue.** As they land in the loot master's bags, they appear on the Loot page under "To decide".
   - One click, "Ask About All", asks every raider about the boss's whole drop in one notice: Need, Greed or Pass
     per item, plus bids or notes where the rules want them.
   - The same click puts the list in raid chat for raiders without Dawnwatch, who answer with /roll: 1-100 for
     main spec, 1-99 for off spec.
5. **Decide.** By the team's loot rules, as today. Give puts the item under "To hand over" with the winner's name,
   and writes the night's record and the points.
6. **Hand over.**
   - The winner gets the game's "You won" pop-up and a line saying who to trade.
   - Clicking Trade beside a name on the Loot page opens the trade, or the winner opens it.
   - Dawnwatch puts everything owed to that person into the window, up to six items, and the loot master clicks
     Trade.
   - When the game says the trade is complete, the items are marked delivered.
7. **Trade timers.** Every covered item in the loot master's bags shows how long it can still be traded.
   - Warnings come at 30 and at 10 minutes.
   - Give always picks the copy with the least time left.
8. **Nobody wants it.** A "Disenchant" button gives it to the set enchanter, and a "Bank" button gives it to the
   guild's Banker. Both go through the same trade step.
9. **End of the night.**
   - What is still owed is listed, and Copy Log has the night for Discord.
   - The loot master stops it, or it stops by itself when the group breaks up, the loot method changes, or the
     loot master loses lead or assist.
   - It survives a /reload.

### Watching for mistakes

- Someone rolls on a covered item: the loot master sees who and what in a warning. This is read from the game's
  own loot lines.
- Low bag space for the loot master: warnings at 5 slots free and at 0.
- Late joiners are asked to join, and leavers are noted.
- When three or more passes are missing, this is shown as one "could not check" warning, not a list of blame.

### Roll-offs (the "Roll-off" way on the Loot page)

- Main spec (1-100) and off spec (1-99) are read separately.
- Reservers go first, then fewest +1s, then the highest roll.
- Ties are found, and the tied players are asked to roll again.
- Raiders get Main, Off and Pass buttons in the notice.

### Chat

Lines go to group chat only from clicks: Ask About All posts the items, and Give posts the winner. Countdowns show
in the raiders' notices, not in chat. This is because the client refused another addon's automatic lines.

## Releases

- **0.29.0 (before 9 December): the hand-over.** Steps 1 to 7 and 9, the safety check before passing, the bag
  space warning, and `/dw diag` lines for the loot methods offered and each new step's first success.
- **0.30.0: the rest.**
  - the full set of warnings (rolls, missing passes, late joiners);
  - Disenchant and Bank;
  - roll-off brackets and ties;
  - Master Looter, if the server offers it;
  - "reservers roll, everyone else passes", if wanted.
- **Not planned unless asked:** gold auctions (GDKP), ThatsMyBis import, and PackMule-style rules for trash
  loot.

## What needs a first look in game

1. A joined raider's roll window closes by itself, and the game's loot line says they passed.
2. The loot master wins the item, including the bind-on-pickup question.
3. Trading the winner fills the window, and "Trade complete" marks the item delivered.
4. The trade time shows for an item in the loot master's bags.
5. `/dw diag`, line "Loot": the methods the server offers.

## The user's answers (2026-12-04)

1. Master Looter offered here: not known. Group Loot comes first; `/dw diag` lists the methods offered.
2. The loot master: the raid leader, or the loot master the game's own Master Looter names.
3. Blue and up: rare and epic (quality 3 and 4); legendaries and quest items stay everyone's own roll.
4. Both, chosen per team: the loot rule "Reserved items skip the loot master" (`srDirect`).

## What 0.29.0 built (2026-12-04)

Steps 1 to 9 of the night, the safety check before passing, the bag space warning, Ask in Turn, the trade time and
its warnings, "reserved items skip the loot master" per team, and the game's Master Looter (giving from the loot
window; unproven, and used only if the server offers it). Left for 0.30.0: Disenchant and Bank as answers,
roll-off brackets and ties beyond what the Loot page has, and warnings for missing passes during a roll.
