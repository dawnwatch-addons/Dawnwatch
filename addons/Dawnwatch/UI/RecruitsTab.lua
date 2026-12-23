-- Dawnwatch: the Recruits and Interview pages (0.18.0), for officers. Recruits : every recruit by where they stand,
-- check-ins due first, and the one picked in full. Interview : the guild's questions, put in a whisper to the
-- recruit one click at a time.
local ADDON, ns = ...

local U, Kit, Compat, RaidUI = ns.Util, ns.Kit, ns.Compat, ns.RaidUI
local C = Kit.C

local page, list, search, nameBox, right, parts, status
local inviteHow -- 0.43.1 : "/ginvite Name" while the Invite button is off
local title, statusChoice, who, roleChoice, boxes, trialText, trialButton, checkButton, flagsText, flagBox, notes, noteBox

local function Say(text, colour)
	status:SetText(text or "")
	Kit.Colour(status, colour or "dim")
end

local function Done(ok, why, said)
	if ok then Say(said or "Saved for the officers.", "good") else Say(why, "bad") end
end

local function Picked()
	local item = list and list:Selected()
	return item and item.sheet and ns.Recruits.Get(item.key) or nil
end

local function Day(at)
	return at and at > 0 and (Compat.DateText("%a %d %b", at) or "?") or "not set"
end

------------------------------------------------------------------------------------------------------------

local function RecruitRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
	row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -3)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -18)
	row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -18)
end

