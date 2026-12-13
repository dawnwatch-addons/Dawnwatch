-- Pictures for 0.25.0 : the Gear page with a level 60 guildmate's full gear, the enchants under the items (two
-- slots marked "no enchant"), and the model beside the list (drawn here as a stand-in figure : the game draws the
-- real one). Then the same list scrolled to the weapons.
local names = {
	[16866] = "Helm of Might", [18814] = "Choker of the Fire Lord", [16868] = "Pauldrons of Might", [17102] = "Cloak of the Shrouded Mists",
	[16865] = "Breastplate of Might", [16861] = "Bracers of Might", [16863] = "Gauntlets of Might", [16864] = "Belt of Might",
	[16867] = "Legplates of Might", [16862] = "Sabatons of Might", [17063] = "Band of Accuria", [18821] = "Quick Strike Ring",
	[13965] = "Blackhand's Breadth", [11815] = "Hand of Justice", [17076] = "Bonereaver's Edge", [17069] = "Striker's Mark",
}
for id, name in pairs(names) do sim.items[id] = name end
sim.ilvl = sim.ilvl or {}
for id in pairs(names) do sim.ilvl[id] = sim.ilvl[id] or 66 end
sim.ilvl[17076], sim.ilvl[18814], sim.ilvl[17063], sim.ilvl[17069] = 77, 78, 78, 76
sim.itemKinds = sim.itemKinds or {}
sim.itemKinds[17069] = { "INVTYPE_RANGED", 2, 2 }
B.level = 60
B.equipped = {
	[1] = "16866:2583:0:0:0:0:0", [2] = "18814:0:0:0:0:0:0", [3] = "16868:7884:0:0:0:0:0", [15] = "17102:1888:0:0:0:0:0",
	[5] = "16865:1891:0:0:0:0:0", [9] = "16861:1885:0:0:0:0:0", [10] = "16863:0:0:0:0:0:0", [6] = "16864:0:0:0:0:0:0",
	[7] = "16867:0:0:0:0:0:0", [8] = "16862:911:0:0:0:0:0", [11] = "17063:0:0:0:0:0:0", [12] = "18821:0:0:0:0:0:0",
	[13] = "13965:0:0:0:0:0:0", [14] = "11815:0:0:0:0:0:0", [16] = "17076:1900:0:0:0:0:0", [18] = "17069:2523:0:0:0:0:0",
}
B:fire("PLAYER_EQUIPMENT_CHANGED")
for _, client in ipairs({ A, B }) do client:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(20)
A.ns.Fire("OPEN_GEAR", B.ns.Me())
sim.advance(1)
shot("gear-enchants", A, "DawnwatchHub")
for _, widget in ipairs(A.widgets) do
	local items = rawget(widget, "items")
	if type(items) == "table" and items[1] and items[1].label == "Head" and widget._scripts.OnMouseWheel then widget._scripts.OnMouseWheel(widget, -20) end
end
sim.advance(1)
shot("gear-weapons", A, "DawnwatchHub")
A.ns.Hub.Close()
