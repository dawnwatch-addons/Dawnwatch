-- Pictures for 0.48.0 : the Sharing page, and Patrol Points.
local J = folk[1]
J:slash("/dw sharing")
sim.advance(1)
shot("sharing", J, "DawnwatchHub")
J:slash("/dw points")
sim.advance(1)
shot("patrolpoints", J, "DawnwatchHub")
J.ns.Hub.Close()