local function RecruitFill(row, item)
	if item.head then
		row.name:SetText(item.head)
		Kit.Colour(row.name, "gold")
		row.sub:SetText("")
		return
	end
	local fields = item.sheet.fields
	Kit.Colour(row.name, "text")
	row.name:SetText(U.ClassText(fields.class, fields.name) .. (fields.level > 0 and ("  |cff888888" .. fields.level .. "|r") or "") .. (#fields.flags > 0 and ("  |cff9a2a12" .. #fields.flags .. " red flag" .. (#fields.flags == 1 and "" or "s") .. "|r") or ""))
	local now = ns.Now()
	local sub
	if ns.Recruits.CheckInDue(fields, now) then sub = "|cff9a2a12check-in due|r"
	elseif ns.Recruits.TrialOver(fields, now) then sub = "|cff9a2a12trial ended: Member or Not a fit?|r"
	elseif fields.status == "T" then sub = "trial, ends " .. Day(ns.Recruits.TrialEnds(fields))
	else sub = "contacted " .. (fields.contacted > 0 and U.Since(now - fields.contacted) or "") .. (fields.recruiter ~= "" and (" by " .. fields.recruiter) or "") end
	row.sub:SetText(sub)
end

local function Draw()
	if not page then return end
	local text = U.Trim(search:GetText())
	local groups, due = {}, {}
	local now = ns.Now()
	for _, sheet in ipairs(ns.Recruits.List()) do
		local fields = sheet.fields
		local match = text == "" or U.Contains(fields.name, text) or U.Contains(fields.where, text) or U.Contains(fields.recruiter, text)
		if match then
			if ns.Recruits.CheckInDue(fields, now) or ns.Recruits.TrialOver(fields, now) then
				due[#due + 1] = sheet
			else
				groups[fields.status] = groups[fields.status] or {}
				table.insert(groups[fields.status], sheet)
			end
		end
	end
	local items = {}
	if #due > 0 then
		items[#items + 1] = { key = "head:due", head = "CHECK-INS AND TRIALS DUE  (" .. #due .. ")", still = true }
		for _, sheet in ipairs(due) do items[#items + 1] = { key = sheet.id, sheet = sheet } end
	end
	for _, key in ipairs(ns.Recruits.ORDER) do
		if groups[key] then
			items[#items + 1] = { key = "head:" .. key, head = string.upper(ns.Recruits.STATUS[key]) .. "  (" .. #groups[key] .. ")", still = true }
			for _, sheet in ipairs(groups[key]) do items[#items + 1] = { key = sheet.id, sheet = sheet } end
		end
	end
	list:SetItems(items, text == "" and "No recruits yet. Type a name above and Add, or target a player and Use Target." or "No recruit matches.")
	if not Picked() then
		for _, item in ipairs(items) do
			if item.sheet then
				list:Select(item.key)
				break
			end
		end
	end
	local sheet = Picked()
	for _, part in ipairs(parts) do part:SetShown(sheet ~= nil) end
	right.empty:SetShown(sheet == nil)
	if not sheet then return end
	local fields = sheet.fields
	if inviteHow then inviteHow:SetText("Invite: /ginvite " .. fields.name) end
	title:SetText(U.ClassText(fields.class, fields.name))
	statusChoice:Set(fields.status)
	who:SetText((fields.level > 0 and ("Level " .. fields.level .. " ") or "") .. (U.ClassName(fields.class) or "class not known") .. (fields.joined > 0 and ("   joined " .. Day(fields.joined)) or ""))
	roleChoice:Set(fields.role ~= "" and fields.role or "-")
	for key, box in pairs(boxes) do
		if not box:HasFocus() then box:SetText(tostring(fields[key] or "")) end
	end
	if fields.trial > 0 then
		trialText:SetText("Trial from " .. Day(fields.trial) .. ", check-in by " .. Day(ns.Recruits.CheckInBy(fields)) .. ", ends " .. Day(ns.Recruits.TrialEnds(fields))
			.. (fields.checked > 0 and ("   |cff1e7a1echecked in " .. Day(fields.checked) .. " by " .. fields.checkedBy .. "|r") or ""))
	else
		trialText:SetText("No trial yet. It starts by itself when they join the guild.")
	end
	trialButton:SetShown(fields.trial == 0)
	checkButton:SetShown(fields.trial > 0)
	checkButton:SetLabel(fields.checked > 0 and "Undo Check-in" or "Check-in Done")
	flagsText:SetText(#fields.flags > 0 and ("|cff9a2a12Red flags:|r " .. table.concat(fields.flags, ";  ")) or "No red flags.")
	local rows = {}
	for index = #fields.notes, 1, -1 do rows[#rows + 1] = { key = index, note = fields.notes[index], still = true } end
	notes:SetItems(rows, "No notes yet.")
end

local function Build(frame)
	page = frame
	parts = {}
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	nameBox = Kit.Edit(page, 150, 22, "recruit-name", "a recruit's name", 40)
	nameBox:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local function Add(text)
		local id, why = ns.Recruits.Add(text)
		if not id then return Say(why, "bad") end
		nameBox:SetText("")
		nameBox:ClearFocus()
		list:Select(id)
		Say(why == "already" and "Already on the list: their record is open." or "Added. Their record is open on the right.", "good")
		Draw()
	end
	nameBox.dwOnEnter = Add
	local add = Kit.Button(page, "Add", 50, 22, "gold")
	add:SetPoint("LEFT", nameBox, "RIGHT", 4, 0)
	add:SetScript("OnClick", function() Add(nameBox:GetText()) end)
	local target = Kit.Button(page, "Use Target", 64, 22, "plain")
	target:SetPoint("LEFT", add, "RIGHT", 4, 0)
	target:SetScript("OnClick", function()
		local name = Compat.TargetPlayer()
		if not name then return Say("Target the player first.", "bad") end
		Add(name)
	end)
	Kit.Tip(target, "Use my target", "Adds the player you are targeting, name spelled as the game spells it.")
	search = Kit.Edit(page, 270, 22, "recruit-search", "search recruits", 30)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -26)
	search.dwOnChange = function() Draw() end
	list = Kit.List(page, 270, height - 52 - 40, 34, RecruitRow, RecruitFill)
	ns.Hub.Grow(list, page, 0, 52, 270, height - 52 - 40, false, true)
	list.onSelect = function() Draw() end
	list.menuTitle = function(item) return item.sheet and item.sheet.fields.name end
	list.onMenu = function(item, entries)
		if not item.sheet then return end
		for _, key in ipairs(ns.Recruits.ORDER) do
			if key ~= item.sheet.fields.status then
				entries[#entries + 1] = { text = ns.Recruits.STATUS[key], func = function() Done(ns.Recruits.Set(item.key, { status = key })) end }
			end
		end
	end
	local privacy = Kit.Text(page, 10, "dim")
	privacy:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 2)
	privacy:SetWidth(266)
	privacy:SetHeight(34)
	privacy:SetWordWrap(true)
	privacy:SetText("Shown to officers only. Like all Dawnwatch messages, records go over the guild's addon channel.")

	right = Kit.Panel(page, C.panel)
	right:SetSize(width - 278, height)
	ns.Hub.Grow(right, page, 278, 0, width - 278, height, true, true)
	local inner = width - 278 - 20
	right.empty = Kit.Text(right, 12, "dim", "CENTER")
	right.empty:SetPoint("CENTER", right, "CENTER", 0, 0)
	right.empty:SetWidth(inner - 40)
	right.empty:SetWordWrap(true)
	right.empty:SetText("Add a recruit on the left: their record opens here.")
	local function Part(widget)
		parts[#parts + 1] = widget
		return widget
	end
	title = Part(Kit.Title(Kit.Text(right, 16, "goldHi"), 16))
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -9)
	local statuses = {}
	for _, key in ipairs(ns.Recruits.ORDER) do statuses[#statuses + 1] = { key, ns.Recruits.STATUS[key] } end
	statusChoice = Part(Kit.Choice(right, 130, statuses, function(value)
		local sheet = Picked()
		if sheet then Done(ns.Recruits.Set(sheet.id, { status = value })) end
	end))
	statusChoice:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -8)
	who = Part(Kit.Text(right, 11, "dim"))
	who:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -30)
	local look = Part(Kit.Button(right, "Look Up", 76, 20, "plain"))
	look:SetPoint("TOPRIGHT", right, "TOPRIGHT", -146, -8)
	look:SetScript("OnClick", function()
		local sheet = Picked()
		if sheet then Done(ns.Recruits.LookUp(sheet.id)) end
	end)
	Kit.Tip(look, "Look up", "Fills in class and level from your target, when your target is the recruit.")

	-- their details : a label and a box each ; Enter keeps it
	boxes = {}
	local function Field(key, label, x, y, w, letters)
		local text = Part(Kit.Text(right, 11, "text"))
		text:SetPoint("TOPLEFT", right, "TOPLEFT", x, y - 4)
		text:SetText(label)
		local box = Part(Kit.Edit(right, w, 20, "recruit-" .. key, "", letters))
		box:SetPoint("TOPLEFT", right, "TOPLEFT", x + 74, y)
		box.dwOnEnter = function(value)
			local sheet = Picked()
			if not sheet then return end
			local fields = { [key] = key == "days" and math.floor(tonumber(value) or ns.Recruits.TRIAL_DAYS) or U.Clean(value, letters) }
			Done(ns.Recruits.Set(sheet.id, fields))
		end
		boxes[key] = box
	end
	local half = math.floor(inner / 2)
	Field("spec", "Spec", 10, -50, half - 90, 24)
	Field("profs", "Professions", half + 10, -50, half - 84, 40)
	Field("zone", "Time zone", 10, -74, half - 90, 24)
	Field("where", "Found at", half + 10, -74, half - 84, 40)
	Field("recruiter", "Recruiter", 10, -98, half - 90, 40)
	Field("days", "Trial days", half + 10, -98, 40, 2)
	local roleLabel = Part(Kit.Text(right, 11, "text"))
	roleLabel:SetPoint("TOPLEFT", right, "TOPLEFT", half + 140, -102)
	roleLabel:SetText("Role")
	roleChoice = Part(Kit.Choice(right, 96, { { "-", "Not known" }, { "T", "Tank" }, { "H", "Healer" }, { "D", "Damage" } }, function(value)
		local sheet = Picked()
		if sheet then Done(ns.Recruits.Set(sheet.id, { role = value == "-" and "" or value })) end
	end))
	roleChoice:SetPoint("TOPLEFT", right, "TOPLEFT", half + 172, -98)

	trialText = Part(Kit.Text(right, 11, "text"))
	trialText:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -128)
	trialText:SetPoint("TOPRIGHT", right, "TOPRIGHT", -124, -128)
	trialText:SetWordWrap(true)
	trialText:SetHeight(26)
	trialButton = Part(Kit.Button(right, "Start Trial Today", 110, 22, "plain"))
	trialButton:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -126)
	trialButton:SetScript("OnClick", function()
		local sheet = Picked()
		if sheet then Done(ns.Recruits.Set(sheet.id, { status = "T", trial = ns.Now() })) end
	end)
	checkButton = Part(Kit.Button(right, "Check-in Done", 110, 22, "plain"))
	checkButton:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -126)
	checkButton:SetScript("OnClick", function()
		local sheet = Picked()
		if sheet then Done(ns.Recruits.CheckIn(sheet.id)) end
	end)
	Kit.Tip(checkButton, "Check-in done", "Marks the trial's check-in done today, by you. Click again to undo.")

	flagsText = Part(Kit.Text(right, 11, "text"))
	flagsText:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -160)
	flagsText:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -160)
	flagBox = Part(Kit.Edit(right, inner - 170, 20, "recruit-flag", "a red flag (Enter)", 60))
	flagBox:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -178)
	flagBox.dwOnEnter = function(value)
		local sheet = Picked()
		if not sheet then return end
		local ok, why = ns.Recruits.AddFlag(sheet.id, value)
		if ok then flagBox:SetText("") end
		Done(ok, why, "Red flag noted. With two or more, talk it over with another officer.")
	end
	local clearFlags = Part(Kit.Button(right, "Clear Flags", 90, 20, "plain"))
	clearFlags:SetPoint("LEFT", flagBox, "RIGHT", 6, 0)
	clearFlags:SetScript("OnClick", function()
		local sheet = Picked()
		if sheet then Done(ns.Recruits.Change(sheet.id, function(fields) fields.flags = {} end)) end
	end)
	Field("summary", "Interview", 10, -204, inner - 84, 200)

	local notesHead = Part(Kit.Heading(right, "Notes, newest first"))
	notesHead:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -232)
	notes = Part(Kit.List(right, inner, 100, 30, function(row)
		row.text = Kit.Text(row, 11, "text")
		row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -2)
		row.text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -2)
		row.by = Kit.Text(row, 10, "dim")
		row.by:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -16)
	end, function(row, item)
		row.text:SetText(item.note.text)
		row.by:SetText((Compat.DateText("%d %b %H:%M", item.note.at) or "") .. "  " .. item.note.by)
	end))
	Kit.Stretch(notes, right, 10, 248, 10, 60)
	noteBox = Part(Kit.Edit(right, inner - 90, 20, "recruit-note", "add a note: it keeps your name and the time", 160))
	noteBox:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 34)
	noteBox:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -94, 34)
	local addNote = Part(Kit.Button(right, "Add Note", 80, 20, "plain"))
	addNote:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -10, 34)
	local function Note()
		local sheet = Picked()
		if not sheet then return end
		local ok, why = ns.Recruits.AddNote(sheet.id, noteBox:GetText())
		if ok then noteBox:SetText("") noteBox:ClearFocus() end
		Done(ok, why, "Note added. Notes are never changed later, so none is lost.")
	end
	addNote:SetScript("OnClick", Note)
	noteBox.dwOnEnter = Note

	local function Action(label, w, fn, tip)
		local button = Part(Kit.Button(right, label, w, 22, "plain"))
		button:SetScript("OnClick", function()
			local sheet = Picked()
			if sheet then fn(sheet, button) end
		end)
		Kit.Tip(button, label, tip)
		return button
	end
	local whisper = Action("Whisper", 74, function(sheet) ns.Roster.Whisper(sheet.fields.name, "") end, "Opens a whisper to them. Nothing is sent until you press Enter.")
	whisper:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	local invite = whisper
	if ns.Config.CLICK_INVITE then
		invite = Action("Invite", 74, function(sheet) Done(ns.Recruits.Invite(sheet.id), nil, "Click Invite to Guild in the Add a Member window: the record says Invited then.") end,
			"Opens the Add a Member window with their name; your click on Invite to Guild there sends the invitation. They must be online.")
		invite:SetPoint("LEFT", whisper, "RIGHT", 6, 0)
	else
		-- 0.43.1 : the Invite button is off ; the record says Invited when the game answers a typed /ginvite
		inviteHow = Part(Kit.Text(right, 11, "gold"))
	end
	local export = Kit.Paste(right, inner, 120, "recruit-export", "")
	export:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 36)
	export:SetFrameLevel(right:GetFrameLevel() + 30)
	export:Hide()
	local copy = Action("Copy Record", 100, function(sheet, button)
		if export:IsShown() then
			export:Hide()
			button:SetLabel("Copy Record")
			return
		end
		export:SetText(ns.Recruits.Text(sheet))
		export:Show()
		export:Select()
		button:SetLabel("Done")
	end, "The whole record as text, to paste into Discord or a spreadsheet.")
	copy:SetPoint("LEFT", invite, "RIGHT", 6, 0)
	local remove = Action("Delete Record", 110, function(sheet, button)
		if not button.armed then
			button.armed = true
			button:SetLabel("Really Delete?")
			ns.After(5, function() button.armed = nil button:SetLabel("Delete Record") end)
			return
		end
		button.armed = nil
		button:SetLabel("Delete Record")
		local ok, why = ns.Recruits.Remove(sheet.id)
		if ok then list:Select(nil) end
		Done(ok, why, "Deleted for every officer.")
	end, "Removes the recruit and their notes for every officer. Click twice.")
	remove:SetStyle("danger")
	remove:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -10, 8)
	if inviteHow then
		-- between Copy Record and Delete Record
		inviteHow:SetPoint("LEFT", copy, "RIGHT", 10, 0)
		inviteHow:SetPoint("RIGHT", remove, "LEFT", -8, 0)
		inviteHow:SetWordWrap(false)
		local tip = CreateFrame("Frame", nil, right)
		tip:SetAllPoints(inviteHow)
		Part(tip)
		Kit.Tip(tip, "Inviting them", function() local sheet = Picked() return ns.InviteDialog.HowTo(sheet and sheet.fields.name) end)
	end

	-- what an action did : under the list, on the left
	status = Kit.Text(page, 11, "dim")
	status:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 36)
	status:SetWidth(268)
	status:SetHeight(28)
	status:SetWordWrap(true)
