-- Dawnwatch: the officers' side of the guild's paths (0.32.0), Officers section.
--   * Promotions : members' requests first, then those who meet a step, then everyone else on a path ; for the one
--     picked, their path with what is met, the officers' word (helpful, raid ready, Dawnwatch confirmed, an earlier
--     start), Promote (the game's /gpromote, in the window with the game's button : UI\GameButton.lua) and Say No.
--   * Paths Setup : what each rank means and which rank leads to which, typed as lines (Features\Paths.lua) ; and
--     (0.34.0) the import of what KinFolk recorded : join dates, the officers' hellos, rank changes, its path steps.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local DAY = 86400

------------------------------------------------------------------------------------------------------------
-- Promotions

local page, list, search, right, title, meta, asked, kinLine, word, status
local judge = {}               -- the officers' word buttons, by name
local promote, promoteIcon, deny, denyIcon, whisper
local heads, marks = {}, {}
local MOST_HEADS, MOST_MARKS = 2, 8

local KIND = { asked = { "asked", "gold" }, ready = { "ready", "good" }, path = { "", "dim" } }
local SINCE_HOW = { officer = " (an officer's word)", seen = " (first seen at this rank)", kinfolk = " (KinFolk's record)",
	["kinfolk-by"] = " (KinFolk's record)", news = " (guild news)" }

local function Picked()
	local chosen = list and list:Selected()
	return chosen and ns.Roster.Get(chosen.key) and chosen.key or nil
end

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.name:SetWidth(180)
	row.state = Kit.Text(row, 10, "gold", "RIGHT")
	row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.state:SetWidth(120)
	row.rank = Kit.Text(row, 10, "dim")
	row.rank:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.rank:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.rank:SetWordWrap(false)
	row.mark = row:CreateTexture(nil, "OVERLAY")
	row.mark:SetSize(14, 14)
	row.mark:SetPoint("RIGHT", row.state, "LEFT", -4, 0)
end

local function Fill(row, item)
	local member = ns.Roster.Get(item.name)
	row.name:SetText(item.name)
	Kit.Colour(row.name, member and member.online and "text" or "dim")
	if item.kind == "asked" then
		row.state:SetText("asked " .. U.Ago(ns.Now() - item.record.created) .. " ago")
	elseif item.kind == "ready" then
		row.state:SetText("meets a step")
	else
		row.state:SetText("")
	end
	Kit.Colour(row.state, KIND[item.kind][2])
	row.mark:SetShown(item.ready ~= nil)
	if item.ready then Kit.Mark(row.mark, "yes") end
	row.rank:SetText((member and member.rank or "") .. (item.ready and ("  >  " .. item.ready) or ""))
end

