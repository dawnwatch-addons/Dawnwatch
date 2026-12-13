-- Pictures of the Requests, Events and Polls pages. Runs after preview.lua, with its guild (folk, A, B, C, D).

-- crafting requests : one for anyone, one asked of a crafter, one taken
A.ns.Requests.Ask({ item = "Heavy Mithril Gauntlet", amount = 2, recipe = 16408, mats = "B", note = "bars and silk in hand" })
sim.advance(2)
D.ns.Requests.Ask({ item = "Crimson Silk Robe", amount = 1, recipe = 19704, mats = "S", target = "Mira Vale" })
sim.advance(2)
folk[5].ns.Requests.Ask({ item = "Healing Potion", amount = 10, recipe = 17102, note = "for Saturday" })
sim.advance(2)
for _, request in ipairs(B.ns.Requests.List()) do
	if request.item == "Heavy Mithril Gauntlet" then B.ns.Requests.Take(request.id, true) end
end
sim.advance(3)
B:slash("/dw requests")
sim.advance(1)
shot("requests", B, "DawnwatchHub")

-- events and runs
folk[5].ns.Outings.Post({ type = "E", when = sim.server + 3 * 3600, title = "Guild photo at the Cathedral", place = "Southshore", note = "need a healer and one more" })
sim.advance(2)
A.ns.Outings.Post({ type = "E", when = sim.server + 2 * 86400, title = "Guild meeting at the Theramore docks", place = "Theramore docks", note = "Tabards on. Officers answer questions." })
sim.advance(2)
folk[7].ns.Outings.Post({ type = "E", when = sim.server + 5 * 86400, title = "Stranglethorn patrol", place = "Rebel Camp", note = "world PvP, bring a mount" })
sim.advance(2)
local soon
for _, outing in ipairs(B.ns.Outings.List()) do
	if outing.title:find("Scarlet", 1, true) then soon = outing.id end
end
B.ns.Outings.SignUp(soon, "Y", "T")
C.ns.Outings.SignUp(soon, "Y", "H")
D.ns.Outings.SignUp(soon, "Y", "D")
folk[7].ns.Outings.SignUp(soon, "M", "D")
folk[5].ns.Outings.SignUp(soon, "Y", "D")
folk[9].ns.Outings.SignUp(soon, "N", "-")
sim.advance(4)
B.calendar = { { title = "Molten Core opens", month = 12, monthDay = 9, hour = 20, minute = 0 } }
B:slash("/dw events")
sim.advance(1)
shot("events", B, "DawnwatchHub")

-- polls
A.ns.Polls.Start("Which night suits you for the guild meeting?", { "Friday", "Saturday", "Sunday afternoon" })
sim.advance(2)
folk[5].ns.Polls.Start("Next guild outing?", { "Stranglethorn patrol", "Scarlet Monastery", "Fishing contest", "A tavern night in Stormwind" })
sim.advance(2)
local night
for _, poll in ipairs(B.ns.Polls.List()) do
	if poll.question:find("night", 1, true) then night = poll.id end
end
for index, voter in ipairs({ C, D, folk[5], folk[6], folk[7], folk[8], folk[9] }) do
	voter.ns.Polls.Vote(night, ({ 2, 2, 1, 2, 3, 2, 1 })[index])
end
sim.advance(4)
B.ns.Polls.Vote(night, 2)
sim.advance(2)
B:slash("/dw polls")
sim.advance(1)
for _, widget in ipairs(B.widgets) do
	if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.poll and widget.item.poll.id == night then widget:Click() end
end
shot("polls", B, "DawnwatchHub")
