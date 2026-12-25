-- Dawnwatch: the Gear Guide's knowledge (0.27.0). The user, 2026-12-03 : "a way to view your raid Pre-Bis, bis, tier
-- 0.5 set, etc. ... i want it to be easy to look at recommended prebis, top 10 items below prebis, bis, top 5 below
-- bis, tier 0.5 sets, pvp sets, etc. so that a person can make their own loadouts as well". The plan :
-- docs\dawnwatch-0.24-plan.md, part E. The data : Dawnwatch_Data\GearGuide.lua, written by tools\dawnwatch_gear.py from the
-- game's own tables, AtlasLoot's lists (where an item comes from) and Method.gg's and Wowhead's WoW Forever guides
-- (docs\dawnwatch-gear-data.md says what it stands on and how the scores are made).
--
-- Here : the specs and their guides ; each slot's lists for a guide (its own picks, the next best by Dawnwatch's
-- score, PvP rewards, the guide's further tables) ; the guide's picks on a paper doll ; what the player has of an
-- item, who in the guild makes it or wears it ; the sets ; and the player's own loadouts, kept per character, copied
-- out and pasted in as a line of text. Nothing here is told to the guild. The page is UI\GuideTab.lua.
--
-- 0.33.0 (the user, 2026-12-11 : "since the raids are out now, we want to have a 'bis' (from the new bosses (confirmed
-- loot)) and then pre-bis for people gearing up for raids" ; "horde only items should not show for alliance
-- characters, vice versa" ; "take into account character racials too") : two phases, Raid BiS (WoW Forever's raids'
-- confirmed loot and tier 1, by Dawnwatch's score) and Pre-raid ; only the player's side's items (a guide's pick for
-- the other side becomes this side's version where there is one) ; Dawnwatch's picks made for a race (its racials
-- counted, hit up to the spec's aim less the race's own), the player's own to start.
local ADDON, ns = ...

local U, Compat, Store = ns.Util, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Guide = ns.Part("Guide")

-- The guide's tables live in the load-on-demand addon Dawnwatch_Data (0.31.0) : DATA stands in for them and loads
-- them, with the index below, the first time anything reads a field of it (the Gear Guide page, the Gear page's
-- marks on the player's own gear, /dw diag). Until then they take no memory.
local Ready
local DATA = setmetatable({}, { __index = function(_, key)
	return Ready()[key]
end })

-- The phases the lists are for (0.33.0) : "raid", the best with the loot WoW Forever's raids (The Barrow Deeps, Hyjal
-- Summit, Onyxia's Lair, opened on 9 December 2026) are known to drop and tier 1, by Dawnwatch's score, or Wowhead's raid
-- sets (0.39.2, read on 16 December 2026 ; Method.gg had raid lists for 3 of its 27 specs then) ; "pre", before the
-- raids : the guides' lists and the score's.
Guide.PHASES = { { "raid", "Raid BiS" }, { "pre", "Pre-raid" } }
Guide.NEXT = 10            -- how many of the next best a slot lists before the raids
Guide.RAID_NEXT = 5        -- below a raid BiS (the user, 2026-12-03 : "bis, top 5 below bis")
Guide.MAX_LOADOUTS = 20
Guide.NAME_LETTERS = 32
Guide.EXPORT = "Dawnwatch loadout 1"
Guide.FIND_MAX = 40        -- how many items a search by name lists

-- The paper doll : the game's slot number, its word, the slot of the data (the main hand's is TWOHAND when the
-- weapons are a two-hander), in the character pane's order without the shirt and tabard.
Guide.DOLL = {
	{ 1, "Head", "HEAD" }, { 2, "Neck", "NECK" }, { 3, "Shoulder", "SHOULDER" }, { 15, "Back", "BACK" },
	{ 5, "Chest", "CHEST" }, { 9, "Wrist", "WRIST" }, { 10, "Hands", "HANDS" }, { 6, "Waist", "WAIST" },
	{ 7, "Legs", "LEGS" }, { 8, "Feet", "FEET" }, { 11, "Ring", "FINGER" }, { 12, "Ring", "FINGER" },
	{ 13, "Trinket", "TRINKET" }, { 14, "Trinket", "TRINKET" }, { 16, "Main Hand", "MAINHAND" }, { 17, "Off Hand", "OFFHAND" },
	{ 18, "Ranged", "RANGED" },
}
local DOLL_OF = {}
for _, slot in ipairs(Guide.DOLL) do DOLL_OF[slot[1]] = slot end
-- where an item of a slot of the data goes on the doll (the first ring or trinket slot ; a two-hander : the main hand)
local SLOT_TO_DOLL = { HEAD = 1, NECK = 2, SHOULDER = 3, BACK = 15, CHEST = 5, WRIST = 9, HANDS = 10, WAIST = 6, LEGS = 7,
	FEET = 8, FINGER = 11, TRINKET = 13, MAINHAND = 16, ONEHAND = 16, TWOHAND = 16, OFFHAND = 17, RANGED = 18 }
Guide.SLOT_TO_DOLL = SLOT_TO_DOLL

-- Wowhead's ranks, as its tables say them
Guide.RANKS = { B = "BiS", R = "Great", G = "Good", O = "Option" }

Guide.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CLASS_BITS = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local ALL_CLASSES = 32767

Guide.SET_KINDS = {
	{ "tier1", "Tier 1 (raid tokens)" }, { "dungeon2", "Dungeon set 2 (tier 0.5)" }, { "dungeon1", "Dungeon set 1 (tier 0)" }, { "pvp", "PvP sets" },
	{ "crafted", "Crafted sets" }, { "other", "Other sets" },
}

------------------------------------------------------------------------------------------------------------
-- The data, indexed once

local specs, specsOfClass, setOf, lookups, items = {}, {}, {}, {}, {}

local loaded -- the real tables once asked for ; an empty table when Dawnwatch_Data is not there
function Ready()
	if loaded then return loaded end
	loaded = ns.Compat.BigData("GEARGUIDE") or {}
	setmetatable(DATA, { __index = loaded })
	for _, spec in ipairs(loaded.SPECS or {}) do
		specs[spec.key] = spec
		specsOfClass[spec.class] = specsOfClass[spec.class] or {}
		table.insert(specsOfClass[spec.class], spec)
	end
	for _, set in ipairs(loaded.SETS or {}) do
		for _, item in ipairs(set.items or {}) do setOf[item] = set end
	end
	return loaded
end

-- Is the guide's data there ? (Asking loads it.)
function Guide.Loaded() Ready() return next(specs) ~= nil end

function Guide.Spec(key) Ready() return specs[key] end
function Guide.SpecsOf(class) Ready() return specsOfClass[class] or {} end
function Guide.ClassOf(key) Ready() return specs[key] and specs[key].class or nil end
function Guide.Made() return DATA and DATA.MADE or "?", DATA and DATA.BUILD or "?" end

