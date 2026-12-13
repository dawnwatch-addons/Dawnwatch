-- Scenarios for what only shows at size or over time : long recipe lists in many parts, saved data of the
-- board and the camps, a throttled send, and the smaller paths the other scenarios do not walk.
-- Joined to scenarios.lua by run.py.

scenario("artisans: a long recipe list travels in parts, at the game's pace, and arrives whole", function(sim, check)
	local A, B, C = Guild(sim)
	local recipes = {}
	for index = 1, 120 do
		local id = 20000 + index
		sim.items[30000 + index] = "Reagent " .. index
		recipes[id] = { name = "Crimson Pattern " .. index, mats = { { 30000 + index, index % 7 + 1 }, { 30001, 2 }, { 30002, 12 } } }
	end
	-- a name of forty letters of four bytes each : too long to travel beside its materials
	recipes[20500] = { name = string.rep("\240\157\148\152", 40), mats = { { 30003, 1 }, { 30004, 2 }, { 30005, 3 }, { 30006, 4 }, { 30007, 5 }, { 30008, 6 }, { 30009, 7 }, { 30010, 8 } } }
	A.book = { open = true, id = 197, name = "Tailoring", skill = 300, max = 300, recipes = recipes }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	check(A.ns.Artisans.lastScan.total == 121, "121 recipes are read from the book", A.ns.Artisans.lastScan.total)
	local mark = #A.sent
	B:slash("/dw artisans")
	sim.advance(3)
	check(#B.ns.Artisans.Search("") < 121, "(the list is still arriving after three seconds)")
	sim.advance(90)
	local parts, gaps = 0, true
	for index = mark + 1, #A.sent do
		if A.sent[index].text:find("^1%^AR%^") then
			parts = parts + 1
			if #A.sent[index].text > 255 then gaps = false end
		end
		if index > mark + 1 and A.sent[index].at - A.sent[index - 1].at < 1.0 then gaps = false end
	end
	check(parts >= 20 and parts <= 60, "the list goes out in a few dozen parts", parts)
	check(gaps, "each within the game's size limit, never two within a second")
	check(#B.ns.Artisans.Search("") == 121, "all 121 arrive at the guildmate who asked", #B.ns.Artisans.Search(""))
	check(#C.ns.Artisans.Search("") == 121, "and at the one who did not : one answer serves everyone online", #C.ns.Artisans.Search(""))
	local found = B.ns.Artisans.Search("Crimson Pattern 77")
	check(#found == 1 and B.ns.Artisans.MatsText(found[1]) == "1 Reagent 77, 2 Reagent 1, 12 Reagent 2", "with each recipe's materials and quantities", found[1] and B.ns.Artisans.MatsText(found[1]))
	local long = B.ns.Artisans.Search("Recipe 20500")
	check(#long == 1 and #B.ns.Artisans.Mats(long[1]) == 8, "a recipe too long for a message travels without its name and with its materials", #long)
	-- asked again at once, the crafter does not send it all again
	local again = #A.sent
	C.ns.Artisans.RequestStale()
	local P = C.ns.Protocol
	A:hear("Mira Vale", P.Encode("AQ", { target = "Song Sky", prof = 197, mode = "f" }))
	A:hear("Brann Oakheart", P.Encode("AQ", { target = "Song Sky", prof = 197, mode = "f" }))
	sim.advance(20)
	check(#A.sent - again <= 2, "asked again within minutes, the crafter does not send the list a second time", #A.sent - again)
	-- a request for someone else is not answered
	local other = #B.sent
	B:hear("Mira Vale", P.Encode("AQ", { target = "Song Sky", prof = 197, mode = "f" }))
	sim.advance(5)
	check(#B.sent == other, "a request addressed to another crafter is not answered")

	-- numbers only : names from the game's own spell names where it has them
	local D = sim.client("Tolen Ash", { guild = GUILD })
	D.ns.Config.ARTISAN_MODE = "i"
	sim.spells[20001] = "Crimson Pattern 1"
	sim.advance(200)
	D:slash("/dw artisans")
	sim.advance(40)
	check(#D.ns.Artisans.Search("") == 121, "asked for numbers only, the list still arrives whole", #D.ns.Artisans.Search(""))
	local named = D.ns.Artisans.Search("Crimson Pattern 1")
	check(#named == 1 and not D.ns.Artisans.KnowsMats(named[1]), "a recipe known by number takes the game's spell name, and its materials are not known")
	D:type("recipe-search", "Crimson Pattern 1")
	check(D:sees("Materials not known yet: ask the crafter."), "which the tab says")
	check(#D.ns.Artisans.Search("Recipe 20002") == 1, "one the game has no name for is listed by its number")

	-- a delta that does not fit the copy here marks the list out of date instead of guessing
	A.book.recipes[21000] = { name = "New Cloak", mats = {} }
	C.swallowed = false
	sim.onDeliver = function(from, to, text) if to == C and text:find("^1%^AN%^") then return false end end
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(40)
	sim.onDeliver = nil
	check(#B.ns.Artisans.Search("New Cloak") == 1 and #C.ns.Artisans.Search("New Cloak") == 0, "(C missed the news of one new recipe)")
	A.book.recipes[21001] = { name = "Newer Cloak", mats = {} }
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(40)
	check(#C.ns.Artisans.Search("Newer Cloak") == 0 and select(1, C.ns.Artisans.StaleCount()) == 1, "news that builds on something missed marks the list out of date, and adds nothing")
	sim.advance(200)
	C:slash("/dw artisans")
	sim.advance(120)
	check(#C.ns.Artisans.Search("Cloak") == 2, "and the next look fetches it whole", #C.ns.Artisans.Search("Cloak"))
	-- forgetting a profession the character dropped
	check(A.ns.Artisans.Forget("Tailoring") and #A.ns.Artisans.Search("") == 0, "a profession is forgotten only when the player says so")
	check(not A.ns.Artisans.Forget("Tailoring"), "once")
end)

scenario("saved data: the board and the camps come back after a reload, and a newcomer gets standing camps", function(sim, check)
	local A, B = Guild(sim, 2)
	local post = A.ns.Board.Post("G", "Deadmines tonight", "need a healer")
	A:moveTo(1434, 0.4, 0.4)
	local camp = A.ns.Camps.Report({ site = A.ns.Geo.Here(), tier = 2, ready = "fire" })
	sim.advance(3)
	B:reload()
	sim.advance(1)
	check(B.ns.Board.Get(post) ~= nil and B.ns.Board.Get(post).title == "Deadmines tonight", "a post is on the board after a reload")
	check(#B.ns.Camps.List() == 1 and B.ns.Camps.List()[1].tier == 2, "and a camp on the list")
	A:reload()
	sim.advance(1)
	check(A.ns.Board.IsMine(A.ns.Board.Get(post)) and A.ns.Board.Close(post), "the author still owns the post after a reload, and can close it")
	check(A.ns.Camps.Mine() ~= nil and A.ns.Camps.PackUp(camp), "and the owner still owns the camp, and can pack it up")
	sim.advance(3)
	check(#B.ns.Board.List() == 0 and #B.ns.Camps.List() == 0, "which the guild takes")
	-- broken records in the file are dropped, sound ones kept
	local second = A.ns.Board.Post("N", "A note", "")
	sim.advance(40)
	local third = A.ns.Camps.Report({ site = A.ns.Geo.Here(), tier = 1 })
	sim.advance(3)
	local guild = B.env.DawnwatchDB.guilds[GUILD]
	guild.board["Song Sky:zz:1"] = { id = "Song Sky:zz:1", owner = "Brann Oakheart", rev = 5, created = 5, kind = "N", status = "O" }
	guild.board.junk = "text"
	guild.camps["Nobody:zz:1"] = { id = "Nobody:zz:1", owner = "Nobody", rev = 5, status = "O", map = 1434, x = 7, y = 0.5 }
	B:reload()
	sim.advance(1)
	check(B.ns.Board.Get(second) ~= nil and B.ns.Board.Get("Song Sky:zz:1") == nil and B.ns.Board.Get("junk") == nil, "a post whose owner does not match its id, and junk, are dropped from the file")
	check(#B.ns.Camps.List() == 1, "and a camp off the map with them", #B.ns.Camps.List())
	-- a newcomer gets the standing camp from its owner
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(45) -- the newcomer asks after up to 14 s, and a post is repeated up to 20 s after it was asked for
	check(#C.ns.Camps.List() == 1 and C.ns.Camps.List()[1].id == third, "a guildmate who logs in later gets the standing camp from its owner")
	check(#C.ns.Board.List() == 1, "and the open post from its author")
end)

scenario("the smaller paths: a throttled send, the roster's search, a fight that pauses, pins under the mouse", function(sim, check)
	local A, B = Guild(sim, 2)
	-- the game says "too fast" : the message is kept and sent a little later
	A.bucket.tokens, A.bucket.at = 0, sim.uptime + 5
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(2)
	check(B.ns.Rally.Get(id) == nil and A.ns.Comms.Waiting() == 1, "a send the game throttles is kept in the queue")
	sim.advance(8)
	check(B.ns.Rally.Get(id) ~= nil, "and goes out when the game takes it")
	-- text of four-byte letters at every limit : cut to fit, never in the middle of a letter
	local P = A.ns.Protocol
	local glyph = "\240\157\148\152"
	local text = P.Encode("R", { id = id, rev = 1800000900, status = "O", created = 1800000000, ttl = 900, map = 1434, x = 0.5, y = 0.5,
		enemy = string.rep(glyph, 24), place = string.rep(glyph, 28), note = string.rep(glyph, 60) })
	check(text ~= nil and #text <= 255, "a call whose texts are all too long in bytes is cut to fit one message", text and #text)
	local _, back = P.Decode(text)
	check(back ~= nil and back.enemy:gsub(glyph, "") == "" and back.place:gsub(glyph, "") == "" and back.note:gsub(glyph, "") == "", "and no letter is cut in half")
	check(#back.enemy > 0 and #back.note > 0, "with something of each text left", #back.enemy .. " " .. #back.note)

	-- the roster's search
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	A:slash("/dw roster")
	sim.advance(2)
	A:type("roster-search", "warrior")
	check(A:sees("Brann Oakheart") and not A:sees("Song Sky|r"), "the roster's search finds a class")
	A:type("roster-search", "garrick")
	check(not A:sees("Old Garrick"), "an offline member stays hidden while Online only is ticked")
	A:click("Online only")
	check(A:sees("Old Garrick") and A:sees("offline"), "and shows without it")
	A:type("roster-search", "")
	-- clicking an online guildmate in the roster selects them ; the card's Whisper button drafts the whisper
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "zone") and rawget(widget, "item") and widget.item.member.name == "Brann Oakheart" then row = widget end
	end
	row:Click()
	sim.advance(0.5)
	check(not A.chatBox.shown, "clicking a guildmate in the roster opens no whisper by itself")
	A:click("Whisper")
	sim.advance(0.5)
	check(A.chatBox.shown and A.chatBox.target == "Brann Oakheart" and A.chatBox.text == "", "the card's Whisper button opens an empty whisper to the selected guildmate")
	-- where the chat box cannot be opened, the text is printed instead of lost
	A.noChatBox, A.chatBox.shown = true, false
	A.env.ChatFrameUtil.ChooseBoxForSend = function() return nil end
	A.ns.Roster.Whisper("Brann Oakheart", "hello there")
	check(A:said("The chat box would not open. Whisper Brann Oakheart: hello there"), "if the chat box cannot be opened, the text is printed for the player")

	-- a fight that pauses and goes on is one encounter ; one that ends is closed
	local Watch = A.ns.Watch
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde", aims = true })
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 100, 1)
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(3)
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("PLAYER_SWING", 2.0, 0)
	check(Watch.Opener(Watch.Get("Grukk")) == "them", "a fight that resumes within seconds keeps its first blow")
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(12)
	check(Watch.Get("Grukk").opener == "them", "when it is over, the verdict stays with the enemy's entry")
	A.units = {}
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde" })
	A:fire("PLAYER_SWING", 2.0, 0)
	A:fire("PLAYER_REGEN_DISABLED")
	check(Watch.Opener(Watch.Get("Grukk")) == "you", "a new fight is judged afresh")

	-- pins : tooltip, pulse, click
	B:moveTo(1434, 0.5, 0.5)
	B.ns.Rally.Show(id)
	local pin
	for _, widget in ipairs(B.widgets) do
		if widget._kind == "Button" and rawget(widget, "pin") and sim.visible(widget) then pin = widget end
	end
	check(pin ~= nil and pin._scripts.OnUpdate ~= nil, "a pin just pointed at pulses")
	pin._scripts.OnUpdate(pin, 0.1)
	pin._scripts.OnEnter(pin)
	local tip = B.env.GameTooltip._lines
	check(tip[1] == "Song Sky calls for backup" and tip[2]:find("Stranglethorn Vale", 1, true), "its tooltip names the caller and the place", tip[1])
	pin._scripts.OnLeave(pin)
	pin:Click()
	check(B.ns.Hub.IsOpen() and B.ns.Hub.Current() == "muster", "clicking the pin opens the Muster board on the call")
	-- a place pointed at that nothing else draws gets a pin of its own
	B.ns.Geo.Show({ map = 1434, x = 0.2, y = 0.2 }, "somewhere", "A place")
	check(B.ns.Pins.shown.somewhere ~= nil and B.ns.Pins.shown.somewhere.kind == "site", "any place pointed at gets a pin")
	B.ns.Pins.Unfocus("somewhere")
	check(B.ns.Pins.shown.somewhere == nil, "which goes when it is no longer pointed at")
	-- changing guild : what was heard in one is not shown in the other
	B.guild = "Another Guild"
	B:fire("PLAYER_GUILD_UPDATE", "target")
	check(#B.ns.Rally.List() == 1, "a guild change of some other unit changes nothing")
	B:fire("PLAYER_GUILD_UPDATE", "player")
	check(#B.ns.Rally.List() == 0 and #B.ns.Board.List() == 0, "in another guild, the first guild's calls are not shown")
	B.guild = GUILD
	B:fire("PLAYER_GUILD_UPDATE", "player")
	check(#B.ns.Rally.List() == 1, "and they are there again on returning")
end)
