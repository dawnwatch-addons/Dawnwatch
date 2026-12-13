-- Pictures of the Bank section. Runs after preview.lua.

A.rankIndex, B.rankIndex = 0, 1
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)
local stock = {
	{ 858, "Lesser Healing Potion", 20 }, { 929, "Healing Potion", 15 }, { 3385, "Lesser Mana Potion", 12 }, { 2840, "Copper Bar", 40 },
	{ 2841, "Bronze Bar", 26 }, { 3575, "Iron Bar", 18 }, { 3860, "Mithril Bar", 9 }, { 2589, "Linen Cloth", 80 }, { 2592, "Wool Cloth", 44 },
	{ 4306, "Silk Cloth", 31 }, { 2318, "Light Leather", 25 }, { 2319, "Medium Leather", 17 }, { 4234, "Heavy Leather", 8 },
	{ 2447, "Peacebloom", 30 }, { 765, "Silverleaf", 28 }, { 2450, "Briarthorn", 14 }, { 3820, "Stranglekelp", 6 }, { 6265, "Soul Shard", 3 },
}
local slots, officers = {}, {}
for index, item in ipairs(stock) do
	sim.items[item[1]] = item[2]
	slots[index * 2] = item
end
sim.items[12360], sim.items[7910] = "Arcanite Bar", "Star Ruby"
officers[1], officers[2] = { 12360, "Arcanite Bar", 2 }, { 7910, "Star Ruby", 4 }
sim.vault = { { name = "Supplies", slots = slots }, { name = "Officers", officers = true, slots = officers } }
B:openBank()
sim.advance(20)
B:closeBank()
C.ns.Bank.Ask({ item = "Healing Potion", itemId = 929, amount = 5, note = "for Saturday's run" })
sim.advance(2)
folk[4].ns.Bank.Ask({ item = "Mithril Bar", itemId = 3860, amount = 4, note = "spurs for the new tank" })
sim.advance(2)
B.ns.Bank.Reply(C.ns.Bank.Requests()[#C.ns.Bank.Requests()].id, "S", "in the mail")
sim.advance(2)
if C:button("Not Now") then C:click("Not Now") end
-- the vault (0.20.0), with an item chosen to ask for
C:slash("/dw bank")
sim.advance(1)
for _, widget in ipairs(C.widgets) do
	if widget._kind == "Button" and rawget(widget, "dwSlot") == 8 and sim.visible(widget) then widget:Click("LeftButton") end
end
C:type("vault-note", "for my alchemy")
sim.advance(1)
shot("bank-vault", C, "DawnwatchHub")
C:slash("/dw stock")
sim.advance(1)
shot("bank-stock", C, "DawnwatchHub")
B:slash("/dw bankrequests")
sim.advance(1)
shot("bank-requests-officer", B, "DawnwatchHub")
C:slash("/dw bankrequests")
sim.advance(1)
shot("bank-requests-member", C, "DawnwatchHub")
