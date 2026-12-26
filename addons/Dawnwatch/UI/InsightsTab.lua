-- Dawnwatch: the Insights pages (0.18.0). Activity : when guildmates are on (a week by hour, the busiest times,
-- the weeks' trend, how long since members were last on). Makeup : the guild's classes, levels and roles. Needs :
-- who would like help with what, the helpers, and the guild's own gaps.
local ADDON, ns = ...

local U, Kit, Compat, RaidUI = ns.Util, ns.Kit, ns.Compat, ns.RaidUI
local C = Kit.C

local DAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local DAY_WORDS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }

local function Hour(hour)
	return string.format("%02d:00", hour)
end

------------------------------------------------------------------------------------------------------------
-- Activity

local actPage, heat, facts, recency, trend, trendNote

local function DrawActivity()
	if not actPage then return end
	local grid, filled = ns.Activity.Usual(4)
	heat:SetData(grid, nil, function(row, column, value)
		return DAY_WORDS[row] .. " " .. Hour(column - 1), value and string.format("About %.1f guildmates online then, on average over the last four weeks.", value) or "No count yet: it fills in as guildmates with Dawnwatch are on then."
	end)
	local total, online = ns.Roster.Counts()
	local day, hour, best, busyDay, busyAverage = ns.Activity.Busiest(grid)
	local lines = {
		"Online now: " .. (online or 0) .. " of " .. (total or 0) .. ".",
		day and ("Usually busiest: " .. DAY_WORDS[day] .. " around " .. Hour(hour) .. string.format(" (about %.0f on).", best)) or "Usually busiest: not known yet.",
		busyDay and ("Busiest day: " .. DAY_WORDS[busyDay] .. string.format(" (about %.1f on, over its hours).", busyAverage)) or "",
		"Hours counted: " .. filled .. " of 168. They fill in as guildmates with Dawnwatch are on, and are shared between them: counts only, never names.",
	}
	facts:SetText(table.concat(lines, "\n"))
	local seen = ns.Activity.Recency()
	recency:SetData({
		{ label = "Online now", value = seen.now, colour = { 0.20, 0.55, 0.20 } },
		{ label = "Within a day", value = seen.day },
		{ label = "Within a week", value = seen.week },
		{ label = "Within a month", value = seen.month },
		{ label = "Longer ago", value = seen.longer, colour = { 0.45, 0.40, 0.35 } },
		{ label = "Not known", value = seen.unknown, colour = { 0.55, 0.50, 0.45 }, tip = "The game did not say when they were last on." },
	})
	local weeks = ns.Activity.WeeklyAverages(8)
	local comings = ns.Activity.Comings(weeks)
	local columns = {}
	for index, week in ipairs(weeks) do
		local come = comings[index]
		columns[index] = { label = Compat.DateText("%d %b", week.start) or "", value = week.average or 0, text = week.average and string.format("%.1f", week.average) or "-",
			tip = (week.average and string.format("On average %.1f online over %d counted hours.", week.average, week.hours) or "No counts that week.")
				.. "  Joined: " .. come.joined .. ", left: " .. come.left .. "." }
	end
	trend:SetData(columns)
	local joined, left = 0, 0
	for _, come in ipairs(comings) do joined, left = joined + come.joined, left + come.left end
	trendNote:SetText("Last eight weeks: " .. joined .. " joined, " .. left .. " left (from the guild's news).")
end

local function BuildActivity(frame)
	actPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local head = Kit.Heading(frame, "Guildmates online, by day and hour (your clock)")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heat = Kit.Heat(frame, 7, 24, DAYS, function(column) return tostring(column - 1) end, 3)
	heat:SetSize(width, 160)
	Kit.Stretch(heat, frame, 0, 34, 0, nil)
	facts = Kit.Text(frame, 11, "text")
	facts:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -202)
	facts:SetWidth(width - 300)
	facts:SetHeight(70)
	facts:SetWordWrap(true)
	facts:SetJustifyV("TOP")
	local recentHead = Kit.Heading(frame, "Last on")
	recentHead:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -282)
	recency = Kit.Bars(frame, width - 420, 22, 6, 110)
	recency:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -298)
	local trendHead = Kit.Heading(frame, "Average online, last eight weeks")
	trendHead:SetPoint("TOPLEFT", frame, "TOPRIGHT", -400, -202)
	trend = Kit.Columns(frame, 400, 180, 8)
	trend:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -220)
	trend:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 24)
	trendNote = Kit.Text(frame, 10, "dim")
	trendNote:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 4)
	trendNote:SetWidth(400)
