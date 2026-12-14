-- Scenario for 0.18.3 : the sidebar and the tabs say what each section and page holds (the user, 2026-11-24:
-- "its not clear as to which tab achievements are under until you explore the whole interface by hand").
-- Joined to scenarios.lua by run.py.

local function Side(client, title)
	for _, widget in ipairs(client.widgets) do
		local label = rawget(widget, "dwLabel")
		if rawget(widget, "dwLook") == "nav" and widget._parent == client.env.DawnwatchHub.side and label and label:GetText() == title then return widget end
	end
	return nil
end

local function Has(lines, text)
	for _, line in ipairs(lines or {}) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

scenario("tips: the sidebar and the tabs say what each section and page holds", function(sim, check)
	local A, B = Guild(sim, 2)
	A.rankIndex, B.rankIndex = 0, 3
	for _, client in ipairs({ A, B }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(5)
	A.ns.Store.Set("devMode", true)
	A:slash("/dw home")
	local missing = {}
	for _, page in ipairs(A.ns.Hub.Keys()) do
		if A.ns.Hub.About(page.key) == "" then missing[#missing + 1] = page.key end
	end
	check(#missing == 0, "every page says what it holds", missing[1])

	-- a section : what it is for, each of its pages with what it holds, what a click does
	local lines = A:hover(Side(A, "Members"))
	check(lines and lines[1] == "Members" and Has(lines, "Your guildmates"), "the Members section says what it is for", lines and table.concat(lines, " | "))
	check(Has(lines, "Roster:") and Has(lines, "News:") and Has(lines, "Activity:") and Has(lines, "Classes & Roles:"), "and lists its pages")
	check(Has(lines, "Right-click: go straight to one of its pages."), "and what a click does")
	-- 0.28.0 : what is the player's own is under Character, Achievements among it (the user, 2026-12-04: "some sections
	-- are hard to find, such as the gear page under raids")
	lines = A:hover(Side(A, "Character"))
	check(Has(lines, "Gear Guide:") and Has(lines, "Gear:") and Has(lines, "Attunements:") and Has(lines, "Achievements:") and Has(lines, "Masters of each profession (300)"),
		"Character names the Gear Guide, Gear, Attunements and Achievements", lines and table.concat(lines, " | "))
	lines = A:hover(Side(A, "Raids & Events"))
	check(Has(lines, "Events:") and Has(lines, "My Loot:") and Has(lines, "Guild Loot:") and not Has(lines, "Reserves:") and not Has(lines, "Gear:"), "Raids & Events names the events, My Loot and Guild Loot, and no gear")
	-- a section of one page : what it is, and its word
	lines = A:hover(Side(A, "Chat"))
	check(Has(lines, "Guild chat inside the window.") and Has(lines, "/dw chat") and not Has(lines, "Guild Chat:"), "a section of one page: what it is, and its word")

	-- a tab : what the page holds, and its word
	A:slash("/dw guide")
	lines = A:hover("Achievements")
	check(lines and lines[1] == "Achievements" and Has(lines, "Masters of each profession") and Has(lines, "/dw achievements"), "the Achievements tab says what it holds, and its word")
	A:slash("/dw watch")
	lines = A:hover("Calls")
	check(lines and Has(lines, "Every open call for backup") and Has(lines, "Called Muster before Dawnwatch 0.28.0.") and Has(lines, "/dw muster"), "a renamed tab says its old name too")
	A:slash("/dw myloot")
	lines = A:hover("Guild Loot")
	check(lines and Has(lines, "Called Loot History before Dawnwatch 0.37.0."), "and the version that renamed it", lines and table.concat(lines, " | "))
	-- a group's name says what it holds
	lines = A:hover(A:button("Leading"))
	check(lines and lines[1] == "Leading" and Has(lines, "For those who lead") and Has(lines, "fold its sections away"), "the Leading group says what it holds, and an officer may fold it",
		lines and table.concat(lines, " | "))

	-- what waits shows beside the page's name
	B.ns.Requests.Ask({ item = "Elixir of Giants", target = A.ns.Me() })
	sim.advance(5)
	A:slash("/dw home")
	lines = A:hover(Side(A, "Crafting"))
	check(Has(lines, "Crafting Requests (1):"), "a page's waiting things are counted in its section's tooltip", lines and table.concat(lines, " | "))

	-- only the pages the player may see
	B.ns.Store.Set("devMode", true)
	B:slash("/dw settings")
	lines = B:hover(Side(B, "Settings"))
	check(Has(lines, "Look:") and not Has(lines, "Versions:") and not sim.visible(Side(B, "Officers")), "a member's sidebar names no officers' page")
	-- an officer without developer mode : the Officers section is one page, Versions not named
	A.ns.Store.Set("devMode", false)
	A:slash("/dw settings")
	lines = A:hover(Side(A, "Officers"))
	check(not Has(lines, "Versions:") and Has(lines, "Officers:") and Has(lines, "Promotions:") and Has(lines, "Guild Info:"), "an officer's without developer mode names no Versions page (0.32.0 : the paths and Guild Info pages are named)",
		lines and table.concat(lines, " | "))
	A.ns.Store.Set("devMode", true)
	lines = A:hover(Side(A, "Officers"))
	check(Has(lines, "Versions:"), "an officer's with developer mode does, under Officers")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)
