-- Dawnwatch: sheets (0.18.0). A document of the guild's that several may write : a raid team, a night's lineup, a
-- team's loot rules, a recruit's record. Where a ledger record has one writer and answers from others, a sheet has
-- editors, and the newest whole revision of it is the one everyone keeps.
--
--   * a sheet has an id (an id of the usual kind, or a short word for a sheet there is one of, like the whole
--     guild's loot rules), a revision that only grows, a status (O kept, X deleted) and a body of text that may be
--     longer than a message : it travels in parts, and a revision is taken whole or not at all ;
--   * a revision is heard only from someone the book allows to write that sheet, asked of the sheet as it is held
--     here (so nobody makes themselves its editor by writing themselves into it) ; an older or equal revision is
--     ignored, whatever order the parts arrive in ;
--   * someone who logs in tells what they hold (a count and a fingerprint for each book) ; an editor who holds
--     something else answers with the sheets newer than the asker's newest, or all of them when that would be
--     none, after a short random wait, and leaves out what another editor sends meanwhile ;
--   * a deleted sheet is kept a while, so that its deletion reaches those who were away, then dropped ; a book
--     may say a sheet has lapsed (a lineup a month after its night).
--
-- A feature describes its book :
--   local teams = ns.Sheets.New({
--       name = "teams", kind = "TS", scope = "M",      -- saved data and signal TEAMS_CHANGED ; message ; sync letter
--       editor = function(name, sheet, fields, id) end, -- may `name` write it : sheet as held (nil for a new one),
--                                                      -- and the fields of a new one
--       encode = function(fields) return text end,     -- the fields as one text (Sheets.Pack helps)
--       decode = function(text) return fields end,     -- and back ; nil when it is not sound
--       word = true,                                   -- optional : ids may also be short words
--       keep = 30 * 86400,                             -- a deleted sheet is kept this long
--       lapsed = function(sheet, now) end,             -- optional : drop a kept sheet whose time is over
--       answers = 150,                                 -- optional : the most sheets one answer sends (30)
--       merge = function(fields, other) end,           -- optional : add to ields what other holds that only grows
--                                                      -- (notes) ; returns fields, and whether any was added
--   })
--   teams:Write(id or nil, fields) -> id | nil, why      teams:Delete(id)      teams:Get(id)      teams:List()
local ADDON, ns = ...

local Config, U, P, Comms, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store

local Sheets = ns.Part("Sheets")

local MAX_PARTS = 24
local FUTURE = 240
local GATHER = 120            -- an incomplete revision is waited for this long
local ANSWER_SHEETS = 30      -- most sheets one answer sends

local books = {}
local Book = {}
Book.__index = Book

------------------------------------------------------------------------------------------------------------
-- Fields in a body : key=value;key=a,b,c  (each value escaped, so the marks between them are never in one)

function Sheets.Pack(fields)
	local out = {}
	for _, pair in ipairs(fields) do
		local key, value = pair[1], pair[2]
		if pair[3] then
			out[#out + 1] = key .. "=" .. tostring(value) -- already escaped (Sheets.PairText)
		elseif type(value) == "table" then
			local items = {}
			for index, item in ipairs(value) do items[index] = P.Esc(tostring(item)) end
			out[#out + 1] = key .. "=" .. table.concat(items, ",")
		elseif value ~= nil and value ~= "" then
			out[#out + 1] = key .. "=" .. P.Esc(tostring(value))
		end
	end
	return table.concat(out, ";")
end

-- text -> { key = "raw text" } (still escaped : Sheets.Text, Sheets.List and Sheets.Num read a value)
function Sheets.Unpack(text)
	local out = {}
	if type(text) ~= "string" or text == "" then return out end
	for _, part in ipairs(U.Split(text, ";")) do
		local key, value = part:match("^(%w+)=(.*)$")
		if key then out[key] = value end
	end
	return out
end

function Sheets.Text(raw, letters)
	if type(raw) ~= "string" then return "" end
	return U.Clean(P.Unesc(raw), letters or 200)
end

function Sheets.Num(raw, low, high, default)
	local value = tonumber(raw ~= nil and P.Unesc(raw) or nil)
	if not value then return default end
	value = math.floor(value + 0.5)
	if (low and value < low) or (high and value > high) then return default end
	return value
end

-- a list of texts ; `split` cuts each further at ":" (still escaped parts, read with Sheets.Text)
function Sheets.List(raw, most, letters)
	local out = {}
	if type(raw) ~= "string" or raw == "" then return out end
	for _, item in ipairs(U.Split(raw, ",")) do
		if #out >= (most or 60) then break end
		out[#out + 1] = U.Clean(P.Unesc(item), letters or 60)
	end
	return out
end

-- a list of "a:b" pairs, both parts escaped on their own : { { a, b }, ... }
function Sheets.Pairs(raw, most)
	local out = {}
	if type(raw) ~= "string" or raw == "" then return out end
	for _, item in ipairs(U.Split(raw, ",")) do
		if #out >= (most or 60) then break end
		local a, b = item:match("^([^:]*):([^:]*)$")
		if a then out[#out + 1] = { U.Clean(P.Unesc(a), 60), U.Clean(P.Unesc(b), 60) } end
	end
	return out
end

-- for packing pairs : a list of "a:b" with each part escaped
function Sheets.PairText(list)
	local out = {}
	for index, pair in ipairs(list) do out[index] = P.Esc(tostring(pair[1])) .. ":" .. P.Esc(tostring(pair[2])) end
	return table.concat(out, ",")
end

------------------------------------------------------------------------------------------------------------

local function ValidId(book, id)
	if type(id) ~= "string" then return false end
	if P.ParseId(id) then return true end
	return book.def.word == true and #id <= 24 and id:find("^%a[%w]*$") ~= nil
end

function Sheets.New(def)
	local book = setmetatable({ def = def, sheets = {}, incoming = {}, rejected = {}, waiting = nil }, Book)
	book.signal = string.upper(def.name) .. "_CHANGED"
	P.Define(def.kind, {
		{ "id", P.Body(72), P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED }, { "status", P.Enum(nil, "O", "X"), P.REQUIRED },
		{ "part", P.Int(1, MAX_PARTS), P.REQUIRED }, { "total", P.Int(1, MAX_PARTS), P.REQUIRED }, { "body", P.Body(220) },
	})
	Comms.On(def.kind, function(data, sender) book:Receive(data, sender) end)
	books[#books + 1] = book
	return book
end

local function Reject(book, reason)
	book.rejected[reason] = (book.rejected[reason] or 0) + 1
end

------------------------------------------------------------------------------------------------------------
-- Reading

function Book:Get(id)
	local sheet = self.sheets[id]
	if sheet and sheet.status == "O" then return sheet end
	return nil
end

-- Every sheet that is kept (not deleted), keep(sheet) narrowing it.
function Book:List(keep)
	local out = {}
	for _, sheet in pairs(self.sheets) do
		if sheet.status == "O" and (not keep or keep(sheet)) then out[#out + 1] = sheet end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- May this guildmate (the player by default) write that sheet (nil : a new one with these fields) ?
function Book:MayWrite(id, fields, name)
	name = name or ns.Me()
	if not name then return false end
	local held = id and self.sheets[id] or nil
	if held and held.status ~= "O" then held = nil end
	return self.def.editor(name, held, fields or (held and held.fields), id) and true or false
end

------------------------------------------------------------------------------------------------------------
-- Writing

local function Bodies(book, sheet)
	local text = sheet.status == "O" and (book.def.encode(sheet.fields) or "") or ""
	local probe = { id = sheet.id, rev = sheet.rev, status = sheet.status, part = MAX_PARTS, total = MAX_PARTS }
	-- no more than the body field takes, however short the id (a word like "guild" leaves more room than that)
	local room = math.min(P.Room(book.def.kind, probe, "body"), 210)
	if room < 40 then return nil end
	local bodies = {}
	local at = 1
	repeat
		local piece = text:sub(at, at + room - 1)
		-- an escape is never cut in two : %XX stays whole
		local tail = piece:match("%%%x?$")
		if tail and at + room - 1 < #text then piece = piece:sub(1, #piece - #tail) end
		bodies[#bodies + 1] = piece
		at = at + #piece
	until at > #text
	if #bodies > MAX_PARTS then return nil end
	return bodies
end

function Book:Announce(sheet, prio)
	local bodies = Bodies(self, sheet)
	if not bodies then return false, "too long" end
	for part, body in ipairs(bodies) do
		local ok, why = Comms.Send(self.def.kind, { id = sheet.id, rev = sheet.rev, status = sheet.status, part = part, total = #bodies, body = body },
			{ prio = prio or 2, key = self.def.kind .. ":" .. sheet.id .. ":" .. part })
		if not ok then return false, why end
	end
	return true
end

-- Write a sheet : a new one (id nil, or a word for a sheet of its own kind) or a new revision of one held.
-- Returns its id, or nil and why.
function Book:Write(id, fields)
	local me = ns.Me()
	if not me or not ns.Guild() then return nil, "You are not in a guild." end
	local held = id and self.sheets[id] or nil
	if not self.def.editor(me, held and held.status == "O" and held or nil, fields, id) then
		return nil, "Only an officer" .. (self.def.who and (" or " .. self.def.who) or "") .. " can change this."
	end
	if not id then
		local revs = Store.Char().revs
		revs.nonce = (tonumber(revs.nonce) or 0) + 1
		id = P.MakeId(me, ns.Now(), revs.nonce)
	end
	if not ValidId(self, id) then return nil, "That is not a sheet's name." end
	if self.def.decode(self.def.encode(fields) or "") == nil then return nil, "Something in it cannot be kept." end
	local sheet = { id = id, rev = math.max(Store.NextRev("sheet." .. self.def.name), (held and held.rev or 0) + 1), status = "O",
		fields = fields, by = me, at = ns.Now() }
	local sent, why = self:Announce(sheet)
	if not sent then return nil, "It could not be sent: " .. tostring(why) .. "." end
	self.sheets[id] = sheet
	ns.Fire(self.signal, id, held and "changed" or "new")
	return id
end

function Book:Delete(id)
	local held = self.sheets[id]
	if not held or held.status ~= "O" then return false, "It is gone." end
	if not self.def.editor(ns.Me() or "", held, held.fields, id) then return false, "Only an officer" .. (self.def.who and (" or " .. self.def.who) or "") .. " can remove this." end
	local sheet = { id = id, rev = math.max(Store.NextRev("sheet." .. self.def.name), held.rev + 1), status = "X", fields = held.fields, by = ns.Me(), at = ns.Now() }
	local sent, why = self:Announce(sheet)
	if not sent then return false, "It could not be sent: " .. tostring(why) .. "." end
	self.sheets[id] = sheet
	ns.Fire(self.signal, id, "deleted")
	return true
end

------------------------------------------------------------------------------------------------------------
-- What the guild sends

function Book:Receive(data, sender)
	local def = self.def
	if not ValidId(self, data.id) then return Reject(self, "not an id") end
	local now = ns.Now()
	if data.rev > now + FUTURE then return Reject(self, "dated ahead") end
	if data.part > data.total then return Reject(self, "part past the end") end
	local held = self.sheets[data.id]
	-- (a book that merges takes what an older revision adds, its notes ; others have no use for one)
	if held and data.rev <= held.rev and not def.merge then return Reject(self, "not newer") end
	self.heard = self.heard or {}
	self.heard[data.id .. ":" .. data.rev] = ns.Uptime() -- another editor is sending it : no need to
	local key = data.id .. "\031" .. data.rev .. "\031" .. sender
	local gather = self.incoming[key]
	if not gather then
		gather = { total = data.total, parts = {}, at = ns.Uptime(), status = data.status }
		self.incoming[key] = gather
	end
	if gather.total ~= data.total or gather.status ~= data.status then return Reject(self, "parts disagree") end
	gather.parts[data.part] = data.body or ""
	for part = 1, gather.total do
		if not gather.parts[part] then return end
	end
	self.incoming[key] = nil
	local fields
	if data.status == "O" then
		fields = def.decode(table.concat(gather.parts))
		if not fields then return Reject(self, "not sound") end
	end
	-- whose it may be is asked of the sheet as held ; of what came in only for a sheet not heard of yet
	held = self.sheets[data.id]
	if held and data.rev <= held.rev then
		if def.merge and held.status == "O" and fields and def.editor(sender, held, held.fields, data.id) then
			local merged, grew = def.merge(held.fields, fields)
			if grew then
				held.fields = merged
				ns.Fire(self.signal, data.id, "changed")
			end
			return
		end
		return Reject(self, "not newer")
	end
	local current = held and held.status == "O" and held or nil
	if not def.editor(sender, current, current and current.fields or fields, data.id) then return Reject(self, "not an editor") end
	-- what the newer revision lacks of the one held (a note written meanwhile) is kept
	if def.merge and current and fields then fields = def.merge(fields, current.fields) end
	if data.status == "X" and not held then
		-- the deletion of something never heard of : kept, so that an older revision arriving later stays out
		fields = {}
	end
	self.sheets[data.id] = { id = data.id, rev = data.rev, status = data.status, fields = fields or (held and held.fields) or {}, by = sender, at = now }
	ns.Fire(self.signal, data.id, data.status == "X" and "deleted" or (current and "changed" or "new"))
end

-- What this book holds : how many, the newest revision, a fingerprint of all of them.
function Book:Digest()
	local numbers, count, newest = {}, 0, 0
	for id, sheet in pairs(self.sheets) do
		count = count + 1
		newest = math.max(newest, sheet.rev)
		numbers[#numbers + 1] = U.TextNumber(id .. ":" .. sheet.rev)
	end
	return count, newest, U.Fingerprint(numbers)
end

-- Someone told what they hold : answer with what they lack, if the player may write it.
function Book:Answer(data)
	local count, _, hash = self:Digest()
	if count == data.count and hash == data.hash then return end
	if not ns.Me() then return end
	local now = ns.Uptime()
	if self.answeredAt and now - self.answeredAt < Config.SYNC_REPLY_FLOOR then return end
	self.answeredAt = now
	local asked = ns.Uptime()
	ns.After(ns.Random(1, 6), function()
		local list, all = {}, {}
		for _, sheet in pairs(self.sheets) do
			local mine = self.def.editor(ns.Me(), sheet.status == "O" and sheet or nil, sheet.fields, sheet.id)
			local heard = self.heard and self.heard[sheet.id .. ":" .. sheet.rev]
			if mine and not (heard and heard >= asked) then
				all[#all + 1] = sheet
				if sheet.rev > data.newest then list[#list + 1] = sheet end
			end
		end
		if #list == 0 then list = all end
		table.sort(list, function(a, b) return a.rev > b.rev end)
		for index = 1, math.min(#list, self.def.answers or ANSWER_SHEETS) do self:Announce(list[index], 3) end
	end)
end

------------------------------------------------------------------------------------------------------------
-- Asking, time passing, saved data

P.Define("DQ", { { "scope", P.Word(1), P.REQUIRED }, { "count", P.Int(0, 99999), P.REQUIRED }, { "newest", P.Int(0), P.REQUIRED }, { "hash", P.Word(14), P.REQUIRED } })
Comms.On("DQ", function(data)
	for _, book in ipairs(books) do
		if book.def.scope == data.scope then book:Answer(data) end
	end
end)

function Book:Ask()
	local count, newest, hash = self:Digest()
	return Comms.Send("DQ", { scope = self.def.scope, count = count, newest = newest, hash = hash }, { prio = 3, key = "DQ:" .. self.def.scope })
end

function Book:Prune()
	local now, uptime, changed = ns.Now(), ns.Uptime(), false
	for id, sheet in pairs(self.sheets) do
		local gone = (sheet.status == "X" and now - (sheet.at or 0) > (self.def.keep or 30 * 86400))
			or (self.def.lapsed and self.def.lapsed(sheet, now))
		if gone then
			self.sheets[id] = nil
			changed = true
		end
	end
	for key, gather in pairs(self.incoming) do
		if uptime - gather.at > GATHER then self.incoming[key] = nil end
	end
	for key, at in pairs(self.heard or {}) do
		if uptime - at > 60 then self.heard[key] = nil end
	end
	if changed then ns.Fire(self.signal, nil, "pruned") end
end

function Book:Bind()
	self.sheets = Store.GuildPart("sheet_" .. self.def.name) or {}
	self.incoming = {}
	for id, sheet in pairs(self.sheets) do
		local sound = type(sheet) == "table" and sheet.id == id and ValidId(self, id) and type(sheet.rev) == "number"
			and (sheet.status == "O" or sheet.status == "X") and type(sheet.fields) == "table"
		if sound and sheet.status == "O" then
			-- what was kept must still read as the book reads it
			local fields = self.def.decode(self.def.encode(sheet.fields) or "")
			sound = fields ~= nil
			if sound then sheet.fields = fields end
		end
		if not sound then self.sheets[id] = nil end
	end
	self:Prune()
end

function Sheets.Books() return books end

function Sheets.Ready()
	local function BindAll()
		for _, book in ipairs(books) do book:Bind() end
		for _, book in ipairs(books) do ns.Fire(book.signal, nil, "bound") end
	end
	BindAll()
	ns.Listen("GUILD_CHANGED", BindAll)
	ns.Every(60, function()
		for _, book in ipairs(books) do book:Prune() end
	end)
	ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX) + 4, function()
		for _, book in ipairs(books) do book:Ask() end
	end)
end