local function Draw()
	if not list then return end
	local items, typed = {}, U.Trim(search:GetText())
	for _, item in ipairs(ns.Paths.Inbox(true)) do
		if typed == "" or U.Contains(item.name, typed) then
			item.key = item.name
			items[#items + 1] = item
		end
	end
	list:SetItems(items, typed ~= "" and "Nobody of that name is on a path."
		or "Nobody is on a path: the guild's ranks do not match the paths yet (Paths Setup).")
	if not Picked() and items[1] then list:Select(items[1].key) end

	for _, head in ipairs(heads) do head:Hide() end
	for _, mark in ipairs(marks) do mark:Hide() end
	local name = Picked()
	local shown = name ~= nil
	for _, widget in pairs(judge) do widget:SetShown(shown) end
	for _, widget in ipairs({ meta, asked, word, promote, promoteIcon, deny, denyIcon, whisper }) do widget:SetShown(shown) end
	kinLine:Hide()
	if not name then
		title:SetText("Pick a member")
		status:SetText("Requests come first, then members who meet everything a step asks, then everyone else on a path.")
		return
	end
	local member = ns.Roster.Get(name)
	local progress = ns.Paths.Progress(name)
	title:SetText(name)
	local since, how = ns.Paths.Since(name)
	meta:SetText(member.rank .. ", level " .. (member.level or "?") .. (U.ClassName(member.class) and (" " .. U.ClassName(member.class)) or "") .. ". "
		.. (since and ((how == "kinfolk-by" and "In the guild by " or "In the guild since ") .. ns.Paths.Day(since) .. (SINCE_HOW[how] or "")) or "Not seen online at this rank yet")
		.. ". " .. (ns.Roster.HasDawnwatch(name) and "Runs Dawnwatch." or "Not heard from Dawnwatch lately.")
		.. ((progress.starterPatrols or 0) > 0 and (" Approved starter patrols: " .. progress.starterPatrols .. ".") or ""))
	local record = ns.Paths.RequestOf(name)
	if record then
		asked:SetText("Asked for a review " .. U.Ago(ns.Now() - record.created) .. " ago, as " .. record.rank
			.. (record.note ~= "" and (": \"" .. record.note .. "\"") or "."))
		Kit.Colour(asked, "gold")
	else
		asked:SetText("Has not asked.")
		Kit.Colour(asked, "dim")
	end

	-- what KinFolk recorded (0.34.0), when it was imported
	local kin = ns.Paths.KinWords(name)
	kinLine:SetText(#kin > 0 and ("From KinFolk: " .. table.concat(kin, "; ") .. ".") or "")
	kinLine:SetShown(#kin > 0)

	local y, used, usedMarks = #kin > 0 and -116 or -86, 0, 0
	local ready
	for _, step in ipairs(progress and progress.steps or {}) do
		if used >= MOST_HEADS then break end
		used = used + 1
		local head = heads[used]
		head:SetText(string.upper("To " .. step.to) .. (step.ready and "   - everything met" or (step.needs == "" and "   - the officers' choice" or "")))
		Kit.Colour(head, step.ready and "good" or "gold")
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
		head:Show()
		y = y - 17
		for _, check in ipairs(step.checks) do
			if usedMarks >= MOST_MARKS then break end
			usedMarks = usedMarks + 1
			local mark = marks[usedMarks]
			Kit.Mark(mark.icon, check.state)
			mark.text:SetText(ns.Paths.CRITERIA[check.letter].name .. ": " .. check.text)
			mark:ClearAllPoints()
			mark:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
			mark:Show()
			y = y - 16
		end
		y = y - 4
		if not ready and (step.ready or step.needs == "") then ready = step end
	end

	local said = ns.Paths.FactsOf(name)
	local function Said(letter, yes)
		local fact = said[letter]
		return fact and fact.value == (yes and 1 or 0)
	end
	judge.helpfulYes:SetOn(not Said("H", true))
	judge.helpfulNo:SetOn(not Said("H", false))
	judge.raidYes:SetOn(not Said("R", true))
	judge.raidNo:SetOn(not Said("R", false))
	judge.confirm:SetOn(not ns.Roster.HasDawnwatch(name) and not Said("I", true))

	local going = ns.Paths.Promoting(name)
	local target = ready and ready.to or (going and going.to)
	if target then
		local can, why, clicks = ns.Paths.CanPromote(name, target)
		promote:SetLabel("Promote to " .. target)
		promote:SetOn(can and true or false)
		promote.dwWhy = can and ((clicks or 1) > 1 and (target .. " is " .. clicks .. " ranks up: it takes " .. clicks .. " clicks, one at a time.") or nil) or why
	else
		promote:SetLabel("Promote")
		promote:SetOn(false)
		promote.dwWhy = "Nothing on their path is met yet."
	end
	deny:SetOn(record ~= nil)
	word:SetShown(record ~= nil)
	whisper:SetOn(member.online and true or false)
	local words = going and ({ waiting = "Promote clicked: waiting for the roster to show it.", unconfirmed = "The roster has not shown the promotion in 20 seconds; Dawnwatch keeps watching two minutes. Look in the game's guild window.",
		moved = "One rank done: click Promote again for the next.", promoted = name .. " is " .. member.rank .. " now." })[going.state]
	status:SetText(words or promote.dwWhy or "")
end

local function Judge(letter, value)
	local name = Picked()
	if not name then return end
	local ok, why = ns.Paths.Judge(name, letter, value)
	if not ok then ns.Print(why) end
	Draw()
end

local function OpenPromote()
	local name = Picked()
	if not name then return end
	local progress = ns.Paths.Progress(name)
	local going = ns.Paths.Promoting(name)
	local target = going and going.to
	for _, step in ipairs(progress and progress.steps or {}) do
		if not target and (step.ready or step.needs == "") then target = step.to end
	end
	if not target then return ns.Print(name .. " meets no step yet.") end
	ns.GameButton.Open({
		title = "Promote " .. name,
		draw = function()
			local member = ns.Roster.Get(name)
			if not member then return { text = name .. " is not in the guild's roster.", label = "Promote One Rank" } end
			local can, why, clicks = ns.Paths.CanPromote(name, target)
			local now = ns.Paths.Promoting(name)
			local view = { label = "Promote One Rank", typed = ns.Paths.PromoteMacro(name) }
			view.text = name .. " is " .. member.rank .. "; their path leads to " .. target .. ".\n\nThe button is the game's own: your click runs "
				.. ns.Paths.PromoteMacro(name) .. ", as if you typed it, and the game moves them up one rank"
				.. ((clicks or 0) > 1 and (". " .. target .. " is " .. clicks .. " ranks up: click once, wait for the roster, click again.") or ".")
				.. " Promoted shows only when the roster does."
			if now and now.state == "promoted" then
				view.status, view.colour, view.typed = name .. " is " .. member.rank .. " now, as the roster shows.", "good", nil
			elseif now and now.state == "waiting" then
				view.status = "Asked the game. Waiting for the roster to show it..."
			elseif now and now.state == "unconfirmed" then
				view.status, view.colour = "The roster has not shown it in 20 seconds. Dawnwatch watches two more minutes and does not ask the game again: look in the game's guild window before clicking.", "bad"
			elseif not can then
				view.status, view.colour = why, "bad"
			else
				view.macro = ns.Paths.PromoteMacro(name)
				if now and now.state == "moved" then view.status, view.colour = "One rank done: " .. member.rank .. ". Click again for the next.", "good" end
			end
			return view
		end,
		clicked = function() ns.Paths.Clicked(name, target) end,
	})
end

local function BuildPromotions(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	search = Kit.Edit(page, 330, 22, "promotions-search", "find a member", 40)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	search.dwOnChange = Draw
	list = Kit.List(page, 330, height - 28, 38, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -28)
	list.onSelect = Draw

	right = Kit.Panel(page, C.panel)
	right:SetSize(width - 338, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 338, 0)
	ns.Hub.Grow(list, page, 0, 28, 330, height - 28, false, true)
	ns.Hub.Grow(right, page, 338, 0, width - 338, height, true, true)
	local inner = width - 338 - 20
	local function Line(size, colour, y, tall)
		local text = Kit.Text(right, size, colour)
		text:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
		text:SetWidth(inner)
		if tall then
			text:SetHeight(tall)
			text:SetWordWrap(true)
			text:SetJustifyV("TOP")
		end
		return text
	end
	title = Line(16, "goldHi", -10)
	meta = Line(11, "dim", -32, 28)
	asked = Line(11, "gold", -62, 22)
	kinLine = Line(11, "dim", -84, 26)
	for index = 1, MOST_HEADS do
		heads[index] = Kit.Text(right, 11, "gold")
		heads[index]:SetWidth(inner)
	end
	for index = 1, MOST_MARKS do
		local mark = CreateFrame("Frame", nil, right)
		mark:SetSize(inner, 15)
		mark.icon = mark:CreateTexture(nil, "ARTWORK")
		mark.icon:SetSize(13, 13)
		mark.icon:SetPoint("LEFT", mark, "LEFT", 4, 0)
		mark.text = Kit.Text(mark, 11, "text")
		mark.text:SetPoint("LEFT", mark, "LEFT", 22, 0)
		mark.text:SetWidth(inner - 24)
		mark.text:SetWordWrap(false)
		mark:Hide()
		marks[index] = mark
	end
	whisper = Kit.Button(right, "Whisper", 80, 22, "plain")
	whisper:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -8)
	whisper:SetScript("OnClick", function()
		local name = Picked()
		if name then ns.Roster.Whisper(name, "About your promotion: ") end
	end)

	-- the officers' word, from the bottom up
	local head = Kit.Heading(right, "Your word")
	head:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 168)
	local function Pair(label, y, letter, yesKey, noKey, tipYes, tipNo)
		local text = Kit.Text(right, 12, "text")
		text:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, y + 5)
		text:SetText(label)
		judge[yesKey .. "Label"] = text
		local yes = Kit.Button(right, "Yes", 60, 22, "plain")
		yes:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 120, y)
		yes:SetScript("OnClick", function() Judge(letter, 1) end)
		Kit.Tip(yes, label .. ": yes", tipYes)
		local no = Kit.Button(right, "Not Yet", 70, 22, "plain")
		no:SetPoint("LEFT", yes, "RIGHT", 4, 0)
		no:SetScript("OnClick", function() Judge(letter, 0) end)
		Kit.Tip(no, label .. ": not yet", tipNo)
		judge[yesKey], judge[noKey] = yes, no
	end
	Pair("Helpful", 140, "H", "helpfulYes", "helpfulNo", "Your word, shared with the officers' other words: they have helped the guild.", "Your word: not yet. They see it on their path.")
	Pair("Raid ready", 114, "R", "raidYes", "raidNo", "Your word after a readiness review: gear, attunements, knowing the fights.", "Your word: not yet.")
	judge.confirm = Kit.Button(right, "Dawnwatch: Confirm", 140, 22, "plain")
	judge.confirm:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 88)
	judge.confirm:SetScript("OnClick", function() Judge("I", 1) end)
	Kit.Tip(judge.confirm, "Confirm Dawnwatch", "For a member Dawnwatch has not heard from in two weeks: you have seen them run it.")
	judge.days = Kit.Edit(right, 44, 22, "promotions-days", "days", 4)
	judge.days:SetPoint("LEFT", judge.confirm, "RIGHT", 16, 0)
	judge.since = Kit.Button(right, "Days In the Guild", 130, 22, "plain")
	judge.since:SetPoint("LEFT", judge.days, "RIGHT", 4, 0)
	judge.since:SetScript("OnClick", function()
		local days = tonumber(U.Trim(judge.days:GetText()))
		if not days or days < 1 or days > 3650 then return ns.Print("Type how many days ago they joined, then click.") end
		judge.days:SetText("")
		Judge("F", ns.Now() - math.floor(days) * DAY)
	end)
	Kit.Tip(judge.since, "An earlier start", "They were in the guild before this computer saw them: type how many days ago they joined. It counts for Two weeks in the guild, and for their guild anniversaries, where it is earlier than KinFolk's record or the guild news.")

	promoteIcon = Kit.Icon(right, 26)
	promoteIcon:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 52)
	promoteIcon:SetIcon(Kit.GAME_ICON.promote)
	promote = Kit.Button(right, "Promote", 190, 26, "gold")
	promote:SetPoint("LEFT", promoteIcon, "RIGHT", 6, 0)
	promote:SetScript("OnClick", OpenPromote)
	Kit.Tip(promote, "Promote", function() return (promote.dwWhy and (promote.dwWhy .. " ") or "") .. "Opens a window with the game's own button: your click runs /gpromote, one rank a click. Dawnwatch says promoted only when the roster shows it." end)
	denyIcon = Kit.Icon(right, 26)
	denyIcon:SetPoint("LEFT", promote, "RIGHT", 12, 0)
	denyIcon:SetIcon(Kit.GAME_ICON.deny)
	deny = Kit.Button(right, "Say No", 80, 26, "plain")
	deny:SetPoint("LEFT", denyIcon, "RIGHT", 6, 0)
	deny:SetScript("OnClick", function()
		local name = Picked()
		local record = name and ns.Paths.RequestOf(name)
		if not record then return ns.Print("They have no open request.") end
		local ok, why = ns.Paths.Deny(record.id, word:GetText())
		if not ok then return ns.Print(why) end
		word:SetText("")
	end)
	Kit.Tip(deny, "Say no", "Answers their request: not this time, with your word. It changes no rank; they may ask again later.")
	word = Kit.Edit(right, inner, 22, "promotions-word", "a word with your no (optional)", 60)
	word:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 26)
	status = Kit.Text(right, 11, "dim")
	status:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 6)
	status:SetWidth(inner)
	status:SetWordWrap(false)
