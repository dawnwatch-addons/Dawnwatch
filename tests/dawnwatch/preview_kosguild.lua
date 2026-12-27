-- Picture for 0.48.0 : the KOS List with a whole guild on it. Names invented.
local O = folk[1]
O.ns.Spy.Kos("Morg Ironjaw", "ganks lowbies")
folk[2].ns.Spy.KosGuild("Black Hand", "camps the bridge at night")
O.ns.Spy.KosGuild("Red Moon", "")
sim.advance(8)
O:slash("/dw kos")
sim.advance(1)
shot("koslist-guild", O, "DawnwatchHub")
O.ns.Hub.Close()
