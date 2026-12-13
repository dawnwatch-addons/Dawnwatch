-- Pictures for 0.28.0 : the sidebar in three groups, an officer's and a member's (Leading folded), the Find box
-- with the pages it found, and the Go To menu with the groups as headings.
A.rankIndex = 0
A:fire("GUILD_ROSTER_UPDATE", false)
sim.advance(3)
A:slash("/dw gear")
sim.advance(1)
shot("layout-officer", A, "DawnwatchHub")
A.ns.Hub.Close()

-- a member : Leading folded
local M = folk[7]
M.rankIndex = 4
M:fire("GUILD_ROSTER_UPDATE", false)
sim.advance(3)
M:slash("/dw home")
sim.advance(1)
shot("layout-member", M, "DawnwatchHub")
M.ns.Hub.Close()

A:slash("/dw find gear")
sim.advance(1)
shot("layout-find", A, "DawnwatchHub")
A:box("hub-search")._scripts.OnEscapePressed(A:box("hub-search"))

local go = sim.rect(A:button("Go To"))
A.cursor = { (go[1] + go[3]) / 2, go[2] - 2 }
A:click("Go To")
shot("layout-goto", A, "DawnwatchHub")
A.ns.Kit.CloseMenu()
A.ns.Hub.Close()
