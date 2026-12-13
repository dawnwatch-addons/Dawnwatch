-- Scenarios for 0.18.4 : two bugs guildmates found in the game on 2026-11-24. Joined to scenarios.lua by run.py.
--   * "little pin deosnt go away after ending rally" : the game's own waypoint stayed on a call that had ended.
--   * "I went from herb and tailoring to mining and BS. Addon picked up my new ones but also kept the old".

local function MapLink(client)
	local link
	for _, line in ipairs(client.chat) do link = link or line:match("|H(worldmap:[^|]+)|h") end
	return link
end

scenario("waypoint: the game's map pin goes when the call it points at ends, and only that one", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	A:moveTo(1434, 0.4523, 0.6101, "Nesingwary's Expedition")
	local id = A.ns.Rally.Call(Draft(A, { count = 1 }))
	sim.advance(1)
	-- B : Show on Map ; C : the map-pin link in the call's chat line (the game's own code sets the waypoint then)
	B.ns.Rally.Show(id)
	check(B.waypoint and B.waypoint.uiMapID == 1434, "Show on Map sets the game's waypoint")
	local link = MapLink(C)
	check(link ~= nil, "C's chat line has the map-pin link")
	C:link(link)
	check(C.waypoint and C.waypoint.uiMapID == 1434, "the link sets the game's waypoint too")
	check(A.ns.Rally.Secure(id), "the caller marks the area secured")
	sim.advance(1.5)
	check(B.waypoint == nil and C.waypoint == nil, "the game's waypoint is gone for both once the call is secured")

	-- a call that runs out : the same ; a waypoint the player set elsewhere stays
	C:moveTo(1434, 0.30, 0.35)
	local other = C.ns.Rally.Call(Draft(C, { count = 1 }))
	sim.advance(1)
	D.ns.Rally.Show(other)
	-- B's own waypoint on the same map, elsewhere ; A's on another map, at the same numbers
	B.env.C_Map.SetUserWaypoint(B.env.UiMapPoint.CreateFromCoordinates(1434, 0.8, 0.8))
	A.env.C_Map.SetUserWaypoint(A.env.UiMapPoint.CreateFromCoordinates(1431, 0.30, 0.35))
	check(D.waypoint and D.waypoint.uiMapID == 1434, "D follows the second call")
	sim.advance(C.ns.Rally.Get(other).ttl + 10)
	check(D.ns.Rally.State(D.ns.Rally.Get(other)) == "expired" and D.waypoint == nil, "a call that runs out takes the waypoint with it")
	check(B.waypoint and B.waypoint.uiMapID == 1434 and math.abs(B.waypoint.position.x - 0.8) < 0.001, "a waypoint the player set elsewhere on that map stays")
	check(A.waypoint and A.waypoint.uiMapID == 1431, "and one on another map, at the same numbers")

	-- the game puts a waypoint back at login on a call that ended meanwhile : it is taken away
	D.env.C_Map.SetUserWaypoint(D.env.UiMapPoint.CreateFromCoordinates(1434, 0.30, 0.35))
	D:reload()
	B:reload()
	sim.advance(1)
	check(D.waypoint == nil, "after a reload, a waypoint left on an ended call is taken away at once")
	check(B.waypoint ~= nil, "(a waypoint elsewhere lives through a reload)")
	D.env.C_Map.SetUserWaypoint(D.env.UiMapPoint.CreateFromCoordinates(1434, 0.30, 0.35))
	sim.advance(20)
	check(D.waypoint == nil, "and again when the game puts it back a little later")

	-- a camp shown on the map and packed up : the same
	A:moveTo(1434, 0.62, 0.21)
	A.ns.Camps.Report({ tier = 1, site = { map = 1434, x = 0.62, y = 0.21 } })
	sim.advance(2)
	local camp = B.ns.Camps.List()[1]
	check(camp ~= nil, "A's camp is on B's map")
	B.ns.Geo.Show(B.ns.Camps.Site(camp), "camp:" .. camp.id, "A's camp")
	check(B.waypoint and math.abs(B.waypoint.position.x - 0.62) < 0.001, "Show on Map points the game's waypoint at it")
	A.ns.Camps.PackUp(camp.id)
	sim.advance(2)
	check(B.waypoint == nil, "packing the camp up takes the waypoint away")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1] or D.errors[1])
