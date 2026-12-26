-- Scenarios for 0.43.0, levelling speedruns by time played (the user, 2026-12-19 : "speedrunning leaderboards based on
-- user's /played"). mock_played.lua answers RequestTimePlayed. Joined to scenarios.lua by run.py. Every name is invented.

local function Said(client, text)
	local count = 0
	for _, line in ipairs(client.chat) do
		if line:find(text, 1, true) then count = count + 1 end
	end
	return count
end

scenario("speedruns 0.43.0: times read at each level, the game's line kept quiet, shared only when ticked, the boards", function(sim, check)
	local A, B, C = Guild(sim, 3)
	sim.advance(20)
	-- Song Sky (level 40 by the mock) : first seen at 40, 5 hours played, 20 minutes at this level
	local own = A.ns.Store.CharPart("played")
	check(A.playedAsked >= 1 and own.total and own.level == 40, "after login Dawnwatch asks the game for the time played", A.playedAsked)
	check(own.splits[40] == own.total - own.atLevel and own.first == 40, "the time at 40 is exact : the total less the time at this level")
	check(Said(A, "Total time played") == 0, "the game's line stays out of the chat for Dawnwatch's own question")
	check(A.env.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"), "and the chat listens again after it")
	A.env.RequestTimePlayed()
	sim.advance(1)
	check(Said(A, "Total time played") == 1, "a /played the player types shows as always")

	-- levelling : each level up is read
	sim.advance(600)
	A.levelUp(41)
	sim.advance(5)
	check(own.level == 41 and own.splits[41] and own.splits[41] > own.splits[40], "a level up : the time at the new level", own.splits[41])
	check(Said(A, "Total time played") == 1, "still quiet")

	-- not shared until ticked
	sim.advance(60)
	check(B.ns.Speedrun.Board("now")[1] == nil, "nothing told while \"Share my levelling times\" is off")
	A.ns.Store.Set("sharePlayed", true)
	sim.advance(30)
	local now = B.ns.Speedrun.Board("now")
	check(now[1] and now[1].name == "Song Sky" and now[1].level == 41 and now[1].first == 40, "ticked : the guild hears it ; levelling now, seen from level 40")

	-- a fresh character levelled from 1 : the boards to 10 and to 60
	local fresh = sim.client("Rook Ember", { guild = GUILD, class = "ROGUE", level = 1 })
	fresh.played, fresh.levelTime = 30, 30
	fresh:reload()
	sim.advance(20)
	fresh.ns.Store.Set("sharePlayed", true)
	local mine = fresh.ns.Store.CharPart("played")
	check(mine.born and mine.splits[1] == 0, "first seen at level 1 : a fresh run")
	for level = 2, 10 do
		sim.advance(1200)
		fresh.levelUp(level)
		sim.advance(5)
	end
	check(mine.splits[10] and mine.splits[10] > 9 * 1200 and mine.splits[10] < 9 * 1300, "the time to 10", mine.splits[10])
	sim.advance(60)
	local to10 = C.ns.Speedrun.Board("to10")
	check(#to10 == 1 and to10[1].name == "Rook Ember", "the board to 10 : only the run that was read at 10")
	check(C.ns.Speedrun.Board("to10", "ROGUE")[1] ~= nil and C.ns.Speedrun.Board("to10", "MAGE")[1] == nil, "by class")
	check(#C.ns.Speedrun.Board("to60") == 0, "nobody to 60 yet")

	-- the page
	C:slash("/dw speedruns")
	sim.advance(1)
	check(C.ns.Hub.Current() == "speedruns" and C:sees("Speedruns") and C:sees("Everyone"), "/dw speedruns opens the page")
	C:click("Everyone  v")
	C:click("Fastest to 60")
	check(C:sees("Nobody has a time for this yet"), "an empty board says why")
	C.ns.Hub.Refresh("speedruns")
	A:slash("/dw speedruns")
	sim.advance(1)
	check(A:sees("Yours: level 41"), "the player's own times on the page")
	check(A.ns.Speedrun.Describe():find("shared", 1, true) ~= nil, "/dw diag", A.ns.Speedrun.Describe())
end)

scenario("speedruns 0.43.0: a season holds only fresh runs ; officers start and end it ; bad times are refused", function(sim, check)
	local A, B = Guild(sim, 2)
	A.rankIndex = 0
	for _, client in ipairs({ A, B }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	check(B.ns.Speedrun.StartSeason("Winter") == nil, "a member cannot start a season")
	check(A.ns.Speedrun.StartSeason("Winter") == true, "an officer starts one")
	sim.advance(30)
	local season = B.ns.Speedrun.Season()
	check(season and season.name == "Winter" and not season.to, "the guild hears the season")
	-- A (level 40, not fresh) is not in it ; a fresh character is
	A.ns.Store.Set("sharePlayed", true)
	local fresh = sim.client("Rook Ember", { guild = GUILD, class = "ROGUE", level = 1 })
	fresh.played, fresh.levelTime = 10, 10
	fresh:reload()
	sim.advance(20)
	fresh.ns.Store.Set("sharePlayed", true)
	for level = 2, 10 do
		sim.advance(900)
		fresh.levelUp(level)
		sim.advance(5)
	end
	sim.advance(60)
	check(#B.ns.Speedrun.Board("to10", nil, true) == 1 and #B.ns.Speedrun.Board("to40", nil, false) == 2 and #B.ns.Speedrun.Board("to40", nil, true) == 0,
		"the season's boards hold the fresh run only (all time : Song Sky, and B's own unshared line)", #B.ns.Speedrun.Board("to10", nil, true) .. " " .. #B.ns.Speedrun.Board("to40", nil, false) .. " " .. #B.ns.Speedrun.Board("to40", nil, true))
	check(A.ns.Speedrun.EndSeason() == true, "the officer ends it")
	sim.advance(30)
	check(B.ns.Speedrun.Season().to ~= nil, "ended for the guild too")
	B:slash("/dw speedruns")
	sim.advance(1)
	check(B:sees("Winter") and B:sees("ended") and B:button("Start a Season") == nil, "the page tells the season ; a member has no season buttons")

	-- times that cannot be are refused : Song Sky's own Dawnwatch would never send one beyond the total
	local bad = B.ns.Protocol.Encode("TP", { lv = 30, total = 100, splits = "10:500" })
	check(bad ~= nil, "a message with a time beyond the total encodes")
	B.ns.Comms.Receive(bad, "Song Sky")
	local taken = false
	for _, row in ipairs(B.ns.Speedrun.Board("to10")) do
		if row.name == "Song Sky" then taken = true end
	end
	check(not taken and B.ns.Speedrun.Board("to40")[1] ~= nil, "a time beyond the total is refused ; what was heard before stays")
end)
