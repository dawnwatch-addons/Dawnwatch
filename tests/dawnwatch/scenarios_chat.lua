-- Scenarios for guild chat and guild news. Joined to scenarios.lua by run.py, so `scenario`, `Guild`, `Count`
-- and `GUILD` are that file's ; the client's side of it is in mock_chat.lua.

local LINK = "|cff1eff00|Hitem:2589::::::::40:::::|h[Linen Cloth]|h|r"

-- The visible widget the addon tagged with that name (a box to type in is found by client:box).
local function Widget(sim, client, tag)
	for _, widget in ipairs(client.widgets) do
		if rawget(widget, "dwTag") == tag and sim.visible(widget) then return widget end
	end
	return nil
end

-- The button lying over a sender's name on the chat page.
local function NameButton(sim, client, name)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and rawget(widget, "dwWho") == name and sim.visible(widget) then return widget end
	end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Guild chat

scenario("guild chat: lines arrive, are kept across a reload, and only the last 300 stay", function(sim, check)
	local A, B, C = Guild(sim)
	local Chat = A.ns.Chat
	check(#Chat.Lines() == 0, "nothing has been said yet")
	B:say("Anyone for Scarlet Monastery tonight?")
	local lines = Chat.Lines()
	check(#lines == 1 and lines[1].who == "Brann Oakheart" and lines[1].text == "Anyone for Scarlet Monastery tonight?", "a guildmate's line is kept with who said it", lines[1] and lines[1].who)
	check(lines[1].at == A.ns.Now(), "and when, by the realm's clock", lines[1] and lines[1].at)
	check(#C.ns.Chat.Lines() == 1 and #B.ns.Chat.Lines() == 1, "every client of the guild hears it, the speaker too")
	sim.advance(5)
	sim.guildChat(GUILD, "Mira Vale-Stormrage", "selling " .. LINK .. " cheap")
	sim.guildChat(GUILD, "Old Garrick", "a tab\there and a\nbreak")
	lines = Chat.Lines()
	check(lines[2].who == "Mira Vale", "a realm tacked onto the sender's name is dropped", lines[2].who)
	check(lines[2].text == "selling " .. LINK .. " cheap", "the game's own link and colours are kept as delivered", lines[2].text)
	check(lines[3].text == "a tab here and a break", "control codes are taken out", lines[3].text)
	-- another guild's chat is another list
	local other = sim.client("Far Away", { guild = "Other Guild" })
	sim.advance(20)
	sim.guildChat("Other Guild", "Far Away", "hello over here")
	check(#Chat.Lines() == 3 and #other.ns.Chat.Lines() == 1, "another guild's chat is not heard")

	A:reload()
	lines = A.ns.Chat.Lines()
	check(#lines == 3 and lines[1].text == "Anyone for Scarlet Monastery tonight?" and lines[2].text == "selling " .. LINK .. " cheap", "the lines are still there after a reload", #lines)
	check(A.env.DawnwatchDB.guilds[GUILD].chat == lines, "they live in the guild's saved data")

	for index = 1, 320 do sim.guildChat(GUILD, "Brann Oakheart", string.format("line-%03d", index)) end
	lines = A.ns.Chat.Lines()
	check(#lines == 300, "only the last 300 lines are kept", #lines)
	check(lines[1].text == "line-021" and lines[300].text == "line-320", "the oldest go first", lines[1].text .. " .. " .. lines[300].text)
	A:reload()
	check(#A.ns.Chat.Lines() == 300 and A.ns.Chat.Lines()[300].text == "line-320", "and the 300 come back after a reload")

	-- a file that holds something else : what is sound is kept, the rest dropped
	local odd = sim.client("Tolen Ash", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, guilds = { [GUILD] = { chat = {
		{ at = 1800000000, who = "Brann Oakheart", text = "a good line" }, "junk", { at = "yesterday", who = "X", text = "no time" },
		{ at = 1800000001, who = "", text = "nobody said this" }, { at = 1800000002, who = "Mira Vale" }, { at = 1800000003, who = "Mira Vale", text = "|Kq12|k said it" },
		{ at = 1800000004, who = "Mira Vale", text = "another good line", discord = "yes" }, note = { "not a line" },
	} } } } } })
	sim.advance(5)
	lines = odd.ns.Chat.Lines()
	check(#lines == 2 and lines[1].text == "a good line" and lines[2].text == "another good line" and lines[2].discord == nil, "broken lines in the saved data are dropped, sound ones kept", #lines)
	check(Count(odd.env.DawnwatchDB.guilds[GUILD].chat) == 2 and #odd.errors == 0, "without an error, and the file is left clean")
end)

scenario("guild chat: a line whose text or sender the game hides is skipped without an error", function(sim, check)
	local A, B = Guild(sim, 2)
	local Chat = A.ns.Chat
	sim.guildChat(GUILD, "Brann Oakheart", "hidden words", { hiddenText = true })
	sim.guildChat(GUILD, "Brann Oakheart", "hidden speaker", { hiddenSender = true })
	check(#Chat.Lines() == 0 and Chat.skipped == 2, "neither a hidden text nor a hidden sender is kept", #Chat.Lines() .. " kept, " .. Chat.skipped .. " skipped")
	check(#A.errors == 0, "and nothing raised")
	sim.guildChat(GUILD, "Brann Oakheart", "|Kq12|k is online")
	check(#Chat.Lines() == 0, "text the game protects from addons by a code is not kept either")
	A:slash("/dw chat")
	sim.guildChat(GUILD, "Brann Oakheart", "hidden while the page is open", { hiddenText = true })
	sim.guildChat(GUILD, "Brann Oakheart", "in the clear")
	check(#Chat.Lines() == 1 and Chat.Lines()[1].text == "in the clear" and A:sees("in the clear"), "the next plain line is kept and shown as ever")
	-- a line written in the guild's Discord : the character the game names, marked
	sim.guildChat(GUILD, "miravale#4411", "hello from the sofa", { flags = "DISCORD", discord = { userID = 7, globalName = "miravale", lastOnlineName = "Mira Vale" } })
	local line = Chat.Lines()[2]
	check(line.who == "Mira Vale" and line.discord == true, "a line from the guild's Discord is kept under the character the game names", line.who)
	check(A:sees("(Discord)"), "and marked as such on the page")
	A:reload()
	local kept = A.env.DawnwatchDB.guilds[GUILD].chat
	check(#kept == 2 and kept[1].text == "in the clear", "nothing hidden ever reached the saved data", #kept)
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("guild chat: the page shows time, sender and wrapped text, scrolls back, and counts new lines while scrolled up", function(sim, check)
	local A, B = Guild(sim, 2)
	A.combat = true -- the page is plain frames : all of this works in a fight
	A:slash("/dw chat")
	check(A.ns.Hub.Current() == "chat" and A:button("Guild Chat").dwStyle == "crimson", "/dw chat opens the Guild Chat page")
	check(A:sees("Nothing said yet."), "which says so while nothing has been said")
	local view = Widget(sim, A, "chat-view")
	B:say("hello there")
	check(A:sees("hello there") and not A:sees("Nothing said yet."), "a line shows as it arrives")
	check(A:sees("|cffc79c6eBrann Oakheart|r: hello there"), "with the sender in class colour (on dark stone, the default since 0.20.1)")
	check(A:sees(os.date("%H:%M", A.ns.Now()) .. "|r "), "and the time it was said")
	local long = "I am selling a stack of Linen Cloth, two stacks of Wool Cloth, a Heavy Mithril Gauntlet nobody wants, and my old Copper Chain Boots, all of it in Theramore by the docks until eight bells, whisper me"
	B:say(long)
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "FontString" and sim.visible(widget) and widget._text:find(long, 1, true) then row = widget end
	end
	check(row ~= nil and row._wrap == true and row:GetStringHeight() > 20, "a long line is wrapped over lines, not cut", row and row:GetStringHeight())
	check(row ~= nil and row:GetWidth() > 600 and row:GetWidth() <= A.ns.Hub.PAGE_WIDTH, "within the page's width", row and row:GetWidth())

	for index = 1, 60 do B:say(string.format("line-%03d", index)) end
	check(A:sees("line-060") and A:sees("line-045") and not A:sees("line-010"), "the newest lines are on screen, older ones above the top are not")
	local newest
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "FontString" and sim.visible(widget) and widget._text:find("line-060", 1, true) then newest = widget end
	end
	check(newest ~= nil and newest._points.BOTTOMLEFT and newest._points.BOTTOMLEFT[1] == view, "the newest line sits at the bottom of the view")
	A:wheel(view, 1)
	check(not A:sees("line-060") and A:sees("line-057"), "the mouse wheel scrolls back")
	check(A:button("1 new") == nil, "no marker while nothing new was said")
	B:say("fresh from the oven")
	check(not A:sees("fresh from the oven") and A:sees("line-057") and not A:sees("line-058"), "a new line does not move a view the player scrolled up")
	check(A:button("1 new") ~= nil, "a small marker counts it instead")
	B:say("and another")
	check(A:button("2 new") ~= nil and A:sees("line-057"), "and goes on counting")
	A:click("2 new")
	check(A:sees("and another") and A:sees("fresh from the oven") and A:button("2 new") == nil, "a click on the marker goes to the newest line")
	A:wheel(view, 1)
	A:wheel(view, -1)
	B:say("at the bottom again")
	check(A:sees("at the bottom again"), "scrolled back down, new lines show at once")
	for _ = 1, 40 do A:wheel(view, 1) end
	check(A:sees("hello there") and not A:sees("line-060"), "the wheel goes back to the first line")
	local shown = 0
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "FontString" and sim.visible(widget) and widget._text:find("Brann Oakheart|r: ", 1, true) then shown = shown + 1 end
	end
	check(shown > 10, "and no further : the page is still full of lines", shown)
	A:wheel(view, -500)
	check(A:sees("at the bottom again"), "and forward to the last")

	-- a click on a sender's name drafts a whisper ; nothing is sent
	local name = NameButton(sim, A, "Brann Oakheart")
	check(name ~= nil, "a sender's name can be clicked")
	name:Click()
	sim.advance(0.5)
	check(A.chatBox.shown and A.chatBox.kind == "WHISPER" and A.chatBox.target == "Brann Oakheart" and A.chatBox.text == "", "the click opens a whisper draft to the sender")
	A:say("my own words")
	check(A:sees("my own words") and NameButton(sim, A, "Song Sky") == nil, "the player's own name is not a whisper button")
	check(A:hoverAll() >= 3, "the names and buttons have tooltips")
	-- seen from the guildmate's side, and after a reload of the page's client
	B:slash("/dw chat")
	check(B:sees("|cffff7d0aSong Sky|r: my own words"), "the guildmate's page shows the same chat")
	A:reload()
	A:slash("/dw chat")
	check(A:sees("my own words") and A:sees("at the bottom again"), "after a reload the page shows what was said before")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("guild chat: Enter in the box says the line once, clears the box and keeps the keyboard", function(sim, check)
	local A, B = Guild(sim, 2)
	A.combat = true
	A:slash("/dw chat")
	local box = A:box("chat-input")
	check(box ~= nil and box._letters == 255, "the box at the bottom takes one chat line's worth of letters", box and box._letters)
	A:type("chat-input", "On my way to Booty Bay")
	A:enter("chat-input")
	check(#A.spoken == 1 and A.spoken[1].text == "On my way to Booty Bay" and A.spoken[1].kind == "GUILD", "Enter says the line in guild chat, once", #A.spoken)
	check(A.chatTries == 1, "with one call to the game")
	check(box:GetText() == "" and box:HasFocus(), "the box is cleared and keeps the keyboard")
	local heard = B.ns.Chat.Lines()
	check(#heard == 1 and heard[1].who == "Song Sky" and heard[1].text == "On my way to Booty Bay", "the guild hears it once", #heard)
	check(A:sees("|cffff7d0aSong Sky|r: On my way to Booty Bay"), "and the player sees their own line on the page")
	sim.advance(10)
	check(#A.spoken == 1 and #B.ns.Chat.Lines() == 1, "nothing is said again later")
	A:type("chat-input", "Second line")
	A:click("Send")
	check(#A.spoken == 2 and box:GetText() == "" and box:HasFocus(), "the Send button does the same")

	-- empty text is never sent
	A:enter("chat-input")
	check(#A.spoken == 2 and A.chatTries == 2 and not box:HasFocus(), "Enter in an empty box says nothing and lets go of the keyboard")
	A:type("chat-input", "   ")
	A:enter("chat-input")
	A:click("Send")
	check(#A.spoken == 2 and A.chatTries == 2, "nor do spaces alone")
	local result, why = A.ns.Chat.Send("")
	check(result == nil and why == "empty", "Chat.Send refuses empty text", tostring(why))
	result, why = A.ns.Chat.Send(nil)
	check(result == nil and why == "empty" and A.chatTries == 2, "and no text at all")

	-- over-long text is refused, not cut
	local sentence
	result, why, sentence = A.ns.Chat.Send(string.rep("x", 256))
	check(result == nil and why == "long" and sentence:find("256", 1, true) and A.chatTries == 2, "256 bytes are refused and nothing is sent", tostring(why))
	result, why = A.ns.Chat.Send(string.rep("é", 130))
	check(result == nil and why == "long", "bytes count, not letters : 130 letters of two bytes are too long", tostring(why))
	result = A.ns.Chat.Send(string.rep("x", 255))
	check(result == "sent" and #A.spoken == 3 and #A.spoken[3].text == 255, "255 bytes go out whole", tostring(result))
	result = A.ns.Chat.Send("two\nlines\tin one")
	check(result == "sent" and A.spoken[4].text == "two lines in one", "control codes never go out", A.spoken[4] and A.spoken[4].text)
	-- typed too long : the page says why and keeps the text
	box:SetMaxLetters(400)
	A:type("chat-input", string.rep("y", 300))
	A:enter("chat-input")
	check(#A.spoken == 4 and A:sees("That is too long for one chat line") and #box:GetText() == 300 and box:HasFocus(), "an over-long line stays in the box with the reason shown")
	A:type("chat-input", "short again")
	A:enter("chat-input")
	check(#A.spoken == 5 and not A:sees("That is too long"), "and the reason goes away with the next line said")

	-- a rank that may not speak
	A.muted = true
	A:type("chat-input", "can anyone hear me")
	A:enter("chat-input")
	check(#A.spoken == 5 and A.chatTries == 5 and A:sees("Your guild rank may not speak in guild chat."), "a rank that may not speak in guild chat is told so, and nothing is sent", A.chatTries)
	check(#A.errors == 0, "none of it raised an error")
end)

scenario("guild chat: when the game will not take a line from an addon, it goes to the game's own chat box", function(sim, check)
	local A, B = Guild(sim, 2)
	A:slash("/dw chat")
	local box = A:box("chat-input")

	-- the game holds chat back : no call is made at all
	A.lockdown = true
	A:type("chat-input", "under attack at the bridge")
	A:enter("chat-input")
	sim.advance(0.5)
	check((A.chatTries or 0) == 0 and #A.spoken == 0, "while the game holds chat back, Dawnwatch does not try to send")
	check(A.chatBox.shown and A.chatBox.kind == "GUILD" and A.chatBox.text == "under attack at the bridge", "the line is put in the game's own chat box, set to guild chat", tostring(A.chatBox.kind) .. " " .. tostring(A.chatBox.text))
	check(A:sees("The game is holding chat back from addons right now.") and A:sees("press Enter there"), "and the page says to press Enter there")
	check(box:GetText() == "" and not box:HasFocus(), "the page's box is cleared and does not take the keyboard back")
	check(#B.ns.Chat.Lines() == 0, "nothing has been said yet")
	check(A:pressEnterInChatBox() and #B.ns.Chat.Lines() == 1 and B.ns.Chat.Lines()[1].text == "under attack at the bridge", "the player's Enter in the game's box says it, once")
	A.lockdown = false

	-- the game refuses the call and says so while it runs
	A.chatBlocked = true
	local result, why, sentence = A.ns.Chat.Send("blocked line")
	sim.advance(0.5)
	check(result == "drafted" and why == "blocked" and sentence:find("press Enter there", 1, true), "a call the game blocks is noticed", tostring(result) .. " " .. tostring(why))
	check(A.chatBox.shown and A.chatBox.kind == "GUILD" and A.chatBox.text == "blocked line" and #B.ns.Chat.Lines() == 1, "and the line waits in the game's chat box instead of being lost")
	A.chatBlocked = false
	A.chatBox.shown, A.chatBox.text = false, ""
	-- once the game has said no, it is not asked again this session : each refusal can put a notice on the screen
	local tried = A.chatTries
	result, why = A.ns.Chat.Send("after the refusal")
	sim.advance(0.5)
	check(result == "drafted" and why == "refused" and A.chatTries == tried and A.chatBox.text == "after the refusal",
		"after a refusal the next line goes straight to the game's chat box, without another try", tostring(why))
	A.chatBox.shown, A.chatBox.text = false, ""
	A:reload()
	sim.advance(2)
	A:slash("/dw chat")
	box = A:box("chat-input")

	-- the call raises
	A.chatError = true
	result, why = A.ns.Chat.Send("raising line")
	sim.advance(0.5)
	check(result == "drafted" and why == "error" and A.chatBox.text == "raising line" and #A.errors == 0, "a call that raises ends in the game's chat box too, without an error", tostring(why))
	A.chatError = false
	A.chatBox.shown, A.chatBox.text = false, ""

	-- a client without the function
	local send = A.env.C_ChatInfo.SendChatMessage
	A.env.C_ChatInfo.SendChatMessage = nil
	result, why = A.ns.Chat.Send("no such function")
	sim.advance(0.5)
	check(result == "drafted" and why == "missing" and A.chatBox.text == "no such function", "so does a client that has no way for an addon to send", tostring(why))
	A.chatBox.shown, A.chatBox.text = false, ""

	-- and when the game's chat box will not open either, the line stays where it was typed
	A.noChatBox = true
	A:type("chat-input", "nowhere to go")
	A:enter("chat-input")
	sim.advance(0.5)
	check(not A.chatBox.shown and box:GetText() == "nowhere to go" and box:HasFocus(), "with no chat box to open, the line stays in the page's box")
	check(A:sees("Say it with /g."), "and the page says how to say it")
	A.noChatBox = false
	A.env.C_ChatInfo.SendChatMessage = send

	-- the game takes the call and says no a moment later
	A.chatBlockedLate = true
	A:type("chat-input", "said too soon")
	A:enter("chat-input")
	check(box:GetText() == "", "(the line seemed to go)")
	sim.advance(0.5)
	check(A:said("The game refused your last line.") and A:sees("The game refused your last line."), "a refusal that comes a moment later is told in chat and on the page")
	check(box:GetText() == "said too soon", "and the line is put back in the box")
	local tries = A.chatTries
	A:enter("chat-input")
	sim.advance(0.5)
	check(A.chatTries == tries and A.chatBox.shown and A.chatBox.text == "said too soon", "the next Enter goes straight to the game's chat box", A.chatTries - tries)
	check(A:pressEnterInChatBox() and B.ns.Chat.Lines()[#B.ns.Chat.Lines()].text == "said too soon", "where the player's Enter says it")
	A.chatBlockedLate = false
	sim.advance(400)
	tries = A.chatTries
	result = A.ns.Chat.Send("still the game's box")
	sim.advance(0.5)
	check(result == "drafted" and A.chatTries == tries, "minutes later it is still not tried again", tostring(result))
	A.chatBox.shown, A.chatBox.text = false, ""
	A:reload()
	sim.advance(2)
	result = A.ns.Chat.Send("all is well again")
	check(result == "sent", "after a reload Dawnwatch tries the direct way again", tostring(result))
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("guild chat: a character without a guild has nothing to read and says nothing", function(sim, check)
	local A = Guild(sim, 1)
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X:slash("/dw chat")
	check(X.ns.Hub.Current() == "chat" and X:sees("You are not in a guild."), "without a guild the page opens and says so")
	X:click("Guild Chat")
	X:type("chat-input", "hello?")
	X:enter("chat-input")
	check((X.chatTries or 0) == 0 and #X.spoken == 0 and not X.chatBox.shown, "Enter there sends nothing and opens nothing")
	local result, why = X.ns.Chat.Send("hello?")
	check(result == nil and why == "noguild", "Chat.Send says why", tostring(why))
	A:say("is anyone out there")
	X:fire("CHAT_MSG_GUILD", "a stray line", "Somebody", "", "", "Somebody", "", 0, 0, "", 0, 1, "Player-1-1", 0, false, false, false, false, { userID = 0 })
	check(#X.ns.Chat.Lines() == 0 and X.env.DawnwatchDB.guilds[GUILD] == nil, "and nothing is kept for a guild the character is not in")
	check(#X.errors == 0, "none of it raised an error")
end)

------------------------------------------------------------------------------------------------------------
-- Guild news

-- Guildmates made one after the other look like joins to those made first (the mock's roster grows as they
-- are made). A new session for each, with the news so far thrown away, gives a scenario a clean start.
local function Settle(sim, ...)
	for _, client in ipairs({ ... }) do
		local news = client.ns.Store.GuildPart("news")
		for key in pairs(news) do news[key] = nil end
		client:reload()
	end
	sim.advance(15)
end

-- The game tells the client its roster changed, and the addon reads it.
local function RosterRead(sim, ...)
	for _, client in ipairs({ ... }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(2)
end

local function Extra(sim, name, class, level)
	local extra = { guild = GUILD, name = name, class = class, level = level }
	sim.extras[#sim.extras + 1] = extra
	return extra
end

local function Leaves(sim, name)
	for index, extra in ipairs(sim.extras) do
		if extra.name == name then return table.remove(sim.extras, index) end
	end
	error("no such guildmate : " .. name)
end

-- The Congratulate button on the row of that member's level.
local function Cheer(sim, client, who, level)
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and rawget(widget, "cheer") and sim.visible(widget) and item and item.entry.who == who and item.entry.level == level then
			return sim.visible(widget.cheer) and widget.cheer or nil
		end
	end
	return nil
end

scenario("guild news: a level-up between two roster reads is news, the first read of a session never is", function(sim, check)
	local A, B, C = Guild(sim)
	local garrick = Extra(sim, "Old Garrick", "PALADIN", 52)
	Settle(sim, A, B, C)
	local News = A.ns.News
	check(#News.List() == 0, "the first roster read of a session is how things stand, not news", #News.List())
	B.level = 41
	RosterRead(sim, A)
	local list = News.List()
	check(#list == 1 and list[1].kind == "level" and list[1].who == "Brann Oakheart" and list[1].level == 41, "a guildmate one level higher at the next read is a level-up", #list)
	check(list[1].at == A.ns.Now() - 1 or list[1].at == A.ns.Now(), "dated when it was seen", list[1] and list[1].at)
	check(list[1].class == "WARRIOR" and News.Text(list[1]) == "reached level 41", "it reads: reached level 41", list[1] and News.Text(list[1]))
	check(#C.ns.News.List() == 0, "each client holds what it saw itself : one that did not read the roster has no such news yet")
	RosterRead(sim, A)
	B.ns.Roster.Hello(false) -- a hello changes the roster's profiles, not its members
	sim.advance(3)
	check(#News.List() == 1, "reading the same roster again tells nothing twice", #News.List())

	-- a jump is one piece of news with the new level, not one for every level between
	B.level = 47
	RosterRead(sim, A)
	list = News.List()
	check(#list == 2 and list[1].level == 47 and not list[1].down, "a jump of six levels is recorded once, as the new level", #list)
	-- a level that goes down
	B.level = 12
	RosterRead(sim, A)
	list = News.List()
	check(#list == 3 and list[1].level == 12 and list[1].down == true and News.Text(list[1]) == "is now level 12", "a level that goes down is recorded once, as the new level", News.Text(list[1]))
	check(not News.CanCongratulate(list[1]), "and is nothing to congratulate")
	-- a read in which the game does not say a level
	C.level = 0
	RosterRead(sim, A)
	C.level = 40
	RosterRead(sim, A)
	check(#News.List() == 3, "a level the game does not say for one read is not a change", #News.List())
	-- an offline guildmate, and the player
	garrick.level = 53
	A.level = 41
	RosterRead(sim, A)
	list = News.List()
	check(#list == 5, "an offline guildmate's level-up and the player's own are news too", #list)
	local own
	for _, entry in ipairs(list) do if entry.who == "Song Sky" then own = entry end end
	check(own ~= nil and own.level == 41 and not News.CanCongratulate(own), "the player's own cannot be congratulated")
	sim.advance(30)
	C.level = 41
	RosterRead(sim, A)
	list = News.List()
	check(#list == 6 and list[1].who == "Mira Vale" and list[1].at > list[2].at, "the newest is first", list[1].who)

	-- a new session : what was kept is still there, and the first read is no news again
	B.level = 13
	A:reload()
	sim.advance(5)
	News = A.ns.News
	list = News.List()
	check(#list == 6 and list[1].who == "Mira Vale" and list[1].level == 41, "the news is kept across a reload", #list)
	check(A.env.DawnwatchDB.guilds[GUILD].news[1] == list[1], "in the guild's saved data")
	B.level = 14
	RosterRead(sim, A)
	list = News.List()
	check(#list == 7 and list[1].level == 14, "what changed during the reload is not news ; the next level-up is", #list)

	-- at most 300, and a file that holds something else
	local saved = { DawnwatchDB = { schema = 1, guilds = { [GUILD] = { news = {} } } } }
	local news = saved.DawnwatchDB.guilds[GUILD].news
	for index = 1, 320 do news[index] = { at = 1790000000 + index, kind = "level", who = "Old Garrick", level = 1 + index % 60 } end
	news[321] = "junk"
	news[322] = { at = 1790000900, kind = "birthday", who = "Old Garrick" }
	news[323] = { at = "now", kind = "join", who = "Old Garrick" }
	news[324] = { at = 1790000901, kind = "level", who = "Old Garrick" }
	news[325] = { at = 1790000902, kind = "join", who = "" }
	news[326] = { at = 1790000903, kind = "rank", who = "Old Garrick" }
	news[327] = { at = 1790001000, kind = "join", who = "Nell Brightwater", class = "NINJA", cheered = "yes" }
	news.note = { "not news" }
	local odd = sim.client("Tolen Ash", { guild = GUILD, saved = saved })
	sim.advance(5)
	list = odd.ns.News.List()
	check(#list == 300, "at most 300 pieces of news are kept", #list)
	check(list[1].who == "Nell Brightwater" and list[1].class == nil and list[1].cheered == nil, "the newest first, with what was not sound in it taken out", list[1].who)
	check(list[2].at == 1790000320 and list[300].at == 1790000022, "and the oldest dropped", list[300].at)
	check(Count(odd.env.DawnwatchDB.guilds[GUILD].news) == 300 and #odd.errors == 0, "broken records are dropped without an error")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("guild news: joins and leaves from the roster, and a partly loaded roster is not news", function(sim, check)
	local A, B, C = Guild(sim)
	for index, name in ipairs({ "Old Garrick", "Nell Brightwater", "Osric Vane", "Petra Holt", "Quill Ember", "Rhea Stormcrow", "Sten Hollow", "Tamsin Reed", "Ulric Dane" }) do
		Extra(sim, name, ({ "PALADIN", "MAGE", "ROGUE" })[index % 3 + 1], 20 + index)
	end
	Settle(sim, A, B, C)
	local News = A.ns.News
	check(#News.List() == 0 and A.ns.Roster.Counts() == 12, "(twelve members, no news)", #News.List())
	Extra(sim, "Wren Dale", "HUNTER", 8)
	RosterRead(sim, A)
	local list = News.List()
	check(#list == 1 and list[1].kind == "join" and list[1].who == "Wren Dale" and list[1].class == "HUNTER", "a name new in the roster is a join", #list)
	check(News.Text(list[1]) == "joined the guild", "it reads: joined the guild")
	Leaves(sim, "Osric Vane")
	RosterRead(sim, A)
	list = News.List()
	check(#list == 2 and list[1].kind == "leave" and list[1].who == "Osric Vane" and News.Text(list[1]) == "left the guild", "a name gone from the roster is a leave", #list)
	check(list[1].class == "PALADIN", "with the class the roster last showed", list[1].class)
	RosterRead(sim, A)
	RosterRead(sim, A)
	check(#News.List() == 2, "reading the same roster again tells nothing twice", #News.List())

	-- the roster arrives partly loaded : seven of twelve are missing
	A.rosterShows = 5
	Leaves(sim, "Petra Holt").level = 0 -- one really leaves, and one levels, during it
	sim.extras[1].level = 30
	RosterRead(sim, A)
	check(#News.List() == 2, "when more than a quarter of the members vanish in one read, nothing is recorded", #News.List())
	RosterRead(sim, A)
	check(#News.List() == 2, "however often it is read like that")
	A.rosterShows = nil
	RosterRead(sim, A)
	list = News.List()
	check(#list == 4, "once the whole roster is there again, nobody has joined, and what really changed is told", #list)
	local kinds = {}
	for _, entry in ipairs(list) do kinds[entry.kind .. ":" .. entry.who] = (kinds[entry.kind .. ":" .. entry.who] or 0) + 1 end
	check(kinds["leave:Petra Holt"] == 1 and kinds["level:Old Garrick"] == 1 and kinds["join:Wren Dale"] == 1, "the one who really left, and the one who levelled, once each")

	-- three leave at once out of eleven (more than a quarter) and stay gone : taken as how things are, no news
	Leaves(sim, "Quill Ember")
	Leaves(sim, "Rhea Stormcrow")
	Leaves(sim, "Sten Hollow")
	RosterRead(sim, A)
	check(#News.List() == 4, "three of eleven gone at once looks like a partly loaded roster", #News.List())
	sim.advance(70)
	RosterRead(sim, A)
	sim.advance(70)
	RosterRead(sim, A)
	check(#News.List() == 4, "and stays unrecorded when it lasts")
	Leaves(sim, "Tamsin Reed")
	RosterRead(sim, A)
	list = News.List()
	check(#list == 5 and list[1].kind == "leave" and list[1].who == "Tamsin Reed", "but the news goes on from there : the next single leave is told", #list)

	-- the first read of a session partly loaded, the next one whole : nobody "joined"
	B.rosterShows = 3
	Settle(sim, B)
	B.rosterShows = nil
	RosterRead(sim, B)
	check(#B.ns.News.List() == 0, "a first read that was partly loaded does not turn the rest of the guild into joins", #B.ns.News.List())

	-- a small guild : one member leaving is believed, half of it vanishing is not
	local T = sim.client("Lone Keeper", { guild = "Tiny Guild" })
	sim.extras[#sim.extras + 1] = { guild = "Tiny Guild", name = "First Friend", class = "MAGE", level = 10 }
	sim.extras[#sim.extras + 1] = { guild = "Tiny Guild", name = "Second Friend", class = "ROGUE", level = 11 }
	sim.extras[#sim.extras + 1] = { guild = "Tiny Guild", name = "Third Friend", class = "DRUID", level = 12 }
	sim.advance(20)
	T:reload()
	sim.advance(15)
	check(#T.ns.News.List() == 0 and T.ns.Roster.Counts() == 4, "(a guild of four)", #T.ns.News.List())
	Leaves(sim, "Third Friend")
	RosterRead(sim, T)
	check(#T.ns.News.List() == 1 and T.ns.News.List()[1].who == "Third Friend", "in a guild of four, one member leaving is news", #T.ns.News.List())
	Leaves(sim, "First Friend")
	Leaves(sim, "Second Friend")
	RosterRead(sim, T)
	check(#T.ns.News.List() == 1, "two of three vanishing at once is not", #T.ns.News.List())

	-- a rank that changes
	sim.ranks["Mira Vale"] = { "Officer", 1 }
	RosterRead(sim, A)
	list = News.List()
	check(#list == 6 and list[1].kind == "rank" and list[1].who == "Mira Vale" and News.Text(list[1]) == "was promoted to Officer", "a higher rank at the next read is a promotion", News.Text(list[1]))
	sim.ranks["Mira Vale"] = { "Initiate", 5 }
	RosterRead(sim, A)
	list = News.List()
	check(#list == 7 and News.Text(list[1]) == "was demoted to Initiate", "a lower one a demotion", News.Text(list[1]))
	check(#News.List("people") == 4 and #News.List("level") == 1 and #News.List("all") == 7, "the list can be asked for joins and leaves, or level-ups, alone")
	check(#A.errors == 0 and #B.errors == 0 and #T.errors == 0, "none of it raised an error")
end)

scenario("guild news: the game's own lines for joins and leaves are read in the client's language, and nothing is told twice", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	Extra(sim, "Osric Vane", "ROGUE", 31)
	Extra(sim, "Ulric Dane", "SHAMAN", 44)
	C.gameText = { ERR_GUILD_JOIN_S = "%s ist der Gilde beigetreten.", ERR_GUILD_LEAVE_S = "%s hat die Gilde verlassen.",
		ERR_GUILD_REMOVE_SS = "%2$s hat %1$s aus der Gilde geworfen." }
	D.gameText = {} -- a client without these sentences
	Settle(sim, A, B, C, D)
	local News = A.ns.News
	check(#News.Sentences() == 5 and #C.ns.News.Sentences() == 3 and #D.ns.News.Sentences() == 0, "each client reads with the sentences it has", #News.Sentences())

	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Petra Holt")
	local list = News.List()
	check(#list == 1 and list[1].kind == "join" and list[1].who == "Petra Holt", "the game's line that someone joined is a join at once", #list)
	Extra(sim, "Petra Holt", "PRIEST", 1)
	RosterRead(sim, A, C, D)
	check(#News.List() == 1, "and the roster showing her a moment later is not a second one", #News.List())
	check(#C.ns.News.List() == 1 and C.ns.News.List()[1].who == "Petra Holt", "a client in another language reads its own sentence the same way", #C.ns.News.List())
	check(#D.ns.News.List() == 1 and D.ns.News.List()[1].kind == "join", "and a client without the sentences still has the join from the roster", #D.ns.News.List())

	-- the roster first, the line after
	Leaves(sim, "Petra Holt")
	RosterRead(sim, A)
	sim.guildSystem(GUILD, "ERR_GUILD_LEAVE_S", "Petra Holt")
	list = News.List()
	check(#list == 2 and list[1].kind == "leave" and list[1].who == "Petra Holt", "a leave seen in the roster and then told by the game is one leave", #list)
	-- back again within the hour : that is news
	sim.advance(600)
	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Petra Holt")
	check(#News.List() == 3 and News.List()[1].kind == "join", "joining again after leaving is told again", #News.List())
	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Petra Holt")
	check(#News.List() == 3, "the same line twice is not")

	-- removed : told by the game with who did it
	sim.guildSystem(GUILD, "ERR_GUILD_REMOVE_SS", "Osric Vane", "Song Sky")
	list = News.List()
	check(#list == 4 and list[1].who == "Osric Vane" and News.Text(list[1]) == "was removed from the guild", "a removal reads: was removed from the guild", News.Text(list[1]))
	local german = C.ns.News.List()[1]
	check(german.who == "Osric Vane" and german.detail == "removed", "a sentence with numbered places gives the right name", german.who)
	Leaves(sim, "Osric Vane")
	RosterRead(sim, A)
	check(#News.List() == 4, "and the roster losing him is not a second leave", #News.List())
	-- the other order : the roster says "gone", the game then says "removed"
	Leaves(sim, "Ulric Dane")
	RosterRead(sim, A)
	check(News.Text(News.List()[1]) == "left the guild", "(a leave seen in the roster)")
	sim.guildSystem(GUILD, "ERR_GUILD_REMOVE_SS", "Ulric Dane", "Song Sky")
	check(#News.List() == 5 and News.Text(News.List()[1]) == "was removed from the guild", "a leave already known is completed, not doubled, when the game says it was a removal", News.Text(News.List()[1]))

	-- a promotion told by the game, then seen in the roster
	sim.guildSystem(GUILD, "ERR_GUILD_PROMOTE_SSS", "Song Sky", "Mira Vale", "Officer")
	sim.ranks["Mira Vale"] = { "Officer", 1 }
	RosterRead(sim, A)
	list = News.List()
	check(#list == 6 and list[1].who == "Mira Vale" and News.Text(list[1]) == "was promoted to Officer", "a promotion is told once", #list)

	-- lines that are something else, hidden, or dressed up
	A:fire("CHAT_MSG_SYSTEM", "Brann Oakheart has come online.", "")
	A:fire("CHAT_MSG_SYSTEM", "has joined the guild.", "")
	A:fire("CHAT_MSG_SYSTEM", sim.secret("string"), "")
	check(#News.List() == 6 and #A.errors == 0, "other system lines, a line without a name and a hidden one are stepped over")
	A:fire("CHAT_MSG_SYSTEM", "|Hplayer:Quill Ember|h[Quill Ember]|h has joined the guild.", "")
	check(#News.List() == 7 and News.List()[1].who == "Quill Ember", "a name the game wrapped in a link is read without the link", News.List()[1].who)
	check(#A.errors == 0 and #C.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("guild news: the game's guild log fills in what happened while this client was not looking", function(sim, check)
	local A, B, C = Guild(sim)
	C.noGuildLog = true
	Settle(sim, A, B, C)
	local News = A.ns.News
	local asked = A.logAsked
	check(asked ~= nil and asked >= 1, "a little after login the game's guild log is asked for", asked)
	sim.logEvent(GUILD, "promote", "Song Sky", "Mira Vale", "Officer", 40 * 86400)
	sim.logEvent(GUILD, "remove", "Song Sky", "Ulric Dane", nil, 3 * 86400)
	sim.logEvent(GUILD, "quit", "Sten Hollow", nil, nil, 26 * 3600)
	sim.logEvent(GUILD, "invite", "Song Sky", "Rhea Stormcrow", nil, 5 * 3600 + 700)
	sim.logEvent(GUILD, "join", "Rhea Stormcrow", nil, nil, 5 * 3600 + 600)
	A:fire("GUILD_EVENT_LOG_UPDATE")
	local list = News.List()
	check(#list == 4, "joins, leaves, removals and rank changes are taken from the log ; invitations are not", #list)
	check(list[1].who == "Rhea Stormcrow" and list[1].kind == "join" and list[2].who == "Sten Hollow" and list[2].kind == "leave", "in order of time, newest first", list[1].who)
	check(News.Text(list[3]) == "was removed from the guild" and list[3].who == "Ulric Dane", "a removal names who was removed", list[3].who)
	check(News.Text(list[4]) == "was promoted to Officer" and list[4].who == "Mira Vale", "a promotion names who was promoted, and to what", News.Text(list[4]))
	check(math.abs(list[1].at - (A.ns.Now() - 5 * 3600 - 600)) <= 3600, "dated to the hour the log gives", A.ns.Now() - list[1].at)
	A:fire("GUILD_EVENT_LOG_UPDATE")
	check(#News.List() == 4, "reading the log again adds nothing", #News.List())
	sim.jump(7 * 3600 + 1234)
	A:fire("GUILD_EVENT_LOG_UPDATE")
	sim.jump(20 * 86400)
	A:fire("GUILD_EVENT_LOG_UPDATE")
	check(#News.List() == 4, "nor hours or weeks later, when the log tells the same things with other ages", #News.List())

	-- something seen as it happened turns up in the log later
	sim.guildSystem(GUILD, "ERR_GUILD_JOIN_S", "Quill Ember")
	sim.logEvent(GUILD, "join", "Quill Ember", nil, nil, 0)
	check(#News.List() == 5, "(a join seen live)")
	sim.jump(3 * 3600 + 200)
	A:fire("GUILD_EVENT_LOG_UPDATE")
	check(#News.List() == 5, "the log telling of it afterwards is not a second join", #News.List())

	-- asked again when the page is opened, but not more often than every five minutes
	asked = A.logAsked
	A:slash("/dw news")
	check(A.logAsked == asked + 1, "opening the News page asks for the log", A.logAsked - asked)
	A.ns.Hub.Refresh("news")
	A:slash("/dw roster")
	A:slash("/dw news")
	check(A.logAsked == asked + 1, "not again within five minutes", A.logAsked - asked)
	check(A:sees("Rhea Stormcrow") and A:sees("joined the guild") and A:sees("was removed from the guild"), "the page lists what the log told")

	-- a client without the log
	C:fire("GUILD_EVENT_LOG_UPDATE")
	local seen = C.ns.News.List()
	check(C.ns.News.ReadLog() == nil and #seen == 1 and seen[1].who == "Quill Ember", "a client that has no guild log has only what it saw itself", #seen)
	C:slash("/dw news")
	sim.advance(20)
	check(C:sees("Quill Ember") and not C:sees("Rhea Stormcrow") and #C.errors == 0, "and its page opens all the same")
	check(#A.errors == 0, "none of it raised an error")
end)

scenario("guild news: the page lists and filters it, and Congratulate says one line in guild chat, once", function(sim, check)
	local A, B, C = Guild(sim)
	Settle(sim, A, B, C)
	A.combat = true
	A:slash("/dw news")
	check(A.ns.Hub.Current() == "news" and A:sees("No news yet."), "/dw news opens the News page, empty at first")
	check(A:button("Roster") ~= nil and A:button("News") ~= nil, "it is a page of the Guild section, beside the Roster")
	B.level, A.level = 41, 41
	Extra(sim, "Wren Dale", "HUNTER", 8)
	RosterRead(sim, A, C)
	check(A:sees("|cffc79c6eBrann Oakheart|r") and A:sees("reached level 41") and A:sees("just now"), "a level-up shows with when, who in class colour, and what")
	check(A:sees("|cffabd473Wren Dale|r") and A:sees("joined the guild"), "a join too")
	A:click("All  v")
	A:click("Joins and leaves")
	check(A:sees("joined the guild") and not A:sees("reached level 41"), "the filter shows joins and leaves alone")
	A:click("Joins and leaves  v")
	A:click("Level-ups")
	check(A:sees("reached level 41") and not A:sees("joined the guild"), "or level-ups alone")
	A:click("Level-ups  v")
	A:click("All")

	local own, button = Cheer(sim, A, "Song Sky", 41), Cheer(sim, A, "Brann Oakheart", 41)
	check(own ~= nil and not own:IsEnabled(), "Congratulate is disabled on the player's own level-up")
	check(button ~= nil and button:IsEnabled() and button:GetLabel() == "Congratulate", "and offered on a guildmate's")
	local joined = 0
	for _, widget in ipairs(A.widgets) do
		local item = rawget(widget, "item")
		if rawget(widget, "cheer") and sim.visible(widget) and item and item.entry.kind == "join" and sim.visible(widget.cheer) and widget.cheer:GetLabel() == "Welcome" then joined = joined + 1 end
	end
	check(joined == 1, "a join has Welcome in its place (0.19.0), not Congratulate")
	button:Click()
	check(#A.spoken == 1 and A.spoken[1].text == "Congratulations on level 41, Brann!" and A.spoken[1].kind == "GUILD", "one click says one line in guild chat", A.spoken[1] and A.spoken[1].text)
	local heard = B.ns.Chat.Lines()
	check(#heard == 1 and heard[1].who == "Song Sky" and heard[1].text == "Congratulations on level 41, Brann!", "which the guild hears")
	check(A:sees("You congratulated Brann in guild chat."), "the page says it was said")
	button = Cheer(sim, A, "Brann Oakheart", 41)
	check(button ~= nil and not button:IsEnabled() and button:GetLabel() == "Congratulated", "the button is spent")
	button:Click()
	local entry
	for _, item in ipairs(A.ns.News.List()) do if item.who == "Brann Oakheart" then entry = item end end
	local result, why = A.ns.News.Congratulate(entry)
	check(result == nil and why:find("already", 1, true) and #A.spoken == 1 and A.chatTries == 1, "a second congratulation on the same level-up is refused, by button or otherwise", tostring(why))
	sim.advance(30)
	check(#A.spoken == 1 and #B.ns.Chat.Lines() == 1, "and nothing more is said later")
	for _, item in ipairs(A.ns.News.List()) do
		if item.who == "Song Sky" or item.kind == "join" then
			result = A.ns.News.Congratulate(item)
			check(result == nil, "nor is anything said for " .. (item.kind == "join" and "a join" or "the player's own level"))
		end
	end
	check(#A.spoken == 1, "(still one line)")
	check(A:hoverAll() >= 4, "the buttons say what they do")

	-- remembered across a reload
	A:reload()
	sim.advance(5)
	A:slash("/dw news")
	button = Cheer(sim, A, "Brann Oakheart", 41)
	check(button ~= nil and not button:IsEnabled() and button:GetLabel() == "Congratulated", "after a reload the congratulation is remembered")
	for _, item in ipairs(A.ns.News.List()) do if item.who == "Brann Oakheart" then entry = item end end
	check(A.ns.News.Congratulate(entry) == nil and #A.spoken == 0, "and still cannot be said again")
	-- the next level is a new occasion
	B.level = 42
	RosterRead(sim, A)
	button = Cheer(sim, A, "Brann Oakheart", 42)
	check(button ~= nil and button:IsEnabled(), "the next level-up can be congratulated in its turn")

	-- another guildmate's client keeps its own count, and takes the game's chat box when the game holds chat back
	C:slash("/dw news")
	C.lockdown = true
	button = Cheer(sim, C, "Brann Oakheart", 41)
	check(button ~= nil and button:IsEnabled(), "a guildmate has their own button for the same level-up")
	button:Click()
	sim.advance(0.5)
	check((C.chatTries or 0) == 0 and C.chatBox.shown and C.chatBox.kind == "GUILD" and C.chatBox.text == "Congratulations on level 41, Brann!", "held back by the game, the congratulation waits in the game's own chat box")
	check(C:sees("press Enter there"), "and the page says to press Enter there")
	button = Cheer(sim, C, "Brann Oakheart", 41)
	check(not button:IsEnabled(), "that click was the one")
	check(C:pressEnterInChatBox() and #B.ns.Chat.Lines() == 2, "the player's Enter sends it")
	C.lockdown = false

	-- without a guild
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X:slash("/dw news")
	check(X.ns.Hub.Current() == "news" and X:sees("You are not in a guild."), "without a guild the page opens and says so")
	check(#X.ns.News.List() == 0 and X.ns.News.ReadLog() == 0, "and there is no news to gather")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #X.errors == 0, "none of it raised an error")
end)
