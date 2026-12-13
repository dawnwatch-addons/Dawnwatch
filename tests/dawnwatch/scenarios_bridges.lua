-- Scenarios for the bridges to OpenMap, TrueSpy and KinFolk (mock_zbridges.lua), and for DawnwatchAPI.
-- Joined to scenarios.lua by run.py.

local function Enemy(client, token, name, class, level)
	client:unit(token, { name = name, class = class or "ROGUE", level = level or 42, hostile = true, faction = "Horde" })
end

scenario("bridges: with OpenMap, pins show over its stitched map, the map glides to a place shown, and its menu has Dawnwatch's switch", function(sim, check)
	-- Stranglethorn (1434) and Duskwood (1431) side by side on the stitched world
	sim.addons["Song Sky"] = { openmap = { stitched = true, art = 4000, rects = { [1434] = { 0.40, 0.60, 0.50, 0.70 }, [1431] = { 0.50, 0.60, 0.56, 0.66 } } } }
	local A = sim.client("Song Sky", { guild = GUILD, map = 1431, x = 0.5, y = 0.5 })
	local B = sim.client("Brann Oakheart", { guild = GUILD, map = 1434, x = 0.5, y = 0.5 })
	local P = sim.client("Mira Vale", { guild = GUILD, map = 1431 })
	sim.advance(45)
	local om = sim.addons["Song Sky"].openmap
	check(A.ns.Bridges.HasOpenMap() and not B.ns.Bridges.HasOpenMap(), "OpenMap is found where it is installed, and not where it is not")
	check(om.toggle ~= nil and om.toggle.label:find("Dawnwatch", 1, true) and om.callbacks["OpenMap_ViewChanged"] ~= nil and om.callbacks["OpenMap_StitchedChanged"] ~= nil,
		"Dawnwatch puts one switch into OpenMap's menu and listens for its view")
	local id = B.ns.Rally.Call({ site = B.ns.Geo.Here() })
	sim.advance(3)
	local key = "rally:" .. id
	-- the map is up on Duskwood : without OpenMap a call in Stranglethorn is not on it
	P.worldMap:Show()
	P.env.WorldMapFrame:SetMapID(1431)
	local plain = P.ns.Pins.shown[key] ~= nil -- what the game's own map of this zone shows of the call, for comparing
	A.worldMap:Show()
	A.env.WorldMapFrame:SetMapID(1431)
	check(A.ns.Bridges.Stitched() and A.ns.Pins.shown[key] ~= nil, "on OpenMap's stitched map it is : the view shows past the zone underneath")
	local x, y = A.ns.Bridges.StitchedPoint({ map = 1434, x = 0.5, y = 0.5 }, 1431)
	check(math.abs(x + 0.8333) < 0.001 and math.abs(y - 0.8333) < 0.001, "placed where OpenMap says the place lies, outside the zone's own rectangle", tostring(x) .. ", " .. tostring(y))
	local pin
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "pin") and widget.pin.key == key then pin = widget end
	end
	check(pin ~= nil and pin:GetFrameLevel() > 4000, "and above OpenMap's art", pin and pin:GetFrameLevel())
	local at = pin._points.CENTER
	check(math.abs(at[2] + 833.3) < 0.5 and math.abs(at[3] + 555.8) < 0.5, "the pin's frame stands at that point of the canvas", at[2] .. ", " .. at[3])
	-- Show on Map glides OpenMap's map to the place
	A.worldMap:Hide()
	A:click("Show on Map")
	check(A.worldMap:IsShown() and om.glided ~= nil and math.abs(om.glided[1] - 0.45) < 0.001 and math.abs(om.glided[2] - 0.65) < 0.001, "Show on Map glides OpenMap's map to the call",
		om.glided and (om.glided[1] .. ", " .. om.glided[2]))
	-- the switch
	check(om.toggle.get() == true, "the switch in OpenMap's menu starts on")
	om.toggle.set(false)
	check(A.ns.Store.Setting("mapPins") == false and A.ns.Pins.shown[key] ~= nil, "switched off, a place the player asked to be shown stays pinned")
	A.ns.Pins.Unfocus()
	check(A.ns.Pins.shown[key] == nil, "and nothing else is")
	om.toggle.set(true)
	check(A.ns.Pins.shown[key] ~= nil and om.toggle.get() == true, "switched on, the pins are back")
	A:slash("/dw settings")
	check(A:button("Show Dawnwatch's pins on the world map") ~= nil, "the same switch is in Dawnwatch's own settings")
	-- OpenMap's view moves, its map goes away, it misbehaves
	om.callbacks["OpenMap_ViewChanged"]("OpenMap_ViewChanged", 0.5, 0.6, 2)
	om.stitched = false
	om.callbacks["OpenMap_StitchedChanged"]("OpenMap_StitchedChanged", false)
	check(not A.ns.Bridges.Stitched() and (A.ns.Pins.shown[key] ~= nil) == plain and A.ns.Bridges.ArtLevel() == nil,
		"when OpenMap's map goes, pins are placed as on the game's own map")
	om.stitched, om.broken = true, true
	A.ns.Pins.Refresh()
	check(A.ns.Bridges.StitchedPoint({ map = 1434, x = 0.5, y = 0.5 }, 1431) == nil and #A.errors == 0, "an error inside OpenMap is not an error in Dawnwatch")
	-- in a fight the pins keep their frame levels
	om.broken = nil
	A.combat = true
	local levels = 0
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and rawget(widget, "ring") and rawget(widget, "dwLevelled") then
			local was = widget.SetFrameLevel
			rawset(widget, "SetFrameLevel", function(...) levels = levels + 1 return was(...) end)
		end
	end
	A.ns.Pins.Refresh()
	check(levels == 0 and A.ns.Pins.shown[key] ~= nil, "in a fight a pin is shown without its frame level being touched", levels)
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	check(levels > 0, "and gets its proper level when the fight ends")
	check(A:said("Other addons: OpenMap interface 1.4") == false, "(the self-check has not been run yet)")
	A:slash("/dw diag")
	check(A:said("Other addons: OpenMap interface 1.4, its map is up; TrueSpy not found; KinFolk not found"), "the self-check says which of them it found")
	for _, client in ipairs({ A, B, P }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("bridges: with TrueSpy, its kill-on-sight list marks enemies on Watch, in the rally draft and on a call's banner", function(sim, check)
	local kos = { ["Grukk Skullsplitter"] = { reason = "camped the bridge", added = 100 } }
	local history = { ["Grukk Skullsplitter"] = { wins = 2, losses = 5, class = "ROGUE" }, ["Zug Nightblade"] = { wins = 1, losses = 0 } }
	sim.addons["Song Sky"] = { truespy = { kos = kos, history = history } }
	local A = sim.client("Song Sky", { guild = GUILD })
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	local D = sim.client("Tolen Ash", { guild = GUILD })
	sim.advance(45)
	local spy = sim.addons["Song Sky"].truespy
	check(A.ns.Bridges.HasTrueSpy() and not B.ns.Bridges.HasTrueSpy(), "TrueSpy is found where it is installed")
	local record = A.ns.Bridges.SpyRecord("Grukk Skullsplitter")
	check(record ~= nil and record.kos and record.reason == "camped the bridge" and record.wins == 2 and record.losses == 5, "an enemy's record is read from TrueSpy's saved data")
	check(A.ns.Bridges.SpyText("Zug Nightblade") == "TrueSpy: you won 1, lost 0." and A.ns.Bridges.SpyRecord("Nobody Known") == nil and not A.ns.Bridges.IsKos("Zug Nightblade"),
		"wins and losses without the list read as such ; someone TrueSpy never met reads as nothing")
	-- Watch
	Enemy(A, "target", "Grukk Skullsplitter")
	Enemy(A, "mouseover", "Zug Nightblade", "WARRIOR", 40)
	sim.advance(2)
	A:slash("/dw watch")
	check(A:sees("KOS") and A:button("Open TrueSpy") ~= nil, "the Watch page marks the enemy on the list and offers TrueSpy's window")
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "name") and widget.name._text and widget.name._text:find("Grukk", 1, true) then row = widget end
	end
	row:Click()
	check(A:sees("TrueSpy: kill on sight (camped the bridge); you won 2, lost 5."), "selecting them shows what TrueSpy keeps")
	A:click("Open TrueSpy")
	check(spy.opened == 1 and spy.said == "", "Open TrueSpy asks TrueSpy for its window, the way its own command does")
	-- the draft
	A:slash("/dw rally")
	check(A:button("Grukk Skullsplitter (Rogue 42)  KOS") ~= nil and A:button("Zug Nightblade (Warrior 40)") ~= nil, "the rally draft marks the one on the list")
	A.ns.RallyDraft.Close()
	-- a guildmate's call naming them
	B.ns.Rally.Call({ site = B.ns.Geo.Here(), enemy = { name = "Grukk Skullsplitter", class = "ROGUE", level = 42 }, count = 1 })
	sim.advance(3)
	check(A:sees("On your kill-on-sight list") and A:said("On your kill-on-sight list (TrueSpy)."), "a call naming them says so on the banner and in chat")
	local other = D.ns.Rally.Call({ site = D.ns.Geo.Here(), enemy = { name = "Zug Nightblade", class = "WARRIOR", level = 40 }, count = 1 })
	sim.advance(3)
	check(A.ns.Rally.Get(other) ~= nil and not A.ns.Alert.Sentence(A.ns.Rally.Get(other)):find("kill-on-sight", 1, true), "a call naming someone else does not")
	-- nothing is written to TrueSpy, the switch, what Dawnwatch sends
	check(sim.addons["Song Sky"].truespy.kos == kos and Count(kos) == 1 and Count(history) == 2 and history["Grukk Skullsplitter"].wins == 2, "TrueSpy's data is left exactly as it was")
	local leaked = false
	for _, item in ipairs(A.sent) do if item.text:find("camped", 1, true) or item.text:find("Zug", 1, true) then leaked = true end end
	check(not leaked, "and nothing read from it is sent to the guild")
	A.ns.Store.Set("useTrueSpy", false)
	check(A.ns.Bridges.SpyRecord("Grukk Skullsplitter") == nil and not A.ns.Bridges.IsKos("Grukk Skullsplitter"), "with the setting off TrueSpy is not read")
	A.ns.Store.Set("useTrueSpy", true)
	-- a layout that is not the one known, a TrueSpy without its command
	sim.addons["Song Sky"].truespy = { malformed = true, noCommand = true }
	A:reload()
	sim.advance(2)
	check(A.ns.Bridges.SpyRecord("Grukk Skullsplitter") == nil and not A.ns.Bridges.OpenTrueSpy() and #A.errors == 0, "saved data in another shape, or no command, finds nothing and raises nothing")
	A:slash("/dw diag")
	check(A:said("TrueSpy found, nothing readable"), "and the self-check says so")
	for _, client in ipairs({ A, B, D }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("bridges: with KinFolk, Artisans also names the crafters KinFolk knows of, and sends none of it on", function(sim, check)
	local crafters = {
		["tolen ash"] = { name = "Tolen Ash", professions = { Tailoring = { skill = 180, max = 225, recipes = { "Bolt of Linen Cloth", "Crimson Silk Robe" } } } },
		["brann oakheart"] = { name = "Brann Oakheart", professions = { Blacksmithing = { skill = 212, recipes = { "Copper Chain Boots", "Mithril Spurs" } } } },
		["odd one"] = { name = 42, professions = "none" },
		["odd two"] = { name = 42, professions = { Tailoring = { skill = 1, recipes = { "A Recipe Under No Name" } } } },
	}
	sim.addons["Song Sky"] = { kinfolk = { crafters = crafters } }
	local A = sim.client("Song Sky", { guild = GUILD })
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	local D = sim.client("Tolen Ash", { guild = GUILD })
	sim.items[2840], sim.items[2880] = "Copper Bar", "Weak Flux"
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 212, max = 225, recipes = {
		[3319] = { name = "Copper Chain Boots", mats = { { 2840, 8 }, { 2880, 2 } } },
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } },
	} }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	check(A.ns.Bridges.HasKinFolk() and #A.ns.Bridges.KinFolkCrafters() == 2, "KinFolk's profession lists are read, and an entry that is not one is passed over", #A.ns.Bridges.KinFolkCrafters())
	A:slash("/dw artisans")
	sim.advance(20)
	local found = A.ns.Artisans.Search("Crimson Silk")
	check(#found == 1 and found[1].borrowed == "KinFolk" and found[1].prof == "Tailoring" and found[1].crafters[1].name == "Tolen Ash",
		"a recipe only KinFolk knows of is found, with its crafter")
	local makers = A.ns.Artisans.Crafters(found[1])
	check(makers[1].via == "KinFolk" and makers[1].online, "marked as known through KinFolk")
	found = A.ns.Artisans.Search("Copper Chain Boots")
	check(#found == 1 and found[1].id == 3319 and #found[1].crafters == 1, "a recipe both know is one entry, and its crafter is named once", #found)
	found = A.ns.Artisans.Search("Mithril Spurs")
	check(#found == 1 and found[1].crafters[1].name == "Brann Oakheart" and found[1].crafters[1].via == "KinFolk", "a recipe KinFolk knows of a crafter that Dawnwatch has not read is added")
	A:type("recipe-search", "Crimson Silk")
	check(A:sees("Crimson Silk Robe") and A:sees("via KinFolk") and A:sees("Materials not known yet: ask the crafter."), "the page shows it, and says its materials are not known")
	A:click("Request")
	check(A.ns.Hub.Current() == "requests" and A:box("request-item"):GetText() == "Crimson Silk Robe" and A:box("request-target"):GetText() == "Tolen Ash", "it can be asked for like any other")
	A:slash("/dw coverage")
	check(#A.ns.Coverage.Professions() == 2 and #A.errors == 0, "Coverage counts what KinFolk knows, and nothing breaks for want of a recipe number", #A.ns.Coverage.Professions())
	-- the player's own book lists two recipes as not learned : KinFolk knows a guildmate who makes one of them
	A.book = { open = true, id = 197, name = "Tailoring", skill = 60, max = 75, recipes = {
		[2963] = { name = "Bolt of Linen Cloth" },
		[8802] = { name = "Crimson Silk Robe", learned = false },
		[10025] = { name = "Shadoweave Mask", learned = false },
	} }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(3)
	local missing = A.ns.Coverage.Missing()
	check(#missing == 1 and missing[1].name == "Shadoweave Mask", "a recipe KinFolk knows a crafter for is not listed as learned by nobody", #missing)
	-- none of it travels
	local leaked = false
	for _, item in ipairs(A.sent) do if item.text:find("Crimson Silk", 1, true) or item.text:find("Mithril Spurs", 1, true) then leaked = true end end
	check(not leaked and #D.ns.Artisans.Search("Crimson Silk") == 0, "what was read from KinFolk is not sent : a guildmate without KinFolk does not get it from here")
	check(sim.addons["Song Sky"].kinfolk.crafters == crafters and #crafters["tolen ash"].professions.Tailoring.recipes == 2, "KinFolk's data is left exactly as it was")
	-- the switch
	A.ns.Store.Set("useKinFolk", false)
	check(#A.ns.Artisans.Search("Crimson Silk") == 0 and #A.ns.Artisans.Search("Copper Chain Boots") == 1, "with the setting off only Dawnwatch's own knowledge is listed")
	A.ns.Store.Set("useKinFolk", true)
	check(#A.ns.Artisans.Search("Crimson Silk") == 1, "and on again it is back")
	-- another guild's table, a layout that is not the one known
	sim.addons["Song Sky"].kinfolk = { guild = "Some Other Guild", crafters = crafters }
	A:reload()
	sim.advance(2)
	check(#A.ns.Bridges.KinFolkCrafters() == 0, "what KinFolk keeps for another guild is not used")
	sim.addons["Song Sky"].kinfolk = { malformed = true }
	A:reload()
	sim.advance(2)
	check(#A.ns.Bridges.KinFolkCrafters() == 0 and #A.ns.Artisans.Search("") >= 0 and #A.errors == 0, "saved data in another shape finds nothing and raises nothing")
	for _, client in ipairs({ A, B, D }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("DawnwatchAPI: other addons can read calls, the loot history and ranks, open a page and be told of changes, and can change nothing", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD })
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	A.rankIndex, B.rankIndex = 0, 3
	for _, client in ipairs({ A, B }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	local api = B.env.DawnwatchAPI
	check(type(api) == "table" and api.major == 1 and api.version >= 1 and api.addonVersion == B.ns.VERSION, "the interface says its version and the addon's")
	check(#api.GetRallies() == 0 and not api.IsOpen(), "with nothing going on it returns empty lists")
	local heard, broke = {}, 0
	api.RegisterCallback("TestAddon", "Dawnwatch_RallyChanged", function(event, rally) heard[#heard + 1] = { event, rally } end)
	api.RegisterCallback("Clumsy", "Dawnwatch_RallyChanged", function() broke = broke + 1 error("an error in someone else's addon") end)
	local ok = pcall(api.RegisterCallback, "TestAddon", "Dawnwatch_NoSuchThing", function() end)
	check(not ok, "asking for an event that does not exist is an error for the asker")
	local id = A.ns.Rally.Call({ site = A.ns.Geo.Here(), enemy = { name = "Grukk Skullsplitter", class = "ROGUE", level = 42 }, count = 2 })
	sim.advance(3)
	local rallies = api.GetRallies()
	check(#rallies == 1 and rallies[1].id == id and rallies[1].caller == "Song Sky" and rallies[1].state == "open" and rallies[1].map == 1434
		and rallies[1].enemy == "Grukk Skullsplitter" and rallies[1].enemies == 2 and #rallies[1].riders == 0, "a call is given with who, where, the enemy and its state")
	check(#heard >= 1 and heard[1][1] == "Dawnwatch_RallyChanged" and heard[1][2].id == id and broke >= 1,
		"a registered addon is told of it ; one whose callback raises does not stop Dawnwatch or the others", #heard .. " " .. broke)
	local theirs = #B.errors > 0
	for _, problem in ipairs(B.errors) do
		if not tostring(problem):find("someone else's addon", 1, true) then theirs = false end
	end
	check(theirs, "the error goes to the game's error handler, where that addon's author finds it")
	api.UnregisterCallback("Clumsy", "Dawnwatch_RallyChanged")
	for index = #B.errors, 1, -1 do table.remove(B.errors, index) end
	rallies[1].caller, rallies[1].state = "Someone Else", "secured"
	check(B.ns.Rally.Get(id).owner == "Song Sky" and api.GetRallies()[1].caller == "Song Sky", "what it returns is a copy : changing it changes nothing in Dawnwatch")
	B.ns.Rally.Respond(id, true)
	sim.advance(3)
	check(api.GetRallies()[1].riders[1] == "Brann Oakheart", "riders are listed")
	local told = #heard
	api.UnregisterCallback("TestAddon", "Dawnwatch_RallyChanged")
	A.ns.Rally.Secure(id)
	sim.advance(3)
	check(#heard == told and api.GetRallies()[1].state == "secured", "an addon that unregistered is told no more")
	-- soft reserves went in 0.31.0 : the old calls still answer, with nothing ; the loot history (version 2) instead
	local registered = pcall(api.RegisterCallback, "TestAddon", "Dawnwatch_ReservesChanged", function() end)
	check(registered and #api.GetReservers(19137) == 0 and #api.GetReservers() == 0, "the soft-reserve calls of version 1 still answer, with nothing")
	local changed = 0
	api.RegisterCallback("TestAddon", "Dawnwatch_LootChanged", function() changed = changed + 1 end)
	sim.items[19137] = "Onslaught Girdle"
	A.raidZone = "Molten Core"
	sim.gargulAward(A, { item = 19137, to = "Brann Oakheart", os = true }, { A, B })
	sim.advance(30)
	local history = api.GetLootHistory("Brann Oakheart")
	check(api.version >= 2 and #history == 1 and history[1].item == 19137 and history[1].offSpec and history[1].raid == "Molten Core"
		and #api.GetLootHistory(nil, 19137) == 1 and #api.GetLootHistory("Song Sky") == 0, "the guild's loot history can be read, by guildmate or item")
	check(changed >= 1, "and its changes are told", changed)
	check(api.IsOfficer("Song Sky") and not api.IsOfficer("Brann Oakheart") and api.HasDawnwatch("Song Sky") and not api.HasDawnwatch("Nobody Here") and not api.IsOfficer(nil),
		"ranks and who runs Dawnwatch can be asked")
	check(api.Open("muster") and api.IsOpen() and B.ns.Hub.Current() == "muster", "a page can be opened")
	check(not api.Open("officers") and not api.Open("no such page") and not api.Open(nil), "but not one the player may not see, or one that is not there")
	local before = #B.sent
	for name, value in pairs(api) do
		if type(value) == "function" and name ~= "RegisterCallback" and name ~= "UnregisterCallback" then pcall(value) pcall(value, "x") pcall(value, 5, 5) end
	end
	sim.advance(3)
	check(#B.sent == before and #B.errors == 0, "nothing in it sends anything, whatever it is called with")
	for _, client in ipairs({ A, B }) do check(#client.errors == 0, client.name .. " raised no error") end
end)