end)

scenario("professions: one the character dropped goes from their list and from guildmates', by itself or by hand", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[4306], sim.items[2589], sim.items[3860] = "Silk Cloth", "Linen Cloth", "Mithril Bar"
	-- A : Herbalism and Tailoring, the tailoring book read
	A.skills = { [182] = { name = "Herbalism", rank = 150, max = 225 }, [197] = { name = "Tailoring", rank = 160, max = 225 }, [185] = { name = "Cooking", rank = 75, max = 150 } }
	A.book = { open = true, id = 197, name = "Tailoring", skill = 160, max = 225, recipes = {
		[2963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } } },
		[3865] = { name = "Bolt of Silk Cloth", mats = { { 4306, 4 } } },
	} }
	A:fire("TRADE_SKILL_SHOW")
	A:fire("SKILL_LINES_CHANGED")
	sim.advance(45)
	B:slash("/dw artisans")
	sim.advance(20)
	local function Has(client, who, prof)
		for _, entry in ipairs((client.ns.Artisans.ProfessionsOf(who))) do
			if entry.name == prof then return true end
		end
		return false
	end
	check(Has(A, "Song Sky", "Tailoring") and Has(B, "Song Sky", "Tailoring"), "Tailoring is A's, and B knows it")

	-- A unlearns both and takes up Mining and Blacksmithing
	A.skills = { [186] = { name = "Mining", rank = 1, max = 75 }, [164] = { name = "Blacksmithing", rank = 1, max = 75 }, [185] = { name = "Cooking", rank = 75, max = 150 } }
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 5, max = 75, recipes = { [2660] = { name = "Rough Sharpening Stone", mats = {} } } }
	A:fire("TRADE_SKILL_SHOW")
	A:fire("SKILL_LINES_CHANGED")
	sim.advance(10)
	A:fire("SKILL_LINES_CHANGED")
	sim.advance(5)
	check(Has(A, "Song Sky", "Tailoring"), "two looks at the skill lines within half a minute are not enough to forget a profession")
	sim.advance(60)
	check(not Has(A, "Song Sky", "Tailoring") and Has(A, "Song Sky", "Blacksmithing"), "a second look half a minute later : Tailoring is gone, Blacksmithing is there")
	check(A:said("Tailoring is no longer one of your professions"), "the player is told")
	sim.advance(40)
	check(not Has(B, "Song Sky", "Tailoring") and B.ns.Achievements.Skill("Song Sky", 197) == nil, "and the guildmate's list follows", B.ns.Achievements.Skill("Song Sky", 197))
	check(B.ns.Achievements.Skill("Song Sky", 182) == nil and B.ns.Achievements.Skill("Song Sky", 186) == 1, "Herbalism gone from the skills told, Mining there")
	local search = B.ns.Artisans.Search("Bolt of Silk")
	check(#search == 0 or #B.ns.Artisans.Crafters(search[1]) == 0, "nobody is found for a tailoring recipe now")

	-- the game says nothing about skills : nothing is forgotten
	A.book = { open = true, id = 197, name = "Tailoring", skill = 160, max = 225, recipes = { [2963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(5)
	A.skills = nil
	A:fire("SKILL_LINES_CHANGED")
	sim.advance(80)
	check(Has(A, "Song Sky", "Tailoring"), "a profession read back from its book stays while the skill lines say nothing")

	-- by hand : right-click it in Your Professions on Crafters ; or /dw forget
	A:slash("/dw crafters")
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.prof and widget.item.prof.name == "Tailoring" then row = widget end
	end
	check(row ~= nil, "Tailoring is in Your Professions")
	row:Click("RightButton")
	A:click("menu: I No Longer Have It")
	check(not Has(A, "Song Sky", "Tailoring") and A:said("Opening its book again reads it back"), "right-click, I No Longer Have It : off the list")
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(5)
	check(Has(A, "Song Sky", "Tailoring"), "opening its book reads it back")
	A:slash("/dw forget Tailoring")
	check(not Has(A, "Song Sky", "Tailoring") and A:said("Tailoring is off your list of professions"), "/dw forget takes it off")
	A:slash("/dw forget Alchemy")
	check(A:said("None of your professions read by Dawnwatch is called \"Alchemy\""), "and says so for one that is not there")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)
