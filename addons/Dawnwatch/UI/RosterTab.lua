-- Dawnwatch: the Roster page. The guild on the left, in columns that sort when their heading is clicked, under
-- a row of filters ; on the right the card of the selected member : who they are, what they shared, their
-- main or alts, what they craft, the notes, and three buttons.
-- A click on a row only selects it. Whisper drafts (the chat box opens, nothing is sent), Invite asks the game
-- to invite, and both happen from the player's own click and from nowhere else.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store
local C = Kit.C

local LIST_WIDTH, CARD_LEFT, TOP = 498, 506, 76

-- The columns of the list : what it sorts by, its heading, where it starts in a row, how wide it is.
local COLUMNS = {
	{ key = "name", title = "Name", left = 20, width = 126, tip = "name" },
	{ key = "level", title = "Lvl", left = 148, width = 22, tip = "level, highest first" },
	{ key = "class", title = "Class", left = 172, width = 52, tip = "class" },
	{ key = "rank", title = "Rank", left = 226, width = 86, tip = "guild rank, highest first" },
	{ key = "zone", title = "Zone", left = 314, width = 104, tip = "zone" },
	{ key = "seen", title = "Seen", left = 423, width = 59, tip = "last online: those online now, then the shortest absence" },
}

local page, list, search, onlineOnly, classPick, hasAddon, groupAlts, readyOnly, counts
local heads = {}
local roles, ranks, scope, mainsOnly, review, export, exportBox, exportButton
local visibleRows = {}
local sortKey, sortReverse = "seen", false
local card = {}           -- the texts and buttons of the member card
local noteFor             -- whose private note the box holds

local function Row(row)
	row.dot = row:CreateTexture(nil, "ARTWORK")
	row.dot:SetSize(8, 8)
	row.dot:SetPoint("LEFT", row, "LEFT", 6, 0)
	for _, column in ipairs(COLUMNS) do
		local text = Kit.Text(row, column.key == "name" and 12 or 11, column.key == "name" and "text" or "dim")
		text:SetPoint("LEFT", row, "LEFT", column.left, 0)
		text:SetWidth(column.width)
		row[column.key] = text
	end
	-- a master's marks, after the name
	row.marks = Kit.Marks(row, 3, 13)
	-- a small sun-gold square : this member runs Dawnwatch
	row.mark = row:CreateTexture(nil, "ARTWORK")
	row.mark:SetSize(7, 7)
	row.mark:SetPoint("RIGHT", row, "RIGHT", -5, 0)
	Kit.Paint(row.mark, C.gold)
	-- the game's ready-check tick : this member meets everything a step on the guild's paths asks (0.32.0)
	row.ready = row:CreateTexture(nil, "ARTWORK")
	row.ready:SetSize(12, 12)
	row.ready:SetPoint("RIGHT", row, "RIGHT", -15, 0)
	row.ready:Hide()
end

