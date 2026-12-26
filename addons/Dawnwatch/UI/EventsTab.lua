-- Dawnwatch: the Events page. What is coming up on the left (guild events, soonest first ; group runs went in 0.31.0) ;
-- on the right the selected one with who is going in which role, the sign-up buttons, and the box to post one.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

local page, list, title, meta, words, going, maybe, role, yes, perhaps, no, cancel, whisper
local name, day, clock, place, note, post

local function Row(row)
	row.kind = Kit.Text(row, 10, "gold")
	row.kind:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.kind:SetWidth(120)
	row.when = Kit.Text(row, 10, "goldHi", "RIGHT")
	row.when:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.when:SetWidth(150)
	row.title = Kit.Text(row, 12, "text")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
	row.title:SetWidth(232)
	row.count = Kit.Text(row, 10, "dim", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -21)
	row.count:SetWidth(100)
end

local function Fill(row, entry)
	if entry.game then
		row.kind:SetText("GAME CALENDAR")
		Kit.Colour(row.kind, "dim")
		row.when:SetText(string.format("%d/%d %02d:%02d", entry.game.month, entry.game.day, entry.game.hour, entry.game.minute))
		row.title:SetText(entry.game.title)
		Kit.Colour(row.title, "text")
		row.count:SetText("")
		return
	end
	local outing = entry.outing
	local open = ns.Outings.IsOpen(outing)
	row.kind:SetText(outing.status == "X" and "CANCELLED" or string.upper(ns.Outings.TYPES[outing.type] or "?"))
	Kit.Colour(row.kind, not open and "off" or (outing.type == "E" and "goldHi" or "good"))
	row.when:SetText(ns.Outings.WhenText(outing.when))
	row.title:SetText(outing.title)
	Kit.Colour(row.title, open and "text" or "off")
	local signed = ns.Outings.SignUps(outing)
	local mine = ns.Outings.MyAnswer(outing)
	row.count:SetText(#signed.Y .. " going" .. (mine and "" or (open and not ns.Outings.IsMine(outing) and ", you?" or "")))
end

local function Selected()
	local picked = list:Selected()
	local outing = picked and picked.outing and ns.Outings.Get(picked.key) or nil
	if outing and not ns.Outings.TYPES[outing.type] then outing = nil end -- (a group run from an older Dawnwatch)
	return outing, picked and picked.game or nil
end

local function Names(people)
	local out = {}
	for _, person in ipairs(people) do
		local member = ns.Roster.Get(person.who)
		out[#out + 1] = U.ClassText(member and member.class, person.who) .. (person.role ~= "-" and (" |cffa89c8c(" .. ns.Outings.ROLES[person.role] .. ")|r") or "")
	end
	return table.concat(out, ", ")
end

local function Draw()
	local items = {}
	for _, outing in ipairs(ns.Outings.List(true)) do items[#items + 1] = { key = outing.id, outing = outing } end
	for index, event in ipairs(ns.Outings.GameCalendar()) do items[#items + 1] = { key = "game:" .. index, game = event } end
	list:SetItems(items, ns.Guild() and "Nothing is planned.\n\nPost a guild event on the right." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local outing, game = Selected()
	for _, widget in ipairs({ role, yes, perhaps, no, cancel, whisper }) do widget:Hide() end
	if game then
		title:SetText(game.title)
		meta:SetText("From the game's own guild calendar.")
		words:SetText("Sign up for this one in the game's calendar. Dawnwatch only lists it.")
		going:SetText("")
		maybe:SetText("")
	elseif not outing then
		title:SetText("Pick an event")
		meta:SetText("")
		words:SetText("")
		going:SetText("")
		maybe:SetText("")
	else
		local open, mine = ns.Outings.IsOpen(outing), ns.Outings.IsMine(outing)
		title:SetText(outing.title)
		meta:SetText(ns.Outings.TYPES[outing.type] .. " by " .. outing.owner .. ". " .. ns.Outings.WhenText(outing.when) .. " (" .. ns.Outings.UntilText(outing.when) .. ")"
			.. (outing.status == "X" and ". Cancelled." or ""))
		local said = {}
		if outing.place ~= "" then said[#said + 1] = "Where: " .. outing.place .. "." end
		if outing.note ~= "" then said[#said + 1] = outing.note end
		words:SetText(table.concat(said, "  "))
		local signed, roles = ns.Outings.SignUps(outing)
		going:SetText("|cffc9a24bGOING (" .. #signed.Y .. ")  |r" .. (#signed.Y > 0
			and ("Tank " .. roles.T .. ", Healer " .. roles.H .. ", Damage " .. roles.D .. (roles["-"] > 0 and (", any " .. roles["-"]) or "") .. "\n" .. Names(signed.Y))
			or "Nobody yet."))
		maybe:SetText((#signed.M > 0 and ("|cffc9a24bMAYBE (" .. #signed.M .. ")  |r" .. Names(signed.M)) or "")
			.. (#signed.N > 0 and ((#signed.M > 0 and "\n" or "") .. "|cffc9a24bNOT GOING  |r" .. #signed.N) or ""))
		if open then
			local answer = ns.Outings.MyAnswer(outing)
			role:Show()
			yes:Show()
			perhaps:Show()
			no:Show()
			if answer and answer.role then role:Set(answer.role) end
			yes:SetStyle(answer and answer.going == "Y" and "crimson" or "gold")
			perhaps:SetStyle(answer and answer.going == "M" and "crimson" or "plain")
			no:SetStyle(answer and answer.going == "N" and "crimson" or "plain")
			cancel:SetShown(mine)
			whisper:SetShown(not mine)
			whisper:SetOn(ns.Roster.IsOnline(outing.owner))
		end
	end
	post:SetOn(ns.Guild() ~= nil)
end

local function SignUp(answer)
	local outing = Selected()
	if not outing then return end
	local ok, why = ns.Outings.SignUp(outing.id, answer, role:Get())
	if not ok then ns.Print(why) end
end

-- "20", "20:30", "2030", "8.30" -> hour, minute ; nothing for anything else
local function Clock(text)
	local hour, minute = U.Trim(text):match("^(%d%d?)[:%.]?(%d%d)$")
	if not hour then hour, minute = U.Trim(text):match("^(%d%d?)$"), "0" end
	hour, minute = tonumber(hour), tonumber(minute)
	if not hour or hour > 23 or minute > 59 then return nil end
	return hour, minute
end

local function Post()
	local hour, minute = Clock(clock:GetText())
	if not hour then return ns.Print("Give the time as hours and minutes of your own clock, like 20:00.") end
	local id, why = ns.Outings.Post({ type = "E", when = ns.Outings.Moment(day:Get(), hour, minute), title = name:GetText(),
		place = place:GetText(), note = note:GetText() })
	if not id then return ns.Print(why) end
	name:SetText("")
	place:SetText("")
	note:SetText("")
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
	words = Line(12, "text", -50, 30)
	going = Line(12, "text", -84, 46)
	maybe = Line(11, "dim", -132, 30)

	role = Kit.Choice(right, 110, { { "-", "Any role" }, { "T", "Tank" }, { "H", "Healer" }, { "D", "Damage" } })
	role:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -168)
	Kit.Tip(role, "Your role", "The role you would bring. Pick it, then say whether you are going.")
	yes = Kit.Button(right, "Going", 80, 24, "gold")
	yes:SetPoint("LEFT", role, "RIGHT", 6, 0)
	yes:SetScript("OnClick", function() SignUp("Y") end)
	perhaps = Kit.Button(right, "Maybe", 70, 24, "plain")
	perhaps:SetPoint("LEFT", yes, "RIGHT", 4, 0)
	perhaps:SetScript("OnClick", function() SignUp("M") end)
	no = Kit.Button(right, "Not Going", 86, 24, "plain")
	no:SetPoint("LEFT", perhaps, "RIGHT", 4, 0)
	no:SetScript("OnClick", function() SignUp("N") end)
	cancel = Kit.Button(right, "Cancel It", 86, 24, "danger")
	cancel:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -8)
	cancel:SetScript("OnClick", function()
		local outing = Selected()
		if not outing then return end
		local ok, why = ns.Outings.Cancel(outing.id)
		if not ok then ns.Print(why) end
	end)
	whisper = Kit.Button(right, "Whisper", 86, 24, "plain")
	whisper:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -8)
	whisper:SetScript("OnClick", function()
		local outing = Selected()
		if outing then ns.Roster.Whisper(outing.owner, "About " .. outing.title .. ": ") end
	end)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -204)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Post a guild event")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -216)
	name = Kit.Edit(right, inner, 22, "event-title", "what it is", 48)
	name:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -234)
	day = Kit.Choice(right, 180, ns.Outings.Days())
	day:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -262)
	clock = Kit.Edit(right, 80, 22, "event-time", "20:00", 5)
	clock:SetPoint("LEFT", day, "RIGHT", 6, 0)
	place = Kit.Edit(right, inner - 272, 22, "event-place", "where to meet", 28)
	place:SetPoint("LEFT", clock, "RIGHT", 6, 0)
	note = Kit.Edit(right, inner, 22, "event-note", "a word about it: what to bring, who is needed", 80)
	note:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -290)
	note.dwOnEnter = Post
	post = Kit.Button(right, "Post to Guild", 140, 28, "gold")
	post:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -322)
	post:SetScript("OnClick", Post)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", post, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(inner)
	hint:SetHeight(40)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("The time is your own clock's; each guildmate sees it in theirs. These are Dawnwatch's own events: nothing is written to the game's calendar.")
end

ns.Hub.AddTab({ key = "events", title = "Events", section = "raids", order = 1, build = Build, refresh = Draw,
	tick = function() if list and (ns.Uptime() % 30) < 1 then Draw() end end,
	badge = function()
		local waiting = ns.Outings.Unanswered()
		return waiting > 0 and waiting or nil
	end })
ns.Listen("OUTINGS_CHANGED", function(id, what)
	-- something new, while the page shows nothing or something that is over : turn to the new one
	if what == "new" and list then
		local shown = Selected()
		if not shown or not ns.Outings.IsOpen(shown) then list.selected = id end
	end
	ns.Hub.Refresh("events")
end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("events") end)
ns.OnEvent("CALENDAR_UPDATE_EVENT_LIST", function() ns.Hub.Refresh("events") end)
