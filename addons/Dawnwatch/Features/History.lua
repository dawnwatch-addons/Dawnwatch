-- Dawnwatch: the guild's history of its members (0.36.0), for the officers' Promotions page and Guild History page.
-- Who joined when and who invited them, every change of rank and who made it, who left or was removed and by whom ;
-- and what this computer saw each member do for the guild : backup they rode to, crafts they took on, events they
-- signed up for, posts.
--
-- The game's guild log says the first part (GetGuildEventInfo : invite, join, promote, demote, remove, quit, with the
-- two names and the time elapsed, to the hour), but holds only its latest events : what it says is kept here, so it
-- is not lost when the log moves on. KinFolk's own record on this computer (an officer's KinFolk, read and never
-- written : Bridges.KinFolkHistory) adds the weeks before Dawnwatch looked. An officer's import of KinFolk shares the
-- inviter and the latest rank changes with every officer (Paths.KinOf), read here when asked for.
--
-- Kept per guild (Store.GuildPart("history")), by whole name, on this computer only :
--   j  joins          { { a = at, s }, ... }                              at most 4, oldest first
--   v  invitations    { { a, b = who invited, s }, ... }                  at most 4
--   r  rank changes   { { a, t = the rank given, u = up, b = by, s }, ... } at most 12
--   l  departures     { { a, h = "q" left | "r" removed, b = by, s }, ... } at most 4
--   d  what they did  { { a, k = kind, i = what it was }, ... }            at most 60, for History.DEEDS_DAYS
--   s  where it is known from : "g" the game's guild log, "k" KinFolk
-- A rank change nobody is named for, among History.RESHUFFLE members or more within ten minutes, is the guild's ranks
-- being reordered (KinFolk records every member's index moving), not a promotion : it is not kept.
local ADDON, ns = ...

local U, Store, Compat = ns.Util, ns.Store, ns.Compat

local History = ns.Part("History")

local DAY = 86400
History.KEEP_DAYS = 400       -- a former member's history is kept this long after the last thing in it
History.DEEDS_DAYS = 120      -- what a member did is kept this long
History.SAME = 2 * DAY        -- the same event told twice (the log and KinFolk, or the log twice) within this long is one
History.MOST = { j = 4, v = 4, r = 12, l = 4, d = 60 }
History.RESHUFFLE = 8
History.BATCH = 4             -- an officer giving this many members the same kind of change at once : a batch, said so
History.MOST_MEMBERS = 2000

-- What a member did, as History.Deeds counts it : { kind = { one, many } }
History.DEED_WORDS = {
	ride = { "rode to a call for backup", "rode to %d calls for backup" },
	call = { "called for backup once", "called for backup %d times" },
	craft = { "made a craft someone asked for", "made %d crafts others asked for" },
	host = { "put up a guild event", "put up %d guild events" },
	event = { "signed up for a guild event", "signed up for %d guild events" },
	post = { "posted on the board", "posted on the board %d times" },
}
History.DEED_ORDER = { "ride", "call", "craft", "host", "event", "post" }

local book    -- whole name -> record
local events  -- every event kept, newest first ; built when first asked for after a change

local function Changed()
	events = nil
	ns.Fire("HISTORY_CHANGED")
end

local function Record(name, make)
	if not book or type(name) ~= "string" or name == "" then return nil end
	local record = book[name]
	if not record and make then
		record = {}
		book[name] = record
	end
	return record
end

local MATCH = {
	j = function() return true end,
	v = function(old, new) return old.b == nil or new.b == nil or old.b == new.b end,
	r = function(old, new) return old.u == new.u and U.Fold(old.t or "") == U.Fold(new.t or "") end,
	l = function(old, new) return old.h == new.h end,
	d = function(old, new) return old.k == new.k and old.i == new.i end,
}

-- Keep one event in a member's history, unless it is there already (the same within `slack`) : then only fill in
-- who did it, where that was not known. true when anything changed.
local function Keep(name, field, item, slack)
	if type(item.a) ~= "number" then return false end
	local record = Record(name, true)
	if not record then return false end
	if type(record[field]) ~= "table" then record[field] = {} end
	local list = record[field]
	for _, old in ipairs(list) do
		if type(old) == "table" and type(old.a) == "number" and math.abs(old.a - item.a) <= slack and MATCH[field](old, item) then
			if item.b and not old.b then
				old.b = item.b
				return true
			end
			return false
		end
	end
	list[#list + 1] = item
	table.sort(list, function(x, y) return x.a < y.a end)
	while #list > History.MOST[field] do table.remove(list, 1) end
	return true
end

------------------------------------------------------------------------------------------------------------
-- The game's guild log

-- Take what the game's guild log holds and is not kept yet. Returns how many events were added, or nil when this
-- client has no such log.
function History.ReadLog()
	if not book then return 0 end
	local log = Compat.GuildLog()
	if not log then return nil end
	local now, added = ns.Now(), 0
	for _, event in ipairs(log) do
		-- told to the hour : the middle of that hour ; months and years are rounder still
		local at = now - event.ago - 1800
		local slack = History.SAME + ((event.months or 0) * 3 + (event.years or 0) * 6) * DAY
		local kind, done = event.kind, false
		if kind == "join" and event.who then
			done = Keep(event.who, "j", { a = at, s = "g" }, slack)
		elseif kind == "invite" and event.who and event.whom then
			done = Keep(event.whom, "v", { a = at, b = event.who, s = "g" }, slack)
		elseif (kind == "promote" or kind == "demote") and event.whom and event.rank then
			done = Keep(event.whom, "r", { a = at, t = event.rank, u = kind == "promote", b = event.who, s = "g" }, slack)
		elseif kind == "remove" and event.whom then
			done = Keep(event.whom, "l", { a = at, h = "r", b = event.who, s = "g" }, slack)
		elseif kind == "quit" and event.who then
			done = Keep(event.who, "l", { a = at, h = "q", s = "g" }, slack)
		end
		if done then added = added + 1 end
	end
	if added > 0 then Changed() end
	return added
end

------------------------------------------------------------------------------------------------------------
-- KinFolk's record on this computer

-- Take what KinFolk recorded (joins, inviters, rank changes, departures, former members too). Returns how many events
-- were added, or nil when there is no KinFolk record here.
function History.FromKinFolk()
	if not book then return 0 end
	local list = ns.Bridges.KinFolkHistory()
	if not list then return nil end
	-- rank changes nobody is named for, counted by ten minutes : the guild's ranks reordered
	local buckets = {}
	for _, item in ipairs(list) do
		for _, change in ipairs(item.ranks) do
			if not change.by then
				local key = math.floor(change.at / 600)
				buckets[key] = (buckets[key] or 0) + 1
			end
		end
	end
	local function Reordered(at)
		local key = math.floor(at / 600)
		return (buckets[key - 1] or 0) + (buckets[key] or 0) + (buckets[key + 1] or 0) >= History.RESHUFFLE
	end
	local added = 0
	local function Count(done) if done then added = added + 1 end end
	for _, item in ipairs(list) do
		if item.joined and item.joinHow ~= "t" then Count(Keep(item.name, "j", { a = item.joined, s = "k" }, History.SAME)) end
		-- KinFolk does not keep when the invitation was : it was made just before the join
		if item.invitedBy then
			local record = Record(item.name, false)
			local at = item.joined or (record and record.j and record.j[#record.j] and record.j[#record.j].a)
			if at then Count(Keep(item.name, "v", { a = at - 60, b = item.invitedBy, s = "k" }, History.SAME)) end
		end
		for _, change in ipairs(item.ranks) do
			if change.by or not Reordered(change.at) then
				Count(Keep(item.name, "r", { a = change.at, t = change.to, u = change.up, b = change.by, s = "k" }, History.SAME))
			end
		end
		if item.left then Count(Keep(item.name, "l", { a = item.left.at, h = item.left.how, b = item.left.by, s = "k" }, History.SAME)) end
	end
	if added > 0 then Changed() end
	return added
end

------------------------------------------------------------------------------------------------------------
-- What this computer saw members do

local function Deed(name, kind, id, at)
	if type(name) ~= "string" or type(id) ~= "string" or type(at) ~= "number" then return false end
	if ns.Now() - at > History.DEEDS_DAYS * DAY then return false end
	return Keep(name, "d", { a = at, k = kind, i = id:sub(1, 32) }, History.DEEDS_DAYS * DAY)
end

local function Look(fn)
	if not book then return end
	local ok, added = pcall(fn)
	if ok and added and added > 0 then Changed() end
end

local function LookRally()
	local added = 0
	for _, call in ipairs(ns.Rally.List()) do
		if type(call.id) == "string" then
			if Deed(call.owner, "call", call.id, call.created) then added = added + 1 end
			for name, response in pairs(call.resp or {}) do
				if type(response) == "table" and response.riding and Deed(name, "ride", call.id, response.at or call.created) then added = added + 1 end
			end
		end
	end
	return added
end

local function LookRequests()
	local added = 0
	for _, request in ipairs(ns.Requests.book:List(nil, true)) do
		if request.status == "D" and type(request.id) == "string" then
			for _, name in ipairs(ns.Requests.Takers(request)) do
				if name ~= request.owner and Deed(name, "craft", request.id, request.closedAt or request.created) then added = added + 1 end
			end
		end
	end
	return added
end

local function LookOutings()
	local added = 0
	for _, outing in ipairs(ns.Outings.List(true)) do
		if type(outing.id) == "string" then
			if Deed(outing.owner, "host", outing.id, outing.created) then added = added + 1 end
			for _, answer in ipairs(ns.Outings.SignUps(outing).Y) do
				if answer.who ~= outing.owner and Deed(answer.who, "event", outing.id, outing.when or outing.created) then added = added + 1 end
			end
		end
	end
	return added
end

local function LookBoard()
	local added = 0
	for _, post in ipairs(ns.Board.List({ closed = true })) do
		if type(post.id) == "string" and Deed(post.owner, "post", post.id, post.created) then added = added + 1 end
	end
	return added
end

------------------------------------------------------------------------------------------------------------
-- What is asked of it

-- A member's history : { joined (this stay), firstJoined, invitedBy, invitedAt, ranks = { { at, to, up, by }, ...
-- newest first }, left = { { at, how, by }, ... } (oldest first), back (they left and came back), from = "g" | "k" }.
-- What an officer's import of KinFolk shared fills in what is not known here.
function History.Of(name)
	local out = { ranks = {}, left = {} }
	local record = Record(name, false) or {}
	local joins = record.j or {}
	if joins[1] then
		out.firstJoined, out.joined, out.from = joins[1].a, joins[#joins].a, joins[#joins].s
	end
	for _, gone in ipairs(record.l or {}) do
		out.left[#out.left + 1] = { at = gone.a, how = gone.h, by = gone.b }
	end
	local last = out.left[#out.left]
	out.back = last ~= nil and out.joined ~= nil and out.joined > last.at
	-- the invitation that led to this stay : the last before the join, else the last there is
	local invites = record.v or {}
	for _, invite in ipairs(invites) do
		if invite.b and (not out.joined or invite.a <= out.joined + 3600) then out.invitedBy, out.invitedAt = invite.b, invite.a end
	end
	if not out.invitedBy and invites[#invites] then out.invitedBy, out.invitedAt = invites[#invites].b, invites[#invites].a end
	for index = #(record.r or {}), 1, -1 do
		local change = record.r[index]
		out.ranks[#out.ranks + 1] = { at = change.a, to = change.t, up = change.u, by = change.b }
	end
	-- what an officer's import shared
	local kin = ns.Paths and ns.Paths.KinOf(name)
	if kin then
		if not out.invitedBy and kin.invitedBy then out.invitedBy = kin.invitedBy end
		for _, change in ipairs(kin.changes or {}) do
			local known = false
			for _, mine in ipairs(out.ranks) do
				if math.abs(mine.at - change.at) <= History.SAME and U.Fold(mine.to or "") == U.Fold(change.to or "") then
					known = true
					if not mine.by then mine.by = change.by end
				end
			end
			if not known then out.ranks[#out.ranks + 1] = { at = change.at, to = change.to, up = change.up, by = change.by } end
		end
		table.sort(out.ranks, function(a, b) return a.at > b.at end)
	end
	return out
end

-- The first time the member is known to have joined, and how it is known : "log" (the game's guild log) or
-- "kinfolk" ; nil when neither says.
function History.FirstJoined(name)
	local record = Record(name, false)
	local first = record and record.j and record.j[1]
	if not first then return nil end
	return first.a, first.s == "k" and "kinfolk" or "log"
end

-- Every event kept, newest first : { at, kind = "join" | "invite" | "promote" | "demote" | "remove" | "quit",
-- who (the member), by, rank }.
function History.Events()
	if events then return events end
	events = {}
	for name, record in pairs(book or {}) do
		if type(record) == "table" then
			for _, join in ipairs(record.j or {}) do events[#events + 1] = { at = join.a, kind = "join", who = name } end
			for _, invite in ipairs(record.v or {}) do events[#events + 1] = { at = invite.a, kind = "invite", who = name, by = invite.b } end
			for _, change in ipairs(record.r or {}) do
				events[#events + 1] = { at = change.a, kind = change.u and "promote" or "demote", who = name, by = change.b, rank = change.t }
			end
			for _, gone in ipairs(record.l or {}) do
				events[#events + 1] = { at = gone.a, kind = gone.h == "r" and "remove" or "quit", who = name, by = gone.b }
			end
		end
	end
	-- in the same hour (the log tells no closer), what comes later in a member's story first : left, a rank, joined, invited
	local LATER = { quit = 1, remove = 1, promote = 2, demote = 2, join = 3, invite = 4 }
	table.sort(events, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		if a.who ~= b.who then return a.who < b.who end
		return LATER[a.kind] < LATER[b.kind]
	end)
	return events
end

-- How many other members the same officer gave the same kind of change within ten minutes of this one (a change of
-- History.Of's ranks), or 0. KinFolk showed batches of up to 27 demotions at once : a rank handed to many together is
-- not a word about one of them.
function History.Together(name, change)
	if type(change) ~= "table" or not change.by or not change.at then return 0 end
	local kind, count = change.up and "promote" or "demote", 0
	for _, event in ipairs(History.Events()) do
		if event.at < change.at - 600 then break end
		if event.at <= change.at + 600 and event.kind == kind and event.by == change.by and event.who ~= name then count = count + 1 end
	end
	return count
end

-- Whom a member invited, the latest first : { { name, at, here (in the roster now) }, ... }.
function History.Invited(name)
	local out = {}
	for member, record in pairs(book or {}) do
		local invite = type(record) == "table" and History.Of(member)
		if invite and invite.invitedBy == name then
			out[#out + 1] = { name = member, at = invite.invitedAt or invite.joined or 0, here = ns.Roster.Get(member) ~= nil }
		end
	end
	table.sort(out, function(a, b) return a.at > b.at end)
	return out
end

-- Who brought members in since `since` : { { name, invited, here }, ... }, the most first.
function History.Recruiters(since)
	local by = {}
	for member, record in pairs(book or {}) do
		if type(record) == "table" then
			local of = History.Of(member)
			local at = of.invitedAt or of.joined
			if of.invitedBy and at and at >= (since or 0) then
				local entry = by[of.invitedBy] or { name = of.invitedBy, invited = 0, here = 0 }
				by[of.invitedBy] = entry
				entry.invited = entry.invited + 1
				if ns.Roster.Get(member) then entry.here = entry.here + 1 end
			end
		end
	end
	local out = {}
	for _, entry in pairs(by) do out[#out + 1] = entry end
	table.sort(out, function(a, b)
		if a.invited ~= b.invited then return a.invited > b.invited end
		return a.name < b.name
	end)
	return out
end

-- What this computer saw a member do in the last `days` : { kind = count }, and the whole count.
function History.Deeds(name, days)
	local record = Record(name, false)
	local out, total, from = {}, 0, ns.Now() - (days or 30) * DAY
	for _, deed in ipairs(record and record.d or {}) do
		if deed.a >= from and History.DEED_WORDS[deed.k] then
			out[deed.k] = (out[deed.k] or 0) + 1
			total = total + 1
		end
	end
	return out, total
end

-- The same in words : { "rode to 3 calls for backup", ... }, in History.DEED_ORDER.
function History.DeedWords(name, days)
	local counts = History.Deeds(name, days)
	local out = {}
	for _, kind in ipairs(History.DEED_ORDER) do
		local count = counts[kind]
		if count then out[#out + 1] = count == 1 and History.DEED_WORDS[kind][1] or string.format(History.DEED_WORDS[kind][2], count) end
	end
	return out
end

-- How many members' histories are kept, and how many events in all.
function History.Size()
	local members = 0
	for _ in pairs(book or {}) do members = members + 1 end
	return members, #History.Events()
end

------------------------------------------------------------------------------------------------------------

-- Forget the histories of members long gone, and deeds too old to count.
local function Prune()
	if not book then return end
	local now, count, oldest = ns.Now(), 0, {}
	for name, record in pairs(book) do
		if type(name) ~= "string" or type(record) ~= "table" then
			book[name] = nil
		else
			if record.d then
				for index = #record.d, 1, -1 do
					local deed = record.d[index]
					if type(deed) ~= "table" or type(deed.a) ~= "number" or now - deed.a > History.DEEDS_DAYS * DAY then table.remove(record.d, index) end
				end
				if #record.d == 0 then record.d = nil end
			end
			local latest = 0
			for _, field in ipairs({ "j", "v", "r", "l", "d" }) do
				for _, item in ipairs(record[field] or {}) do
					if type(item) == "table" and type(item.a) == "number" and item.a > latest then latest = item.a end
				end
			end
			if latest == 0 or (now - latest > History.KEEP_DAYS * DAY and not ns.Roster.Get(name)) then
				book[name] = nil
			else
				count = count + 1
				oldest[#oldest + 1] = { name = name, at = latest }
			end
		end
	end
	if count > History.MOST_MEMBERS then
		table.sort(oldest, function(a, b) return a.at < b.at end)
		for index = 1, count - History.MOST_MEMBERS do book[oldest[index].name] = nil end
	end
end

local function Bind()
	book = Store.GuildPart("history")
	events = nil
	History.ReadLog()
	Look(LookRally)
	Look(LookRequests)
	Look(LookOutings)
	Look(LookBoard)
	ns.Fire("HISTORY_CHANGED")
end

local kinRead, pruned = false, false

function History.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", function()
		kinRead, pruned = false, false
		Bind()
	end)
	ns.OnEvent("GUILD_EVENT_LOG_UPDATE", function() History.ReadLog() end)
	-- once a session, when the roster is read : what is too old is forgotten (only then is it known who is still in
	-- the guild), and KinFolk's record is taken
	ns.Listen("ROSTER_READ", function()
		if not book then return end
		if not pruned and #ns.Roster.List() > 0 then
			pruned = true
			Prune()
		end
		if not kinRead then
			kinRead = true
			History.FromKinFolk()
		end
	end)
	ns.Listen("RALLY_CHANGED", function() Look(LookRally) end)
	ns.Listen("RALLY_RESPONSE", function() Look(LookRally) end)
	ns.Listen("REQUESTS_CHANGED", function() Look(LookRequests) end)
	ns.Listen("OUTINGS_CHANGED", function() Look(LookOutings) end)
	ns.Listen("BOARD_CHANGED", function() Look(LookBoard) end)
end
