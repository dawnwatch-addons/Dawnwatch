-- Dawnwatch: ledgers. Several features are the same thing underneath : a guildmate writes a record (a crafting
-- request, an event, a poll), the guild sees it, others answer it (I'll make it, I'm going, my vote), and its
-- writer closes it. A ledger is that, once, with the rules every such thing must keep :
--
--   * a record belongs to the name inside its id, and is only taken from the sender of that name ;
--   * an answer belongs to its sender, and is recorded under the name the game gave ;
--   * every change carries a revision that only grows : older or equal ones are ignored, whatever order
--     messages arrive in ; a closed record stays closed ;
--   * an answer that arrives before its record waits for it ;
--   * someone who logs in asks once ; writers repeat their open records and answerers their answers, each
--     after a short random wait and not twice within a few seconds ;
--   * what is loaded from disk is checked, and what is not sound is dropped.
--
-- A feature describes its ledger and gets the rest :
--   local requests = ns.Ledger.New({
--       name = "requests",                       -- its table in the guild's saved data ; signal REQUESTS_CHANGED
--       kind = "CR", scope = "T",                -- wire kind of a record ; its letter in a sync request
--       fields = { { "item", P.Text(48) }, ... },-- what a record holds besides id, rev, status, created
--       closed = { "D", "X" },                   -- statuses other than "O" (open)
--       life = 3 * 86400, keep = 86400,          -- an open record lives `life` after it was made ; a closed or
--                                                -- expired one is kept `keep` longer, then dropped
--       maxOwn = 5,                              -- most open records one guildmate may have
--       answer = { kind = "CT", fields = { { "take", P.Flag, P.REQUIRED } },     -- optional : answers by others
--                  accept = function(sender, record) end },                      -- optional : whose answers count
--       ownerAnswers = false,                    -- may the writer answer their own record
--       alive = function(record, now) end,       -- optional : is an open record still current (default : by life)
--       accept = function(sender, data) end,     -- optional : refuse a record (return false, "why")
--   })
-- `by` names who sent a record's newest revision : its writer. (From 0.18.0 to 0.30.0 a book could also name editors
-- who might change someone else's record, for the raid nights ; nothing used that after the raid tools went in 0.31.0.)
local ADDON, ns = ...

local Config, U, P, Comms, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store

local Ledger = ns.Part("Ledger")

local ledgers = {}
local Book = {}
Book.__index = Book

local FUTURE = 180        -- a record dated further ahead than this is refused
local PENDING = 90        -- an answer to a record not heard of yet waits this long

