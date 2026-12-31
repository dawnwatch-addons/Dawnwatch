-- Dawnwatch: who loot was traded to. The user, 2026-12-29 : "dawnwatch should also track master looted loot, and who it
-- was traded to." What the loot master hands out from the loot window is in Features\Drops.lua already ("receives
-- loot", under the game's Master Looter) ; what they (or anyone) take themselves and trade on later is written down here.
--
-- Read from the game's trade window : who it is with, what lies in it when either side accepts, and the game's own
-- "Trade complete". Nothing is put in a trade and nothing is accepted. Only the two who trade can see it.
--
--   * only loot : an item given counts when this character got it in a dungeon or a raid in the last week (Drops.Mine) ;
--     one received when the other was seen getting it there, or the guild's finds say so. Other trades are nobody's business.
--   * mine : My Loot says "traded to ..." on the item, and lists what was received with "traded by ...".
--   * the guild's : rare and better, sent by the giver's Dawnwatch (by the receiver's when the giver is a guildmate
--     without it). "My rare finds" off (Settings, Sharing) sends nothing. Drops.Guild joins each to its find.
--   * sheets as Drops', of a kind of their own (GT) : a find's text cannot grow a field, since the versions before this
--     one refuse a sheet they cannot read whole, while a kind they do not know they leave alone.
local ADDON, ns = ...

local U, P, Compat, Store, Sheets, Drops = ns.Util, ns.Protocol, ns.Compat, ns.Store, ns.Sheets, ns.Drops

local Trades = ns.Part("Trades")

Trades.WITHIN = 7 * 86400    -- a trade this long after the loot is still that loot's
local KEEP = Drops.DAYS * 86400
local FULL = 4200            -- a sheet's text past this begins the hour's next sheet
local MOST = 60              -- the most trades one sheet may hold
local QUIET = 12             -- a loot master trades one raider after another : sent together when none came for this long
local AGAIN = 60             -- what could not be sent is tried again after this
local CLOSING = 3            -- "Trade complete" may come this long after the window closed
local SUFFIX = "bcdefghijklmnopqrstuvwxyz"

Trades.heard = { opened = 0, complete = 0, gave = 0, got = 0 } -- for /dw diag

------------------------------------------------------------------------------------------------------------
-- A sheet as text : b=<base>;a=<trade>,<trade>
-- a trade : key:item:from:to:at:flags:version (item, at - base and version base 36 ; flags x taken out)

local function ValidKey(key)
	return type(key) == "string" and #key >= 6 and #key <= 24 and key:find("^%w+$") ~= nil
end

local function Older(a, b)
	if a.at ~= b.at then return a.at < b.at end
	return a.key < b.key
end

local function Encode(fields)
	local trades = fields and fields.trades
	if type(trades) ~= "table" then return nil end
	local base
	for _, trade in ipairs(trades) do base = math.min(base or trade.at, trade.at) end
	base = base or 0
	local out = {}
	for index, trade in ipairs(trades) do
		out[index] = trade.key .. ":" .. U.Base36(trade.item) .. ":" .. P.Esc(trade.from) .. ":" .. P.Esc(trade.to) .. ":" .. U.Base36(trade.at - base)
			.. ":" .. (trade.gone and "x" or "") .. ":" .. U.Base36(trade.v or 1)
	end
	return Sheets.Pack({ { "b", U.Base36(base) }, { "a", table.concat(out, ","), true } })
end

