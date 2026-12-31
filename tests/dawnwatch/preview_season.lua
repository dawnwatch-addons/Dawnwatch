-- Pictures of the guild pages : the loot history Gargul feeds (0.31.0), the wishlist, recruiting and insights. The
-- raid pages of 0.18.0 (raid nights, lineup, teams, loot rules, points) went in 0.31.0. Runs after preview.lua (and the
-- other preview files). Every name here is made up.

A.rankIndex, B.rankIndex = 0, 1
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)

-- two raids' loot, handed out with Gargul by the loot master (A)
local names = { [16800] = "Arcanist Boots", [16801] = "Felheart Gloves", [16812] = "Gloves of Prophecy", [17069] = "Striker's Mark",
	[18823] = "Aged Core Leather Gloves", [16795] = "Arcanist Crown", [18203] = "Eskhandar's Right Claw", [16866] = "Helm of Might",
	[17063] = "Band of Accuria", [18205] = "Eskhandar's Collar", [17078] = "Sapphiron Drape", [16921] = "Halo of Transcendence" }
for id, name in pairs(names) do sim.items[id] = name end
local onyxia = { 18205, 17078, 16921, 18203 }
local core = { 16800, 16801, 16812, 17069, 18823, 16795, 16866, 17063 }
for _, who in ipairs(folk) do who.raidZone = "Onyxia's Lair" end
for index, id in ipairs(onyxia) do
	sim.gargulAward(A, { item = id, to = folk[(index * 3) % #folk + 1].name, at = math.floor(sim.server) - 3 * 86400 + index * 90 }, folk)
end
sim.advance(30)
for _, who in ipairs(folk) do who.raidZone = "Molten Core" end
for index, id in ipairs(core) do
	sim.gargulAward(A, { item = id, to = folk[(index * 2) % #folk + 1].name, os = index == 4, sr = index == 2, de = index == 7 }, folk)
	sim.advance(4)
end
sim.advance(40)
-- the loot master takes an epic and trades it to a raider, who trades it on (Features\Trades.lua)
local cutter = { 17076, "Bonereaver's Edge", 4 }
sim.bossDies(folk, "Ragnaros")
sim.lootGot(folk, A.name, cutter)
sim.advance(60)
for _, pair in ipairs({ { A, folk[3] }, { folk[3], folk[4] } }) do
	sim.openTrade(pair[1], pair[2])
	sim.offer(pair[1], { cutter })
	sim.accept(pair[1])
	sim.accept(pair[2])
	sim.advance(20)
end
-- 0.37.0 : a dungeon run without Gargul, from the game's loot lines (A's My Loot, everyone's Guild Loot)
local five = { folk[1], folk[2], folk[3], folk[4], folk[5] }
for _, who in ipairs(five) do who.raidZone, who.dungeon = nil, "Scholomance" end
local function Rolls(list)
	local out = {}
	for index, pair in ipairs(list) do out[index] = { five[pair[1]].name, pair[2], pair[3] } end
	return out
end
sim.bossDies(five, "Rattlegore")
sim.lootRoll(five, { 18686, "Bone Golem Shoulders", 3 }, Rolls({ { 1, "n", 41 }, { 2, "n", 88 }, { 3, "g", 12 }, { 4, "p" }, { 5, "g", 70 } }), five[2].name)
sim.advance(2)
sim.lootRoll(five, { 18682, "Ghoul Skin Leggings", 3 }, Rolls({ { 1, "n", 93 }, { 2, "p" }, { 3, "g", 54 }, { 4, "p" }, { 5, "p" } }), five[1].name)
sim.advance(300)
sim.bossDies(five, "Darkmaster Gandling")
sim.lootRoll(five, { 13937, "Headmaster's Charge", 4 }, Rolls({ { 1, "g", 23 }, { 2, "n", 17 }, { 3, "n", 96 }, { 4, "g", 80 }, { 5, "p" } }), five[3].name)
sim.advance(2)
sim.lootRoll(five, { 14548, "Royal Cap Spaulders", 3 }, Rolls({ { 1, "p" }, { 2, "p" }, { 3, "p" }, { 4, "p" }, { 5, "p" } }), nil)
sim.lootGot(five, five[1].name, { 12940, "Dal'Rend's Sacred Charge", 2 })
sim.lootGot(five, five[4].name, { 13951, "Vigorsteel Vambraces", 3 })
sim.advance(120)
for _, who in ipairs(five) do who.dungeon = nil end
D.ns.Wishlist.Add(16800)
D.ns.Wishlist.Add(19137)
sim.advance(10)
D:slash("/dw wishlist")
shot("wishlist", D, "DawnwatchHub")
D:slash("/dw loothistory")
shot("loothistory", D, "DawnwatchHub")
D:click("By run  v")
D:click("By member or item")
shot("loothistory-raider", D, "DawnwatchHub")
A:slash("/dw myloot")
shot("myloot", A, "DawnwatchHub")
A:click("By run  v")
A:click("Every roll")
shot("myloot-rolls", A, "DawnwatchHub")
A:slash("/dw events")
shot("events", A, "DawnwatchHub")

-- recruiting
local kael = A.ns.Recruits.Add("Kael Stormwind")
A.ns.Recruits.Set(kael, { where = "Trade chat", spec = "Holy", profs = "Herbalism, Alchemy", zone = "EU evenings", role = "H", status = "I", class = "PALADIN", level = 52 })
A.ns.Recruits.AddNote(kael, "Keen, asked about the raid days.")
B.ns.Recruits.AddNote(kael, "Plays late; fine for Sunday.")
local lia = A.ns.Recruits.Add("Lia Brightwater")
A.ns.Recruits.Set(lia, { status = "T", trial = A.ns.Now() - 8 * 86400, class = "MAGE", level = 60 })
A.ns.Recruits.AddFlag(lia, "left two guilds this month")
A.ns.Recruits.Add("Oren Ashvale")
sim.advance(10)
A:slash("/dw recruits")
shot("recruits", A, "DawnwatchHub")
A:slash("/dw interview")
shot("interview", A, "DawnwatchHub")

-- insights
local week = A.ns.Activity.Slot()
for day = 0, 6 do
	for hour = 14, 23 do
		local count = math.floor(3 + 6 * math.sin((hour - 14) / 9 * math.pi) + (day >= 4 and 3 or 0))
		A:hear(B.name, A.ns.Protocol.Encode("AC", { week = week - 1, hour = day * 24 + hour, count = math.max(0, count) }))
	end
	sim.advance(6) -- (one guildmate's messages at the pace the channel allows)
end
A.ns.Activity.SetGoals({ wants = "AR", plays = 16 + 2 })
B.ns.Activity.SetGoals({ helper = true, plays = 16 + 32 + 1 })
C.ns.Activity.SetGoals({ wants = "LP", plays = 8 + 2 })
sim.advance(10)
A:slash("/dw activity")
shot("activity", A, "DawnwatchHub")
A:slash("/dw makeup")
shot("makeup", A, "DawnwatchHub")
A:slash("/dw needs")
shot("needs", A, "DawnwatchHub")
A:resize(A.env.DawnwatchHub, A.ns.Hub.MIN_WIDTH + 320, A.ns.Hub.MIN_HEIGHT + 200)
for _, key in ipairs({ "loothistory", "activity" }) do
	A:slash("/dw " .. key)
	shot("big-" .. key, A, "DawnwatchHub")
end
A:slash("/dw reset window")
