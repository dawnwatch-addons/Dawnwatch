-- Dawnwatch: recruiting (0.18.0), for officers. A record for each recruit, from the first whisper to member : who
-- they are, where they were found, who talks to them, where they stand, their trial and its check-in, red flags,
-- an interview summary, and notes that are only ever added (each with its writer and time). And the guild's own
-- interview questions.
--
-- Records are sheets (Features\Sheets.lua) only officers write. Like everything Dawnwatch sends they travel on the
-- guild's addon channel, which every guildmate's game receives ; Dawnwatch shows them to officers only. Notes two
-- officers add at once are both kept (the book merges them).
local ADDON, ns = ...

local U, P, Sheets, Compat = ns.Util, ns.Protocol, ns.Sheets, ns.Compat

local Recruits = ns.Part("Recruits")

Recruits.STATUS = { C = "Contacted", I = "Talking", V = "Invited", T = "Trial", M = "Member", N = "Not a fit", L = "Left" }
Recruits.ORDER = { "C", "I", "V", "T", "M", "N", "L" }
Recruits.TRIAL_DAYS = 14
Recruits.CHECK_IN = 7          -- days into a trial when an officer checks in with the recruit
local MOST_NOTES, MOST_FLAGS = 20, 6

local function NoteText(notes)
	local out = {}
	for index, note in ipairs(notes or {}) do out[index] = P.Esc(note.by) .. ":" .. U.Base36(note.at) .. ":" .. P.Esc(note.text) end
	return table.concat(out, ",")
end

