-- Scenes for preview.py : a made-up guild in the middle of an evening, and one picture per window.
-- Every name here is invented. shot(name, client, frames) takes the picture ; frames = which named windows to crop to.
local sim, shot = ...

local GUILD = "Crimson Dawn"
local cast = {
	{ "Song Sky", "DRUID", 42 }, { "Brann Oakheart", "WARRIOR", 44 }, { "Mira Vale", "PRIEST", 39 }, { "Tolen Ash", "MAGE", 41 },
	{ "Edda Stone", "PALADIN", 46 }, { "Finn Alder", "HUNTER", 37 }, { "Garth Rowan", "ROGUE", 43 }, { "Hilde Marsh", "SHAMAN", 40 },
	{ "Ilsa Thorne", "WARLOCK", 38 }, { "Joss Fen", "WARRIOR", 35 },
}
local folk = {}
for index, who in ipairs(cast) do
	folk[index] = sim.client(who[1], { guild = GUILD, class = who[2], level = who[3], x = 0.30 + index * 0.03, y = 0.42 + (index % 3) * 0.04 })
	folk[index].zone = ({ "Stranglethorn Vale", "Duskwood", "Stormwind City", "Stranglethorn Vale", "Dustwallow Marsh" })[index % 5 + 1]
end
for index = 1, 9 do
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = ({ "Old Garrick", "Nell Brightwater", "Osric Vane", "Petra Holt", "Quill Ember",
		"Rhea Stormcrow", "Sten Hollow", "Tamsin Reed", "Ulric Dane" })[index], class = ({ "PALADIN", "MAGE", "ROGUE", "PRIEST", "HUNTER", "DRUID", "WARRIOR", "WARLOCK", "SHAMAN" })[index], level = 20 + index * 3 }
end
sim.advance(45)
local A, B, C, D = folk[1], folk[2], folk[3], folk[4]

