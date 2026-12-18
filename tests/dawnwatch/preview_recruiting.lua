-- Pictures of the Recruiting section (0.19.0) : Post, Prospects ; and the pages that gained a part : Look (keys),
-- Automatic (new members), News (Welcome on a join). Runs after preview.lua. Every name is invented.

A.rankIndex, B.rankIndex = 0, 1
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)

-- Post : the officers' two ads, and Trade posted in by the other officer a while ago
A.ns.Posting.SaveAd(nil, "Raiders", "{guild} raids on Tuesdays and Thursdays from 8 pm: tanks and healers wanted for the first raids. Whisper me.")
sim.advance(3)
B:slash("/dw post")
local function PostIn(client, number)
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and item.channel and item.channel.number == number then return widget.post end
	end
end
PostIn(B, 2):Click()
sim.advance(12 * 60)
A:slash("/dw post")
sim.advance(1)
shot("recruiting-post", A, "DawnwatchHub")

-- Post (0.19.1) : the second ad chosen and changed, not saved yet
for _, widget in ipairs(A.widgets) do
	local item = rawget(widget, "item")
	if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and item.key == 2 and item.channel == nil then
		widget:Click()
		break
	end
end
A:type("ad-text", "{guild} raids on Tuesdays and Thursdays from 8 pm. Tanks and healers wanted for our first raids: whisper me, or ask any officer about a trial run.")
sim.advance(1)
shot("recruiting-post-edit", A, "DawnwatchHub")

-- Post (0.40.0) : a member whose rank may invite : the officers' ads to post, nothing to change them with
C:slash("/dw post")
sim.advance(1)
shot("recruiting-post-member", C, "DawnwatchHub")
C.ns.Hub.Close()

-- Prospects : two zones scanned
sim.whoWorld = {
	{ name = "Ayla Brightwood", guild = "", level = 24, class = "PRIEST", zone = "Stranglethorn Vale" },
	{ name = "Elric Fen", guild = "", level = 33, class = "PALADIN", zone = "Stranglethorn Vale" },
	{ name = "Bran Hollow", guild = "Iron Vanguard", level = 30, class = "WARRIOR", zone = "Stranglethorn Vale" },
	{ name = "Selwyn Ash", guild = "", level = 41, class = "MAGE", zone = "Stranglethorn Vale" },
	{ name = "Tamsin Reedwater", guild = "", level = 38, class = "HUNTER", zone = "Stranglethorn Vale" },
	{ name = "Dorn Ashby", guild = "", level = 44, class = "ROGUE", zone = "Duskwood" },
	{ name = "Pell Barrow", guild = "", level = 27, class = "WARLOCK", zone = "Duskwood" },
	{ name = "Hesta Quill", guild = "", level = 22, class = "DRUID", zone = "Duskwood" },
}
A.ns.Store.Set("prospects", true)
A.ns.Store.Set("prospectZone", "here")
A:slash("/dw prospects")
A:click("Scan")
sim.advance(1)
sim.advance(3600)
A.ns.Store.Set("prospectZone", "")
local zones = A.ns.Prospects.Zones()
for index, name in ipairs(zones) do
	if name == "Stranglethorn Vale" then A.ns.Prospects.Step(index - 1) end
end
A:click("Scan")
sim.advance(1)
A.ns.Prospects.Mark("Elric Fen", "C")
A.ns.Prospects.Mark("Selwyn Ash", "R")
sim.advance(1)
shot("recruiting-prospects", A, "DawnwatchHub")

-- the keys, at the foot of Look ; new members on Automatic
A:slash("/dw look")
sim.advance(1)
shot("look-keys", A, "DawnwatchHub")
A:slash("/dw automatic")
sim.advance(1)
shot("automatic-welcome", A, "DawnwatchHub")

-- News : a join with Welcome
sim.extras[#sim.extras + 1] = { name = "Wren Dale", guild = GUILD or A.guild, level = 12, class = "HUNTER" }
sim.guildSystem(A.guild, "ERR_GUILD_JOIN_S", "Wren Dale")
sim.advance(2)
C:slash("/dw news")
sim.advance(1)
shot("news-welcome", C, "DawnwatchHub")
