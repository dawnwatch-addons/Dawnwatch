-- Scenario for 0.18.0 : everything can be reached, and nothing raises. Every page from its /dw word and from the
-- sidebar ; every button on every page clicked once ; every tooltip drawn ; as an officer and as a member, at the
-- first size and at a big one. Joined to scenarios.lua by run.py.

local function InPage(widget, key)
	local frame = widget
	while frame do
		if rawget(frame, "dwPage") ~= nil then return frame.dwPage == key end
		frame = frame._parent
	end
	return false
end

local EXTRA = { "DawnwatchDraft", "DawnwatchCamp", "DawnwatchLootAsk", "DawnwatchOffer" }

local function HasTip(widget)
	return rawget(widget, "dwTipSet") and (rawget(widget, "dwTipTitle") or rawget(widget, "dwTipLink")) or rawget(widget, "dwLink")
end

local function Called(widget)
	return tostring(rawget(widget, "dwSays") or rawget(widget, "dwTipTitle") or rawget(widget, "dwTipLink") or rawget(widget, "dwLook") or widget._kind)
end

local function Within(widget, outer)
	while widget do
		if widget == outer then return true end
		widget = widget._parent
	end
	return false
end

-- Every tooltip on the page can be pointed at (0.20.1 ; the user, of 0.20.0's bank slots: "they dont show up unless
-- you mousover on a precise section of the item") : at the middle of a widget with a tooltip, the frame that takes
-- the mouse is the widget itself, or something lying on it with a tooltip of its own. Another window lying over the
-- hub (the rally banner a click brought up) is not the page's doing, and is passed over.
local function Covered(sim, client, key, problems)
	local hub = client.env.DawnwatchHub
	for _, widget in ipairs(client.widgets) do
		if HasTip(widget) and sim.visible(widget) and InPage(widget, key) then
			local rect = sim.rect(widget)
			if rect[3] - rect[1] > 1 and rect[4] - rect[2] > 1 then
				local taker = client:at((rect[1] + rect[3]) / 2, (rect[2] + rect[4]) / 2)
				if taker ~= widget and not (taker and HasTip(taker)) and not (taker and not Within(taker, hub)) then
					problems[#problems + 1] = key .. ": the tooltip of " .. Called(widget) .. " is covered by " .. (taker and Called(taker) or "nothing")
				end
			end
		end
	end
end

-- Open every page the client may see, click every button on it once, draw every tooltip. Returns how many pages,
-- how many clicks, and what went wrong.
local function Exercise(sim, client)
	local problems, pages, clicks = {}, 0, 0
	for _, page in ipairs(client.ns.Hub.Keys()) do
		if page.seen then
			client:slash("/dw " .. page.key)
			if client.ns.Hub.Current() ~= page.key then problems[#problems + 1] = "/dw " .. page.key .. " opened " .. tostring(client.ns.Hub.Current()) end
			pages = pages + 1
			local buttons = {}
			for _, widget in ipairs(client.widgets) do
				if widget._kind == "Button" and sim.visible(widget) and widget._enabled and InPage(widget, page.key) then buttons[#buttons + 1] = widget end
			end
			for _, button in ipairs(buttons) do
				if sim.visible(button) and button._enabled then
					clicks = clicks + 1
					local ok, problem = pcall(button.Click, button, "LeftButton")
					if not ok then problems[#problems + 1] = page.key .. ": " .. tostring(problem) end
					ok, problem = pcall(button.Click, button, "RightButton")
					if not ok then problems[#problems + 1] = page.key .. " (right-click): " .. tostring(problem) end
					client.ns.Kit.CloseMenu()
					for _, name in ipairs(EXTRA) do if client.env[name] then client.env[name]:Hide() end end
					if client.ns.Hub.Current() ~= page.key or not client.ns.Hub.IsOpen() then client:slash("/dw " .. page.key) end
				end
			end
			local ok, problem = pcall(client.hoverAll, client)
			if not ok then problems[#problems + 1] = page.key .. " (tooltips): " .. tostring(problem) end
			Covered(sim, client, page.key, problems)
		end
	end
	-- every problem in the first one's place, so that a failure names them all
	if #problems > 1 then problems[1] = table.concat(problems, " | ") end
	return pages, clicks, problems
end

scenario("reach: every page opens from its word and the sidebar, and every button on it can be clicked", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 3, 3, 3
	for _, client in ipairs({ A, B, C, D }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	-- standalone (0.18.2) : none of the other addons Dawnwatch reads is installed for this whole test
	for _, client in ipairs({ A, B, C, D }) do
		local bridges = client.ns.Bridges
		check(not (bridges.HasTrueSpy() or bridges.HasAttune() or bridges.HasBagnon() or bridges.HasAuctionator() or bridges.HasKinFolk() or bridges.HasOpenMap()),
			"standalone: " .. client.name .. " has none of TrueSpy, Attune, Bagnon, Auctionator, KinFolk, OpenMap")
	end
	A.ns.Store.Set("devMode", true) -- the officers' Versions page too
	-- something on every page : loot Gargul handed out, an event, a recruit, a wish
	sim.items[16800], sim.items[16812] = "Arcanist Boots", "Gloves of Prophecy"
	A.raidZone = "Molten Core"
	sim.gargulAward(A, { item = 16800, to = "Brann Oakheart" }, { A, B })
	sim.gargulAward(A, { item = 16812, to = "Mira Vale", os = true }, { A, B })
	A.ns.Outings.Post({ type = "E", when = sim.server + 7200, title = "Guild meeting" })
	A.ns.Recruits.Add("Kael Stormwind")
	A.ns.Wishlist.Add(16800)
	sim.advance(10)

	local pages, clicks, problems = Exercise(sim, A)
	check(pages >= 40, "an officer reaches every page", pages)
	check(#problems == 0, "clicking every button on every page raised nothing (officer, " .. clicks .. " clicks)", problems[1])
	check(#A.errors == 0, "and the addon caught no error", A.errors[1])
	-- the sidebar leads to every section, and the Go-to menu lists them
	local sections, seen = {}, {}
	for _, page in ipairs(A.ns.Hub.Keys()) do
		if page.seen and not seen[page.section] then
			seen[page.section] = true
			sections[#sections + 1] = page.section
		end
	end
	local reached, been = 0, {}
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget._parent == A.env.DawnwatchHub.side then
			widget:Click("LeftButton")
			local _, section = A.ns.Hub.Current()
			if seen[section] and not been[section] then been[section], reached = true, reached + 1 end
		end
	end
	check(reached == #sections, "every section from the sidebar", reached .. " of " .. #sections)
	-- pointed at, a section's icon is its section's : tooltip, glow and click (0.20.1 ; the icon had taken the mouse)
	local icons, through = 0, 0
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget._parent == A.env.DawnwatchHub.side and rawget(widget, "dwIcon") then
			icons = icons + 1
			local taker, lines = A:pointAt(widget.dwIcon)
			if taker == widget and lines and #lines > 0 then through = through + 1 end
		end
	end
	check(icons >= 5 and through == icons, "pointed at, a section's icon in the sidebar shows its section's tooltip", through .. " of " .. icons)
	A.ns.Hub.Index()
	local entries = 0
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwSays") and widget.dwSays:find("^menu: ") and sim.visible(widget) then entries = entries + 1 end
	end
	A.ns.Kit.CloseMenu()
	check(entries >= #sections, "the Go-to menu lists every section", entries)

	-- a member : no officer pages, and nothing raises either
	pages, clicks, problems = Exercise(sim, C)
	check(not C.ns.Hub.Has("recruits") and not C.ns.Hub.Has("interview") and pages >= 33, "a member reaches every page that is theirs", pages)
	check(#problems == 0 and #C.errors == 0, "clicking every button raised nothing (member, " .. clicks .. " clicks)", problems[1] or C.errors[1])

	-- at a big size, with the largest letters
	A:slash("/dw text largest")
	A:resize(A.env.DawnwatchHub, A.ns.Hub.MIN_WIDTH + 400, A.ns.Hub.MIN_HEIGHT + 250)
	pages, clicks, problems = Exercise(sim, A)
	check(#problems == 0 and #A.errors == 0, "nor at a big size with the largest letters", problems[1] or A.errors[1])
	check(#B.errors + #D.errors == 0, "nor on the clients of those it reached", B.errors[1] or D.errors[1])

	-- and on parchment, the other window style (Dark stone is the default since 0.20.1)
	D.ns.Store.Set("look", "game")
	D:reload()
	sim.advance(10)
	pages, clicks, problems = Exercise(sim, D)
	check(D.ns.Kit.Paper() and pages >= 33 and #problems == 0 and #D.errors == 0, "nor on parchment (member, " .. clicks .. " clicks)", problems[1] or D.errors[1])
end)
