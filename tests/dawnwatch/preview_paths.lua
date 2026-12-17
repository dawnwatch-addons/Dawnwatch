-- Pictures for 0.32.0 : the guild's paths (a member's page, the officers' Promotions page, the window with the game's
-- Promote button, Paths Setup, the roster's ready ticks) and the Guild Info page. Every name is invented ; the ranks
-- are Crimson Dawn's, from the guide the user ticked.

local CRIMSON = { [0] = "Highlord", [1] = "High Inquisitor", [2] = "DawnBringer", [3] = "Crimson Marshal", [4] = "Inquisitor",
	[5] = "Dawn Rider", [6] = "Crimson Templar", [7] = "Crimson Guard", [8] = "Guardsman", [9] = "Initiate" }
local before = {}
for index, who in ipairs(folk) do before[index] = { who.rankIndex, who.rankName } end
sim.rankNames = CRIMSON
local ranks = { 0, 9, 8, 7, 4, 8, 9, 6, 5, 9 }
for index, who in ipairs(folk) do who.rankIndex, who.rankName = ranks[index], nil end
local extraRanks, extraBefore = { 9, 8, 7, 7, 6, 8, 5, 3, 1 }, {}
for index, extra in ipairs(sim.extras) do
	if extraRanks[index] then
		local had = sim.roster[extra.name]
		extraBefore[extra.name] = had or false
		local entry = {}
		for key, value in pairs(had or {}) do entry[key] = value end
		entry.rank, entry.rankIndex = CRIMSON[extraRanks[index]], extraRanks[index]
		sim.roster[extra.name] = entry
	end
end
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)

-- what the officers said, and when people joined
local DAY = 86400
A.ns.Paths.Judge("Brann Oakheart", "F", A.ns.Now() - 19 * DAY)
A.ns.Paths.Judge("Joss Fen", "F", A.ns.Now() - 16 * DAY)
A.ns.Paths.Judge("Finn Alder", "H", 1)
A.ns.Paths.Judge("Tolen Ash", "R", 0)
-- 0.34.0 : what KinFolk recorded, as an officer's import sends it (written here as the import writes it)
local now = A.ns.Now()
local today = os.date("*t", now)
local monthAgo = os.time({ year = today.month == 1 and today.year - 1 or today.year, month = today.month == 1 and 12 or today.month - 1, day = today.day, hour = 10 })
A.ns.Paths.kin:Write("kin1", { t = now, n = 1, members = {
	{ name = "Brann Oakheart", joined = now - 33 * DAY, how = "g", welcomedAt = now - 32 * DAY, welcomedBy = "Song Sky", ticks = { E = now - 20 * DAY, B = now - 9 * DAY } },
	{ name = "Mira Vale", joined = monthAgo, how = "g", rank = "Guardsman", rankAt = now - 12 * DAY, ticks = { T = now - 12 * DAY, R = now - 4 * DAY } },
	{ name = "Tolen Ash", joined = now - 38 * DAY, how = "f", ticks = {} },
} })
sim.advance(5)

B:slash("/dw paths")
B:type("paths-note", "two weeks in, and I run Dawnwatch")
B:click("Ask for Guardsman")
sim.advance(5)
C:slash("/dw paths")
sim.advance(1)
shot("paths", C, "DawnwatchHub")
-- 0.40.0 : a rank clicked : all of it, and the way there
for _, widget in ipairs(C.widgets) do
	local item = rawget(widget, "item")
	if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and item.name == "Crimson Templar" and item.steps ~= nil then
		widget:Click()
		break
	end
end
sim.advance(1)
shot("paths-rank", C, "DawnwatchHub")
C.ns.Hub.Close()
B.ns.Hub.Close()

