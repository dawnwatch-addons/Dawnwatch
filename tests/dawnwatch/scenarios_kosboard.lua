-- Scenarios for the kill-on-sight board (0.44.0) : points for a kill on a guildmate's mark, fewer on the killer's own
-- (or an alt's), the same enemy once an hour, alts counted with their main, what a guildmate hears, and what the board
-- refuses. Joined to scenarios.lua by run.py. The stand-ins are mock_spy.lua's.

local function Foe(client, first, surname)
	client:unit("target", { name = first, surname = surname, class = "ROGUE", level = 41, hostile = true, faction = "Horde" })
end

-- The client fights the enemy and sees them fall : a win, as Features\Spy.lua counts it.
local function Kill(sim, client, first, surname)
	Foe(client, first, surname)
	client.combat = true
	client:fire("PLAYER_REGEN_DISABLED")
	client:fire("PLAYER_SWING", 2.0, 0)
	sim.advance(2)
	client.units.target.dead = true
	sim.advance(2)
	client.combat = false
	client:fire("PLAYER_REGEN_ENABLED")
	client:unit("target", nil)
	sim.advance(3)
end

local function Line(client, name)
	for _, line in ipairs(client.ns.KosBoard.Board()) do
		if line.name == name then return line end
	end
	return nil
end

local function Quiet(...)
	for _, client in ipairs({ ... }) do client.ns.Store.Set("spyTell", false) end
end

scenario("kosboard: a guildmate's mark scores full, the killer's own mark less, the same enemy once an hour", function(sim, check)
	local A, B, C = Guild(sim, 3)
	Quiet(A, B, C)
	for _, client in ipairs({ A, B, C }) do client:moveTo(1434, 0.45, 0.61) end
	A.ns.Spy.Kos("Grukk Bloodtusk", "camps the bridge")
	sim.advance(3)
	check(#B.ns.Spy.GuildKos() == 1, "(the guild knows Song Sky's mark)")

	Kill(sim, B, "Grukk", "Bloodtusk")
	local kills, own, points = B.ns.KosBoard.Tally()
	check(kills == 1 and own == 0 and points == 3, "a kill on a guildmate's mark: 3 points", kills .. "/" .. own .. "/" .. points)
	check(B:said("Kill on sight:|r Grukk Bloodtusk, on Song Sky's list: 3 points (3 in all)."), "the killer is told whose mark it was and what it scored")
	check((B.ns.Watch.Get("Grukk Bloodtusk").wins or 0) == 1, "it is a win on the watch list as before")
	local line = Line(A, "Brann Oakheart")
	check(line ~= nil and line.points == 3 and line.kills == 1 and line.last == "Grukk Bloodtusk" and line.lastBy == "Song Sky", "the guild's boards have it", line and line.points)
	check(A:said("Guild|r: Brann Oakheart killed Grukk Bloodtusk (kill on sight, your list): 3 points."), "the marker hears of the kill on their mark")
	check(C:said("Guild|r: Brann Oakheart killed Grukk Bloodtusk (kill on sight, Song Sky's list): 3 points."), "and a guildmate hears whose list it was")

	-- the marker kills their own mark
	sim.advance(200)
	Kill(sim, A, "Grukk", "Bloodtusk")
	kills, own, points = A.ns.KosBoard.Tally()
	check(kills == 1 and own == 1 and points == 1, "a kill on the killer's own mark: 1 point", kills .. "/" .. own .. "/" .. points)
	check(A:said("Kill on sight:|r Grukk Bloodtusk, on your own list: 1 point (1 in all). On a guildmate's list they are worth 3."), "the killer is told it was their own mark, and what another's is worth")
	check(B:said("Guild|r: Song Sky killed Grukk Bloodtusk (kill on sight, their own list): 1 point."), "guildmates hear it was the killer's own mark")

	-- again within the hour : a win, no points
	sim.advance(300)
	Kill(sim, A, "Grukk", "Bloodtusk")
	kills, own, points = A.ns.KosBoard.Tally()
	check(kills == 1 and points == 1, "the same enemy again within the hour scores nothing", kills .. "/" .. points)
	check(A:said("Grukk Bloodtusk scored for you less than 60 minutes ago, so this kill scores nothing."), "and the player is told why")
	check((A.ns.Watch.Get("Grukk Bloodtusk").wins or 0) == 2, "it still counts as a win")
	-- an hour on, they score again
	sim.jump(3600)
	sim.advance(5)
	Kill(sim, A, "Grukk", "Bloodtusk")
	kills, own, points = A.ns.KosBoard.Tally()
	check(kills == 2 and own == 2 and points == 2, "an hour later the same enemy scores again", kills .. "/" .. own .. "/" .. points)

	-- someone on nobody's list : a win, nothing on the board
	Kill(sim, C, "Morg", "Ironjaw")
	check(select(1, C.ns.KosBoard.Tally()) == 0 and not C:said("Kill on sight:|r Morg Ironjaw"), "an enemy on no list is no kill-on-sight kill")
	check((C.ns.Watch.Get("Morg Ironjaw").wins or 0) == 1, "(but it is a win)")

	-- the page
	A:slash("/dw kosboard")
	check(A.ns.Hub.Current() == "leaderboard" and A:sees("Kill on sight") and A:sees("3 points") and A:sees("2 kills, 2 own") and A:sees("(you)"),
		"/dw kosboard opens the Guild Leaderboard on Kill on sight: the players, the most points first, the player's own line marked")
	check(not A:sees("No approved Crimson Points or Dawn Points yet."), "the points list makes way for it")
	local board = A.ns.KosBoard.Board()
	check(#board == 2 and board[1].name == "Brann Oakheart" and board[2].name == "Song Sky", "Brann Oakheart (3) above Song Sky (2)", #board)
	check(A:sees("Yours: |cffffd1002 points|r from 2 kills, 2 of them on your own marks."), "the page says the player's own tally")
	-- a guildmate's kills out of chat, when asked
	A:click("Say guildmates' kills in chat")
	check(A.ns.Store.Setting("kosBoardChat") == false, "the switch turns the guildmates' lines off")
	sim.jump(3600)
	sim.advance(5)
	local before = #A.chat
	Kill(sim, B, "Grukk", "Bloodtusk")
	local told = false
	for index = before + 1, #A.chat do
		if A.chat[index]:find("Brann Oakheart killed", 1, true) then told = true end
	end
	check(Line(A, "Brann Oakheart").points == 6 and not told, "with it off the board still counts, and no line is said")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("kosboard: an alt's mark counts as the player's own, and an alt's kills count with the main", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	Quiet(A, B, C, D)
	for _, client in ipairs({ A, B, C, D }) do client:moveTo(1434, 0.45, 0.61) end
	-- Tolen Ash says it is an alt of Brann Oakheart
	D.ns.Store.Char().profile = D.ns.Store.Char().profile or {}
	D.ns.Store.Char().profile.main = "Brann Oakheart"
	D.ns.Store.Set("shareProfile", true)
	D.ns.Roster.ProfileChanged()
	sim.advance(40)
	check(B.ns.Roster.MainOf("Tolen Ash") == "Brann Oakheart" and A.ns.Roster.MainOf("Tolen Ash") == "Brann Oakheart", "(the guild knows Tolen Ash is Brann Oakheart's alt)")

	D.ns.Spy.Kos("Zagra Fellblade", "")
	sim.advance(3)
	Kill(sim, B, "Zagra", "Fellblade")
	local kills, own, points = B.ns.KosBoard.Tally()
	check(kills == 1 and own == 1 and points == 1, "a kill on the player's alt's mark is worth what an own mark is", kills .. "/" .. own .. "/" .. points)
	check(B:said("Kill on sight:|r Zagra Fellblade, on your alt Tolen Ash's list: 1 point (1 in all)."), "the killer is told it was their alt's mark")
	-- marked by an alt and by a guildmate as well : the guildmate's mark stands
	C.ns.Spy.Kos("Zagra Fellblade", "")
	sim.advance(3)
	sim.jump(3600)
	sim.advance(5)
	Kill(sim, B, "Zagra", "Fellblade")
	kills, own, points = B.ns.KosBoard.Tally()
	check(kills == 2 and own == 1 and points == 4, "on another guildmate's list as well, the kill is worth full points", kills .. "/" .. own .. "/" .. points)

	-- the alt kills someone on Song Sky's list
	A.ns.Spy.Kos("Grukk Bloodtusk", "")
	sim.advance(3)
	Kill(sim, D, "Grukk", "Bloodtusk")
	local line = Line(A, "Brann Oakheart")
	check(line ~= nil and line.kills == 3 and line.points == 7 and #line.names == 2 and Line(A, "Tolen Ash") == nil, "the alt's kills count on the main's line", line and line.points)
	check(line and line.last == "Grukk Bloodtusk" and line.lastName == "Tolen Ash", "the line's last kill names the character who made it")
	A:slash("/dw kosboard")
	check(A:sees("and 1 alt"), "the page says the line holds an alt")
	check(#A.errors == 0 and #B.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("kosboard: what the board takes from the guild - forged and impossible records, late arrivals, reload", function(sim, check)
	local A, B, M = Guild(sim, 3)
	Quiet(A, B, M)
	local P = A.ns.Protocol
	for _, client in ipairs({ A, B }) do client:moveTo(1434, 0.45, 0.61) end
	A.ns.Spy.Kos("Grukk Bloodtusk", "")
	sim.advance(3)
	Kill(sim, B, "Grukk", "Bloodtusk")
	check(Line(A, "Brann Oakheart") ~= nil, "(Brann Oakheart is on the board)")

	local now = A.ns.Now()
	-- someone sends a record in another's name
	A:hear("Brann Oakheart", P.Encode("KB", { id = P.MakeId("Mira Vale", now, 7), rev = now, status = "O", created = now, kills = 40, own = 0,
		last = "Grukk Bloodtusk", lastBy = "Song Sky", lastAt = now }))
	check(Line(A, "Mira Vale") == nil, "a record sent by someone other than its writer is refused")
	-- more own kills than kills
	A:hear("Mira Vale", P.Encode("KB", { id = P.MakeId("Mira Vale", now, 8), rev = now, status = "O", created = now, kills = 1, own = 5,
		last = "Grukk Bloodtusk", lastBy = "", lastAt = now }))
	check(Line(A, "Mira Vale") == nil, "a record with more own kills than kills is refused")
	-- a kill dated ahead
	A:hear("Mira Vale", P.Encode("KB", { id = P.MakeId("Mira Vale", now, 9), rev = now, status = "O", created = now, kills = 2, own = 0,
		last = "Grukk Bloodtusk", lastBy = "Song Sky", lastAt = now + 3600 }))
	check(Line(A, "Mira Vale") == nil, "a record with a kill dated ahead is refused")
	-- an older revision of a record does not take back a newer one
	local record = B.ns.KosBoard.MyRecord()
	A:hear("Brann Oakheart", P.Encode("KB", { id = record.id, rev = record.rev - 1, status = "O", created = record.created, kills = 0, own = 0, lastAt = 0 }))
	check(Line(A, "Brann Oakheart").kills == 1, "an older revision changes nothing")
	-- and a sound record from its own writer is taken : the refusals above were for what they said
	A:hear("Mira Vale", P.Encode("KB", { id = P.MakeId("Mira Vale", now, 10), rev = now, status = "O", created = now, kills = 2, own = 1,
		last = "Grukk Bloodtusk", lastBy = "", lastAt = now }))
	check(Line(A, "Mira Vale") ~= nil and Line(A, "Mira Vale").points == 4, "a sound record from its writer is taken: 3 + 1 points", Line(A, "Mira Vale") and Line(A, "Mira Vale").points)

	-- the tally and the hour's limit outlast a reload
	B:reload()
	sim.advance(40)
	check(select(1, B.ns.KosBoard.Tally()) == 1, "the player's tally outlasts a reload")
	A.units.target = nil
	Kill(sim, B, "Grukk", "Bloodtusk")
	check(select(1, B.ns.KosBoard.Tally()) == 1, "and so does the hour's limit")

	-- a guildmate who logs in later learns the board from those online
	sim.advance(120)
	local C = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE", x = 0.45, y = 0.40 })
	sim.advance(60)
	local line = Line(C, "Brann Oakheart")
	check(line ~= nil and line.points == 3, "a guildmate who logs in later gets the board", line and line.points)
	check(not C:said("Guild|r: Brann Oakheart killed"), "and is not told old kills as news")
	B:slash("/dw diag")
	check(B:said("Kill-on-sight board: yours 1 kills (0 own), 3 points"), "the self-check says the player's tally")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #M.errors == 0, "none of it raised an error")
end)

scenario("kosboard: taken in with /reload - the board's new files are missing, the Guild Leaderboard still works", function(sim, check)
	local A = Guild(sim, 1)
	A.without = {}
	for at = 1, #sim.files, 2 do
		local name = sim.files[at]
		if name:find("KosBoard", 1, true) then A.without[name] = true end
	end
	A:reload()
	sim.advance(30)
	check(A.ns.KosBoard == nil and A.ns.KosBoardView == nil, "(the board's parts are not there)")
	check(A:said("Dawnwatch was updated while the game was running"), "the player is told to start the game again")
	A:slash("/dw leaderboard")
	A.ns.Hub.Open("leaderboard")
	check(A.ns.Hub.Current() == "leaderboard" and A:sees("Total points"), "the Guild Leaderboard opens as before")
	A:slash("/dw diag")
	check(#A.errors == 0, "and nothing raised an error")
end)
