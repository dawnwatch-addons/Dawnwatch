-- Scenarios for Settings, Chat Box (0.23.0) : each kind of line nobody asked for goes to the chat tab chosen for it,
-- or nowhere ; answers to the player's own clicks and commands go to the tab in front. The chat windows of the
-- stand-in client are in mock_chatbox.lua. Joined to scenarios.lua by run.py.

local ORDER = { calls = 1, enemies = 2, asks = 3, news = 4, own = 5, updates = 6 }

-- The page's dropdowns, in the order of its kinds.
local function Dropdowns(client, sim)
	local out = {}
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and rawget(widget, "dwLook") == "choice" and sim.visible(widget) then out[#out + 1] = widget end
	end
	return out
end

-- Opens a kind's dropdown on the Chat Box page and picks the entry that says `text`.
local function Pick(client, sim, kind, text)
	local choice = Dropdowns(client, sim)[ORDER[kind]]
	choice:Click()
	sim.layout(client)
	client:click(text)
end

-- The words a kind's dropdown offers.
local function Offered(client, sim, kind)
	local words = {}
	for _, option in ipairs(rawget(Dropdowns(client, sim)[ORDER[kind]], "dwOptions") or {}) do words[#words + 1] = option[2] end
	return table.concat(words, " | ")
end

-- How many lines of that chat window hold `text`.
local function Lines(client, index, text)
	local count = 0
	for _, line in ipairs(client.tabs[index]) do
		if line:find(text, 1, true) then count = count + 1 end
	end
	return count
end

local function Hostile(client, token, name, class, level)
	client:unit(token, { name = name, class = class, level = level, hostile = true, faction = "Horde" })
end

scenario("chat box: each kind of line goes to the tab chosen for it, or nowhere ; answers to the tab in front", function(sim, check)
	local A, B = Guild(sim, 2)
	local Chatbox = A.ns.Chatbox
	local all = true
	for _, kind in ipairs(Chatbox.KINDS) do
		if Chatbox.Chosen(kind.key) ~= "main" then all = false end
	end
	check(all and #Chatbox.KINDS == 6, "as installed, all six kinds go to the main tab")
	A:slash("/dw test")
	check(A:saidIn(1, "calls for backup at") and A:saidIn(1, "That was a test call."), "a call's line and the answer to /dw test, both in the main tab, as before")

	-- a tab of Dawnwatch's own, made in the game's chat box
	local tab = A:openTab("Dawnwatch")
	check(tab == 3, "the game gives the new tab the first free window")
	A:slash("/dw chatbox")
	check(A:sees("CALLS FOR HELP") and A:sees("DAWNWATCH UPDATES") and A:sees("Show in"), "Settings, Chat Box : a heading for each kind")
	check(#Dropdowns(A, sim) == 6, "a dropdown for each kind")
	check(Offered(A, sim, "calls") == "General (the main tab) | Dawnwatch | Nowhere", "each offers the main tab, the other open tabs, nowhere ; never the combat log", Offered(A, sim, "calls"))
	check(A:hover(Dropdowns(A, sim)[1]) ~= nil, "pointed at, a dropdown says what lines the kind holds")
	Pick(A, sim, "calls", "Dawnwatch")
	check(A.ns.Store.Setting("chatCalls") == "Dawnwatch", "the tab is kept by its name")
	A:slash("/dw test")
	check(#A.tabs[3] == 1 and A:saidIn(3, "calls for backup at"), "the call's line goes to the Dawnwatch tab")
	check(Lines(A, 1, "calls for backup at") == 1, "and not to the main tab : it holds only the first call's line")
	local main = #A.tabs[1]
	check(A:saidIn(1, "That was a test call.") and A.tabs[1][main]:find("That was a test call.", 1, true) ~= nil,
		"the answer to the command stays in the tab in front, the main one")

	-- the player reads the Dawnwatch tab : answers come to it
	A:front(3)
	A:slash("/dw help")
	check(#A.tabs[3] > 3 and #A.tabs[1] == main, "with the Dawnwatch tab in front, /dw help answers there")
	A:front(1)

	-- requests and polls : still the main tab, then nowhere
	B:slash("/dw polls")
	B:type("poll-question", "Which night for the guild meeting?")
	B:type("poll-answer-1", "Friday")
	B:type("poll-answer-2", "Saturday")
	B:click("Start Poll")
	sim.advance(2)
	check(A:saidIn(1, "Brann Oakheart asks the guild: Which night"), "a guildmate's poll : in the main tab")
	A:slash("/dw chatbox")
	Pick(A, sim, "asks", "Nowhere")
	local lines = #A.chat
	B:type("poll-question", "Raid or dungeons on Sunday?")
	B:type("poll-answer-1", "Raid")
	B:type("poll-answer-2", "Dungeons")
	B:click("Start Poll")
	sim.advance(2)
	check(#A.chat == lines and not A:said("Raid or dungeons on Sunday?"), "asks set to nowhere : no line anywhere")
	check(A.ns.Polls.Unvoted() == 2, "and the poll still waits on the page and its badge")

	-- guild news to the Dawnwatch tab
	Pick(A, sim, "news", "Dawnwatch")
	B.ns.Outings.Post({ type = "E", when = sim.server + 7200, title = "Deadmines" })
	sim.advance(2)
	check(A:saidIn(3, "posted a guild event: Deadmines") and not A:saidIn(1, "Deadmines"), "a guild event posted : in the Dawnwatch tab only")

	-- the watch : a line for an enemy near, and kill on sight added by Dawnwatch, against one added by the player
	A.ns.Store.Set("spyChat", true)
	Pick(A, sim, "enemies", "Dawnwatch")
	Hostile(A, "nameplate1", "Morg", "WARRIOR", 48)
	check(A:saidIn(3, "Enemy near: Morg") and not A:saidIn(1, "Enemy near"), "an enemy near : in the Dawnwatch tab")
	A.ns.Fire("PLAYER_HUNTED", "Grukk")
	check(A:saidIn(3, "Grukk is on your kill-on-sight list: Killed me twice."), "put on the list by Dawnwatch (killed twice) : a line of the watch")
	A:slash("/dw kos Varg: camps the flight master")
	check(A:saidIn(1, "Varg is on your kill-on-sight list: camps the flight master.") and not A:saidIn(3, "Varg"),
		"put there by the player : the answer, in the tab in front")

	-- updates to the Dawnwatch tab as well, while the main tab is in front
	Pick(A, sim, "updates", "Dawnwatch")
	A.ns.Fire("NEWER_VERSION_SEEN", "Brann Oakheart")
	check(A:saidIn(3, "Brann Oakheart runs a newer Dawnwatch") and not A:saidIn(1, "runs a newer Dawnwatch"), "updates : in the Dawnwatch tab, as chosen")

	-- every kind, each to its own place
	A.ns.Store.Set("chatOwn", "Dawnwatch")
	A.ns.Store.Set("chatUpdates", "off")
	local went = {}
	for _, kind in ipairs(Chatbox.KINDS) do
		local before1, before3 = #A.tabs[1], #A.tabs[3]
		local said = A.ns.Notify(kind.key, "probe " .. kind.key)
		went[kind.key] = (#A.tabs[1] > before1 and "main" or "") .. (#A.tabs[3] > before3 and "tab" or "") .. (said and "" or "none")
	end
	check(went.calls == "tab" and went.enemies == "tab" and went.asks == "none" and went.news == "tab" and went.own == "tab" and went.updates == "none",
		"each kind goes where it was sent", string.format("calls %s, enemies %s, asks %s, news %s, own %s, updates %s",
			went.calls, went.enemies, went.asks, went.news, went.own, went.updates))
	check(A.ns.Notify("something new", "probe") and A:saidIn(1, "probe") , "a kind it does not know goes to the main tab")

	-- the officers' Versions page is under Officers since 0.28.0 (it was the Settings section's eighth page)
	sim.ranks["Song Sky"] = { "Officer", 1 }
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
	A.ns.Store.Set("devMode", true)
	A:slash("/dw versions")
	check(A.ns.Versions.Shown() and select(2, A.ns.Hub.Current()) == "officers", "an officer in developer mode has the Versions page, under Officers")
	A:slash("/dw chatbox")
	check(A:button("Versions") == nil, "and not among Settings' pages")
	-- the longest section's pages stay above Settings ; more pages (made here) and the rows move closer together
	local function Lowest()
		local side, foot, low = A.env.DawnwatchHub.side, nil, nil
		for _, widget in ipairs(A.widgets) do
			if widget._parent == side and widget._kind == "Button" and sim.visible(widget) then
				local rect = sim.rect(widget)
				if widget.dwLabel._text == "Settings" then foot = rect elseif not low or rect[2] < low then low = rect[2] end
			end
		end
		return low, foot[4]
	end
	A:slash("/dw roster")
	local low, foot = Lowest()
	check(A:button("Paths & Promotions") ~= nil and low >= foot, "Guild, the longest section, fits above Settings", low .. " / " .. foot)
	for index = 1, 3 do A.ns.Hub.AddTab({ key = "probe" .. index, title = "Probe " .. index, section = "guild", order = 98 + index, build = function() end }) end
	A:slash("/dw news")
	low, foot = Lowest()
	check(A:button("Probe 3") ~= nil and low >= foot, "with more pages than there is room for, the rows move closer together", low .. " / " .. foot)
	A.ns.Store.Set("devMode", false)
	sim.ranks["Song Sky"] = nil
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)

	A:slash("/dw diag")
	check(A:said("Chat lines: Calls for help: Dawnwatch; Enemies near: Dawnwatch; Requests and polls: nowhere; Guild news: Dawnwatch;"),
		"the self-check says where each kind goes")
	A:reload()
	check(A.ns.Store.Setting("chatCalls") == "Dawnwatch" and A.ns.Store.Setting("chatAsks") == "off", "kept across a reload")
	check(#A.errors == 0 and #B.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("chat box: a tab closed, renamed, or missing on another character sends its lines to the main tab", function(sim, check)
	local A, B = Guild(sim, 2)
	A:openTab("Dawnwatch")
	A:slash("/dw chatbox")
	Pick(A, sim, "news", "Dawnwatch")
	A:closeTab(3)
	check(A:button("Dawnwatch (not open: General)  v") ~= nil, "the page says the chosen tab is not open, and where its lines go")
	B.ns.Outings.Post({ type = "E", when = sim.server + 7200, title = "Deadmines" })
	sim.advance(2)
	check(A:saidIn(1, "posted a guild event: Deadmines"), "its lines go to the main tab meanwhile")
	A:slash("/dw diag")
	check(A:said("Guild news: Dawnwatch (not open: General)"), "and the self-check says so")

	-- another tab takes the window the Dawnwatch tab had : the lines do not follow the number
	check(A:openTab("Trade") == 3, "a new tab, Trade, gets window 3")
	check(Offered(A, sim, "news"):find("Trade", 1, true) ~= nil, "the page lists it at once, while open")
	B.ns.Outings.Post({ type = "E", when = sim.server + 9000, title = "Wailing Caverns" })
	sim.advance(2)
	check(A:saidIn(1, "Wailing Caverns") and not A:saidIn(3, "Wailing Caverns"), "never into Trade, whose window Dawnwatch's tab had")

	-- the name found whatever its capitals ; renamed away, the lines go back to the main tab
	check(A:openTab("dawnwatch") == 4, "a tab called dawnwatch")
	A:slash("/dw chatbox")
	check(rawget(Dropdowns(A, sim)[ORDER.news], "dwValue") == "dawnwatch", "the page shows it chosen, spelt as the tab is")
	B.ns.Outings.Post({ type = "E", when = sim.server + 11000, title = "Shadowfang Keep" })
	sim.advance(2)
	check(A:saidIn(4, "Shadowfang Keep") and not A:saidIn(1, "Shadowfang Keep"), "its lines go there")
	A:renameTab(4, "Loot")
	B.ns.Outings.Post({ type = "E", when = sim.server + 13000, title = "Blackfathom Deeps" })
	sim.advance(2)
	check(A:saidIn(1, "Blackfathom Deeps") and not A:saidIn(4, "Blackfathom Deeps"), "renamed Loot : back to the main tab")

	-- B has no tab of that name : its own choice is its own, and its lines stay in its main tab
	B.ns.Store.Set("chatNews", "Dawnwatch")
	A.ns.Outings.Post({ type = "E", when = sim.server + 15000, title = "Razorfen Kraul" })
	sim.advance(2)
	check(B:saidIn(1, "Razorfen Kraul"), "a character without the tab gets the lines in its main tab")
	check(#A.errors == 0 and #B.errors == 0, "no error", table.concat(A.errors, " | ") .. table.concat(B.errors, " | "))
end)