function Ledger.New(def)
	local book = setmetatable({ def = def, records = {}, pending = {}, asked = {}, resent = {}, rejected = {} }, Book)
	book.signal = string.upper(def.name) .. "_CHANGED"
	book.closed = {}
	for _, status in ipairs(def.closed or { "C" }) do book.closed[status] = true end
	local statuses = { "O" }
	for status in pairs(book.closed) do statuses[#statuses + 1] = status end

	local spec = { { "id", P.Id, P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED }, { "status", P.Enum(nil, unpack(statuses)), P.REQUIRED }, { "created", P.Int(1), P.REQUIRED } }
	for _, field in ipairs(def.fields) do spec[#spec + 1] = field end
	P.Define(def.kind, spec)
	Comms.On(def.kind, function(data, sender) book:Receive(data, sender) end)
	if def.answer then
		local answer = { { "id", P.Id, P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED } }
		for _, field in ipairs(def.answer.fields) do answer[#answer + 1] = field end
		P.Define(def.answer.kind, answer)
		Comms.On(def.answer.kind, function(data, sender) book:ReceiveAnswer(data, sender) end)
	end
	ledgers[#ledgers + 1] = book
	return book
end

local function Reject(book, reason)
	book.rejected[reason] = (book.rejected[reason] or 0) + 1
end

------------------------------------------------------------------------------------------------------------
-- Reading

function Book:Get(id)
	return self.records[id]
end

function Book:IsMine(record)
	return record.owner == ns.Me()
end

-- Open, and still current.
function Book:IsOpen(record, now)
	if record.status ~= "O" then return false end
	now = now or ns.Now()
	if self.def.alive then return self.def.alive(record, now) and true or false end
	return now - record.created < self.def.life
end

-- Every record not hidden : open ones first, then newest first. keep(record) narrows it.
function Book:List(keep, withClosed)
	local now, out = ns.Now(), {}
	for _, record in pairs(self.records) do
		local open = self:IsOpen(record, now)
		if (open or withClosed) and not record.hidden and (not keep or keep(record)) then out[#out + 1] = record end
	end
	table.sort(out, function(a, b)
		local openA, openB = self:IsOpen(a, now), self:IsOpen(b, now)
		if openA ~= openB then return openA end
		if a.created ~= b.created then return a.created > b.created end
		return a.id < b.id
	end)
	return out
end

-- The answers to a record : { { who, rev, at, <fields> }, ... } by name.
function Book:Answers(record)
	local out = {}
	for name, answer in pairs(record.answers or {}) do
		local item = { who = name }
		for key, value in pairs(answer) do item[key] = value end
		out[#out + 1] = item
	end
	table.sort(out, function(a, b) return a.who < b.who end)
	return out
end

function Book:MyAnswer(record)
	return record.answers and record.answers[ns.Me() or ""] or nil
end

function Book:OpenCountOf(owner)
	local count = 0
	for _, record in pairs(self.records) do
		if record.owner == owner and self:IsOpen(record) then count = count + 1 end
	end
	return count
end

------------------------------------------------------------------------------------------------------------
-- The player's own actions

function Book:Changed(id, what)
	ns.Fire(self.signal, id, what)
end

function Book:Announce(record, prio)
	local data = { id = record.id, rev = record.rev, status = record.status, created = record.created }
	for _, field in ipairs(self.def.fields) do data[field[1]] = record[field[1]] end
	return Comms.Send(self.def.kind, data, { prio = prio or 2, key = self.def.kind .. ":" .. record.id })
end

-- Write a record. values = the feature's fields. Returns its id, or nil and why.
function Book:Create(values)
	local me = ns.Me()
	if not me or not ns.Guild() then return nil, "You are not in a guild." end
	if self.def.maxOwn and self:OpenCountOf(me) >= self.def.maxOwn then
		return nil, "You have " .. self.def.maxOwn .. " of these open already. Close one first."
	end
	local now = ns.Now()
	local revs = Store.Char().revs
	revs.nonce = (tonumber(revs.nonce) or 0) + 1
	local record = { id = P.MakeId(me, now, revs.nonce), owner = me, by = me, rev = Store.NextRev(self.def.name), status = "O", created = now, answers = {}, got = now }
	for _, field in ipairs(self.def.fields) do record[field[1]] = values[field[1]] end
	local sent, why = self:Announce(record)
	if not sent then return nil, "It could not be sent: " .. tostring(why) .. "." end
	self.records[record.id] = record
	self:Changed(record.id, "new")
	return record.id
end

-- Change the player's own record : new field values, and a new status if one is given.
function Book:Change(id, values, status)
	local record = self.records[id]
	if not record then return false, "It is gone." end
	if not self:IsMine(record) then return false, "Only whoever wrote it can change it." end
	if record.status ~= "O" then return false, "It is closed." end
	if status and status ~= "O" and not self.closed[status] then return false, "That is not a state it can be in." end
	local before = {}
	for _, field in ipairs(self.def.fields) do
		before[field[1]] = record[field[1]]
		if values and values[field[1]] ~= nil then record[field[1]] = values[field[1]] end
	end
	local was, wasRev, wasBy = record.status, record.rev, record.by
	record.status = status or record.status
	-- above every revision heard, whoever wrote it : an editor's clock may be behind the writer's
	record.rev = math.max(Store.NextRev(self.def.name), record.rev + 1)
	record.by = ns.Me()
	if record.status ~= "O" then record.closedAt = ns.Now() end
	local sent, why = self:Announce(record)
	if not sent then
		for key, value in pairs(before) do record[key] = value end
		record.status, record.closedAt, record.rev, record.by = was, nil, wasRev, wasBy
		return false, "It could not be sent: " .. tostring(why) .. "."
	end
	self:Changed(id, record.status == "O" and "changed" or "closed")
	return true
end

function Book:Close(id, status)
	return self:Change(id, nil, status or next(self.closed))
end

-- Answer someone's record (or change the answer). values = the answer's fields.
function Book:Answer(id, values)
	local def, me = self.def, ns.Me()
	local record = self.records[id]
	if not def.answer then return false, "This takes no answers." end
	if not record or not me then return false, "It is gone." end
	if self:IsMine(record) and not def.ownerAnswers then return false, "This is your own." end
	if not self:IsOpen(record) then return false, "It is closed." end
	local answer = { rev = Store.NextRev(def.name .. ".answer"), at = ns.Now() }
	local data = { id = id, rev = answer.rev }
	for _, field in ipairs(def.answer.fields) do
		answer[field[1]] = values[field[1]]
		data[field[1]] = values[field[1]]
	end
	local sent, why = Comms.Send(def.answer.kind, data, { prio = 2, key = def.answer.kind .. ":" .. id })
	if not sent then return false, "Your answer could not be sent: " .. tostring(why) .. "." end
	record.answers = record.answers or {}
	record.answers[me] = answer
	self:Changed(id, "answer")
	return true
end

-- Hide a record on this screen only.
function Book:Hide(id)
	local record = self.records[id]
	if not record then return false end
	record.hidden = true
	self:Changed(id, "hidden")
	return true
end

------------------------------------------------------------------------------------------------------------
-- What the guild sends

function Book:Receive(data, sender)
	local def = self.def
	local record = self.records[data.id]
	local owner = P.OwnerOf(data.id)
	if owner ~= sender then return Reject(self, "not the owner") end
	local now = ns.Now()
	if data.created > now + FUTURE or data.rev > now + FUTURE + 60 then return Reject(self, "dated ahead") end
	if data.rev < data.created then return Reject(self, "revision before creation") end
	if record and data.created ~= record.created then return Reject(self, "another record's date") end
	local fresh = record == nil
	if record then
		if data.rev <= record.rev then return Reject(self, "not newer") end
		if record.status ~= "O" and data.status == "O" then return Reject(self, "already closed") end
	else
		if now - data.created > def.life + (def.keep or 0) and not def.alive then return Reject(self, "too old") end
		if def.accept then
			local ok, why = def.accept(sender, data)
			if not ok then return Reject(self, why or "refused") end
		end
		if def.maxOwn and data.status == "O" and self:OpenCountOf(sender) >= def.maxOwn * 2 then return Reject(self, "too many open") end
		record = { id = data.id, owner = owner, answers = {}, got = now }
		self.records[data.id] = record
	end
	local was = record.status
	record.rev, record.status, record.created, record.by = data.rev, data.status, data.created, sender
	for _, field in ipairs(def.fields) do record[field[1]] = data[field[1]] end
	if record.status ~= "O" and not record.closedAt then record.closedAt = now end

	local early = self.pending[data.id]
	if early then
		self.pending[data.id] = nil
		for name, answer in pairs(early) do
			if (name ~= record.owner or def.ownerAnswers) and (not def.answer.accept or def.answer.accept(name, record))
				and (not record.answers[name] or record.answers[name].rev < answer.rev) then
				answer.at, answer.waited = now, nil
				record.answers[name] = answer
			end
		end
	end
	if fresh and record.status == "O" and self:IsOpen(record, now) then ns.Fire(string.upper(def.name) .. "_NEW", record.id) end
	self:Changed(record.id, fresh and "new" or ((was == "O" and record.status ~= "O") and "closed" or "changed"))
end

function Book:ReceiveAnswer(data, sender)
	local def = self.def
	local answer = { rev = data.rev }
	for _, field in ipairs(def.answer.fields) do answer[field[1]] = data[field[1]] end
	local record = self.records[data.id]
	if not record then
		-- the record itself has not arrived yet : keep the answer a while, and ask for the record
		self.pending[data.id] = self.pending[data.id] or {}
		local had = self.pending[data.id][sender]
		if not had or had.rev < data.rev then
			answer.waited = ns.Uptime()
			self.pending[data.id][sender] = answer
		end
		local now = ns.Uptime()
		if not self.asked[data.id] or now - self.asked[data.id] > 30 then
			self.asked[data.id] = now
			Comms.Send("Q", { scope = def.scope, id = data.id }, { prio = 3, key = "Q:" .. data.id })
		end
		return
	end
	if sender == record.owner and not def.ownerAnswers then return Reject(self, "writer answering own record") end
	local had = record.answers[sender]
	if had and data.rev <= had.rev then return Reject(self, "not newer") end
	if not self:IsOpen(record) then return Reject(self, "closed") end
	if def.answer.accept then
		local ok, why = def.answer.accept(sender, record)
		if not ok then return Reject(self, why or "answer refused") end
	end
	answer.at = ns.Now()
	record.answers[sender] = answer
	self:Changed(record.id, "answer")
	if self:IsMine(record) then ns.Fire(string.upper(def.name) .. "_ANSWERED", record.id, sender) end
end

-- Someone asks what is going on : the player's open records, and the player's answers to others' open records.
function Book:Repeat(data)
	if not data.scope:find(self.def.scope, 1, true) then return end
	local def, me, now = self.def, ns.Me(), ns.Uptime()
	local only = data.id ~= "" and data.id or nil
	local key = only or "all"
	if self.resent[key] and now - self.resent[key] < Config.SYNC_REPLY_FLOOR then return end
	self.resent[key] = now
	ns.After(ns.Random(1, only and 4 or 12), function()
		local sent = 0
		for id, record in pairs(self.records) do
			if (not only or only == id) and self:IsOpen(record) and sent < 12 then
				-- its writer repeats it
				if record.owner == me then
					self:Announce(record, 3)
					sent = sent + 1
				end
				-- the player's own answer, to someone else's record or (where a writer may answer) to their own
				if def.answer and record.answers[me] then
					local mine = record.answers[me]
					local out = { id = id, rev = mine.rev }
					for _, field in ipairs(def.answer.fields) do out[field[1]] = mine[field[1]] end
					Comms.Send(def.answer.kind, out, { prio = 3, key = def.answer.kind .. ":" .. id })
					sent = sent + 1
				end
			end
		end
	end)
end

------------------------------------------------------------------------------------------------------------
-- Time passing, and saved data

function Book:Prune()
	local def, now, uptime, changed = self.def, ns.Now(), ns.Uptime(), false
	for id, record in pairs(self.records) do
		local gone
		if record.status ~= "O" then
			gone = now - (record.closedAt or record.rev) > (def.keep or 0)
		elseif not self:IsOpen(record, now) then
			record.expiredAt = record.expiredAt or now
			gone = now - record.expiredAt > (def.keep or 0)
		end
		if gone then
			self.records[id] = nil
			changed = true
		end
	end
	for id, senders in pairs(self.pending) do
		for name, answer in pairs(senders) do
			if uptime - (answer.waited or 0) > PENDING then senders[name] = nil end
		end
		if next(senders) == nil then self.pending[id] = nil end
	end
	if changed then self:Changed(nil, "pruned") end
end

function Book:Bind()
	self.records = Store.GuildPart(self.def.name) or {}
	self.pending = {}
	for id, record in pairs(self.records) do
		local owner = P.OwnerOf(id)
		local sound = type(record) == "table" and record.id == id and owner and record.owner == owner
			and type(record.rev) == "number" and type(record.created) == "number"
			and (record.status == "O" or self.closed[record.status])
		if sound then
			-- every field must still read as its kind : writing it and reading it back says so
			local data = { id = id, rev = record.rev, status = record.status, created = record.created }
			for _, field in ipairs(self.def.fields) do data[field[1]] = record[field[1]] end
			sound = P.Encode(self.def.kind, data) ~= nil
		end
		if not sound then
			self.records[id] = nil
		else
			if type(record.answers) ~= "table" then record.answers = {} end
			for name, answer in pairs(record.answers) do
				if type(name) ~= "string" or type(answer) ~= "table" or type(answer.rev) ~= "number" then record.answers[name] = nil end
			end
		end
	end
	self:Prune()
end

------------------------------------------------------------------------------------------------------------

Comms.On("Q", function(data)
	for _, book in ipairs(ledgers) do book:Repeat(data) end
end)

function Ledger.Ready()
	local function BindAll()
		for _, book in ipairs(ledgers) do book:Bind() end
	end
	BindAll()
	ns.Listen("GUILD_CHANGED", BindAll)
	ns.Every(60, function()
		for _, book in ipairs(ledgers) do book:Prune() end
	end)
	-- once after login : ask what is open
	local scope = ""
	for _, book in ipairs(ledgers) do
		-- two books may share a letter (kos and kosguild) : asked once, both answer ; the request holds 16 letters at most
		if not scope:find(book.def.scope, 1, true) then scope = scope .. book.def.scope end
	end
	if scope ~= "" then
		ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX) + 2, function()
			Comms.Send("Q", { scope = scope }, { prio = 3, key = "Q:ledgers" })
		end)
	end
end
