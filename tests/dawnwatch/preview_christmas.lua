-- Pictures of the Christmas look (0.21.0) : the hub on 2 December with all of it, the whole screen so that the
-- hat, the gifts and the snow outside the window show ; and the switch on the Look page. Afterwards the calendar
-- goes back to the mock's own day (out of season), so the pictures after these show the hub as the rest of the
-- year. The snow is a still : each flake where its fall starts.
A.today = { month = 12, day = 2 }
A.ns.Christmas.Refresh()
A:slash("/dw home")
sim.advance(3)
shot("christmas", A, "")
-- Santa's sleigh (0.22.0) half-way across, flying right ; the game's reindeer and Great-father Winter stand in as
-- rough shapes where the scenes' camera puts them (the game draws its own models there)
A.screenTop = 800 -- the hub's top lies about 100 below the picture's, as here
A.ns.Sleigh.Fly()
sim.frames(3.75, 0.25)
shot("christmas-sleigh", A, "")
A.ns.Sleigh.Stop()
A.screenTop = nil
A:slash("/dw look")
sim.advance(1)
shot("christmas-look", A, "DawnwatchHub")
-- The New Year look : a moment with several shells up. Dawnwatch's own burst shows ; the game's model over it cannot
-- be drawn here.
A.today = { month = 12, day = 31 }
A.ns.Christmas.Refresh()
A:slash("/dw home")
A.models = {}
for _, shell in ipairs(A.ns.Fireworks.SHELLS) do A.models[shell[1]] = false end
A.screenTop = 800
A:slash("/dw newyear fire")
for _ = 1, 3 do
	sim.frames(0.9, 0.1)
	A.ns.Fireworks.Launch()
end
sim.frames(1.6, 0.1)
shot("newyear", A, "")
A.ns.Fireworks.Stop()
A.models, A.screenTop = nil, nil
A.today = nil
A.ns.Christmas.Refresh()
