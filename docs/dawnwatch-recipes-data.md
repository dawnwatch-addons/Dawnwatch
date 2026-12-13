# Dawnwatch: every recipe of WoW Forever

Written by `tools\dawnwatch_recipes.py`; do not edit by hand. Read by the Crafters page's **Show unlearned** and
by the Plan (0.30.0): a recipe nobody in the guild has learned is shown, with its materials, and can be planned.

## Sources

- **AtlasLoot** v3.2.0-fix7, as installed in the client (GPL v2): its table for WoW Forever in `Data\Profession.lua`
  (`PROFESSION_DATA.FOREVER`) says which recipes the game has, their profession and the skill to learn them. Read
  as data and credited; nothing of its code is part of Dawnwatch.
- **The skill to learn a recipe**: WoW Forever's table says 1 for about 1,100 recipes, most of them taught by
  trainers, whose skill to learn is kept by the server and is in no table of the client. So: WoW Forever's own
  number where it is above 1; AtlasLoot's Classic table's where WoW Forever kept the recipe's yellow and grey
  levels (the same tuning); else the skill it turns yellow at, which the page marks `~` (a recipe is learned at
  or below it). WoW Forever retuned many old recipes, so Classic's number is not taken where the colours differ.
- **The game's own tables**, build 1.60.1.71139 as wago.tools serves them, with the rows WoW Forever's server sends
  on top (`tools\dawnwatch_hotfix.py`): names (`SpellName`, `ItemSparse`), materials (`SpellReagents`) and the
  item made (`SpellEffect`). Where they have a recipe, theirs is used; AtlasLoot's only where they have nothing.
- In the game, the game's own (and localized) names come first; the names here are what shows until the game has
  loaded an item, and what a search for an unlearned recipe or its materials reads.

## Counts

2493 recipes (1236 new in WoW Forever by AtlasLoot's mark), 0 of them with no materials; 2433 item names.

| Profession | Recipes |
|---|---|
| Alchemy (171) | 197 |
| Blacksmithing (164) | 506 |
| Cooking (185) | 133 |
| Enchanting (333) | 261 |
| Engineering (202) | 275 |
| First Aid (129) | 32 |
| Fishing (356) | 3 |
| Herbalism (182) | 3 |
| Leatherworking (165) | 592 |
| Mining (186) | 18 |
| Skinning (393) | 3 |
| Tailoring (197) | 470 |

## Where the sources differ, and what was left out

- **left out: Poisons**: 26. 2835, 2837, 3420, 3421, 5763, 6510, 8681, 8687, 8691, 8694, 11341, 11342 ...
- **materials: the game's, AtlasLoot says otherwise**: 9. Green Woolen Bag (3758), Red Woolen Bag (6688), Green Silk Pack (6693), Black Silk Pack (6695), Red Mageweave Bag (12079), SAF-T Tabs (1266893), SAF-T Copper Bomb (1266906), Skywall Souffle (1270633), Pincer Bites (1270635)
- **skill to learn: Classic's table, same colours**: 368. Handstitched Leather Boots (2149), Light Armor Kit (2152), Handstitched Leather Pants (2153), Elixir of Minor Strength (2329), Minor Mana Potion (2331), Brown Linen Vest (2385), Linen Cloak (2387), White Linen Shirt (2393), Charred Wolf Meat (2538), Spiced Wolf Meat (2539), Roasted Boar Meat (2540), Coyote Steak (2541) ...
- **skill to learn: WoW Forever's table**: 1412. Fine Leather Boots (2158), White Leather Jerkin (2163), Fine Leather Gloves (2164), Gray Leather Boots (2167), Dark Leather Tunic (2169), Minor Rejuvenation Potion (2332), Elixir of Lesser Agility (2333), Elixir of Minor Fortitude (2334), Swiftness Potion (2335), Red Linen Robe (2389), Gray Woolen Robe (2403), Goretusk Liver Pie (2542) ...
- **skill to learn: not said; the skill it turns yellow at, marked ~**: 713. Basic Campfire (818), Fine Leather Cloak (2159), Embossed Leather Vest (2160), Embossed Leather Boots (2161), Embossed Leather Cloak (2162), Medium Armor Kit (2165), Toughened Leather Armor (2166), Dark Leather Cloak (2168), Draught of Tongues (2365), Linen Boots (2386), Red Linen Shirt (2392), Blue Linen Shirt (2394) ...
- **Items with no name in the game's tables**: 271 (the game names them when it has loaded them). 2460, 10580, 10585, 10723, 12779, 22762, 22763, 22764, 210773, 210794, 210795, 211422, 211423, 211502, 211848, 213372, 213390, 215111, 215114, 215115 ...