local function Decode(text)
	local raw = Sheets.Unpack(text)
	local base = U.FromBase36(raw.b or "")
	if not base then return nil end
	local trades, seen = {}, {}
	if raw.a and raw.a ~= "" then
		for _, item in ipairs(U.Split(raw.a, ",")) do
			local key, id, from, to, at, flags, version = item:match("^(%w+):([0-9a-z]+):([^:]+):([^:]+):([0-9a-z]+):(x?):([0-9a-z]+)$")
			if not ValidKey(key) or seen[key] or #trades >= MOST then return nil end
			id, at, version = U.FromBase36(id), U.FromBase36(at), U.FromBase36(version)
			from, to = U.Clean(P.Unesc(from), 48), U.Clean(P.Unesc(to), 48)
			if not id or id <= 0 or not at or not version or version < 1 or from == "" or to == "" then return nil end
			seen[key] = true
			trades[#trades + 1] = { key = key, item = id, from = from, to = to, at = base + at, v = version, gone = flags == "x" }
		end
	end
	table.sort(trades, Older)
	return { trades = trades }
end

-- Of two copies of a trade : the higher version ; at the same version the one taken out.
local function Newer(a, b)
	if a.v ~= b.v then return a.v > b.v end
	return a.gone and not b.gone
end

local function Merge(fields, other)
	local at, grew = {}, false
	for index, trade in ipairs(fields.trades) do at[trade.key] = index end
	for _, trade in ipairs(other.trades or {}) do
		local index = at[trade.key]
		if not index then
			if #fields.trades < MOST then
				fields.trades[#fields.trades + 1] = trade
				at[trade.key] = #fields.trades
				grew = true
			end
		elseif Newer(trade, fields.trades[index]) then
			fields.trades[index] = trade
			grew = true
		end
	end
	if grew then table.sort(fields.trades, Older) end
	return fields, grew
end

local function SheetId(id)
	return tostring(id):find("^T%d%d%d%d%d%d%d%d%d%d%l?$") ~= nil
end

local book = Sheets.New({
	name = "trades", kind = "GT", scope = "Q", word = true,
	-- anyone in the guild may add to the guild's trades, as to its finds
	editor = function(name, sheet, fields, id) return type(name) == "string" and SheetId(id) end,
	encode = Encode,
	decode = Decode,
	merge = Merge,
	keep = 7 * 86400,
	lapsed = function(sheet, now)
		local newest = 0
		for _, trade in ipairs(sheet.fields and sheet.fields.trades or {}) do newest = math.max(newest, trade.at) end
		return newest > 0 and now - newest > KEEP
	end,
})
Trades.book = book

------------------------------------------------------------------------------------------------------------
-- What the guild holds, and what waits here to be sent

local unsent              -- key -> trade : written down here, not sent yet
local index, list, where  -- key -> trade, every trade oldest first, key -> its sheet ; built when first asked for
local flushAt

local function Unsent()
	unsent = unsent or Store.GuildPart("trades_unsent") or {}
	return unsent
end

local function Build()
	index, list, where = {}, {}, {}
	local function Take(trade, id)
		local had = index[trade.key]
		if not had or Newer(trade, had) then index[trade.key] = trade end
		where[trade.key] = where[trade.key] or id
	end
	for _, sheet in ipairs(book:List()) do
		for _, trade in ipairs(sheet.fields.trades) do Take(trade, sheet.id) end
	end
	for _, trade in pairs(Unsent()) do Take(trade) end
	for _, trade in pairs(index) do list[#list + 1] = trade end
	table.sort(list, Older)
end

local function Changed()
	index, list, where = nil, nil, nil
	ns.Fire("FINDS_CHANGED")
end

-- Every trade kept, oldest first. With `since`, only those since then.
function Trades.List(since)
	if not list then Build() end
	local out = {}
	for _, trade in ipairs(list) do
		if not trade.gone and (not since or trade.at >= since) then out[#out + 1] = trade end
	end
	return out
end

-- The sheet a trade goes into : the one that holds it already, else its hour's first with room for it.
local function SheetFor(trade, adding)
	if not where then Build() end
	if where[trade.key] then return where[trade.key] end
	local hour = "T" .. (Compat.DateText("!%Y%m%d%H", trade.at) or "")
	if not SheetId(hour) then return nil end
	for step = 0, #SUFFIX do
		local id = hour .. (step == 0 and "" or SUFFIX:sub(step, step))
		local fields = { trades = { trade } }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		if adding[id] then Merge(fields, adding[id]) end
		if #fields.trades < MOST and #Encode(fields) <= FULL then return id end
	end
	return nil
end

local FlushSoon

local function Flush()
	flushAt = nil
	if not ns.Guild() then return end
	local adding, left = {}, false
	for _, trade in pairs(Unsent()) do
		local id = SheetFor(trade, adding)
		if id then
			adding[id] = adding[id] or { trades = {} }
			Merge(adding[id], { trades = { trade } })
		end
	end
	for id, more in pairs(adding) do
		local fields = { trades = {} }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		Merge(fields, more)
		if book:Write(id, fields) then
			for _, trade in ipairs(more.trades) do Unsent()[trade.key] = nil end
		else
			left = true
		end
	end
	Changed()
	if left then FlushSoon(AGAIN) end
end

function FlushSoon(wait)
	flushAt = ns.Uptime() + (wait or QUIET)
	ns.After(wait or QUIET, function()
		if flushAt and ns.Uptime() >= flushAt - 0.01 then Flush() end
	end)
end

local function Put(trade)
	if not index then Build() end
	local had = index[trade.key]
	if had and not Newer(trade, had) then return end
	Unsent()[trade.key] = trade
	Changed()
	FlushSoon()
end

-- An officer takes a trade out (with the find it belongs to) ; it is marked gone for everyone.
function Trades.Remove(key)
	if not ns.Officers.Am() then return false, "Only an officer can take something out of the loot history." end
	if not index then Build() end
	local had = index[key]
	if not had or had.gone then return false, "It is not in the loot history." end
	local copy = U.Copy(had)
	copy.gone, copy.v = true, had.v + 1
	Put(copy)
	return true
end

------------------------------------------------------------------------------------------------------------
-- A trade done

local function Share(from, to, item, quality)
	if (quality or 0) < Drops.SHARE_QUALITY or not Store.Setting("shareLoot") then return end
	if not ns.Guild() or not ns.Roster.Get(from) then return end
	local now = ns.Now()
	Put({ key = Drops.Key(from .. ">" .. to, item, now), item = item, from = from, to = to, at = now, v = 1 })
end

local function Gave(item, to)
	local entry = Drops.TradedAway(item.id, to, Trades.WITHIN)
	if not entry then return end
	Trades.heard.gave = Trades.heard.gave + 1
	Share(ns.Me(), to, item.id, entry.q)
end

local function Received(item, from)
	local source = Drops.LootOf(from, item.id, Trades.WITHIN)
	if not source then return end
	Trades.heard.got = Trades.heard.got + 1
	Drops.TradedHere(item, from, source)
	if not ns.Roster.HasDawnwatch(from) then Share(from, ns.Me(), item.id, item.quality) end -- else theirs writes it down
end

local open -- the trade window : { partner, gave, got (what lay in it at the last accept), stale }

local function Partner()
	local name = Compat.TradePartner()
	return name and ns.Roster.Canon(name) or nil
end

-- What lies in the window is read when a side accepts : any change after that takes the accept back, so the last read is
-- what changes hands. The game may empty the window before it says the trade is complete : an emptied window that nobody
-- took their accept back on is not a new offer.
local function Accepted(mine, theirs)
	if not open then return end
	if Compat.Plain(mine) ~= 1 and Compat.Plain(theirs) ~= 1 then
		open.stale = true
		return
	end
	local gave, got = Compat.TradeLinks()
	if not open.stale and #gave + #got == 0 then return end
	open.gave, open.got, open.stale = gave, got, false
	open.partner = open.partner or Partner()
end

local function Complete()
	local done = open
	open = nil
	if not done or not done.partner then return end
	Trades.heard.complete = Trades.heard.complete + 1
	for _, link in ipairs(done.gave) do
		local item = Drops.Item(link)
		if item then Gave(item, done.partner) end
	end
	for _, link in ipairs(done.got) do
		local item = Drops.Item(link)
		if item then Received(item, done.partner) end
	end
end

-- For /dw diag.
function Trades.Describe()
	local heard, waiting = Trades.heard, 0
	for _ in pairs(Unsent()) do waiting = waiting + 1 end
	return string.format("%d trades opened, %d complete, %d looted items given, %d received; %d kept for the guild, %d waiting to be sent",
		heard.opened, heard.complete, heard.gave, heard.got, #Trades.List(), waiting)
end

function Trades.Init()
	ns.Listen(book.signal, Changed)
	ns.Listen("GUILD_CHANGED", function()
		unsent = nil
		Changed()
	end)
end

function Trades.Ready()
	ns.OnEvent("TRADE_SHOW", function()
		Trades.heard.opened = Trades.heard.opened + 1
		open = { partner = Partner(), gave = {}, got = {} }
	end)
	ns.OnEvent("TRADE_ACCEPT_UPDATE", function(mine, theirs) ns.Safely(Accepted, mine, theirs) end)
	ns.OnEvent("TRADE_CLOSED", function()
		local closing = open
		ns.After(CLOSING, function()
			if open == closing then open = nil end
		end)
	end)
	ns.OnEvent("UI_INFO_MESSAGE", function(kind, text)
		if not open or Compat.IsSecret(text) then return end
		if text == (Compat.GameText("ERR_TRADE_COMPLETE") or "Trade complete.") then ns.Safely(Complete) end
	end)
	if next(Unsent()) then FlushSoon() end
end
