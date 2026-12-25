-- Dawnwatch: the Consumables page's data. Written by tools\dawnwatch_consumables.py: do not edit by hand, run the tool again.
-- Effects: the game's own tables (build 1.60.1.71427, with WoW Forever's hotfixes). Who makes an item: AtlasLoot's lists
-- (GPL v2), read as data. Marks: which items Method.gg's WoW Forever consumables pages name. Order: Dawnwatch's own weights.
local ADDON, ns = ...

DawnwatchData = DawnwatchData or {}
DawnwatchData.CONSUMABLES = {
	BUILD = "1.60.1.71427",
	MADE = "2026-12-24",
	GROUPS = { "Flask", "Elixirs", "Food and drink", "Weapon", "In the fight" },
	SLOTS = {
		{ key = "FLASK", group = "Flask", label = "Flask", about = "One flask at a time. It lasts 2 hours, through death, and works beside elixirs. The Natural flasks give only their Stamina outside Mount Hyjal, Hyjal Summit and the Barrow Deeps." },
		{ key = "STR", group = "Elixirs", label = "Strength", about = "One Strength elixir or juju at a time." },
		{ key = "AGI", group = "Elixirs", label = "Agility", about = "One Agility elixir at a time." },
		{ key = "INT", group = "Elixirs", label = "Intellect", about = "One Intellect elixir or juju at a time." },
		{ key = "SPI", group = "Elixirs", label = "Spirit", about = "One Spirit elixir at a time." },
		{ key = "SPELL", group = "Elixirs", label = "Spell damage", about = "Spell damage of every school." },
		{ key = "SCHOOL", group = "Elixirs", label = "School damage", about = "Damage of one school, beside the elixir for every school." },
		{ key = "HEAL", group = "Elixirs", label = "Healing", about = "Healing done." },
		{ key = "MP5", group = "Elixirs", label = "Mana regen", about = "Mana every 5 seconds." },
		{ key = "AP", group = "Elixirs", label = "Attack power", about = "Juju Might or a firewater: one of them at a time." },
		{ key = "HEALTH", group = "Elixirs", label = "Health", about = "Elixir of the Phalanx does the work of this slot and of Armor." },
		{ key = "ARMOR", group = "Elixirs", label = "Armor", about = "Elixir of the Phalanx does the work of this slot and of Health." },
		{ key = "HP5", group = "Elixirs", label = "Health regen", about = "Health every 5 seconds." },
		{ key = "BLASTED", group = "Elixirs", label = "Blasted Lands", about = "One of the Blasted Lands potions at a time, beside the elixirs. Bound to you when picked up." },
		{ key = "FOOD", group = "Food and drink", label = "Food", about = "One Well Fed at a time: eat for 10 seconds." },
		{ key = "DRINK", group = "Food and drink", label = "Alcohol", about = "Beside your food. It makes your character drunk." },
		{ key = "CHILI", group = "Food and drink", label = "Extra effect", about = "A chance on hit, beside your food: eat Dragonbreath Chili after it, or it is lost." },
		{ key = "WEAPON", group = "Weapon", label = "Weapon", about = "One oil, stone or poison on each weapon." },
		{ key = "SCROLL", group = "Weapon", label = "Scroll", about = "May not add to a class's buff of the same stat." },
		{ key = "COMBAT", group = "In the fight", label = "Combat potion", about = "All potions share a 2 minute cooldown." },
		{ key = "HEALTHPOT", group = "In the fight", label = "Healing potion", about = "Shares the potions' cooldown." },
		{ key = "MANAPOT", group = "In the fight", label = "Mana potion", about = "Shares the potions' cooldown." },
		{ key = "RUNE", group = "In the fight", label = "Rune or stone", about = "A cooldown of its own, beside the potions; runes, healthstones and teas share it." },
		{ key = "GUARD", group = "In the fight", label = "Protection", about = "For the fight that asks for it. Shares the potions' cooldown." },
		{ key = "BOMB", group = "In the fight", label = "Explosive", about = "Explosives share a cooldown of their own." },
	},
	-- { what it gives, where it comes from, 1 : not confirmed to be in the game }
	ITEMS = {
		[3387] = { "no physical attack can hit you for 6 seconds", "Alchemy" }, -- Limited Invulnerability Potion
		[3824] = { "15% chance of a Shadow Bolt on hit", "Alchemy" }, -- Shadow Oil
		[3825] = { "+120 health", "Alchemy" }, -- Elixir of Lesser Fortitude
		[3826] = { "+12 health every 5 sec", "Alchemy; Razorfen Downs: Henry Stern" }, -- Troll's Blood Elixir
		[3829] = { "10% chance of a Frostbolt on hit", "Alchemy" }, -- Frost Oil
		[3928] = { "1000 health", "Alchemy or First Aid" }, -- Superior Healing Potion
		[4623] = { "+1000 armor", "Alchemy" }, -- Lesser Stoneshield Potion
		[5634] = { "no stun or root can land for 30 seconds", "Alchemy" }, -- Free Action Potion
		[6149] = { "800 mana", "Alchemy" }, -- Greater Mana Potion
		[6373] = { "+10 Fire damage", "Alchemy" }, -- Elixir of Fire Power
		[7676] = { "100 energy", "Cooking" }, -- Thistle Tea
		[8008] = { "1100 mana, at no cost", "Conjured by you" }, -- Mana Ruby
		[8410] = { "+25 Strength", "Quests in the Blasted Lands (as in Classic)" }, -- R.O.I.D.S.
		[8411] = { "+25 Stamina", "Quests in the Blasted Lands (as in Classic)" }, -- Lung Juice Cocktail
		[8412] = { "+25 Agility", "Quests in the Blasted Lands (as in Classic)" }, -- Ground Scorpok Assay
		[8423] = { "+25 Intellect", "Quests in the Blasted Lands (as in Classic)" }, -- Cerebral Cortex Compound
		[8424] = { "+25 Spirit", "Quests in the Blasted Lands (as in Classic)" }, -- Gizzard Gum
		[8927] = { "the rank below", "Rogue poisons" }, -- Instant Poison V
		[8928] = { "a chance of Nature damage on hit", "Rogue poisons" }, -- Instant Poison VI
		[8949] = { "+15 Agility", "Alchemy" }, -- Elixir of Agility
		[8951] = { "+250 armor", "Alchemy" }, -- Elixir of Defense
		[8985] = { "the rank below", "Rogue poisons" }, -- Deadly Poison IV
		[9036] = { "+50 to every resistance", "Alchemy" }, -- Magic Resistance Potion
		[9088] = { "a disease on those who strike you: they take more damage", "Alchemy" }, -- Gift of Arthas
		[9155] = { "+20 spell damage", "Alchemy" }, -- Arcane Elixir
		[9179] = { "+25 Intellect", "Alchemy" }, -- Elixir of Greater Intellect
		[9187] = { "+25 Agility", "Alchemy" }, -- Elixir of Greater Agility
		[9206] = { "+25 Strength", "Alchemy" }, -- Elixir of Greater Strength
		[9264] = { "+40 Shadow damage", "Alchemy" }, -- Elixir of Shadow Power
		[9421] = { "1800 health", "Any warlock" }, -- Major Healthstone
		[10305] = { "+240 armor", "Drops across the world (as in Classic)" }, -- Scroll of Protection IV
		[10306] = { "+15 Spirit", "Drops across the world (as in Classic)" }, -- Scroll of Spirit IV
		[10307] = { "+16 Stamina", "Drops across the world (as in Classic)" }, -- Scroll of Stamina IV
		[10308] = { "+16 Intellect", "Drops across the world (as in Classic)" }, -- Scroll of Intellect IV
		[10309] = { "+17 Agility", "Drops across the world (as in Classic)" }, -- Scroll of Agility IV
		[10310] = { "+17 Strength", "Drops across the world (as in Classic)" }, -- Scroll of Strength IV
		[10646] = { "600 fire damage around you, 500 to you; needs Engineering", "Engineering" }, -- Goblin Sapper Charge
		[10918] = { "less healing on the target", "Rogue poisons" }, -- Wound Poison
		[11951] = { "1000 health", "Felwood (as in Classic)" }, -- Whipper Root Tuber
		[11952] = { "531 health and 425 mana", "Felwood (as in Classic)" }, -- Night Dragon's Breath
		[12217] = { "a chance to breathe fire on what you strike", "Cooking" }, -- Dragonbreath Chili
		[12404] = { "+8 weapon damage, swords, axes, daggers and other edged weapons", "Blacksmithing" }, -- Dense Sharpening Stone
		[12451] = { "+30 Strength", "Winterspring, for E'ko (as in Classic)" }, -- Juju Power
		[12458] = { "+30 Intellect", "Winterspring, for E'ko (as in Classic)" }, -- Juju Guile
		[12460] = { "+40 attack power", "Winterspring, for E'ko (as in Classic)" }, -- Juju Might
		[12643] = { "+8 weapon damage, maces, staves and other blunt weapons", "Blacksmithing" }, -- Dense Weightstone
		[12662] = { "1200 mana for 800 health", "Demons (as in Classic)" }, -- Demonic Rune
		[12820] = { "+35 attack power", "Winterfall furbolgs, Winterspring (as in Classic)" }, -- Winterfall Firewater
		[13442] = { "+60 Strength, 60 rage too", "Alchemy" }, -- Mighty Rage Potion
		[13443] = { "1200 mana", "Alchemy" }, -- Superior Mana Potion
		[13444] = { "1800 mana", "Alchemy" }, -- Major Mana Potion
		[13445] = { "+450 armor", "Alchemy" }, -- Elixir of Greater Defense
		[13446] = { "1750 health", "Alchemy or First Aid" }, -- Major Healing Potion
		[13447] = { "+18 Intellect, +18 Spirit", "Alchemy" }, -- Elixir of the Sages
		[13452] = { "+25 Agility, +2% crit", "Alchemy" }, -- Elixir of the Mongoose
		[13453] = { "+18 Strength, +18 Stamina", "Alchemy" }, -- Elixir of Brute Force
		[13454] = { "+35 spell damage", "Alchemy" }, -- Greater Arcane Elixir
		[13455] = { "+2000 armor", "Alchemy" }, -- Greater Stoneshield Potion
		[13456] = { "absorbs 2600 frost damage", "Alchemy" }, -- Greater Frost Protection Potion
		[13457] = { "absorbs 2600 fire damage", "Alchemy" }, -- Greater Fire Protection Potion
		[13458] = { "absorbs 2600 nature damage", "Alchemy" }, -- Greater Nature Protection Potion
		[13459] = { "absorbs 2600 shadow damage", "Alchemy" }, -- Greater Shadow Protection Potion
		[13461] = { "absorbs 2600 arcane damage", "Alchemy" }, -- Greater Arcane Protection Potion
		[13510] = { "+1200 health", "Alchemy" }, -- Flask of the Titans
		[13511] = { "+2000 mana", "Alchemy" }, -- Flask of Distilled Wisdom
		[13512] = { "+150 spell damage", "Alchemy" }, -- Flask of Supreme Power
		[13513] = { "+25 to every resistance", "Alchemy" }, -- Flask of Chromatic Resistance
		[13927] = { "+30 attack power", "Cooking" }, -- Cooked Glossy Mightfish
		[13928] = { "+1% crit", "Cooking" }, -- Grilled Squid
		[13929] = { "+1% crit", "Cooking" }, -- Hot Smoked Bass
		[13931] = { "+22 spell damage", "Cooking" }, -- Nightfin Soup
		[13932] = { "+40 attack power", "Cooking" }, -- Poached Sunscale Salmon
		[13933] = { "+28 spell damage", "Cooking" }, -- Lobster Stew
		[13934] = { "+40 attack power", "Cooking" }, -- Mightfish Steak
		[13935] = { "+28 spell damage", "Cooking" }, -- Baked Salmon
		[15993] = { "400 fire damage and a 3 second stun; needs Engineering", "Engineering" }, -- Thorium Grenade
		[16766] = { "+15 Stamina", "Cooking" }, -- Undermine Clam Chowder
		[17222] = { "+15 Stamina", "Cooking" }, -- Spider Sausage
		[17708] = { "+15 Frost damage", "Alchemy" }, -- Elixir of Frost Power
		[18045] = { "+15 Agility", "Cooking" }, -- Tender Wolf Steak
		[18253] = { "2000 health and 1600 mana", "Alchemy (as in Classic)" }, -- Major Rejuvenation Potion
		[18262] = { "+2% crit, melee weapons", "Blacksmithing" }, -- Elemental Sharpening Stone
		[18269] = { "+10 Stamina", "Dire Maul North: Stomper Kreeg" }, -- Gordok Green Grog
		[18284] = { "-5 Intellect, +25 Spirit", "Dire Maul North: Stomper Kreeg" }, -- Kreeg's Stout Beatdown
		[18641] = { "400 fire damage; needs Engineering", "Engineering" }, -- Dense Dynamite
		[20004] = { "+20 health every 5 sec", "Alchemy" }, -- Major Troll's Blood Elixir
		[20007] = { "+12 mana every 5 sec", "Alchemy" }, -- Mageblood Elixir
		[20008] = { "breaks stuns and roots, and stops them for 5 seconds", "Alchemy" }, -- Living Action Potion
		[20452] = { "+20 Strength", "Cooking" }, -- Smoked Desert Dumplings
		[20520] = { "1200 mana for 800 health", "Scholomance: Trash" }, -- Dark Rune
		[20747] = { "+20 healing, +10 mana every 5 sec", "Enchanting" }, -- Lesser Mana Oil
		[20748] = { "+30 healing, +15 mana every 5 sec", "Enchanting" }, -- Brilliant Mana Oil
		[20749] = { "+36 spell damage, +36 healing, +1% spell crit", "Enchanting" }, -- Brilliant Wizard Oil
		[20750] = { "+24 spell damage, +24 healing", "Enchanting" }, -- Wizard Oil
		[20844] = { "poison that stacks on the target", "Rogue poisons" }, -- Deadly Poison V
		[21114] = { "+10 Stamina", "Vendors at holidays (as in Classic)" }, -- Rumsey Rum Dark
		[21151] = { "+15 Stamina", "Fishing (as in Classic)" }, -- Rumsey Rum Black Label
		[21546] = { "+40 Holy damage", "Alchemy" }, -- Elixir of Holy Power
		[238637] = { "+25 Strength, +10 Stamina", "Cooking", 1 }, -- Prowler Steak
		[238638] = { "+25 Agility, +10 Stamina", "Cooking", 1 }, -- Filet o' Flank
		[238639] = { "+10 Stamina, +25 spell damage, +55 healing", "Cooking", 1 }, -- Sunrise Omelette
		[241650] = { "3500 health, then 75% of it lost again over time", "Alchemy" }, -- Major Discolored Healing Potion
		[246948] = { "+35 attack power", "Alchemy" }, -- Distilled Firewater
		[249869] = { "+33 healing", "Cooking" }, -- Sunny Tea
		[249870] = { "+44 healing", "Cooking" }, -- Sage's Tea
		[249876] = { "+20 Spirit", "Cooking" }, -- Wicked Smoothie
		[250066] = { "+20 Intellect", "Cooking" }, -- Soaring Pamplona
		[250067] = { "+20 Intellect", "Cooking" }, -- Bat Hachee
		[250068] = { "+20 Stamina", "Cooking" }, -- Savory Turtle Stew
		[250069] = { "+20 Agility", "Cooking" }, -- Flank au Poivre
		[250070] = { "+20 Strength", "Cooking" }, -- Bear Bruscitti
		[250071] = { "+20 Strength", "Cooking" }, -- Steaming Stag Steak
		[250072] = { "+20 Agility", "Cooking" }, -- Swiftstrike Steak
		[250075] = { "+20 Intellect", "Cooking" }, -- Prehistoric Pulled Raptor
		[250081] = { "+20 Stamina", "Cooking" }, -- Clam Linguine
		[250328] = { "+25 Agility, +25 Intellect", "Alchemy" }, -- Elixir of Cunning
		[250329] = { "+400 health, +500 armor", "Alchemy" }, -- Elixir of the Phalanx
		[250331] = { "+20 healing", "Alchemy" }, -- Lesser Cleric's Elixir
		[250332] = { "+30 healing", "Alchemy" }, -- Cleric's Elixir
		[250333] = { "+40 healing", "Alchemy" }, -- Greater Cleric's Elixir
		[250334] = { "+200 health", "Alchemy" }, -- Elixir of Fortitude
		[250335] = { "+400 health", "Alchemy" }, -- Elixir of Greater Fortitude
		[250336] = { "+10 mana every 5 sec, +9 health every 5 sec", "Alchemy" }, -- Elixir of Wicked Regeneration
		[250337] = { "+25 Intellect, +2% crit", "Alchemy" }, -- Elixir of the Owl
		[250338] = { "+25 Spirit, +2% crit", "Alchemy" }, -- Elixir of Sages
		[250340] = { "+6 mana every 5 sec", "Alchemy" }, -- Lesser Mageblood Elixir
		[250341] = { "+20 mana every 5 sec", "Alchemy" }, -- Greater Mageblood Elixir
		[250343] = { "+40 Nature damage", "Alchemy" }, -- Elixir of Nature Power
		[250346] = { "+10 Spirit", "Alchemy" }, -- Elixir of Spirit
		[250347] = { "+18 Spirit", "Alchemy" }, -- Elixir of Greater Spirit
		[250348] = { "+25 Spirit, +2% crit", "Alchemy" }, -- Elixir of the Whale
		[250349] = { "+10 Strength", "Alchemy" }, -- Elixir of Strength
		[250350] = { "+18 Strength, +18 Agility", "Alchemy" }, -- Elixir of Ferocity
		[250351] = { "+25 Strength, +2% crit", "Alchemy" }, -- Elixir of the Grizzly
		[250354] = { "+10 Intellect", "Alchemy" }, -- Elixir of Intellect
		[250936] = { "+33 spell damage", "Alchemy" }, -- Superior Spellblasting Potion
		[250937] = { "+47 spell damage", "Alchemy" }, -- Major Spellblasting Potion
		[250942] = { "+56 attack power", "Alchemy" }, -- Superior Frenzy Potion
		[250943] = { "+80 attack power", "Alchemy" }, -- Major Frenzy Potion
		[250948] = { "+62 healing", "Alchemy" }, -- Superior Mender's Potion
		[250949] = { "+88 healing", "Alchemy" }, -- Major Mender's Potion
		[260814] = { "400 fire damage; anyone can throw it", "Engineering" }, -- SAF-T Clever Dynamite
		[260817] = { "450 fire damage and a 3 second stun; anyone can throw it", "Engineering" }, -- EZ-Thro Dark Bomb
		[274273] = { "+30 Stamina, +2% hit, hit only in Hyjal, Barrow Deeps", "Alchemy" }, -- Flask of Natural Accuracy
		[274274] = { "+30 Stamina, +2% crit, crit only in Hyjal, Barrow Deeps", "Alchemy" }, -- Flask of Natural Aggression
		[274275] = { "+30 Stamina, +2% expertise, expertise only in Hyjal, Barrow Deeps", "Alchemy" }, -- Flask of Natural Precision
		[274276] = { "+30 Stamina, +2% haste, haste only in Hyjal, Barrow Deeps", "Alchemy" }, -- Flask of Natural Swiftness
		[277493] = { "+12 Intellect, a cat familiar", "Where from is not known yet" }, -- Scroll of Cat Familiar
		[277500] = { "+20 Fire damage", "Where from is not known yet" }, -- Scroll of Imbue Greater Flame
		[277501] = { "+20 Frost damage", "Where from is not known yet" }, -- Scroll of Imbue Greater Frost
		[277502] = { "+1% spell crit", "Where from is not known yet" }, -- Scroll of Imbue Precision
	},
	-- slots : "item:score,item", best first ; races : the slots whose list is another one for that race
	SPECS = {
		["arms-warrior"] = {
			crit = "AGI", method = "14th Dec, 2026",
			picks = { [3826] = true, [5634] = true, [8410] = true, [9036] = true, [9421] = true, [10646] = true, [12451] = true, [13442] = true, [13452] = true, [18262] = true, [18641] = true, [21151] = true, [241650] = true, [250070] = true, [250071] = true, [250329] = true, [274274] = true },
			named = { [8412] = true, [9187] = true, [9206] = true, [11951] = true, [12404] = true, [12643] = true, [13445] = true, [13446] = true, [13510] = true, [13928] = true, [18269] = true, [250335] = true, [260814] = true },
			slots = {
				FLASK = "274274:100,274275:89,274276:74,274273:51,13510:23",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:44,9187:44,250350:32,8949:27",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8410:100,8412:80,8411:5",
				FOOD = "250070:100,250071:100,20452:100,13934:100,13932:100,250072:80,250069:80,13927:75,13928:63,13929:63,18045:60,250068:5,250081:5,16766:4,17222:4,238637,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "18262:100,12643:64,12404:64,3829,3824",
				SCROLL = "10310:100,10309:80,10307:5",
				COMBAT = "13442:100,250943:67,250942:47",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[3] = { FLASK = "274274:100,274275:89,274276:74,274273:45,13510:23" },
				[6] = { FLASK = "274274:100,274275:89,274276:74,274273:51,13510:24" },
			},
		},
		["fury-warrior"] = {
			crit = "AGI", method = "14th Dec, 2026",
			picks = { [3826] = true, [5634] = true, [8410] = true, [9036] = true, [9421] = true, [10646] = true, [12451] = true, [13442] = true, [13452] = true, [18262] = true, [18641] = true, [21151] = true, [241650] = true, [250070] = true, [250071] = true, [250329] = true, [274274] = true },
			named = { [8412] = true, [9187] = true, [9206] = true, [11951] = true, [12404] = true, [12643] = true, [13445] = true, [13446] = true, [13510] = true, [13928] = true, [18269] = true, [250335] = true, [260814] = true },
			slots = {
				FLASK = "274274:100,274273:96,274275:89,274276:74,13510:23",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:44,9187:44,250350:32,8949:27",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8410:100,8412:80,8411:5",
				FOOD = "250070:100,250071:100,20452:100,13934:100,13932:100,250072:80,250069:80,13927:75,13928:63,13929:63,18045:60,250068:5,250081:5,16766:4,17222:4,238637,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "18262:100,12643:64,12404:64,3829,3824",
				SCROLL = "10310:100,10309:80,10307:5",
				COMBAT = "13442:100,250943:67,250942:47",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[6] = { FLASK = "274274:100,274273:96,274275:89,274276:74,13510:24" },
			},
		},
		["protection-warrior"] = {
			crit = "AGI", method = "14th Dec, 2026",
			picks = { [3826] = true, [5634] = true, [8411] = true, [9036] = true, [9421] = true, [10646] = true, [12451] = true, [13442] = true, [13452] = true, [13455] = true, [13510] = true, [18262] = true, [18641] = true, [21151] = true, [241650] = true, [250068] = true, [250081] = true, [250329] = true },
			named = { [4623] = true, [8410] = true, [8412] = true, [9187] = true, [9206] = true, [11951] = true, [12404] = true, [12643] = true, [13445] = true, [13446] = true, [16766] = true, [17222] = true, [18269] = true, [21114] = true, [250070] = true, [250335] = true, [260814] = true, [274273] = true, [274275] = true },
			slots = {
				FLASK = "13510:100,274275:42,274273:32,274274:30,274276:25,13513:4",
				STR = "12451:100,250351:83,9206:83,13453:60,250350:60,250349:33",
				AGI = "13452:100,250328:68,9187:68,250350:49,8949:41",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				ARMOR = "250329:100,13445:90,8951:50",
				HP5 = "20004:100,3826:60,250336:45",
				BLASTED = "8411:100,8412:50,8410:40",
				FOOD = "250068:100,250081:100,16766:75,17222:75,250072:50,250069:50,250070:40,250071:40,20452:40,18045:38,13934:30,13932:30,13927:23,13928:15,13929:15,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217,9088",
				WEAPON = "18262:100,12643:67,12404:67,3829,3824",
				SCROLL = "10305:100,10307:95,10309:51,10310:40",
				COMBAT = "13455:100,4623:50,13442:17,250943:9,250942:6",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[3] = { FLASK = "13510:100,274275:42,274273:31,274274:30,274276:25,13513:4" },
				[6] = { FLASK = "13510:100,274275:41,274273:31,274274:30,274276:25,13513:4", BLASTED = "8411:100,8412:48,8410:38", FOOD = "250068:100,250081:100,16766:75,17222:75,250072:48,250069:48,250070:38,250071:38,20452:38,18045:36,13934:29,13932:29,13927:21,13928:14,13929:14,238638", SCROLL = "10307:100,10305:100,10309:51,10310:40" },
			},
		},
		["holy-paladin"] = {
			crit = "SPI", method = "30th Nov, 2026",
			picks = { [13444] = true, [13511] = true, [20749] = true, [238639] = true, [249870] = true, [250333] = true, [250949] = true },
			named = {  },
			slots = {
				FLASK = "13511:100,274274:32,274276:14,13510:6,274273:2,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:11,250347:11,250346:6",
				HEAL = "250333:100,250332:75,250331:50",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:29,8411:7",
				FOOD = "249870:100,249869:75,250066:32,250067:32,250075:32,13928:32,13929:32,249876:9,250068:2,250081:2,16766:2,17222:2,238639",
				DRINK = "18284:100,21151:50,18269:33,21114:33",
				WEAPON = "20748:100,20749:98,20747:67,20750:47",
				SCROLL = "10308:100,10306:27,10307:7",
				COMBAT = "250949:100,250948:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:12,250347:12,250346:7", BLASTED = "8423:100,8424:31,8411:7", FOOD = "249870:100,249869:75,250066:32,250067:32,250075:32,13928:32,13929:32,249876:10,250068:2,250081:2,16766:2,17222:2,238639", DRINK = "18284:100,21151:37,18269:25,21114:25", SCROLL = "10308:100,10306:29,10307:7" },
			},
		},
		["protection-paladin"] = {
			crit = "AGI", method = "19th Dec, 2026",
			picks = {  },
			named = { [3824] = true, [3829] = true, [5634] = true, [9088] = true, [9206] = true, [9421] = true, [10646] = true, [12217] = true, [12460] = true, [12662] = true, [12820] = true, [13444] = true, [13446] = true, [13452] = true, [13454] = true, [13455] = true, [13510] = true, [13512] = true, [13935] = true, [20520] = true, [20750] = true, [21151] = true, [21546] = true, [250068] = true, [250329] = true, [250337] = true, [250341] = true, [250937] = true, [274275] = true },
			slots = {
				FLASK = "13510:100,13512:44,274275:40,274273:33,274274:30,274276:25,13511:8,13513:4",
				STR = "12451:100,250351:83,9206:83,13453:60,250350:60,250349:33",
				AGI = "13452:100,250328:63,9187:63,250350:45,8949:38",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				SPELL = "13454:100,9155:57",
				SCHOOL = "21546:100",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				ARMOR = "250329:100,13445:90,8951:50",
				HP5 = "20004:100,3826:60,250336:45",
				BLASTED = "8411:100,8412:40,8410:30,8423:10",
				FOOD = "250068:100,250081:100,16766:75,17222:75,13935:49,13933:49,250072:40,250069:40,13931:38,250070:30,250071:30,20452:30,18045:30,13928:15,13929:15,250066:10,250067:10,250075:10",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217,9088",
				WEAPON = "20749:100,20750:63,18262:45,12643:30,12404:30,3829,3824",
				SCROLL = "10305:100,10307:95,10309:40,10310:30,10308:10",
				COMBAT = "13455:100,4623:50,250937:12,250936:8",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "9421,11951,20520,12662",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[3] = { FLASK = "13510:100,13512:44,274275:40,274273:32,274274:30,274276:25,13511:8,13513:4" },
			},
		},
		["retribution-paladin"] = {
			crit = "AGI", method = "9th Nov, 2026",
			picks = {  },
			named = { [5634] = true, [9421] = true, [12217] = true, [12460] = true, [12662] = true, [12820] = true, [13444] = true, [13452] = true, [13454] = true, [13512] = true, [13935] = true, [20520] = true, [20749] = true, [21546] = true, [250337] = true, [250338] = true, [250341] = true, [250351] = true, [250937] = true, [250943] = true, [274275] = true },
			slots = {
				FLASK = "13512:100,274275:45,274274:41,274276:30,274273:26,13510:11,13511:10",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:43,9187:43,250350:31,8949:26",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				SPELL = "13454:100,9155:57",
				SCHOOL = "21546:100",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8410:100,8412:60,8423:15,8411:5",
				FOOD = "250070:100,250071:100,20452:100,13934:100,13932:100,13927:75,250072:60,250069:60,13928:50,13929:50,13935:49,13933:49,18045:45,13931:38,250066:15,250067:15,250075:15,250068:5,250081:5,16766:4,17222:4,238637",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "18262:100,12643:80,12404:80,20749:76,20750:42,3829,3824",
				SCROLL = "10310:100,10309:60,10308:14,10307:5",
				COMBAT = "250943:100,250942:70,250937:41,250936:29",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[3] = { FLASK = "13512:100,274275:45,274274:41,274276:30,274273:23,13510:11,13511:10" },
			},
		},
		["beast-mastery-hunter"] = {
			crit = "AGI", method = "29th Nov, 2026",
			picks = { [13932] = true, [250328] = true, [250943] = true, [274274] = true },
			named = { [13452] = true, [13934] = true, [274273] = true },
			slots = {
				FLASK = "274274:100,274276:66,274273:57,13510:26,13511:21,274275:6",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:53,9187:53,250350:38,8949:32",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				AP = "12460:100,246948:20,12820:20",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8423:70,8410:25,8411:5",
				FOOD = "13932:100,13934:100,250072:77,250069:77,13927:75,18045:58,250066:54,250067:54,250075:54,13928:42,13929:42,250070:19,250071:19,20452:19,250068:4,250081:4,16766:3,17222:3",
				DRINK = "21151:100,18269:67,21114:67",
				SCROLL = "10309:100,10308:66,10310:25,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[3] = { FLASK = "274274:100,274276:66,274273:51,13510:26,13511:21,274275:6" },
				[6] = { FLASK = "274274:100,274276:66,274273:58,13510:27,13511:21,274275:7" },
			},
		},
		["marksmanship-hunter"] = {
			crit = "AGI", method = "29th Nov, 2026",
			picks = { [13932] = true, [250328] = true, [250943] = true, [274274] = true },
			named = { [13452] = true, [13934] = true, [274273] = true },
			slots = {
				FLASK = "274274:100,274276:61,274273:53,13510:24,13511:20,274275:6",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:51,9187:51,250350:37,8949:31",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				AP = "12460:100,246948:20,12820:20",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8423:70,8410:25,8411:5",
				FOOD = "13932:100,13934:100,250072:77,250069:77,13927:75,18045:58,250066:54,250067:54,250075:54,13928:46,13929:46,250070:19,250071:19,20452:19,250068:4,250081:4,16766:3,17222:3",
				DRINK = "21151:100,18269:67,21114:67",
				SCROLL = "10309:100,10308:66,10310:25,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[3] = { FLASK = "274274:100,274276:61,274273:47,13510:24,13511:20,274275:6" },
				[6] = { FLASK = "274274:100,274276:61,274273:53,13510:25,13511:20,274275:6" },
			},
		},
		["survival-hunter"] = {
			crit = "AGI", method = "29th Nov, 2026",
			picks = { [13932] = true, [250328] = true, [250943] = true, [274274] = true },
			named = { [13452] = true, [13934] = true, [274275] = true },
			slots = {
				FLASK = "274274:100,274276:66,274273:57,274275:57,13510:26,13511:21",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:53,9187:53,250350:38,8949:32",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				AP = "12460:100,246948:38,12820:38",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8423:60,8410:40,8411:5",
				FOOD = "13932:100,13934:100,13927:75,250072:71,250069:71,18045:54,250066:43,250067:43,250075:43,13928:39,13929:39,250070:29,250071:29,20452:29,250068:4,250081:4,16766:3,17222:3",
				DRINK = "21151:100,18269:67,21114:67",
				WEAPON = "18262:100,12643:55,12404:55,3829,3824",
				SCROLL = "10309:100,10308:56,10310:40,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[3] = { FLASK = "274274:100,274276:66,274275:57,274273:51,13510:26,13511:21" },
				[6] = { FLASK = "274274:100,274276:66,274273:58,274275:58,13510:27,13511:21" },
			},
		},
		["assassination-rogue"] = {
			crit = "AGI", method = "10th Dec, 2026",
			picks = { [7676] = true, [8928] = true, [13452] = true, [13928] = true, [20844] = true, [250943] = true, [274273] = true },
			named = { [13446] = true, [18262] = true },
			slots = {
				FLASK = "274273:100,274274:93,274275:85,274276:71,13510:22",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:51,9187:51,250350:37,8949:31",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8410:50,8411:5",
				FOOD = "250072:100,250069:100,13934:100,13932:100,18045:75,13927:75,13928:60,13929:60,250070:50,250071:50,20452:50,250068:5,250081:5,16766:4,17222:4,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "8928,20844,10918,8927,8985",
				SCROLL = "10309:100,10310:50,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "7676,9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
			},
		},
		["combat-rogue"] = {
			crit = "AGI", method = "10th Dec, 2026",
			picks = { [7676] = true, [8928] = true, [13452] = true, [13928] = true, [20844] = true, [250943] = true, [274273] = true },
			named = { [13446] = true, [18262] = true },
			slots = {
				FLASK = "274273:100,274275:93,274274:85,274276:78,13510:22",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:53,9187:53,250350:38,8949:32",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8410:50,8411:5",
				FOOD = "250072:100,250069:100,13934:100,13932:100,18045:75,13927:75,13928:55,13929:55,250070:50,250071:50,20452:50,250068:5,250081:5,16766:4,17222:4,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "8928,20844,10918,8927,8985",
				SCROLL = "10309:100,10310:50,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "7676,9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
			},
		},
		["subtlety-rogue"] = {
			crit = "AGI", method = "10th Dec, 2026",
			picks = { [7676] = true, [8928] = true, [13452] = true, [13928] = true, [20844] = true, [250943] = true, [274273] = true },
			named = { [13446] = true, [18262] = true },
			slots = {
				FLASK = "274273:100,274274:93,274275:85,274276:71,13510:22",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:51,9187:51,250350:37,8949:31",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8410:50,8411:5",
				FOOD = "250072:100,250069:100,13934:100,13932:100,18045:75,13927:75,13928:60,13929:60,250070:50,250071:50,20452:50,250068:5,250081:5,16766:4,17222:4,238638",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "8928,20844,10918,8927,8985",
				SCROLL = "10309:100,10310:50,10307:5",
				COMBAT = "250943:100,250942:70",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "7676,9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
			},
		},
		["holy-priest"] = {
			crit = "SPI", method = "16th Dec, 2026",
			picks = {  },
			named = { [9036] = true, [12662] = true, [13444] = true, [13457] = true, [13458] = true, [13459] = true, [13511] = true, [13513] = true, [13931] = true, [18269] = true, [18284] = true, [20520] = true, [20748] = true, [249870] = true, [249876] = true, [250066] = true, [250067] = true, [250333] = true, [250338] = true, [250341] = true, [274276] = true },
			slots = {
				FLASK = "13511:100,274274:24,274276:19,13510:15,274273:4,274275:4",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:42,250347:42,250346:23",
				HEAL = "250333:100,250332:75,250331:50",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8424:100,8423:67,8411:11",
				FOOD = "249870:100,249869:75,249876:41,250066:27,250067:27,250075:27,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639",
				DRINK = "18284:100,21151:8,18269:5,21114:5",
				WEAPON = "20748:100,20749:89,20747:67,20750:48",
				SCROLL = "10306:100,10308:71,10307:12",
				COMBAT = "250949:100,250948:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:44,250347:44,250346:24", BLASTED = "8424:100,8423:61,8411:10", FOOD = "249870:100,249869:75,249876:45,250066:27,250067:27,250075:27,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639", DRINK = "18284:100,21151:7,18269:5,21114:5", SCROLL = "10306:100,10308:65,10307:11" },
				[7] = { FLASK = "13511:100,274274:23,274276:18,13510:14,274273:4,274275:4", BLASTED = "8424:100,8423:70,8411:11", FOOD = "249870:100,249869:75,249876:41,250066:29,250067:29,250075:29,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639", SCROLL = "10306:100,10308:75,10307:12" },
			},
		},
		["discipline-priest"] = {
			crit = "SPI", method = "",
			picks = {  },
			named = {  },
			slots = {
				FLASK = "13511:100,274274:24,274276:19,13510:15,274273:4,274275:4",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:42,250347:42,250346:23",
				HEAL = "250333:100,250332:75,250331:50",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8424:100,8423:67,8411:11",
				FOOD = "249870:100,249869:75,249876:41,250066:27,250067:27,250075:27,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639",
				DRINK = "18284:100,21151:8,18269:5,21114:5",
				WEAPON = "20748:100,20749:89,20747:67,20750:48",
				SCROLL = "10306:100,10308:71,10307:12",
				COMBAT = "250949:100,250948:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:44,250347:44,250346:24", BLASTED = "8424:100,8423:61,8411:10", FOOD = "249870:100,249869:75,249876:45,250066:27,250067:27,250075:27,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639", DRINK = "18284:100,21151:7,18269:5,21114:5", SCROLL = "10306:100,10308:65,10307:11" },
				[7] = { FLASK = "13511:100,274274:23,274276:18,13510:14,274273:4,274275:4", BLASTED = "8424:100,8423:70,8411:11", FOOD = "249870:100,249869:75,249876:41,250066:29,250067:29,250075:29,13928:18,13929:18,250068:5,250081:5,16766:3,17222:3,238639", SCROLL = "10306:100,10308:75,10307:12" },
			},
		},
		["shadow-priest"] = {
			crit = "SPI", method = "4th Dec, 2026",
			picks = {  },
			named = { [3387] = true, [5634] = true, [8423] = true, [9264] = true, [13444] = true, [13445] = true, [13454] = true, [13456] = true, [13457] = true, [13458] = true, [13459] = true, [13461] = true, [13512] = true, [13933] = true, [13935] = true, [20004] = true, [20750] = true, [250329] = true, [250335] = true, [250337] = true, [250341] = true, [250937] = true },
			slots = {
				FLASK = "13512:100,13511:31,274276:13,274274:12,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:20,250347:20,250346:11",
				SPELL = "13454:100,9155:57",
				SCHOOL = "9264:100",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:71,8411:14",
				FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:25,250067:25,250075:25,249876:18,250068:4,250081:4,16766:3,17222:3",
				DRINK = "18284:100,21151:17,18269:11,21114:11",
				WEAPON = "20749:100,20750:55,20748:17,20747:11",
				SCROLL = "10308:100,10306:67,10307:14",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:22,250347:22,250346:12", BLASTED = "8423:100,8424:79,8411:14", FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:25,250067:25,250075:25,249876:20,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:15,18269:10,21114:10", SCROLL = "10308:100,10306:74,10307:14" },
				[7] = { FLASK = "13512:100,13511:33,274276:13,274274:12,274273:10,13510:4,274275:1", BLASTED = "8423:100,8424:68,8411:14", FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:26,250067:26,250075:26,249876:18,250068:4,250081:4,16766:3,17222:3", SCROLL = "10308:100,10306:64,10307:14" },
			},
		},
		["elemental-shaman"] = {
			crit = "SPI", method = "8th Dec, 2026",
			picks = {  },
			named = { [13454] = true, [13512] = true, [13931] = true, [20749] = true, [250337] = true, [250341] = true, [250343] = true, [250937] = true },
			slots = {
				FLASK = "13512:100,13511:36,274276:16,274274:13,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:9,250347:9,250346:5",
				SPELL = "13454:100,9155:57",
				SCHOOL = "250343:100,17708:8,6373:8",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:25,8411:13",
				FOOD = "13935:100,13933:100,13931:79,13928:32,13929:32,250066:29,250067:29,250075:29,249876:7,250068:4,250081:4,16766:3,17222:3",
				DRINK = "21151:100,18269:67,21114:67,18284:67",
				WEAPON = "20749:100,20750:53,20748:23,20747:16",
				SCROLL = "10308:100,10306:23,10307:13",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[6] = { DRINK = "21151:100,18269:67,21114:67,18284:63" },
			},
		},
		["enhancement-shaman"] = {
			crit = "AGI", method = "3rd Dec, 2026",
			picks = {  },
			named = { [13452] = true, [13512] = true, [13934] = true, [250350] = true, [250351] = true, [250937] = true, [250943] = true },
			slots = {
				FLASK = "13512:100,274275:96,274274:96,274276:69,274273:60,13510:27,13511:22",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:45,9187:45,250350:32,8949:27",
				INT = "12458:100,250328:83,250337:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:72,250347:72,250346:40",
				SPELL = "13454:100,9155:57",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8410:100,8412:65,8423:40,8424:10,8411:5",
				FOOD = "250070:100,250071:100,20452:100,13934:100,13932:100,13927:75,250072:65,250069:65,13928:50,13929:50,18045:49,250066:40,250067:40,250075:40,13935:21,13933:21,13931:17,249876:10,250068:5,250081:5,16766:4,17222:4,238637",
				DRINK = "21151:100,18269:67,21114:67,18284:67",
				CHILI = "12217",
				SCROLL = "10310:100,10309:65,10308:38,10306:9,10307:5",
				COMBAT = "250943:100,250942:70,250937:18,250936:12",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[3] = { FLASK = "13512:100,274275:96,274274:96,274276:69,274273:53,13510:27,13511:22" },
				[6] = { FLASK = "13512:100,274275:96,274274:96,274276:69,274273:60,13510:28,13511:22", DRINK = "21151:100,18269:67,21114:67,18284:63" },
			},
		},
		["restoration-shaman"] = {
			crit = "SPI", method = "3rd Dec, 2026",
			picks = {  },
			named = { [13511] = true, [20748] = true, [20749] = true, [249870] = true, [250333] = true, [250337] = true, [250338] = true, [250341] = true, [250949] = true },
			slots = {
				FLASK = "13511:100,274274:27,274276:14,13510:6,274273:2,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:12,250347:12,250346:7",
				HEAL = "250333:100,250332:75,250331:50",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:29,8411:7",
				FOOD = "249870:100,249869:75,250066:32,250067:32,250075:32,13928:27,13929:27,249876:9,250068:2,250081:2,16766:2,17222:2,238639",
				DRINK = "18284:100,21151:50,18269:33,21114:33",
				WEAPON = "20748:100,20749:94,20747:67,20750:47",
				SCROLL = "10308:100,10306:27,10307:7",
				COMBAT = "250949:100,250948:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[6] = { FLASK = "13511:100,274274:27,274276:15,13510:7,274273:2,274275:2", BLASTED = "8423:100,8424:29,8411:8", DRINK = "18284:100,21151:53,18269:35,21114:35", SCROLL = "10308:100,10306:27,10307:8" },
			},
		},
		["arcane-mage"] = {
			crit = "SPI", method = "2nd Dec, 2026",
			picks = { [6373] = true, [8008] = true, [10305] = true, [13444] = true, [13446] = true, [13454] = true, [13512] = true, [13935] = true, [20749] = true, [250335] = true, [250338] = true, [250341] = true, [250937] = true, [277493] = true, [277502] = true },
			named = {  },
			slots = {
				FLASK = "13512:100,13511:40,274274:14,274276:13,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:14,250347:14,250346:8",
				SPELL = "13454:100,9155:57",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250335:100,250329:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:44,8411:11",
				FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:32,250067:32,250075:32,249876:14,250068:4,250081:4,16766:3,17222:3",
				DRINK = "18284:100,21151:27,18269:18,21114:18",
				WEAPON = "20749:100,20750:52,20748:16,20747:11",
				SCROLL = "277502:100,10308:72,277493:54,10306:30,10307:8",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "8008,20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:16,250347:16,250346:9", BLASTED = "8423:100,8424:49,8411:11", FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:32,250067:32,250075:32,249876:16,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:23,18269:15,21114:15", SCROLL = "277502:100,10308:72,277493:54,10306:33,10307:8" },
				[7] = { FLASK = "13512:100,13511:42,274274:14,274276:13,274273:10,13510:4,274275:1", BLASTED = "8423:100,8424:42,8411:11", FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:34,250067:34,250075:34,249876:14,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:28,18269:19,21114:19", SCROLL = "277502:100,10308:76,277493:57,10306:30,10307:8" },
			},
		},
		["fire-mage"] = {
			crit = "SPI", method = "2nd Dec, 2026",
			picks = { [6373] = true, [8008] = true, [10305] = true, [13444] = true, [13446] = true, [13454] = true, [13512] = true, [13935] = true, [20749] = true, [250335] = true, [250338] = true, [250341] = true, [250937] = true, [277493] = true, [277500] = true },
			named = {  },
			slots = {
				FLASK = "13512:100,13511:31,274274:16,274276:13,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:10,250347:10,250346:6",
				SPELL = "13454:100,9155:57",
				SCHOOL = "6373:100",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250335:100,250329:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:43,8411:14",
				FOOD = "13935:100,13933:100,13931:79,13928:39,13929:39,250066:25,250067:25,250075:25,249876:11,250068:4,250081:4,16766:3,17222:3",
				DRINK = "18284:100,21151:38,18269:25,21114:25",
				WEAPON = "20749:100,20750:51,20748:13,20747:9",
				SCROLL = "277500:100,277502:55,10308:28,277493:21,10306:11,10307:4",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "8008,20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:11,250347:11,250346:6", BLASTED = "8423:100,8424:47,8411:14", FOOD = "13935:100,13933:100,13931:79,13928:39,13929:39,250066:25,250067:25,250075:25,249876:12,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:32,18269:21,21114:21", SCROLL = "277500:100,277502:55,10308:28,277493:21,10306:12,10307:4" },
				[7] = { FLASK = "13512:100,13511:33,274274:16,274276:13,274273:10,13510:4,274275:1", BLASTED = "8423:100,8424:41,8411:14", FOOD = "13935:100,13933:100,13931:79,13928:39,13929:39,250066:26,250067:26,250075:26,249876:11,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:39,18269:26,21114:26", SCROLL = "277500:100,277502:55,10308:29,277493:22,10306:11,10307:4" },
			},
		},
		["frost-mage"] = {
			crit = "SPI", method = "2nd Dec, 2026",
			picks = { [8008] = true, [10305] = true, [13444] = true, [13446] = true, [13454] = true, [13512] = true, [13935] = true, [20749] = true, [250335] = true, [250338] = true, [250341] = true, [250937] = true, [277493] = true, [277501] = true },
			named = {  },
			slots = {
				FLASK = "13512:100,13511:36,274274:14,274276:13,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:11,250347:11,250346:6",
				SPELL = "13454:100,9155:57",
				SCHOOL = "17708:100",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250335:100,250329:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:38,8411:13",
				FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:29,250067:29,250075:29,249876:11,250068:4,250081:4,16766:3,17222:3",
				DRINK = "18284:100,21151:43,18269:29,21114:29",
				WEAPON = "20749:100,20750:52,20748:13,20747:9",
				SCROLL = "277501:100,277502:50,10308:32,277493:24,10306:11,10307:4",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "8008,20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:12,250347:12,250346:7", BLASTED = "8423:100,8424:41,8411:13", FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:29,250067:29,250075:29,249876:12,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:35,18269:24,21114:24", SCROLL = "277501:100,277502:50,10308:32,277493:24,10306:12,10307:4" },
				[7] = { FLASK = "13512:100,13511:37,274274:14,274276:13,274273:10,13510:4,274275:1", BLASTED = "8423:100,8424:36,8411:12", FOOD = "13935:100,13933:100,13931:79,13928:36,13929:36,250066:30,250067:30,250075:30,249876:11,250068:4,250081:4,16766:3,17222:3", DRINK = "18284:100,21151:45,18269:30,21114:30", SCROLL = "277501:100,277502:50,10308:34,277493:25,10306:11,10307:4" },
			},
		},
		["affliction-warlock"] = {
			crit = "SPI", method = "29th Nov, 2026",
			picks = {  },
			named = { [9264] = true, [12662] = true, [13454] = true, [13512] = true, [13933] = true, [13935] = true, [18253] = true, [20008] = true, [250937] = true, [274274] = true },
			slots = {
				FLASK = "13512:100,13511:27,274276:13,274273:11,274274:11,13510:8,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:11,250347:11,250346:6",
				SPELL = "13454:100,9155:57",
				SCHOOL = "9264:100",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:33,8411:33",
				FOOD = "13935:100,13933:100,13931:79,13928:25,13929:25,250066:21,250067:21,250075:21,249876:7,250068:7,250081:7,16766:5,17222:5",
				DRINK = "21151:100,18269:67,21114:67,18284:67",
				WEAPON = "20749:100,20750:56,20748:14,20747:9",
				SCROLL = "10308:100,10307:33,10306:31",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:12,250347:12,250346:7", BLASTED = "8423:100,8424:37,8411:33", FOOD = "13935:100,13933:100,13931:79,13928:25,13929:25,250066:21,250067:21,250075:21,249876:8,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18284:83,18269:67,21114:67", SCROLL = "10308:100,10306:34,10307:33" },
				[7] = { FLASK = "13512:100,13511:28,274276:13,274273:11,274274:11,13510:8,274275:2", BLASTED = "8423:100,8424:32,8411:32", FOOD = "13935:100,13933:100,13931:79,13928:25,13929:25,250066:23,250067:23,250075:23,249876:7,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18269:67,21114:67,18284:62", SCROLL = "10308:100,10307:32,10306:30" },
			},
		},
		["demonology-warlock"] = {
			crit = "SPI", method = "29th Nov, 2026",
			picks = {  },
			named = { [9264] = true, [12662] = true, [13454] = true, [13512] = true, [13933] = true, [13935] = true, [18253] = true, [20008] = true, [250937] = true, [274274] = true },
			slots = {
				FLASK = "13512:100,13511:27,274276:13,274274:13,274273:11,13510:8,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:10,250347:10,250346:5",
				SPELL = "13454:100,9155:57",
				SCHOOL = "9264:100,6373:19",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:33,8411:33",
				FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:21,250067:21,250075:21,249876:7,250068:7,250081:7,16766:5,17222:5",
				DRINK = "21151:100,18269:67,21114:67,18284:67",
				WEAPON = "20749:100,20750:55,20748:14,20747:9",
				SCROLL = "10308:100,10307:33,10306:31",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:11,250347:11,250346:6", BLASTED = "8423:100,8424:37,8411:33", FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:21,250067:21,250075:21,249876:8,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18284:83,18269:67,21114:67", SCROLL = "10308:100,10306:34,10307:33" },
				[7] = { FLASK = "13512:100,13511:28,274276:13,274274:13,274273:11,13510:8,274275:2", BLASTED = "8423:100,8424:32,8411:32", FOOD = "13935:100,13933:100,13931:79,13928:29,13929:29,250066:23,250067:23,250075:23,249876:7,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18269:67,21114:67,18284:62", SCROLL = "10308:100,10307:32,10306:30" },
			},
		},
		["destruction-warlock"] = {
			crit = "SPI", method = "29th Nov, 2026",
			picks = {  },
			named = { [9264] = true, [12662] = true, [13454] = true, [13512] = true, [13933] = true, [13935] = true, [18253] = true, [20008] = true, [250937] = true, [274274] = true },
			slots = {
				FLASK = "13512:100,13511:27,274276:14,274274:14,274273:11,13510:8,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:9,250347:9,250346:5",
				SPELL = "13454:100,9155:57",
				SCHOOL = "9264:100,6373:29",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:33,8411:33",
				FOOD = "13935:100,13933:100,13931:79,13928:32,13929:32,250066:21,250067:21,250075:21,249876:7,250068:7,250081:7,16766:5,17222:5",
				DRINK = "21151:100,18269:67,21114:67,18284:67",
				WEAPON = "20749:100,20750:53,20748:13,20747:9",
				SCROLL = "10308:100,10307:33,10306:31",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[1] = { SPI = "250338:100,250348:100,13447:10,250347:10,250346:5", BLASTED = "8423:100,8424:37,8411:33", FOOD = "13935:100,13933:100,13931:79,13928:32,13929:32,250066:21,250067:21,250075:21,249876:8,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18284:83,18269:67,21114:67", SCROLL = "10308:100,10306:34,10307:33" },
				[7] = { FLASK = "13512:100,13511:28,274276:14,274274:14,274273:11,13510:8,274275:2", BLASTED = "8423:100,8424:32,8411:32", FOOD = "13935:100,13933:100,13931:79,13928:32,13929:32,250066:23,250067:23,250075:23,249876:7,250068:7,250081:7,16766:5,17222:5", DRINK = "21151:100,18269:67,21114:67,18284:62", SCROLL = "10308:100,10307:32,10306:30" },
			},
		},
		["balance-druid"] = {
			crit = "SPI", method = "23rd Dec, 2026",
			picks = {  },
			named = { [3387] = true, [5634] = true, [10646] = true, [12662] = true, [13444] = true, [13445] = true, [13454] = true, [13456] = true, [13457] = true, [13458] = true, [13459] = true, [13461] = true, [13512] = true, [13935] = true, [20004] = true, [20008] = true, [20520] = true, [20749] = true, [250335] = true, [250337] = true, [250338] = true, [250341] = true, [250343] = true, [250348] = true, [250937] = true, [260814] = true },
			slots = {
				FLASK = "13512:100,13511:31,274276:16,274274:13,274273:10,13510:4,274275:1",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:9,250347:9,250346:5",
				SPELL = "13454:100,9155:57",
				SCHOOL = "250343:100",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:29,8411:14",
				FOOD = "13935:100,13933:100,13931:79,13928:32,13929:32,250066:25,250067:25,250075:25,249876:7,250068:4,250081:4,16766:3,17222:3",
				DRINK = "21151:100,18284:100,18269:67,21114:67",
				WEAPON = "20749:100,20750:53,20748:13,20747:9",
				SCROLL = "10308:100,10306:27,10307:14",
				COMBAT = "250937:100,250936:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[6] = { BLASTED = "8423:100,8424:29,8411:15", DRINK = "21151:100,18284:95,18269:67,21114:67", SCROLL = "10308:100,10306:27,10307:15" },
			},
		},
		["feral-dps-druid"] = {
			crit = "AGI", method = "2nd Dec, 2026",
			picks = { [7676] = true, [8410] = true, [8412] = true, [10646] = true, [12662] = true, [13442] = true, [13444] = true, [13452] = true, [13454] = true, [20004] = true, [20520] = true, [250071] = true, [250072] = true, [250334] = true, [250337] = true, [250348] = true, [250351] = true, [274274] = true },
			named = { [3824] = true, [3829] = true, [12820] = true, [13510] = true, [13932] = true, [250328] = true, [250943] = true, [274275] = true },
			slots = {
				FLASK = "274274:100,274275:89,274276:66,274273:51,13510:23",
				STR = "12451:100,250351:83,9206:83,250350:60,13453:60,250349:33",
				AGI = "13452:100,250328:52,9187:52,250350:38,8949:31",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8412:100,8410:91,8411:5",
				FOOD = "250072:100,250069:100,250071:91,250070:91,20452:91,13934:91,13932:91,18045:75,13927:68,13928:57,13929:57,250068:5,250081:5,16766:3,17222:3,238638,238637",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217",
				WEAPON = "18262:100,12643:64,12404:64,3829,3824",
				SCROLL = "10309:100,10310:91,10307:4",
				COMBAT = "13442:100,250943:67,250942:47",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "7676,20520,12662,9421,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[6] = { FLASK = "274274:100,274275:89,274276:66,274273:51,13510:24", FOOD = "250072:100,250069:100,250071:91,250070:91,20452:91,13934:91,13932:91,18045:75,13927:68,13928:57,13929:57,250068:5,250081:5,16766:4,17222:4,238638,238637" },
			},
		},
		["feral-tank-druid"] = {
			crit = "AGI", method = "11th Dec, 2026",
			picks = { [8411] = true, [9421] = true, [10646] = true, [12217] = true, [12451] = true, [12460] = true, [12643] = true, [13452] = true, [13454] = true, [13455] = true, [13510] = true, [21151] = true, [250068] = true, [250328] = true, [250329] = true, [260817] = true },
			named = {  },
			slots = {
				FLASK = "13510:100,274275:63,274274:41,274273:40,274276:38",
				STR = "12451:100,250351:83,9206:83,13453:60,250350:60,250349:33",
				AGI = "13452:100,250328:48,9187:48,250350:35,8949:29",
				AP = "12460:100,246948:88,12820:88",
				HEALTH = "250329:100,250335:100,13453:57,250334:50,3825:30",
				ARMOR = "250329:100,13445:90,8951:50",
				HP5 = "20004:100,3826:60,250336:45",
				BLASTED = "8411:100,8410:41,8412:33",
				FOOD = "250068:100,250081:100,16766:75,17222:75,250070:41,250071:41,20452:41,13934:37,13932:37,250072:33,250069:33,13927:28,18045:25,13928:22,13929:22,238637",
				DRINK = "21151:100,18269:67,21114:67",
				CHILI = "12217,9088",
				WEAPON = "12643:100,12404:100,18262:96,3829,3824",
				SCROLL = "10305:100,10307:34,10310:15,10309:12",
				COMBAT = "13455:100,4623:50,13442:6,250943:4,250942:3",
				HEALTHPOT = "241650,18253,13446,3928",
				RUNE = "9421,11951,11952",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "10646,260817,18641,260814,15993",
			},
			races = {
				[6] = { FLASK = "13510:100,274275:61,274274:41,274273:39,274276:37", BLASTED = "8411:100,8410:39,8412:32", FOOD = "250068:100,250081:100,16766:75,17222:75,250070:39,250071:39,20452:39,13934:35,13932:35,250072:32,250069:32,13927:27,18045:24,13928:21,13929:21", SCROLL = "10305:100,10307:36,10310:15,10309:12" },
			},
		},
		["restoration-druid"] = {
			crit = "SPI", method = "13th Dec, 2026",
			picks = {  },
			named = { [13444] = true, [13447] = true, [13511] = true, [18253] = true, [20008] = true, [20747] = true, [20749] = true, [249870] = true, [250333] = true, [250341] = true, [250949] = true, [274276] = true },
			slots = {
				FLASK = "13511:100,274274:20,274276:16,13510:7,274273:2,274275:2",
				INT = "12458:100,250337:83,250328:83,9179:83,13447:60,250354:33",
				SPI = "250338:100,250348:100,13447:35,250347:35,250346:19",
				HEAL = "250333:100,250332:75,250331:50",
				MP5 = "250341:100,20007:60,250336:50,250340:30",
				HEALTH = "250329:100,250335:100,250334:50,13453:45,3825:30",
				BLASTED = "8423:100,8424:92,8411:8",
				FOOD = "249870:100,249869:75,250066:30,250067:30,250075:30,249876:27,13928:18,13929:18,250068:2,250081:2,16766:2,17222:2,238639",
				DRINK = "18284:100,21151:6,18269:4,21114:4",
				WEAPON = "20748:100,20749:89,20747:67,20750:48",
				SCROLL = "10308:100,10306:87,10307:8",
				COMBAT = "250949:100,250948:70",
				HEALTHPOT = "241650,18253,13446,3928",
				MANAPOT = "13444,18253,13443,6149",
				RUNE = "20520,12662,9421,11952,11951",
				GUARD = "13457,13458,13459,13456,13461,9036,5634,20008,3387",
				BOMB = "260817,18641,260814,15993,10646",
			},
			races = {
				[6] = { DRINK = "18284:100,21151:7,18269:4,21114:4" },
			},
		},
	},
}