end

ns.Hub.AddTab({ key = "activity", title = "Activity", section = "guild", order = 7, build = BuildActivity, refresh = DrawActivity })
for _, signal in ipairs({ "ACTIVITY_CHANGED", "ROSTER_CHANGED", "NEWS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("activity") end)
end

------------------------------------------------------------------------------------------------------------
-- Makeup

local makePage, who, classes, levels, roles, makeNote

local function Members()
	local pick = who:Get()
	local out = {}
	for _, member in ipairs(ns.Roster.List()) do
		local keep
		if pick == "max" then keep = member.level >= ns.Config.MAX_LEVEL
		elseif pick == "active" then keep = ns.Activity.ActiveWithin(member, 14)
		else keep = true end
		if keep then out[#out + 1] = member end
	end
	return out
end

local function OpenRoster(key, value)
	ns.Fire("OPEN_FILTERED_ROSTER", key, value, who:Get())
end

local function DrawMakeup()
	if not makePage then return end
	local members = Members()
	local count = #members
	local byClass = {}
	for _, member in ipairs(members) do
		if member.class then byClass[member.class] = (byClass[member.class] or 0) + 1 end
	end
	local rows = {}
	for token, name in pairs(U.CLASSES) do
		local value = byClass[token] or 0
		rows[#rows + 1] = { label = name, value = value, colour = token, text = value .. (count > 0 and string.format("  (%d%%)", math.floor(100 * value / count + 0.5)) or ""),
			tip = value .. " of " .. count .. " " .. name .. (value == 1 and "" or "s") .. ". Click to open these characters in Roster.",
			onPick = function() OpenRoster("class", token) end }
	end
	table.sort(rows, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.label < b.label
	end)
	classes:SetData(rows)
	-- levels in bands of ten, and the top level on its own
	local bands = {}
	for band = 1, 7 do bands[band] = 0 end
	for _, member in ipairs(members) do
		local level = member.level or 0
		local band = level >= ns.Config.MAX_LEVEL and 7 or math.min(6, math.floor(level / 10) + 1)
		if level > 0 then bands[band] = bands[band] + 1 end
	end
	local columns = {}
	local words = { "1-9", "10-19", "20-29", "30-39", "40-49", "50-59", tostring(ns.Config.MAX_LEVEL) }
	for band = 1, 7 do columns[band] = { label = words[band], value = bands[band], colour = band == 7 and { 0.70, 0.45, 0.10 } or nil } end
	levels:SetData(columns)
	-- roles : each member's own main role
	local roleCount = { T = 0, H = 0, D = 0, ["?"] = 0 }
	for _, member in ipairs(members) do
		local role = ns.Roster.RoleOf(member.name) or "?"
		roleCount[role] = (roleCount[role] or 0) + 1
	end
	local function RoleBar(label, token, colour)
		return { label = label, value = roleCount[token], colour = colour,
			tip = "Click to open these characters in Roster.", onPick = function() OpenRoster("role", token) end }
	end
	roles:SetData({
		RoleBar("Tanks", "T", { 0.44, 0.66, 0.86 }),
		RoleBar("Healers", "H", { 0.42, 0.66, 0.31 }),
		RoleBar("Damage", "D", { 0.80, 0.25, 0.15 }),
		RoleBar("Role not known", "?", { 0.55, 0.50, 0.45 }),
	})
	makeNote:SetText(count .. " member" .. (count == 1 and "" or "s") .. " counted.  Roles: each member's main role, where they shared it.")
end

local function BuildMakeup(frame)
	makePage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local label = Kit.Text(frame, 12, "text")
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -4)
	label:SetText("Who")
	who = Kit.Choice(frame, 220, { { "all", "Everyone" }, { "max", "Level " .. ns.Config.MAX_LEVEL }, { "active", "On in the last two weeks" } }, function() DrawMakeup() end)
	who:SetPoint("TOPLEFT", frame, "TOPLEFT", 44, 0)
	makeNote = Kit.Text(frame, 11, "dim")
	makeNote:SetPoint("LEFT", who, "RIGHT", 12, 0)
	makeNote:SetWidth(width - 290)
	local classHead = Kit.Heading(frame, "Classes")
	classHead:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -32)
	classes = Kit.Bars(frame, 400, 24, 9, 90)
	classes:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -50)
	local levelHead = Kit.Heading(frame, "Levels")
	levelHead:SetPoint("TOPLEFT", frame, "TOPLEFT", 420, -32)
	levels = Kit.Columns(frame, width - 420, 190, 7)
	levels:SetPoint("TOPLEFT", frame, "TOPLEFT", 420, -50)
	levels:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -50)
	local roleHead = Kit.Heading(frame, "Roles")
	roleHead:SetPoint("TOPLEFT", frame, "TOPLEFT", 420, -256)
	roles = Kit.Bars(frame, width - 420, 24, 4, 110)
	roles:SetPoint("TOPLEFT", frame, "TOPLEFT", 420, -274)
	roles:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -274)
	-- a bigger window : the class bars widen too
	classes:SetPoint("TOPRIGHT", frame, "TOPLEFT", 400, -50)
