-- Dawnwatch: My Gear's knowledge (0.41.0). The user, 2026-12-19 : "instead of 'bis and pre-bis' being the first thing
-- that comes up, i want current gear to be the first thing that comes up, and then i want there to be a potential/easy
-- upgrades section, that is dynamic and based on the players level/talents/situation ... it would just help lower
-- level players out if they could find easy ugprades from quests or dungeons near their level. maybe even cheap blues
-- on the auction house but i dont want to rely on world drops too much for lower levels because they may be expensive
-- and easily replaced." The page is UI\MyGearTab.lua.
--
-- What the player wears, each item scored for their spec at their level (100 : the best item of the data they may
-- wear now in that slot), its weak spots (an empty slot something easy would fill, an item far below their level, a
-- missing enchant from level 50) ; and easy upgrades, each with where to get it, the easiest first :
--   yours    in the bags, or the bank as last seen (the game's own numbers for the item, its suffix too)
--   quest    a reward of a quest in the quest log (the game tells it : certain)
--   dungeon  a drop of a dungeon near the player's level (AtlasLoot's lists) ; inside a dungeon, its own first
--   crafted  made by a guildmate (the Crafters page's data)
--   auction  a green or blue that binds when equipped, with a price under a cap that grows with level (the shared
--            Auctionator prices) ; kept short and last, and only for a big gain
-- The data : Dawnwatch_Data\Levelling.lua, written by tools\dawnwatch_levelling.py from the game's own tables and
-- AtlasLoot (the Gear Guide's way of working out an item's numbers). Nothing here is told to the guild.
local ADDON, ns = ...

local U, Compat, Store = ns.Util, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Upgrades = ns.Part("Upgrades")

Upgrades.SOURCES = {
	{ "yours", "Already yours", "In your bags or bank: put it on." },
	{ "quest", "Your quest log", "A reward of a quest you have: the game says so, so it is certain." },
	{ "dungeon", "Dungeons near your level", "Drops of dungeons for about your level, with the boss." },
	{ "crafted", "A guildmate crafts it", "Made by someone in the guild (the Crafters page): ask them." },
	{ "auction", "Cheap on the auction house", "Greens and blues that bind when equipped, under a price cap for your level, only for a big gain." },
}
local SOURCE_RANK = {}
for index, source in ipairs(Upgrades.SOURCES) do SOURCE_RANK[source[1]] = index end
Upgrades.SOURCE_RANK = SOURCE_RANK

Upgrades.PER_SLOT = 3          -- the best few of a slot from each source
Upgrades.AHEAD = 2             -- items for the next two levels, marked "at 24"
Upgrades.DUNGEON_BELOW = 10    -- a dungeon's drop counts while its required level is at most this far below the player's
Upgrades.ENCHANT_FROM = 50     -- a missing enchant is marked from this level (gear changes too fast below it)
Upgrades.WEAK_BELOW = 6        -- an item whose item level is this far below the player's level is a weak spot (from level 15)
Upgrades.WEAK_FROM = 15
Upgrades.MIN_GAIN = 2          -- points of 100 an upgrade must add
Upgrades.QUALITY_RGB = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

-- The auction house (the user : "maybe even cheap blues ... i dont want to rely on world drops too much for lower
-- levels") : a cap of level x level x 50 copper (level 20 : 2g ; 40 : 8g ; 58 : 16g 82s), a gain of 20 points below
-- level 40 and 10 from it, and at most 3 such upgrades below level 20, 5 below 40, 8 from 40 ; one a slot.
function Upgrades.PriceCap(level) return math.floor((level or 1) ^ 2 * 50) end
function Upgrades.AuctionGain(level) return (level or 1) < 40 and 20 or 10 end
function Upgrades.AuctionMax(level) return (level or 1) < 20 and 3 or ((level or 1) < 40 and 5 or 8) end

local CLASS_BITS = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local LATE_ARMOUR = { HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 } -- mail, plate : from level 40 only

-- The doll (Guide.DOLL's order) and the data's slots each doll slot takes
local DOLL = {
	{ 1, "Head", "HEAD" }, { 2, "Neck", "NECK" }, { 3, "Shoulder", "SHOULDER" }, { 15, "Back", "BACK" },
	{ 5, "Chest", "CHEST" }, { 9, "Wrist", "WRIST" }, { 10, "Hands", "HANDS" }, { 6, "Waist", "WAIST" },
	{ 7, "Legs", "LEGS" }, { 8, "Feet", "FEET" }, { 11, "Ring", "FINGER" }, { 12, "Ring", "FINGER" },
	{ 13, "Trinket", "TRINKET" }, { 14, "Trinket", "TRINKET" }, { 16, "Main Hand", "MAINHAND" }, { 17, "Off Hand", "OFFHAND" },
	{ 18, "Ranged", "RANGED" },
}
Upgrades.DOLL = DOLL
local WORD = {}
for _, slot in ipairs(DOLL) do WORD[slot[1]] = slot[2] end
function Upgrades.SlotWord(slot) return WORD[slot] or "?" end

-- The game's equip locations, to the data's slots (an item the data does not have)
local EQUIP_SLOT = {
	INVTYPE_HEAD = "HEAD", INVTYPE_NECK = "NECK", INVTYPE_SHOULDER = "SHOULDER", INVTYPE_CLOAK = "BACK", INVTYPE_CHEST = "CHEST",
	INVTYPE_ROBE = "CHEST", INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS", INVTYPE_WAIST = "WAIST", INVTYPE_LEGS = "LEGS",
	INVTYPE_FEET = "FEET", INVTYPE_FINGER = "FINGER", INVTYPE_TRINKET = "TRINKET", INVTYPE_WEAPON = "ONEHAND",
	INVTYPE_2HWEAPON = "TWOHAND", INVTYPE_WEAPONMAINHAND = "MAINHAND", INVTYPE_WEAPONOFFHAND = "OFFHAND", INVTYPE_SHIELD = "OFFHAND",
	INVTYPE_HOLDABLE = "OFFHAND", INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED", INVTYPE_THROWN = "RANGED",
	INVTYPE_RELIC = "RANGED",
}

-- What the game's item stats are called (C_Item.GetItemStats), to the data's short words ; ratings to percent with
-- the gear tool's factors (crit 14 a percent, hit 10, ...)
local LIVE = {
	ITEM_MOD_STRENGTH_SHORT = { "s" }, ITEM_MOD_AGILITY_SHORT = { "a" }, ITEM_MOD_STAMINA_SHORT = { "t" },
	ITEM_MOD_INTELLECT_SHORT = { "i" }, ITEM_MOD_SPIRIT_SHORT = { "p" }, ITEM_MOD_ATTACK_POWER_SHORT = { "ap" },
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = { "rap" }, ITEM_MOD_FERAL_ATTACK_POWER_SHORT = { "fap" }, ITEM_MOD_SPELL_POWER_SHORT = { "sp" },
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = { "sd" }, ITEM_MOD_SPELL_HEALING_DONE_SHORT = { "h" }, ITEM_MOD_MANA_REGENERATION_SHORT = { "mp" },
	ITEM_MOD_HEALTH_REGENERATION_SHORT = { "hp" }, ITEM_MOD_CRIT_RATING_SHORT = { "c", 14 }, ITEM_MOD_HIT_RATING_SHORT = { "x", 10 },
	ITEM_MOD_CRIT_MELEE_RATING_SHORT = { "mc", 14 }, ITEM_MOD_HIT_MELEE_RATING_SHORT = { "mx", 10 },
	ITEM_MOD_CRIT_SPELL_RATING_SHORT = { "sc", 14 }, ITEM_MOD_HIT_SPELL_RATING_SHORT = { "sx", 10 },
	ITEM_MOD_HASTE_RATING_SHORT = { "ha", 10 }, ITEM_MOD_EXPERTISE_RATING_SHORT = { "e", 10 }, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = { "d" },
	ITEM_MOD_DODGE_RATING_SHORT = { "dg", 12 }, ITEM_MOD_PARRY_RATING_SHORT = { "pa", 15 }, ITEM_MOD_BLOCK_RATING_SHORT = { "b", 5 },
	ITEM_MOD_BLOCK_VALUE_SHORT = { "bv" }, RESISTANCE0_NAME = { "ar" }, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = { "dps" },
	ITEM_MOD_SPELL_PENETRATION_SHORT = { "pe" },
}

------------------------------------------------------------------------------------------------------------
-- The data, loaded the first time it is asked for (Dawnwatch_Data, as the Gear Guide's)

local DATA
local function Data()
	if DATA then return DATA end
	DATA = Compat.BigData("LEVELLING") or {}
	return DATA
end

function Upgrades.Loaded() return Data().ITEMS ~= nil end
function Upgrades.Made() return Data().MADE or "?", Data().BUILD or "?" end

-- An item as the data has it : { id, slot, req, level, quality, kind, classes, side, binds, source = { kind, text },
-- stats (text) } ; nil when the data has not it.
local entries = {}
function Upgrades.Item(id)
	if entries[id] ~= nil then return entries[id] or nil end
	local row = Data().ITEMS and Data().ITEMS[id]
	if not row then
		entries[id] = false
		return nil
	end
	local source = Data().SOURCES and Data().SOURCES[row[9]]
	local entry = { id = id, slot = row[1], req = row[2], level = row[3], quality = row[4], kind = row[5], classes = row[6],
		side = row[7] > 0 and row[7] or nil, binds = row[8], source = source and { kind = source[1], text = source[2] } or nil, stats = row[10] }
	entries[id] = entry
	return entry
end

-- "s4a3t10ar89dps12.5" -> { s = 4, a = 3, t = 10, ar = 89, dps = 12.5 }
local cache = {}
local function Parse(text)
	if type(text) ~= "string" then return {} end
	local done = cache[text]
	if done then return done end
	done = {}
	for code, value in text:gmatch("(%a+)(%-?[%d%.]+)") do done[code] = (done[code] or 0) + (tonumber(value) or 0) end
	cache[text] = done
	return done
end
Upgrades.Parse = Parse

-- The game's own numbers for an item, from its link (a suffix's stats too) : { code = value } ; nil when it says none.
local function Live(link)
	local get = C_Item and C_Item.GetItemStats or GetItemStats
	if type(link) ~= "string" or type(get) ~= "function" then return nil end
	local stats = Plain(Try(get, link))
	if type(stats) ~= "table" then return nil end
	local out, any = {}, false
	for key, value in pairs(stats) do
		local map = type(key) == "string" and LIVE[key]
		if map and type(value) == "number" then
			out[map[1]] = (out[map[1]] or 0) + value / (map[2] or 1)
			any = true
		end
	end
	return any and out or nil
end
Upgrades.Live = Live

------------------------------------------------------------------------------------------------------------
-- The spec the upgrades are for

local function State()
	local state = Store.CharPart("mygear")
	if state.ahead == nil then state.ahead = true end
	return state
end

-- The player's own choice, else their talents' spec (Gear Guide), else their class's usual levelling spec.
function Upgrades.Spec()
	local class = ns.MyClass()
	local chosen = State().spec
	if chosen and ns.Guide.Spec(chosen) and ns.Guide.ClassOf(chosen) == class then return chosen, "chosen" end
	local talents = ns.Guide.TalentSpec()
	if talents then return talents, "talents" end
	local start = Data().START and Data().START[class or ""]
	if start and ns.Guide.Spec(start) then return start, "start" end
	local own = ns.Guide.SpecsOf(class or "")
	return own[1] and own[1].key or nil, "start"
end

function Upgrades.Choose(key)
	State().spec = key
	Upgrades.Dirty()
end

-- Show the items for the next two levels ?
function Upgrades.Ahead() return State().ahead ~= false end
function Upgrades.SetAhead(on)
	State().ahead = on and true or false
	Upgrades.Dirty()
end

------------------------------------------------------------------------------------------------------------
-- Scoring

-- What an item's stats are worth to a spec in a slot of the data, by the spec's levelling weights (melee crit and
-- hit count for melee, ranged and tanks ; spell crit and hit for casters and healers).
function Upgrades.Raw(stats, key, slot)
	local weights = Data().WEIGHTS and Data().WEIGHTS[key or ""]
	if not weights or type(stats) ~= "table" then return 0 end
	local role = Data().ROLES and Data().ROLES[key] or "melee"
	local spells = role == "caster" or role == "healer"
	local total = 0
	for code, value in pairs(stats) do
		local as = code
		if code == "mc" or code == "mx" then as = (not spells) and (code == "mc" and "c" or "x") or nil end
		if code == "sc" or code == "sx" then as = spells and (code == "sc" and "c" or "x") or nil end
		if as and weights[as] then total = total + weights[as] * value end
	end
	local dps = stats.dps
	if dps and dps > 0 then
		local weight
		if slot == "TWOHAND" then weight = weights.wth or weights.wmh
		elseif slot == "MAINHAND" or slot == "ONEHAND" then weight = weights.wmh
		elseif slot == "OFFHAND" then weight = weights.woh
		elseif slot == "RANGED" then weight = weights.wr end
		total = total + (weight or 0) * dps
	end
	return total
end

-- May the player wear the item now (or at `level`) ? Its classes, its side, mail and plate from 40, an off-hand weapon
-- only for a class that has learnt Dual Wield.
local function Wearable(entry, class, level, side)
	local bit = CLASS_BITS[class or ""]
	if not bit or math.floor((entry.classes or 0) / bit) % 2 ~= 1 then return false end
	if entry.side and side and entry.side ~= side then return false end
	local late = LATE_ARMOUR[class]
	if late and entry.kind == late and level < (Data().LEVEL_ARMOUR or 40) then return false end
	if entry.kind >= 100 and entry.slot == "OFFHAND" then
		local from = Data().DUAL_WIELD and Data().DUAL_WIELD[class]
		if not from or level < from then return false end
	end
	return true
end
Upgrades.Wearable = Wearable

-- The same for an item the data has not, from the game's own words : { slot, kind, req, classes } or nil.
local function Contains(list, value)
	for _, entry in ipairs(list or {}) do if entry == value then return true end end
	return false
end

local function Foreign(link, class, level)
	local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	local info = C_Item and C_Item.GetItemInfo or GetItemInfo
	if type(instant) ~= "function" or type(link) ~= "string" then return nil end
	local _, _, _, equip, _, classID, subclassID = Try(instant, link)
	equip, classID, subclassID = Plain(equip), tonumber(Plain(classID)), tonumber(Plain(subclassID))
	local slot = EQUIP_SLOT[equip or ""]
	if not slot or (classID ~= 2 and classID ~= 4) then return nil end
	local kind = classID == 4 and subclassID or (100 + (subclassID or 0))
	local allowed = classID == 4 and (Data().ARMOUR or {})[class or ""] or (Data().WEAPONS or {})[class or ""]
	if not Contains(allowed, subclassID) then return nil end
	local late = LATE_ARMOUR[class]
	if late and kind == late and level < (Data().LEVEL_ARMOUR or 40) then return nil end
	if kind >= 100 and slot == "OFFHAND" then
		local from = Data().DUAL_WIELD and Data().DUAL_WIELD[class]
		if not from or level < from then return nil end
	end
	local _, _, quality, itemLevel, minLevel = Try(info, link)
	return { slot = slot, kind = kind, req = tonumber(Plain(minLevel)) or 1, level = tonumber(Plain(itemLevel)),
		quality = tonumber(Plain(quality)) }
end

------------------------------------------------------------------------------------------------------------
-- What the player has

-- What the player wears : { [slot] = { id, enchant, suffix, link } }.
local function Worn()
	local out = {}
	for slot, item in pairs(ns.Gear.ReadOwn() or {}) do
		if WORD[slot] then
			item.link = Plain(Try(GetInventoryItemLink, "player", slot))
			out[slot] = item
		end
	end
	return out
end

-- The equippable items in the bags : { { id, link, bag, slot } }.
local function Bags()
	local out = {}
	local container = C_Container
	if type(container) ~= "table" or type(container.GetContainerNumSlots) ~= "function" then return out end
	local count = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")) or tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
	for bag = 0, count do
		local slots = tonumber(Plain(Try(container.GetContainerNumSlots, bag))) or 0
		for slot = 1, slots do
			local link = Plain(Try(container.GetContainerItemLink, bag, slot))
			local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
			if id then out[#out + 1] = { id = id, link = link, where = "bags" } end
		end
	end
	return out
end

-- The bank, as last seen (read when it opens) : equippable items' links, kept for the character.
local function ReadBank()
	local container = C_Container
	if type(container) ~= "table" or type(container.GetContainerNumSlots) ~= "function" then return end
	local bags = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")) or tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
	local bankBags = tonumber(rawget(_G, "NUM_BANKBAGSLOTS")) or 6
	local bank = Enum and Enum.BagIndex and Enum.BagIndex.Bank or -1
	local links, list = {}, { bank }
	for index = bags + 1, bags + bankBags do list[#list + 1] = index end
	for _, bag in ipairs(list) do
		local slots = tonumber(Plain(Try(container.GetContainerNumSlots, bag))) or 0
		for slot = 1, slots do
			local link = Plain(Try(container.GetContainerItemLink, bag, slot))
			local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
			if id then
				local equip = select(4, Try(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, link))
				if EQUIP_SLOT[Plain(equip) or ""] then links[#links + 1] = link end
			end
		end
	end
	local state = State()
	state.bank, state.bankAt = links, ns.Now()
	Upgrades.Dirty()
end
Upgrades.ReadBank = ReadBank

local function Bank()
	local out = {}
	for _, link in ipairs(State().bank or {}) do
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
		if id then
			-- still there ? (in the bank : counted with it, not in the bags)
			local bags, all = Compat.ItemCount(id)
			if not bags or all > bags then out[#out + 1] = { id = id, link = link, where = "bank" } end
		end
	end
	return out
end

-- The item rewards of the quests in the log : { { id, link, quest, questID, choice } }.
local function QuestRewards()
	local out = {}
	local log = C_QuestLog
	if type(log) ~= "table" or type(log.GetNumQuestLogEntries) ~= "function" then return out end
	local count = tonumber(Plain(Try(log.GetNumQuestLogEntries))) or 0
	for index = 1, count do
		local info = Plain(Try(log.GetInfo, index))
		local questID = type(info) == "table" and not info.isHeader and tonumber(Plain(info.questID))
		if questID then
			local title = Plain(info.title)
			for _, kind in ipairs({ "choice", "reward" }) do
				local many = Plain(Try(kind == "choice" and GetNumQuestLogChoices or GetNumQuestLogRewards, questID))
				for at = 1, (tonumber(many) or 0) do
					local id = select(6, Try(kind == "choice" and GetQuestLogChoiceInfo or GetQuestLogRewardInfo, at, questID))
					id = tonumber(Plain(id))
					local link = Plain(Try(GetQuestLogItemLink, kind, at, questID))
					if not id and type(link) == "string" then id = tonumber(link:match("item:(%d+)")) end
					if id then
						out[#out + 1] = { id = id, link = type(link) == "string" and link or nil, quest = type(title) == "string" and title or "?",
							questID = questID, choice = kind == "choice" and (tonumber(many) or 0) > 1 }
					end
				end
			end
		end
	end
	return out
end

-- The instance the player is in, folded ("the deadmines" -> "deadmines") ; nil outside one.
local ALIAS = { ["temple of atal'hakkar"] = "sunken temple" }
local function Plainly(name)
	name = U.Fold(tostring(name or "")):gsub("^the ", "")
	return ALIAS[name] or name
end
local function Instance()
	if not Compat.InInstance() then return nil end
	local name, kind = Try(GetInstanceInfo)
	name, kind = Plain(name), Plain(kind)
	if kind ~= "party" or type(name) ~= "string" then return nil end
	return Plainly(name)
end

------------------------------------------------------------------------------------------------------------
-- The upgrades

local result            -- the last worked out ; nil : to work out again
local dirtyAt

-- Each doll slot's data slots, for the weapons the player uses (`twoHand`), and whether it takes a weapon of the
-- off hand
local function SlotsOf(slot, twoHand)
	if slot == 16 then return twoHand and { TWOHAND = true } or { MAINHAND = true, ONEHAND = true } end
	if slot == 17 then return (not twoHand) and { OFFHAND = true, ONEHAND = true } or nil end
	for _, doll in ipairs(DOLL) do
		if doll[1] == slot then return { [doll[3]] = true } end
	end
	return nil
end

-- An item's stats : the data's first (both sides of a comparison on one scale), else the game's numbers for its link.
local function StatsOf(id, link)
	local entry = Upgrades.Item(id)
	if entry then return Parse(entry.stats) end
	return Live(link) or {}
end
Upgrades.StatsOf = StatsOf

-- The data slot a worn item is scored as in a doll slot (a weapon in the off hand : as an off hand)
local function AsSlot(slot, entry, foreign)
	local itemSlot = (entry and entry.slot) or (foreign and foreign.slot)
	if slot == 16 then return itemSlot == "TWOHAND" and "TWOHAND" or "MAINHAND" end
	if slot == 17 then return "OFFHAND" end
	return itemSlot
end

local function Link(id, link)
	if link then return link end
	return Compat.ItemLink(id)
end

function Upgrades.Compute()
	if result then return result end
	local key, why = Upgrades.Spec()
	local class, level, side = ns.MyClass(), Compat.Level() or 1, ns.Guide.Side()
	local out = { key = key, why = why, level = level, class = class, slots = {}, sources = {}, weak = 0, upgrades = 0, waiting = 0 }
	for _, source in ipairs(Upgrades.SOURCES) do out.sources[source[1]] = {} end
	result = out
	if not key or not Upgrades.Loaded() then return out end
	local ahead = Upgrades.Ahead() and Upgrades.AHEAD or 0
	local worn = Worn()
	local main = worn[16]
	local mainEntry = main and Upgrades.Item(main.id)
	local mainForeign = main and not mainEntry and Foreign(main.link, class, 99)
	local twoHand
	if main then
		twoHand = ((mainEntry and mainEntry.slot) or (mainForeign and mainForeign.slot)) == "TWOHAND"
	end

	-- every item the data has that the player may wear by the level shown, by its data slot, with its worth
	local bySlot = {}
	local best, soon = {}, {} -- data slot -> the most a wearable item is worth now (the 100 of the scores) ; with the levels ahead
	local dual = Data().DUAL_WIELD and Data().DUAL_WIELD[class or ""]
	local dualNow = dual ~= nil and level >= dual
	local function Top(map, as, raw) if raw > (map[as] or 0) then map[as] = raw end end
	for id, row in pairs(Data().ITEMS) do
		if row[2] <= level + ahead then
			local entry = Upgrades.Item(id)
			if Wearable(entry, class, math.max(level, entry.req), side) then
				local slot = entry.slot
				local raw = Upgrades.Raw(Parse(entry.stats), key, slot == "ONEHAND" and "MAINHAND" or slot)
				bySlot[slot] = bySlot[slot] or {}
				table.insert(bySlot[slot], { entry = entry, raw = raw })
				local as = slot == "ONEHAND" and "MAINHAND" or slot
				local offRaw = slot == "ONEHAND" and dualNow and Upgrades.Raw(Parse(entry.stats), key, "OFFHAND") or nil
				Top(soon, as, raw)
				if offRaw then Top(soon, "OFFHAND", offRaw) end
				if entry.req <= level and Wearable(entry, class, level, side) then
					Top(best, as, raw)
					if offRaw then Top(best, "OFFHAND", offRaw) end
				end
			end
		end
	end
	for as, raw in pairs(soon) do if not best[as] then best[as] = raw end end
	best.ONEHAND = best.MAINHAND
	if twoHand == nil then
		-- nothing in the main hand : the weapons that would score more at this level
		local off = math.max(best.OFFHAND or 0, 0)
		twoHand = (best.TWOHAND or 0) > (best.MAINHAND or 0) + off
	end
	out.twoHand = twoHand
	local function Scale(raw, as)
		local top = best[as] or 0
		if top <= 0 then return nil end
		return math.floor(raw * 100 / top + 0.5)
	end

	-- the worn items, scored
	local sumLevels, counted = 0, 0
	for _, doll in ipairs(DOLL) do
		local slot = doll[1]
		local item = worn[slot]
		local row = { slot = slot, label = doll[2], ups = {} }
		out.slots[slot] = row
		if slot == 17 and twoHand then
			row.blocked = true
		elseif item then
			local entry = Upgrades.Item(item.id)
			local foreign = not entry and Foreign(item.link, class, 99) or nil
			local as = AsSlot(slot, entry, foreign)
			local raw = Upgrades.Raw(StatsOf(item.id, item.link), key, as)
			local itemLevel = ns.Gear.ItemLevel(item) or (entry and entry.level) or (foreign and foreign.level)
			row.worn = { id = item.id, link = Link(item.id, item.link), enchant = item.enchant, suffix = item.suffix, raw = raw,
				score = Scale(raw, as), level = itemLevel, req = (entry and entry.req) or (foreign and foreign.req), as = as }
			if itemLevel then sumLevels, counted = sumLevels + itemLevel, counted + 1 end
			if level >= Upgrades.WEAK_FROM and itemLevel and itemLevel < level - Upgrades.WEAK_BELOW then
				row.weak = "item level " .. itemLevel .. ", well below your level"
			end
			if level >= Upgrades.ENCHANT_FROM and (item.enchant or 0) == 0 and ns.Gear.TakesEnchant(slot, item) then
				row.noEnchant = true
				row.weak = row.weak or "no enchant"
			end
		end
	end
	out.average = counted > 0 and math.floor(sumLevels / counted + 0.5) or nil

	-- the doll slot an upgrade goes to : its own, or of two rings, trinkets or (dual wielding) weapons, the one it
	-- gains most over ; and how much it gains (points of 100 over what is worn there)
	-- (req : the level it asks for ; a weapon for the off hand needs Dual Wield by then)
	local function Place(itemSlot, stats, req)
		local targets
		local offOK = dual ~= nil and math.max(level, req or 1) >= dual
		if itemSlot == "FINGER" then targets = { 11, 12 }
		elseif itemSlot == "TRINKET" then targets = { 13, 14 }
		elseif itemSlot == "TWOHAND" then targets = twoHand and { 16 } or {}
		elseif itemSlot == "MAINHAND" then targets = (not twoHand) and { 16 } or {}
		elseif itemSlot == "ONEHAND" then targets = (not twoHand) and (offOK and { 16, 17 } or { 16 }) or {}
		elseif itemSlot == "OFFHAND" then targets = (not twoHand) and { 17 } or {}
		else
			for _, doll in ipairs(DOLL) do if doll[3] == itemSlot then targets = { doll[1] } break end end
		end
		local bestSlot, bestGain, bestScore
		for _, slot in ipairs(targets or {}) do
			local row = out.slots[slot]
			local scoreAs = slot == 17 and "OFFHAND" or (itemSlot == "ONEHAND" and "MAINHAND" or itemSlot)
			local mine = Scale(Upgrades.Raw(stats, key, scoreAs), scoreAs)
			local theirs = row.worn and Scale(row.worn.raw, scoreAs) or 0
			if mine and (not bestGain or mine - (theirs or 0) > bestGain) then bestSlot, bestGain, bestScore = slot, mine - (theirs or 0), mine end
		end
		return bestSlot, bestGain, bestScore
	end

	local listed = {}       -- [slot .. ":" .. id] : once in a slot, in its easiest source
	local inside = Instance()
	local function Offer(source, id, link, itemSlot, stats, extra)
		local entry = Upgrades.Item(id)
		local slot, gain, score = Place(itemSlot, stats, (extra and extra.req) or (entry and entry.req))
		if not slot or not gain or gain < Upgrades.MIN_GAIN then return nil end
		local seen = slot .. ":" .. id
		if listed[seen] then return nil end
		local up = { id = id, link = link, slot = slot, gain = gain, score = score, source = source,
			where = entry and entry.source and entry.source.text or nil, req = extra and extra.req or (entry and entry.req) or nil,
			quality = entry and entry.quality or (extra and extra.quality), level = entry and entry.level or (extra and extra.level) }
		for field, value in pairs(extra or {}) do up[field] = value end
		up.at = up.req and up.req > level and up.req or nil
		up.fills = out.slots[slot].worn == nil or nil -- an empty slot : nothing to gain over
		listed[seen] = true
		return up
	end
	local function Keep(up)
		if not up then return end
		table.insert(out.slots[up.slot].ups, up)
		table.insert(out.sources[up.source], up)
	end

	-- 1. already yours : the bags, the bank
	local held = {}
	for _, list in ipairs({ Bags(), Bank() }) do
		for _, item in ipairs(list) do
			local entry = Upgrades.Item(item.id)
			local foreign = not entry and Foreign(item.link, class, level + ahead) or nil
			local req = (entry and entry.req) or (foreign and foreign.req)
			local fits = entry and Wearable(entry, class, math.max(level, entry.req), side) or foreign ~= nil
			if fits and req and req <= level + ahead then
				local itemSlot = (entry and entry.slot) or foreign.slot
				local up = Offer("yours", item.id, item.link, itemSlot, StatsOf(item.id, item.link), { held = item.where, req = req,
					quality = foreign and foreign.quality, level = foreign and foreign.level })
				if up then
					held[item.id] = true
					Keep(up)
				end
			end
		end
	end

	-- 2. the quest log
	for _, reward in ipairs(QuestRewards()) do
		local entry = Upgrades.Item(reward.id)
		local foreign = not entry and reward.link and Foreign(reward.link, class, level + ahead) or nil
		if not entry and not foreign and not reward.link then out.waiting = out.waiting + 1 end
		local req = (entry and entry.req) or (foreign and foreign.req)
		local fits = entry and Wearable(entry, class, math.max(level, entry.req), side) or foreign ~= nil
		if fits and req and req <= level + ahead then
			local itemSlot = (entry and entry.slot) or foreign.slot
			Keep(Offer("quest", reward.id, reward.link, itemSlot, StatsOf(reward.id, reward.link), { quest = reward.quest, questID = reward.questID,
				choice = reward.choice, req = req, quality = foreign and foreign.quality, level = foreign and foreign.level }))
		end
	end

	-- 3-5. the data : dungeons near the level, guildmates' crafts, the auction house
	local auction = {}
	for itemSlot, list in pairs(bySlot) do
		table.sort(list, function(a, b) if a.raw ~= b.raw then return a.raw > b.raw end return a.entry.id < b.entry.id end)
		local counts = {}
		for _, candidate in ipairs(list) do
			local entry = candidate.entry
			local kind = entry.source and entry.source.kind
			local source
			if held[entry.id] then
				source = nil
			elseif kind == "dungeon" and entry.req >= level - Upgrades.DUNGEON_BELOW and not entry.source.text:find(": Trash") then
				source = "dungeon" -- (a boss's : trash drops are chance, not easy ; one that binds when equipped may come up for the auction house)
			elseif kind == "crafted" then
				local makers = ns.Guide.Makers(entry.id)
				if makers then source = "crafted" elseif not Compat.ItemName(entry.id) then out.waiting = out.waiting + 1 end
			end
			if not source and entry.binds == 2 and entry.quality >= 2 and entry.quality <= 3 then source = "auction" end
			local extra
			if source == "dungeon" then
				local dungeon = entry.source.text:match("^([^:]+)")
				extra = { dungeon = dungeon, here = inside ~= nil and Plainly(dungeon) == inside or nil }
			elseif source == "crafted" then
				extra = { makers = ns.Guide.Makers(entry.id) }
			end
			-- the best few of each source (twice the slot's share : two rings, two trinkets) ; inside a dungeon, all of
			-- its own drops ; for the auction house more, as only those with a known price under the cap are kept
			local share = source == "auction" and 6 or Upgrades.PER_SLOT * 2
			if source and ((counts[source] or 0) < share or (extra and extra.here)) then
				local up = Offer(source, entry.id, nil, itemSlot, Parse(entry.stats), extra)
				if up then
					counts[source] = (counts[source] or 0) + 1
					if source == "auction" then auction[#auction + 1] = up else Keep(up) end
				end
			end
		end
	end
	-- the auction house : a price known and under the cap, a big gain, the best few ; the rest asked for
	local cap, gainNeeded, want = Upgrades.PriceCap(level), Upgrades.AuctionGain(level), {}
	table.sort(auction, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.id < b.id end)
	local taken, slots = 0, {}
	for _, up in ipairs(auction) do
		if up.gain >= gainNeeded and not slots[up.slot] and taken < Upgrades.AuctionMax(level) then
			local price = ns.Prices and ns.Prices.Best(up.id)
			if price and price.p <= cap then
				up.price = price
				slots[up.slot], taken = true, taken + 1
				Keep(up)
			elseif not price and #want < 20 then
				want[#want + 1] = up.id
			end
		end
	end
	if #want > 0 and ns.Prices then ns.Prices.Want(want) end
	out.priceCap, out.asked = cap, #want

	-- in order : each slot's best gain first, the current dungeon's first ; each source's list the same ; the best few
	local function Order(a, b)
		if (a.here and 1 or 0) ~= (b.here and 1 or 0) then return a.here ~= nil end
		if a.gain ~= b.gain then return a.gain > b.gain end
		return a.id < b.id
	end
	for _, row in pairs(out.slots) do
		table.sort(row.ups, function(a, b)
			if SOURCE_RANK[a.source] ~= SOURCE_RANK[b.source] then return SOURCE_RANK[a.source] < SOURCE_RANK[b.source] end
			return Order(a, b)
		end)
		local perSource, kept = {}, {}
		for _, up in ipairs(row.ups) do
			perSource[up.source] = (perSource[up.source] or 0) + 1
			if perSource[up.source] <= Upgrades.PER_SLOT then kept[#kept + 1] = up end
		end
		row.ups = kept
		if #kept > 0 then out.upgrades = out.upgrades + 1 end
		if not row.worn and not row.blocked and #kept > 0 then row.weak = "empty: something easy fills it" end
		if row.weak then out.weak = out.weak + 1 end
	end
	for name, list in pairs(out.sources) do
		local keep = {}
		for _, up in ipairs(list) do
			for _, kept in ipairs(out.slots[up.slot].ups) do
				if kept == up then keep[#keep + 1] = up break end
			end
		end
		table.sort(keep, Order)
		out.sources[name] = keep
	end
	return out
end

-- The upgrades are worked out again the next time they are asked for, and the page told (once, a moment later).
function Upgrades.Dirty()
	result = nil
	if dirtyAt then return end
	dirtyAt = ns.Uptime()
	ns.After(0.5, function()
		dirtyAt = nil
		ns.Fire("UPGRADES_CHANGED")
	end)
end

------------------------------------------------------------------------------------------------------------

function Upgrades.Describe()
	if not Upgrades.Loaded() then return "My Gear: no levelling data (the Dawnwatch_Data addon is missing or turned off)" end
	local count = 0
	for _ in pairs(Data().ITEMS) do count = count + 1 end
	local out = Upgrades.Compute()
	local spec = out.key and ns.Guide.Spec(out.key)
	local bySource = {}
	for _, source in ipairs(Upgrades.SOURCES) do bySource[#bySource + 1] = source[1] .. " " .. #out.sources[source[1]] end
	return "My Gear: " .. count .. " levelling items (data of " .. tostring(Data().MADE) .. "); for "
		.. (spec and (spec.name .. " " .. (U.ClassName(spec.class) or "")) or "?") .. " (" .. tostring(out.why) .. ") at level " .. out.level
		.. "; upgrades in " .. out.upgrades .. " slots (" .. table.concat(bySource, ", ") .. "); weak spots " .. out.weak
		.. (out.average and ("; average item level " .. out.average) or "")
end

function Upgrades.Init()
	for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP",
		"CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		ns.OnEvent(event, function() Upgrades.Dirty() end)
	end
	ns.OnEvent("BANKFRAME_OPENED", function() ReadBank() end)
	ns.OnEvent("PLAYERBANKSLOTS_CHANGED", function() ReadBank() end)
	-- an item's name or numbers arrived : once, a little later, for all that arrive together
	ns.OnEvent("GET_ITEM_INFO_RECEIVED", function() if result and result.waiting > 0 then Upgrades.Dirty() end end)
	ns.Listen("PRICES_CHANGED", function() Upgrades.Dirty() end)
	ns.Listen("ARTISANS_CHANGED", function() Upgrades.Dirty() end)
end

function Upgrades.Login()
	ns.Commands.Add("mygear", function() ns.Fire("OPEN_MYGEAR") end,
		"/dw mygear - what you wear, scored for your level and spec, and easy upgrades: your bags, your quest log, dungeons near your level, guild crafters, cheap auctions")
end
