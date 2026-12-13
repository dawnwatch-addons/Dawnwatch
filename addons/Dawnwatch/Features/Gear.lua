-- Dawnwatch: gear coverage. What guildmates wear.
--
-- Asked for on 2026-11-23 ("a gear coverage section to see all the gear that people are wearing"). Each
-- Dawnwatch reads what its own player wears (GetInventoryItemLink, slot by slot : the item, its enchant and its
-- random suffix, so the tooltip is the real one) and tells the guild : beside its hello, and a few seconds after the
-- gear changes. Message GE, in parts of at most a message each ; part 1 starts a fresh picture. What others wear is
-- kept in the guild's saved data. Settings, "What you share" : "My gear" (on).
--
-- An addon cannot look at someone else's gear from afar (inspecting needs them close) : a guildmate's gear is
-- known when their own Dawnwatch tells it, and not otherwise.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Gear = ns.Part("Gear")

-- part of a picture of what someone wears : "slot.item.enchant.suffix,..." in base 36 (suffix may carry a -)
P.Define("GE", { { "part", P.Int(1, 4), P.REQUIRED }, { "of", P.Int(1, 4), P.REQUIRED }, { "body", P.Body(220), P.REQUIRED } })

-- The slots, in the order the character pane shows them : the game's slot number and a word for it.
Gear.SLOTS = {
	{ 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 15, "Back" }, { 5, "Chest" }, { 4, "Shirt" }, { 19, "Tabard" },
	{ 9, "Wrist" }, { 10, "Hands" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring" }, { 12, "Ring" },
	{ 13, "Trinket" }, { 14, "Trinket" }, { 16, "Main Hand" }, { 17, "Off Hand" }, { 18, "Ranged" },
}
local NOT_COUNTED = { [4] = true, [19] = true } -- a shirt and a tabard say nothing of how well geared someone is

local worn = {}            -- [member] = { slots = { [slot] = { id, enchant, suffix } }, at } (the guild's saved data)

------------------------------------------------------------------------------------------------------------
-- Reading and telling the player's own

-- "item:12345:1503:::::-12:..." -> id, enchant, suffix
local function Parse(link)
	if type(link) ~= "string" then return nil end
	local payload = link:match("item:([%-%d:]+)")
	if not payload then return nil end
	local fields = {}
	for field in (payload .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = field end
	local id = tonumber(fields[1])
	if not id or id < 1 then return nil end
	return { id = id, enchant = tonumber(fields[2]) or 0, suffix = tonumber(fields[7]) or 0 }
end
Gear.Parse = Parse

function Gear.ReadOwn()
	if type(GetInventoryItemLink) ~= "function" then return nil end
	local slots = {}
	for _, slot in ipairs(Gear.SLOTS) do
		local item = Parse(Plain(Try(GetInventoryItemLink, "player", slot[1])))
		if item then slots[slot[1]] = item end
	end
	return slots
end

local function Encode(slot, item)
	return U.Base36(slot) .. "." .. U.Base36(item.id) .. "." .. (item.enchant > 0 and U.Base36(item.enchant) or "") .. "."
		.. (item.suffix ~= 0 and ((item.suffix < 0 and "-" or "") .. U.Base36(math.abs(item.suffix))) or "")
end

local function Signed(text)
	if text == nil or text == "" then return 0 end
	local negative = text:sub(1, 1) == "-"
	local value = U.FromBase36(negative and text:sub(2) or text)
	if not value then return nil end
	return negative and -value or value
end

local tellPlanned = false
local function Tell()
	tellPlanned = false
	local me = ns.Me()
	local slots = Gear.ReadOwn()
	if not slots or not me then return end
	worn[me] = { slots = slots, at = ns.Now() }
	ns.Fire("GEAR_CHANGED", me)
	if not Store.Setting("shareGear") or not ns.Guild() then return end
	local parts, body = {}, {}
	local size = 0
	for _, slot in ipairs(Gear.SLOTS) do
		local item = slots[slot[1]]
		if item then
			local entry = Encode(slot[1], item)
			if size + #entry + 1 > 200 then
				parts[#parts + 1] = table.concat(body, ",")
				body, size = {}, 0
			end
			body[#body + 1] = entry
			size = size + #entry + 1
		end
	end
	if #body > 0 then parts[#parts + 1] = table.concat(body, ",") end
	for index, text in ipairs(parts) do
		Comms.Send("GE", { part = index, of = #parts, body = text }, { prio = 3, key = "GE" .. index, unique = true })
	end
end

function Gear.TellSoon(delay)
	if tellPlanned then return end
	tellPlanned = true
	ns.After(delay or 5, Tell)
end

Comms.On("GE", function(data, sender)
	local entry = worn[sender]
	if data.part == 1 or type(entry) ~= "table" then
		entry = { slots = {}, at = ns.Now() }
		worn[sender] = entry
	end
	entry.at = ns.Now()
	for text in data.body:gmatch("[^,]+") do
		local a, b, c, d = text:match("^([0-9a-z]+)%.([0-9a-z]+)%.([0-9a-z]*)%.(%-?[0-9a-z]*)$")
		local slot, id = U.FromBase36(a or ""), U.FromBase36(b or "")
		local enchant, suffix = (c == nil or c == "") and 0 or U.FromBase36(c), Signed(d)
		if slot and id and enchant and suffix and slot >= 1 and slot <= 19 and id >= 1 and id <= 99999999 then
			entry.slots[slot] = { id = id, enchant = enchant, suffix = suffix }
		end
	end
	ns.Fire("GEAR_CHANGED", sender)
end)

------------------------------------------------------------------------------------------------------------
-- What is known

-- What a member wears : { slots = { [slot] = { id, enchant, suffix } }, at }, or nil.
function Gear.Of(name)
	local entry = worn[name]
	return type(entry) == "table" and type(entry.slots) == "table" and entry or nil
end

-- The link of a worn item, for its real tooltip : "12345:1503:0:0:0:0:-12" (what follows "item:").
function Gear.ItemString(item)
	return item.id .. ":" .. (item.enchant or 0) .. ":0:0:0:0:" .. (item.suffix or 0)
end

-- An item's level, as the game says it ; nil when it does not (yet).
function Gear.ItemLevel(item)
	local get = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
	if type(get) ~= "function" then return nil end
	local level = Plain(Try(get, "item:" .. Gear.ItemString(item)))
	return (type(level) == "number" and level > 0) and level or nil
end

-- The average item level of what a member wears (shirt and tabard left out), and how many items it counts.
function Gear.Level(name)
	local entry = Gear.Of(name)
	if not entry then return nil end
	local sum, count = 0, 0
	for slot, item in pairs(entry.slots) do
		if not NOT_COUNTED[slot] then
			local level = Gear.ItemLevel(item)
			if level then sum, count = sum + level, count + 1 end
		end
	end
	if count == 0 then return nil end
	return math.floor(sum / count + 0.5), count
end

-- The members whose gear is known : roster members only, those online first, then by item level.
function Gear.Members()
	local out = {}
	for _, member in ipairs(ns.Roster.List()) do
		local entry = Gear.Of(member.name)
		if entry and next(entry.slots) ~= nil then out[#out + 1] = { name = member.name, class = member.class, level = member.level, online = member.online, at = entry.at, avg = Gear.Level(member.name) } end
	end
	table.sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		if (a.avg or 0) ~= (b.avg or 0) then return (a.avg or 0) > (b.avg or 0) end
		return a.name < b.name
	end)
	return out
end

------------------------------------------------------------------------------------------------------------
-- Enchants (0.25.0). A link carries the enchant's number ; its name comes from Data\Enchants.lua, written by
-- tools\dawnwatch_enchants.py from this build's own tables, the text its tooltip shows ("Crusader").

-- The enchant's name, or nil when this build's table does not know the number (or there is none).
function Gear.EnchantName(number)
	if type(number) ~= "number" or number <= 0 then return nil end
	return ns.Data and ns.Data.ENCHANTS and ns.Data.ENCHANTS[number] or nil
end

-- Slots that always take an enchant, whatever is in them : the head and legs (Dire Maul's librams, Zul'Gurub's
-- head and leg enchants), the shoulders (Zul'Gurub's signets, the Argent Dawn's), the back, chest, wrists, hands,
-- feet and the main hand (Enchanting). Neck, shirt, waist, rings, trinkets and tabard take none in this game.
local ALWAYS = { [1] = true, [7] = true, [3] = true, [15] = true, [5] = true, [9] = true, [10] = true, [8] = true, [16] = true }
-- The off hand : a shield or a weapon does, a thing held in the off hand does not (by its equip location).
local OFF_HAND = { INVTYPE_SHIELD = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_2HWEAPON = true }
-- The ranged slot : a bow, gun or crossbow takes a scope (weapon kinds 2, 3, 18) ; a wand, a thrown weapon, a relic
-- (idol, libram, totem) take nothing.
local SCOPED = { [2] = true, [3] = true, [18] = true }

local function Instant(id)
	local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	if type(get) ~= "function" then return nil end
	local _, _, _, equip, _, class, subclass = Try(get, id)
	return Plain(equip), tonumber(Plain(class)), tonumber(Plain(subclass))
end

-- Does what is in this slot take an enchant ? true, false, or nil when the game has not said what the item is.
function Gear.TakesEnchant(slot, item)
	if not item then return false end
	if ALWAYS[slot] then return true end
	if slot == 17 then
		local equip = Instant(item.id)
		if equip == "INVTYPE_HOLDABLE" then return false end
		if OFF_HAND[equip] then return true end
		return nil
	end
	if slot == 18 then
		local equip, class, subclass = Instant(item.id)
		if equip == "INVTYPE_RELIC" or equip == "INVTYPE_THROWN" then return false end
		if class == 2 and subclass then return SCOPED[subclass] == true end
		return nil
	end
	return false
end

-- How many of the member's items that take an enchant have one, and how many take one ; nil when none is known.
function Gear.Enchanted(name)
	local entry = Gear.Of(name)
	if not entry then return nil end
	local done, of = 0, 0
	for slot, item in pairs(entry.slots) do
		if Gear.TakesEnchant(slot, item) then
			of = of + 1
			if (item.enchant or 0) > 0 then done = done + 1 end
		end
	end
	if of == 0 then return nil end
	return done, of
end

-- Does the member wear an item whose name holds the text ?
function Gear.Wears(name, text)
	local entry = Gear.Of(name)
	if not entry or text == "" then return false end
	for _, item in pairs(entry.slots) do
		local itemName = Compat.ItemName(item.id)
		if itemName and U.Contains(itemName, text) then return true end
	end
	return false
end

function Gear.Describe()
	local count = 0
	for _, who in ipairs(Gear.Members()) do
		if who.name ~= ns.Me() then count = count + 1 end
	end
	local own = ns.Me() and Gear.Of(ns.Me())
	local items = 0
	for _ in pairs(own and own.slots or {}) do items = items + 1 end
	local names = 0
	for _ in pairs(ns.Data and ns.Data.ENCHANTS or {}) do names = names + 1 end
	return "your gear: " .. items .. " items read; " .. count .. " guildmates' gear known" .. (Store.Setting("shareGear") and "" or "; yours is not shared")
		.. "; " .. names .. " enchant names known; 3D model: " .. (type(IsUnitModelReadyForUI) == "function" and "can be drawn" or "NOT available")
end

local function Bind()
	local guild = Store.Guild()
	if not guild then
		worn = {}
		return
	end
	if type(guild.gear) ~= "table" then guild.gear = {} end
	worn = guild.gear
	for name, entry in pairs(worn) do
		if type(name) ~= "string" or type(entry) ~= "table" or type(entry.slots) ~= "table" then worn[name] = nil end
	end
end

function Gear.Init()
	ns.OnEvent("PLAYER_EQUIPMENT_CHANGED", function() Gear.TellSoon(10) end)
	-- names of items arrive late : the page draws again
	local planned = false
	ns.OnEvent("GET_ITEM_INFO_RECEIVED", function()
		if planned then return end
		planned = true
		ns.After(1, function()
			planned = false
			ns.Fire("GEAR_CHANGED")
		end)
	end)
end

function Gear.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("HELLO_SENT", function() Gear.TellSoon(4) end)
	Gear.TellSoon(6)
end