end

ns.Hub.AddTab({ key = "makeup", title = "Classes & Roles", was = "Makeup", section = "guild", order = 8, build = BuildMakeup, refresh = DrawMakeup })
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("makeup") end)

------------------------------------------------------------------------------------------------------------
-- Needs

local needPage, tiles, needList, gaps, wantChecks, helperCheck, playChecks, filter, needNote

local function Pair(member, wants)
	-- an online helper (not the member) : a whisper to them, drafted
	for _, mate in ipairs(ns.Roster.List()) do
		local goals = ns.Activity.Goals(mate.name)
		if mate.online and mate.name ~= member and mate.name ~= ns.Me() and goals and goals.helper then
			local text = "Could you help " .. member .. " with " .. U.Fold(ns.Activity.WantsText(wants)) .. "? They usually play " .. ns.Activity.PlaysText((ns.Activity.Goals(member) or {}).plays) .. "."
			ns.Roster.Whisper(mate.name, text)
			return true
		end
	end
	return false
end

local function DrawNeeds()
	if not needPage then return end
	local now = ns.Now()
	local joinedAt = {}
	for _, news in ipairs(ns.News.List("people")) do
		if news.kind == "join" and not joinedAt[news.who] then joinedAt[news.who] = news.at end
	end
	local counts = { helpers = 0, fresh = 0 }
	for _, key in ipairs(ns.Activity.WANT_ORDER) do counts[key] = 0 end
	local rows = {}
	local pick = filter or "all"
	for _, member in ipairs(ns.Roster.List()) do
		local goals = ns.Activity.Goals(member.name)
		local fresh = joinedAt[member.name] and now - joinedAt[member.name] < 30 * 86400 and not goals
		if goals then
			for _, key in ipairs(ns.Activity.WANT_ORDER) do
				if goals.wants:find(key, 1, true) then counts[key] = counts[key] + 1 end
			end
			if goals.helper and member.online and member.name ~= ns.Me() then counts.helpers = counts.helpers + 1 end
		end
		if fresh then counts.fresh = counts.fresh + 1 end
		local keep = (pick == "all" and goals ~= nil) or (pick == "helpers" and goals and goals.helper) or (pick == "fresh" and fresh)
			or (#pick == 1 and goals and goals.wants:find(pick, 1, true))
		if keep then rows[#rows + 1] = { key = member.name, member = member, goals = goals, fresh = fresh, joined = joinedAt[member.name] } end
	end
	table.sort(rows, function(a, b)
		if a.member.online ~= b.member.online then return a.member.online end
		return a.member.name < b.member.name
	end)
	for _, tile in ipairs(tiles) do
		tile.count:SetText(tostring(counts[tile.key] or 0))
		tile.button:SetStyle(pick == tile.key and "crimson" or "plain")
	end
	needList:SetItems(rows, pick == "all" and "Nobody has said what they would like help with yet. Tick yours on the right." or "Nobody here.")
	-- the guild's own gaps
	local lines = {}
	local none = {}
	for _, def in ipairs(ns.Achievements.List()) do
		if def.line and #ns.Achievements.Earners(def.key) == 0 then none[#none + 1] = def.title end
	end
	if #none > 0 then lines[#lines + 1] = "No master yet: " .. table.concat(none, ", ", 1, math.min(#none, 6)) .. (#none > 6 and (" and " .. (#none - 6) .. " more") or "") .. "." end
	if ns.Bridges.HasAttune and ns.Bridges.HasAttune() then
		for _, def in ipairs(ns.Attunements.List()) do
			local coverage = ns.Attunements.Coverage(def.id)
			if coverage.known > 0 then lines[#lines + 1] = (def.short or def.name) .. ": " .. #coverage.done .. " attuned, " .. #coverage.going .. " on the way." end
			if #lines > 7 then break end
		end
	end
	gaps:SetText(#lines > 0 and table.concat(lines, "\n") or "No gaps found: teams have the roles they want, every profession has a master.")
	-- the player's own goals
	local own = ns.Activity.MyGoals()
	for key, check in pairs(wantChecks) do check:Set(own.wants:find(key, 1, true) ~= nil) end
	helperCheck:Set(own.helper)
	for bit, check in pairs(playChecks) do check:Set(own.plays % (bit * 2) >= bit) end
end

local function BuildNeeds(frame)
	needPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local left = width - 250
	tiles = {}
	local list = { { "L", "Levelling" }, { "G", "Gear" }, { "A", "Attunements" }, { "P", "Professions" }, { "R", "Raid basics" }, { "helpers", "Helpers on" }, { "fresh", "New members" } }
	local each = math.floor((left - 6 * 4) / #list)
	for index, pair in ipairs(list) do
		local button = Kit.Button(frame, pair[2], each, 38, "plain")
		button:SetPoint("TOPLEFT", frame, "TOPLEFT", (index - 1) * (each + 4), 0)
		button.dwLabel:ClearAllPoints()
		button.dwLabel:SetPoint("BOTTOM", button, "BOTTOM", 0, 5)
		button.dwLabel:SetWidth(each - 4)
		Kit.Font(button.dwLabel, Kit.FONT, 10)
		local count = Kit.Text(button, 14, "goldHi", "CENTER")
		count:SetPoint("TOP", button, "TOP", 0, -4)
		button:SetScript("OnClick", function()
			filter = filter ~= pair[1] and pair[1] or nil
			DrawNeeds()
		end)
		Kit.Tip(button, pair[2], pair[1] == "helpers" and "Guildmates who like to help and are online now." or (pair[1] == "fresh" and "Joined in the last thirty days and have not said what they would like help with." or ("Guildmates who would like help with " .. U.Fold(pair[2]) .. ". Click to list them.")))
		tiles[#tiles + 1] = { key = pair[1], button = button, count = count }
	end
	needList = Kit.List(frame, left - 8, height - 46 - 130, 34, function(row)
		row.name = Kit.Text(row, 12, "text")
		row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
		row.name:SetWidth(170)
		row.wants = Kit.Text(row, 11, "text")
		row.wants:SetPoint("TOPLEFT", row, "TOPLEFT", 180, -3)
		row.wants:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -3)
		row.sub = Kit.Text(row, 10, "dim")
		row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -18)
		row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -18)
	end, function(row, item)
		local member, goals = item.member, item.goals
		row.name:SetText(RaidUI.Name(member.name, member.class) .. (member.online and "" or " |cff888888(off)|r"))
		row.wants:SetText(goals and ((goals.wants ~= "" and ns.Activity.WantsText(goals.wants) or "") .. (goals.helper and ((goals.wants ~= "" and ";  " or "") .. "|cff1e7a1eHelper|r") or "")) or "|cff888888nothing said|r")
		row.sub:SetText("usually plays " .. ns.Activity.PlaysText(goals and goals.plays) .. (item.joined and ("   joined " .. U.Since(ns.Now() - item.joined)) or ""))
	end)
	ns.Hub.Grow(needList, frame, 0, 46, left - 8, height - 46 - 130, true, true)
	needList.menuTitle = function(item) return item.member.name end
	needList.onMenu = function(item, entries)
		local name = item.member.name
		if name == ns.Me() then return end
		entries[#entries + 1] = { text = "Whisper", disabled = not item.member.online, func = function() ns.Roster.Whisper(name, "") end }
		if item.goals and item.goals.wants ~= "" then
			entries[#entries + 1] = { text = "Ask a Helper for Them", func = function()
				if not Pair(name, item.goals.wants) then ns.Print("No helper is online right now. Helpers tick \"I like to help\" on this page.") end
			end }
		end
	end
	local gapHead = Kit.Heading(frame, "The guild's gaps")
	gapHead:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 110)
	gaps = Kit.Text(frame, 11, "text")
	gaps:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 6)
	gaps:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", left - 10, 6)
	gaps:SetHeight(100)
	gaps:SetWordWrap(true)
	gaps:SetJustifyV("TOP")

	-- the player's own goals
	local box = Kit.Panel(frame, C.panel)
	box:SetSize(242, height - 46)
	box:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -46)
	box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	local mine = Kit.Heading(box, "My goals")
	mine:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -8)
	local y = -26
	local sub = Kit.Text(box, 11, "dim")
	sub:SetPoint("TOPLEFT", box, "TOPLEFT", 10, y)
	sub:SetText("I'd like help with:")
	y = y - 18
	wantChecks = {}
	for _, key in ipairs(ns.Activity.WANT_ORDER) do
		local letter = key
		local check = Kit.Check(box, ns.Activity.WANTS[key], function(value)
			local own = ns.Activity.MyGoals().wants
			ns.Activity.SetGoals({ wants = value and (own .. letter) or own:gsub(letter, "") })
		end)
		check:SetPoint("TOPLEFT", box, "TOPLEFT", 10, y)
		wantChecks[key] = check
		y = y - 22
	end
	helperCheck = Kit.Check(box, "I like to help others", function(value) ns.Activity.SetGoals({ helper = value }) end)
	helperCheck:SetPoint("TOPLEFT", box, "TOPLEFT", 10, y - 4)
	Kit.Tip(helperCheck, "Helper", "Guildmates who want help see you as a helper, and officers may ask you to help someone.")
	y = y - 34
	local when = Kit.Text(box, 11, "dim")
	when:SetPoint("TOPLEFT", box, "TOPLEFT", 10, y)
	when:SetText("I usually play:")
	y = y - 18
	playChecks = {}
	for index, pair in ipairs(ns.Activity.PLAYS) do
		local bit = pair[1]
		local check = Kit.Check(box, pair[2], function(value)
			local plays = ns.Activity.MyGoals().plays
			local has = plays % (bit * 2) >= bit
			if value and not has then plays = plays + bit elseif not value and has then plays = plays - bit end
			ns.Activity.SetGoals({ plays = plays })
		end)
		check:SetPoint("TOPLEFT", box, "TOPLEFT", index % 2 == 1 and 10 or 120, y)
		playChecks[bit] = check
		if index % 2 == 0 then y = y - 22 end
	end
	needNote = Kit.Text(box, 10, "dim")
	needNote:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 10, 8)
	needNote:SetWidth(222)
	needNote:SetHeight(28)
	needNote:SetWordWrap(true)
	needNote:SetText("Only what you tick here is told to the guild, with your hello.")
end

ns.Hub.AddTab({ key = "needs", title = "Help Wanted", was = "Needs", section = "raids", order = 3, build = BuildNeeds, refresh = DrawNeeds })
for _, signal in ipairs({ "GOALS_CHANGED", "ROSTER_CHANGED", "ACHIEVEMENTS_CHANGED", "NEWS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("needs") end)
end
