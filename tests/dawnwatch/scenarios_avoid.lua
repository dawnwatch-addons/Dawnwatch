-- Scenarios for 0.46.0 (the user, 2026-12-25 : the KOS board first, a place to see every KOS mark, the speedrun board, a
-- guild-wide avoid list the officers write, with a sound and a warning). mock_zavoid.lua has the group's units, menus
-- and tooltips. Joined to scenarios.lua by run.py. Every name is invented.

local function Officers(sim, count)
	local out = { Guild(sim, count or 2) }
	out[1].rankIndex = 0
	for _, client in ipairs(out) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	return unpack(out)
end

local function Raidwarnings(client)
	local count = 0
	for _, sound in ipairs(client.sounds) do
		if (type(sound) == "table" and (sound.kit or sound[1]) or sound) == 8959 then count = count + 1 end
	end
	return count
end

local function Group(sim, ...)
	sim.group = { members = { ... }, leader = (...) }
	sim.groupChanged()
	sim.advance(2)
end

scenario("avoid: officers write the list, the guild has it, a member cannot", function(sim, check)
	local A, B = Officers(sim)
	check(B.ns.Avoid.Put("p", "Sneaky Rat", "ninja") == nil, "a member cannot add")
	check(A.ns.Avoid.Put("p", "Sneaky", "ninja") == nil, "a player needs both names")
	check(A.ns.Avoid.Put("g", GUILD:upper()) == nil, "not the player's own guild")
	check(A.ns.Avoid.Put("p", "Sneaky-Rat", "took the staff; ran, laughing", "ROGUE") ~= nil, "an officer adds a player")
	check(A.ns.Avoid.Put("g", "Ninja Club", "steals nodes") ~= nil, "and a guild")
	sim.advance(10)
	local entry = B.ns.Avoid.Find("p", "sneaky rat")
	check(entry and entry.name == "Sneaky Rat" and entry.reason == "took the staff; ran, laughing" and entry.class == "ROGUE" and entry.by == "Song Sky", "the guild has it whole", entry and entry.reason)
	check(#B.ns.Avoid.List("g") == 1, "and the guild")
	local id, what = A.ns.Avoid.Put("p", "sneaky rat", "sold my cloak")
	sim.advance(5)
	check(what == "changed" and #B.ns.Avoid.List("p") == 1 and B.ns.Avoid.Find("p", "Sneaky Rat").reason == "sold my cloak", "a new reason, no second entry")
	-- forged by a member
	local P = B.ns.Protocol
	A:hear("Brann Oakheart", P.Encode("AV", { id = P.MakeId("Brann Oakheart", A.ns.Now(), 3), rev = A.ns.Now(), status = "O", part = 1, total = 1, body = "k=p;n=Mira Vale;b=Song Sky;d=1" }))
	check(A.ns.Avoid.Find("p", "Mira Vale") == nil, "what a member sends is refused")
	-- one who logs in later
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	C:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(90)
	check(#C.ns.Avoid.List() == 2, "a guildmate who logs in later gets the list", #C.ns.Avoid.List())
	check(B.ns.Avoid.Remove("p", "Sneaky Rat") == false and A.ns.Avoid.Remove("p", "SNEAKY RAT") == true, "an officer takes a name off, a member cannot")
	sim.advance(5)
	check(#B.ns.Avoid.List("p") == 0 and #C.ns.Avoid.List("p") == 0, "off for everyone")
	check(#A.errors + #B.errors + #C.errors == 0, "no errors", (A.errors[1] or B.errors[1] or C.errors[1]))
end)

scenario("avoid: more than thirty entries reach someone who holds none", function(sim, check)
	local A = Officers(sim, 1)
	for index = 1, 45 do
		A.ns.Avoid.Put("p", "Rat " .. string.char(64 + math.ceil(index / 9)) .. string.char(96 + (index - 1) % 9 + 1), "x")
		sim.advance(2)
	end
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	C:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(200)
	check(#A.ns.Avoid.List() == 45 and #C.ns.Avoid.List() == 45, "all of them", #A.ns.Avoid.List() .. " " .. #C.ns.Avoid.List())
end)

scenario("avoid: warned once when one of them is in the group : window, line and sound", function(sim, check)
	local A, B = Officers(sim)
	A.ns.Avoid.Put("p", "Sneaky Rat", "ninja")
	A.ns.Avoid.Put("g", "Ninja Club", "")
	sim.advance(10)
	local W = B.ns.AvoidWarning
	local before = Raidwarnings(B)
	Group(sim, "Brann Oakheart", "Kind Soul")
	check(not W.Shown() and Raidwarnings(B) == before, "a group without them : nothing")
	Group(sim, "Brann Oakheart", "Kind Soul", "Sneaky Rat")
	check(W.Shown() == "group" and B:sees("Sneaky Rat") and B:sees("ninja"), "the window names them and why")
	check(B:said("Sneaky Rat|r is in your group (ninja)."), "a line in chat")
	check(Raidwarnings(B) == before + 1, "the raid warning's sound, once", Raidwarnings(B) - before)
	check(not A.ns.AvoidWarning.Shown(), "nobody outside the group is warned")
	B:click("OK")
	sim.groupChanged()
	sim.advance(30)
	check(not W.Shown() and Raidwarnings(B) == before + 1, "not again for the same person")
	B:reload()
	sim.advance(30)
	check(not B.ns.AvoidWarning.Shown(), "nor after a reload")
	W = B.ns.AvoidWarning
	Group(sim, "Brann Oakheart")
	Group(sim, "Brann Oakheart", "Sneaky Rat")
	check(W.Shown() == "group", "they left and came back : warned again")
	Group(sim, "Brann Oakheart", "Kind Soul")
	check(not W.Shown(), "the window goes when they do")
	-- by guild, known once in sight
	sim.guildOf["Smooth Talker"] = "Ninja Club"
	Group(sim, "Brann Oakheart", "Smooth Talker")
	check(not W.Shown(), "a guild out of sight is not known")
	B.near = { ["Smooth Talker"] = true }
	sim.advance(15)
	check(W.Shown() == "group" and B:sees("Ninja Club"), "in sight : warned by the guild")
	-- switched off
	Group(sim, "Brann Oakheart")
	B.ns.Store.Set("avoidWarn", false)
	Group(sim, "Brann Oakheart", "Sneaky Rat")
	check(not W.Shown(), "switched off : nothing")
	B.ns.Store.Set("avoidWarn", true)
	B.ns.Store.Set("sndOn_avoid", false)
	Group(sim, "Brann Oakheart")
	before = Raidwarnings(B)
	Group(sim, "Brann Oakheart", "Sneaky Rat")
	check(W.Shown() == "group" and Raidwarnings(B) == before, "without the sound : the window only")
	sim.group = nil
	check(#A.errors + #B.errors == 0, "no errors", A.errors[1] or B.errors[1])
end)

scenario("avoid: a raid is looked through ; the officer who adds someone is not warned about them", function(sim, check)
	local A, B = Officers(sim)
	sim.group = { members = { "Song Sky", "Brann Oakheart", "Kind Soul", "Sneaky Rat" }, leader = "Song Sky", raid = true }
	sim.groupChanged()
	sim.advance(3)
	A.ns.Avoid.Put("p", "Sneaky Rat", "ninja")
	sim.advance(5)
	check(not A.ns.AvoidWarning.Shown(), "the officer knows already")
	check(B.ns.AvoidWarning.Shown() == "group", "the other in the raid is warned")
	sim.group = nil
end)

scenario("avoid: nothing pops up in a fight, and an invitation from one of them", function(sim, check)
	local A, B = Officers(sim)
	A.ns.Avoid.Put("p", "Sneaky Rat", "ninja")
	sim.advance(10)
	local W = B.ns.AvoidWarning
	B.combat = true
	B:fire("PLAYER_REGEN_DISABLED")
	Group(sim, "Brann Oakheart", "Sneaky Rat")
	sim.advance(5)
	check(not W.Shown(), "in a fight : no window")
	B.combat = false
	B:fire("PLAYER_REGEN_ENABLED")
	sim.advance(2)
	check(W.Shown() == "group", "when it ends : the window")
	Group(sim, "Brann Oakheart")
	sim.group = nil
	sim.groupChanged()
	sim.advance(2)
	local before = Raidwarnings(B)
	B:fire("PARTY_INVITE_REQUEST", "Kind Soul", false, false, false, false, false, false, "Player-1-1")
	check(not W.Shown(), "an invitation from anyone else : nothing")
	B:fire("PARTY_INVITE_REQUEST", "Sneaky-Rat", false, false, false, false, false, false, "Player-1-2")
	check(W.Shown() == "invite" and B:said("Sneaky Rat invites you to a group (ninja)") and Raidwarnings(B) == before + 1, "from one of them : window, line, sound")
	B:fire("PARTY_INVITE_CANCEL")
	check(not W.Shown(), "it goes with the invitation")
	B:fire("PARTY_INVITE_REQUEST", "Sneaky Rat", false, false, false, false, false, false, "Player-1-2")
	B:fire("PARTY_INVITE_CANCEL")
	before = Raidwarnings(B)
	Group(sim, "Sneaky Rat", "Brann Oakheart")
	check(Raidwarnings(B) == before, "accepted all the same : not warned a second time")
	sim.group = nil
	sim.groupChanged()
	sim.advance(200)
	B.combat = true
	before = Raidwarnings(B)
	B:fire("PARTY_INVITE_REQUEST", "Sneaky Rat", false, false, false, false, false, false, "Player-1-2")
	check(not W.Shown() and Raidwarnings(B) == before + 1, "invited in a fight : the sound, no window")
	B.combat = false
	B:fire("PLAYER_REGEN_ENABLED")
	check(W.Shown() == "invite", "the window after it")
	check(#B.errors == 0, "no errors", B.errors[1])
end)

scenario("avoid: the page, the right-click menus and the tooltips", function(sim, check)
	local A, B = Officers(sim)
	A:unit("target", { name = "Sneaky", surname = "Rat", class = "ROGUE", guild = "Ninja Club" })
	local menu = A:menu("PLAYER", { unit = "target" })
	check(#menu == 2 and menu[1][1] == "Avoid This Player..." and menu[2][1] == "Avoid This Guild...", "an officer's menu has both", #menu)
	check(#B:menu("FRIEND", { name = "Sneaky", surname = "Rat" }) == 0, "a member's has neither")
	check(#A:menu("PLAYER", { unit = "player" }) == 0, "nor the player's own")
	A:unit("target", { name = "Grukk", surname = "Bloodtusk", hostile = true, faction = "Horde" })
	local theirs = A:menu("PLAYER", { unit = "target" })
	for _, one in ipairs(theirs) do check(not one[1]:find("Avoid", 1, true), "no Avoid line for an enemy", one[1]) end
	check(#theirs > 0 and theirs[1][1] == "Kill on Sight", "the other side's has kill on sight instead")
	menu[1][2]()
	sim.advance(1)
	check(A.ns.Hub.Current() == "avoid" and #A.ns.Avoid.List() == 0, "it opens the page with the name in, and adds nothing yet")
	A:type("avoid-reason", "ninja")
	A:click("Add to List")
	sim.advance(10)
	local entry = B.ns.Avoid.Find("p", "Sneaky Rat")
	check(entry and entry.reason == "ninja" and entry.class == "ROGUE", "Add to List puts them on it, with the class the menu knew")
	A:unit("target", { name = "Sneaky", surname = "Rat", class = "ROGUE" })
	check(A:menu("PLAYER", { unit = "target" })[1][1] == "On the Guild's Avoid List", "the menu then says so")
	B:slash("/dw avoid")
	check(B.ns.Hub.Current() == "avoid" and B:sees("Sneaky Rat") and B:sees("The officers keep this list") and not B:button("Add to List"), "a member reads the page, without the officers' buttons")
	B:unit("mouseover", { name = "Sneaky", surname = "Rat", class = "ROGUE" })
	check((B:unitTip("mouseover")[1] or ""):find("avoid list: ninja", 1, true) ~= nil, "their tooltip says so", B:unitTip("mouseover")[1])
	B:unit("mouseover", { name = "Kind", surname = "Soul" })
	check(#B:unitTip("mouseover") == 0, "nobody else's does")
	local before = Raidwarnings(B)
	B:click("Test the avoid warning")
	check(B.ns.AvoidWarning.Shown() == "test" and Raidwarnings(B) == before + 1, "Test shows and sounds it")
	A:slash("/dw avoid Greedy Hand: rolled on all")
	sim.advance(5)
	check(B.ns.Avoid.Find("p", "Greedy Hand") ~= nil, "/dw avoid name: reason")
	B:slash("/dw diag")
	check(B:said("Avoid list: 2 players and 0 guilds"), "the self-check")
	check(#A.errors + #B.errors == 0, "no errors", A.errors[1] or B.errors[1])
end)

scenario("avoid 0.46.0: KOS List has everyone the guild marked, once each", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A.ns.Spy.Kos("Grukk Bloodtusk", "camps the bridge")
	sim.advance(5)
	B.ns.Spy.Kos("Grukk Bloodtusk", "")
	B.ns.Spy.Kos("Zagra Fellblade", "ganks lowbies")
	sim.advance(10)
	local all = C.ns.Spy.AllKos()
	check(#all == 2, "two enemies", #all)
	local grukk = all[1].name == "Grukk Bloodtusk" and all[1] or all[2]
	check(#grukk.marks == 2 and grukk.reason == "camps the bridge" and not grukk.mine, "both who marked one, on one line")
	C:slash("/dw kos")
	check(C.ns.Hub.Current() == "koslist" and C:sees("Grukk Bloodtusk") and C:sees("Zagra Fellblade") and C:sees("2 marked"), "/dw kos alone opens the page with them all")
	C:type("kos-search", "song sky")
	check(C:sees("Grukk Bloodtusk") and not C:sees("Zagra Fellblade") and C:sees("1 of 2"), "found by who marked them")
	check(A.ns.Spy.AllKos()[1].mine or A.ns.Spy.AllKos()[2].mine, "the player's own mark is known as theirs")
	check(#C.errors == 0, "no errors", C.errors[1])
end)

scenario("avoid 0.46.0: the KOS board comes first, and reaches someone who was away", function(sim, check)
	local A, B = Guild(sim, 2)
	A:slash("/dw leaderboard")
	sim.advance(1)
	check(A:sees("Everyone who fought them") or A:sees("Kill someone on a guildmate's kill-on-sight list"), "/dw leaderboard opens Kill on Sight")
	A:logout()
	sim.advance(5)
	B.ns.KosBoard.book:Create({ kills = 2, own = 0, last = "Grukk Bloodtusk", lastBy = "Song Sky", lastAt = B.ns.Now() })
	sim.advance(5)
	B:logout()
	sim.advance(5)
	A:login()
	sim.advance(120)
	check(#A.ns.KosBoard.Board() == 0, "(the killer is away : not known yet)")
	B:login()
	sim.advance(60)
	check(#A.ns.KosBoard.Board() == 1, "when the killer logs in, the board has them", #A.ns.KosBoard.Board())
end)

scenario("avoid 0.46.0: a kill counts though a new target is taken within the second", function(sim, check)
	local A = Guild(sim, 1)
	A.ns.Spy.Kos("Grukk Bloodtusk", "")
	A:moveTo(1434, 0.45, 0.61)
	A:unit("target", { name = "Grukk", surname = "Bloodtusk", hostile = true, faction = "Horde", class = "WARRIOR", level = 40 })
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("PLAYER_SWING", 2.0, 0)
	sim.advance(2.05)
	A.units.target.dead = true
	sim.advance(0.5)
	A:unit("target", { name = "Zagra", surname = "Fellblade", hostile = true, faction = "Horde", class = "ROGUE", level = 40 })
	sim.advance(2)
	check(select(1, A.ns.KosBoard.Tally()) == 1, "counted", select(1, A.ns.KosBoard.Tally()))
end)

scenario("avoid 0.46.0: the speedrun board shows the player's other characters", function(sim, check)
	local A, B = Guild(sim, 2)
	A.ns.Store.Set("sharePlayed", true)
	A.ns.Speedrun.Ask()
	sim.advance(30)
	A:logout()
	-- another character of the same account : the account's data, a character's own fresh
	local alt = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE", level = 20, saved = { DawnwatchDB = A.saved.DawnwatchDB } })
	sim.advance(40)
	local names = {}
	for _, row in ipairs(alt.ns.Speedrun.Board("all")) do names[row.name] = row end
	check(names["Tolen Ash"] and names["Tolen Ash"].own and names["Song Sky"] and names["Song Sky"].alt, "both of the player's characters are on it")
	check(alt.ns.Speedrun.Board("all")[1].name == "Song Sky", "the higher level first")
	check(B.ns.Speedrun.Board("all")[1] ~= nil and #B.ns.Speedrun.Board("all") == 3, "a guildmate sees both, and themselves", #B.ns.Speedrun.Board("all"))
	alt:slash("/dw speedruns")
	sim.advance(1)
	check(alt:sees("your alt") and alt:sees("Song Sky"), "the page opens on everyone, the alt marked as the player's")
	alt.ns.Store.Set("sharePlayed", false)
	for _, row in ipairs(alt.ns.Speedrun.Board("all")) do names[row.name] = row end
	check(names["Song Sky"].hidden and names["Tolen Ash"].hidden, "not shared : said to be seen by the player only")
	check(#alt.errors == 0, "no errors", alt.errors[1])
end)
