-- Dawnwatch: the Polls page (Board section). Polls on the left ; on the right the selected one, each answer a
-- button that shows its votes and votes when clicked, and below it the boxes to start a poll.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

local page, list, question, meta, close, ask, start
local options, boxes = {}, {}

local function Row(row)
	row.state = Kit.Text(row, 10, "gold")
	row.state:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.state:SetWidth(150)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.age:SetWidth(170)
	row.title = Kit.Text(row, 12, "text")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
	row.title:SetWidth(330)
end

local function Fill(row, entry)
	local poll = entry.poll
	local open = ns.Polls.IsOpen(poll)
	local _, total, mine = ns.Polls.Tally(poll)
	row.state:SetText(open and (mine and (total .. (total == 1 and " vote" or " votes")) or "YOUR VOTE IS WANTED") or "CLOSED")
	Kit.Colour(row.state, open and (mine and "gold" or "goldHi") or "off")
	row.age:SetText(poll.owner .. ", " .. U.Since(ns.Now() - poll.created))
	row.title:SetText(poll.question)
	Kit.Colour(row.title, open and "text" or "off")
end

local function Selected()
	local picked = list:Selected()
	return picked and ns.Polls.Get(picked.key) or nil
end

local function Draw()
	local items = {}
	for _, poll in ipairs(ns.Polls.List(true)) do items[#items + 1] = { key = poll.id, poll = poll } end
	list:SetItems(items, ns.Guild() and "No polls.\n\nAsk the guild something on the right." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local poll = Selected()
	local texts = poll and ns.Polls.Options(poll) or {}
	local counts, total, mine
	if poll then counts, total, mine = ns.Polls.Tally(poll) end
	for index, option in ipairs(options) do
		local text = texts[index]
		option:SetShown(text ~= nil)
		if text then
			local share = total > 0 and counts[index] / total or 0
			option:SetLabel(text)
			option.count:SetText(counts[index] .. (total > 0 and string.format("  (%d%%)", math.floor(share * 100 + 0.5)) or ""))
			option.bar:SetWidth(math.max(1, (option:GetWidth() - 2) * share))
			option.bar:SetShown(share > 0)
			option:SetStyle(mine == index and "crimson" or "plain")
			option:SetOn(ns.Polls.IsOpen(poll))
		end
	end
	if poll then
		question:SetText(poll.question)
		meta:SetText("Asked by " .. poll.owner .. " " .. U.Since(ns.Now() - poll.created) .. ". " .. total .. (total == 1 and " vote" or " votes")
			.. (ns.Polls.IsOpen(poll) and (mine and ". Click another answer to change yours." or ". Click an answer to vote.") or ". Closed."))
		close:SetShown(ns.Polls.IsMine(poll) and ns.Polls.IsOpen(poll))
	else
		question:SetText("Pick a poll")
		meta:SetText("")
		close:Hide()
	end
	start:SetOn(ns.Guild() ~= nil)
end

local function Start()
	local answers = {}
	for index, box in ipairs(boxes) do answers[index] = box:GetText() end
	local id, why = ns.Polls.Start(ask:GetText(), answers)
	if not id then return ns.Print(why) end
	ask:SetText("")
	for _, box in ipairs(boxes) do box:SetText("") end
	list:Select(id)
	Draw()
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 360, height, 38, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = Draw

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - 368, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 368, 0)
	ns.Hub.Grow(list, page, 0, 0, 360, height, false, true)
	ns.Hub.Grow(right, page, 368, 0, width - 368, height, true, true)
	local inner = width - 368 - 20
	question = Kit.Text(right, 15, "goldHi")
	question:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	question:SetWidth(inner - 96)
	question:SetHeight(34)
	question:SetWordWrap(true)
	question:SetJustifyV("TOP")
	close = Kit.Button(right, "Close Poll", 86, 24, "danger")
	close:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -8)
	close:SetScript("OnClick", function()
		local poll = Selected()
		if not poll then return end
		local ok, why = ns.Polls.Close(poll.id)
		if not ok then ns.Print(why) end
	end)
	meta = Kit.Text(right, 11, "dim")
	meta:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -48)
	meta:SetWidth(inner)

	for index = 1, 6 do
		local option = Kit.Button(right, "", inner, 22, "plain")
		option:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -68 - (index - 1) * 24)
		option.dwLabel:ClearAllPoints()
		option.dwLabel:SetPoint("LEFT", option, "LEFT", 10, 0)
		option.dwLabel:SetJustifyH("LEFT")
		option.dwLabel:SetWidth(inner - 110)
		option.bar = option:CreateTexture(nil, "BORDER")
		option.bar:SetPoint("TOPLEFT", option, "TOPLEFT", 1, -1)
		option.bar:SetHeight(20)
		Kit.Paint(option.bar, { C.gold[1], C.gold[2], C.gold[3], 0.28 })
		option.count = Kit.Text(option, 11, "goldHi", "RIGHT")
		option.count:SetPoint("RIGHT", option, "RIGHT", -8, 0)
		option.count:SetWidth(90)
		option:SetScript("OnClick", function()
			local poll = Selected()
			if not poll then return end
			local ok, why = ns.Polls.Vote(poll.id, index)
			if not ok then ns.Print(why) end
		end)
		options[index] = option
	end

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -220)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Ask the guild")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -232)
	ask = Kit.Edit(right, inner, 22, "poll-question", "your question", 80)
	ask:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -250)
	local half = math.floor(inner / 2) - 3
	for index = 1, 4 do
		local box = Kit.Edit(right, half, 22, "poll-answer-" .. index, "answer " .. index .. (index > 2 and " (optional)" or ""), 30)
		box:SetPoint("TOPLEFT", right, "TOPLEFT", 10 + ((index - 1) % 2) * (half + 6), -278 - math.floor((index - 1) / 2) * 28)
		boxes[index] = box
	end
	start = Kit.Button(right, "Start Poll", 140, 28, "gold")
	start:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -338)
	start:SetScript("OnClick", Start)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", start, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(inner)
	hint:SetHeight(28)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("A poll stays open a week unless you close it. This page shows the totals, not who chose what.")
end

ns.Hub.AddTab({ key = "polls", title = "Polls", section = "guild", order = 4, build = Build, refresh = Draw,
	badge = function()
		local waiting = ns.Polls.Unvoted()
		return waiting > 0 and waiting or nil
	end })
ns.Listen("POLLS_CHANGED", function(id, what)
	if what == "new" and list then
		local shown = Selected()
		if not shown or not ns.Polls.IsOpen(shown) then list.selected = id end
	end
	ns.Hub.Refresh("polls")
end)
