-- Dawnwatch: the Invites page (0.25.1), Guild section. Guildmates' requests to invite someone, the player's own, and
-- for whoever's rank can invite the button that opens the Add a Member window with the name (UI\InviteDialog.lua).
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local page, list, title, meta, words, said, state, inviteThem, decline, word, withdraw, whisper, rank

local STATE = { open = { "waiting for someone who can invite", "gold" }, invited = { "invitation sent", "goldHi" },
	declined = { "an officer said no", "bad" }, joined = { "in the guild", "good" }, withdrawn = { "withdrawn", "off" },
	lapsed = { "lapsed", "off" } }

local function Row(row)
	row.what = Kit.Text(row, 12, "text")
	row.what:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.what:SetWidth(250)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.age:SetWidth(80)
	row.who = Kit.Text(row, 10, "dim")
	row.who:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.who:SetWidth(160)
	row.state = Kit.Text(row, 10, "gold", "RIGHT")
	row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -21)
	row.state:SetWidth(190)
end

local function Fill(row, item)
	local record = item.record
	local key = ns.Invites.StateOf(record)
	row.what:SetText(record.who)
	row.age:SetText(U.Ago(ns.Now() - record.created))
	row.who:SetText("asked by " .. record.owner)
	row.state:SetText(STATE[key][1])
	Kit.Colour(row.state, STATE[key][2])
	Kit.Colour(row.what, ns.Invites.IsOpen(record) and key ~= "joined" and "text" or "off")
end

local function Selected()
	local chosen = list and list:Selected()
	return chosen and ns.Invites.Get(chosen.key) or nil
end

