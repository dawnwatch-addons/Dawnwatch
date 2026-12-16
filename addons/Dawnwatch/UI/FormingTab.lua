local _, ns = ...
local Kit, F, U, N = ns.Kit, ns.Forming, ns.Util, ns.NativeGroups
local page, groups, category, byRole, query, detail, summary, openFor, requests, askRole, apply, withdraw, talk
local spots, update, close, sendInvite, message, title, where, postCategory, postRole, postSpots
local pickedId, lastTick, nativeWhisper, hint
local LIST_W, TOP = 338, 58
local WIDTH = ns.Hub.PAGE_WIDTH
local TYPE = { { "Q", F.TYPES.Q }, { "D", F.TYPES.D }, { "V", F.TYPES.V }, { "R", F.TYPES.R } }
local FILTER_TYPE = { TYPE[1], TYPE[2], TYPE[3], TYPE[4], { "I", "Raids" }, { "C", "Custom" } }
local ROLE = { { "A", F.ROLES.A }, { "T", F.ROLES.T }, { "H", F.ROLES.H }, { "D", F.ROLES.D } }
local SPOTS = {}
for i = 1, 9 do SPOTS[i] = { i, tostring(i) } end

local function Say(text) message:SetText(text or "") end

local function Text(parent, size, color, width, x, y)
	local label = Kit.Text(parent, size, color)
	label:SetWidth(width)
	label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	return label
end

local function GroupRow(row)
	row.line = Text(row, 12, "text", LIST_W - 24, 7, 4)
	row.note = Text(row, 11, "dim", LIST_W - 24, 7, 21)
end

local function GroupFill(row, entry)
	local p = entry.post
	row.line:SetText(p.title)
	if entry.native then
		row.note:SetText("Group Finder · " .. p.owner .. (p.seats and (" · " .. p.seats .. " open") or ""))
	else
		row.note:SetText(p.seats .. " open · " .. F.ROLES[p.need] .. " · " .. p.where)
	end
end

local function RequestRow(row)
	row.line = Text(row, 11, "text", WIDTH - LIST_W - 32, 7, 4)
end

local function RequestFill(row, entry)
	local m = ns.Roster.Get(entry.name)
	row.line:SetText(entry.name .. " · " .. F.ROLES[entry.role] .. (m and m.online and "" or " · offline"))
end