end

ns.Hub.AddTab({ key = "promotions", title = "Promotions", section = "officers", order = 3, build = BuildPromotions, refresh = Draw,
	about = "Members' requests for a review, who meets a step on the guild's paths, your word on them, Promote and Say No.",
	visible = function() return ns.Officers.Am() end,
	badge = function()
		local waiting = ns.Paths.Waiting()
		return waiting > 0 and waiting or nil
	end })

------------------------------------------------------------------------------------------------------------
-- Paths Setup

local setup, meanings, steps, setupStatus, setupWho, kinStatus, kinButton

local function DrawSetup()
	if not meanings then return end
	local fields, by, at = ns.Paths.Rules()
	setupWho:SetText(by and ("The guild's paths, set by " .. by .. " on " .. ns.Paths.Day(at) .. ".")
		or "Crimson Dawn's standard paths, as nobody has changed them. Ranks the game's guild does not have are left out.")
	local unknown = ns.Paths.Unknown(fields)
	if #unknown > 0 then
		setupStatus:SetText("Not a rank in this guild (left out): " .. table.concat(unknown, ", ") .. ".")
		Kit.Colour(setupStatus, "bad")
	elseif setupStatus.dwSaid then
		setupStatus:SetText(setupStatus.dwSaid)
		Kit.Colour(setupStatus, "good")
	else
		setupStatus:SetText("")
	end
	local kin = ns.Paths.KinImport()
	local here = ns.Bridges.HasKinFolk()
	if kinStatus.dwSaid then
		kinStatus:SetText(kinStatus.dwSaid)
		Kit.Colour(kinStatus, kinStatus.dwColour or "good")
	elseif kin then
		kinStatus:SetText("From KinFolk: " .. kin.members .. " members (join dates, welcomes, rank changes, path steps), imported by " .. tostring(kin.by)
			.. " on " .. ns.Paths.Day(kin.at) .. (kin.parts < kin.of and (", " .. kin.parts .. " of " .. kin.of .. " parts here so far") or "") .. ".")
		Kit.Colour(kinStatus, "dim")
	else
		kinStatus:SetText(here and "KinFolk is installed: import its join dates, welcomes, rank changes and path steps for the whole guild."
			or "Nothing imported from KinFolk. To import, enable KinFolk in the game's addon list and log in.")
		Kit.Colour(kinStatus, here and "gold" or "dim")
	end
	kinButton:SetOn(here and true or false)
