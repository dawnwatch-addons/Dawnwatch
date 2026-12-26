-- Pictures for 0.46.0 : the KOS List, the Avoid List as an officer and a member see it, its warning. Names invented.
local O, M = folk[1], folk[2]
O.rankIndex = 0
for _, client in ipairs({ O, M }) do client:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(10)
M.ns.Spy.Kos("Grukk Bloodtusk", "camps the bridge at night")
folk[3].ns.Spy.Kos("Grukk Bloodtusk", "Killed me twice")
folk[4].ns.Spy.Kos("Zagra Fellblade", "Killed me twice")
folk[5].ns.Spy.Kos("Morg Ironjaw", "")
O.ns.Avoid.Put("p", "Sneaky Rat", "won the staff on need and left the group", "ROGUE")
sim.advance(2)
O.ns.Avoid.Put("g", "Ninja Club", "take ore while others fight for it")
sim.advance(2)
O.ns.Avoid.Put("p", "Greedy Hand", "sells runs, then logs out", "MAGE")
sim.advance(8)
O:slash("/dw kos")
sim.advance(1)
shot("koslist", O, "DawnwatchHub")
O:slash("/dw avoid")
sim.advance(1)
shot("avoid-officer", O, "DawnwatchHub")
M:slash("/dw avoid")
sim.advance(1)
shot("avoid-member", M, "DawnwatchHub")
M.ns.Hub.Close()
M.ns.Avoid.Test()
shot("avoid-warning", M, "DawnwatchAvoid")
M:click("OK")
-- pages no other picture shows
for _, page in ipairs({ "patrols", "overlordreport", "fieldreviews", "raidplanner", "forming", "bankledger", "consumables" }) do
	O:slash("/dw " .. page)
	sim.advance(1)
	if O.ns.Hub.Current() == page then shot("page-" .. page, O, "DawnwatchHub") end
end
O.ns.Hub.Close()
