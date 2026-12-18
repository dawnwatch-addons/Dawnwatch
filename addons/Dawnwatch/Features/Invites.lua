-- Dawnwatch: adding members to the guild (0.25.1). The user, 2026-12-03: "also need a way to invite guild members in
-- the interface, with an add member button thats easily visible to all members on the bottom right of the window".
--
-- Whether a player may invite is the guild's rank setting ; the game says it for the player (CanGuildInvite). One who
-- may is given the line to send : /ginvite and the name (UI\InviteDialog.lua : this client refuses a guild invite to
-- addon code, and since 0.40.0 it is known to refuse /ginvite run from a macro too, so the player types or pastes it
-- in chat ; the game's answer marks it sent). One who may not asks those who may : an invite request, a
-- record of the guild's (Features\Ledger.lua), on the bell and the Invites page of everyone whose rank can invite. A
-- request is done when the roster shows the player in the guild ; its writer closes it then.
local ADDON, ns = ...

local Config, U, Store, Compat = ns.Config, ns.Util, ns.Store, ns.Compat
local P = ns.Protocol

local Invites = ns.Part("Invites")

-- What an answer says : "I" I sent the invitation (anyone : no client can tell another's rank setting, and it is
-- only a word, the request is done when the roster shows the player) ; "N" not this one (officers' word only).
Invites.VERDICTS = { I = "sent the invitation", N = "said no" }

local book = ns.Ledger.New({
	name = "invites", kind = "IR", scope = "I",
	fields = { { "who", P.Text(48), P.REQUIRED }, { "note", P.Text(60) } },
	closed = { "D", "X" },                     -- in the guild now ; withdrawn
	life = Config.INVITE_LIFE, keep = 86400, maxOwn = 5,
	answer = { kind = "IA", fields = { { "verdict", P.Enum(nil, "I", "N"), P.REQUIRED }, { "word", P.Text(40) } } },
})
Invites.book = book

local asked = {}  -- folded name -> true : the player clicked Invite for them this session

-- May the player's rank invite ? When the client will not say, yes : the game decides at the click.
function Invites.Can()
	if not ns.Guild() then return false end
	local can = Compat.CanInvite()
	if can == nil then return true end
	return can
end

-- A name as typed : "/ginvite" before it left out, spaces tidied, at most 48 letters ; "" when there is none.
function Invites.Clean(text)
	text = U.Clean(text or "", 60)
	if U.Fold(text:sub(1, 8)) == "/ginvite" then text = U.Trim(text:sub(9)) end
	return U.Letters(text, 48)
end

-- Is that player in the guild (whatever the capitals) ?
function Invites.InGuild(name)
	return name ~= nil and name ~= "" and (name == ns.Me() or ns.Roster.Find(name) ~= nil)
end

-- Names for the Add a Member box (0.40.0 ; the user, 2026-12-17 : "we should add autocomplete to that window").
-- Players who are not in the guild and whose first name, surname or whole name starts with what is typed : the
-- target, those guildmates asked to have invited, the officers' recruits not in yet, the players /who found without
-- a guild (Prospects), then the game's own (online, known to it, in no guild of the player's : Compat.InviteNames).
-- { { name, detail }, ... }, each name once, at most `count` (6). With nothing typed : all but the game's.
local CLASS_WORDS = { WARRIOR = "warrior", PALADIN = "paladin", HUNTER = "hunter", ROGUE = "rogue", PRIEST = "priest",
	SHAMAN = "shaman", MAGE = "mage", WARLOCK = "warlock", DRUID = "druid" }

function Invites.Suggest(text, count)
	count = count or 6
	local typed = U.Fold(Invites.Clean(text))
	local out, seen = {}, {}
	local function Fits(name)
		if typed == "" then return true end
		local folded = U.Fold(name)
		if folded:sub(1, #typed) == typed then return true end
		for word in folded:gmatch("%S+") do
			if word:sub(1, #typed) == typed then return true end
		end
		return false
	end
	local function Add(name, detail)
		name = Invites.Clean(name)
		local key = U.Fold(name)
		if #out >= count or name == "" or seen[key] or Invites.InGuild(name) or not Fits(name) then return end
		seen[key] = true
		out[#out + 1] = { name = name, detail = detail or "" }
	end
	local target = Compat.TargetPlayer()
	if target then Add(target, "your target") end
	for _, record in ipairs(book:List()) do
		if book:IsOpen(record) then Add(record.who, "asked by " .. U.FirstName(record.owner or "")) end
	end
	if ns.Recruits and ns.Recruits.List then
		for _, sheet in ipairs(ns.Recruits.List()) do
			local status = sheet.fields and sheet.fields.status
			if status == "C" or status == "I" or status == "V" then Add(sheet.fields.name, status == "V" and "recruit, invited before" or "recruit") end
		end
	end
	if ns.Prospects and ns.Prospects.List then
		for _, entry in ipairs(ns.Prospects.List("all")) do
			local parts = {}
			if (entry.level or 0) > 0 then parts[#parts + 1] = "level " .. entry.level .. (CLASS_WORDS[entry.class] and (" " .. CLASS_WORDS[entry.class]) or "") end
			if entry.zone and entry.zone ~= "" then parts[#parts + 1] = entry.zone end
			Add(entry.name, #parts > 0 and table.concat(parts, ", ") or "found by /who")
		end
	end
	if typed ~= "" then
		for _, name in ipairs(Compat.InviteNames(Invites.Clean(text), count)) do Add(name, "online, known to the game") end
	end
	return out
end

function Invites.Get(id) return book:Get(id) end
function Invites.IsMine(record) return book:IsMine(record) end
function Invites.IsOpen(record) return book:IsOpen(record) end
function Invites.List(withClosed) return book:List(nil, withClosed) end

-- The answers that count, newest first : { { who, verdict, word, rev }, ... }.
function Invites.Replies(record)
	local out = {}
	for _, answer in ipairs(book:Answers(record)) do
		if answer.verdict == "I" or (answer.verdict == "N" and ns.Officers.IsOfficer(answer.who)) then out[#out + 1] = answer end
	end
	table.sort(out, function(a, b)
		if a.rev ~= b.rev then return a.rev > b.rev end
		return a.who < b.who
	end)
	return out
end

-- "joined", "withdrawn", "lapsed", or (open) "invited" / "declined" by the newest answer, or "open". The answer too.
function Invites.StateOf(record)
	if record.status == "D" or Invites.InGuild(record.who) then return "joined" end
	if record.status == "X" then return "withdrawn" end
	if not book:IsOpen(record) then return "lapsed" end
	local last = Invites.Replies(record)[1]
	if not last then return "open" end
	return last.verdict == "I" and "invited" or "declined", last
end

-- The open request for that player, anyone's.
function Invites.For(name)
	local wanted = U.Fold(Invites.Clean(name))
	for _, record in ipairs(book:List()) do
		if book:IsOpen(record) and U.Fold(record.who) == wanted then return record end
	end
	return nil
end

-- Ask those who can invite. Returns the request's id, or nil and why.
function Invites.Ask(name, note)
	if not ns.Guild() then return nil, "You are not in a guild." end
	name = Invites.Clean(name)
	if name == "" then return nil, "Type the name of the player to invite: first name and surname." end
	if Invites.InGuild(name) then return nil, name .. " is in the guild already." end
	local open = Invites.For(name)
	if open then return nil, (book:IsMine(open) and "You have" or (open.owner .. " has")) .. " asked for " .. open.who .. " already." end
	return book:Create({ who = name, note = U.Clean(note or "", 60) })
end

-- The game was asked to invite that player, by the player's click on the Invite button. A request for them is
-- answered "sent", so that the asker and the others who can invite know.
function Invites.Invited(name)
	name = Invites.Clean(name)
	if name == "" then return end
	asked[U.Fold(name)] = true
	local record = Invites.For(name)
	if record and not book:IsMine(record) then book:Answer(record.id, { verdict = "I", word = "" }) end
	ns.Fire("INVITES_CHANGED", record and record.id, "invited")
end

function Invites.AskedThisSession(name)
	return asked[U.Fold(Invites.Clean(name))] == true
end

-- An officer's no.
function Invites.Decline(id, word)
	if not ns.Officers.Am() then return false, "Only officers can turn a request down." end
	return book:Answer(id, { verdict = "N", word = U.Clean(word or "", 40) })
end

function Invites.Withdraw(id) return book:Close(id, "X") end

-- Requests waiting for someone who can invite : open, not the player's own, not answered yet. 0 for a player who
-- cannot invite.
function Invites.Waiting()
	if not Invites.Can() then return 0 end
	local count = 0
	for _, record in ipairs(book:List()) do
		if not book:IsMine(record) and Invites.StateOf(record) == "open" then count = count + 1 end
	end
	return count
end

-- The Add Member button's tooltip.
function Invites.Tip()
	local lines = {}
	if Invites.Can() then
		lines[1] = "Invite a player to the guild: type their name, or have them targeted, and click Invite to Guild."
		local waiting = Invites.Waiting()
		if waiting > 0 then
			lines[#lines + 1] = { waiting .. (waiting == 1 and " guildmate asks" or " guildmates ask") .. " you to invite someone: right click.", "goldHi" }
		end
	else
		lines[1] = "Your rank cannot invite. Dawnwatch asks the guildmates who can: it is on their bell."
	end
	lines[#lines + 1] = { "Right click: the invite requests.", "dim" }
	return lines
end

------------------------------------------------------------------------------------------------------------
-- On the bell, for whoever can invite (Settings, Notices : Of invite requests)

local function Words(count) return count .. (count == 1 and " invite request waits" or " invite requests wait") end

local function Recount()
	local Notices = ns.Notices
	if not Notices or not Notices.Get("invites") then return end
	local count = Invites.Waiting()
	if count == 0 or not Store.Setting("remindInvites") then Notices.Remove("invites") else Notices.Reword("invites", Words(count)) end
end

local function Remind(id)
	local record = book:Get(id)
	if not record or book:IsMine(record) or not Store.Setting("remindInvites") or not Invites.Can() or not ns.Notices then return end
	local count = Invites.Waiting()
	if count == 0 then return end
	ns.Notices.Tell({ key = "invites", kind = "invites", text = Words(count), open = function() ns.Hub.Open("invites") end }, "invites")
end

-- The writer's own requests close when the player is in the guild.
local function Settle()
	for _, record in ipairs(book:List()) do
		if book:IsMine(record) and book:IsOpen(record) and Invites.InGuild(record.who) then book:Close(record.id, "D") end
	end
end

function Invites.Login()
	ns.Listen("INVITES_NEW", Remind)
	ns.Listen("INVITES_CHANGED", Recount)
	ns.Listen("ROSTER_CHANGED", function()
		Settle()
		Recount()
	end)
	ns.Listen("INVITES_ANSWERED", function(id, who)
		local record = book:Get(id)
		if not record then return end
		local state, last = Invites.StateOf(record)
		if last and last.who == who then
			ns.Notify("asks", who .. " " .. Invites.VERDICTS[last.verdict] .. ": " .. record.who .. (last.word ~= "" and (" (\"" .. last.word .. "\")") or "") .. ".  /dw invites")
		end
	end)
end

-- "may invite: yes ; requests: 2 open, 1 waiting for you"
function Invites.Describe()
	local open = 0
	for _, record in ipairs(book:List()) do
		if book:IsOpen(record) then open = open + 1 end
	end
	local can = Compat.CanInvite()
	return "may invite: " .. (can == nil and "the game does not say" or (can and "yes" or "no")) .. "; requests: " .. open .. " open, "
		.. Invites.Waiting() .. " waiting for you"
end
