-- Pictures of the Officers page and of Home with the guild's profile and a notice. Runs after preview.lua.

A.rankIndex, B.rankIndex = 0, 1
for index = 3, #folk do folk[index].rankIndex = index % 3 == 0 and 2 or 3 end
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)
A.ns.Officers.WriteProfile({ motto = "The dawn holds the line.", about = "Alliance regulars out of Theramore. Raids, world PvP and stories told by the fire.", link = "discord.gg/crimsondawn" })
sim.advance(2)
B.ns.Officers.PostNotice("Guild meeting moved to Sunday", "Same place, eight bells. Bring a friend who wants to join.")
sim.advance(2)
A.ns.Officers.PostNotice("Recruiting healers and smiths", "Send them to an officer for a word before the invite.")
sim.advance(2)
A:slash("/dw officers")
sim.advance(1)
shot("officers", A, "DawnwatchHub")
C.motd = "Guild meeting Sunday, eight bells, Theramore docks. Tabards on."
C:slash("/dw home")
sim.advance(1)
shot("home-member", C, "DawnwatchHub")
C:slash("/dw board")
shot("board-notices", C, "DawnwatchHub")

-- Coverage
A:slash("/dw coverage")
sim.advance(20)
shot("coverage", A, "DawnwatchHub")
