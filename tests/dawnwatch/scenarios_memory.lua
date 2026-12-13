-- Scenarios for 0.31.0's memory work (the user, 2026-12-10 : "why is the dawnwatch addon using so much memory").
-- Measured in the mock with the user's saved data and a guild of 141 : the achievements check made about 730 KB of
-- garbage on every roster update (a sorted list of professions built for each member and each profession), the
-- Crafters page rebuilt the guild's whole recipe list on every roster update, and every recipe and the Gear Guide
-- (about 4.8 MB) were loaded at login for everyone. Joined to scenarios.lua by run.py.

local function Smith(sim, client, skill)
	sim.items[3860], sim.items[4306] = "Mithril Bar", "Silk Cloth"
	client.book = { open = true, id = 164, name = "Blacksmithing", skill = skill or 212, max = 300, recipes = {
		[9950] = { name = "Mithril Spurs", mats = { { 3860, 4 } } },
		[9954] = { name = "Heavy Mithril Gauntlet", mats = { { 3860, 8 }, { 4306, 4 } } },
	} }
	client:fire("TRADE_SKILL_SHOW")
end

scenario("memory: Dawnwatch_Data is loaded only when a page needs it, once, and leaves no global behind", function(sim, check)
	local A, B = Guild(sim, 2)
	Smith(sim, B)
	sim.advance(60)
	for _ = 1, 3 do
		A:fire("GUILD_ROSTER_UPDATE", false)
		sim.advance(30)
	end
	check(not A.dataLoaded and not B.dataLoaded, "after login, hellos, recipe lists and roster updates, nobody has loaded the data addon",
		tostring(A.dataLoads) .. " " .. tostring(B.dataLoads))
	check(A.ns.Data == nil or (A.ns.Data.RECIPES == nil and A.ns.Data.GEARGUIDE == nil), "neither big table is held")
	A:slash("/dw")
	A:slash("/dw roster")
	A:slash("/dw achievements")
	sim.advance(2)
	check(not A.dataLoaded, "the window, the roster and the achievements do not load it")
	A:slash("/dw guide")
	sim.advance(1)
	check(A.dataLoaded and A.dataLoads == 1, "the Gear Guide loads it", tostring(A.dataLoads))
	check(A.env.DawnwatchData == nil, "the global it was handed over in is cleared at once")
	check(A.ns.Guide.Loaded() and #A.ns.Guide.SpecsOf("DRUID") > 0, "the guide's data is there, indexed")
	check(A.ns.Compat.BigData("RECIPES") ~= nil, "the recipe list came with it")
	A:slash("/dw crafters")
	sim.advance(1)
	A:click("Show unlearned")
	sim.advance(1)
	check(A.dataLoads == 1, "it is loaded once, whatever asks for it again", tostring(A.dataLoads))
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("memory: without the data addon, the Gear Guide and Show unlearned say so and nothing breaks", function(sim, check)
	local A, B = Guild(sim, 2)
	A.noDataAddon = true
	Smith(sim, B)
	sim.advance(60)
	A:slash("/dw guide")
	sim.advance(1)
	check(not A.dataLoaded and not A.ns.Guide.Loaded(), "the guide has no data")
	check(A:sees("Dawnwatch Data addon is not installed"), "the page says what is missing")
	check(A.ns.Guide.Describe():find("Dawnwatch_Data addon is missing", 1, true) ~= nil, "/dw diag says it too")
	A:slash("/dw crafters")
	sim.advance(1)
	A:click("Show unlearned")
	sim.advance(1)
	check(A.ns.Artisans.RecipeName(9950) == "Mithril Spurs", "a guildmate's recipe keeps its name")
	A:slash("/dw diag")
	check(A.dataAsks == 1, "the game is asked for the missing addon once, not on every page drawn", tostring(A.dataAsks))
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("memory: the achievements check builds no lists of professions, and reads the same skills", function(sim, check)
	local A, B, C = Guild(sim, 3)
	Smith(sim, B, 300)
	Smith(sim, C, 150)
	sim.advance(45)
	A:slash("/dw crafters") -- guildmates' lists are asked for when the page is opened
	sim.advance(30)
	A:slash("/dw")
	local Art, Ach = A.ns.Artisans, A.ns.Achievements
	-- what the old way read : the first of the member's sorted professions that is the line or has its name
	local same, compared = true, 0
	for _, member in ipairs(A.ns.Roster.List()) do
		for line, row in pairs(Ach.LINES) do
			local old
			for _, prof in ipairs((Art.ProfessionsOf(member.name))) do
				if prof.id == line or prof.name == row[1] then
					old = prof.skill > 0 and prof.skill or nil
					break
				end
			end
			compared = compared + 1
			if Art.MemberSkill(member.name, line, row[1]) ~= old then same = false end
		end
	end
	check(same and compared > 0, "a member's skill by line or by name is what the sorted list gave", compared)
	check(Art.MemberSkill("Brann Oakheart", 164, "Blacksmithing") == 300 and Art.MemberSkill("Mira Vale", 164, "Blacksmithing") == 150,
		"the crafters' skills are read from their recipe lists")
	local calls = 0
	local was = Art.ProfessionsOf
	Art.ProfessionsOf = function(...)
		calls = calls + 1
		return was(...)
	end
	Ach.Check()
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(5)
	Art.ProfessionsOf = was
	check(calls == 0, "a check and a roster update build no list of professions", calls)
end)

scenario("memory: a roster update does not rebuild the guild's recipe list ; a new recipe list does", function(sim, check)
	local A, B = Guild(sim, 2)
	Smith(sim, B)
	sim.advance(45)
	A:slash("/dw crafters")
	sim.advance(30)
	local Art = A.ns.Artisans
	check(#Art.Search("Mithril Spurs") == 1, "the guild's recipe is listed")
	local named = 0
	local was = Art.RecipeName
	Art.RecipeName = function(...)
		named = named + 1
		return was(...)
	end
	sim.advance(1)
	named = 0
	for _ = 1, 3 do
		A:fire("GUILD_ROSTER_UPDATE", false)
		sim.advance(2)
	end
	Art.Totals()
	check(named == 0, "three roster updates with the Crafters page open name no recipe again (the list is kept)", named)
	B.book.recipes[9951] = { name = "Mithril Shield Spike", mats = { { 3860, 4 } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(60)
	Art.RecipeName = was
	check(#Art.Search("Mithril Shield Spike") == 1, "a guildmate's new recipe still arrives in the list", #Art.Search("Mithril Shield Spike"))
end)
