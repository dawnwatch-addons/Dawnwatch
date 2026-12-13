-- Scenes for preview.py : the Guild Chat and News pages, for the made-up guild of preview.lua (`folk`, `A`,
-- `B`, `C`, `D` and `GUILD` are that file's). Every name and every line here is invented.

-- an evening's guild chat, a few seconds to a few minutes apart
local said = {
	{ 9, "Good morning from Duskwood. The fog is thick enough to cut today." },
	{ 10, "Morning Ilsa. I am fishing off the Theramore docks if anyone needs Oily Blackmouth." },
	{ 5, "Reminder that the guild bank tab for cloth is full again. Take what you need for your tailoring before I sell the rest." },
	{ 6, "Has anyone got a spare Wool Cloth or twenty? First aid is stuck." },
	{ 3, "Check your mail, Finn." },
	{ 6, "You are a star, thank you." },
	{ 2, "Evening all. Anyone seen the Horde group near Nesingwary's today?" },
	{ 4, "Two rogues at the bridge an hour ago. Grukk again." },
	{ 3, "I can heal if someone wants to clear them out." },
	{ 5, "Count me in. Give me five minutes, I am at the bank in Stormwind." },
	{ 7, "Selling |cff1eff00|Hitem:4306::::::::40:::::|h[Silk Cloth]|h|r, two stacks, or trade for |cffffffff|Hitem:3860::::::::40:::::|h[Mithril Bar]|h|r" },
	{ 2, "I will take the silk. Mail it over and I will send the bars back." },
	{ 8, "Does anyone have the pattern for the Crimson Silk Robe? I have sixteen bolts of silk, the thread, and nobody in Theramore seems to sell the pattern any more, so if you have seen it on a vendor or at the auction house let me know." },
	{ 3, "Mira makes it. Look her up in Artisans." },
	{ 3, "I do! Whisper me the mats when you are ready." },
	{ 6, "Scarlet Monastery tonight at nine, three of us so far. Need a healer and one more." },
	{ 8, "Hilde here, I can come along if you wait for the boat." },
	{ 1, "Meeting Saturday, eight bells, Theramore docks. Tabards on, and bring your questions for the officers." },
	{ 6, "Dinged 38!" },
	{ 2, "Grats Finn!" },
	{ 4, "Well done. Twelve more to go." },
	{ 5, "On my way to the bridge now. Who is riding?" },
	{ 7, "Me and Tolen. Meet at the Rebel Camp." },
	{ 1, "Watch the road south of the camp, they like to wait there." },
}
for index, line in ipairs(said) do
	sim.guildChat(GUILD, folk[line[1]].name, line[2])
	sim.advance(20 + (index * 37) % 140)
end
sim.guildChat(GUILD, "hildemarsh", "posting from the sofa, back in ten", { flags = "DISCORD", discord = { userID = 12, globalName = "hildemarsh", lastOnlineName = "Hilde Marsh" } })
sim.advance(30)
A:slash("/dw chat")
A:type("chat-input", "Riding now. Brann, wait for me at the camp")
shot("chat", A, "DawnwatchHub")
A:type("chat-input", "")

-- news : what the game's own log tells of the last days, then an evening seen live
sim.logEvent(GUILD, "promote", "Song Sky", "Edda Stone", "Officer", 6 * 86400 + 3 * 3600)
sim.logEvent(GUILD, "join", "Ulric Dane", nil, nil, 4 * 86400 + 7 * 3600)
sim.logEvent(GUILD, "quit", "Wystan Low", nil, nil, 2 * 86400 + 5 * 3600)
sim.logEvent(GUILD, "join", "Tamsin Reed", nil, nil, 30 * 3600)
sim.logEvent(GUILD, "remove", "Edda Stone", "Corwin Blackmoor", nil, 22 * 3600)
A:fire("GUILD_EVENT_LOG_UPDATE")
local function Read()
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
end
folk[9].level = 39
Read()
sim.advance(3 * 3600)
folk[10].level = 36
sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Wren Dale", class = "HUNTER", level = 6 }
Read()
sim.advance(100 * 60)
A.level = 43
Read()
sim.advance(55 * 60)
sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Yorick Thane")
sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Yorick Thane", class = "WARLOCK", level = 14 }
Read()
sim.advance(25 * 60)
C.level = 40
Read()
sim.advance(11 * 60)
for index, extra in ipairs(sim.extras) do
	if extra.name == "Quill Ember" then table.remove(sim.extras, index) break end
end
Read()
sim.advance(4 * 60)
folk[6].level = 38
Read()
sim.advance(40)
A:slash("/dw news")
for _, widget in ipairs(A.widgets) do
	local item = rawget(widget, "item")
	if widget._kind == "Button" and rawget(widget, "cheer") and sim.visible(widget) and item and item.entry.who == "Mira Vale" then widget.cheer:Click() end
end
shot("news", A, "DawnwatchHub")
