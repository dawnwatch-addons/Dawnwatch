-- Dawnwatch: the Guild Board tab. Posts on the left, the selected post and the box to write one on the right.
-- An author edits and closes their own posts ; everyone else can whisper the author or hide the post on
-- their own screen.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

local page, list, filter, title, body, meta, edit, close, whisper, hide
local kind, newTitle, newBody, post, cancelEdit, composeHead
local editing             -- the id of the post being edited

local KIND_COLOUR = { N = "text", C = "goldHi", G = "good" }

local function Row(row)
	row.kind = Kit.Text(row, 10, "gold")
	row.kind:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.kind:SetWidth(120)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.age:SetWidth(170)
	row.title = Kit.Text(row, 12, "text")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
	row.title:SetWidth(330)
end

local function Fill(row, item)
	if item.notice then
		row.kind:SetText("FROM THE OFFICERS")
		Kit.Colour(row.kind, "goldHi")
		row.age:SetText(item.notice.owner .. ", " .. U.Since(ns.Now() - item.notice.created))
		row.title:SetText(item.notice.title)
		Kit.Colour(row.title, "goldHi")
		return
	end
	local entry, now = item.post, ns.Now()
	local open = ns.Board.IsOpen(entry, now)
	row.kind:SetText(string.upper(ns.Board.KINDS[entry.kind] or "?") .. (open and "" or "  (closed)"))
	Kit.Colour(row.kind, open and KIND_COLOUR[entry.kind] or "off")
	row.age:SetText(entry.owner .. ", " .. U.Since(now - entry.created))
	row.title:SetText(entry.title)
	Kit.Colour(row.title, open and "text" or "off")
end

local function StopEditing()
	editing = nil
	newTitle:SetText("")
	newBody:SetText("")
end

