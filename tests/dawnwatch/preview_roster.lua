-- Scenes for the Guild section's three pages, in preview.lua's made-up guild (folk, A, B, C, D). Every name
-- and note here is invented.

-- ranks, notes and absences, as the game's roster would hold them
local ranks = { ["Song Sky"] = { "Guild Master", 0 }, ["Brann Oakheart"] = { "Officer", 1 }, ["Mira Vale"] = { "Officer", 1 },
	["Edda Stone"] = { "Veteran", 2 }, ["Garth Rowan"] = { "Veteran", 2 }, ["Old Garrick"] = { "Veteran", 2 }, ["Rhea Stormcrow"] = { "Veteran", 2 },
	["Joss Fen"] = { "Initiate", 4 }, ["Nell Brightwater"] = { "Initiate", 4 }, ["Quill Ember"] = { "Initiate", 4 } }
for _, who in ipairs(folk) do sim.roster[who.name] = { rank = "Member", rankIndex = 3 } end
for _, extra in ipairs(sim.extras) do sim.roster[extra.name] = { rank = "Member", rankIndex = 3 } end
-- (a member an earlier picture file had leave the guild is passed over)
for name, rank in pairs(ranks) do
	if sim.roster[name] then sim.roster[name].rank, sim.roster[name].rankIndex = rank[1], rank[2] end
end
for name, away in pairs({ ["Old Garrick"] = { 0, 0, 3, 5 }, ["Nell Brightwater"] = { 0, 0, 0, 7 }, ["Osric Vane"] = { 0, 2, 4, 0 },
	["Petra Holt"] = { 0, 0, 12, 0 }, ["Quill Ember"] = { 0, 0, 1, 2 }, ["Rhea Stormcrow"] = { 1, 1, 0, 0 }, ["Sten Hollow"] = { 0, 0, 27, 0 },
	["Tamsin Reed"] = { 0, 0, 0, 0 }, ["Ulric Dane"] = { 0, 5, 0, 0 } }) do
	if sim.roster[name] then sim.roster[name].away = away end
end
sim.roster["Brann Oakheart"].note = "Smith. Bank keys on request."
sim.roster["Brann Oakheart"].officer = "Leads the Thursday runs"
sim.roster["Old Garrick"].note = "Away till spring"
A.officer = true

-- alts : two of Brann's say so on their own My Profile pages, and an offline one of Mira's said so earlier
local joss, ilsa = folk[10], folk[9]
sim.items[2770], sim.items[2771], sim.items[3576] = "Copper Ore", "Tin Ore", "Tin Bar"
joss.book = Book(186, "Mining", 150, { { "Smelt Copper", 2770, 1 }, { "Smelt Tin", 2771, 1 }, { "Smelt Bronze", 2840, 1, 3576, 1 } })
joss:fire("TRADE_SKILL_SHOW")
joss:slash("/dw profile")
joss:click("Not said  v")
joss:click("Damage")
joss:click("PvP")
joss:type("profile-main", "brann oakheart")
joss:click("Share my profile with the guild")
ilsa.ns.Store.Char().profile.main = "Brann Oakheart"
ilsa.ns.Store.Set("shareProfile", true)
sim.advance(45)
A:hear("Tamsin Reed", A.ns.Protocol.Encode("H", { ver = "0.6.0", nonce = "pv1", want = false, role = "H", pve = true, main = "Mira Vale" }))
for _, who in ipairs({ A, joss }) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)

local function Pick(client, name)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.key == name then return widget:Click() end
	end
	error("no row for " .. name)
end

-- the roster, offline members too, alts under their mains, and the card of an officer who crafts
A:slash("/dw roster")
A:click("Online only")
A:click("Group alts")
Pick(A, "Brann Oakheart")
A:type("member-note", "Owes me 3 Mithril Bar, ask on Friday")
shot("roster-card", A, "DawnwatchHub")
Pick(A, "Old Garrick")
shot("roster-card-offline", A, "DawnwatchHub")

-- nearby : three guildmates share a location on the player's zone map
A:slash("/dw nearby")
A:click("Share my location with the guild")
sim.advance(6)
Pick(A, "Garth Rowan")
shot("nearby", A, "DawnwatchHub")

-- the profile of an alt, shared
shot("profile", joss, "DawnwatchHub")
