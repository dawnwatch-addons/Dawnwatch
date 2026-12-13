-- Dawnwatch: prices. What a thing costs at the auction house, for the plan and the Crafters page.
--
-- Asked for on 2026-11-23 ("integrate with auctioneer and bagnon ... and also to look at prices. When fetching
-- prices, prefer the most up to date price, from any dawnwatch user using the addon (should only apply to those
-- on the same server type)"). The auction addon installed here is Auctionator ; its interface for other addons
-- (Auctionator.API.v1, read through Features\Bridges.lua) gives an item's lowest buyout as last seen, and how many
-- days ago that was. Auctionator says no more than the day, so "most up to date" is by the day.
--
-- Whose price : the one seen most lately. The player's own Auctionator, and what other Dawnwatch users with
-- Auctionator answered when asked ; on the same day the player's own stands. A price is asked for, answered, kept
-- and believed only within one server type : this game's rules (Classic or Enhanced), Hardcore or not, and the
-- faction, since each has an auction house of its own.
--
-- Asking without flooding :
--   * a page that shows materials says which it wants (Prices.Want) ; a moment later one question goes out with
--     up to Config.PRICE_ASK_MAX of them, each with the day of the freshest price known here, only for those not
--     fresh today and not asked lately ;
--   * whoever has a fresher price from their own Auctionator answers after a short random wait, leaving out what
--     another answer has told meanwhile : one answer serves everyone on the channel ;
--   * the question goes to the guild, and to the party or raid as well when the player is in one : so someone in
--     the group who is not in the guild, on the same server type, can answer too.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Prices = ns.Part("Prices")

-- a question : the server type, and "item:day,item:day" (the day of the freshest price the asker knows ; 0 none)
P.Define("PQ", { { "st", P.Text(12), P.REQUIRED }, { "ids", P.Body(200), P.REQUIRED } })
-- an answer : the server type, and "item:copper:day,..." from the sender's own Auctionator
P.Define("PA", { { "st", P.Text(12), P.REQUIRED }, { "body", P.Body(200), P.REQUIRED } })

local book = {}            -- [item] = { p = copper, d = day, by = who saw it } : prices heard, for this server type
local wanted = {}          -- [item] = true : for the next question
local asked = {}           -- [item] = game time it was last asked about
local planned = false
local pending = {}         -- [channel] = { [item] = { p, d, over } , planned = bool } : answers about to be given
Prices.stats = { asked = 0, answered = 0, heard = 0, refused = 0 }

local function Today()
	return math.floor(ns.Now() / 86400)
end
Prices.Today = Today

-- The server type, as a short word : rules, Hardcore, faction. "C-N-A" is Classic rules, not Hardcore, Alliance.
function Prices.ServerType()
	local rules = "?"
	if type(C_GameRules) == "table" and C_GameRules.GetForeverExperiencePreset then
		local preset = Plain(Try(C_GameRules.GetForeverExperiencePreset))
		local enum = type(Enum) == "table" and Enum.ForeverExperiencePreset or nil
		local classic, enhanced = enum and enum.Classic or 0, enum and enum.Enhanced or 1
		if preset == enhanced then rules = "E" elseif preset == classic then rules = "C" end
	end
	local hardcore = type(C_GameRules) == "table" and C_GameRules.IsHardcoreActive and Plain(Try(C_GameRules.IsHardcoreActive)) == true
	local faction = Plain(Try(UnitFactionGroup, "player"))
	return rules .. "-" .. (hardcore and "H" or "N") .. "-" .. (faction == "Horde" and "H" or faction == "Alliance" and "A" or "?")
end

-- The same in words.
function Prices.ServerWords(kind)
	kind = kind or Prices.ServerType()
	local rules, hardcore, faction = kind:match("^(.)%-(.)%-(.)$")
	return (rules == "E" and "Enhanced" or rules == "C" and "Classic" or "unknown") .. " rules, "
		.. (hardcore == "H" and "Hardcore" or "not Hardcore") .. ", " .. (faction == "A" and "Alliance" or faction == "H" and "Horde" or "no faction")
end

-- "1g 20s", "45s 5c", "80c"
function Prices.Money(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if gold > 0 then parts[#parts + 1] = gold .. "g" end
	if silver > 0 then parts[#parts + 1] = silver .. "s" end
	if rest > 0 and gold == 0 then parts[#parts + 1] = rest .. "c" end
	return #parts > 0 and table.concat(parts, " ") or "0c"
end

-- "today", "yesterday", "5 days ago", "over 3 weeks ago"
function Prices.Age(day)
	local days = Today() - day
	if days <= 0 then return "today" end
	if days == 1 then return "yesterday" end
	if days > 21 then return "over 3 weeks ago" end
	return days .. " days ago"
end

-- The freshest price known here : { p = copper, d = day, by = name, own = bool }, or nil.
function Prices.Best(item)
	if type(item) ~= "number" then return nil end
	local price, day = ns.Bridges.AuctionPrice(item)
	local best = price and { p = price, d = day, by = ns.Me() or "you", own = true } or nil
	local heard = book[item]
	if type(heard) == "table" and (not best or heard.d > best.d) then best = { p = heard.p, d = heard.d, by = heard.by } end
	return best
end

-- "12s 50c each, seen today by Mira Vale"
function Prices.Text(best)
	if not best then return nil end
	return Prices.Money(best.p) .. " each, seen " .. Prices.Age(best.d) .. (best.own and " (your Auctionator)" or (" by " .. best.by))
end

------------------------------------------------------------------------------------------------------------
-- Asking

local function Ask()
	planned = false
	if not Store.Setting("sharePrices") then
		wanted = {}
		return
	end
	local parts = {}
	for item in pairs(wanted) do
		if #parts >= Config.PRICE_ASK_MAX then break end
		local best = Prices.Best(item)
		parts[#parts + 1] = item .. ":" .. (best and best.d or 0)
		asked[item] = ns.Uptime()
		wanted[item] = nil
	end
	if next(wanted) then
		planned = true
		ns.After(Config.PRICE_ASK_DELAY, Ask) -- the rest in the next question
	end
	if #parts == 0 then return end
	local data, any = { st = Prices.ServerType(), ids = table.concat(parts, ",") }, false
	if ns.Guild() and Comms.Send("PQ", data, { prio = 3 }) then any = true end
	if Compat.InGroup() and Comms.SendGroup("PQ", data) then any = true end
	if any then Prices.stats.asked = Prices.stats.asked + 1 end
end

-- These items are on screen : ask for those whose price here is not from today.
function Prices.Want(items)
	if type(items) ~= "table" then return end -- with sharing off, Ask() lets the wishes go
	local today, now, any = Today(), ns.Uptime(), false
	for _, item in ipairs(items) do
		if type(item) == "number" and not wanted[item] and (not asked[item] or now - asked[item] >= Config.PRICE_ASK_AGAIN) then
			local best = Prices.Best(item)
			if not best or best.d < today then
				wanted[item], any = true, true
			end
		end
	end
	if any and not planned then
		planned = true
		ns.After(Config.PRICE_ASK_DELAY, Ask)
	end
end

------------------------------------------------------------------------------------------------------------
-- Answering, and hearing answers

local function Answer(channel)
	local list = pending[channel]
	pending[channel] = nil
	if not list then return end
	local parts, size = {}, 0
	for item, entry in pairs(list) do
		if type(item) == "number" then
			local text = item .. ":" .. entry.p .. ":" .. entry.d
			if size + #text + 1 > 190 then break end
			parts[#parts + 1] = text
			size = size + #text + 1
		end
	end
	if #parts == 0 then return end
	local data = { st = Prices.ServerType(), body = table.concat(parts, ",") }
	local sent
	if channel == "group" then sent = Comms.SendGroup("PA", data) else sent = Comms.Send("PA", data, { prio = 3 }) end
	if sent then Prices.stats.answered = Prices.stats.answered + 1 end
end

local function Question(data, sender, channel)
	if sender == ns.Me() or not Store.Setting("sharePrices") then return end
	if data.st ~= Prices.ServerType() then
		Prices.stats.refused = Prices.stats.refused + 1
		return
	end
	local list = pending[channel] or {}
	pending[channel] = list
	local any = false
	for entry in data.ids:gmatch("[^,]+") do
		local item, day = entry:match("^(%d+):(%d+)$")
		item, day = tonumber(item), tonumber(day)
		if item then
			-- only what the player's own Auctionator saw : a price is passed on by whoever saw it
			local price, seen = ns.Bridges.AuctionPrice(item)
			if price and seen > day and (not list[item] or list[item].over < day) then
				list[item] = { p = price, d = seen, over = day }
				any = true
			end
		end
	end
	if any and not list.planned then
		list.planned = true
		ns.After(ns.Random(1, 4), function() Answer(channel) end)
	end
end

local function Told(data, sender, channel)
	if sender == ns.Me() then return end
	if data.st ~= Prices.ServerType() then
		Prices.stats.refused = Prices.stats.refused + 1
		return
	end
	local today, changed = Today(), false
	local list = pending[channel]
	for entry in data.body:gmatch("[^,]+") do
		local item, price, day = entry:match("^(%d+):(%d+):(%d+)$")
		item, price, day = tonumber(item), tonumber(price), tonumber(day)
		if item and price and day and price > 0 and price < 1e10 and day <= today + 1 and day > today - Config.PRICE_KEEP_DAYS then
			-- someone told it as fresh as we would have : our answer is not needed
			if list and list[item] and day >= list[item].d then list[item] = nil end
			local have = book[item]
			if type(have) ~= "table" or day > have.d then
				book[item] = { p = math.floor(price), d = day, by = sender }
				changed = true
			end
		end
	end
	if changed then
		Prices.stats.heard = Prices.stats.heard + 1
		ns.Fire("PRICES_CHANGED")
	end
end

Comms.On("PQ", function(data, sender) Question(data, sender, "guild") end)
Comms.OnGroup("PQ", function(data, sender) Question(data, sender, "group") end)
Comms.On("PA", function(data, sender) Told(data, sender, "guild") end)
Comms.OnGroup("PA", function(data, sender) Told(data, sender, "group") end)

------------------------------------------------------------------------------------------------------------

-- For the self-check : one line.
function Prices.Describe()
	local count = 0
	for _ in pairs(book) do count = count + 1 end
	local s = Prices.stats
	return "server type " .. Prices.ServerType() .. " (" .. Prices.ServerWords() .. "); Auctionator " .. (ns.Bridges.HasAuctionator() and "read" or "not found")
		.. "; " .. count .. " prices heard from others; asked " .. s.asked .. ", answered " .. s.answered .. ", heard " .. s.heard
		.. ", from another server type " .. s.refused .. (Store.Setting("sharePrices") and "" or "; sharing is off")
end

-- The prices heard are kept per server type, account-wide ; what is older than Config.PRICE_KEEP_DAYS goes.
local function Bind()
	local db = Store.db
	if type(db.prices) ~= "table" then db.prices = {} end
	local kind = Prices.ServerType()
	if type(db.prices[kind]) ~= "table" then db.prices[kind] = {} end
	book = db.prices[kind]
	local today, count = Today(), 0
	for item, entry in pairs(book) do
		if type(item) ~= "number" or type(entry) ~= "table" or type(entry.p) ~= "number" or type(entry.d) ~= "number" or entry.d <= today - Config.PRICE_KEEP_DAYS then
			book[item] = nil
		else
			count = count + 1
		end
	end
	-- too many : the oldest go
	if count > Config.PRICE_KEEP_MAX then
		local order = {}
		for item, entry in pairs(book) do order[#order + 1] = { item = item, d = entry.d } end
		table.sort(order, function(a, b) return a.d < b.d end)
		for index = 1, count - Config.PRICE_KEEP_MAX do book[order[index].item] = nil end
	end
end

function Prices.Ready()
	Bind()
end