end

ns.Hub.AddTab({ key = "recruits", title = "Recruits", section = "recruiting", order = 3, build = Build, refresh = Draw,
	visible = function() return ns.Recruits.Am() end,
	badge = function()
		local due = ns.Recruits.Due()
		return due > 0 and tostring(due) or nil
	end })
for _, signal in ipairs({ "RECRUITS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("recruits") end)
end

------------------------------------------------------------------------------------------------------------
-- Interview

local talkPage, talkWho, questionList, askNote, newQuestion, newListen

local function Recruiting()
	local options = {}
	for _, sheet in ipairs(ns.Recruits.List()) do
		if sheet.fields.status ~= "M" and sheet.fields.status ~= "N" and sheet.fields.status ~= "L" then options[#options + 1] = { sheet.fields.name, sheet.fields.name } end
	end
	if #options == 0 then options[1] = { "", "No recruits to talk to" } end
	return options
end

local function DrawTalk()
	if not talkPage then return end
	local options = Recruiting()
	local keep = talkWho:Get()
	talkWho:SetOptions(options)
	local found = false
	for _, option in ipairs(options) do if option[1] == keep then found = true end end
	talkWho:Set(found and keep or options[1][1])
	local items = {}
	for index, question in ipairs(ns.Recruits.Questions()) do
		items[#items + 1] = { key = index, index = index, question = question, asked = ns.Recruits.Asked(talkWho:Get(), index) }
	end
	questionList:SetItems(items, "No questions. Write the guild's own below.")
end

local function BuildTalk(frame)
	talkPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local label = Kit.Text(frame, 12, "text")
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -4)
	label:SetText("Interviewing")
	talkWho = Kit.Choice(frame, 220, Recruiting(), function() DrawTalk() end)
	talkWho:SetPoint("TOPLEFT", frame, "TOPLEFT", 90, 0)
	local hint = Kit.Text(frame, 11, "dim")
	hint:SetPoint("LEFT", talkWho, "RIGHT", 12, 0)
	hint:SetWidth(width - 330)
	hint:SetText("Click a question: it goes into a whisper to them, sent only when you press Enter. A recruit who whispers you is picked here.")
	questionList = Kit.List(frame, width, height - 30 - 64, 36, function(row)
		row.text = Kit.Text(row, 12, "text")
		row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
		row.text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -90, -3)
		row.listen = Kit.Text(row, 10, "dim")
		row.listen:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
		row.listen:SetPoint("TOPRIGHT", row, "TOPRIGHT", -90, -19)
		row.asked = Kit.Text(row, 10, "good", "RIGHT")
		row.asked:SetPoint("RIGHT", row, "RIGHT", -6, 0)
		row.asked:SetWidth(84)
	end, function(row, item)
		row.text:SetText(item.index .. ". " .. item.question[1])
		row.listen:SetText(item.question[2] ~= "" and ("listen for: " .. item.question[2]) or "")
		row.asked:SetText(item.asked and ("asked " .. (Compat.DateText("%H:%M", item.asked) or "")) or "")
	end)
	ns.Hub.Grow(questionList, frame, 0, 30, width, height - 30 - 64, true, true)
	questionList.onSelect = function(item)
		questionList.selected = nil
		local ok, why = ns.Recruits.Ask(talkWho:Get(), item.index)
		askNote:SetText(ok and ("Question " .. item.index .. " is in a whisper to " .. talkWho:Get() .. ": press Enter to send it, or Escape.") or why)
		DrawTalk()
	end
	questionList.selectWord = function() return "Ask It" end
	questionList.menuTitle = function(item) return "Question " .. item.index end
	questionList.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Up", disabled = item.index == 1, func = function() ns.Recruits.MoveQuestion(item.index, -1) end }
		entries[#entries + 1] = { text = "Down", func = function() ns.Recruits.MoveQuestion(item.index, 1) end }
		entries[#entries + 1] = { text = "Remove It", func = function() ns.Recruits.RemoveQuestion(item.index) end }
	end
	newQuestion = Kit.Edit(frame, width - 380, 22, "interview-question", "a question of the guild's own", 120)
	newQuestion:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 30)
	newListen = Kit.Edit(frame, 220, 22, "interview-listen", "what to listen for", 60)
	newListen:SetPoint("LEFT", newQuestion, "RIGHT", 6, 0)
	local add = Kit.Button(frame, "Add Question", 140, 22, "plain")
	add:SetPoint("LEFT", newListen, "RIGHT", 6, 0)
	add:SetScript("OnClick", function()
		local ok, why = ns.Recruits.AddQuestion(newQuestion:GetText(), newListen:GetText())
		if ok then
			newQuestion:SetText("")
			newListen:SetText("")
		end
		askNote:SetText(ok and "Added for every officer." or why)
	end)
	askNote = Kit.Text(frame, 11, "dim")
	askNote:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 6)
	askNote:SetWidth(width - 4)
end

ns.Hub.AddTab({ key = "interview", title = "Interview", section = "recruiting", order = 4, build = BuildTalk, refresh = DrawTalk,
	visible = function() return ns.Recruits.Am() end })
ns.Listen("RECRUITS_CHANGED", function() ns.Hub.Refresh("interview") end)
ns.Listen("QUESTIONS_CHANGED", function() ns.Hub.Refresh("interview") end)
-- a recruit who whispers the player is picked on the Interview page
ns.OnEvent("CHAT_MSG_WHISPER", function(_, sender)
	if Compat.IsSecret(sender) or type(sender) ~= "string" or not talkWho or not ns.Recruits.Am() then return end
	local sheet = ns.Recruits.Find(U.Name(sender) or "")
	if sheet and sheet.fields.status ~= "M" then
		talkWho:Set(sheet.fields.name)
		ns.Hub.Refresh("interview")
	end
end)
