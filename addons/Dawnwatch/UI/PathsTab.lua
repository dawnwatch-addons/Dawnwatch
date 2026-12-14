-- Dawnwatch: the Paths & Promotions page (0.32.0), Members section. The guild's ranks from the lowest up, what each
-- means and how many hold it ; the player's own path : the next rank, what it asks and what is met ; and a request to
-- the officers for a review (Features\Paths.lua). It changes no rank : officers promote in the game.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local page, list, right, title, rank, meaning, none, state, note, ask, withdraw, askIcon, hint
local heads, marks = {}, {}  -- the pool of a step's headings and of the checks under them

local MOST_HEADS, MOST_MARKS = 3, 12

local STATE = { open = { "with the officers", "gold" }, promoted = { "promoted", "good" }, denied = { "not this time", "bad" },
	withdrawn = { "withdrawn", "off" }, expired = { "lapsed after two weeks", "off" } }

-- The ranks, lowest first, with how many hold each.
local function Items()
	local ranks = ns.Paths.Ranks()
	local counts = {}
	for _, member in ipairs(ns.Roster.List()) do
		local position = ns.Paths.PositionOf(member.rank, ranks) or member.rankIndex
		if position then counts[position] = (counts[position] or 0) + 1 end
	end
	local me = ns.Roster.Get(ns.Me())
	local mine = me and (ns.Paths.PositionOf(me.rank, ranks) or me.rankIndex)
	local items = {}
	for position = (ranks.n or 0) - 1, 0, -1 do
		if ranks[position] then
			items[#items + 1] = { key = position, name = ranks[position], count = counts[position] or 0, mine = position == mine,
				meaning = ns.Paths.Meaning(ranks[position]) or "", steps = ns.Paths.StepsFrom(ranks[position], ranks) }
		end
	end
	return items
end

local function Asks(needs)
	local words = {}
	for index = 1, #needs do words[#words + 1] = ns.Paths.CRITERIA[needs:sub(index, index)].short end
	return #words > 0 and table.concat(words, ", ") or "an officer's choice"
