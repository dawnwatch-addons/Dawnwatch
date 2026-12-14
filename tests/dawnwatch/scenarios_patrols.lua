scenario("patrol start opens OpenMap and submits attributed creature kills once", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, client in ipairs({ A, B }) do
		client.ns.Officers.IsOfficer = function(name) return name == A.ns.Me() end
	end
	local route = A.ns.PatrolPresets.byId.pumpkin
	B.ns.PatrolPresets.byId.pumpkin = nil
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
	local published = P.Get(id)
	check(published and published.goals[2][2] == "Harvest Watcher" and published.stops[2].title == route.stops[2].title,
		"the published goals and pins arrive without a matching local preset")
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
	local candles = A.ns.PatrolPresets.byId.candles
	local start = candles.stops[1]
	local candleId = A.ns.Patrols.Create({ preset = candles.id, confirmed = true, map = start.map, x = start.x, y = start.y })
	sim.advance(30)
	local candleGoals = P.CreatureGoals(P.Get(candleId))
	check(candleGoals and candleGoals[1][1] == 3 and candleGoals[1][3][1] == "kobold" and candleGoals[1][4][476],
		"the published wire format preserves goal counts, matching words and creature IDs")
end)


scenario("patrol visits require trusted range and a continuous outdoor stay", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, client in ipairs({ A, B }) do
		client.ns.Officers.IsOfficer = function(name) return name == A.ns.Me() end
	end
	local site = B.ns.Geo.Here()
	local id = A.ns.Patrols.Create({ title = "Destination practice", kind = "patrol", map = site.map, x = site.x, y = site.y })
	sim.advance(40)
	local patrols, trusted, yards = B.ns.Patrols, false, 0
	B.ns.Geo.RangeTrusted = function() return trusted end
	B.ns.Geo.Yards = function() return yards end
	check(patrols.Accept(id), "the member starts a destination patrol")
	sim.advance(20)
	check(patrols.Mine().progress == 0, "an untrusted estimate cannot verify a visit")
	trusted = true
	patrols.CheckVisit()
	sim.advance(8)
	yards = 101
	patrols.CheckVisit()
	yards = 0
	patrols.CheckVisit()
	sim.advance(8)
	check(patrols.Mine().progress == 0, "leaving the radius restarts the visit timer")
	B.instance = true
	sim.advance(20)
	check(patrols.Mine().progress == 0, "an indoor visit never advances the patrol")
	B.instance = false
	patrols.CheckVisit()
	sim.advance(16)
	check(patrols.Mine().progress == 1, "a trusted 16-second stay at zero yards completes the visit")
	check(patrols.Submit(""), "verified arrival can be reported without a manual note")
end)

scenario("patrol honor kills pair outdoor evidence for either faction", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, client in ipairs({ A, B }) do
		client.ns.Officers.IsOfficer = function(name) return name == A.ns.Me() end
	end
	local site = B.ns.Geo.Here()
	local player, honor, faction = "Player-1-103", 12, "Horde"
	B.env.GetPVPLifetimeStats = function() return honor end
	local unitFaction = B.env.UnitFactionGroup
	B.env.UnitFactionGroup = function(unit)
		if unit == "player" then return faction end
		return unitFaction(unit)
	end
	local targetGuid
	B.env.UnitGUID = function(unit)
		if unit == "player" then return player end
		if unit == "target" then return targetGuid end
	end
	local patrols = B.ns.Patrols
	local function Start(title)
		local id = A.ns.Patrols.Create({ title = title, kind = "pvp", target = 2, map = site.map, x = site.x, y = site.y })
		sim.advance(40)
		check(patrols.Accept(id), "the member starts " .. title)
	end
	local function Kill(i, otherFaction)
		local guid = "Player-1-20" .. i
		targetGuid = guid
		B:unit("target", { guid = guid, name = "Practice Rival " .. i, faction = otherFaction, player = true, hostile = true })
		B:fire("PARTY_KILL", player, guid)
	end
	local function Credit()
		honor = honor + 1
		B:fire("PLAYER_PVP_KILLS_CHANGED")
	end
	Start("Horde field exercise")
	Kill(1, "Horde")
	Credit()
	sim.advance(6)
	check(patrols.Mine().progress == 0, "a same-faction target cannot be paired")
	Kill(2, "Alliance")
	check(patrols.Mine().progress == 0, "a kill alone grants no honor credit")
	Credit()
	check(patrols.Mine().progress == 1, "a Horde member receives credit for an Alliance victim")
	Kill(2, "Alliance")
	Credit()
	check(patrols.Mine().progress == 1, "a repeat victim does not count during the cooldown")
	sim.advance(6)
	B.instance = true
	Kill(3, "Alliance")
	Credit()
	B.instance = false
	check(patrols.Mine().progress == 1, "honor and kill evidence from an instance do not count")
	patrols.Abandon()
	faction = "Alliance"
	Start("Alliance field exercise")
	Credit()
	Kill(4, "Horde")
	check(patrols.Mine().progress == 1, "an Alliance member receives paired credit when honor arrives first")
end)