local function Draw()
	if not list then return end
	local items = {}
	for _, record in ipairs(ns.Invites.List(true)) do items[#items + 1] = { key = record.id, record = record } end
	table.sort(items, function(a, b)
		local openA, openB = ns.Invites.StateOf(a.record) == "open", ns.Invites.StateOf(b.record) == "open"
		if openA ~= openB then return openA end
		return a.record.created > b.record.created
	end)
	list:SetItems(items, ns.Guild() and (ns.Config.CLICK_INVITE and "Nobody is asking to invite anyone.\n\nAdd Member, at the bottom right of this window, invites a player or asks the guildmates who can."
		or "Nobody is asking to invite anyone.\n\nTo invite a player, type /ginvite Name in chat.") or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local can = ns.Invites.Can()
	if ns.Config.CLICK_INVITE then
		rank:SetText(can and "Your rank can invite: Invite Them opens the Add a Member window with the name; your click on Invite to Guild there sends the invitation."
			or "Your rank cannot invite. Add Member asks the guildmates who can; your requests show here, with their answers.")
	else
		rank:SetText(ns.InviteDialog.HowTo())
	end
	local record = Selected()
	for _, widget in ipairs({ meta, words, said, state }) do widget:SetShown(record ~= nil) end
	for _, widget in ipairs({ inviteThem, decline, word, withdraw, whisper }) do widget:Hide() end
	if not record then
		title:SetText("Pick a request")
		return
	end
	local mine, open = ns.Invites.IsMine(record), ns.Invites.IsOpen(record)
	local key = ns.Invites.StateOf(record)
	title:SetText(record.who)
	meta:SetText("Asked by " .. record.owner .. " " .. U.Since(ns.Now() - record.created) .. ".")
	words:SetText(record.note ~= "" and ("\"" .. record.note .. "\"") or "")
	local lines = {}
	for index, reply in ipairs(ns.Invites.Replies(record)) do
		if index > 4 then break end
		lines[#lines + 1] = reply.who .. " " .. ns.Invites.VERDICTS[reply.verdict] .. (reply.word ~= "" and (": \"" .. reply.word .. "\"") or "")
	end
	said:SetText(#lines > 0 and table.concat(lines, "\n") or "Nobody has answered yet.")
	state:SetText("This request is " .. STATE[key][1] .. ".")
	Kit.Colour(state, STATE[key][2])
	if open and key ~= "joined" then
		if not ns.Config.CLICK_INVITE then
			if can then rank:SetText(ns.InviteDialog.HowTo(record.who)) end
		elseif can then
			inviteThem:Show()
			inviteThem:SetLabel(ns.Invites.AskedThisSession(record.who) and "Invite Again" or "Invite Them")
		end
		if mine then
			withdraw:Show()
		elseif ns.Officers.Am() then
			decline:Show()
			word:Show()
		end
	end
	if not mine then
		whisper:Show()
		whisper:SetOn(ns.Roster.IsOnline(record.owner))
	end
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
	meta = Line(11, "dim", -32)
	words = Line(12, "text", -50)
	said = Line(11, "text", -72, 58)
	state = Line(12, "gold", -134)

	word = Kit.Edit(right, inner, 22, "invites-word", "a word with your no (optional)", 40)
	word:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -158)
	inviteThem = Kit.Button(right, "Invite Them", 130, 26, "gold")
	inviteThem:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -186)
	inviteThem:SetScript("OnClick", function()
		local record = Selected()
		if record then ns.InviteDialog.Open(record.who) end
	end)
	Kit.Tip(inviteThem, "Invite them", "Opens the Add a Member window with their name: your click on Invite to Guild there sends the invitation, and the asker is told.")
	decline = Kit.Button(right, "Say No", 90, 26, "plain")
	decline:SetPoint("LEFT", inviteThem, "RIGHT", 6, 0)
	decline:SetScript("OnClick", function()
		local record = Selected()
		if not record then return end
		local ok, why = ns.Invites.Decline(record.id, word:GetText())
		if not ok then return ns.Print(why) end
		word:SetText("")
	end)
	Kit.Tip(decline, "Say no", "For officers: tells the asker this one will not be invited, with your word.")
	withdraw = Kit.Button(right, "Withdraw Request", 140, 26, "plain")
	withdraw:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -186)
	withdraw:SetScript("OnClick", function()
		local record = Selected()
		if not record then return end
		local ok, why = ns.Invites.Withdraw(record.id)
		if not ok then ns.Print(why) end
	end)
	whisper = Kit.Button(right, "Whisper", 90, 26, "plain")
	whisper:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -186)
	whisper:SetScript("OnClick", function()
		local record = Selected()
		if record then ns.Roster.Whisper(record.owner, "About your request to invite " .. record.who .. ": ") end
	end)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -226)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Add a member")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -238)
	rank = Line(12, "text", -258, 44)
	local add = Kit.Button(right, "Add Member", 140, 28, "gold")
	add:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -308)
	add:SetScript("OnClick", function() ns.InviteDialog.Open() end)
	Kit.Tip(add, "Add a member", function() return ns.Invites.Tip() end)
	local hint = Line(11, "dim", -346, 44)
	hint:SetText("A request stays three days, and is done when the player joins. The same button is at the bottom right of this window on every page.")
	if not ns.Config.CLICK_INVITE then
		-- 0.43.1 : the button is off ; a request is answered when the game says "You have invited ..."
		add:Hide()
		hint:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -308)
		hint:SetText("A request stays three days. When you type /ginvite and the game says \"You have invited ...\", the request is marked as invited.")
	end
end

ns.Hub.AddTab({ key = "invites", title = "Invites", section = "recruiting", order = 5, build = Build, refresh = Draw,
	about = ns.Config.CLICK_INVITE and "Adding someone to the guild: invite them, or ask the guildmates whose rank can; everyone's requests."
		or "Adding someone to the guild: the /ginvite line to type, and guildmates' requests to invite someone.",
	tick = function() if list and (ns.Uptime() % 20) < 1 then Draw() end end,
	badge = function()
		local waiting = ns.Invites.Waiting()
		return waiting > 0 and waiting or nil
	end })
ns.Listen("INVITES_CHANGED", function(id, what)
	if what == "new" and list and id and ns.Invites.Get(id) then
		local shown = Selected()
		if not shown or not ns.Invites.IsOpen(shown) then list.selected = id end
	end
	ns.Hub.Refresh("invites")
end)
for _, signal in ipairs({ "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("invites") end)
end
