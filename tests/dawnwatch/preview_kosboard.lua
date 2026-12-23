-- Pictures for 0.44.0 : the Kill on Sight Board, with four guildmates' tallies (invented) and the player's own line.
local J = folk[1]
local now = J.ns.Now()
local P = J.ns.Protocol
local made = {
	{ "Brann Oakheart", 9, 1, "Grukk Bloodtusk", "Song Sky", 3600 * 2 },
	{ "Mira Vale", 4, 0, "Zagra Fellblade", "Edda Stone", 3600 * 26 },
	{ "Edda Stone", 3, 3, "Morg Ironjaw", "", 600 },
	{ "Garth Rowan", 2, 0, "Grukk Bloodtusk", "Song Sky", 86400 * 4 },
}
for index, row in ipairs(made) do
	J:hear(row[1], P.Encode("KB", { id = P.MakeId(row[1], now - 86400 * 9, index), rev = now - 5, status = "O", created = now - 86400 * 9,
		kills = row[2], own = row[3], last = row[4], lastBy = row[5], lastAt = now - row[6] }))
end
J.ns.KosBoard.book:Create({ kills = 5, own = 2, last = "Morg Ironjaw", lastBy = "", lastAt = now - 3600 * 5 })
sim.advance(1)
J:slash("/dw kosboard")
sim.advance(1)
shot("kosboard", J, "DawnwatchHub")
J.ns.Hub.Close()