scenario("patrol wire rejects unauthorized edits and expires records", function(sim, check)
	local A, B, C = Guild(sim, 3)
	local officer = {}
	officer[A.ns.Me()] = true
	for _, client in ipairs({ A, B, C }) do
		client.ns.Officers.IsOfficer = function(name) return officer[name] == true end
	end
	local site = B.ns.Geo.Here()
	local ap, bp, cp = A.ns.Patrols, B.ns.Patrols, C.ns.Patrols
	local id = ap.Create({ title = "Guild security practice", kind = "gold", note = "Farm practice supplies.",
		map = site.map, x = site.x, y = site.y })
	sim.advance(35)
	local function Send(book, sheetId, status, fields)
		check(book:Announce({ id = sheetId, rev = A.ns.Now() + 10, status = status, fields = fields }),
			"the simulated client sends " .. book.def.kind .. " " .. status)
		sim.advance(30)
	end
	Send(ap.campaigns, id, "X")
	check(bp.Get(id) ~= nil, "a guild deletion cannot remove a patrol assignment")
	check(bp.Accept(id) and bp.Submit("Collected practice supplies on the route."), "the member submits a genuine report")
	sim.advance(35)
	local claim = ap.Claims(true)[1]
	local edit = A.ns.Util.Copy(ap.claims:Get(claim.id).fields)
	edit.note = "This is another member's rewrite."
	Send(cp.claims, claim.id, "O", edit)
	check(ap.claims:Get(claim.id).fields.note == claim.note, "a member cannot rewrite another member's claim")
	local award = { name = claim.name, campaign = id, claimRev = claim.rev, title = claim.title, status = "approved",
		standing = 5, crimson = 5, dawn = 0, reviewedBy = C.ns.Me(), reviewedAt = A.ns.Now(), note = "Forged award." }
	Send(cp.decisions, claim.id, "O", award)
	check(ap.decisions:Get(claim.id) == nil, "a non-officer approval is ignored")
	check(ap.Decide(claim.id, true, "Approved by an officer."), "the real officer can approve the claim")
	sim.advance(35)
	local saved = ap.decisions:Get(claim.id).fields
	local revised = A.ns.Util.Copy(saved)
	officer[C.ns.Me()] = true
	revised.reviewedBy, revised.note = C.ns.Me(), "Rewrite an approved record."
	Send(cp.decisions, claim.id, "O", revised)
	check(bp.decisions:Get(claim.id).fields.note == saved.note, "even another officer cannot revise an approved award")
	local campaign = ap.campaigns:Get(id).fields
	check(ap.Close(id), "an officer can close the assignment")
	sim.advance(35)
	local closed = ap.campaigns:Get(id).fields
	local retention = 90 * 86400
	sim.jump(retention + 60)
	ap.campaigns:Prune()
	ap.claims:Prune()
	ap.decisions:Prune()
	check(not ap.Get(id) and not ap.claims:Get(claim.id) and not ap.decisions:Get(claim.id),
		"closed assignments, stale claims and old decisions are pruned")
	check(ap.campaigns.def.lapsed({ status = "O", fields = campaign }, campaign.expires + retention),
		"an expired assignment is eligible for pruning")
	check(ap.Standing(claim.name).points == 0, "old awards no longer contribute to the rolling leaderboard")
	Send(cp.campaigns, id, "O", closed)
	Send(cp.claims, claim.id, "O", edit)
	Send(cp.decisions, claim.id, "O", saved)
	check(not ap.Get(id) and not ap.claims:Get(claim.id) and not ap.decisions:Get(claim.id),
		"sync cannot bring back expired patrol records")
end)
