-- Still more scenarios for Dawnwatch : what the client forbids in a fight, a guild name that arrives late,
-- and the receipts that tell a caller the call got through. Joined to scenarios.lua by run.py.

scenario("in a fight: the map is never forced open, the pin and waypoint are still placed, and the game's own link opens it", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.4523, 0.6101)
	B:moveTo(1431, 0.3, 0.3)
	B.combat = true
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(1.5)
	check(B.ns.Alert.Shown() == id, "the banner shows in a fight")
	B:click("Show on Map")
	check((B.blocked or 0) == 0, "the addon does not ask the game to open the map in a fight (the game would refuse and say so)", B.blocked)
	check(not B.worldMap:IsShown(), "so the map stays closed")
	check(B.waypoint ~= nil and B.waypoint.uiMapID == 1434 and math.abs(B.waypoint.position.x - 0.4523) < 0.0001, "the game's waypoint is set all the same")
	check(B:said("The game does not let an addon open the map in a fight: press M"), "and the player is told to press M")
	-- the player presses M : the map opens where the player is, and Dawnwatch's pin is on the call's zone
	B.openMapByGame(1445)
	check(B.ns.Pins.shown["rally:" .. id] == nil, "on the map of a zone on another continent there is no pin")
	B.env.WorldMapFrame:SetMapID(1434)
	local pin = B.ns.Pins.shown["rally:" .. id]
	check(pin ~= nil and math.abs(pin.x - 0.4523) < 0.0001, "on the call's zone map Dawnwatch's pin stands at the call")
	-- on the continent's map the same place is found through the world position
	B.env.WorldMapFrame:SetMapID(1415)
	local frame
	for _, widget in ipairs(B.widgets) do
		if widget._kind == "Button" and rawget(widget, "pin") and widget.pin.key == "rally:" .. id and sim.visible(widget) then frame = widget end
	end
	local point = frame and frame._points.CENTER
	check(point ~= nil and math.abs(point[2] - 1000 * 0.4721) < 1 and math.abs(point[3] + 667 * 0.8368) < 1, "and on the continent's map it stands at the same place in the world", point and (point[2] .. ", " .. point[3]))
	-- with the map already open, Show on Map may switch it to the right zone even in a fight
	B.env.WorldMapFrame:SetMapID(1431)
	B:click("Show on Map")
	check(B.viewedMap == 1434 and (B.blocked or 0) == 0, "an open map is switched to the call's zone without asking the game to open anything")
	B.worldMap:Hide()
	-- the chat line carries the game's own map-pin link, which the game opens itself
	local link
	for _, line in ipairs(B.chat) do
		local found = line:match("|H(worldmap:%d+:%d+:%d+)|h")
		if found then link = found end
	end
	check(link == "worldmap:1434:4523:6101", "the chat line carries the game's own map-pin link to the place", tostring(link))
	B:link(link)
	check(B.worldMap:IsShown() and B.viewedMap == 1434, "clicking it opens the map in a fight, since the game does that itself")
	-- the link is written after the client's own pattern : the waypoint is touched once, not for every call
	local sets = B.waypointSets
	A.ns.Rally.Secure(id)
	sim.advance(30)
	local second = A.ns.Rally.Call(Draft(A))
	sim.advance(1.5)
	check(B.waypointSets == sets, "a second incoming call does not touch the player's waypoint", B.waypointSets - sets)
	local count = 0
	for _, line in ipairs(B.chat) do
		if line:find("|Hworldmap:1434:4523:6101|h", 1, true) then count = count + 1 end
	end
	check(count >= 2, "and still carries a map-pin link")
	-- a map that takes no waypoint : no link, the place in words, Dawnwatch's own pin still there
	local C = sim.client("Mira Vale", { guild = GUILD })
	C.noWaypoints = true
	sim.advance(30)
	A.ns.Rally.Secure(second)
	sim.advance(30)
	local third = A.ns.Rally.Call(Draft(A))
	sim.advance(1.5)
	local result = C.ns.Rally.Show(third)
	check(result.opened and not result.waypoint and C.ns.Pins.shown["rally:" .. third] ~= nil, "where the game takes no waypoint, Dawnwatch's own pin still marks the place on the map")
	local linked = false
	for _, line in ipairs(C.chat) do if line:find("|Hworldmap:", 1, true) then linked = true end end
	check(not linked, "and no map-pin link is offered there")
	-- a map this client does not have
	local P = C.ns.Protocol
	local odd = P.MakeId("Song Sky", math.floor(sim.server) + 5, 99)
	A.ns.Rally.Secure(third)
	sim.advance(2)
	C:hear("Song Sky", P.Encode("R", { id = odd, rev = math.floor(sim.server) + 5, status = "O", created = math.floor(sim.server) + 5, ttl = 900, map = 4242, x = 0.25, y = 0.75 }))
	result = C.ns.Rally.Show(odd)
	check(not result.known and not result.opened and not result.pin, "a call on a map this client lacks cannot be pinned")
	check(C:said("This client does not know that map. The call is at Map 4242 25.0, 75.0."), "and the zone number and coordinates are told instead", C.chat[#C.chat])
end)

scenario("start-up: a guild name that arrives late, and a caller is told the call got through", function(sim, check)
	local late = sim.client("Song Sky", { guild = GUILD, guildLate = true, rosterLoaded = false })
	check(late.ns.Guild() == nil and not late.ns.IsReady(), "at login the game has not said which guild the character is in")
	sim.advance(6)
	check(late.ns.Guild() == GUILD and late.ns.IsReady(), "Dawnwatch asks for the roster and starts once the guild is known")
	check(late.ns.Rally.Call({ site = late.ns.Geo.Here() }) ~= nil, "and can call")

	-- eight guildmates hear a call : a few say so, not all of them
	local names = { "Aldric One", "Bera Two", "Corin Three", "Dalla Four", "Edric Five", "Fenna Six", "Garth Seven", "Hilde Eight" }
	local others = {}
	for index, name in ipairs(names) do others[index] = sim.client(name, { guild = GUILD }) end
	sim.advance(60)
	late.ns.Rally.Secure(late.ns.Rally.Mine().id)
	sim.advance(30)
	local mark = #sim.log
	local id = late.ns.Rally.Call({ site = late.ns.Geo.Here() })
	sim.advance(12)
	local receipts = 0
	for index = mark + 1, #sim.log do
		if sim.log[index].text:find("^1%^K%^") then receipts = receipts + 1 end
	end
	check(receipts >= 3 and receipts <= 6, "of eight guildmates who heard the call, a handful send a receipt", receipts)
	local heard = 0
	for _ in pairs(late.ns.Rally.Get(id).heard) do heard = heard + 1 end
	check(heard == receipts, "the caller counts them", heard)
	check(late.ns.Comms.reach ~= nil, "and knows the guild link works")
	late:slash("/dw muster")
	check(late:sees("Reached the guild:"), "the Muster board tells the caller the call reached the guild")
	check(late:sees("Guild link:"), "and the hub's footer names who heard last")
	-- a call nobody hears says so
	local alone = sim.client("Lone Caller", { guild = "Empty Guild" })
	sim.advance(30)
	local own = alone.ns.Rally.Call({ site = alone.ns.Geo.Here() })
	sim.advance(8)
	alone:slash("/dw muster")
	check(alone:sees("Sent. No guildmate has confirmed it yet."), "a call that nobody confirmed says so", tostring(own))
	-- a caller whose messages the game swallows (accepted, never delivered) sees the same
	local mute = sim.client("Mute Caller", { guild = GUILD })
	sim.advance(30)
	mute.swallowed = true
	local lost = mute.ns.Rally.Call({ site = mute.ns.Geo.Here() })
	sim.advance(8)
	check(others[1].ns.Rally.Get(lost) == nil, "(the swallowed call reaches nobody)")
	check(mute.ns.Rally.Get(lost).delivered ~= true and next(mute.ns.Rally.Get(lost).heard) == nil, "a call the game accepted and never delivered is not shown as confirmed")
end)

scenario("beside other addons: Dawnwatch adds only its own names to the game's globals", function(sim, check)
	local A, B = Guild(sim, 2)
	-- use everything once : windows are built when first opened, and a stray global would be written then
	A:moveTo(1434, 0.45, 0.61)
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde" })
	A:slash("/dw")
	for _, tab in ipairs({ "muster", "watch", "roster", "artisans", "board", "camps", "settings", "home" }) do A:slash("/dw " .. tab) end
	A:slash("/dw rally")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	B:click("Show on Map")
	B:click("Ride to Aid")
	A:slash("/dw camp")
	A:slash("/dw test")
	A:slash("/dw diag")
	A:die()
	sim.advance(20)
	local allowed = { DawnwatchDB = true, DawnwatchCharDB = true, DawnwatchHub = true, DawnwatchDraft = true, DawnwatchAlert = true,
		DawnwatchOffer = true, DawnwatchCamp = true, DawnwatchMinimapButton = true, SLASH_DAWNWATCH1 = true, SLASH_DAWNWATCH2 = true,
		Dawnwatch_OnAddonCompartmentClick = true, DawnwatchAPI = true, DawnwatchScanner = true,
		DawnwatchKeyButton = true } -- (0.19.0 : the button the J key clicks ; a key binding names a button by its global name)
	local stray = {}
	for _, client in ipairs({ A, B }) do
		for key in pairs(client.env) do
			if not client.baseline[key] and not allowed[key] then stray[#stray + 1] = tostring(key) end
		end
	end
	table.sort(stray)
	check(#stray == 0, "no global but the addon's own saved data, windows and slash command", table.concat(stray, ", "))
	check(A.env.SlashCmdList.DAWNWATCH ~= nil and A.env.SLASH_DAWNWATCH1 == "/dw", "/dw is registered the way the game expects")
end)
