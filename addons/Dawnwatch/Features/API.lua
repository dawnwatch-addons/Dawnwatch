-- DawnwatchAPI: for other addons (docs\dawnwatch-api.md). DawnwatchAPI.version goes up when something is added ;
-- nothing in it is changed or taken away without a new major version (DawnwatchAPI.major).
--
-- Read only, plus "open a page" : nothing here lets another addon send anything in the player's name, change
-- Dawnwatch's settings, or write its data. What a function returns is a copy : changing it changes nothing here.
-- Every function is safe to call at any time ; before Dawnwatch has loaded its data it returns nothing or an
-- empty list.
--
-- Callbacks : DawnwatchAPI.RegisterCallback(owner, event, fn) ; fn is called as fn(event, ...).
--   "Dawnwatch_RallyChanged" (rally)        a backup call was opened, updated, answered, secured or has expired
--   "Dawnwatch_ReservedDrop", "Dawnwatch_ReservesChanged"  never called since 0.31.0 (soft reserves went with the raid
--                                           tools) ; still taken, so that an addon registering them does not break
--   "Dawnwatch_LootChanged" ()              (version 2, 0.31.0) the guild's loot history changed
-- A callback that raises is reported to the game's error handler and never stops Dawnwatch.
local ADDON, ns = ...

local U = ns.Util

local API = { major = 1, version = 2, addonVersion = ns.VERSION }
DawnwatchAPI = API

local callbacks = {}      -- event -> { [owner] = fn }
local EVENTS = { Dawnwatch_RallyChanged = true, Dawnwatch_ReservedDrop = true, Dawnwatch_ReservesChanged = true, Dawnwatch_LootChanged = true }

function API.RegisterCallback(owner, event, fn)
	if (type(owner) ~= "string" and type(owner) ~= "table") or not EVENTS[event] or type(fn) ~= "function" then
		error("DawnwatchAPI.RegisterCallback(owner, event, fn) : owner a text or a table, event one of the documented names", 2)
	end
	callbacks[event] = callbacks[event] or {}
	callbacks[event][owner] = fn
end

function API.UnregisterCallback(owner, event)
	if callbacks[event] then callbacks[event][owner] = nil end
end

local function Tell(event, ...)
	for _, fn in pairs(callbacks[event] or {}) do
		local ok, problem = pcall(fn, event, ...)
		if not ok and type(geterrorhandler) == "function" then pcall(geterrorhandler(), problem) end
	end
end

-- A backup call as others may see it.
local function Rally(call)
	local riders = {}
	for index, name in ipairs(ns.Rally.Riders(call)) do riders[index] = name end
	return { id = call.id, caller = call.owner, state = ns.Rally.State(call), map = call.map, x = call.x, y = call.y, place = call.place,
		fallen = call.dead and true or false, enemy = (call.enemy and call.enemy ~= "") and call.enemy or nil, enemies = call.count or 0,
		created = call.created, updated = call.rev, riders = riders }
end

-- Is the hub window open ?
function API.IsOpen()
	return ns.Hub ~= nil and ns.Hub.IsOpen() or false
end

-- Open the hub on a page or a section ("home", "muster", "roster", "artisans", "bank", "loothistory", ...).
-- Returns whether there is such a page for this player.
function API.Open(page)
	if type(page) ~= "string" or not ns.Hub or not ns.Hub.Has(page) then return false end
	ns.Hub.Open(page)
	return true
end

-- Every backup call Dawnwatch holds, open ones first : { { id, caller, state = "open" | "secured" | "expired",
-- map, x, y, place, fallen, enemy, enemies, created, updated, riders = { name, ... } }, ... }.
-- `map` is a uiMapID and x, y are 0..1 on it, as the game's map functions give them.
function API.GetRallies()
	local out = {}
	if not ns.Rally or not ns.Rally.List then return out end
	for _, call in ipairs(ns.Rally.List()) do
		if not call.test then out[#out + 1] = Rally(call) end
	end
	return out
end

-- Who soft-reserved an item. Always an empty list since 0.31.0 : soft reserves went with the raid tools (Gargul
-- keeps them now). Kept so that an addon calling it does not break.
function API.GetReservers(item, name)
	return {}
end

-- (version 2) The guild's loot history, newest first : { { item, to, at, raid, offSpec, softReserved, disenchanted }, ... }.
-- `who` (a guildmate's whole name) or `item` (an item's number) narrows it ; `since` (a time()) too.
function API.GetLootHistory(who, item, since)
	local out = {}
	if not ns.LootLog then return out end
	for _, award in ipairs(ns.LootLog.List(type(since) == "number" and since or nil)) do
		if (type(who) ~= "string" or award.to == who) and (type(item) ~= "number" or award.item == item) then
			out[#out + 1] = { item = award.item, to = award.de and nil or award.to, at = award.at, raid = award.raid,
				offSpec = award.os, softReserved = award.sr, disenchanted = award.de }
		end
	end
	return out
end

-- Does the game's guild roster make this guildmate an officer, as Dawnwatch counts officers ?
function API.IsOfficer(name)
	return type(name) == "string" and ns.Officers ~= nil and ns.Officers.IsOfficer(name) or false
end

-- Has this guildmate been heard running Dawnwatch (within the last two weeks) ?
function API.HasDawnwatch(name)
	return type(name) == "string" and ns.Roster ~= nil and ns.Roster.HasDawnwatch(name) or false
end

local Part = ns.Part("API")

function Part.Init()
	ns.Listen("RALLY_CHANGED", function(id)
		local call = id and ns.Rally.Get(id)
		if call and not call.test then Tell("Dawnwatch_RallyChanged", Rally(call)) end
	end)
	ns.Listen("LOOT_LOG_CHANGED", function() Tell("Dawnwatch_LootChanged") end)
end
