-- Pictures of what 0.12.0 added : the scanner, the Sounds and Enemies pages of Settings, and the Watch page
-- with its kill-on-sight button. Runs last, in the made-up guild of preview.lua.
local function Enemy(client, token, name, surname, class, level)
	client:unit(token, { name = name, surname = surname, class = class, level = level, hostile = true, faction = "Horde" })
end

A.ns.Hub.Close()
A.ns.Store.Set("scanner", "always")
A:moveTo(1434, 0.52, 0.47, "Venture Co. Base Camp")
A.ns.Spy.Kos("Morga Flayer", "camps the Grom'gol road", true)
A.ns.Watch.Ensure("Sizzik Blackfuse").deaths = 2
Enemy(A, "nameplate11", "Morga", "Flayer", "WARLOCK", 43)
Enemy(A, "nameplate12", "Sizzik", "Blackfuse", "MAGE", 44)
Enemy(A, "nameplate13", "Krenn", "Ironjaw", "WARRIOR", 38)
Enemy(A, "nameplate14", "Dusk", nil, "ROGUE", 22)
-- what a guildmate sees elsewhere in the zone
folk[3]:moveTo(1434, 0.30, 0.71, "Booty Bay")
Enemy(folk[3], "nameplate11", "Yeh'kinya", nil, "SHAMAN", 41)
sim.advance(4)
shot("scanner", A, "DawnwatchScanner")
A:slash("/dw watch")
A.ns.Fire("WATCH_SELECT", "Morga Flayer")
sim.advance(1)
shot("watch-kos", A, "DawnwatchHub")
A.ns.Sounds.AddFile("Guild horn", "Interface\\AddOns\\MySounds\\horn.ogg")
A:slash("/dw sounds")
sim.advance(1)
shot("sounds", A, "DawnwatchHub")
A:slash("/dw enemies")
sim.advance(1)
shot("enemies", A, "DawnwatchHub")
A:moveTo(1434, 0.27, 0.77, "Booty Bay")
A:slash("/dw places")
sim.advance(1)
shot("places", A, "DawnwatchHub")

-- 0.35.0 : the watch window dragged wider and taller, with the time column and more near than fit (the scroll mark) ;
-- and its own page of Settings
A.ns.Hub.Close()
A:moveTo(1434, 0.52, 0.47, "Venture Co. Base Camp")
for index, one in ipairs({ { "Grukk", "Bloodtusk", "ROGUE", 41 }, { "Vosh", "Fellblade", "MAGE", 45 }, { "Thokk", nil, "WARRIOR", 40 },
	{ "Zagra", "Fellblade", "HUNTER", 42 }, { "Mok", "Ironjaw", "SHAMAN", 39 }, { "Raz", nil, "PRIEST", 44 } }) do
	Enemy(A, "nameplate" .. (20 + index), one[1], one[2], one[3], one[4])
end
A.ns.Store.db.hub.scanW, A.ns.Store.db.hub.scanH = 300, 26 + 7 * 18 + 8
A.ns.Store.Set("scannerAge", true)
sim.advance(70)
shot("watchwindow-list", A, "DawnwatchScanner")
A:slash("/dw watchwindow")
sim.advance(1)
shot("watchwindow", A, "DawnwatchHub")
