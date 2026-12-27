-- Dawnwatch: the Watch tab. Hostile players this character was allowed to see : when, where, fights won and
-- lost (only what the evidence supports), who struck first when that can be told ; and the buttons that put
-- one on the kill-on-sight list or have them ignored (Features\Spy.lua).
-- Rally for Backup stands at the top of the page as well as in the window's header.
local ADDON, ns = ...

local Config, U, Kit, Geo = ns.Config, ns.Util, ns.Kit, ns.Geo
local C = Kit.C

local page, list, lastDeath, countIt, rallyNamed, forget, spyLine, spyOpen, kosIt, kosWhy, ignoreIt

local OPENER = { you = "You struck first", them = "They struck first", unknown = "Unknown" }

local function Row(row)
	row.name = Kit.Text(row, 13, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.name:SetWidth(190)
	row.seen = Kit.Text(row, 11, "dim")
	row.seen:SetPoint("LEFT", row, "LEFT", 200, 0)
	row.seen:SetWidth(78)
	row.where = Kit.Text(row, 11, "dim")
	row.where:SetPoint("LEFT", row, "LEFT", 282, 0)
	row.where:SetWidth(230)
	row.deaths = Kit.Text(row, 12, "text", "CENTER")
	row.deaths:SetPoint("LEFT", row, "LEFT", 516, 0)
	row.deaths:SetWidth(96)
	row.opener = Kit.Text(row, 11, "dim")
	row.opener:SetPoint("LEFT", row, "LEFT", 616, 0)
	row.opener:SetWidth(160)
end

local function Fill(row, item)
	local entry, now = item.entry, ns.Now()
	local detail = {}
	if U.ClassName(entry.class) then detail[#detail + 1] = U.ClassName(entry.class) end
	if entry.level then detail[#detail + 1] = tostring(entry.level) end
	-- the mark of TrueSpy's kill-on-sight list stands first : the end of a long name is what gets cut
	row.name:SetText((ns.Spy and ns.Spy.IsKos(entry.name) and "|cffff6a5aKOS  |r" or "") .. U.ClassText(entry.class, entry.name)
		.. (#detail > 0 and ("  |cffa89c8c" .. table.concat(detail, " ") .. "|r") or ""))
	row.seen:SetText(entry.last and U.Since(now - entry.last) or "never seen")
	row.where:SetText(entry.map and Geo.Describe({ map = entry.map, x = entry.x, y = entry.y }) or "unknown")
	local deaths, wins = tonumber(entry.deaths) or 0, tonumber(entry.wins) or 0
	row.deaths:SetText((deaths == 0 and wins == 0) and "-" or (wins .. " / " .. deaths))
	Kit.Colour(row.deaths, deaths > wins and "bad" or (wins > 0 and "good" or "dim"))
	local opener = ns.Watch.Opener(entry)
	row.opener:SetText(OPENER[opener] or "Unknown")
	Kit.Colour(row.opener, opener == "unknown" and "off" or "text")
end

local function Draw()
	local items = {}
	for _, entry in ipairs(ns.Watch.List()) do items[#items + 1] = { key = entry.name, entry = entry } end
	list:SetItems(items, "No hostile players seen yet.\n\nThis client lets an addon see an enemy only when you target them, put the mouse over them, or their nameplate shows. The list stays on this character and is never sent to anyone.")

	local selected = list:Selected()
	rallyNamed:SetOn(selected ~= nil)
	forget:SetOn(selected ~= nil)
	rallyNamed:SetLabel(selected and ("Rally Naming " .. U.FirstName(selected.entry.name)) or "Rally Naming...")
	-- (ns.Spy is in a file of its own, added in 0.12.0 : it is not there when the game took that update in with
	-- /reload instead of a restart ; the page must not raise for want of it)
	local isKos, reason, whose, guild = false, "", nil, nil
	if selected and ns.Spy then isKos, reason, whose, guild = ns.Spy.IsKos(selected.entry.name) end
	local mine = isKos and whose == "you"
	kosIt:SetOn(selected ~= nil and ns.Spy ~= nil)
	kosIt:SetLabel(mine and "Off the List" or "Kill on Sight")
	kosIt:SetStyle(mine and "crimson" or "plain")
	ignoreIt:SetOn(selected ~= nil and ns.Spy ~= nil)
	local ignored = selected and ns.Spy and ns.Spy.IsIgnored(selected.entry.name)
	ignoreIt:SetLabel(ignored and "Announce" or "Ignore")
	ignoreIt:SetStyle(ignored and "crimson" or "plain")
	if not kosWhy:HasFocus() then kosWhy:SetText(mine and reason or "") end

	-- what TrueSpy keeps of the selected enemy, when TrueSpy is there (Features\Bridges.lua)
	local spy = selected and ns.Bridges.SpyText(selected.entry.name)
	local lines = {}
	if selected and ns.Spy then
		local threat = ns.Spy.Threat(selected.entry)
		if selected.entry.guild then lines[#lines + 1] = "<" .. selected.entry.guild .. ">" end
		lines[#lines + 1] = "Threat " .. threat .. " (" .. ns.Spy.Rank(threat) .. ")"
		if isKos then lines[#lines + 1] = "kill on sight" .. ns.Spy.Whose(whose, guild) .. (reason ~= "" and (": " .. reason) or "") end
	end
	if spy then lines[#lines + 1] = spy end
	spyLine:SetText(table.concat(lines, "   "))
	spyOpen:SetShown(ns.Bridges.HasTrueSpy() and ns.Store.Setting("useTrueSpy") ~= false)

	local death = ns.Watch.LastDeath()
	if not death then
		lastDeath:SetText("No death recorded on this character.")
		countIt:Hide()
	else
		local where = death.map and Geo.Describe({ map = death.map, x = death.x, y = death.y }) or "an instance or an unknown place"
		local text = "Last death: " .. U.Since(ns.Now() - death.at) .. " at " .. where .. ". "
		if death.counted then
			text = text .. "Counted against " .. death.by .. " (" .. death.evidence .. ")."
			countIt:Hide()
		else
			local name = selected and selected.entry.name or death.likely
			text = text .. (death.likely and ("Likely " .. death.likely .. ", not counted: nothing proves it.") or "Killer unknown.")
			countIt:SetShown(name ~= nil)
			if name then
				countIt.name = name
				countIt:SetLabel("Count It Against " .. U.FirstName(name))
			end
		end
		lastDeath:SetText(text)
	end
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT

	local rally = Kit.Button(page, "Rally for Backup", 180, 30, "gold")
	rally:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	rally:SetScript("OnClick", function() ns.RallyDraft.Open() end)
	rallyNamed = Kit.Button(page, "Rally Naming...", 190, 30, "crimson")
	rallyNamed:SetPoint("LEFT", rally, "RIGHT", 8, 0)
	rallyNamed:SetScript("OnClick", function()
		local selected = list:Selected()
		if selected then ns.RallyDraft.Open({ enemy = selected.entry }) end
	end)
	Kit.Tip(rallyNamed, "Rally naming this enemy", "Opens the rally draft with the selected enemy already chosen.")
	forget = Kit.Button(page, "Forget", 80, 24, "plain")
	forget:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -3)
	forget:SetScript("OnClick", function()
		local selected = list:Selected()
		if selected then ns.Watch.Forget(selected.entry.name) end
	end)
	Kit.Tip(forget, "Forget", "Takes the selected enemy off this list. A kill-on-sight entry stays until you take it off.")
	ignoreIt = Kit.Button(page, "Ignore", 76, 24, "plain")
	ignoreIt:SetPoint("RIGHT", forget, "LEFT", -6, 0)
	ignoreIt:SetScript("OnClick", function()
		local selected = list:Selected()
		if selected then ns.Spy.Ignore(selected.entry.name, not ns.Spy.IsIgnored(selected.entry.name)) end
	end)
	Kit.Tip(ignoreIt, "Ignore", "An ignored player is listed and never announced. Click again to have them announced.")
	kosIt = Kit.Button(page, "Kill on Sight", 112, 24, "plain")
	kosIt:SetPoint("RIGHT", ignoreIt, "LEFT", -6, 0)
	kosIt:SetScript("OnClick", function()
		local selected = list:Selected()
		if not selected then return end
		local name = selected.entry.name
		if select(3, ns.Spy.IsKos(name)) == "you" then
			ns.Spy.Unkos(name)
		else
			local ok, why = ns.Spy.Kos(name, kosWhy:GetText())
			if not ok then ns.Print(why) end
		end
		kosWhy:ClearFocus()
	end)
	Kit.Tip(kosIt, "Kill on sight", "Puts the selected enemy on your kill-on-sight list, with the reason in the box. They are announced with their own sound wherever they turn up, and the newest of your list is told to the guild (Settings, Enemy Watch). Right-click an enemy in the list to mark their whole guild.")
	kosWhy = Kit.Edit(page, 118, 22, "kos-reason", "why (optional)", 48)
	kosWhy:SetPoint("RIGHT", kosIt, "LEFT", -6, 0)

	local heads = { { "Enemy", 6 }, { "Last seen", 200 }, { "Where you were", 282 }, { "Won / lost", 528 }, { "First blow", 616 } }
	for _, head in ipairs(heads) do
		local text = Kit.Heading(page, head[1])
		text:SetPoint("TOPLEFT", page, "TOPLEFT", head[2] + 2, -40)
	end
	list = Kit.List(page, width, height - 56 - 62, 24, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -56)
	ns.Hub.Grow(list, page, 0, 56, width, height - 56 - 62, true, true)
	list.onSelect = Draw
	list.onMenu = function(item, entries)
		local line = ns.Spy and ns.Spy.GuildMenu(item.entry.name)
		if line then entries[#entries + 1] = line end
	end

	spyLine = Kit.Text(page, 11, "gold")
	spyLine:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 38)
	spyLine:SetWidth(width - 140)
	spyOpen = Kit.Button(page, "Open TrueSpy", 120, 20, "plain")
	spyOpen:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 36)
	spyOpen:SetScript("OnClick", function()
		if not ns.Bridges.OpenTrueSpy() then ns.Print("TrueSpy's window could not be opened from here. Type /tspy.") end
	end)
	Kit.Tip(spyOpen, "Open TrueSpy", "Opens TrueSpy's own window. Dawnwatch only reads what TrueSpy keeps: its kill-on-sight list and your wins and losses.")
	spyOpen:Hide()
	lastDeath = Kit.Text(page, 12, "text")
	lastDeath:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 10)
	lastDeath:SetWidth(width - 230)
	countIt = Kit.Button(page, "Count It", 210, 24, "plain")
	countIt:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 6)
	countIt:SetScript("OnClick", function(self)
		if self.name then ns.Watch.NameKiller(self.name) end
	end)
	Kit.Tip(countIt, "Count this death", "Counts your last death against this enemy on your say-so. Dawnwatch only counts by itself when the game's death recap names the killer.")
end

ns.Hub.AddTab({ key = "watch", title = "Watch", section = "rally", order = 2, build = Build, refresh = Draw })
ns.Listen("WATCH_CHANGED", function() ns.Hub.Refresh("watch") end)
ns.Listen("BRIDGES_CHANGED", function() ns.Hub.Refresh("watch") end)
ns.Listen("KOS_CHANGED", function() ns.Hub.Refresh("watch") end)
-- the scanner points at one of them
ns.Listen("WATCH_SELECT", function(name)
	if list then
		list:Select(name)
		ns.Hub.Refresh("watch")
	end
end)