-- professions
local function Book(id, name, skill, list)
	local recipes = {}
	for index, recipe in ipairs(list) do
		local mats = {}
		for at = 2, #recipe, 2 do
			sim.items[recipe[at]] = sim.items[recipe[at]] or recipe[at + 1 - 1] and nil
			mats[#mats + 1] = { recipe[at], recipe[at + 1] }
		end
		recipes[id * 100 + index] = { name = recipe[1], mats = mats }
	end
	return { open = true, id = id, name = name, skill = skill, max = 300, recipes = recipes }
end
for id, name in pairs({ [2840] = "Copper Bar", [2880] = "Weak Flux", [2835] = "Rough Stone", [3575] = "Iron Bar", [3860] = "Mithril Bar",
	[2589] = "Linen Cloth", [2592] = "Wool Cloth", [4306] = "Silk Cloth", [2320] = "Coarse Thread", [2321] = "Fine Thread",
	[2447] = "Peacebloom", [765] = "Silverleaf", [3371] = "Empty Vial", [2453] = "Bruiseweed", [3356] = "Kingsblood", [3372] = "Leaded Vial" }) do
	sim.items[id] = name
end
B.book = Book(164, "Blacksmithing", 212, {
	{ "Copper Chain Pants", 2840, 4 }, { "Copper Chain Boots", 2840, 8, 2880, 2 }, { "Runed Copper Bracers", 2840, 10, 2835, 3 },
	{ "Iron Shield Spike", 3575, 6, 2880, 4 }, { "Green Iron Leggings", 3575, 8, 2835, 1 }, { "Steel Breastplate", 3575, 16, 2880, 3 },
	{ "Mithril Scale Bracers", 3860, 8 }, { "Heavy Mithril Gauntlet", 3860, 8, 4306, 4 }, { "Mithril Spurs", 3860, 4 },
})
C.book = Book(197, "Tailoring", 180, {
	{ "Bolt of Linen Cloth", 2589, 2 }, { "Bolt of Woolen Cloth", 2592, 3 }, { "Bolt of Silk Cloth", 4306, 4 },
	{ "Crimson Silk Robe", 4306, 16, 2321, 2 }, { "Silk Headband", 4306, 3, 2321, 2 }, { "Woolen Cape", 2592, 2, 2321, 1 },
})
D.book = Book(171, "Alchemy", 205, {
	{ "Minor Healing Potion", 2447, 1, 765, 1, 3371, 1 }, { "Healing Potion", 2453, 1, 3356, 1, 3372, 1 }, { "Swiftness Potion", 2452, 1, 3371, 1 },
	{ "Elixir of Defense", 3355, 1, 3820, 1, 3372, 1 },
})
sim.items[2452], sim.items[3355], sim.items[3820] = "Swiftthistle", "Wild Steelbloom", "Stranglekelp"
for _, crafter in ipairs({ B, C, D }) do crafter:fire("TRADE_SKILL_SHOW") end
C.ns.Artisans.AddCustom("Crimson Dawn Tabard Stitching", "Tailoring", "2 Bolt of Silk Cloth, 1 Red Dye")
sim.advance(50)

-- profiles and locations
for index, who in ipairs({ B, C, D, folk[5], folk[7] }) do
	local profile = who.ns.Store.Char().profile
	profile.role = ({ "T", "H", "D", "T", "D" })[index]
	profile.pve, profile.pvp, profile.rp = index % 2 == 1, index ~= 2, index % 3 == 0
	who.ns.Store.Set("shareProfile", true)
end
for _, who in ipairs({ B, D, folk[7] }) do
	who:moveTo(1434, 0.46 + math.random() * 0.06, 0.58 + math.random() * 0.06)
	who.ns.Store.Set("shareLocation", true)
end
sim.advance(40)

-- the board
A.ns.Board.Post("N", "Guild meeting Saturday at the Theramore docks", "Eight bells. Tabards on. Bring your questions for the officers.")
sim.advance(3)
C.ns.Board.Post("C", "Need 2 Heavy Mithril Gauntlets", "I have the bars and the silk. Tips in potions.")
sim.advance(3)
folk[5].ns.Board.Post("G", "Scarlet Monastery tonight, need a healer", "Three of us ready, leaving from Southshore at nine.")
sim.advance(3)

-- camps
folk[6]:moveTo(1434, 0.38, 0.48, "Rebel Camp")
folk[6].ns.Camps.Report({ site = folk[6].ns.Geo.Here(), tier = 2, ready = "fire, cooking pot, bandages", building = "anvil, needs 10 more wood" })
sim.advance(3)

-- the watch list on A
A:moveTo(1434, 0.4523, 0.6101, "Nesingwary's Expedition")
for index, enemy in ipairs({ { "Grukk Bloodtusk", "ROGUE", 44 }, { "Zul'rak", "SHAMAN", 41 }, { "Morga Flayer", "WARLOCK", 43 }, { "Krenn Ironjaw", "WARRIOR", 46 }, { "Sizzik", "MAGE", 40 } }) do
	A:unit("nameplate" .. index, { name = enemy[1], class = enemy[2], level = enemy[3], hostile = true, faction = "Horde", aims = index == 1 })
end
sim.advance(2)
A.ns.Watch.Get("Grukk Bloodtusk").deaths = 2
A.ns.Watch.Get("Grukk Bloodtusk").opener = "them"
A.ns.Watch.Get("Krenn Ironjaw").opener = "you"

-- the draft, then the call
A:unit("target", { name = "Grukk Bloodtusk", class = "ROGUE", level = 44, hostile = true, faction = "Horde", aims = true })
A:slash("/dw rally")
A:type("note", "two rogues at the bridge") -- the attacker and the count are filled in by Dawnwatch
shot("draft", A, "DawnwatchDraft")
A:click("Send to Guild")
shot("draft-confirm", A, "DawnwatchDraft")
A:click("Confirm: Call the Guild")
sim.advance(2)
shot("alert", B, "DawnwatchAlert")
B.ns.Rally.Respond(A.ns.Rally.Mine().id, true)
folk[7].ns.Rally.Respond(A.ns.Rally.Mine().id, true)
D.ns.Rally.Respond(A.ns.Rally.Mine().id, true)
sim.advance(3)
D.ns.Rally.Respond(A.ns.Rally.Mine().id, false)
-- an older, secured call for history
sim.advance(2)

A.ns.RallyDraft.Close()
B.motd = "Guild meeting Saturday, eight bells, Theramore docks. Tabards on. Recruiting healers and smiths."
B:slash("/dw home")
shot("home", B, "DawnwatchHub")
shot("muster-caller", A, "DawnwatchHub")
B:click("Dismiss")
B:slash("/dw muster")
shot("muster-responder", B, "DawnwatchHub")
A:slash("/dw watch")
shot("watch", A, "DawnwatchHub")
A:moveTo(1434, 0.47, 0.60)
-- skills told : masters' marks on the roster, and the Achievements page
B.skills = { [164] = { name = "Blacksmithing", rank = 300, max = 300 }, [186] = { name = "Mining", rank = 300, max = 300 } }
C.skills = { [197] = { name = "Tailoring", rank = 300, max = 300 }, [185] = { name = "Cooking", rank = 300, max = 300 } }
A.skills = { [171] = { name = "Alchemy", rank = 300, max = 300 }, [182] = { name = "Herbalism", rank = 300, max = 300 } }
for _, client in ipairs({ A, B, C }) do client:fire("SKILL_LINES_CHANGED") end
sim.advance(40)
A:slash("/dw roster")
sim.advance(3)
shot("roster", A, "DawnwatchHub")
A:slash("/dw achievements")
sim.advance(1)
shot("achievements", A, "DawnwatchHub")
-- Attune's data, as Dawnwatch reads it ; what guildmates wear
A.env.AttuneLang = { RAIDS = "Raids", KEYS = "Keys", DUNGEONS = "Dungeons", MISC = "Misc" }
A.env.Attune_Data = { attunes = {
	{ ID = "120", NAME = "Blackrock Depths", SHORT = "BRD Key", GROUP = "Keys", FACTION = "Both", ICON = "Interface\\Icons\\inv_misc_key_08" },
	{ ID = "520", NAME = "Molten Core", SHORT = "MC", GROUP = "Raids", FACTION = "Both", ICON = "Interface\\Icons\\spell_fire_lavaspawn" },
	{ ID = "530", NAME = "Onyxia's Lair", SHORT = "Ony", GROUP = "Raids", FACTION = "Alliance", ICON = "Interface\\Icons\\inv_misc_head_dragon_01" },
	{ ID = "540", NAME = "Blackwing Lair", SHORT = "BWL", GROUP = "Raids", FACTION = "Both", ICON = "Interface\\Icons\\inv_misc_head_dragon_black" },
} }
A.env.Attune_DB = { toons = {
	[A.ns.Me()] = { guild = GUILD, owner = 1, attuned = { ["520"] = 100, ["530"] = 60, ["120"] = 100 } },
	[B.ns.Me()] = { guild = GUILD, owner = 0, attuned = { ["520"] = 100, ["530"] = 100, ["540"] = 30, ["120"] = 100 } },
	[C.ns.Me()] = { guild = GUILD, owner = 0, attuned = { ["520"] = 45 } },
} }
A:slash("/dw attunements")
sim.advance(1)
shot("attunements", A, "DawnwatchHub")
-- 0.18.1 : one member at a time, and the table (steps for the next-step lines)
A.env.Attune_Data.steps = {
	{ ID_ATTUNE = "530", ID = "10", TYPE = "Level", STEP = "Reach level 50", LOCATION = "", ID_WOWHEAD = "50", STAGE = "1" },
	{ ID_ATTUNE = "530", ID = "40", TYPE = "Kill", STEP = "", LOCATION = "Upper Blackrock Spire", ID_WOWHEAD = "9999", STAGE = "4" },
	{ ID_ATTUNE = "540", ID = "20", TYPE = "Quest", STEP = "", LOCATION = "Upper Blackrock Spire", ID_WOWHEAD = "7761", STAGE = "2" },
}
A.env.AttuneLang.N1_9999 = "Lord of the Spire"
A.env.AttuneLang.Q1_7761 = "Blackhand's Command"
A.env.Attune_DB.toons[A.ns.Me()].next = { ["530-40"] = 1 }
A.env.Attune_DB.toons[B.ns.Me()].next = { ["540-20"] = 1 }
A.ns.Attunements.Again()
A:click("By attunement  v")
A:click("By member")
shot("attunements-member", A, "DawnwatchHub")
A:click("By member  v")
A:click("Table")
shot("attunements-table", A, "DawnwatchHub")
A:click("Table  v")
A:click("By attunement")
sim.items[16866], sim.items[16865], sim.items[18823], sim.items[17063], sim.items[18814] = "Helm of Might", "Breastplate of Might", "Aged Core Leather Gloves", "Band of Accuria", "Choker of the Fire Lord"
sim.ilvl = { [16866] = 66, [16865] = 66, [18823] = 70, [17063] = 78, [18814] = 78 }
B.equipped = { [1] = "16866:0:0:0:0:0:0", [5] = "16865:1891:0:0:0:0:0", [10] = "18823:0:0:0:0:0:0", [11] = "17063:0:0:0:0:0:0", [2] = "18814:0:0:0:0:0:0" }
C.equipped = { [1] = "16866:0:0:0:0:0:0", [10] = "18823:0:0:0:0:0:0" }
B:fire("PLAYER_EQUIPMENT_CHANGED")
C:fire("PLAYER_EQUIPMENT_CHANGED")
sim.advance(20)
A:slash("/dw gear")
sim.advance(1)
shot("gear", A, "DawnwatchHub")
A:slash("/dw artisans")
sim.advance(40)
A:type("recipe-search", "mithril")
shot("artisans", A, "DawnwatchHub")
A:type("recipe-search", "")
A:click("Add Custom Recipe")
shot("artisans-custom", A, "DawnwatchHub")
A:click("Cancel")
-- nothing typed : the professions, two of them opened ; then one crafter's list
local function Open(kind, key, value)
	for _, widget in ipairs(A.widgets) do
		local item = widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item")
		if item and item.kind == kind and ((item[key] == value) or (item.who and item.who.name == value)) then widget:Click() return end
	end
end
Open("prof", "prof", "Blacksmithing")
Open("prof", "prof", "Tailoring")
shot("artisans-browse", A, "DawnwatchHub")
Open("who", "who", "Brann Oakheart")
shot("artisans-crafter", A, "DawnwatchHub")
A:click("Back")
-- a right click on a crafter : the menu at the mouse
for _, widget in ipairs(A.widgets) do
	local item = widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item")
	if item and item.kind == "who" and item.who.name == "Brann Oakheart" then
		A.cursor = { 620, 470 }
		widget:Click("RightButton")
		break
	end
end
shot("menu", A, "DawnwatchHub")
A.ns.Kit.CloseMenu()
A:slash("/dw board")
shot("board", A, "DawnwatchHub")
A:slash("/dw camps")
shot("camps", A, "DawnwatchHub")
A:slash("/dw camp")
shot("camp-report", A, "DawnwatchCamp")
A.env.DawnwatchCamp:Hide()
A:slash("/dw settings")
shot("settings", A, "DawnwatchHub")
A:click("Never  v")
shot("settings-menu", A, "DawnwatchHub")
A.ns.Kit.CloseMenu()
-- 0.18.2 : the officers' Versions page (developer mode), and Home on a copy that is out of date
A.rankIndex = 0
for _, client in ipairs(folk) do client:fire("GUILD_ROSTER_UPDATE", false) end
C.ns.VERSION = "0.17.0"
C.ns.Roster.Hello(false)
D.ns.VERSION = "0.18.0"
D.ns.Roster.Hello(false)
sim.advance(5)
A.ns.Store.Set("devMode", true)
A.ns.Versions.Set({ version = A.ns.VERSION, link = "https://www.curseforge.com/wow/addons/dawnwatch", motd = "Raid Thursday at 8: sign up on Discord" })
sim.advance(5)
A:slash("/dw versions")
shot("versions", A, "DawnwatchHub")
C:slash("/dw home")
shot("home-update", C, "DawnwatchHub")
A:slash("/dw look")
shot("look", A, "DawnwatchHub")
A:type("banner-name", "The Crimson Dawn")
A:type("banner-place", "Northwatch Hold")
A:enter("banner-name")
A.ns.Store.Set("bannerArt", "sun")
A.ns.Store.Set("bannerShade", 0.4)
shot("look-names", A, "DawnwatchHub")
A:click("Defaults")
A.ns.Store.Set("bannerArt", "dawn")
A.ns.Store.Set("bannerShade", 0)

-- 0.18.0 : the window made bigger with its grip, and the largest letters
local hub = A.env.DawnwatchHub
A:resize(hub, A.ns.Hub.MIN_WIDTH + 320, A.ns.Hub.MIN_HEIGHT + 200)
for _, key in ipairs({ "roster", "home", "plan", "chat", "artisans", "coverage", "board" }) do
	A:slash("/dw " .. key)
	shot("big-" .. key, A, "DawnwatchHub")
end
A:slash("/dw reset window")
A:slash("/dw text largest")
for _, key in ipairs({ "roster", "look", "plan", "artisans" }) do
	A:slash("/dw " .. key)
	shot("text-largest-" .. key, A, "DawnwatchHub")
end
A:slash("/dw text normal")

-- the offer after a death, for those who chose to be asked
C.ns.Store.Set("deathAsk", "always")
C:moveTo(1434, 0.52, 0.55)
C:die()
sim.advance(1)
shot("death-offer", C, "DawnwatchOffer")
