-- Pictures for 0.27.0 : the Gear Guide. Best in Slot (every slot's pick, then one slot's list), Sets (a tier 0.5
-- set with a version for each role), My Loadouts (one made from the picks, its totals), and the Gear page's marks
-- against the guide. The game gives the items' real names ; here every item gets an invented one by its slot.
local data = A.ns.Compat.BigData("GEARGUIDE") -- (0.31.0 : loaded on demand)
local WORDS = {
	HEAD = { "Helm", "Cowl", "Hood", "Circlet" }, NECK = { "Pendant", "Choker", "Amulet" }, SHOULDER = { "Pauldrons", "Mantle", "Spaulders" },
	BACK = { "Cloak", "Cape", "Drape" }, CHEST = { "Tunic", "Breastplate", "Robe", "Vest" }, WRIST = { "Bracers", "Wristguards", "Cuffs" },
	HANDS = { "Gloves", "Gauntlets", "Grips" }, WAIST = { "Belt", "Girdle", "Cord" }, LEGS = { "Leggings", "Legplates", "Breeches" },
	FEET = { "Boots", "Sabatons", "Treads" }, FINGER = { "Band", "Ring", "Signet" }, TRINKET = { "Idol", "Charm", "Talisman", "Medallion" },
	MAINHAND = { "Blade", "Mace", "Scepter" }, ONEHAND = { "Sword", "Dagger", "Axe" }, OFFHAND = { "Shield", "Tome", "Lantern" },
	TWOHAND = { "Greatstaff", "Warhammer", "Greataxe", "Staff" }, RANGED = { "Longbow", "Wand", "Idol", "Rifle" },
}
local FIRST = { "Dawnforged", "Ashen", "Stormwrought", "Emberwake", "Gloomwoven", "Ironbark", "Moonlit", "Duskfall", "Thornguard", "Wildheart", "Sunscorched", "Frostbitten" }
local LAST = { "", " of the Vale", " of Embers", " of the Wilds", " of Dusk", "" }
for id, item in pairs(data.ITEMS) do
	local words = WORDS[item[1]] or { "Trinket" }
	sim.items[id] = sim.items[id] or (FIRST[id % #FIRST + 1] .. " " .. words[math.floor(id / 7) % #words + 1] .. LAST[math.floor(id / 3) % #LAST + 1])
end

A.me.race = "Night Elf"
A.ns.Guide.SetPhase("pre") -- (0.33.0 : these first pictures are the lists before the raids)
A.ns.Guide.Choose("feral-dps-druid", "method")
-- a few of the picks in hand : one worn, one in the bags
local picks = A.ns.Guide.Picks("feral-dps-druid", "method", true)
A.equipped = { [1] = picks[1].id .. ":0:0:0:0:0:0", [5] = picks[5].id .. ":0:0:0:0:0:0" }
A.bags[picks[10].id] = 1
A:fire("PLAYER_EQUIPMENT_CHANGED")
sim.advance(12)

A.ns.Fire("OPEN_GUIDE", "bis")
sim.advance(1)
shot("guide-bis", A, "DawnwatchHub")

-- the head's list
for _, widget in ipairs(A.widgets) do
	if rawget(widget, "slot") == 1 and widget._scripts and widget._scripts.OnClick then widget._scripts.OnClick(widget, "LeftButton") end
end
sim.advance(1)
shot("guide-slot", A, "DawnwatchHub")

-- Wowhead's list for the trinkets
A.ns.Guide.Choose(nil, "wowhead")
for _, widget in ipairs(A.widgets) do
	if rawget(widget, "slot") == 13 and widget._scripts and widget._scripts.OnClick then widget._scripts.OnClick(widget, "LeftButton") end
end
sim.advance(1)
shot("guide-wowhead", A, "DawnwatchHub")

A.ns.Fire("OPEN_GUIDE", "sets")
sim.advance(1)
shot("guide-sets", A, "DawnwatchHub")

A.ns.Guide.Choose(nil, "method")
local id = A.ns.Guide.NewLoadout("Feral (cat) Druid", "feral-dps-druid", A.ns.Guide.StartWith("picks", "feral-dps-druid", "method", true))
A.ns.Guide.Put(id, 13, picks[14].id)
A.ns.Fire("OPEN_GUIDE", "loadouts")
sim.advance(1)
shot("guide-loadout", A, "DawnwatchHub")

-- a slot of the loadout, an item found by name
for _, widget in ipairs(A.widgets) do
	if rawget(widget, "slot") == 1 and rawget(widget, "glow") and widget._scripts and widget._scripts.OnClick then widget._scripts.OnClick(widget, "LeftButton") end
end
sim.advance(1)
A:type("guide-find", "dusk")
sim.advance(1)
shot("guide-find", A, "DawnwatchHub")

-- the Gear page : the player's own, against the guide (the picks, one of its alternatives, the next best by score)
local lists = data.LISTS["feral-dps-druid"]
A.level, A.me.level = 60, 60
A.equipped = { [1] = picks[1].id .. ":0:0:0:0:0:0", [5] = picks[5].id .. ":0:0:0:0:0:0", [3] = lists.SHOULDER.alt[1] .. ":0:0:0:0:0:0",
	[10] = lists.HANDS.ranked[9] .. ":0:0:0:0:0:0", [6] = lists.WAIST.ranked[15] .. ":0:0:0:0:0:0", [16] = picks[16].id .. ":0:0:0:0:0:0" }
A:fire("PLAYER_EQUIPMENT_CHANGED")
sim.advance(12)
A.ns.Fire("OPEN_GEAR", A.ns.Me())
sim.advance(1)
for _, widget in ipairs(A.widgets) do
	local items = rawget(widget, "items")
	if type(items) == "table" and items[1] and items[1].label == "Head" and widget._scripts.OnMouseWheel then widget._scripts.OnMouseWheel(widget, 20) end
end
sim.advance(1)
shot("guide-gear", A, "DawnwatchHub")

-- 0.33.0 : Raid BiS for the player's race (a Dwarf warrior), a slot's list with the raids, tier 1 among the sets
A.equipped = nil
A:fire("PLAYER_EQUIPMENT_CHANGED")
A.me.race = "Dwarf"
A.ns.Guide.SetPhase("raid")
A.ns.Guide.Choose("fury-warrior")
A.ns.Fire("OPEN_GUIDE", "bis")
sim.advance(1)
shot("guide-raid", A, "DawnwatchHub")
for _, widget in ipairs(A.widgets) do
	if rawget(widget, "slot") == 1 and rawget(widget, "glow") and widget._scripts and widget._scripts.OnClick then widget._scripts.OnClick(widget, "LeftButton") end
end
sim.advance(1)
shot("guide-raid-slot", A, "DawnwatchHub")
A.ns.Fire("OPEN_GUIDE", "sets")
sim.advance(1)
shot("guide-tier1", A, "DawnwatchHub")
A.ns.Hub.Close()
A.bags[picks[10].id] = nil
A.equipped = nil
