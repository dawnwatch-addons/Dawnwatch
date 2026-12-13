scenario("patrol start opens OpenMap and submits attributed creature kills once", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, client in ipairs({ A, B }) do
		client.ns.Officers.IsOfficer = function(name) return name == A.ns.Me() end
	end
	local route = A.ns.PatrolPresets.byId.pumpkin
	local rally = route.stops[1]
	sim.maps[rally.map] = {name = route.zone, continent = 1, left = 0, top = 0, width = 3200, height = 2400}
	local id, why = A.ns.Patrols.Create({ preset = route.id, confirmed = true, map = rally.map, x = rally.x, y = rally.y })
	check(id ~= nil, "officer publishes a three-kill patrol", why)
	sim.advance(75)
	local pinView
	B.env.OpenMapAPI = {
		major = 1, IsStitched = function() return true end,
		WorldFromMap = function(_, x, y) return x, y end,
		MapFromWorld = function(_, x, y) return x, y end,
		ShowWorld = function(x, y) pinView = {x, y}; return true end,
	}
	local target
	local player = "Player-1-103"
	B.env.UnitGUID = function(unit)
		if unit == "player" then return player end
		if unit == "target" and target then return target.guid end
	end
	B:slash("/dw patrols")
	B:click("Start Patrol")
	local P = B.ns.Patrols
	check(P.Mine() and P.Mine().campaign.id == id, "start accepts the selected patrol")
	check(pinView and pinView[1] == rally.x and pinView[2] == rally.y and B.ns.Pins.shown["patrol:" .. id .. ":1"],
		"start opens the existing OpenMap rally pin")
	check(B:button("Record stop") == nil and B:button("Report Manually") ~= nil, "tracking view keeps the manual report optional")
	B:click("Show Objective on Map")
	local stop = route.stops[2]
	check(pinView and pinView[1] == stop.x and pinView[2] == stop.y, "objective button glides to the existing creature pin")

	local function Kill(id, name, attacker)
		target = {guid = "Creature-0-1-2-3-100-" .. id, name = name, player = false, hostile = true}
		B:unit("target", target)
		B:fire("PARTY_KILL", attacker or player, target.guid)
	end
	B:moveTo(1429, stop.x, stop.y)
	Kill("1", "Defias Trapper")
	check(P.Mine().progress == 0, "a kill in another zone is ignored")
	B:moveTo(stop.map, stop.x, stop.y)
	Kill("2", "Defias Trapper", "Player-1-999")
	Kill("3", "Benny Blaanco")
	check(P.Mine().progress == 0, "unattributed kills and unrelated targets are ignored")
	B:fire("PARTY_KILL", player, sim.secret("string"))
	check(P.Mine().progress == 0, "secret combat GUIDs are ignored")
	Kill("4", "Defias Trapper")
	B:fire("PARTY_KILL", player, target.guid)
	check(P.Mine().progress == 1, "repeated combat events count only once")
	Kill("5", "Defias Smuggler")
	Kill("6", "Defias Trapper")
	check(P.Mine().progress == 2 and not P.Mine().submitted, "extra Defias kills cannot replace the Watcher")
	Kill("7", "Harvest Watcher")
	check(P.Mine().progress == 3 and P.Mine().submitted, "last required kill submits automatically")
	B:fire("PARTY_KILL", player, target.guid)
	sim.advance(75)
	local reports = A.ns.Patrols.Claims(true)
	check(#reports == 1 and reports[1].verified and reports[1].progress == 3
		and reports[1].evidence:find("Harvest Watcher 1/1", 1, true), "officer receives one verified kill report")
	check(A.ns.Patrols.Standing(B.ns.Me()).points == 0, "automatic reporting does not approve points")
end)
