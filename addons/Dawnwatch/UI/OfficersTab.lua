-- Dawnwatch: the Officers page. Shown in the sidebar to officers only. Who counts as an officer (the Guild
-- Master decides), the guild's profile, and notices to the whole guild.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

local page, who, rankChoice, pollChoice, masterNote, motto, about, link, list, withdraw, title, body

local function Row(row)
	row.title = Kit.Text(row, 12, "text")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.title:SetWidth(360)
	row.by = Kit.Text(row, 10, "dim")
	row.by:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -20)
	row.by:SetWidth(360)
end

local function Fill(row, entry)
	row.title:SetText(entry.notice.title)
	row.by:SetText(entry.notice.owner .. ", " .. U.Since(ns.Now() - entry.notice.created) .. (entry.notice.body ~= "" and ("  -  " .. entry.notice.body) or ""))
end

local function Draw()
	local Officers = ns.Officers
	local master = Officers.AmMaster()
	who:SetText("Officers are: " .. Officers.Describe() .. ".")
	local ranks = {}
	for _, rank in ipairs(Officers.Ranks()) do ranks[#ranks + 1] = { rank.index, "Down to: " .. rank.name } end
	if #ranks == 0 then ranks[1] = { Officers.Threshold(), "Down to rank " .. Officers.Threshold() } end
	rankChoice:SetOptions(ranks)
	rankChoice:Set(Officers.Threshold())
	pollChoice:Set(Officers.PollsBy())
	rankChoice:SetOn(master)
	pollChoice:SetOn(master)
	masterNote:SetText(master and "You are the Guild Master: these two are yours to set." or "Only the Guild Master changes these two.")

	local profile = Officers.Profile()
	if not motto:HasFocus() and not about:HasFocus() and not link:HasFocus() then
		motto:SetText(profile.motto or "")
		about:SetText(profile.about or "")
		link:SetText(profile.link or "")
	end

	local items = {}
	for _, notice in ipairs(Officers.Notices()) do items[#items + 1] = { key = notice.id, notice = notice } end
	list:SetItems(items, "No notice is standing.")
	local picked = list:Selected()
	withdraw:SetOn(picked ~= nil and Officers.notices:IsMine(picked.notice))
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local half = math.floor((width - 8) / 2)

	local left = Kit.Panel(page, C.panel)
	left:SetSize(half, height)
	left:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local inner = half - 20
	local head = Kit.Heading(left, "Who is an officer")
	head:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -10)
	who = Kit.Text(left, 12, "text")
	who:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -28)
	who:SetWidth(inner)
	rankChoice = Kit.Choice(left, 220, { { 1, "Down to rank 1" } }, function(value)
		local ok, why = ns.Officers.Configure({ officerRank = value })
		if not ok then ns.Print(why) end
	end)
	rankChoice:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -50)
	Kit.Tip(rankChoice, "Officer ranks", "Everyone from the Guild Master down to this rank is an officer in Dawnwatch. It goes by the rank's place in the guild, so renaming a rank changes nothing.")
	pollChoice = Kit.Choice(left, 220, { { "A", "Polls: anyone may start one" }, { "O", "Polls: officers only" } }, function(value)
		local ok, why = ns.Officers.Configure({ pollsBy = value })
		if not ok then ns.Print(why) end
	end)
	pollChoice:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -78)
	masterNote = Kit.Text(left, 11, "dim")
	masterNote:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -106)
	masterNote:SetWidth(inner)

	local profileHead = Kit.Heading(left, "Guild profile")
	profileHead:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -136)
	motto = Kit.Edit(left, inner, 22, "guild-motto", "the guild's motto", 60)
	motto:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -154)
	about = Kit.Edit(left, inner, 22, "guild-about", "about the guild, in a line or two", 160)
	about:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -182)
	link = Kit.Edit(left, inner, 22, "guild-link", "a link for members, such as the Discord invite", 80)
	link:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -210)
	local save = Kit.Button(left, "Save Profile", 130, 26, "gold")
	save:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -240)
	save:SetScript("OnClick", function()
		local ok, why = ns.Officers.WriteProfile({ motto = motto:GetText(), about = about:GetText(), link = link:GetText() })
		motto:ClearFocus()
		about:ClearFocus()
		link:ClearFocus()
		ns.Print(ok and "The guild's profile is saved and on its way to everyone." or why)
	end)
	local note = Kit.Text(left, 11, "dim")
	note:SetPoint("TOPLEFT", save, "BOTTOMLEFT", 0, -8)
	note:SetWidth(inner)
	note:SetHeight(44)
	note:SetWordWrap(true)
	note:SetJustifyV("TOP")
	note:SetText("The profile shows on every member's Home page. Everything on this page can be read by the whole guild: put nothing private in it.")

	local right = Kit.Panel(page, C.panel)
	right:SetSize(half, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", half + 8, 0)
	ns.Hub.Grow(left, page, 0, 0, half, height, false, true)
	ns.Hub.Grow(right, page, half + 8, 0, half, height, true, true)
	local noticeHead = Kit.Heading(right, "Notices to the guild")
	noticeHead:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	list = Kit.List(right, inner, 150, 38, Row, Fill)
	list:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	list.onSelect = Draw
	withdraw = Kit.Button(right, "Withdraw Notice", 140, 24, "plain")
	withdraw:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -6)
	withdraw:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		local ok, why = ns.Officers.WithdrawNotice(picked.key)
		if not ok then ns.Print(why) end
	end)
	Kit.Tip(withdraw, "Withdraw", "Takes your own notice down for everyone. A notice also comes down by itself after two weeks.")
	local writeHead = Kit.Heading(right, "Write a notice")
	writeHead:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -226)
	title = Kit.Edit(right, inner, 22, "notice-title", "title", 48)
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -244)
	body = Kit.Edit(right, inner, 22, "notice-body", "what the guild should know (one line, 160 letters)", 160)
	body:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -272)
	local post = Kit.Button(right, "Post Notice", 130, 26, "gold")
	post:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -302)
	post:SetScript("OnClick", function()
		local id, why = ns.Officers.PostNotice(title:GetText(), body:GetText())
		if not id then return ns.Print(why) end
		title:SetText("")
		body:SetText("")
		Draw()
	end)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", post, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(inner)
	hint:SetHeight(44)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("A notice shows first on the Board and on Home, marked as from the officers, for two weeks. Each officer may have three standing.")
end

ns.Hub.AddTab({ key = "officers", title = "Notices & Profile", was = "Officers", wasIn = "0.47.0", section = "officers", order = 1, build = Build, refresh = Draw,
	visible = function() return ns.Officers.Am() end })
ns.Listen("OFFICERS_CHANGED", function() ns.Hub.Refresh("officers") end)
ns.Listen("NOTICES_CHANGED", function() ns.Hub.Refresh("officers") end)
