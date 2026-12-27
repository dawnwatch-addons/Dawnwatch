-- Scenarios for kill on sight on a whole guild (0.48.0 ; the user, 2026-12-26 : "we need ability to add KOS to a whole
-- guild"). An enemy's guild is known while they are in sight. Joined to scenarios.lua by run.py.

local function Enemy(client, unit, first, surname, guild)
	client:unit(unit, first and { name = first, surname = surname, class = "ROGUE", level = 41, hostile = true, faction = "Horde", guild = guild } or nil)
end

local function Beat(sim, client, first, surname, guild)
	Enemy(client, "target", first, surname, guild)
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

scenario("kosguild: a marked guild's members count as kill on sight, here and for guildmates", function(sim, check)
	local A, B, C = Guild(sim, 3)
	for _, client in ipairs({ A, B, C }) do
		client:moveTo(1434, 0.45, 0.61)
		client.ns.Store.Set("spyTell", false)
	end
	A:slash("/dw kosguild Black Hand: camps the bridge")
	sim.advance(5)
	check(A:said("The guild <Black Hand> is on your kill-on-sight list: camps the bridge."), "/dw kosguild marks a guild")
	check(B:said("Song Sky put the whole guild <Black Hand> on the kill-on-sight list: camps the bridge."), "guildmates are told once")

	-- one of theirs comes near : announced to the marker and to a guildmate ; a stranger is not
	Enemy(A, "target", "Grukk", "Bloodtusk", "Black Hand")
	sim.advance(1)
	check(A:said("Kill on sight:|r Grukk Bloodtusk (Rogue 41) is near (camps the bridge), <Black Hand> is on your list."), "the marker is warned, and told it is the guild")
	Enemy(B, "target", "Grukk", "Bloodtusk", "black hand")
	sim.advance(1)
	check(B:said("Kill on sight:|r Grukk Bloodtusk (Rogue 41) is near (camps the bridge), <Black Hand> is on Song Sky's list."), "so is a guildmate, whatever the capitals")
	Enemy(B, "target", "Morg", "Ironjaw", "Red Moon")
	sim.advance(1)
	check(B.ns.Spy.IsKos("Morg Ironjaw") == false and not B:said("Kill on sight:|r Morg"), "someone of another guild is not")
	local isKos, _, whose, guild = A.ns.Spy.IsKos("Grukk Bloodtusk")
	check(isKos and whose ~= "you" and guild == "Black Hand", "the name itself is not on the player's list", tostring(whose))
	-- the name marked as well : that mark comes first
	A.ns.Spy.Kos("Grukk Bloodtusk", "stole my ore")
	check(select(3, A.ns.Spy.IsKos("Grukk Bloodtusk")) == "you" and select(4, A.ns.Spy.IsKos("Grukk Bloodtusk")) == nil, "a mark on the name comes before one on the guild")
	A.ns.Spy.Unkos("Grukk Bloodtusk")
	check(A.ns.Spy.IsKos("Grukk Bloodtusk") == true, "off the list by name, the guild's mark still counts")

	-- the guild told a moment after the name
	Enemy(C, "target", "Zagra", "Fellblade", nil)
	sim.advance(1)
	check(not C:said("Kill on sight:|r Zagra"), "(without a guild she is anyone)")
	C.units.target.guild = "Black Hand"
	C:fire("PLAYER_GUILD_UPDATE", "target")
	sim.advance(1)
	check(C:said("Kill on sight:|r Zagra Fellblade"), "once the game tells the guild, she is announced after all")
	local before = #C.chat
	C:fire("PLAYER_GUILD_UPDATE", "target")
	sim.advance(1)
	check(#C.chat == before, "and not a second time")

	-- guildmates' marks do not count for who switched that off
	B.ns.Store.Set("kosGuild", false)
	check(B.ns.Spy.IsKos("Grukk Bloodtusk") == false, "with guildmates' entries switched off, theirs do not count")
	B.ns.Store.Set("kosGuild", true)

	-- someone who logs in later learns it, and off means off
	C:logout()
	sim.advance(5)
	C.ns.Store.db.guilds = nil
	C:login()
	sim.advance(90)
	check(#C.ns.Spy.AllKosGuilds() == 1, "a guildmate who comes back has the marks", #C.ns.Spy.AllKosGuilds())
	A:slash("/dw unkosguild Black Hand")
	sim.advance(5)
	check(#A.ns.Spy.AllKosGuilds() == 0 and #B.ns.Spy.AllKosGuilds() == 0 and B.ns.Spy.IsKos("Grukk Bloodtusk") == false, "taken off, it is off for everyone")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("kosguild: a kill scores by whose mark it is, sightings carry the guild, and the limits hold", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, client in ipairs({ A, B }) do client:moveTo(1434, 0.45, 0.61) end
	A.ns.Spy.KosGuild("Black Hand", "")
	sim.advance(5)
	Beat(sim, B, "Grukk", "Bloodtusk", "Black Hand")
	local kills, own, points = B.ns.KosBoard.Tally()
	check(kills == 1 and own == 0 and points == 3, "one of a guild a guildmate marked: full points", kills .. "/" .. own .. "/" .. points)
	Beat(sim, A, "Zagra", "Fellblade", "Black Hand")
	kills, own, points = A.ns.KosBoard.Tally()
	check(kills == 1 and own == 1 and points == 1, "one of a guild only the player marked: an own mark's", kills .. "/" .. own .. "/" .. points)

	-- told by a guildmate, with the guild : known as kill on sight to who has not seen them
	sim.advance(200)
	Enemy(A, "target", "Urka", "Skullsplit", "Black Hand")
	sim.advance(3)
	check(B.ns.Spy.GuildOf("Urka Skullsplit") == "Black Hand", "a sighting tells the guild", B.ns.Spy.GuildOf("Urka Skullsplit"))

	-- a login asks for each kind of record once : the request has room for 16 letters
	local send, asked = B.ns.Comms.Send, nil
	B.ns.Comms.Send = function(kind, data, ...)
		if kind == "Q" and #(data.scope or "") > 3 then asked = data.scope end
		return send(kind, data, ...)
	end
	B.ns.Ledger.Ready()
	sim.advance(60)
	B.ns.Comms.Send = send
	local twice = false
	for letter in tostring(asked):gmatch(".") do if select(2, tostring(asked):gsub(letter, "")) > 1 then twice = true end end
	check(asked and #asked <= 16 and not twice, "a login asks for each kind once, within the request's 16 letters", asked)
	-- what is refused
	local ok, why = A.ns.Spy.KosGuild(A.ns.Guild(), "")
	check(not ok and why:find("your own guild", 1, true) ~= nil, "not the player's own guild", why)
	check(not A.ns.Spy.KosGuild("  ", ""), "not an empty name")
	for index = 1, A.ns.Config.KOS_GUILDS + 2 do A.ns.Spy.KosGuild("Horde Guild " .. string.char(64 + index), "") end
	check(A.ns.Util.Count(A.ns.Store.db.kosGuilds) == A.ns.Config.KOS_GUILDS, "ten guilds at most", A.ns.Util.Count(A.ns.Store.db.kosGuilds))
	-- unshared when the player shares no marks
	B.ns.Store.Set("kosShare", false)
	B.ns.Spy.KosGuild("Red Moon", "")
	sim.advance(5)
	local known = false
	for _, entry in ipairs(A.ns.Spy.AllKosGuilds()) do if entry.name == "Red Moon" then known = true end end
	check(not known and B.ns.Spy.GuildMark("Red Moon") ~= nil, "with sharing off a mark stays the player's own")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("kosguild: the KOS List marks a guild, and so do the right-click menus", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.45, 0.61)
	A.ns.Spy.Kos("Morg Ironjaw", "")
	A:slash("/dw kos")
	A:type("kos-guild", "Black Hand")
	A:type("kos-guild-reason", "camps the bridge")
	A:click("Mark Guild")
	sim.advance(3)
	check(A:sees("<Black Hand>") and A:sees("Morg Ironjaw") and A:sees("2 marked"), "typed on the page, the guild stands in the list with the players")
	check(#B.ns.Spy.AllKosGuilds() == 1, "and guildmates have it")
	A:slash("/dw kosguild")
	check(A.ns.Hub.Current() == "koslist", "/dw kosguild alone opens the page")

	-- the game's menu on an enemy
	Enemy(A, "target", "Zagra", "Fellblade", "Red Moon")
	sim.advance(1)
	local menu = A:menu("ENEMY_PLAYER", { unit = "target" })
	check(#menu == 2 and menu[1][1] == "Kill on Sight" and menu[2][1] == "Kill on Sight: Guild <Red Moon>", "an enemy's right-click menu offers both", menu[2] and menu[2][1])
	menu[2][2]()
	check(A.ns.Spy.GuildMark("Red Moon") ~= nil and A.ns.Spy.GuildMark("Red Moon").mine, "a click marks the guild")
	check(A:menu("ENEMY_PLAYER", { unit = "target" })[2][1] == "Guild <Red Moon> Off the List", "and then offers to take it off")
	Enemy(A, "target", "Urka", "Skullsplit", nil)
	sim.advance(1)
	check(#A:menu("ENEMY_PLAYER", { unit = "target" }) == 1, "without a known guild only the player")
	-- the Watch page says the guild
	A:slash("/dw watch")
	A.ns.Fire("WATCH_SELECT", "Zagra Fellblade")
	sim.advance(1)
	check(A:sees("<Red Moon>") and A:sees("is on your list"), "Watch says their guild and why they are marked")
	A:slash("/dw diag")
	check(A:said("guild known of 1 of 2 enemies"), "the self-check says how often the game told a guild")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)