end

local function Load()
	local a, b = ns.Paths.RulesText((ns.Paths.Rules()))
	meanings:SetText(a)
	steps:SetText(b)
end

local function BuildSetup(frame)
	setup = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local half = math.floor((width - 8) / 2)
	setupWho = Kit.Text(setup, 12, "text")
	setupWho:SetPoint("TOPLEFT", setup, "TOPLEFT", 2, -2)
	setupWho:SetWidth(width - 4)
	local a = Kit.Heading(setup, "What each rank means")
	a:SetPoint("TOPLEFT", setup, "TOPLEFT", 2, -24)
	local b = Kit.Heading(setup, "Which rank leads to which")
	b:SetPoint("TOPLEFT", setup, "TOPLEFT", half + 10, -24)
	local boxHeight = height - 182
	meanings = Kit.Paste(setup, half, boxHeight, "paths-meanings", "One line a rank:  Rank: what it means")
	meanings:SetPoint("TOPLEFT", setup, "TOPLEFT", 0, -42)
	steps = Kit.Paste(setup, half, boxHeight, "paths-steps", "One line a step:  From > To: letters")
	steps:SetPoint("TOPLEFT", setup, "TOPLEFT", half + 8, -42)
	local legend = Kit.Text(setup, 11, "dim")
	legend:SetPoint("TOPLEFT", setup, "TOPLEFT", 2, -(42 + boxHeight + 6))
	legend:SetWidth(width - 4)
	legend:SetHeight(30)
	legend:SetWordWrap(true)
	legend:SetJustifyV("TOP")
	legend:SetText("Letters: F two weeks in the guild, I runs Dawnwatch, H helpful (an officer's word), R raid ready (an officer's word), L level "
		.. ns.Config.MAX_LEVEL .. ", P PvP as their main interest. No letters: the officers' choice alone. Ranks are matched by name, capitals aside; promoting is always the game's.")
	local save = Kit.Button(setup, "Save Paths", 120, 26, "gold")
	save:SetPoint("TOPLEFT", setup, "TOPLEFT", 0, -(42 + boxHeight + 40))
	save:SetScript("OnClick", function()
		local fields, why = ns.Paths.ParseRules(meanings:GetText(), steps:GetText())
		if not fields then
			setupStatus.dwSaid = nil
			setupStatus:SetText(why)
			Kit.Colour(setupStatus, "bad")
			return
		end
		local ok, failed = ns.Paths.SaveRules(fields)
		if not ok then return ns.Print(failed) end
		setupStatus.dwSaid = "Saved and sent to the guild."
		DrawSetup()
	end)
	Kit.Tip(save, "Save the paths", "Sends them to the guild: every member's Paths & Promotions page follows. Only officers can.")
	local reload = Kit.Button(setup, "Undo Typing", 110, 26, "plain")
	reload:SetPoint("LEFT", save, "RIGHT", 6, 0)
	reload:SetScript("OnClick", Load)
	Kit.Tip(reload, "Undo typing", "Puts back the paths as they stand.")
	local reset = Kit.Button(setup, "Back to Standard", 140, 26, "plain")
	reset:SetPoint("LEFT", reload, "RIGHT", 6, 0)
	reset:SetScript("OnClick", function()
		local ok, why = ns.Paths.SaveRules(nil)
		if not ok then return ns.Print(why) end
		setupStatus.dwSaid = "Back to Crimson Dawn's standard paths, for the whole guild."
		Load()
		DrawSetup()
	end)
	Kit.Tip(reset, "Back to standard", "Removes the guild's own paths: Crimson Dawn's standard ones stand again, for everyone.")
	setupStatus = Kit.Text(setup, 11, "text")
	setupStatus:SetPoint("LEFT", reset, "RIGHT", 10, 0)
	setupStatus:SetPoint("RIGHT", setup, "RIGHT", -2, 0)
	setupStatus:SetWordWrap(false)

	-- 0.34.0 : what KinFolk recorded, imported once for the whole guild
	kinButton = Kit.Button(setup, "Import from KinFolk", 160, 26, "plain")
	kinButton:SetPoint("TOPLEFT", setup, "TOPLEFT", 0, -(42 + boxHeight + 72))
	kinButton:SetScript("OnClick", function()
		local summary, why = ns.Paths.ImportKinFolk()
		if not summary then
			kinStatus.dwSaid, kinStatus.dwColour = why, "bad"
		else
			kinStatus.dwSaid, kinStatus.dwColour = "Imported " .. summary.members .. " members: " .. summary.joined .. " join dates, " .. summary.welcomed .. " welcomes, "
				.. summary.ticks .. " path steps; sent to the guild in " .. summary.sheets .. (summary.sheets == 1 and " part." or " parts."), "good"
			ns.Print(kinStatus.dwSaid)
		end
		DrawSetup()
	end)
	Kit.Tip(kinButton, "Import from KinFolk", "Reads what your KinFolk recorded of everyone in the roster now: the day each joined, the officers' hellos (KinFolk's follow-ups), "
		.. "the last change to their rank, and KinFolk's path steps (trial passed, first raid, gifts to the bank ...). It goes to the whole guild, so it stays after KinFolk is removed. "
		.. "Two weeks in the guild then counts from the real join, Promotions shows the rest, and guild anniversaries come up on News. Importing again replaces it. Officers only.")
	kinStatus = Kit.Text(setup, 11, "dim")
	kinStatus:SetPoint("LEFT", kinButton, "RIGHT", 10, 0)
	kinStatus:SetPoint("RIGHT", setup, "RIGHT", -2, 0)
	kinStatus:SetHeight(28)
	kinStatus:SetWordWrap(true)
	Load()
end

ns.Hub.AddTab({ key = "pathrules", title = "Paths Setup", section = "officers", order = 4, build = BuildSetup, refresh = DrawSetup,
	about = "What each guild rank means and what it takes to reach the next, for the Paths & Promotions page; the import of KinFolk's join dates and records (officers).",
	visible = function() return ns.Officers.Am() end })

ns.Listen("PATHS_CHANGED", function(what)
	ns.Hub.Refresh("promotions")
	if what == "rules" and meanings and not meanings.dwBox:HasFocus() and not steps.dwBox:HasFocus() then Load() end
	ns.Hub.Refresh("pathrules")
end)
for _, signal in ipairs({ "ROSTER_CHANGED", "OFFICERS_CHANGED", "PROFILE_HEARD" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("promotions") end)
end