local function Fill(row, item)
	local member = item.member
	Kit.Paint(row.dot, member.online and C.good or C.off)
	-- an alt listed under its main stands a little to the right
	local indent = item.under and 12 or 0
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row, "LEFT", COLUMNS[1].left + indent, 0)
	-- a master's marks follow the name ; the name gives way to them (cut with "..."), they never lie over it (0.18.5)
	local marks = ns.Achievements and ns.Achievements.Marks(member.name) or {}
	local shown = math.min(#marks, 3)
	local room = COLUMNS[1].width - indent - (shown > 0 and (shown * 15 + 3) or 0)
	row.name:SetWidth(room)
	row.name:SetText(member.online and U.ClassText(member.class, member.name) or ("|cff8a8078" .. member.name .. "|r"))
	row.level:SetText(member.level > 0 and tostring(member.level) or "")
	row.class:SetText(U.ClassName(member.class) or "")
	row.rank:SetText(member.rank)
	row.zone:SetText(member.online and member.zone or "")
	row.seen:SetText(member.online and "now" or (ns.Roster.AwayText(member.away, true) or "offline"))
	Kit.Colour(row.seen, member.online and "good" or "dim")
	row.mark:SetShown(ns.Roster.HasDawnwatch(member.name))
	local ready = ns.Paths and ns.Paths.Eligible(member.name)
	row.ready:SetShown(ready ~= nil)
	if ready then Kit.Mark(row.ready, "yes") end
	row.marks:Set(marks)
	row.marks:ClearAllPoints()
	-- right after the name, and never inside it
	local wide = row.name:GetStringWidth()
	wide = type(wide) == "number" and wide or room
	row.marks:SetPoint("LEFT", row.name, "LEFT", math.min(wide, room) + 3, 0)
end

------------------------------------------------------------------------------------------------------------
-- The member card

local function Names(names)
	local out = {}
	for index, name in ipairs(names) do
		local member = ns.Roster.Get(name)
		out[index] = U.ClassText(member and member.class, name)
	end
	return table.concat(out, ", ")
end

-- Main and alts, both ways, as the members themselves declared them.
local function Family(member)
	local main = ns.Roster.MainOf(member.name)
	if main then
		local others = {}
		for _, alt in ipairs(ns.Roster.AltsOf(main)) do
			if alt ~= member.name then others[#others + 1] = alt end
		end
		return "Alt of " .. Names({ main }) .. (#others > 0 and (". Other alts: " .. Names(others)) or "")
	end
	local alts = ns.Roster.AltsOf(member.name)
	if #alts > 0 then return "Main of " .. Names(alts) end
	return ""
end

local function Crafts(member)
	local profs, written, waiting = ns.Artisans.ProfessionsOf(member.name)
	local lines = {}
	for _, prof in ipairs(profs) do
		lines[#lines + 1] = prof.name .. (prof.skill > 0 and (" " .. prof.skill) or "") .. "  (" .. prof.count .. (prof.count == 1 and " recipe)" or " recipes)")
	end
	if written > 0 then lines[#lines + 1] = written .. (written == 1 and " recipe" or " recipes") .. " written by hand" end
	if waiting > 0 then lines[#lines + 1] = waiting .. (waiting == 1 and " profession" or " professions") .. " told of, list not fetched yet" end
	local known = #lines > 0
	if #lines > 4 then lines = { lines[1], lines[2], lines[3], "and more: see Their Recipes" } end
	if not known then
		lines[1] = ns.Roster.HasDawnwatch(member.name) and "None told yet. They show once their profession book was read."
			or "Not known: professions are told by Dawnwatch."
	end
	return table.concat(lines, "\n"), known
end

local function Card(member)
	local shown = member ~= nil
	for _, key in ipairs({ "basics", "state", "addon", "shared", "family", "craftsHead", "crafts", "noteHead", "note", "officer", "mineHead", "mine" }) do
		card[key]:SetShown(shown)
	end
	if not member then
		card.name:SetText(ns.Guild() and "Pick a member" or "No guild")
		card.marks:Set({})
		card.marks:ClearAllPoints()
		card.marks:SetPoint("LEFT", card.name, "RIGHT", 4, 0)
		Kit.Colour(card.name, "dim")
		card.whisper:SetOn(false)
		card.invite:SetOn(false)
		card.recipes:SetOn(false)
		noteFor = nil
		return
	end
	local name, me = member.name, member.name == ns.Me()
	Kit.Colour(card.name, "goldHi")
	card.name:SetText(U.ClassText(member.class, name))
	card.marks:Set(ns.Achievements and ns.Achievements.Marks(name) or {})
	card.marks:ClearAllPoints()
	card.marks:SetPoint("LEFT", card.name, "LEFT", math.max(0, math.min(card.name:GetStringWidth() + 8, card.name:GetWidth() - card.marks.dwShown * 20)), 0)
	local what = {}
	if member.level > 0 then what[#what + 1] = "Level " .. member.level end
	if U.ClassName(member.class) then what[#what + 1] = U.ClassName(member.class) end
	card.basics:SetText(table.concat(what, " ") .. (member.rank ~= "" and ((#what > 0 and ", " or "") .. member.rank) or ""))

	if member.online then
		card.state:SetText(me and "Online: this is you" or ("Online" .. (member.zone ~= "" and (" in " .. member.zone) or "")))
		Kit.Colour(card.state, "good")
	else
		local away = ns.Roster.AwayText(member.away)
		card.state:SetText(away and ("Offline for " .. away) or "Offline (the game does not say for how long)")
		Kit.Colour(card.state, "dim")
	end

	local profile = ns.Roster.Profile(name)
	local version = type(profile) == "table" and type(profile.ver) == "string" and profile.ver ~= "" and (" " .. profile.ver) or ""
	if me then
		card.addon:SetText("Runs Dawnwatch" .. version)
	elseif ns.Roster.HasDawnwatch(name) then
		card.addon:SetText("Runs Dawnwatch" .. version .. ", heard " .. U.Since(ns.Now() - (profile.seen or 0)))
	elseif type(profile) == "table" then
		card.addon:SetText("Ran Dawnwatch" .. version .. ", not heard from for two weeks")
	else
		card.addon:SetText("Dawnwatch has not heard from this character")
	end
	Kit.Colour(card.addon, ns.Roster.HasDawnwatch(name) and "gold" or "off")
	local told = ns.Roster.ProfileText(profile)
	card.shared:SetText(told ~= "" and told or (me and not Store.Setting("shareProfile") and "Your profile is not shared (My Profile)" or "No role or interests shared"))
	Kit.Colour(card.shared, told ~= "" and "text" or "off")
	card.family:SetText(Family(member))
	card.path:SetText("")
	local progress = ns.Paths and ns.Paths.Progress(name)
	if progress and progress.ready then
		card.path:SetText("Meets everything " .. progress.ready.to .. " asks on the guild's paths")
		Kit.Colour(card.path, "good")
	elseif progress and progress.steps[1] then
		local step, met = progress.steps[1], 0
		for _, check in ipairs(step.checks) do if check.state == "yes" then met = met + 1 end end
		card.path:SetText("Next on the guild's paths: " .. step.to .. (#step.checks > 0 and (", " .. met .. " of " .. #step.checks .. " met") or ""))
		Kit.Colour(card.path, "dim")
	end

	local crafts, known = Crafts(member)
	card.crafts:SetText(crafts)
	Kit.Colour(card.crafts, known and "text" or "off")

	card.note:SetText(member.note ~= "" and member.note or "(none)")
	Kit.Colour(card.note, member.note ~= "" and "text" or "off")
	-- the officer note is there only when the game lets this character read officer notes
	card.officer:SetShown(member.officerNote ~= nil)
	card.officer:SetText("Officer note: " .. ((member.officerNote or "") ~= "" and member.officerNote or "(none)"))

	-- the box is left alone while the player types in it
	if noteFor ~= name or not card.mine:HasFocus() then
		noteFor = name
		card.mine:SetText(ns.Roster.Note(name))
	end

	card.whisper:SetOn(member.online and not me)
	card.invite:SetOn(member.online and not me)
	card.recipes:SetOn(known)
end

------------------------------------------------------------------------------------------------------------

local function Draw()
	local options, rank = { { "", "All ranks" } }, ranks:Get()
	local found = rank == ""
	for _, item in ipairs(ns.Officers.Ranks()) do
		options[#options + 1] = { item.index, item.name }
		if rank == item.index then found = true end
	end
	ranks:SetOptions(options)
	if not found then ranks:Set("") end
	local officer = ns.Officers.Am()
	review:SetShown(officer)
	if not officer then review:Set("") end
	local inactivity = tonumber(review:Get())
	local members, under = ns.Roster.List({ online = onlineOnly:Get(), text = search:GetText(), class = classPick:Get(),
		dawnwatch = hasAddon:Get(), group = groupAlts:Get(), sort = sortKey, reverse = sortReverse,
		role = roles:Get(), rank = tonumber(ranks:Get()), scope = scope:Get(), mains = mainsOnly:Get(), inactiveDays = inactivity })
	local items = {}
	local ready = readyOnly:Get() and ns.Paths
	visibleRows = {}
	for _, member in ipairs(members) do
		if not ready or ns.Paths.Eligible(member.name) then
			items[#items + 1] = { key = member.name, member = member, under = under and under[member.name] or nil }
			visibleRows[#visibleRows + 1] = member
		end
	end
	list:SetItems(items, ns.Guild() and "Nobody matches, or the game has not sent the roster yet." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end
	local total, online = ns.Roster.Counts()
	counts:SetText(online .. " online of " .. total .. ", " .. #items .. " shown")
	exportButton:SetOn(not inactivity and #items > 0)
	if inactivity and export:IsShown() then export:Hide() end
	for _, head in ipairs(heads) do
		local active = head.dwSort == sortKey
		head.dwLabel:SetText(head.dwTitle .. (active and (sortReverse and " v" or " ^") or ""))
		Kit.Colour(head.dwLabel, active and "goldHi" or "gold")
	end
	local picked = list:Selected()
	Card(picked and picked.member or nil)
end

local function Selected()
	local picked = list:Selected()
	return picked and picked.member or nil
end

local function Again()
	if export then export:Hide() end
	list.offset = 0
	Draw()
end

local function Head(column)
	local head = CreateFrame("Button", nil, page)
	head:SetSize(column.width, 18)
	head:SetPoint("TOPLEFT", page, "TOPLEFT", column.left + 2, -(TOP - 20))
	head.dwLabel = Kit.Text(head, 11, "gold")
	head.dwLabel:SetPoint("LEFT", head, "LEFT", 0, 0)
	head.dwLabel:SetWidth(column.width)
	head.dwSort, head.dwTitle = column.key, column.title
	head:SetScript("OnClick", function()
		if sortKey == column.key then
			sortReverse = not sortReverse
		else
			sortKey, sortReverse = column.key, false
		end
		ns.Compat.Sound("click")
		Again()
	end)
	Kit.Tip(head, column.title, "Sort by " .. column.tip .. ". Click again to turn the order round.")
	heads[#heads + 1] = head
end

local function ShowExport(format)
	if #visibleRows == 0 or tonumber(review:Get()) then return end
	export:Show()
	exportBox:SetText(ns.Roster.ExportShown(visibleRows, format))
	exportBox:Select()
end

local function BuildExport(parent, width)
	export = Kit.Panel(parent, C.panel)
	export:SetSize(width - 20, 246)
	export:SetPoint("TOP", parent, "TOP", 0, -56)
	export:SetFrameLevel(parent:GetFrameLevel() + 30)
	export:EnableMouse(true)
	export:Hide()
	local title = Kit.Heading(export, "Export the shown roster")
	title:SetPoint("TOPLEFT", export, "TOPLEFT", 12, -8)
	local help = Kit.Text(export, 11, "dim")
	help:SetPoint("TOPLEFT", export, "TOPLEFT", 12, -32)
	help:SetWidth(width - 50)
	help:SetText("Choose a format, then Ctrl+C. Long Discord lists may need splitting. No notes, zones, or last-online times.")
	local csv = Kit.Button(export, "CSV", 58, 22, "plain")
	csv:SetPoint("TOPLEFT", export, "TOPLEFT", 12, -55)
	csv:SetScript("OnClick", function() ShowExport("csv") end)
	local discord = Kit.Button(export, "Discord", 82, 22, "plain")
	discord:SetPoint("LEFT", csv, "RIGHT", 8, 0)
	discord:SetScript("OnClick", function() ShowExport("discord") end)
	local done = Kit.Button(export, "Close", 68, 22, "plain")
	done:SetPoint("TOPRIGHT", export, "TOPRIGHT", -10, -8)
	done:SetScript("OnClick", function() export:Hide() end)
	exportBox = Kit.Paste(export, width - 44, 150, "roster-export", "")
	exportBox:SetPoint("TOPLEFT", export, "TOPLEFT", 12, -86)
	parent:HookScript("OnHide", function() export:Hide() end)
end

local function Clear()
	search:SetText("")
	onlineOnly:Set(true)
	classPick:Set("")
	hasAddon:Set(false)
	groupAlts:Set(false)
	readyOnly:Set(false)
	roles:Set("")
	ranks:Set("")
	scope:Set("all")
	mainsOnly:Set(false)
	review:Set("")
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT

	-- the filters, across the page
	search = Kit.Edit(page, 160, 22, "roster-search", "Search the roster", 30)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	search.dwOnChange = Again
	onlineOnly = Kit.Check(page, "Online only", Again)
	onlineOnly:SetPoint("LEFT", search, "RIGHT", 10, 0)
	onlineOnly:Set(true)
	local classes = { { "", "All classes" } }
	for token, name in pairs(U.CLASSES) do classes[#classes + 1] = { token, name } end
	table.sort(classes, function(a, b)
		if (a[1] == "") ~= (b[1] == "") then return a[1] == "" end
		return a[2] < b[2]
	end)
	classPick = Kit.Choice(page, 112, classes, Again)
	classPick:SetPoint("LEFT", onlineOnly, "RIGHT", 8, 0)
	hasAddon = Kit.Check(page, "Has Dawnwatch", Again)
	hasAddon:SetPoint("LEFT", classPick, "RIGHT", 10, 0)
	Kit.Tip(hasAddon, "Has Dawnwatch", "Only members whose Dawnwatch was heard within the last two weeks. In the list they carry a small gold square.")
	groupAlts = Kit.Check(page, "Group alts", Again)
	groupAlts:SetPoint("LEFT", hasAddon, "RIGHT", 8, 0)
	Kit.Tip(groupAlts, "Group alts", "Lists each alt under its main. Mains and alts are what members declared themselves, in My Profile.")
	readyOnly = Kit.Check(page, "Ready", Again)
	readyOnly:SetPoint("LEFT", groupAlts, "RIGHT", 8, 0)
	Kit.Tip(readyOnly, "Ready to promote", "Only members who meet everything a step on the guild's paths asks; they carry the game's ready tick in the list. Promoting is the officers', on their Promotions page.")
	counts = Kit.Text(page, 11, "dim", "LEFT")
	counts:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 15, 2)
	counts:SetWidth(195)

	roles = Kit.Choice(page, 106, { { "", "All roles" }, { "T", "Tank" }, { "H", "Healer" },
		{ "D", "Damage" }, { "?", "Unknown role" } }, Again)
	roles:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -27)
	ranks = Kit.Choice(page, 106, { { "", "All ranks" } }, Again)
	ranks:SetPoint("LEFT", roles, "RIGHT", 7, 0)
	scope = Kit.Choice(page, 112, { { "all", "All levels" }, { "max", "Max level" },
		{ "active", "Active: 14 days" } }, Again)
	scope:SetPoint("LEFT", ranks, "RIGHT", 7, 0)
	mainsOnly = Kit.Check(page, "Mains only", Again)
	mainsOnly:SetPoint("LEFT", scope, "RIGHT", 7, 0)
	Kit.Tip(mainsOnly, "Mains only", "Hides characters that declared another character as their main. Unlinked characters stay visible.")
	review = Kit.Choice(page, 116, { { "", "All activity" }, { 14, "Away 14+ days" }, { 30, "Away 30+ days" },
		{ 60, "Away 60+ days" }, { 90, "Away 90+ days" } }, function(value)
		if tonumber(value) then
			onlineOnly:Set(false)
			scope:Set("all")
			groupAlts:Set(true)
		end
		Again()
	end)
	review:SetPoint("LEFT", mainsOnly, "RIGHT", 7, 0)
	Kit.Tip(review, "Officer inactivity review", "Every known linked character must be offline with a known last-online time. Undeclared alts aren't known. No rank changes or removals.")
	local clear = Kit.Button(page, "Reset", 60, 22, "plain")
	clear:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -27)
	clear:SetScript("OnClick", function() Clear() Again() end)
	exportButton = Kit.Button(page, "Export", 64, 22, "plain")
	exportButton:SetPoint("RIGHT", clear, "LEFT", -7, 0)
	exportButton:SetScript("OnClick", function() ShowExport("csv") end)
	Kit.Tip(exportButton, "Export the shown roster", "Previews the current sort and filters. Nothing is sent. Unavailable while reviewing inactivity.")
	BuildExport(page, width)

	-- the list, under its headings
	for _, column in ipairs(COLUMNS) do Head(column) end
	list = Kit.List(page, LIST_WIDTH, height - TOP - 17, 22, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -TOP)
	list.onSelect = Draw
	-- a right click on a member : what can be done with them
	list.selectWord = function() return "Show Their Card" end
	list.menuTitle = function(item) return item.member and item.member.name end
	list.onMenu = function(item, entries)
		local member = item.member
		if not member then return end
		local me = member.name == ns.Me()
		entries[#entries + 1] = { text = "Whisper", disabled = me or not member.online, func = function() ns.Roster.Whisper(member.name, "") end }
		entries[#entries + 1] = { text = "Invite to Group", disabled = me or not member.online, func = function()
			local ok, why = ns.Roster.Invite(member.name)
			if not ok then ns.Print(why) end
		end }
		entries[#entries + 1] = { text = "Their Recipes", func = function() ns.Fire("OPEN_ARTISANS", "", member.name) end }
		if ns.Gear and ns.Gear.Of(member.name) then
			entries[#entries + 1] = { text = "Their Gear", func = function() ns.Fire("OPEN_GEAR", member.name) end }
		end
	end

	-- the member card
	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - CARD_LEFT, height - (TOP - 20))
	right:SetPoint("TOPLEFT", page, "TOPLEFT", CARD_LEFT, -(TOP - 20))
	-- a bigger window : more members in the list, more room on the card
	ns.Hub.Grow(list, page, 0, TOP, LIST_WIDTH, height - TOP - 17, false, true)
	ns.Hub.Grow(right, page, CARD_LEFT, TOP - 20, width - CARD_LEFT, height - (TOP - 20), true, true)
	local inner = width - CARD_LEFT - 20
	local function Line(key, size, colour, y, lines)
		local text = Kit.Text(right, size, colour)
		text:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -y)
		text:SetWidth(inner)
		if lines then
			text:SetHeight(lines * (size + 2))
			text:SetWordWrap(true)
			text:SetJustifyV("TOP")
		end
		card[key] = text
		return text
	end
	local function Heading(key, title, y)
		local heading = Kit.Heading(right, title)
		heading:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -y)
		heading:SetWidth(inner)
		card[key] = heading
	end
	Line("name", 16, "goldHi", 10)
	card.marks = Kit.Marks(right, 8, 18)
	Line("basics", 12, "text", 33)
	Line("state", 12, "good", 51)
	Line("addon", 11, "gold", 71)
	Line("shared", 11, "text", 86)
	Line("family", 11, "text", 103, 2)
	Line("path", 11, "dim", 131)
	Heading("craftsHead", "Professions", 148)
	Line("crafts", 11, "text", 164, 4)
	Heading("noteHead", "Public note", 224)
	Line("note", 11, "text", 240)
	Line("officer", 11, "dim", 255)
	Heading("mineHead", "My note, never sent", 278)
	card.mine = Kit.Edit(right, inner, 22, "member-note", "a note for yourself about this member", Config.NOTE_LETTERS)
	card.mine:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -294)
	card.mine.dwOnChange = function(text, typed)
		if typed and noteFor then ns.Roster.SetNote(noteFor, text) end
	end
	Kit.Tip(card.mine, "My note", "For you alone: kept in this account's saved data for this guild, shown on this card, and never sent to anyone.")

	card.whisper = Kit.Button(right, "Whisper", 84, 24, "gold")
	card.whisper:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 10)
	card.whisper:SetScript("OnClick", function()
		local member = Selected()
		if member then ns.Roster.Whisper(member.name, "") end
	end)
	Kit.Tip(card.whisper, "Draft a whisper", "Opens the chat box as a whisper to this member. Nothing is sent until you press Enter.")
	card.invite = Kit.Button(right, "Invite", 70, 24, "plain")
	card.invite:SetPoint("LEFT", card.whisper, "RIGHT", 4, 0)
	card.invite:SetScript("OnClick", function()
		local member = Selected()
		if not member then return end
		local ok, why = ns.Roster.Invite(member.name)
		if not ok then ns.Print(why) end
	end)
	Kit.Tip(card.invite, "Invite to your group", "Asks the game to invite this member to your group, as /invite does. For members who are online.")
	card.recipes = Kit.Button(right, "Their Recipes", 102, 24, "plain")
	card.recipes:SetPoint("LEFT", card.invite, "RIGHT", 4, 0)
	card.recipes:SetScript("OnClick", function()
		local member = Selected()
		if member then ns.Fire("OPEN_ARTISANS", "", member.name) end
	end)
	Kit.Tip(card.recipes, "Their recipes", "Opens Artisans on what this member can craft.")
end

ns.Hub.AddTab({ key = "roster", title = "Roster", section = "guild", order = 1, build = Build, refresh = function()
	ns.Roster.Ask()
	Draw()
end })
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("roster") end)
ns.Listen("OPEN_FILTERED_ROSTER", function(key, value, chartScope)
	if key ~= "class" and key ~= "role" then return end
	ns.Hub.Open("roster")
	if not page then return end
	Clear()
	onlineOnly:Set(false)
	scope:Set(chartScope or "all")
	if key == "class" then classPick:Set(value) else roles:Set(value) end
	Again()
end)
ns.Listen("OFFICERS_CHANGED", function() ns.Hub.Refresh("roster") end)
ns.Listen("ARTISANS_CHANGED", function() ns.Hub.Refresh("roster") end)
ns.Listen("PATHS_CHANGED", function(what) if what ~= "roster" then ns.Hub.Refresh("roster") end end)
