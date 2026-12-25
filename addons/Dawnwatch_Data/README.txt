Dawnwatch Data
==============

Part of Dawnwatch, the guild hub. This folder holds Dawnwatch's big tables:

  * Recipes.lua: every recipe of WoW Forever's professions, for the Crafters page's Show
    unlearned and the Plan.
  * GearGuide.lua: the Gear Guide's items, specs, picks and sets.
  * Levelling.lua: the items a character may wear on the way to 60, for My Gear.
  * Consumables.lua: every kind of consumable, its items ranked for each spec and race.

Dawnwatch loads this addon by itself, only when one of those pages needs it, so a player who
never opens them never holds these tables in memory. Install it beside the Dawnwatch folder and
leave it turned on in the AddOns list. It does nothing on its own.

Where the data comes from
-------------------------

  * Which recipes WoW Forever has, their profession and skill: AtlasLoot's list for WoW Forever
    (GPL v2), read as data, with thanks.
  * Names, materials, the item a recipe makes, item stats and sets: the game's own tables.
  * Where items come from: AtlasLoot's lists, read as data.
  * Pre-raid picks: Method.gg's and Wowhead's WoW Forever guides (their writers and dates are
    shown in the Gear Guide).
  * Consumables: what they give from the game's own tables, the order from Dawnwatch's own
    weights; which of them Method.gg's WoW Forever guides name is marked.

The files are written by tools in Dawnwatch's workspace; they are not edited by hand.

License: MIT, the same as Dawnwatch (see Dawnwatch's LICENSE).
