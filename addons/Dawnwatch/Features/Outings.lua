-- Dawnwatch: guild events. A guildmate posts something with a time ; others sign up as going, maybe or not, with
-- the role they would bring. (Group runs went in 0.31.0, the user : "remove dungeon runs, keep events" ; one an older
-- Dawnwatch still posts is not listed.) These are
-- Dawnwatch's own, kept between the guild's Dawnwatch users : nothing is written to the game's calendar.
-- (The game's own guild calendar events are listed beside them, read only, when the client hands them over.)
--
-- Times are moments on the realm's clock, so every guildmate sees an event at the right hour of their own day.
local ADDON, ns = ...

local Config, U, P, Store, Compat = ns.Config, ns.Util, ns.Protocol, ns.Store, ns.Compat

local Outings = ns.Part("Outings")

Outings.TYPES = { E = "Guild event" }
Outings.ANSWERS = { Y = "Going", M = "Maybe", N = "Not going" }
Outings.ROLES = { T = "Tank", H = "Healer", D = "Damage", ["-"] = "Any role" }
local LINGER = 2 * 3600   -- an outing stays on the list this long after its hour

local book = ns.Ledger.New({
	name = "outings", kind = "EV", scope = "E",
	fields = {
		{ "type", P.Enum(nil, "E", "G"), P.REQUIRED }, -- (G : a group run, from a Dawnwatch older than 0.31.0)
		{ "when", P.Int(1), P.REQUIRED },     -- the moment it starts
		{ "title", P.Text(48), P.REQUIRED },
		{ "place", P.Text(28) },
		{ "note", P.Text(80) },
	},
	closed = { "X" },                         -- cancelled
	life = 70 * 24 * 3600, keep = 6 * 3600, maxOwn = 6,
	answer = { kind = "ES", fields = { { "going", P.Enum(nil, "Y", "M", "N"), P.REQUIRED }, { "role", P.Enum("-", "-", "T", "H", "D") } } },
	ownerAnswers = true,                      -- whoever posts a run is usually on it
	alive = function(record, now) return now < record.when + LINGER end,
})
Outings.book = book

function Outings.Get(id) return book:Get(id) end
function Outings.IsMine(outing) return book:IsMine(outing) end
function Outings.IsOpen(outing) return book:IsOpen(outing) end

-- Upcoming first, soonest first ; with `past`, the cancelled and the over as well.
function Outings.List(past)
	local list = {}
	for _, outing in ipairs(book:List(nil, past)) do
		if Outings.TYPES[outing.type] then list[#list + 1] = outing end
	end
	local now = ns.Now()
	table.sort(list, function(a, b)
		local openA, openB = book:IsOpen(a, now), book:IsOpen(b, now)
		if openA ~= openB then return openA end
		if a.when ~= b.when then
			if openA then return a.when < b.when end
			return a.when > b.when
		end
		return a.id < b.id
	end)
	return list
end

-- Sign-ups by answer : { Y = { { who, role }, ... }, M = {...}, N = {...} }, and how many of each role are going.
function Outings.SignUps(outing)
	local out, roles = { Y = {}, M = {}, N = {} }, { T = 0, H = 0, D = 0, ["-"] = 0 }
	for _, answer in ipairs(book:Answers(outing)) do
		if out[answer.going] then
			table.insert(out[answer.going], { who = answer.who, role = answer.role or "-" })
			if answer.going == "Y" then roles[answer.role or "-"] = (roles[answer.role or "-"] or 0) + 1 end
		end
	end
	return out, roles
end

function Outings.MyAnswer(outing)
	return book:MyAnswer(outing)
end

-- Outings the player has not answered yet (and did not post).
function Outings.Unanswered()
	local count = 0
	for _, outing in ipairs(book:List()) do
		if Outings.TYPES[outing.type] and not book:IsMine(outing) and not book:MyAnswer(outing) then count = count + 1 end
	end
	return count
end

-- Post one. plan = { type, when, title, place, note }. Returns its id, or nil and why.
function Outings.Post(plan)
	local title = U.Clean(plan.title or "", 48)
	if title == "" then return nil, "Give it a name." end
	plan.type = plan.type or "E"
	if not Outings.TYPES[plan.type] then return nil, "Only guild events are posted here." end
	local when, now = tonumber(plan.when), ns.Now()
	if not when or when < now - 600 then return nil, "That time has passed." end
	if when > now + 60 * 24 * 3600 then return nil, "That is more than two months away." end
	return book:Create({ type = plan.type, when = math.floor(when), title = title, place = U.Clean(plan.place or "", 28), note = U.Clean(plan.note or "", 80) })
end

function Outings.Cancel(id)
	return book:Close(id, "X")
end

function Outings.SignUp(id, going, role)
	if not Outings.ANSWERS[going or ""] then return false, "Say going, maybe or not going." end
	return book:Answer(id, { going = going, role = Outings.ROLES[role or ""] and role or "-" })
end

------------------------------------------------------------------------------------------------------------
-- Telling the time. `date` and `time` are the game's ; they work in the player's own time zone.

-- "today 20:00", "tomorrow 19:30", "Sat 21 Nov 20:00"
function Outings.WhenText(when)
	if type(date) ~= "function" then return "" end
	local now = ns.Now()
	local day, today = date("%Y%m%d", when), date("%Y%m%d", now)
	local clock = date("%H:%M", when)
	if day == today then return "today " .. clock end
	if day == date("%Y%m%d", now + 86400) then return "tomorrow " .. clock end
	return date("%a %d %b ", when) .. clock
end

-- "in 3 h", "in 2 d", "started 20 min ago"
function Outings.UntilText(when)
	local left = when - ns.Now()
	if left >= 0 then return "in " .. U.Span(left) end
	return "started " .. U.Since(-left)
end

-- The moment `days` days from today at hour:minute of the player's own clock.
function Outings.Moment(days, hour, minute)
	local now = ns.Now()
	local parts = date("*t", now)
	if type(parts) ~= "table" then return now + days * 86400 end
	return time({ year = parts.year, month = parts.month, day = parts.day + days, hour = hour, min = minute or 0, sec = 0 })
end

-- The next fourteen days, for choosing one : { { 0, "Today" }, { 1, "Tomorrow" }, { 2, "Sunday 22 Nov" }, ... }
function Outings.Days()
	local out, now = { { 0, "Today" }, { 1, "Tomorrow" } }, ns.Now()
	for days = 2, 13 do out[#out + 1] = { days, date("%A %d %b", now + days * 86400) } end
	return out
end

------------------------------------------------------------------------------------------------------------
-- The game's own guild calendar, read only. Listed when the client hands it over ; signing up for those
-- happens in the game's calendar, not here.

function Outings.GameCalendar()
	local out = {}
	if not (C_Calendar and C_Calendar.GetNumGuildEvents and C_Calendar.GetGuildEventInfo) then return out end
	local count = Compat.Plain(Compat.Try(C_Calendar.GetNumGuildEvents))
	if type(count) ~= "number" then return out end
	for index = 1, math.min(count, 20) do
		local info = Compat.Try(C_Calendar.GetGuildEventInfo, index)
		if type(info) == "table" and not Compat.IsSecret(info) then
			local title = Compat.Plain(info.title)
			local month, day, hour, minute = Compat.Plain(info.month), Compat.Plain(info.monthDay), Compat.Plain(info.hour), Compat.Plain(info.minute)
			if type(title) == "string" and type(month) == "number" and type(day) == "number" then
				out[#out + 1] = { title = U.Clean(title, 48), month = month, day = day, hour = tonumber(hour) or 0, minute = tonumber(minute) or 0 }
			end
		end
	end
	return out
end

function Outings.Init()
	ns.Listen("OUTINGS_NEW", function(id)
		local outing = book:Get(id)
		if not outing or not Outings.TYPES[outing.type] or book:IsMine(outing) or not Store.Setting("eventNotice") then return end
		ns.Notify("news", outing.owner .. " posted a " .. string.lower(Outings.TYPES[outing.type]) .. ": " .. outing.title .. ", " .. Outings.WhenText(outing.when) .. ".  /dw events")
	end)
end

function Outings.Ready()
	-- ask the game for its calendar once ; it answers in its own time
	if C_Calendar and C_Calendar.OpenCalendar then Compat.Try(C_Calendar.OpenCalendar) end
end