local function Draw()
	local chosen = filter:Get()
	local items = {}
	if chosen == "" or chosen == "closed" then
		for _, notice in ipairs(ns.Officers.Notices()) do items[#items + 1] = { key = "notice:" .. notice.id, notice = notice } end
	end
	for _, entry in ipairs(ns.Board.List({ kind = chosen ~= "" and chosen ~= "closed" and chosen or nil, closed = chosen == "closed" })) do
		items[#items + 1] = { key = entry.id, post = entry }
	end
	list:SetItems(items, ns.Guild() and "No posts.\n\nWrite a note, ask for something to be crafted, or look for a group, on the right." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local picked = list:Selected()
	local entry = picked and ns.Board.Get(picked.key)
	if picked and picked.notice then
		-- a notice : read here, written and withdrawn on the Officers page
		local notice = picked.notice
		title:SetText(notice.title)
		body:SetText(notice.body ~= "" and notice.body or "(no text)")
		meta:SetText("A notice from the officers, by " .. notice.owner .. ", " .. U.Since(ns.Now() - notice.created))
		edit:Hide()
		close:Hide()
		hide:Hide()
		whisper:SetShown(notice.owner ~= ns.Me())
		whisper:SetOn(ns.Roster.IsOnline(notice.owner))
	elseif entry then
		local mine, open = ns.Board.IsMine(entry), ns.Board.IsOpen(entry)
		title:SetText(entry.title)
		body:SetText(entry.body ~= "" and entry.body or "(no text)")
		meta:SetText(ns.Board.KINDS[entry.kind] .. " by " .. entry.owner .. ", " .. U.Since(ns.Now() - entry.created) .. (open and "" or ". Closed."))
		edit:SetShown(mine and open)
		close:SetShown(mine and open)
		whisper:SetShown(not mine)
		whisper:SetOn(ns.Roster.IsOnline(entry.owner))
		hide:SetShown(not mine)
	else
		title:SetText("Pick a post")
		body:SetText("")
		meta:SetText("")
		edit:Hide()
		close:Hide()
		whisper:Hide()
		hide:Hide()
	end
	if editing and not ns.Board.Get(editing) then StopEditing() end
	composeHead:SetText(editing and "EDIT YOUR POST" or "WRITE A POST")
	post:SetLabel(editing and "Save Changes" or "Post to Guild")
	cancelEdit:SetShown(editing ~= nil)
	kind:SetOn(editing == nil)
end

local function Submit()
	local ok, why
	if editing then
		ok, why = ns.Board.Edit(editing, newTitle:GetText(), newBody:GetText())
	else
		ok, why = ns.Board.Post(kind:Get(), newTitle:GetText(), newBody:GetText())
		if ok then list:Select(ok) end
	end
	if not ok then return ns.Print(why) end
	StopEditing()
	Draw()
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	filter = Kit.Choice(page, 170, { { "", "All open posts" }, { "N", "Notes" }, { "C", "Crafting requests" }, { "G", "Looking for group" }, { "closed", "With closed posts" } }, function()
		list.selected = nil
		Draw()
	end)
	filter:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list = Kit.List(page, 360, height - 30, 38, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30)
	list.onSelect = Draw

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - 368, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 368, 0)
	local inner = width - 368 - 20
	title = Kit.Text(right, 16, "goldHi")
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	title:SetWidth(inner)
	meta = Kit.Text(right, 11, "dim")
	meta:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -32)
	meta:SetWidth(inner)
	body = Kit.Text(right, 12, "text")
	body:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -54)
	body:SetWidth(inner)
	body:SetHeight(76)
	body:SetWordWrap(true)
	body:SetJustifyV("TOP")

	edit = Kit.Button(right, "Edit", 80, 24, "plain")
	edit:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -138)
	edit:SetScript("OnClick", function()
		local picked = list:Selected()
		local entry = picked and ns.Board.Get(picked.key)
		if not entry then return end
		editing = entry.id
		kind:Set(entry.kind)
		newTitle:SetText(entry.title)
		newBody:SetText(entry.body)
		Draw()
	end)
	close = Kit.Button(right, "Close Post", 100, 24, "plain")
	close:SetPoint("LEFT", edit, "RIGHT", 6, 0)
	close:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		local ok, why = ns.Board.Close(picked.key)
		if not ok then ns.Print(why) end
	end)
	whisper = Kit.Button(right, "Whisper Author", 130, 24, "gold")
	whisper:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -138)
	whisper:SetScript("OnClick", function()
		local picked = list:Selected()
		local entry = picked and (picked.notice or ns.Board.Get(picked.key))
		if entry then ns.Roster.Whisper(entry.owner, "About your post \"" .. entry.title .. "\": ") end
	end)
	hide = Kit.Button(right, "Hide for Me", 100, 24, "plain")
	hide:SetPoint("LEFT", whisper, "RIGHT", 6, 0)
	hide:SetScript("OnClick", function()
		local picked = list:Selected()
		if picked then ns.Board.Hide(picked.key) end
	end)
	Kit.Tip(hide, "Hide for me", "Hides the post on your screen only. Nobody but its author can change or close a post.")

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -174)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	composeHead = Kit.Text(right, 11, "gold")
	composeHead:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -186)
	local options = {}
	for _, key in ipairs(ns.Board.ORDER) do options[#options + 1] = { key, ns.Board.KINDS[key] } end
	kind = Kit.Choice(right, 170, options)
	kind:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -204)
	newTitle = Kit.Edit(right, inner, 22, "post-title", "title", 48)
	newTitle:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -232)
	newBody = Kit.Edit(right, inner, 22, "post-body", "what it is about (one line, 160 letters)", 160)
	newBody:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -260)
	newBody.dwOnEnter = Submit
	post = Kit.Button(right, "Post to Guild", 140, 28, "gold")
	post:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -292)
	post:SetScript("OnClick", Submit)
	cancelEdit = Kit.Button(right, "Cancel", 80, 28, "plain")
	cancelEdit:SetPoint("LEFT", post, "RIGHT", 6, 0)
	cancelEdit:SetScript("OnClick", function()
		StopEditing()
		Draw()
	end)
	local note = Kit.Text(right, 11, "dim")
	note:SetPoint("TOPLEFT", post, "BOTTOMLEFT", 0, -10)
	note:SetWidth(inner)
	note:SetWordWrap(true)
	note:SetText("Posts stay a week. A post reaches guildmates who are online with Dawnwatch, and those who log in while you are online.")
	-- a bigger window : more posts in the list, more room for the post
	ns.Hub.Grow(list, page, 0, 30, 360, height - 30, false, true)
	ns.Hub.Grow(right, page, 368, 0, width - 368, height, true, true)
	body:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -54)
end

ns.Hub.AddTab({ key = "board", title = "Board", section = "board", order = 1, build = Build, refresh = Draw, badge = function()
	local count = #ns.Board.List()
	return count > 0 and tostring(count) or nil
end })
for _, signal in ipairs({ "BOARD_CHANGED", "NOTICES_CHANGED", "OFFICERS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("board") end)
end