end

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.name:SetWidth(200)
	row.count = Kit.Text(row, 10, "dim", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.count:SetWidth(110)
	row.meaning = Kit.Text(row, 10, "dim")
	row.meaning:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.meaning:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.meaning:SetWordWrap(false)
	Kit.Tip(row, "Rank", function(self)
		local item = self.item
		if not item then return "" end
		local lines = { { item.name, "goldHi" } }
		if item.meaning ~= "" then lines[#lines + 1] = item.meaning end
		for _, step in ipairs(item.steps) do lines[#lines + 1] = { "Leads to " .. step.to .. ": " .. Asks(step.needs) .. ".", "gold" } end
		if #item.steps == 0 then lines[#lines + 1] = { "No step after it on the guild's paths.", "dim" } end
		return lines
	end)
end

local function Fill(row, item)
	row.name:SetText(item.name .. (item.mine and "  (you)" or ""))
	Kit.Colour(row.name, item.mine and "goldHi" or "text")
	row.count:SetText(item.count == 1 and "1 member" or (item.count .. " members"))
	row.meaning:SetText(item.meaning ~= "" and item.meaning or (#item.steps > 0 and ("Leads to " .. item.steps[1].to .. ".") or ""))
end

local function Place(widget, y)
	widget:ClearAllPoints()
	widget:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
end

local function Draw()
	if not list then return end
	list:SetItems(Items(), ns.Guild() and "The guild's ranks show once its roster has loaded." or "You are not in a guild.")
	for _, head in ipairs(heads) do head:Hide() end
	for _, mark in ipairs(marks) do mark:Hide() end
	none:Hide()

	local progress = ns.Guild() and ns.Paths.Progress(ns.Me()) or nil
	if not progress then
		title:SetText("Your path")
		rank:SetText(ns.Guild() and "Your place in the roster has not loaded yet." or "You are not in a guild.")
		meaning:SetText("")
	else
		title:SetText("Your path")
		rank:SetText("You are " .. progress.rank .. ".")
		local words = ns.Paths.Meaning(progress.rank) or ""
		if (progress.starterPatrols or 0) > 0 then
			words = words .. "\nApproved starter patrols: " .. progress.starterPatrols
		end
		meaning:SetText(words)
		local y, used, usedMarks = -84, 0, 0
		for _, step in ipairs(progress.steps) do
			if used >= MOST_HEADS then break end
			used = used + 1
			local head = heads[used]
			head:SetText(string.upper("To " .. step.to) .. (step.ready and "   - everything met" or ""))
			Kit.Colour(head, step.ready and "good" or "gold")
			Place(head, y)
			head:Show()
			y = y - 18
			for _, check in ipairs(step.checks) do
				if usedMarks >= MOST_MARKS then break end
				usedMarks = usedMarks + 1
				local mark = marks[usedMarks]
				Kit.Mark(mark.icon, check.state)
				mark.text:SetText(ns.Paths.CRITERIA[check.letter].name .. ": " .. check.text)
				Kit.Colour(mark.text, check.state == "yes" and "text" or (check.state == "no" and "dim" or "gold"))
				Place(mark, y)
				mark:Show()
				y = y - 18
			end
			y = y - 6
		end
		if #progress.steps == 0 then
			none:SetText("Your rank has no step after it on the guild's paths: what comes next is the leaders' choice.")
			Place(none, y)
			none:Show()
		end
	end

	-- the request
	local mine = ns.Paths.MyRequest()
	local key, verdict
	if mine then key, verdict = ns.Paths.StateOf(mine) end
	local can, why = ns.Paths.CanAsk()
	if mine and key == "open" then
		state:SetText("Your request for a review is " .. STATE[key][1] .. ", sent " .. U.Ago(ns.Now() - mine.created) .. " ago."
			.. (mine.note ~= "" and (" You wrote: \"" .. mine.note .. "\"") or ""))
	elseif mine and key ~= "withdrawn" and ns.Now() - mine.created < 30 * 86400 then
		local by = verdict and (" (" .. verdict.who .. (verdict.word ~= "" and (": \"" .. verdict.word .. "\"") or "") .. ")") or ""
		state:SetText("Your last request: " .. STATE[key][1] .. by .. "." .. (can and "" or (" " .. (why or ""))))
	else
		state:SetText(can and "When you think you are ready, tell the officers: they look at your path and answer here."
			or (why or ""))
	end
	Kit.Colour(state, mine and key and STATE[key] and STATE[key][2] or "text")
	local open = mine and key == "open"
	ask:SetShown(not open)
	ask:SetOn(can and true or false)
	askIcon:SetShown(not open)
	note:SetShown(not open and can and true or false)
	withdraw:SetShown(open and true or false)
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 330, height, 40, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = function() end

	right = Kit.Panel(page, C.panel)
	right:SetSize(width - 338, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 338, 0)
	ns.Hub.Grow(list, page, 0, 0, 330, height, false, true)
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
	local icon = Kit.Icon(right, 28)
	icon:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -10)
	icon:SetIcon(Kit.GAME_ICON.paths)
	title = Line(16, "goldHi", -10)
	rank = Line(13, "text", -34)
	meaning = Line(11, "dim", -52, 28)
	for index = 1, MOST_HEADS do
		heads[index] = Kit.Text(right, 11, "gold")
		heads[index]:SetWidth(inner)
	end
	for index = 1, MOST_MARKS do
		local mark = CreateFrame("Frame", nil, right)
		mark:SetSize(inner, 16)
		mark.icon = mark:CreateTexture(nil, "ARTWORK")
		mark.icon:SetSize(14, 14)
		mark.icon:SetPoint("LEFT", mark, "LEFT", 4, 0)
		mark.text = Kit.Text(mark, 11, "text")
		mark.text:SetPoint("LEFT", mark, "LEFT", 24, 0)
		mark.text:SetWidth(inner - 26)
		mark.text:SetWordWrap(false)
		mark:Hide()
		marks[index] = mark
	end
	none = Line(12, "dim", -84, 36)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 150)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Ask the officers")
	head:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 132)
	state = Kit.Text(right, 12, "text")
	state:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 92)
	state:SetWidth(inner)
	state:SetHeight(36)
	state:SetWordWrap(true)
	state:SetJustifyV("TOP")
	note = Kit.Edit(right, inner, 22, "paths-note", "a word for the officers (optional)", 80)
	note:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 64)
	askIcon = Kit.Icon(right, 26)
	askIcon:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 32)
	askIcon:SetIcon(Kit.GAME_ICON.notify)
	ask = Kit.Button(right, "Notify an Officer", 150, 26, "gold")
	ask:SetPoint("LEFT", askIcon, "RIGHT", 6, 0)
	ask:SetScript("OnClick", function()
		local id, why = ns.Paths.Ask(note:GetText())
		if not id then return ns.Print(why) end
		note:SetText("")
		ns.Print("Sent: the officers see your request on their Promotions page.")
		Draw()
	end)
	Kit.Tip(ask, "Notify an officer", "Asks the guild's officers to look at your path. One request at a time; it stays two weeks. It changes no rank: an officer promotes you in the game.")
	withdraw = Kit.Button(right, "Withdraw Request", 140, 26, "plain")
	withdraw:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 32)
	withdraw:SetScript("OnClick", function()
		local ok, why = ns.Paths.Withdraw()
		if not ok then ns.Print(why) end
	end)
	hint = Kit.Text(right, 10, "dim")
	hint:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	hint:SetWidth(inner)
	hint:SetText("Point at a rank for what it means and where it leads. Officers set the paths on Paths Setup.")
end

ns.Hub.AddTab({ key = "paths", title = "Paths & Promotions", section = "guild", order = 7, build = Build, refresh = Draw,
	about = "The guild's ranks, what each means and asks, how far along you are, and asking the officers for a review.",
	tick = function() if list and (ns.Uptime() % 30) < 1 then Draw() end end })
ns.Listen("PATHS_CHANGED", function() ns.Hub.Refresh("paths") end)
ns.Listen("PATROLS_CHANGED", function() ns.Hub.Refresh("paths"); ns.Hub.Refresh("promotions") end)
for _, signal in ipairs({ "OFFICERS_CHANGED", "PROFILE_HEARD", "PROFILE_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("paths") end)
end