-- An item as the data knows it : { slot, level, quality, source, random, classes, side, twin } ; nil when the data does
-- not have it. `level` nil : not in the client's data ; `random` : its stats come from the suffix each copy drops with ;
-- `classes` : the bits of the classes that can wear it (nil : not known) ; `side` : 1 when only the Alliance may have
-- it, 2 the Horde, nil both ; `twin` : its version for the other side.
function Guide.Item(id)
	if items[id] ~= nil then return items[id] or nil end
	local entry = DATA and DATA.ITEMS and DATA.ITEMS[id]
	if not entry then
		items[id] = false
		return nil
	end
	local item = { id = id, slot = entry[1], level = (entry[2] or 0) > 0 and entry[2] or nil, quality = entry[3],
		source = entry[4] and DATA.SOURCES[entry[4]] or nil, random = entry[5] == 1, classes = (entry[6] or 0) > 0 and entry[6] or nil,
		side = (entry[7] or 0) > 0 and entry[7] or nil, twin = (entry[8] or 0) > 0 and entry[8] or nil }
	items[id] = item
	return item
end

-- The set an item belongs to, or nil.
function Guide.SetOf(id) Ready() return setOf[id] end

------------------------------------------------------------------------------------------------------------
-- The player's side (0.33.0)

local SIDES = { Alliance = 1, Horde = 2 }
Guide.SIDE_NAMES = { "Alliance", "Horde" }

-- 1 Alliance, 2 Horde ; nil when the client does not say (then every item shows).
function Guide.Side()
	return SIDES[Plain(Try(UnitFactionGroup, "player")) or ""]
end

-- May the player's side have the item ? (Not when only the other side may.) Items the data does not know : yes.
function Guide.ForSide(id, side)
	side = side or Guide.Side()
	local item = side and Guide.Item(id)
	return not (item and item.side and item.side ~= side)
end

-- The item for the player's side : itself, its version for this side, or nil when only the other side may have it.
function Guide.OnSide(id, side)
	side = side or Guide.Side()
	if Guide.ForSide(id, side) then return id end
	local item = Guide.Item(id)
	if item and item.twin and Guide.ForSide(item.twin, side) then return item.twin end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Specs and guides