local function Detail()
	local picked = groups:Selected()
	local native = picked and picked.native and picked.post
	nativeWhisper:SetShown(native ~= nil and not native.own)
	if native then
		pickedId, requests.selected, requests.offset = native.id, nil, 0
		for _, w in ipairs({ askRole, apply, withdraw, talk, spots, update, close, sendInvite, requests }) do w:Hide() end
		detail:SetText(native.title)
		summary:SetText("Group Finder · " .. native.owner .. (native.seats and (" · " .. native.seats .. " open") or "")
			.. (native.count > 1 and ("\n" .. native.count .. " activities listed in Group Finder") or ""))
		openFor:SetText(native.own and "Manage your listing in WoW's Group Finder." or "Reply here, or open WoW's Group Finder to see the listing.")
		return
	end
	local p = picked and not picked.native and F.Get(picked.key)
	if p and not F.Open(p) then p = nil end
	local own = p and F.Mine(p)
	if (p and p.id or nil) ~= pickedId then
		pickedId = p and p.id or nil
		requests.selected, requests.offset = nil, 0
		if p then
			spots:Set(p.seats)
			askRole:Set(ns.Roster.RoleOf(ns.Me()) or "A")
		end
	end
	detail:SetText(p and p.title or "Pick a group")
	summary:SetText(p and (F.TYPES[p.activity] .. " · " .. p.owner .. "\nMeet at " .. p.where .. " · " .. p.seats .. " open spots · " .. F.ROLES[p.need]) or "")
	openFor:SetText(p and ("Expires in " .. U.Span(math.max(0, p.created + F.LIFE - ns.Now()))) or
		"Post a group below, or try clearing the filters.")
	for _, w in ipairs({ askRole, apply, withdraw, talk }) do w:SetShown(p ~= nil and not own) end
	for _, w in ipairs({ spots, update, close, sendInvite, requests }) do w:SetShown(own == true) end
	local mine = p and F.MyRequest(p)
	apply:SetLabel(mine and mine.wants and "Update request" or "Request to Join")
	apply:SetOn(p ~= nil and (p.need == "A" or p.need == askRole:Get()))
	withdraw:SetOn(mine and mine.wants or false)
	local pending = {}
	if own then
		for _, r in ipairs(F.Requests(p)) do pending[#pending + 1] = { key = r.who, name = r.who, role = r.role } end
	end
	requests:SetItems(pending, "No open requests.")
	local req = requests:Selected()
	local member = req and ns.Roster.Get(req.name)
	sendInvite:SetOn(own and member and member.online or false)
end

local function Draw()
	if not page then return end
	local entries = {}
	for _, post in ipairs(F.List(category:Get(), byRole:Get(), query:GetText())) do
		entries[#entries + 1] = { key = post.id, post = post }
	end
	local native = N.List(category:Get(), byRole:Get(), query:GetText())
	for _, post in ipairs(native) do
		entries[#entries + 1] = { key = post.id, post = post, native = true }
	end
	if not ns.Compat.GroupFinderStatus() then
		hint:SetText("Guild only · DawnWatch posts expire after 30 minutes · Native Group Finder unavailable")
	elseif byRole:Get() ~= "" then
		hint:SetText("Guild only · Choose All needs to include Group Finder listings")
	else
		hint:SetText("Guild only · DawnWatch posts expire after 30 min · Browse in WoW Group Finder to load its results")
	end
	groups:SetItems(entries, "Nobody is forming a group that matches.")
	Detail()
end

local function Again()
	groups.offset = 0
	Draw()
end

local function Act(fn, good, ...)
	local ok, why = fn(...)
	Say(ok and good or why)
end

local function Button(parent, name, width, x, y, action, style)
	local b = Kit.Button(parent, name, width, 23, style or "plain")
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	b:SetScript("OnClick", action)
	return b
end

local function Options(all, list)
	local options = { { "", all } }
	for _, v in ipairs(list) do options[#options + 1] = v end
	return options
end

local function Build(frame)
	page = frame
	local listHeight = ns.Hub.PAGE_HEIGHT - 176
	category = Kit.Choice(page, 143, Options("All activities", FILTER_TYPE), Again)
	category:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	byRole = Kit.Choice(page, 106, { { "", "All needs" }, ROLE[2], ROLE[3], ROLE[4] }, Again)
	byRole:SetPoint("LEFT", category, "RIGHT", 8, 0)
	query = Kit.Edit(page, 240, 22, "forming-search", "Search group, leader or place", 48)
	query:SetPoint("LEFT", byRole, "RIGHT", 8, 0)
	query.dwOnChange = Again
	hint = Text(page, 11, "dim", WIDTH, 1, 29)
	groups = Kit.List(page, LIST_W, listHeight, 39, GroupRow, GroupFill)
	groups:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -TOP)
	groups.onSelect = function() Say("") Detail() end

	local right = Kit.Panel(page, Kit.C.panel)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", LIST_W + 8, -TOP)
	right:SetSize(WIDTH - LIST_W - 8, listHeight)
	detail = Text(right, 15, "goldHi", 419, 9, 8)
	summary = Text(right, 12, "text", 419, 9, 32)
	openFor = Text(right, 11, "dim", 419, 9, 71)
	askRole = Kit.Choice(right, 108, ROLE, Detail)
	askRole:SetPoint("TOPLEFT", right, "TOPLEFT", 9, -99)
	apply = Button(right, "Request to Join", 133, 125, 99, function()
		Act(F.Request, "Request sent to the guild board. The leader chooses whether to invite you.", pickedId, askRole:Get(), true)
	end, "gold")
	withdraw = Button(right, "Withdraw", 82, 265, 99, function() Act(F.Request, "Request withdrawn.", pickedId, "A", false) end)
	talk = Button(right, "Whisper leader", 126, 9, 130, function()
		local p = F.Get(pickedId)
		if F.Open(p) then ns.Roster.Whisper(p.owner, "Hi! I'm interested in " .. p.title .. ".") end
	end)
	nativeWhisper = Button(right, "Whisper leader", 126, 9, 99, function()
		local listing = N.Find(pickedId)
		if listing and not listing.own then ns.Roster.Whisper(listing.owner, "Hi! I'm interested in " .. listing.title .. ".")
		else Say("That listing isn't available. Browse again in Group Finder.") Draw() end
	end)
	spots = Kit.Choice(right, 48, SPOTS)
	spots:SetPoint("TOPLEFT", right, "TOPLEFT", 9, -99)
	update = Button(right, "Update spots", 107, 64, 99, function() Act(F.SetSpots, "Open spots updated.", pickedId, spots:Get()) end)
	close = Button(right, "Close listing", 108, 177, 99, function() Act(F.Close, "Listing closed.", pickedId) end)
	requests = Kit.List(right, WIDTH - LIST_W - 27, listHeight - 162, 24, RequestRow, RequestFill)
	requests:SetPoint("TOPLEFT", right, "TOPLEFT", 9, -132)
	requests.onSelect = Detail
	sendInvite = Button(right, "Invite selected", 133, 9, listHeight - 28, function()
		local item = requests:Selected()
		if item then Act(F.Invite, "Invitation requested in WoW. Update spots when the player joins.", pickedId, item.name) end
	end, "gold")

	local top = TOP + listHeight + 9
	Text(page, 14, "goldHi", WIDTH, 0, top):SetText("Post a group")
	title = Kit.Edit(page, 236, 22, "forming-title", "Activity (e.g. UBRS pre-BiS)", 40)
	title:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(top + 24))
	where = Kit.Edit(page, 238, 22, "forming-where", "Meet at (e.g. Theramore docks)", 30)
	where:SetPoint("LEFT", title, "RIGHT", 8, 0)
	postCategory = Kit.Choice(page, 136, TYPE)
	postCategory:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(top + 54))
	postRole = Kit.Choice(page, 103, ROLE)
	postRole:SetPoint("LEFT", postCategory, "RIGHT", 8, 0)
	Text(page, 11, "dim", 37, 260, top + 59):SetText("Spots")
	postSpots = Kit.Choice(page, 46, SPOTS)
	postSpots:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -(top + 54))
	Button(page, "Post to guild", 115, 354, top + 54, function()
		local id, why = F.Post(title:GetText(), where:GetText(), postCategory:Get(), postRole:Get(), postSpots:Get())
		if not id then Say(why) return end
		title:SetText("")
		where:SetText("")
		category:Set("")
		byRole:Set("")
		query:SetText("")
		Draw()
		groups:Select(id)
		Say("Posted to the guild board. No guild chat message was sent.")
	end, "gold")
	message = Text(page, 11, "dim", WIDTH, 0, top + 86)
end

ns.Hub.AddTab({ key = "forming", title = "Forming Now", section = "raids", order = 3, build = Build, refresh = Draw,
	about = "Find immediate guild groups for leveling, dungeons, PvP and roleplay.",
	tick = function()
		local tick = math.floor(ns.Uptime() / 5)
		if tick ~= lastTick then lastTick = tick Draw() end
	end })
ns.Listen("FORMING_CHANGED", function() ns.Hub.Refresh("forming") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("forming") end)
ns.Listen("NATIVE_GROUPS_CHANGED", function() ns.Hub.Refresh("forming") end)