local function ReadNotes(raw)
	local out = {}
	if type(raw) ~= "string" or raw == "" then return out end
	for _, item in ipairs(U.Split(raw, ",")) do
		local by, at, text = item:match("^([^:]+):([0-9a-z]+):([^:]*)$")
		at = U.FromBase36(at or "")
		if not by or not at or #out >= MOST_NOTES then return nil end
		out[#out + 1] = { by = U.Clean(P.Unesc(by), 40), at = at, text = U.Clean(P.Unesc(text), 160) }
	end
	return out
end

local function Encode(fields)
	return Sheets.Pack({
		{ "n", fields.name }, { "c", fields.class }, { "v", fields.level }, { "r", fields.role }, { "p", fields.spec }, { "f", fields.profs },
		{ "z", fields.zone }, { "w", fields.where }, { "b", fields.recruiter }, { "d", fields.contacted }, { "s", fields.status },
		{ "t", fields.trial }, { "l", fields.days }, { "k", fields.checked }, { "q", fields.checkedBy }, { "x", fields.flags or {} },
		{ "y", fields.summary }, { "o", NoteText(fields.notes), true }, { "j", fields.joined },
	})
end

local function Decode(text)
	local raw = Sheets.Unpack(text)
	local fields = { name = Sheets.Text(raw.n, 40), class = Sheets.Text(raw.c, 10), level = Sheets.Num(raw.v, 0, 99, 0), role = Sheets.Text(raw.r, 1),
		spec = Sheets.Text(raw.p, 24), profs = Sheets.Text(raw.f, 40), zone = Sheets.Text(raw.z, 24), where = Sheets.Text(raw.w, 40),
		recruiter = Sheets.Text(raw.b, 40), contacted = Sheets.Num(raw.d, 0, nil, 0), status = Sheets.Text(raw.s, 1), trial = Sheets.Num(raw.t, 0, nil, 0),
		days = Sheets.Num(raw.l, 0, 90, Recruits.TRIAL_DAYS), checked = Sheets.Num(raw.k, 0, nil, 0), checkedBy = Sheets.Text(raw.q, 40),
		flags = Sheets.List(raw.x, MOST_FLAGS, 60), summary = Sheets.Text(raw.y, 200), notes = ReadNotes(raw.o), joined = Sheets.Num(raw.j, 0, nil, 0) }
	if fields.name == "" or not Recruits.STATUS[fields.status] or not fields.notes then return nil end
	if fields.role ~= "" and not ns.Roster.ROLES[fields.role] then return nil end
	return fields
end

-- Notes only grow : what one revision has that the other lacks is kept.
local function Merge(fields, other)
	local have, grew = {}, false
	for _, note in ipairs(fields.notes) do have[note.by .. "\031" .. note.at .. "\031" .. note.text] = true end
	for _, note in ipairs(other.notes or {}) do
		local key = note.by .. "\031" .. note.at .. "\031" .. note.text
		if not have[key] and #fields.notes < MOST_NOTES then
			fields.notes[#fields.notes + 1] = { by = note.by, at = note.at, text = note.text }
			have[key] = true
			grew = true
		end
	end
	if grew then table.sort(fields.notes, function(a, b) return a.at < b.at end) end
	return fields, grew
end

local book = Sheets.New({
	name = "recruits", kind = "RC", scope = "Y", keep = 30 * 86400,
	editor = function(name) return ns.Officers.IsOfficer(name) end,
	encode = Encode, decode = Decode, merge = Merge,
})
Recruits.book = book

------------------------------------------------------------------------------------------------------------
-- Reading

function Recruits.Am()
	return ns.Officers.IsOfficer(ns.Me() or "")
end

function Recruits.Get(id)
	return book:Get(id)
end

function Recruits.List()
	local list = book:List()
	table.sort(list, function(a, b) return U.Fold(a.fields.name) < U.Fold(b.fields.name) end)
	return list
end

function Recruits.Find(name)
	local folded = U.Fold(U.Trim(name or ""))
	for _, sheet in ipairs(book:List()) do
		if U.Fold(sheet.fields.name) == folded then return sheet end
	end
	return nil
end

-- The day a trial's check-in is due, and the day the trial ends (0 : no trial).
function Recruits.CheckInBy(fields)
	if (fields.trial or 0) == 0 then return 0 end
	return fields.trial + Recruits.CHECK_IN * 86400
end

function Recruits.TrialEnds(fields)
	if (fields.trial or 0) == 0 then return 0 end
	return fields.trial + (fields.days or Recruits.TRIAL_DAYS) * 86400
end

function Recruits.CheckInDue(fields, now)
	return fields.status == "T" and fields.trial > 0 and fields.checked == 0 and (now or ns.Now()) >= Recruits.CheckInBy(fields)
end

function Recruits.TrialOver(fields, now)
	return fields.status == "T" and fields.trial > 0 and (now or ns.Now()) >= Recruits.TrialEnds(fields)
end

-- What waits for officers : check-ins due and trials over.
function Recruits.Due()
	if not Recruits.Am() then return 0 end
	local count, now = 0, ns.Now()
	for _, sheet in ipairs(book:List()) do
		if Recruits.CheckInDue(sheet.fields, now) or Recruits.TrialOver(sheet.fields, now) then count = count + 1 end
	end
	return count
end

-- The record as plain text, to copy out.
function Recruits.Text(sheet)
	local fields = sheet.fields
	local lines = { fields.name .. " - " .. Recruits.STATUS[fields.status] .. (fields.level > 0 and (", level " .. fields.level) or "") .. (fields.class ~= "" and (" " .. (U.ClassName(fields.class) or fields.class)) or "") }
	local function Add(label, value) if value and value ~= "" and value ~= 0 then lines[#lines + 1] = label .. ": " .. value end end
	Add("Role", fields.role ~= "" and ns.Roster.ROLES[fields.role] or "")
	Add("Spec", fields.spec)
	Add("Professions", fields.profs)
	Add("Time zone", fields.zone)
	Add("Found", fields.where)
	Add("Recruiter", fields.recruiter)
	Add("Contacted", fields.contacted > 0 and Compat.DateText("%d %b %Y", fields.contacted) or "")
	Add("Trial start", fields.trial > 0 and Compat.DateText("%d %b %Y", fields.trial) or "")
	Add("Red flags", table.concat(fields.flags, "; "))
	Add("Summary", fields.summary)
	for _, note in ipairs(fields.notes) do lines[#lines + 1] = (Compat.DateText("%d %b", note.at) or "") .. " " .. note.by .. ": " .. note.text end
	return table.concat(lines, "\n")
end

------------------------------------------------------------------------------------------------------------
-- Writing (officers)

function Recruits.Add(name)
	if not Recruits.Am() then return nil, "Only officers keep recruit records." end
	name = U.Clean(name or "", 40)
	if name == "" then return nil, "Type the recruit's name." end
	local had = Recruits.Find(name)
	if had then return had.id, "already" end
	return book:Write(nil, { name = name, class = "", level = 0, role = "", spec = "", profs = "", zone = "", where = "", recruiter = ns.Me(),
		contacted = ns.Now(), status = "C", trial = 0, days = Recruits.TRIAL_DAYS, checked = 0, checkedBy = "", flags = {}, summary = "", notes = {}, joined = 0 })
end

-- Change a record : `change(fields)` alters a copy (return a sentence to refuse).
function Recruits.Change(id, change)
	local sheet = book:Get(id)
	if not sheet then return false, "That record is gone." end
	local fields = U.Copy(sheet.fields)
	local why = change(fields)
	if why then return false, why end
	local done, problem = book:Write(id, fields)
	return done ~= nil, problem
end

function Recruits.Set(id, values)
	return Recruits.Change(id, function(fields)
		for key, value in pairs(values) do fields[key] = value end
		if values.status == "T" and fields.trial == 0 then fields.trial = ns.Now() end
		return nil
	end)
end

function Recruits.AddNote(id, text)
	text = U.Clean(text or "", 160)
	if text == "" then return false, "Type the note first." end
	return Recruits.Change(id, function(fields)
		if #fields.notes >= MOST_NOTES then return "A record keeps " .. MOST_NOTES .. " notes at most." end
		fields.notes[#fields.notes + 1] = { by = ns.Me(), at = ns.Now(), text = text }
		return nil
	end)
end

function Recruits.AddFlag(id, text)
	text = U.Clean(text or "", 60)
	if text == "" then return false, "Say what the red flag is." end
	return Recruits.Change(id, function(fields)
		if #fields.flags >= MOST_FLAGS then return "Six red flags is enough to decide." end
		fields.flags[#fields.flags + 1] = text
		return nil
	end)
end

function Recruits.RemoveFlag(id, index)
	return Recruits.Change(id, function(fields)
		table.remove(fields.flags, index)
		return nil
	end)
end

-- The trial's check-in done today by the player ; again : taken back.
function Recruits.CheckIn(id)
	return Recruits.Change(id, function(fields)
		if fields.trial == 0 then return "Start the trial first." end
		if fields.checked > 0 then fields.checked, fields.checkedBy = 0, "" else fields.checked, fields.checkedBy = ns.Now(), ns.Me() end
		return nil
	end)
end

function Recruits.Remove(id)
	if not Recruits.Am() then return false, "Only officers keep recruit records." end
	return book:Delete(id)
end

-- Fill in what the game says of the player's target, when it is the recruit.
function Recruits.LookUp(id)
	local sheet = book:Get(id)
	if not sheet then return false, "That record is gone." end
	local name, class, level = Compat.TargetPlayer()
	if not name then return false, "Target the recruit first (click them, or /target and their name)." end
	if U.Fold(name) ~= U.Fold(sheet.fields.name) and U.Fold(U.FirstName(name)) ~= U.Fold(sheet.fields.name) then return false, "Your target is " .. name .. ", not " .. sheet.fields.name .. "." end
	return Recruits.Set(id, { name = name, class = class or "", level = level or 0 })
end

-- Invite them : the Add a Member window with their name (UI\InviteDialog.lua), whose Invite button is the game's own
-- /ginvite run by the player's click. Until 0.25.1 this put a /ginvite line in the chat box, which this client refuses
-- to send once an addon has written it (KinFolk's author, docs\FINDINGS.md). The record says Invited once the game was
-- asked.
function Recruits.Invite(id)
	local sheet = book:Get(id)
	if not sheet then return false, "That record is gone." end
	if ns.Roster.Get(sheet.fields.name) then return false, sheet.fields.name .. " is in the guild already." end
	ns.InviteDialog.Open(sheet.fields.name, function()
		local now = book:Get(id)
		if now and (now.fields.status == "C" or now.fields.status == "I") then Recruits.Set(id, { status = "V" }) end
	end)
	return true
end

------------------------------------------------------------------------------------------------------------
-- The guild's interview questions : one sheet, "questions", officers write it

local QUESTIONS = {
	{ "What are you looking for in a guild?", "that it fits how we play" },
	{ "Which class and spec do you play most, and what else could you play?", "roles we are short of" },
	{ "Which evenings and hours are you usually on?", "our raid nights" },
	{ "Have you raided before? Which raids, and in what role?", "experience, honesty" },
	{ "Which professions do you have, and how far along?", "what the guild lacks" },
	{ "Were you in a guild before? Why did you leave?", "how they speak of others" },
}

local questions = Sheets.New({
	name = "questions", kind = "RQ", scope = "Z", word = true, keep = 30 * 86400,
	editor = function(name) return ns.Officers.IsOfficer(name) end,
	encode = function(fields)
		local list = {}
		for index, pair in ipairs(fields.list) do list[index] = pair end
		return Sheets.Pack({ { "q", Sheets.PairText(list), true } })
	end,
	decode = function(text)
		local raw = Sheets.Unpack(text)
		local list = Sheets.Pairs(raw.q, 20)
		for _, pair in ipairs(list) do
			if pair[1] == "" then return nil end
		end
		return { list = list }
	end,
})
Recruits.questions = questions

function Recruits.Questions()
	local sheet = questions:Get("questions")
	if sheet then return sheet.fields.list end
	local out = {}
	for index, pair in ipairs(QUESTIONS) do out[index] = { pair[1], pair[2] } end
	return out
end

local function WriteQuestions(list)
	if not Recruits.Am() then return false, "Only officers change the questions." end
	local done, why = questions:Write("questions", { list = list })
	return done ~= nil, why
end

function Recruits.AddQuestion(text, listen)
	text = U.Clean(text or "", 120)
	if text == "" then return false, "Type the question." end
	local list = U.Copy(Recruits.Questions())
	if #list >= 20 then return false, "Twenty questions is the most." end
	list[#list + 1] = { text, U.Clean(listen or "", 60) }
	return WriteQuestions(list)
end

function Recruits.RemoveQuestion(index)
	local list = U.Copy(Recruits.Questions())
	table.remove(list, index)
	return WriteQuestions(list)
end

function Recruits.MoveQuestion(index, step)
	local list = U.Copy(Recruits.Questions())
	local to = index + step
	if to < 1 or to > #list then return false end
	list[index], list[to] = list[to], list[index]
	return WriteQuestions(list)
end

-- Put a question in a whisper to the recruit (sent only with the player's Enter). Remembered as asked here.
local asked = {}
function Recruits.Ask(name, index)
	local question = Recruits.Questions()[index]
	if not question or not name or name == "" then return false, "Pick a recruit first." end
	local member = ns.Roster.Get(name)
	if not Compat.DraftWhisper(member and member.raw or name, question[1]) then return false, "Could not open a whisper. Copy the question by hand." end
	asked[name] = asked[name] or {}
	asked[name][index] = ns.Now()
	return true
end

function Recruits.Asked(name, index)
	return asked[name or ""] and asked[name][index] or nil
end

------------------------------------------------------------------------------------------------------------
-- A recruit joins the guild : their record moves to Trial (a check-in a week later), by itself

local toldJoined = {}            -- record id -> true : this officer was told of that recruit's joining

-- Every officer is told, whichever of them moved the record (two can notice the roster at once).
local function TellJoined(sheet)
	if toldJoined[sheet.id] then return end
	toldJoined[sheet.id] = true
	ns.Notify("news", sheet.fields.name .. " joined the guild: their recruit record is on Trial now, with a check-in in " .. Recruits.CHECK_IN .. " days. /dw recruits")
end

local function Joined()
	if not Recruits.Am() then return end
	local now = ns.Now()
	for _, sheet in ipairs(book:List()) do
		local fields = sheet.fields
		if (fields.status == "C" or fields.status == "I" or fields.status == "V") and ns.Roster.Find(fields.name) then
			local found = ns.Roster.Find(fields.name)
			Recruits.Set(sheet.id, { status = "T", trial = now, joined = now, name = found.name, class = found.class or fields.class, level = found.level or fields.level })
			TellJoined(sheet)
		elseif fields.status == "T" and (fields.joined or 0) > 0 and now - fields.joined < 3600 then
			TellJoined(sheet) -- another officer moved it first
		end
	end
end

function Recruits.Describe()
	return #book:List() .. " recruit records" .. (Recruits.Am() and "" or " (officers only)")
end

function Recruits.Ready()
	ns.Listen("ROSTER_CHANGED", function() ns.After(ns.Random(1, 5), Joined) end)
	ns.Listen("RECRUITS_CHANGED", function() ns.After(1, Joined) end)
end