-- The guides of a spec : Method.gg's, Wowhead's (a choice for each tab of its guide), and Dawnwatch's own order by
-- score. { { key, name, credit, url, variant, set }, ... } (set : the name of one of Wowhead's raid sets, 0.39.2)
function Guide.GuidesOf(key, phase)
	Ready()
	local spec, out = specs[key], {}
	if not spec then return out end
	if (phase or Guide.Phase()) == "raid" then
		-- Dawnwatch's score first (its picks count the player's race), then Wowhead's raid sets (0.39.2 : read on 16
		-- December 2026 ; Method.gg's raid lists were not written for most specs then)
		out[1] = { key = "score", name = "Dawnwatch's score", credit = "Dawnwatch's own weights for the spec's stats, with the raids' "
			.. "confirmed loot (AtlasLoot, and the drops wowtbc.gg's and Method.gg's loot tables agree on) and tier 1, as the "
			.. "game's data had them on 16 December 2026 (docs: dawnwatch-gear-data.md)" }
		local sets = spec.whRaidSets
		if spec.whRaid and type(sets) == "table" then
			for index, name in ipairs(sets) do
				out[#out + 1] = { key = index == 1 and "wowhead" or ("wowhead:" .. name), name = "Wowhead: " .. name, set = name,
					credit = spec.whRaid, url = spec.whurl, variant = index > 1 and name or nil }
			end
		end
		return out
	end
	if spec.guide then out[#out + 1] = { key = "method", name = "Method.gg", credit = spec.guide, url = spec.url } end
	if spec.wowhead then
		local variants = spec.whVariants
		if type(variants) == "table" and #variants > 1 then
			for index, variant in ipairs(variants) do
				out[#out + 1] = { key = index == 1 and "wowhead" or ("wowhead:" .. variant), name = "Wowhead: " .. variant,
					credit = spec.wowhead, url = spec.whurl, variant = index > 1 and variant or nil }
			end
		else
			out[#out + 1] = { key = "wowhead", name = "Wowhead", credit = spec.wowhead, url = spec.whurl }
		end
	end
	out[#out + 1] = { key = "score", name = "Dawnwatch's score", credit = "Dawnwatch's own weights for the spec's stats (docs: dawnwatch-gear-data.md)" }
	return out
end

function Guide.GuideOf(key, guideKey)
	for _, guide in ipairs(Guide.GuidesOf(key)) do
		if guide.key == guideKey then return guide end
	end
	return nil
end

-- The spec the player's talents point at : the tree with the most points, matched by its first word to one of the
-- class's specs (Feral Combat : the cat's list ; the bear's is a choice away). nil when the client does not say.
function Guide.TalentSpec()
	Ready()
	local own = specsOfClass[ns.MyClass() or ""]
	local get = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo
	if not own or type(get) ~= "function" then return nil end
	local best, most = nil, 0
	for index = 1, 4 do
		local _, name, _, _, _, _, points = Try(get, index)
		name, points = Plain(name), Plain(points)
		if type(name) == "string" and type(points) == "number" and points > most then best, most = name, points end
	end
	if not best then return nil end
	local word = U.Fold(best):match("^(%S+)")
	for _, spec in ipairs(own) do
		if U.Fold(spec.name):match("^(%S+)") == word then return spec.key end
	end
	return nil
end

-- What the player chose last : { spec, guide, weapons = { [spec] = "2h" or "1h" }, view, phase, race }, kept per
-- character.
local function State()
	local state = Store.CharPart("guide")
	if type(state.weapons) ~= "table" then state.weapons = {} end
	return state
end

-- The spec and guide shown : the player's choice, else their talents' spec (else their class's first) and its
-- first guide.
function Guide.Chosen()
	Ready()
	local state = State()
	local key = specs[state.spec or ""] and state.spec or Guide.TalentSpec()
	if not key then
		local own = specsOfClass[ns.MyClass() or ""] or (DATA and DATA.SPECS) or {}
		key = own[1] and own[1].key or nil
	end
	local guideKey = Guide.Phase() == "raid" and state.raidGuide or state.guide
	if not key or not Guide.GuideOf(key, guideKey or "") then
		local guides = Guide.GuidesOf(key)
		guideKey = guides[1] and guides[1].key or "score"
	end
	return key, guideKey
end

function Guide.Choose(key, guideKey)
	Ready()
	local state = State()
	if key and specs[key] then
		if state.spec ~= key then state.guide, state.raidGuide = nil, nil end
		state.spec = key
	end
	-- (0.39.2) each phase keeps its own choice : the raids' guides are other lists than those before them
	if guideKey then
		if Guide.Phase() == "raid" then state.raidGuide = guideKey else state.guide = guideKey end
	end
	ns.Fire("GUIDE_CHANGED")
end

-- Has the data the raids' lists ? (A Dawnwatch_Data older than 0.33.0 has not.)
function Guide.HasRaid() Ready() return DATA.PICKS ~= nil end

-- The phase shown : "raid" (to start, now the raids are open) or "pre".
function Guide.Phase()
	local phase = State().phase
	if not Guide.HasRaid() then return "pre" end
	return phase == "pre" and "pre" or "raid"
end

function Guide.SetPhase(phase)
	if phase ~= "pre" and phase ~= "raid" then return end
	State().phase = phase
	ns.Fire("GUIDE_CHANGED")
end

function Guide.PhaseName(phase)
	phase = phase or Guide.Phase()
	for _, entry in ipairs(Guide.PHASES) do
		if entry[1] == phase then return entry[2] end
	end
	return "?"
end

-- How many of the next best a slot lists in a phase.
function Guide.NextCount(phase) return (phase or Guide.Phase()) == "raid" and Guide.RAID_NEXT or Guide.NEXT end

-- What the raids' lists stand on : "The Barrow Deeps, Hyjal Summit and Onyxia's Lair" ; and the bosses no loot is
-- known for yet : { "Del'lynar Songwood (The Barrow Deeps)", ... }.
function Guide.Raids()
	Ready()
	local names, unknown = {}, {}
	for _, raid in ipairs(DATA.RAIDS or {}) do
		names[#names + 1] = raid.name
		for _, boss in ipairs(raid.bosses or {}) do
			if (boss[2] or 0) == 0 then unknown[#unknown + 1] = tostring(boss[1]) .. " (" .. raid.name .. ")" end
		end
	end
	local text = #names > 1 and (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]) or (names[1] or "")
	return text, unknown
end

------------------------------------------------------------------------------------------------------------
-- Races (0.33.0) : Dawnwatch's picks count a race's racials (DATA.RACES ; the tool reads them from the game's tables)

-- The player's race : its number (UnitRace's third answer), else found by its file name and the player's side.
function Guide.MyRace()
	Ready()
	local races = DATA.RACES or {}
	local _, file, id = Try(UnitRace, "player")
	id, file = Plain(id), Plain(file)
	if type(id) == "number" and races[id] then return id end
	local side = Guide.SIDE_NAMES[Guide.Side() or 0]
	for number, race in pairs(races) do
		if race.file == file and (not side or race.side == side) then return number end
	end
	return nil
end

-- The races of the player's side (both sides when the client does not say) that may be a spec's class, by name :
-- { { id, name, side } }.
function Guide.RacesFor(key)
	Ready()
	local spec, side, out = specs[key], Guide.SIDE_NAMES[Guide.Side() or 0], {}
	if not spec then return out end
	for id, race in pairs(DATA.RACES or {}) do
		if race.classes and race.classes[spec.class] and (not side or race.side == side) then
			out[#out + 1] = { id = id, name = side and race.name or (race.name .. " (" .. tostring(race.side) .. ")"), side = race.side }
		end
	end
	table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
	return out
end

-- The race the picks are for : the player's choice, else their own, else the first that may be the spec's class.
function Guide.Race(key)
	key = key or (Guide.Chosen())
	local list, chosen, own = Guide.RacesFor(key), State().race, Guide.MyRace()
	for _, race in ipairs(list) do if race.id == chosen then return chosen end end
	for _, race in ipairs(list) do if race.id == own then return own end end
	return list[1] and list[1].id or nil
end

-- nil : the player's own again.
function Guide.SetRace(id)
	State().race = tonumber(id)
	ns.Fire("GUIDE_CHANGED")
end

function Guide.RaceName(id)
	local race = DATA.RACES and DATA.RACES[id or 0]
	return race and race.name or nil
end

-- "a Dwarf", "an Orc", "an Undead"
function Guide.ARaceName(id)
	local name = Guide.RaceName(id)
	if not name then return nil end
	return (name:match("^[AEIOUaeiou]") and "an " or "a ") .. name
end

-- What a race's racials change in the picks : { { name, words, counted } } of the racials, and a line : "Dwarf:
-- attacks need 1% less hit from gear" ; "Orc: none of its racials changes which gear is best".
function Guide.Racials(id)
	local race = DATA.RACES and DATA.RACES[id or 0]
	if not race then return {}, nil end
	local counted = {}
	for _, racial in ipairs(race.racials or {}) do
		if (racial[3] or "") ~= "" then counted[#counted + 1] = racial[3] end
	end
	local line = race.name .. ": " .. (#counted > 0 and table.concat(counted, "; ") or "none of its racials changes which gear is best")
	return race.racials or {}, line
end

function Guide.View() return State().view or "bis" end
function Guide.SetView(view) State().view = view end

------------------------------------------------------------------------------------------------------------
-- A slot's lists

local function Entry(key, slot)
	local lists = DATA and DATA.LISTS and DATA.LISTS[key]
	return lists and lists[slot] or nil
end

-- A guide's own list for a slot of the data, its best first : { { id, rank, note }, ... }. rank : "pick" and
-- "alternative" (Method.gg), "BiS", "Great", "Good", "Option" (Wowhead) ; note : the guide's words, or the suffix it
-- names for an item with a random enchantment. With the raids : Wowhead's raid set (0.39.2), its items "BiS".
local function OwnList(key, guideKey, slot)
	local entry, out, seen = Entry(key, slot), {}, {}
	if not entry or guideKey == "score" then return out end
	local suffix, side = entry.suffix or {}, Guide.Side()
	local function Add(id, rank, note)
		note = note or suffix[id]
		id = Guide.OnSide(id, side) -- (0.33.0) a pick for the other side : this side's version, or none
		if not id or seen[id] then return end
		seen[id] = true
		out[#out + 1] = { id = id, rank = rank, note = note or suffix[id] }
	end
	if guideKey == "method" then
		for _, id in ipairs(entry.best or {}) do Add(id, "pick") end
		for _, id in ipairs(entry.alt or {}) do Add(id, "alternative") end
	elseif guideKey:sub(1, 7) == "wowhead" and Guide.Phase() == "raid" then
		-- a set names a slot's item or none : no other set's stands in
		local variant = guideKey:match("^wowhead:(.+)$")
		local list = (variant and (entry.rwhv or {})[variant]) or (not variant and entry.rwh) or {}
		for index = 1, #list - 1, 2 do Add(list[index], Guide.RANKS[list[index + 1]] or "listed") end
	elseif guideKey:sub(1, 7) == "wowhead" then
		local variant = guideKey:match("^wowhead:(.+)$")
		local list = variant and entry.whv and entry.whv[variant] or entry.wh or {}
		local notes = (variant and entry.whvNote and entry.whvNote[variant]) or (not (variant and entry.whv and entry.whv[variant]) and entry.whNote) or {}
		for index = 1, #list - 1, 2 do Add(list[index], Guide.RANKS[list[index + 1]] or "listed", notes[list[index]]) end
	end
	return out
end
Guide.OwnList = OwnList

-- item -> score, for a spec's slot in a phase : before the raids the guides' items, the best 30 by score and the PvP
-- rewards ; with them the best 30 with the raids' loot and Wowhead's raid sets' items (0.39.2 : one whose boss is not
-- confirmed may score over 100). 0.33.0 : 100 is the best the player's side may have (the data's 100 may be the other
-- side's).
local function Lookup(key, slot)
	local phase, side = Guide.Phase(), Guide.Side()
	local id = key .. "|" .. slot .. "|" .. phase .. "|" .. tostring(side)
	local map = lookups[id]
	if map then return map end
	map = {}
	local entry = Entry(key, slot)
	if entry then
		for _, field in ipairs(phase == "raid" and { "raid" } or { "pvp", "ranked" }) do
			local list = entry[field] or {}
			for index = 1, #list - 1, 2 do map[list[index]] = list[index + 1] end
		end
		if phase ~= "raid" then
			for item, score in pairs(entry.score or {}) do map[item] = score end
		else
			for item, score in pairs(entry.rscore or {}) do
				if map[item] == nil then map[item] = score end
			end
		end
		local list, top = entry[phase == "raid" and "raid" or "ranked"] or {}, nil
		for index = 1, #list - 1, 2 do
			if Guide.ForSide(list[index], side) then
				top = list[index + 1]
				break
			end
		end
		if top and top > 0 and top < 100 then
			for item, score in pairs(map) do map[item] = math.floor(score * 100 / top + 0.5) end
		end
	end
	lookups[id] = map
	return map
end

-- An item's score for a spec in a slot of the data (100 : the best that spec can wear there in the phase shown), or
-- nil when the data has none (not in its lists, or stats from a random enchantment).
function Guide.Score(key, slot, id)
	if not key or not slot then return nil end
	return Lookup(key, slot)[id]
end

-- The best by score, of the player's side : { { id, score }, ... }. field : the phase's list when not given.
local function Ranked(key, slot, field)
	local entry, out, side = Entry(key, slot), {}, Guide.Side()
	local list = entry and entry[field or (Guide.Phase() == "raid" and "raid" or "ranked")] or {}
	for index = 1, #list - 1, 2 do
		if Guide.ForSide(list[index], side) then out[#out + 1] = { id = list[index], score = list[index + 1] } end
	end
	return out
end

Guide.Ranked = function(key, slot) return Ranked(key, slot) end

-- A guide's recommendation for a slot of the data, best first : its own list, or (Dawnwatch's score) the best by score.
function Guide.Recommended(key, guideKey, slot)
	if guideKey ~= "score" then return OwnList(key, guideKey, slot) end
	local out = {}
	for _, row in ipairs(Ranked(key, slot)) do out[#out + 1] = { id = row.id, rank = "by score" } end
	return out
end

-- Does a spec have lists for a two-hander and for a main hand both (so the weapons are a choice) ?
function Guide.WeaponChoice(key)
	return #Ranked(key, "TWOHAND") > 0 and #Ranked(key, "MAINHAND") > 0
end

-- The weapons a guide recommends : "1h" (a main hand and an off hand) when it names both, else "2h" when it names a
-- two-hander ; Dawnwatch's score follows the spec's first guide.
local function GuideWeapons(key, guideKey)
	if guideKey == "score" then
		local guides = Guide.GuidesOf(key, "pre")
		if guides[1] and guides[1].key ~= "score" then return GuideWeapons(key, guides[1].key) end
		return #Ranked(key, "MAINHAND") > 0 and "1h" or "2h"
	end
	local main, off, both = #OwnList(key, guideKey, "MAINHAND") > 0, #OwnList(key, guideKey, "OFFHAND") > 0, #OwnList(key, guideKey, "TWOHAND") > 0
	if main and off then return "1h" end
	if both then return "2h" end
	if main or off then return "1h" end
	return #Ranked(key, "TWOHAND") > 0 and #Ranked(key, "MAINHAND") == 0 and "2h" or "1h"
end

-- The weapons shown for a spec : the player's choice, else the guide's. Returns "2h" or "1h".
function Guide.Weapons(key, guideKey)
	local chosen = State().weapons[key or ""]
	if (chosen == "2h" or chosen == "1h") and Guide.WeaponChoice(key) then return chosen end
	if not Guide.WeaponChoice(key) then return #Ranked(key, "TWOHAND") > 0 and "2h" or "1h" end
	return GuideWeapons(key, guideKey)
end

function Guide.SetWeapons(key, weapons)
	State().weapons[key] = weapons
	ns.Fire("GUIDE_CHANGED")
end

-- The slot of the data for a slot of the doll ; nil : the off hand beside a two-hander.
function Guide.DataSlot(slot, twoHand)
	if slot == 16 then return twoHand and "TWOHAND" or "MAINHAND" end
	if slot == 17 and twoHand then return nil end
	return DOLL_OF[slot] and DOLL_OF[slot][3] or nil
end

-- Dawnwatch's picks for a race in a phase (DATA.PICKS : made by the tool with the race's racials, hit counted up to the
-- spec's aim, none of the other side) : { [slot] = { id, rank = "by score", race } } ; nil when the data has none.
local function RacePicks(key, twoHand, phase, race)
	local byPhase = DATA.PICKS and DATA.PICKS[key] and DATA.PICKS[key][phase or Guide.Phase()]
	race = race or Guide.Race(key)
	local configs = byPhase and race and byPhase.races and byPhase.races[race]
	local number = configs and configs[twoHand and "two" or "one"]
	local set = number and byPhase.sets and byPhase.sets[number]
	if not set then return nil end
	local out = {}
	for slot, id in pairs(set) do
		if Guide.DataSlot(slot, twoHand) then out[slot] = { id = id, rank = "by score", race = race } end
	end
	return out
end
Guide.RacePicks = RacePicks

-- A guide's picks on the doll : { [slot] = { id, rank, note, fallback } } ; two rings and two trinkets, not the same
-- one twice. Where the guide names nothing (a two-hander chosen, Method.gg's list without one), the best by score,
-- marked `fallback`. Dawnwatch's score : its picks for the race (0.33.0).
function Guide.Picks(key, guideKey, twoHand)
	if guideKey == "score" then
		local picks = RacePicks(key, twoHand)
		if picks then return picks end
	end
	local out, used = {}, {}
	for _, doll in ipairs(Guide.DOLL) do
		local slot = Guide.DataSlot(doll[1], twoHand)
		if slot then
			for round = 1, 2 do
				local list = round == 1 and Guide.Recommended(key, guideKey, slot) or Guide.Recommended(key, "score", slot)
				for _, pick in ipairs(list) do
					if not used[slot .. pick.id] then
						used[slot .. pick.id] = true
						out[doll[1]] = round == 1 and pick or { id = pick.id, rank = "by score", fallback = true }
						break
					end
				end
				if out[doll[1]] or guideKey == "score" then break end
			end
		end
	end
	return out
end

-- What the page lists for a slot of the doll : { { title, rows = { { id, rank, note, score }, ... }, kind }, ... } and
-- the slot of the data. In order : the guide's own list (Method.gg : its pick and its alternatives), the next best by
-- score that it does not list, PvP rewards, and the guide's further tables that have the slot.
function Guide.Sections(key, guideKey, slot, twoHand)
	Ready()
	local data = Guide.DataSlot(slot, twoHand)
	local sections = {}
	if not data or not specs[key] then return sections, data end
	local listed = {}
	local function Section(title, kind, rows)
		if #rows == 0 then return end
		for _, row in ipairs(rows) do
			row.score = Guide.Score(key, data, row.id)
			listed[row.id] = true
		end
		sections[#sections + 1] = { title = title, kind = kind, rows = rows }
	end
	local pair = data == "FINGER" or data == "TRINKET"
	local phase, count = Guide.Phase(), Guide.NextCount()
	if guideKey == "score" then
		-- the picks for the race first (0.33.0 : made with its racials, hit up to the spec's aim), then the next by score
		local race = Guide.Race(key)
		local picks, best, next, taken = RacePicks(key, twoHand, phase, race), {}, {}, {}
		if picks then
			local first = pair and (slot % 2 == 1 and slot or slot - 1) or slot
			for _, doll in ipairs(pair and { first, first + 1 } or { slot }) do
				local pick = picks[doll]
				if pick and not taken[pick.id] then
					taken[pick.id] = true
					best[#best + 1] = { id = pick.id, rank = "by score" }
				end
			end
		end
		for _, row in ipairs(Ranked(key, data)) do
			if #best < (pair and 2 or 1) and not picks and not taken[row.id] then
				taken[row.id] = true
				best[#best + 1] = { id = row.id, rank = "by score" }
			elseif not taken[row.id] and #next < count then
				next[#next + 1] = { id = row.id, rank = "by score" }
			end
		end
		local who = race and Guide.RaceName(race) and (", for " .. Guide.ARaceName(race)) or ""
		Section((phase == "raid" and (pair and "Raid BiS, two" or "Raid BiS") or (pair and "Best two" or "Best")) .. " by Dawnwatch's score" .. who, "pick", best)
		Section("The next " .. #next .. " by score", "next", next)
	else
		local own = OwnList(key, guideKey, data)
		if guideKey == "method" then
			local picks, alternatives = {}, {}
			for _, row in ipairs(own) do table.insert(row.rank == "pick" and picks or alternatives, row) end
			Section(#picks > 1 and "Method.gg's picks" or "Method.gg's pick", "pick", picks)
			Section("Method.gg's alternatives", "alternative", alternatives)
		else
			local guide = Guide.GuideOf(key, guideKey)
			if guide and guide.set then
				Section("Wowhead's " .. guide.set, "pick", own)
			else
				Section((guide and guide.name or "Wowhead") .. "'s list, best first", "pick", own)
			end
		end
		local next = {}
		for _, row in ipairs(Ranked(key, data)) do
			if #next >= count then break end
			if not listed[row.id] then next[#next + 1] = { id = row.id, rank = "by score" } end
		end
		Section("The next " .. #next .. " by Dawnwatch's score", "next", next)
	end
	if phase == "raid" then return sections, data end -- (PvP rewards and the guides' tables : before the raids)
	local pvp = {}
	for _, row in ipairs(Ranked(key, data, "pvp")) do pvp[#pvp + 1] = { id = row.id, rank = "PvP" } end
	Section("PvP rewards", "pvp", pvp)
	local side = Guide.Side()
	for _, table_ in ipairs((DATA.TABLES or {})[key] or {}) do
		local rows, seen = {}, {}
		for _, id in ipairs(table_[data] or {}) do
			id = Guide.OnSide(id, side)
			if id and not seen[id] then
				seen[id] = true
				rows[#rows + 1] = { id = id, rank = "listed" }
			end
		end
		Section("From the guide: " .. tostring(table_.title), "table", rows)
	end
	return sections, data
end

-- Any item of the data a spec's class can wear in a slot of the doll, found by its name (the plan : "pick each slot
-- from the ranked lists or by name"). Every pre-raid and PvP item is in the data, listed or not. Returns
-- { { id, score, level, name }, ... } the best by score first, then by item level, at most `limit` ; how many matched
-- in all ; how many of the slot's items have no name from the game yet (asked for now : GET_ITEM_INFO_RECEIVED draws
-- the page again). Fewer than two letters : nothing.
function Guide.Find(key, slot, twoHand, text, limit)
	Ready()
	local data, spec = Guide.DataSlot(slot, twoHand), specs[key]
	local wanted = U.Fold(U.Trim(tostring(text or "")))
	if not data or not spec or #wanted < 2 or not DATA then return {}, 0, 0 end
	local fits = { [data] = true }
	if data == "MAINHAND" then fits.ONEHAND = true end
	if data == "OFFHAND" and DATA.DUAL_WIELD and DATA.DUAL_WIELD[spec.class] then fits.ONEHAND = true end
	local bit, side = CLASS_BITS[spec.class], Guide.Side()
	local out, waiting = {}, 0
	for id, entry in pairs(DATA.ITEMS or {}) do
		local classes = entry[6] or 0
		if fits[entry[1]] and (classes == 0 or (bit and math.floor(classes / bit) % 2 == 1)) and not (side and (entry[7] or 0) > 0 and entry[7] ~= side) then
			local name = Compat.ItemName(id)
			if type(name) ~= "string" or name == "" then
				waiting = waiting + 1
			elseif U.Fold(name):find(wanted, 1, true) then
				out[#out + 1] = { id = id, score = Guide.Score(key, data, id), level = (entry[2] or 0) > 0 and entry[2] or nil, name = name }
			end
		end
	end
	table.sort(out, function(a, b)
		if (a.score or -1) ~= (b.score or -1) then return (a.score or -1) > (b.score or -1) end
		if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	local found = #out
	limit = limit or Guide.FIND_MAX
	for index = #out, limit + 1, -1 do out[index] = nil end
	return out, found, waiting
end

-- How many of each slot's best by score the data keeps (beyond them an item has no score)
function Guide.Kept() return DATA and DATA.KEPT or 30 end

------------------------------------------------------------------------------------------------------------
-- What the player has, and the guild

-- What the player wears : { [item] = slot }.
function Guide.Worn()
	local out = {}
	for slot, item in pairs(ns.Gear.ReadOwn() or {}) do out[item.id] = slot end
	return out
end

-- Where the player has an item : "worn", "bags", "bank" or nil. `worn` : Guide.Worn(), when the caller has it.
function Guide.Holding(id, worn)
	if (worn or Guide.Worn())[id] then return "worn" end
	local bags, all = Compat.ItemCount(id)
	if type(bags) == "number" and bags > 0 then return "bags" end
	if type(all) == "number" and all > 0 then return "bank" end
	return nil
end

local makers, wearers   -- built when first asked, again when the guild's recipes or gear change

-- The guild's recipe that makes an item (the Crafters page's entry : who makes it), found by the item's name ; nil
-- when nobody in the guild is known to make it, or the client has not the name yet.
function Guide.Makers(id)
	local name = Compat.ItemName(id)
	if not name or not ns.Artisans then return nil end
	if not makers then
		makers = {}
		for _, entry in ipairs(Try(ns.Artisans.Search, "") or {}) do
			if not entry.custom and type(entry.name) == "string" and type(entry.crafters) == "table" and #entry.crafters > 0 then
				local folded = U.Fold(entry.name)
				makers[folded] = makers[folded] or entry
			end
		end
	end
	return makers[U.Fold(name)]
end

-- A menu's entries for an item someone in the guild makes : ask for it, its materials on the player's plan.
function Guide.CraftMenu(id, entries)
	local entry = Guide.Makers(id)
	if entry then
		entries[#entries + 1] = { text = "Ask a Crafter to Make It", func = function()
			ns.Fire("OPEN_REQUEST", { item = entry.name, recipe = (entry.custom or not entry.id) and 0 or entry.id, target = "" })
		end }
		if ns.Plan then
			entries[#entries + 1] = { text = "Put Its Materials on My Plan", func = function()
				local ok, count = ns.Plan.Add(entry, 1)
				ns.Print(ok and ("On your plan: " .. entry.name .. ".") or tostring(count or "It could not go on your plan."))
			end }
		end
	end
end

-- Guildmates (not the player) whose Dawnwatch says they wear an item : { names }, or nil.
function Guide.Wearers(id)
	if not wearers then
		wearers = {}
		for _, who in ipairs(ns.Gear.Members()) do
			local entry = who.name ~= ns.Me() and ns.Gear.Of(who.name)
			if entry then
				local seen = {}
				for _, item in pairs(entry.slots) do
					if not seen[item.id] then
						seen[item.id] = true
						wearers[item.id] = wearers[item.id] or {}
						table.insert(wearers[item.id], who.name)
					end
				end
			end
		end
	end
	return wearers[id]
end

------------------------------------------------------------------------------------------------------------
-- Sets

local function ForClass(set, class)
	if not class then return true end
	local bits = tonumber(set.classes) or 0
	if bits == 0 or bits >= ALL_CLASSES then return true end
	local bit = CLASS_BITS[class]
	return bit ~= nil and math.floor(bits / bit) % 2 == 1
end
Guide.ForClass = ForClass

-- The sets of a kind ("tier1", "dungeon1", "dungeon2", "pvp", "crafted", "other"), for a class (nil : every class) ;
-- not those whose every piece only the other side may have (0.33.0).
local function OfSide(set, side)
	if not side then return true end
	for _, id in ipairs(set.items or {}) do
		if Guide.ForSide(id, side) then return true end
	end
	return false
end

function Guide.Sets(kind, class)
	local out, side = {}, Guide.Side()
	for _, set in ipairs(DATA and DATA.SETS or {}) do
		if set.kind == kind and ForClass(set, class) and OfSide(set, side) then out[#out + 1] = set end
	end
	return out
end

function Guide.SetById(id)
	for _, set in ipairs(DATA and DATA.SETS or {}) do
		if set.id == id then return set end
	end
	return nil
end

-- The classes a set is for : "Warrior", "any class", "Warrior, Paladin".
function Guide.SetClasses(set)
	local bits = tonumber(set.classes) or 0
	if bits == 0 or bits >= ALL_CLASSES then return "any class" end
	local names = {}
	for _, class in ipairs(Guide.CLASSES) do
		if ForClass(set, class) then names[#names + 1] = U.ClassName(class) end
	end
	return #names > 0 and table.concat(names, ", ") or "any class"
end

-- A set's pieces by slot of the doll, in the doll's order : { { slot, items = { id, ... } }, ... }. WoW Forever's
-- tier 0.5 sets come in a version for each role, all counting towards the one set : several items to a slot.
function Guide.Pieces(set)
	local bySlot, out = {}, {}
	for _, id in ipairs(set.items or {}) do
		local item = Guide.Item(id)
		local slot = item and SLOT_TO_DOLL[item.slot] or 0
		if slot == 11 or slot == 13 then
			-- a set's second ring or trinket goes in the second slot
			if bySlot[slot] and bySlot[slot][1] then slot = slot + 1 end
		end
		bySlot[slot] = bySlot[slot] or {}
		table.insert(bySlot[slot], id)
	end
	for _, doll in ipairs(Guide.DOLL) do
		if bySlot[doll[1]] then out[#out + 1] = { slot = doll[1], items = bySlot[doll[1]] } end
	end
	if bySlot[0] then out[#out + 1] = { slot = 0, items = bySlot[0] } end
	return out
end

-- Of a slot's versions, the one for a spec : the best score, else the first.
function Guide.Version(key, ids)
	local best, most = ids[1], -1
	for _, id in ipairs(ids) do
		local item = Guide.Item(id)
		local score = item and Guide.Score(key, item.slot == "ONEHAND" and "MAINHAND" or item.slot, id)
		if score and score > most then best, most = id, score end
	end
	return best
end

-- How many pieces of a set the player wears and has : worn, held (worn, bags or bank) ; counted by slot.
function Guide.SetHeld(set, worn)
	worn = worn or Guide.Worn()
	local wearing, held = 0, 0
	for _, piece in ipairs(Guide.Pieces(set)) do
		local on, have = false, false
		for _, id in ipairs(piece.items) do
			local where = Guide.Holding(id, worn)
			if where == "worn" then on = true end
			if where then have = true end
		end
		if on then wearing = wearing + 1 end
		if have then held = held + 1 end
	end
	return wearing, held
end

------------------------------------------------------------------------------------------------------------
-- The player's loadouts : { list = { { id, name, spec, weapons, slots = { [slot] = item }, at }, ... }, next }

local function Book()
	local book = Store.CharPart("loadouts")
	if type(book.list) ~= "table" then book.list = {} end
	book.next = tonumber(book.next) or 1
	for index = #book.list, 1, -1 do
		local loadout = book.list[index]
		if type(loadout) ~= "table" or type(loadout.slots) ~= "table" or type(loadout.id) ~= "number" then table.remove(book.list, index) end
	end
	return book
end

function Guide.Loadouts() return Book().list end

function Guide.Loadout(id)
	for _, loadout in ipairs(Book().list) do
		if loadout.id == id then return loadout end
	end
	return nil
end

local function CleanName(name)
	return U.Clean(tostring(name or ""):gsub(";", ","), Guide.NAME_LETTERS)
end

-- A name not yet taken : "Fury Warrior", "Fury Warrior 2", ...
function Guide.FreeName(base)
	base = CleanName(base)
	if base == "" then base = "Loadout" end
	local taken = {}
	for _, loadout in ipairs(Book().list) do taken[U.Fold(loadout.name)] = true end
	if not taken[U.Fold(base)] then return base end
	for number = 2, 99 do
		local name = U.Letters(base, Guide.NAME_LETTERS - 3) .. " " .. number
		if not taken[U.Fold(name)] then return name end
	end
	return base
end

-- Keep only slots of the doll and item numbers ; nothing in the off hand beside a two-hander.
local function CleanSlots(slots)
	local out = {}
	for slot, item in pairs(slots or {}) do
		slot, item = tonumber(slot), tonumber(item)
		if slot and DOLL_OF[slot] and item and item > 0 and item < 10000000 and item == math.floor(item) then out[slot] = item end
	end
	local main = out[16] and Guide.Item(out[16])
	if main and main.slot == "TWOHAND" then out[17] = nil end
	return out
end

-- A new loadout. slots = { [slot] = item }. Returns its id, or nil and why.
function Guide.NewLoadout(name, key, slots)
	Ready()
	local book = Book()
	if #book.list >= Guide.MAX_LOADOUTS then return nil, "You have " .. Guide.MAX_LOADOUTS .. " loadouts already: delete one first." end
	if not specs[key or ""] then return nil, "Choose a spec first." end
	local id = book.next
	book.next = id + 1
	local loadout = { id = id, name = Guide.FreeName(name), spec = key, slots = CleanSlots(slots), at = ns.Now() }
	table.insert(book.list, loadout)
	ns.Fire("LOADOUTS_CHANGED", id)
	return id
end

-- What a new loadout starts with : "picks" (a guide's), "worn" (what the player wears), "set" (a set's pieces over
-- a guide's picks), "empty".
function Guide.StartWith(how, key, guideKey, twoHand, set)
	local slots = {}
	if how == "picks" or how == "set" then
		for slot, pick in pairs(Guide.Picks(key, guideKey, twoHand)) do slots[slot] = pick.id end
	end
	if how == "set" and set then
		for _, piece in ipairs(Guide.Pieces(set)) do
			if piece.slot > 0 then
				local id = Guide.Version(key, piece.items)
				slots[piece.slot] = id
				local item = Guide.Item(id)
				if piece.slot == 16 and item and item.slot == "TWOHAND" then slots[17] = nil end
			end
		end
	elseif how == "worn" then
		for item, slot in pairs(Guide.Worn()) do
			if DOLL_OF[slot] then slots[slot] = item end
		end
	end
	return slots
end

-- Put an item in a slot of a loadout (nil : empty it). A two-hander empties the off hand ; an off-hand item takes the
-- place of a two-hander. Returns true, or nil and why.
function Guide.Put(id, slot, item)
	local loadout = Guide.Loadout(id)
	if not loadout then return nil, "That loadout is gone." end
	if not DOLL_OF[slot] then return nil, "Not a slot of the doll." end
	item = tonumber(item)
	loadout.slots[slot] = item
	local data = item and Guide.Item(item)
	if slot == 16 and data and data.slot == "TWOHAND" then loadout.slots[17] = nil end
	if slot == 17 and item then
		local main = loadout.slots[16] and Guide.Item(loadout.slots[16])
		if main and main.slot == "TWOHAND" then loadout.slots[16] = nil end
	end
	loadout.at = ns.Now()
	ns.Fire("LOADOUTS_CHANGED", id)
	return true
end

function Guide.Rename(id, name)
	local loadout = Guide.Loadout(id)
	name = CleanName(name)
	if not loadout or name == "" or name == loadout.name then return false end
	loadout.name = name
	ns.Fire("LOADOUTS_CHANGED", id)
	return true
end

function Guide.Delete(id)
	local book = Book()
	for index, loadout in ipairs(book.list) do
		if loadout.id == id then
			table.remove(book.list, index)
			ns.Fire("LOADOUTS_CHANGED")
			return true
		end
	end
	return false
end

-- A loadout as one line of text, to keep or give : "Dawnwatch loadout 1;spec;slot=item,...;name".
function Guide.Export(id)
	local loadout = Guide.Loadout(id)
	if not loadout then return nil end
	local parts = {}
	for _, doll in ipairs(Guide.DOLL) do
		local item = loadout.slots[doll[1]]
		if item then parts[#parts + 1] = doll[1] .. "=" .. item end
	end
	return Guide.EXPORT .. ";" .. loadout.spec .. ";" .. table.concat(parts, ",") .. ";" .. loadout.name
end

-- A line pasted in : a new loadout. Returns its id, or nil and why.
function Guide.Import(text)
	Ready()
	text = U.Trim(tostring(text or ""):gsub("[\r\n]+", " "))
	local version, key, body, name = text:match("^Dawnwatch loadout (%d+);([%w%-]+);([%d=,]*);(.*)$")
	if not version then return nil, "That is not a Dawnwatch loadout. Copy one out with Copy Out, then paste the whole line." end
	if version ~= "1" then return nil, "That loadout comes from a newer Dawnwatch: update yours to read it." end
	if not specs[key] then return nil, "That loadout is for a spec this Dawnwatch does not know (" .. key .. ")." end
	local slots, count = {}, 0
	for slot, item in body:gmatch("(%d+)=(%d+)") do
		count = count + 1
		if count > #Guide.DOLL then break end
		slots[tonumber(slot)] = tonumber(item)
	end
	local id, why = Guide.NewLoadout(name ~= "" and name or "Pasted loadout", key, slots)
	return id, why
end

-- The totals of the items on a doll ({ [slot] = item }) : { filled, of, level, held, missing = { { slot, id } },
-- sets = { { set, count, bonuses = { { count, text, on } } } }, stats = { { label, value } } }.
local STAT_ORDER = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_INTELLECT_SHORT",
	"ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", "ITEM_MOD_SPELL_POWER_SHORT",
	"ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_EXPERTISE_RATING_SHORT",
	"ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "ITEM_MOD_DODGE_RATING_SHORT", "ITEM_MOD_PARRY_RATING_SHORT",
	"ITEM_MOD_BLOCK_RATING_SHORT", "RESISTANCE0_NAME" }
local STAT_RANK = {}
for index, key in ipairs(STAT_ORDER) do STAT_RANK[key] = index end

local function StatLabel(key)
	local label = _G[key]
	if type(label) == "string" and label ~= "" and not label:find("%%") then return label end
	label = key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower()
	return (label:gsub("^%l", string.upper))
end

function Guide.Totals(slots, worn)
	Ready()
	worn = worn or Guide.Worn()
	local main = slots[16] and Guide.Item(slots[16])
	local twoHand = main and main.slot == "TWOHAND"
	local totals = { filled = 0, of = twoHand and 16 or 17, held = 0, missing = {}, sets = {}, stats = {} }
	local levels, counted, bySet, sums = 0, 0, {}, {}
	local getStats = C_Item and C_Item.GetItemStats or GetItemStats
	for _, doll in ipairs(Guide.DOLL) do
		local id = slots[doll[1]]
		if id then
			totals.filled = totals.filled + 1
			local item = Guide.Item(id)
			local level = item and item.level or (ns.Gear.ItemLevel({ id = id }))
			if level then levels, counted = levels + level, counted + 1 end
			if Guide.Holding(id, worn) then totals.held = totals.held + 1 else totals.missing[#totals.missing + 1] = { slot = doll[1], id = id } end
			local set = setOf[id]
			if set then bySet[set] = (bySet[set] or 0) + 1 end
			local stats = Plain(Try(getStats, "item:" .. id))
			if type(stats) == "table" then
				for key, value in pairs(stats) do
					if type(key) == "string" and type(value) == "number" then sums[key] = (sums[key] or 0) + value end
				end
			end
		end
	end
	totals.level = counted > 0 and math.floor(levels / counted + 0.5) or nil
	for set, count in pairs(bySet) do
		if count >= 2 then
			local bonuses = {}
			for _, bonus in ipairs(set.bonuses or {}) do bonuses[#bonuses + 1] = { count = bonus[1], text = bonus[2], on = count >= bonus[1] } end
			totals.sets[#totals.sets + 1] = { set = set, count = count, bonuses = bonuses }
		end
	end
	table.sort(totals.sets, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.set.name < b.set.name end)
	for key, value in pairs(sums) do
		if value ~= 0 then totals.stats[#totals.stats + 1] = { key = key, label = StatLabel(key), value = value } end
	end
	table.sort(totals.stats, function(a, b)
		local ra, rb = STAT_RANK[a.key] or 99, STAT_RANK[b.key] or 99
		if ra ~= rb then return ra < rb end
		return a.label < b.label
	end)
	return totals
end

------------------------------------------------------------------------------------------------------------
-- The Gear page : how the player's own items stand against the chosen guide

-- For an item the player wears in a slot : { state, rank, score, best } ; state "pick" (the guide's pick for the
-- slot, or for the other ring or trinket slot), "listed" (in the guide's own list : rank says how), "above" or
-- "below" the pick by score ; nil when the data scores neither.
function Guide.Versus(slot, id)
	local key, guideKey = Guide.Chosen()
	if not key or not DOLL_OF[slot] then return nil end
	local item = Guide.Item(id)
	local data = Guide.DataSlot(slot, item ~= nil and item.slot == "TWOHAND")
	if not data then return nil end
	local picks = Guide.Picks(key, guideKey, data == "TWOHAND")
	local pick = picks[slot]
	local other = (slot == 11 or slot == 13) and picks[slot + 1] or ((slot == 12 or slot == 14) and picks[slot - 1]) or nil
	local score = Guide.Score(key, data, id)
	if pick and pick.id == id then return { state = "pick", rank = pick.rank, score = score } end
	if other and other.id == id then return { state = "pick", rank = other.rank, score = score } end
	local best = pick and Guide.Score(key, data, pick.id) or nil
	for _, row in ipairs(OwnList(key, guideKey, data)) do
		if row.id == id then return { state = "listed", rank = row.rank, score = score, best = best } end
	end
	if not score then return nil end
	return { state = (best and score >= best) and "above" or "below", score = score, best = best }
end

------------------------------------------------------------------------------------------------------------

function Guide.Describe()
	if not Guide.Loaded() then return "Gear Guide: no data (the Dawnwatch_Data addon is missing or turned off)" end
	local count, itemCount = 0, 0
	for _ in pairs(specs) do count = count + 1 end
	for _ in pairs(DATA.ITEMS or {}) do itemCount = itemCount + 1 end
	local key, guideKey = Guide.Chosen()
	local guide = key and Guide.GuideOf(key, guideKey)
	local race = key and Guide.Race(key)
	return "Gear Guide: " .. count .. " specs, " .. itemCount .. " items, " .. #(DATA.SETS or {}) .. " sets (data of " .. tostring(DATA.MADE)
		.. "); shown: " .. (key and (specs[key].name .. " " .. (U.ClassName(specs[key].class) or "")) or "none") .. ", "
		.. Guide.PhaseName() .. ", " .. (guide and guide.name or "?") .. (race and (", for " .. tostring(Guide.ARaceName(race))) or "")
		.. "; loadouts: " .. #Guide.Loadouts()
end

function Guide.Init()
	ns.Listen("ARTISANS_CHANGED", function() makers = nil end)
	ns.OnEvent("PLAYER_EQUIPMENT_CHANGED", function() ns.Fire("GUIDE_CHANGED") end)
	ns.Listen("GEAR_CHANGED", function() wearers = nil end)
	ns.Listen("ROSTER_CHANGED", function() wearers = nil end)
end

function Guide.Login()
	ns.Commands.Add("guide", function(rest)
		rest = U.Fold(U.Trim(rest or ""))
		if rest == "raid" or rest == "pre" or rest == "preraid" or rest == "pre-raid" then
			Guide.SetPhase(rest == "raid" and "raid" or "pre")
			rest = "bis"
		end
		ns.Fire("OPEN_GUIDE", (rest == "sets" or rest == "loadouts" or rest == "bis") and rest or nil)
	end, "/dw guide [raid|pre|sets|loadouts] - the Gear Guide: raid best in slot from WoW Forever's raids, pre-raid by Method.gg "
		.. "and Wowhead, sets, your own loadouts")
end
