-- Scenarios for 0.19.0 (the user, 2026-11-24 : "the recruiting section for our officers. I want it to be easy to post
-- messages to General, Trade, Looking For Guild, etc. ... easy to welcome new members for all users of dawnwatch,
-- (optionally) ... a potential member view, that scans /who for guildless characters in different zones, and keeps
-- them in history ... a light feature and can be turned on and off" ; then "rebind /dw to J and make guild shift+J,
-- (this will also have to overwrite kinfolk if kinfolk has already replaced that keybind)").
-- Joined to scenarios.lua by run.py. Every name is invented.

-- Song Sky the Guild Master, Brann Oakheart an officer ; the rest members.
local function Officers(sim, A, B)
	A.rankIndex = 0
	if B then B.rankIndex = 1 end
	for _, client in ipairs(sim.clients) do
		if client.online then client:fire("GUILD_ROSTER_UPDATE", false) end
	end
	sim.advance(5)
end

-- The visible row of a list whose item passes `match`, and that row.
local function RowOf(sim, client, match)
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and match(item) then return widget end
	end
	return nil
end

local function PostIn(sim, client, number)
	local row = RowOf(sim, client, function(item) return item.channel and item.channel.number == number end)
	return row and row.post
end

local function Prospect(sim, client, name)
	return RowOf(sim, client, function(item) return item.entry and item.entry.name == name and item.entry.zone ~= nil and item.entry.times ~= nil end)
end

scenario("recruiting, post: officers keep the guild's ads together and post one in a channel with a click", function(sim, check)
	local A, B, C = Guild(sim, 3)
	Officers(sim, A, B)
	C.canInvite = false -- (0.40.0 : a member whose rank may invite has Post)
	check(not C.ns.Hub.Has("posting") and not C.ns.Hub.Has("prospects") and not C.ns.Hub.Has("recruits"), "a member whose rank may not invite has no recruiting pages")
	A:slash("/dw post")
	check(A.ns.Hub.Current() == "posting" and A:button("Prospects") ~= nil and A:button("Recruits") ~= nil and A:button("Interview") ~= nil,
		"/dw post opens Post, in the Recruiting section with Prospects, Recruits and Interview")
	check(A:sees("Dawnwatch's own texts") and A:sees(GUILD .. " is recruiting players of every level"), "Dawnwatch's own ad until an officer writes one, the guild's name filled in")
	local channels = A.ns.Posting.Channels()
	check(#channels == 3 and A:sees("1. General - Stranglethorn Vale") and A:sees("2. Trade - City") and A:sees("4. LookingForGroup"),
		"the channels the player is in, as the game lists them, its header left out", #channels)

	local line = GUILD .. " is recruiting players of every level: levelling, dungeons, raids and world PvP together. Whisper me to join or to ask anything."
	PostIn(sim, A, 2):Click()
	check(#sim.channelSaid == 1 and sim.channelSaid[1].name == "Trade - City" and sim.channelSaid[1].text == line and sim.channelSaid[1].from == A,
		"one click says the ad in Trade, as the officer", sim.channelSaid[1] and sim.channelSaid[1].text)
	check(A:sees("Posted in Trade - City."), "and says so")
	sim.advance(3)
	B:slash("/dw post")
	check(B:sees("the guild posted here just now, Song Sky"), "the other officer sees where the guild posted, and who")
	PostIn(sim, B, 2):Click()
	check(#sim.channelSaid == 1 and PostIn(sim, B, 2):GetLabel() == "Post Again?" and B:sees("Song Sky posted in Trade - City just now. Click again to post anyway."),
		"another post there so soon asks twice: nothing is said yet")
	PostIn(sim, B, 2):Click()
	check(#sim.channelSaid == 2 and sim.channelSaid[2].from == B, "the second click posts")
	sim.advance(20 * 60)
	PostIn(sim, B, 2):Click()
	check(#sim.channelSaid == 3, "a quarter of an hour on, one click again")

	-- a second ad, written once for every officer, in a box of several lines (0.19.1)
	A:click("New Ad")
	check(A:box("ad-text") ~= nil and A:box("ad-text")._multi == true, "the ad is written in a box of several lines")
	A:type("ad-title", "Raiders")
	A:type("ad-text", "{guild} raids on Tuesdays and Thursdays: tanks and healers wanted. Whisper me.")
	local said = GUILD .. " raids on Tuesdays and Thursdays: tanks and healers wanted. Whisper me."
	check(A:sees("Raiders *") and A:sees("Not saved yet") and #B.ns.Posting.Texts().ads == 1, "typed, it is marked not saved, and the other officer has nothing yet")
	check(A:sees(said) and A:sees(#said .. " of 255"), "shown as it will read while it is typed, counted with the guild's name filled in", #said)
	A:click("Save")
	sim.advance(5)
	local texts, own = B.ns.Posting.Texts()
	check(#texts.ads == 2 and texts.ads[2][1] == "Raiders" and own == false, "a new ad reaches the other officer, and the texts are the officers' now")
	check(A:sees(said) and not A:sees("Not saved yet") and not A:sees("Raiders *"), "it is the one chosen, saved")
	local ok, why = A.ns.Posting.SaveAd(nil, "Long", string.rep("a", 256))
	check(not ok and why:find("255", 1, true) ~= nil, "an ad longer than a chat line is refused", why)
	local before = #sim.channelSaid
	check(not C.ns.Posting.SaveAd(nil, "Mine", "Join us") and C.ns.Posting.Post(1, 4, true) == nil and #sim.channelSaid == before, "a member writes and posts none of the guild's ads")

	-- the game will not take the line from an addon : it waits in the chat box, aimed at the channel
	A.channelBlocked = true
	PostIn(sim, A, 4):Click()
	sim.advance(1)
	check(A.chatBox.shown and A.chatBox.kind == "CHANNEL" and A.chatBox.channelTarget == 4 and A.chatBox.text == GUILD .. " raids on Tuesdays and Thursdays: tanks and healers wanted. Whisper me.",
		"refused by the game, the ad waits in the chat box, aimed at the channel", A.chatBox.text)
	check(A:sees("it waits in your chat box"), "and the officer is told to press Enter")
	A:pressEnterInChatBox()
	sim.advance(3)
	local last = B.ns.Posting.Last("LookingForGroup")
	local own = A.ns.Posting.Last("LookingForGroup")
	check(sim.channelSaid[#sim.channelSaid].name == "LookingForGroup" and own and own.by == "Song Sky" and last and last.by == "Song Sky", "sent with Enter, it counts as posted, here and for every officer")
	A.channelBlocked = false

	-- Trade outside a city : not open
	A.channels[2].active = false
	A:click("Refresh")
	check(not PostIn(sim, A, 2):IsEnabled() and A:sees("not open here") and select(2, A.ns.Posting.Post(1, 2)) == "channel", "a channel that is not open here cannot be posted in")

	-- editing (0.19.1) : Enter saves, no line break is kept
	local function Ad(key) return RowOf(sim, A, function(item) return item.key == key and item.channel == nil end) end
	local eight = "{guild} raids on Tuesdays and Thursdays from 8 pm: tanks and healers wanted."
	A:type("ad-text", eight)
	A:type("ad-text", eight .. "\n")
	sim.advance(5)
	check(B.ns.Posting.Texts().ads[2][2] == eight and A:box("ad-text") ~= nil and A:box("ad-text"):GetText() == eight, "Enter in the box saves the ad, and no line break is kept",
		B.ns.Posting.Texts().ads[2][2])
	A:type("ad-text", "Line one\nline two")
	check(A:box("ad-text"):GetText() == "Line one line two", "the breaks in a pasted text become spaces", A:box("ad-text"):GetText())
	-- what was typed waits while another text is chosen
	Ad(1):Click()
	check(A:box("ad-text"):GetText() == B.ns.Posting.Texts().ads[1][2] and A:sees("Raiders *"), "another ad chosen: it shows as saved, and the one typed in is marked")
	Ad(2):Click()
	check(A:box("ad-text"):GetText() == "Line one line two", "back to it, what was typed is still there")
	A:click("Undo")
	check(A:box("ad-text"):GetText() == eight and not A:sees("Raiders *"), "Undo: back to what is saved")
	-- the order, for every officer
	A:click("Move Up")
	sim.advance(5)
	check(B.ns.Posting.Texts().ads[1][1] == "Raiders" and B.ns.Posting.Texts().ads[2][1] == "Recruiting" and not A:button("Move Up"):IsEnabled(),
		"Move Up puts the ad first, for every officer; the first cannot move further")
	-- a copy, then {guild} put where the cursor is
	A:click("Copy")
	check(A:box("ad-title"):GetText() == "Copy of Raiders" and A:sees("Copy of Raiders *") and #A.ns.Posting.Texts().ads == 2, "Copy: a new ad from the chosen one, not saved yet")
	A:type("ad-text", "Join  tonight.")
	A:box("ad-text"):SetCursorPosition(5)
	A:click("Insert {guild}")
	check(A:box("ad-text"):GetText() == "Join {guild} tonight." and not A:button("Insert {name}"):IsEnabled(), "Insert {guild} puts it at the cursor; {name} is for the whispers only",
		A:box("ad-text"):GetText())
	-- posting what is not saved yet saves it first
	local heard = #sim.channelSaid
	PostIn(sim, A, 1):Click()
	sim.advance(5)
	check(#sim.channelSaid == heard + 1 and sim.channelSaid[#sim.channelSaid].text == "Join " .. GUILD .. " tonight." and #B.ns.Posting.Texts().ads == 3
		and A:sees("Saved for every officer. Posted in General"), "Post with changes not saved: saved for every officer first, then posted", sim.channelSaid[#sim.channelSaid].text)

	-- the whispers' texts, chosen on the same list
	Ad("pitch"):Click()
	check(A:sees("Whisper to a potential member") and A:box("ad-title") == nil and A:button("Insert {name}"):IsEnabled() and not PostIn(sim, A, 1):IsEnabled(),
		"a whisper chosen: no title, {name} can be put in, and it is not posted in a channel")
	A:type("ad-text", "Hey {name}, {guild} would love to have you. Want an invite?")
	check(A:sees("Hey (their name), " .. GUILD .. " would love to have you."), "shown as it will read, the name marked")
	A:enter("ad-text")
	sim.advance(5)
	check(B.ns.Posting.Texts().pitch == "Hey {name}, {guild} would love to have you. Want an invite?" and B.ns.Posting.Fill(B.ns.Posting.Texts().pitch, "Ayla Brightwood") == "Hey Ayla, " .. GUILD .. " would love to have you. Want an invite?",
		"the whisper to a potential member is the officers', with the name and the guild filled in")
	-- 0.40.0 : a guildmate's word of a post is taken (the ranks that may invite post too ; only each player's own game
	-- says whose rank may)
	A:hear(C.wire, A.ns.Protocol.Encode("RP", { chan = "LocalDefense - Stranglethorn Vale", ad = 1 }))
	check(A.ns.Posting.Last("LocalDefense - Stranglethorn Vale") ~= nil and A.ns.Posting.Last("LocalDefense - Stranglethorn Vale").by == "Mira Vale",
		"a guildmate's word of a post is taken, with their name")
	A:hear("Varn Holloway", A.ns.Protocol.Encode("RP", { chan = "WorldDefense", ad = 1 }))
	check(A.ns.Posting.Last("WorldDefense") == nil, "a word of a post from someone outside the guild is not taken")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("recruiting, post 0.40.0: a member whose rank may invite posts the officers' ads as they are; only officers write, change, move and remove them", function(sim, check)
	local A, B, C = Guild(sim, 3)
	Officers(sim, A)
	B.canInvite, C.canInvite = true, false
	A:slash("/dw post")
	A:click("New Ad")
	A:type("ad-title", "Raiders")
	A:type("ad-text", "{guild} raids on Tuesdays: tanks wanted.")
	A:click("Save")
	sim.advance(5)
	check(B.ns.Hub.Has("posting") and not B.ns.Hub.Has("prospects") and not B.ns.Hub.Has("recruits") and not B.ns.Hub.Has("interview"),
		"a member whose rank may invite has Post, and no other recruiting page")
	check(not C.ns.Hub.Has("posting"), "one whose rank may not has none")
	B:slash("/dw post")
	check(B.ns.Hub.Current() == "posting" and B:sees("Raiders") and B:sees("Only officers write, change and remove them"), "Post shows them the officers' ads")
	check(B:box("ad-text") == nil and B:box("ad-title") == nil and B:button("Save") == nil and B:button("New Ad") == nil and B:button("Remove") == nil
		and B:button("Move Up") == nil and B:button("Copy") == nil, "with nothing to write or change them with")
	check(not B:sees("Whisper: prospect") and not B:sees("Whisper: new member"), "and not the officers' whispers")
	local second = RowOf(sim, B, function(item) return item.key == 2 and item.channel == nil end)
	check(second ~= nil, "the second ad on their list")
	if second then second:Click() end
	check(B:sees(GUILD .. " raids on Tuesdays: tanks wanted."), "chosen, it shows as it will read")
	PostIn(sim, B, 2):Click()
	check(#sim.channelSaid == 1 and sim.channelSaid[1].from == B and sim.channelSaid[1].text == GUILD .. " raids on Tuesdays: tanks wanted.",
		"one click posts it as it is, said by them", sim.channelSaid[1] and sim.channelSaid[1].text)
	sim.advance(3)
	local last = A.ns.Posting.Last("Trade - City")
	check(last and last.by == "Brann Oakheart", "the officers see where they posted, and who")
	local ok, why = B.ns.Posting.SaveAd(1, "Mine", "Join us")
	check(not ok and why == "Only officers change the guild's ads.", "they cannot change an ad any other way", tostring(why))
	check(not B.ns.Posting.SaveAd(nil, "Mine", "Join us") and not B.ns.Posting.RemoveAd(1) and not B.ns.Posting.MoveAd(2, -1) and not B.ns.Posting.SaveText("pitch", "hi"),
		"nor add, remove or move one, nor rewrite a whisper")
	sim.advance(5)
	check(#A.ns.Posting.Texts().ads == 2 and A.ns.Posting.Texts().ads[1][1] == "Recruiting" and A.ns.Posting.Texts().ads[2][1] == "Raiders", "the officers' ads are as they were")
	-- a rank that loses the right : the page goes, and nothing posts
	B.canInvite = false
	B:slash("/dw home")
	check(not B.ns.Hub.Has("posting") and B.ns.Posting.Post(1, 2, true) == nil and #sim.channelSaid == 1, "a rank that may no longer invite posts nothing")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("recruiting, prospects: an officer scans /who zone by zone and keeps players without a guild, lightly", function(sim, check)
	sim.whoWorld = {
		{ name = "Ayla Brightwood", guild = "", level = 24, class = "PRIEST", zone = "Stranglethorn Vale" },
		{ name = "Elric Fen", guild = "", level = 33, class = "PALADIN", zone = "Stranglethorn Vale" },
		{ name = "Bran Hollow", guild = "Iron Vanguard", level = 30, class = "WARRIOR", zone = "Stranglethorn Vale" },
		{ name = "Cora Vale", guild = "", level = 5, class = "MAGE", zone = "Stranglethorn Vale" },
		{ name = "Mira Vale", guild = GUILD, level = 40, class = "PRIEST", zone = "Stranglethorn Vale" },
		{ name = "Dorn Ashby", guild = "", level = 44, class = "ROGUE", zone = "Duskwood" },
	}
	local A, B, C = Guild(sim, 3)
	Officers(sim, A, B)
	A.whoPanelLoaded = true
	A:slash("/dw prospects")
	check(A.ns.Hub.Current() == "prospects" and A:sees("Switch on Keep Potential Members"), "/dw prospects: off at first, and it says how to start")
	check(not A.ns.Prospects.Scan() and #(A.whoAsked or {}) == 0, "off, nothing is asked")
	-- an answer to someone else's /who while it is off : not read
	A.env.C_FriendList.SetWhoToUi(true)
	A.env.C_FriendList.SendWho('z-"Stranglethorn Vale"')
	sim.advance(1)
	check(A.ns.Prospects.Count() == 0, "switched off, a /who answer is not even read")
	A.whoPanel:Hide() -- (the officer closes the game's who window their /who opened)

	A:click("Keep potential members")
	A:click("Every zone in turn  v")
	A:click("The zone I am in")
	check(A.ns.Store.Setting("prospects") == true and A:sees("Next: Stranglethorn Vale"), "switched on, asking about the zone the officer is in")
	A.env.C_FriendList.SetWhoToUi(false)
	A:click("Scan")
	check(A.whoAsked[#A.whoAsked] == 'z-"Stranglethorn Vale" 10-60' and A.whoToUi == true, "one /who, the game's own form, from level 10, answers asked to come as the event")
	sim.advance(1)
	check(A.ns.Prospects.Count() == 2 and A.ns.Prospects.Get("Ayla Brightwood") and A.ns.Prospects.Get("Elric Fen"), "the two without a guild kept: not one in a guild, nor below level 10, nor a guildmate", A.ns.Prospects.Count())
	check(A:sees("Stranglethorn Vale: 4 found, 2 without a guild, 2 new.") and A:sees("Elric Fen"), "the page says what the scan found and lists them")
	check(A.whoToUi == false and not A.whoPanel:IsShown(), "the game's who window, opened by the answer, is closed again, and answers go back to chat")
	check(not A.ns.Prospects.Scan() and A.ns.Prospects.Wait() > 0, "a second /who at once waits for the server")
	local line = A.env.DawnwatchDB.guilds[GUILD].prospects["Elric Fen"]
	check(type(line) == "string" and #line < 60, "each kept as one short line", tostring(line))

	-- every zone in turn
	A:click("The zone I am in  v")
	A:click("Every zone in turn")
	local zones = A.ns.Prospects.Zones()
	local at
	for index, name in ipairs(zones) do if name == "Duskwood" then at = index end end
	A.ns.Prospects.Step(at - 1)
	check(A:sees("Next: Duskwood"), "< and > move through the zones", A.ns.Prospects.NextZone())
	sim.advance(6)
	A:click("Scan")
	sim.advance(1)
	check(A.ns.Prospects.Get("Dorn Ashby") ~= nil and A.ns.Prospects.NextZone() == zones[at + 1], "the next zone's guildless kept, and the turn moves on")

	-- whisper, recruit, hide
	Prospect(sim, A, "Elric Fen").whisper:Click()
	sim.advance(1)
	check(A.chatBox.target == "Elric Fen" and A.chatBox.text == "Hi Elric! I'm an officer of " .. GUILD .. ". We're recruiting and you're not in a guild yet: would you like an invite, or to hear more first?"
		and A.ns.Prospects.Get("Elric Fen").state == "C", "Whisper drafts the officers' whisper to them, and marks them whispered", A.chatBox.text)
	Prospect(sim, A, "Dorn Ashby").recruit:Click()
	sim.advance(5)
	local record = B.ns.Recruits.Find("Dorn Ashby")
	check(record and record.fields.class == "ROGUE" and record.fields.level == 44 and record.fields.where == "/who in Duskwood" and A.ns.Prospects.Get("Dorn Ashby").state == "R",
		"Add Recruit gives them a record every officer has, with what /who told")
	Prospect(sim, A, "Ayla Brightwood").hide:Click()
	check(A.ns.Prospects.Get("Ayla Brightwood").state == "N" and Prospect(sim, A, "Ayla Brightwood") == nil, "Hide: not interested, off the list, still kept")

	-- a /who of the officer's own is read too ; a player who found a guild is dropped
	sim.whoWorld[1].guild = "Iron Vanguard"
	sim.whoWorld[#sim.whoWorld + 1] = { name = "Fenna Moss", guild = "", level = 18, class = "DRUID", zone = "Stranglethorn Vale" }
	A.env.C_FriendList.SetWhoToUi(true)
	A.env.C_FriendList.SendWho('z-"Stranglethorn Vale" 1-60')
	sim.advance(1)
	check(A.ns.Prospects.Get("Ayla Brightwood") == nil and A.ns.Prospects.Get("Fenna Moss") ~= nil and A.ns.Prospects.Get("Elric Fen").times == 2,
		"the officer's own /who is read: one who joined a guild is dropped, a newcomer kept, a known one seen again")
	check(A.ns.Prospects.Get("Cora Vale") == nil, "below the lowest level, not kept even from a wider /who")
	-- a prospect joins the guild : a member now
	sim.extras[#sim.extras + 1] = { name = "Elric Fen", guild = GUILD, level = 33, class = "PALADIN" }
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(3)
	check(A.ns.Prospects.Get("Elric Fen") == nil, "one who joins the guild is no longer a potential member")

	-- light : a limit, and the unseen are forgotten
	A.ns.Config.PROSPECTS_MOST = 2
	for index = 1, 5 do sim.whoWorld[#sim.whoWorld + 1] = { name = "Walker " .. index .. "son", guild = "", level = 20 + index, class = "MAGE", zone = "Westfall" } end
	A.env.C_FriendList.SendWho('z-"Westfall"')
	sim.advance(1)
	check(A.ns.Prospects.Count() == 2, "never more kept than the limit", A.ns.Prospects.Count())
	A.ns.Config.PROSPECTS_MOST = 200
	sim.jump(22 * 86400)
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(3)
	check(A.ns.Prospects.Count() == 0, "three weeks unseen, forgotten", A.ns.Prospects.Count())

	-- what the server or the realm does not allow
	A.whoPanel:Hide() -- (the officer closed the game's who window their own /who opened)
	A.whoSilent = true
	sim.advance(10)
	A:click("Scan")
	sim.advance(10)
	check(A:sees("the server did not answer") and A.whoToUi == false, "no answer: given up after a while, and answers go back to chat")
	A.whoSilent = nil
	A.whoRule = true
	local refused, said = A.ns.Prospects.Scan()
	check(not refused and said:find("rules turn /who off", 1, true) ~= nil, "a realm whose rules turn /who off is told so")
	A.whoRule = nil
	A.whoHidden = true
	A.env.C_FriendList.SendWho('z-"Duskwood"')
	sim.advance(1)
	check(A.ns.Prospects.Get("Dorn Ashby") == nil and #A.errors == 0, "hidden names are left out, without an error")
	A.whoHidden = nil

	-- a member : no page, and nothing kept even with the switch on
	C.ns.Store.Set("prospects", true)
	C.env.C_FriendList.SetWhoToUi(true)
	C.env.C_FriendList.SendWho('z-"Duskwood"')
	sim.advance(1)
	check(C.ns.Prospects.Count() == 0 and not C.ns.Hub.Has("prospects"), "a member keeps none")
	A:click("Clear History")
	A:click("Really Clear?")
	check(A.ns.Prospects.Count() == 0, "Clear History, twice, empties it")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("welcome: a join offers Welcome in chat to everyone, one click says it, nothing is said by itself", function(sim, check)
	local A, B, C = Guild(sim, 3)
	Officers(sim, A)
	B.combat = true
	sim.extras[#sim.extras + 1] = { name = "Wren Dale", guild = GUILD, level = 12, class = "HUNTER" }
	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Wren Dale")
	sim.advance(2)
	-- (the name may be in its class colour : looked for apart from the rest)
	local function Line(client, name)
		for _, text in ipairs(client.chat) do
			if text:find(name or "Wren Dale", 1, true) and text:find("joined the guild.", 1, true) then return text end
		end
		return nil
	end
	local seen = Line(B)
	local handle = seen and seen:match("|Haddon:Dawnwatch:welcome:(%d+)|h")
	check(handle ~= nil and seen:find("[Welcome Them]", 1, true) and not seen:find("welcomew", 1, true), "a member gets a line with Welcome Them (in a fight too: it is only a line)", seen)
	local officer = Line(A) and Line(A):match("|Haddon:Dawnwatch:welcomew:(%d+)|h")
	check(officer ~= nil, "an officer's line also offers the guild's welcome whisper")
	B:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(30)
	check(#B.spoken == 0 and #A.spoken == 0 and #C.spoken == 0, "nobody says anything by themselves")
	B.combat = false
	B:link("addon:Dawnwatch:welcome:" .. tostring(handle))
	check(#B.spoken == 1 and B.spoken[1].text == "Welcome to " .. GUILD .. ", Wren!" and B.spoken[1].kind == "GUILD", "one click says the welcome in guild chat", B.spoken[1] and B.spoken[1].text)
	B:link("addon:Dawnwatch:welcome:" .. tostring(handle))
	check(#B.spoken == 1 and B:said("You have welcomed Wren already."), "once")
	check(not B:said("That call is gone."), "the call links leave a welcome link alone")
	B:slash("/dw news")
	local done = RowOf(sim, B, function(item) return item.entry and item.entry.kind == "join" and item.entry.who == "Wren Dale" end)
	check(done and done.cheer:GetLabel() == "Welcomed" and not done.cheer:IsEnabled(), "News shows it done")
	B:reload()
	sim.advance(20)
	B:slash("/dw news")
	done = RowOf(sim, B, function(item) return item.entry and item.entry.kind == "join" and item.entry.who == "Wren Dale" end)
	check(done and done.cheer:GetLabel() == "Welcomed", "still done after a reload")
	-- a join only the roster shows (no line from the game) is offered too
	sim.extras[#sim.extras + 1] = { name = "Hale Rowan", guild = GUILD, level = 20, class = "WARRIOR" }
	B:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
	check(Line(B, "Hale Rowan") ~= nil, "a join seen only in the roster is offered as well")
	-- a welcome of one's own, from the News page
	C:slash("/dw automatic")
	C:type("welcome-line", "Hey {name}, glad you're here!")
	C:enter("welcome-line")
	C:slash("/dw news")
	local row = RowOf(sim, C, function(item) return item.entry and item.entry.kind == "join" and item.entry.who == "Wren Dale" end)
	check(row and row.cheer:GetLabel() == "Welcome" and row.cheer:IsEnabled(), "News offers Welcome on a recent join")
	row.cheer:Click()
	check(#C.spoken == 1 and C.spoken[1].text == "Hey Wren, glad you're here!", "the player's own welcome, with the first name", C.spoken[1] and C.spoken[1].text)
	-- the officers' welcome whisper
	A:link("addon:Dawnwatch:welcomew:" .. tostring(officer))
	sim.advance(1)
	check(A.chatBox.target == "Wren Dale" and A.chatBox.text == "Welcome to " .. GUILD .. ", Wren! Ask any of us when you need a hand." and #A.spoken == 0,
		"an officer's link drafts the guild's welcome whisper, sent only with Enter", A.chatBox.text)
	-- switched off : no line
	B.ns.Store.Set("welcomeOffer", false)
	sim.extras[#sim.extras + 1] = { name = "Quill Ember", guild = GUILD, level = 30, class = "MAGE" }
	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Quill Ember")
	sim.advance(2)
	check(Line(B, "Quill Ember") == nil and Line(C, "Quill Ember") ~= nil, "switched off, no line; others still get theirs")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("keys: J opens Dawnwatch and Shift+J the guild window, over KinFolk's J, never in a fight, never saved", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID" })
	-- KinFolk, with its J option on, takes J at login (before Dawnwatch's moment)
	local kinOpened = 0
	local kin = A.env.CreateFrame("Button", "KinFolkJKeyButton", A.env.UIParent)
	kin:SetScript("OnClick", function() kinOpened = kinOpened + 1 end)
	A.env.SetOverrideBindingClick(kin, true, "J", "KinFolkJKeyButton")
	A.env.SetOverrideBinding(kin, true, "SHIFT-J", "TOGGLEGUILDTAB")
	sim.advance(40)
	A:press("J")
	check(A.ns.Hub.IsOpen() and kinOpened == 0, "J opens Dawnwatch, not KinFolk")
	A:press("J")
	check(not A.ns.Hub.IsOpen(), "and closes it")
	A:press("SHIFT-J")
	check(A.guildToggles == 1, "Shift+J opens the game's guild window")
	check(A.bindings.J == "TOGGLEGUILDTAB", "the player's own key bindings are never written")
	A:slash("/dw keys")
	check(A:said("J opens Dawnwatch; Shift+J opens the guild window."), "/dw keys says what they do")

	-- changed on the Look page
	A:slash("/dw look")
	A:click("J  v")
	A:click("Ctrl+J")
	sim.advance(1)
	A:press("CTRL-J")
	check(not A.ns.Hub.IsOpen(), "Ctrl+J now toggles the window (it was open on the Look page)")
	A:press("J")
	check(kinOpened == 1, "and J is given back: to KinFolk, which had it before")

	-- in a fight the game takes no binding : the change waits
	A.combat = true
	A.ns.Store.Set("keyOpen", "J")
	sim.advance(2)
	check(A.bindingBlocked == 0 and A.ns.Keys.state == "combat", "in a fight nothing is asked of the game")
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	A:press("J")
	check(A.ns.Hub.IsOpen(), "after the fight J opens Dawnwatch")

	-- KinFolk takes it again later : after a loading screen it is Dawnwatch's again
	A.env.SetOverrideBindingClick(kin, true, "J", "KinFolkJKeyButton")
	A:press("J")
	check(kinOpened == 2, "(KinFolk set J again after Dawnwatch)")
	A:fire("PLAYER_ENTERING_WORLD", false, false)
	sim.advance(2)
	A.ns.Hub.Close()
	A:press("J")
	check(A.ns.Hub.IsOpen() and kinOpened == 2, "after a loading screen, J is Dawnwatch's again")

	-- the same key chosen for both : Dawnwatch's window has it
	A.ns.Store.Set("keyGuild", "J")
	sim.advance(1)
	A.ns.Hub.Close()
	A:press("J")
	check(A.ns.Hub.IsOpen(), "one key chosen for both opens Dawnwatch")
	A.ns.Store.Set("keyGuild", "SHIFT-J")
	sim.advance(1)
	-- None gives the key back
	A.ns.Store.Set("keyGuild", "")
	sim.advance(1)
	A.env.ClearOverrideBindings(kin)
	A:press("SHIFT-J")
	check(A.guildToggles == 1, "Shift+J set to none: Dawnwatch no longer holds it")
	check(#A.errors == 0, "none of it raised an error", A.errors[1])
end)

scenario("keys: a client that takes no bindings from addons", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID" })
	A.noBindings = true
	A:reload()
	sim.advance(40)
	A:slash("/dw keys")
	check(A.ns.Keys.state == "missing" and A:said("this client takes no bindings from addons") and #A.errors == 0, "says so, without an error")
end)
