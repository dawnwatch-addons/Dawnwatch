-- Pictures of the pages the bridges to other addons touch. Runs last. TrueSpy's stand-in is given to one
-- client by hand (the made-up guild of preview.lua was created before any addon was named).
local spy = { kos = { ["Grukk Skullsplitter"] = { reason = "camps the Rebel Camp road", added = 1 } },
	history = { ["Grukk Skullsplitter"] = { wins = 2, losses = 5 }, ["Zug Nightblade"] = { wins = 1, losses = 0 } } }
sim.addons[C.name] = { truespy = spy }
C:reload()
sim.advance(3)
C:unit("target", { name = "Grukk Skullsplitter", class = "ROGUE", level = 42, hostile = true, faction = "Horde" })
C:unit("mouseover", { name = "Zug Nightblade", class = "WARRIOR", level = 40, hostile = true, faction = "Horde" })
sim.advance(2)
C:slash("/dw watch")
sim.advance(1)
shot("watch-truespy", C, "DawnwatchHub")
C:slash("/dw settings")
sim.advance(1)
shot("settings-addons", C, "DawnwatchHub")