-- 0.36.0 : the guild's history, as the game's log told it, and what this computer saw members do
sim.logEvent(A.guild, "invite", "Song Sky", "Brann Oakheart", nil, 33 * DAY + 600)
sim.logEvent(A.guild, "join", "Brann Oakheart", nil, nil, 33 * DAY)
sim.logEvent(A.guild, "promote", "Tolen Ash", "Mira Vale", "Guardsman", 12 * DAY)
sim.logEvent(A.guild, "invite", "Brann Oakheart", "Joss Fen", nil, 16 * DAY + 900)
sim.logEvent(A.guild, "join", "Joss Fen", nil, nil, 16 * DAY)
sim.logEvent(A.guild, "invite", "Brann Oakheart", "Wren Hollow", nil, 9 * DAY + 900)
sim.logEvent(A.guild, "join", "Wren Hollow", nil, nil, 9 * DAY)
sim.logEvent(A.guild, "quit", "Wren Hollow", nil, nil, 3 * DAY)
sim.logEvent(A.guild, "remove", "Song Sky", "Grim Shade", nil, 5 * DAY)
A.ns.History.ReadLog()
A.ns.Store.GuildPart("history")["Brann Oakheart"].d = { { a = now - 6 * DAY, k = "ride", i = "c1" }, { a = now - 3 * DAY, k = "ride", i = "c2" },
	{ a = now - 2 * DAY, k = "craft", i = "r1" }, { a = now - DAY, k = "event", i = "o1" } }

A:slash("/dw promotions")
sim.advance(1)
shot("promotions", A, "DawnwatchHub")
for _, widget in ipairs(A.widgets) do
	local items = rawget(widget, "items")
	if type(items) == "table" and items[1] and items[1].still and sim.visible(widget) then A:wheel(widget, -12) end
end
shot("promotions-record", A, "DawnwatchHub")
A:click("Promote to Guardsman")
sim.advance(1)
shot("promote-window", A, "DawnwatchGameAction")
A.ns.GameButton.Close()

A:slash("/dw pathrules")
sim.advance(1)
shot("pathrules", A, "DawnwatchHub")

A:slash("/dw guildhistory")
sim.advance(1)
shot("guildhistory", A, "DawnwatchHub")

A:slash("/dw roster")
sim.advance(1)
shot("roster-ready", A, "DawnwatchHub")

-- 0.34.0 : Mira's first month, on News
A:slash("/dw news")
sim.advance(1)
shot("news-anniversary", A, "DawnwatchHub")

-- the Guild Info page
A.motd = "Raid Thursday at 8: sign up on Discord"
sim.guildInfo = "Crimson Dawn, a guild of the Alliance. Raids Thursday and Sunday; world PvP whenever the horn sounds. Ask any officer about the paths and promotions."
sim.news = {
	{ whoText = "Brann Oakheart", whatText = "|cffa335ee|Hitem:16865:0:0:0|h[Breastplate of Might]|h|r", newsType = 3, day = 9, month = 11 },
	{ whoText = "Mira Vale", whatText = "Onyxia", newsType = 2, isSticky = true, day = 8, month = 11 },
	{ whoText = "Edda Stone", whatText = "|cff0070dd|Hitem:13072:0:0:0|h[Stonegrip Gauntlets]|h|r", newsType = 4, day = 7, month = 11 },
	{ whoText = "Song Sky", whatText = "|cffa335ee|Hitem:18814:0:0:0|h[Choker of the Fire Lord]|h|r", newsType = 3, day = 6, month = 11 },
}
A:slash("/dw guildinfo")
A:type("guildinfo-motd", "Raid Sunday at 7: Molten Core, sign up on Discord")
A:click("Start From Current")
A:click("Ask Again")
sim.advance(1)
shot("guildinfo", A, "DawnwatchHub")
A:click("Set Message of the Day")
sim.advance(1)
shot("motd-window", A, "DawnwatchGameAction")
A.ns.GameButton.Close()
A.ns.Hub.Close()

-- back as the other pictures expect
sim.rankNames, sim.guildInfo, sim.news = nil, nil, nil
for name, had in pairs(extraBefore) do sim.roster[name] = had or nil end
for index, who in ipairs(folk) do who.rankIndex, who.rankName = before[index][1], before[index][2] end
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)
