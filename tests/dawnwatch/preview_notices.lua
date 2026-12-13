-- Pictures for 0.24.0 : the bell by the minimap with two notices waiting (its count, the soft glow of something new),
-- and Settings, Notices. Everything is dismissed afterwards for the pictures after.
A.ns.Notices.Add({ key = "requests", kind = "requests", text = "2 requests you can make", open = function() end })
A.ns.Bell.Test()
sim.advance(1)
shot("bell", A, "DawnwatchBell,Minimap")
A.ns.Notices.DismissAll()
A:slash("/dw notices")
sim.advance(1)
shot("notices", A, "DawnwatchHub")
A.ns.Hub.Close()
