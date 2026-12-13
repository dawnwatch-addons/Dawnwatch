-- Dawnwatch: guild artisans. Who can make what, with what.
--
-- Reading the player's own recipes : the client only hands them out while the profession book is open, so a
-- read happens when the book opens or its list changes. The full list (C_TradeSkillUI.GetAllRecipeIDs) is
-- asked first ; a client without it gives only the list as filtered in the book (GetFilteredRecipeIDs), and
-- that read is called partial. Whichever it was, a read only ever ADDS : a recipe once read stays until the
-- character no longer has the profession. So a partial or half-loaded read cannot erase a fuller one.
--
-- Telling the guild, without flooding it :
--   * the hello after login carries one line per profession : skill, number of recipes, a fingerprint.
--   * a client whose copy of someone's profession has another fingerprint marks it stale, and asks for it only
--     when the player looks at Artisans (or presses Refresh). One request at a time.
--   * the crafter answers on the guild channel, so one answer serves everyone online, and answers the same
--     profession again only after a few minutes.
--   * a handful of new recipes is told as a small delta.
-- Recipes are kept by their number ; names and materials come from the crafter's own client.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Artisans = ns.Part("Artisans")

local CUSTOM = Config.CUSTOM_PROFESSION

-- Not professions (0.18.7 ; the user, 2026-11-24 : "poisonmaking shouldnt be a thing in profession planning/crafting
-- coverage either") : the rogue's Poisons (skill line 40, read from the disk as "Poisons") open in the same book as a
-- profession, but are the rogue's own skill. Never read, never told ; what a guildmate's older Dawnwatch still tells
-- of them, or KinFolk knows, is left out ; what was kept before is dropped.
local NOT_PROFESSION = { [40] = true }
local NOT_PROFESSION_NAME = { ["Poisons"] = true, ["Poisonmaking"] = true }
function Artisans.IsProfession(id, name)
	return not (NOT_PROFESSION[id or 0] or NOT_PROFESSION_NAME[name or ""])
end

local own, customs = {}, {}   -- the character's : [profession number] = { id, name, skill, max, full, at, list = { [recipe] = { name, mats, out } } }
local catalog = {}            -- the guild's : [member] = { profs = { [number] = { name, skill, hash, count, ids = { [recipe] = true }, at } }, custom = { [key] = {...} }, customHash }
local book = {}               -- every recipe heard of : [recipe] = { name, mats = { { item, count }, ... }, src }
local stale = {}              -- [member] = { [number] = { hash, skill, count } } : their copy here is out of date
local requested = {}          -- member .. ":" .. number -> game time asked
local requests = {}           -- waiting requests
local requesting = false
local incoming = {}           -- [member][number] = parts being gathered
local answered = {}           -- number .. mode -> game time answered
local index
local kinMark = ""            -- what KinFolk knew when the index was built (Features\Bridges.lua)
local newIds = {}             -- [number] = { prev = fingerprint before, ids = {...} } : to tell as a delta
local makers                  -- [item] = the player's own recipe that makes it (Artisans.MakerOf) ; nil = work it out again
Artisans.lastScan = nil       -- { name, found, added, total, source = "all" | "filtered", at, problem }

local function Dirty()
	index, makers = nil, nil
	ns.Fire("ARTISANS_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- Every recipe of the game's professions (Dawnwatch_Data\Recipes.lua, 0.30.0 ; the user, 2026-12-05 : "every recipe shows
-- when a checkbox is clicked 'show unlearned' ... so that people can plan crafts even if the guild crafter is
-- lacking"). Read where nobody in the guild has told a recipe : its materials, what it makes, its name ; and the
-- recipes nobody has learned, for Show unlearned. The game's own names come first, the data's when the game has none.

local NO_DATA = { profs = {}, list = {}, items = {} }
-- Loaded from Dawnwatch_Data the first time it is asked for (0.31.0) : ask the game first where it may know.
local function Data()
	return Compat.BigData("RECIPES") or NO_DATA
end

local dataMats = {}           -- [recipe] = its materials from the data, read once : { { item, count }, ... }
local function DataMats(recipe)
	local row = Data().list[recipe]
	if not row then return nil end
	local mats = dataMats[recipe]
	if not mats then
		mats = {}
		for item, count in row[5]:gmatch("(%d+):(%d+)") do mats[#mats + 1] = { item = tonumber(item), count = tonumber(count) } end
		dataMats[recipe] = mats
	end
	return mats
end

-- What an unlearned recipe of the player's own books takes, when the scan read it (one the data does not know).
local function OwnUnlearnedMats(recipe)
	for _, record in pairs(own) do
		local detail = type(record) == "table" and type(record.unlearnedMats) == "table" and record.unlearnedMats[recipe]
		if type(detail) == "table" and type(detail.mats) == "table" then return detail.mats end
	end
	return nil
end

-- An item's name : the game's, else the data's (an unlearned recipe's materials the game has not loaded yet).
function Artisans.ItemName(item)
	return Compat.ItemName(item) or Data().items[item]
end

-- The skill a recipe is learned at, as the data says, and true when that is only about it : the data does not say,
-- and it is the skill the recipe turns yellow at (a trainer's skill to learn is the server's ; it is learned at or
-- below that). nil when the data does not know the recipe.
function Artisans.SkillOf(recipe)
	local row = Data().list[recipe]
	if not row then return nil end
	return row[2], row[7] == 1
end

------------------------------------------------------------------------------------------------------------
-- The player's own recipes

local function CustomHash()
	local numbers = {}
	for _, custom in ipairs(customs) do
		numbers[#numbers + 1] = U.TextNumber(custom.key .. "\031" .. custom.name .. "\031" .. (custom.prof or "") .. "\031" .. (custom.mats or ""))
	end
	return U.Fingerprint(numbers)
end

-- One line per profession for the hello : { { id, skill, count, hash }, ... }
function Artisans.Digest()
	local out = {}
	if not Store.Setting("shareRecipes") then return out end
	for id, record in pairs(own) do
		local ids = U.Keys(record.list)
		if #ids > 0 then out[#out + 1] = { id = id, skill = record.skill or 0, count = #ids, hash = U.Fingerprint(ids) } end
	end
	if #customs > 0 then out[#out + 1] = { id = CUSTOM, skill = 0, count = #customs, hash = CustomHash() } end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- The player's own recipes also stand in the guild's catalog, under the player's name, so that they are
-- searched like everyone's and seen from the player's other characters.
local function Mirror()
	local me = ns.Me()
	if not me then return end
	local mine = { profs = {}, custom = {} }
	for id, record in pairs(own) do
		local ids, count = {}, 0
		for recipe, detail in pairs(record.list) do
			ids[recipe], count = true, count + 1
			book[recipe] = { name = detail.name, mats = detail.mats, src = "own", out = detail.out }
		end
		if count > 0 then
			mine.profs[id] = { name = record.name, skill = record.skill or 0, hash = U.Fingerprint(U.Keys(record.list)), count = count, ids = ids, at = record.at }
		end
	end
	for _, custom in ipairs(customs) do mine.custom[custom.key] = { name = custom.name, prof = custom.prof, mats = custom.mats } end
	catalog[me] = mine
	Dirty()
end

local function Mats(schematic)
	local out = {}
	if type(schematic) ~= "table" or type(schematic.reagentSlotSchematics) ~= "table" then return out end
	for _, slot in ipairs(schematic.reagentSlotSchematics) do
		local first = type(slot) == "table" and type(slot.reagents) == "table" and slot.reagents[1]
		local item, count = first and Plain(first.itemID), Plain(slot.quantityRequired)
		if type(item) == "number" and type(count) == "number" and item > 0 and count > 0 and count < 1000 then
			out[#out + 1] = { item = item, count = count }
			if #out >= 8 then break end
		end
	end
	return out
end

-- Read the open profession book. Returns a summary (also kept in Artisans.lastScan).
function Artisans.Scan()
	local T = C_TradeSkillUI
	local scan = { at = ns.Now() }
	Artisans.lastScan = scan
	local function Stop(problem)
		scan.problem = problem
		ns.Fire("ARTISANS_SCANNED", scan)
		return scan
	end
	if type(T) ~= "table" then return Stop("this client has no profession interface for addons") end
	if Plain(Try(T.IsTradeSkillLinked)) == true or Plain(Try(T.IsTradeSkillGuild)) == true
		or Plain(Try(T.IsTradeSkillGuildMember)) == true or Plain(Try(T.IsNPCCrafting)) == true then
		return Stop("that is not your own profession book")
	end
	if T.IsTradeSkillReady and Plain(Try(T.IsTradeSkillReady)) == false then return Stop("the book is still loading") end
	local base = Try(T.GetBaseProfessionInfo)
	local number = type(base) == "table" and Plain(base.professionID)
	local name = type(base) == "table" and Plain(base.professionName)
	if type(number) ~= "number" or number < 1 or number >= CUSTOM or type(name) ~= "string" or name == "" then
		return Stop("the game did not say which profession is open")
	end
	scan.name = name
	if not Artisans.IsProfession(number, name) then return Stop(name .. " are a rogue's own skill, not a profession: left out") end

	-- the full list when the client has it, the book's own (filtered) list otherwise
	local ids = T.GetAllRecipeIDs and Try(T.GetAllRecipeIDs)
	scan.source = "all"
	if type(ids) ~= "table" or #ids == 0 then
		ids = T.GetFilteredRecipeIDs and Try(T.GetFilteredRecipeIDs)
		scan.source = "filtered"
	end
	if type(ids) ~= "table" or #ids == 0 then return Stop("the book gave no recipes (still loading, or none learned)") end

	-- Right after switching books the game can name the new profession over the old one's list : when the
	-- client says which profession each recipe belongs to and none belongs to this one, the list is not read.
	local found, foreign, read = 0, 0, {}
	local unlearned, listed, unlearnedMats = {}, 0, {}
	for _, recipe in ipairs(ids) do
		local info = type(recipe) == "number" and Try(T.GetRecipeInfo, recipe)
		if type(info) == "table" and Plain(info.learned) == true then
			local recipeName = Plain(info.name)
			if type(recipeName) == "string" and recipeName ~= "" then
				local line, _, parent = Try(T.GetTradeSkillLineForRecipe, recipe)
				line, parent = Plain(line), Plain(parent)
				if type(line) == "number" and line ~= number and parent ~= number and base.parentProfessionID ~= line then
					foreign = foreign + 1
				end
				local schematic = Try(T.GetRecipeSchematic, recipe, false)
				-- how many one making gives, when it is more than one (bolts, bars, powders)
				local yield = type(schematic) == "table" and Plain(schematic.quantityMin) or nil
				read[recipe] = { name = U.Clean(recipeName, 40), mats = Mats(schematic),
					out = type(schematic) == "table" and Plain(schematic.outputItemID) or nil,
					yield = type(yield) == "number" and yield > 1 and yield < 1000 and math.floor(yield) or nil }
				found = found + 1
				if found >= Config.ARTISAN_MAX_RECIPES then break end
			end
		elseif type(info) == "table" and Plain(info.learned) == false and listed < Config.ARTISAN_MAX_RECIPES then
			-- listed in the book, not learned : kept for the Coverage page, told to nobody
			local recipeName = Plain(info.name)
			if type(recipeName) == "string" and recipeName ~= "" then
				unlearned[recipe] = U.Clean(recipeName, 40)
				listed = listed + 1
				-- (0.30.0) what one the recipe list (Dawnwatch_Data\Recipes.lua) does not know takes : a recipe the game added
				-- since, for Show unlearned and the Plan. The list knows the others, so this is seldom asked.
				if not Data().list[recipe] then
					local schematic = Try(T.GetRecipeSchematic, recipe, false)
					local mats = Mats(schematic)
					if #mats > 0 then
						unlearnedMats[recipe] = { mats = mats, out = type(schematic) == "table" and Plain(schematic.outputItemID) or nil }
					end
				end
			end
		end
	end
	scan.found = found
	if found == 0 then return Stop("no learned recipe in the list") end
	if foreign == found then return Stop("the list belongs to another profession (just switched ?)") end

	local record = own[number]
	if type(record) ~= "table" or type(record.list) ~= "table" then
		record = { id = number, list = {} }
		own[number] = record
	end
	local before = U.Fingerprint(U.Keys(record.list))
	local had = U.Count(record.list)
	local added = {}
	for recipe, detail in pairs(read) do
		if not record.list[recipe] then added[#added + 1] = recipe end
		record.list[recipe] = detail -- adds or refreshes ; never removes
	end
	record.name, record.at = name, scan.at
	record.skill = tonumber(Plain(base.skillLevel)) or record.skill or 0
	record.max = tonumber(Plain(base.maxSkillLevel)) or record.max or 0
	if scan.source == "all" then
		record.full = true
		record.unlearned = unlearned -- the full list's view of what is not learned : each such read replaces it
		record.unlearnedMats = unlearnedMats
	elseif type(record.unlearned) == "table" then
		for recipe in pairs(read) do
			record.unlearned[recipe] = nil
			if type(record.unlearnedMats) == "table" then record.unlearnedMats[recipe] = nil end
		end
	end
	scan.unlearned = listed
	scan.added, scan.total, scan.full = #added, U.Count(record.list), record.full == true
	Mirror()

	-- tell the guild : a few new recipes as a delta, anything more through the next hello
	if #added > 0 and Store.Setting("shareRecipes") then
		if had > 0 and #added <= Config.ARTISAN_DELTA_MAX then
			local waiting = newIds[number] or { prev = before, ids = {} }
			for _, recipe in ipairs(added) do waiting.ids[#waiting.ids + 1] = recipe end
			newIds[number] = waiting
			if not waiting.planned then
				waiting.planned = true
				ns.After(Config.ARTISAN_DELTA_DELAY, function() Artisans.TellNew(number) end)
			end
		else
			ns.Roster.HelloSoon()
		end
	end
	ns.Fire("ARTISANS_SCANNED", scan)
	return scan
end

function Artisans.TellNew(number)
	local waiting, record = newIds[number], own[number]
	newIds[number] = nil
	if not waiting or not record or not Store.Setting("shareRecipes") then return end
	local header = { prof = number, pname = record.name, skill = record.skill or 0, prev = waiting.prev,
		hash = U.Fingerprint(U.Keys(record.list)), count = U.Count(record.list) }
	-- each with its name and materials, as in a full answer ; what does not fit one message is left to the
	-- next hello, whose fingerprint tells guildmates their copy is behind
	local entries, size, room = {}, 0, P.Room("AN", header, "body")
	for _, recipe in ipairs(waiting.ids) do
		local detail = record.list[recipe]
		local entry = detail and P.EncodeRecipe({ id = recipe, name = detail.name, mats = detail.mats })
		if not entry or size + #entry + 1 > room then return ns.Roster.HelloSoon() end
		entries[#entries + 1] = entry
		size = size + #entry + 1
	end
	header.body = table.concat(entries, ";")
	Comms.Send("AN", header, { prio = 3 })
end

-- Forget a profession the character has dropped : by hand (Crafters, right-click it in Your Professions ;
-- /dw forget), or by itself when the game's skill lines say twice that the character no longer has it (below).
local missing = {}            -- [profession number] = game time it was first missing from the skill lines
function Artisans.Forget(name)
	local changed = false
	for id, record in pairs(own) do
		if record.name == name or U.Fold(record.name or "") == U.Fold(name or "") then
			own[id], missing[id] = nil, nil
			changed = true
		end
	end
	if changed then
		Mirror()
		ns.Roster.HelloSoon()
	end
	return changed
end

-- A profession dropped (0.18.4 ; a guildmate, 2026-11-24 : "I went from herb and tailoring to mining and BS. Addon
-- picked up my new ones but also kept the old"). A read of the book only ever adds, so nothing erased a profession
-- the character had dropped, and its recipes went on being told to the guild. Now the game's skill lines decide
-- (read by Features\Achievements.lua at login and whenever the game says they changed) : when that read works (it
-- found some profession) and a profession of the player's list is missing from it twice, at least half a minute
-- apart, the character no longer has it. Its recipes are forgotten, the next hello no longer tells it, and
-- guildmates take it off their lists (they drop what a hello no longer tells). Opening the book again reads it back.
local CONFIRM = 30
local function LineOf(id, record)
	local lines = ns.Achievements and ns.Achievements.LINES or {}
	if lines[id] then return id end
	for line, row in pairs(lines) do
		if row[1] == record.name then return line end
	end
	return nil
end

ns.Listen("SKILLS_READ", function(ranks, count)
	if type(ranks) ~= "table" or (tonumber(count) or 0) < 1 then return end -- the game said nothing : nothing is concluded
	local now, gone, again = ns.Uptime(), {}, false
	for id, record in pairs(own) do
		local line = id ~= Config.LOCKPICKING and LineOf(id, record)
		if line and not ranks[line] then
			if not missing[id] then
				missing[id], again = now, true
			elseif now - missing[id] >= CONFIRM then
				gone[#gone + 1] = record.name
			end
		else
			missing[id] = nil
		end
	end
	for _, name in ipairs(gone) do
		if Artisans.Forget(name) then
			ns.Notify("own", name .. " is no longer one of your professions: its recipes are off your list" .. (Store.Setting("shareRecipes") and ", and off your guildmates' Crafters page." or "."))
		end
	end
	if again then ns.After(CONFIRM + 2, function() ns.Achievements.ReadSkills() end) end
end)

------------------------------------------------------------------------------------------------------------
-- Lockpicking (asked for on 2026-11-23 : "make it report lockpicking from rogues as well"). Not a profession with
-- a book : a skill of the rogue's. Read from the game's skill lines (C_SkillInfo.GetSkillLineInfoByID, the way
-- the character pane reads a weapon skill) and kept as a profession of one recipe, the rogue's Pick Lock : so it
-- is told, listed and searched like any other, and "lock" or "lockbox" finds who can open one.

Artisans.lock = nil           -- what the last read found : { rank, max, name } or { none = why }

function Artisans.ReadSkills()
	local S = C_SkillInfo
	local rank, max, name
	if type(S) == "table" and S.GetSkillLineInfoByID then
		local info = Try(S.GetSkillLineInfoByID, Config.LOCKPICKING)
		if type(info) == "table" then rank, max, name = Plain(info.rank), Plain(info.maxRank), Plain(info.name) end
	end
	-- without the call by number : the skill lines one by one
	if type(rank) ~= "number" and type(S) == "table" and S.GetNumSkillLines and S.GetSkillLineInfo then
		for line = 1, math.min(200, tonumber(Plain(Try(S.GetNumSkillLines))) or 0) do
			local info = Try(S.GetSkillLineInfo, line)
			if type(info) == "table" and (Plain(info.skillID) == Config.LOCKPICKING or Plain(info.name) == "Lockpicking") then
				rank, max, name = Plain(info.rank), Plain(info.maxRank), Plain(info.name)
				break
			end
		end
	end
	if type(S) ~= "table" then
		Artisans.lock = { none = "this client has no skill lines for addons" }
		return false
	end
	if type(rank) ~= "number" or rank <= 0 then
		Artisans.lock = { none = "not a skill of this character" }
		return false
	end
	rank = math.floor(rank)
	name = (type(name) == "string" and name ~= "") and U.Clean(name, 30) or "Lockpicking"
	Artisans.lock = { rank = rank, max = tonumber(max) or 0, name = name }
	local record = own[Config.LOCKPICKING]
	if type(record) == "table" and record.skill == rank and record.name == name then return true end
	record = { id = Config.LOCKPICKING, name = name, skill = rank, max = tonumber(max) or 0, full = true, at = ns.Now(),
		list = { [Config.PICK_LOCK] = { name = Compat.SpellName(Config.PICK_LOCK) or "Pick Lock", mats = {} } } }
	own[Config.LOCKPICKING] = record
	Mirror()
	if Store.Setting("shareRecipes") then ns.Roster.HelloSoon() end
	return true
end

-- For the self-check.
function Artisans.LockLine()
	local lock = Artisans.lock
	if not lock then return "not read yet" end
	if lock.none then return lock.none end
	return lock.name .. " " .. lock.rank .. " of " .. lock.max .. (Store.Setting("shareRecipes") and ", told to the guild" or ", kept to yourself (sharing is off)")
end

------------------------------------------------------------------------------------------------------------
-- Recipes written by hand

function Artisans.AddCustom(name, prof, mats)
	name, prof, mats = U.Clean(name, 40), U.Clean(prof, 20), U.Clean(mats, 90)
	if name == "" then return false, "Give the recipe a name." end
	if #customs >= Config.CUSTOM_MAX then return false, "That is the most hand-written recipes Dawnwatch keeps." end
	local counter = (tonumber(Store.Char().revs.custom) or 0) + 1
	Store.Char().revs.custom = counter
	customs[#customs + 1] = { key = "c" .. U.Base36(counter), name = name, prof = prof, mats = mats }
	Mirror()
	ns.Roster.HelloSoon()
	return true
end

function Artisans.RemoveCustom(key)
	for at, custom in ipairs(customs) do
		if custom.key == key then
			table.remove(customs, at)
			Mirror()
			ns.Roster.HelloSoon()
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------------------
-- Answering a request

local function Parts(entries, joiner, room)
	local parts, current, size = {}, {}, 0
	for _, entry in ipairs(entries) do
		if #entry <= room then
			if size + #entry + 1 > room and #current > 0 then
				parts[#parts + 1] = table.concat(current, joiner)
				current, size = {}, 0
			end
			current[#current + 1] = entry
			size = size + #entry + 1
		end
	end
	if #current > 0 or #parts == 0 then parts[#parts + 1] = table.concat(current, joiner) end
	return parts
end

function Artisans.SendProfession(number, mode)
	local header, entries, joiner
	if number == CUSTOM then
		header = { prof = CUSTOM, pname = "Custom", skill = 0, hash = CustomHash(), count = #customs, mode = "c", part = 200, total = 200 }
		entries, joiner = {}, ";"
		local room = P.Room("AR", header, "body")
		for _, custom in ipairs(customs) do
			-- one too long for a message loses the end of its materials, not its place in the list
			local entry, mats = P.EncodeCustom(custom), custom.mats or ""
			while #entry > room and #mats > 0 do
				mats = U.Bytes(mats, math.floor(#mats * 0.7))
				entry = P.EncodeCustom({ key = custom.key, name = custom.name, prof = custom.prof, mats = mats })
			end
			entries[#entries + 1] = entry
		end
	else
		local record = own[number]
		if not record then return false end
		local ids = U.Keys(record.list)
		table.sort(ids)
		header = { prof = number, pname = record.name or "?", skill = record.skill or 0, hash = U.Fingerprint(ids), count = #ids, mode = mode, part = 200, total = 200 }
		entries, joiner = {}, mode == "f" and ";" or ","
		local room = P.Room("AR", header, "body")
		for _, recipe in ipairs(ids) do
			if mode == "f" then
				-- Every recipe must be in the answer, or its fingerprint will not match and the whole list is
				-- thrown away : one too long for a message goes without its name (the number still names it).
				local detail = record.list[recipe]
				local entry = P.EncodeRecipe({ id = recipe, name = detail.name, mats = detail.mats })
				if #entry > room then entry = P.EncodeRecipe({ id = recipe, name = "", mats = detail.mats }) end
				entries[#entries + 1] = entry
			else
				entries[#entries + 1] = U.Base36(recipe)
			end
		end
	end
	local parts = Parts(entries, joiner, P.Room("AR", header, "body"))
	if #parts > 200 then
		if mode == "f" then return Artisans.SendProfession(number, "i") end -- too many with details : numbers only
		return false
	end
	header.total = #parts
	for at, body in ipairs(parts) do
		header.part, header.body = at, body
		Comms.Send("AR", header, { prio = 3 })
	end
	return true
end

Comms.On("AQ", function(data, sender)
	if data.target ~= ns.Me() or not Store.Setting("shareRecipes") then return end
	local key, now = data.prof .. data.mode, ns.Uptime()
	if answered[key] and now - answered[key] < Config.ARTISAN_ANSWER_FLOOR then return end
	if Artisans.SendProfession(data.prof, data.mode) then answered[key] = now end
end)

------------------------------------------------------------------------------------------------------------
-- Hearing about others

local function Member(name)
	local member = catalog[name]
	if type(member) ~= "table" then
		member = {}
		catalog[name] = member
	end
	if type(member.profs) ~= "table" then member.profs = {} end
	if type(member.custom) ~= "table" then member.custom = {} end
	return member
end

ns.Listen("PROFILE_HEARD", function(sender, profs)
	local member = Member(sender)
	local told, changed = {}, false
	stale[sender] = stale[sender] or {}
	for _, prof in ipairs(profs) do
		-- what is not a profession is not taken (and the loop below drops a copy kept from before)
		if prof.id == CUSTOM or Artisans.IsProfession(prof.id) then
		told[prof.id] = true
		if prof.id == CUSTOM then
			if member.customHash ~= prof.hash then stale[sender][CUSTOM] = prof else stale[sender][CUSTOM] = nil end
		else
			local have = member.profs[prof.id]
			if have and have.hash == prof.hash then
				stale[sender][prof.id] = nil
				if have.skill ~= prof.skill then have.skill, changed = prof.skill, true end
			else
				stale[sender][prof.id] = prof
			end
		end
		end
	end
	-- what they no longer tell, they no longer share
	for id in pairs(member.profs) do
		if not told[id] then member.profs[id], changed = nil, true end
	end
	if not told[CUSTOM] and next(member.custom) ~= nil then
		member.custom, member.customHash, changed = {}, nil, true
	end
	if next(stale[sender]) == nil then stale[sender] = nil end
	if changed then Dirty() else ns.Fire("ARTISANS_CHANGED") end
end)

local function Commit(sender, number, slot)
	if number ~= CUSTOM and not Artisans.IsProfession(number, slot.pname) then return false end
	local member = Member(sender)
	if slot.mode == "c" then
		local custom = {}
		for part = 1, slot.total do
			local list = P.DecodeCustoms(slot.parts[part])
			if not list then return false end
			for _, item in ipairs(list) do custom[item.key] = { name = item.name, prof = item.prof, mats = item.mats } end
		end
		if U.Count(custom) > Config.CUSTOM_MAX then return false end
		member.custom, member.customHash = custom, slot.hash
	else
		local ids, set, details = {}, {}, {}
		for part = 1, slot.total do
			if slot.mode == "f" then
				local list = P.DecodeRecipes(slot.parts[part])
				if not list then return false end
				for _, recipe in ipairs(list) do
					if not set[recipe.id] then
						set[recipe.id] = true
						ids[#ids + 1] = recipe.id
						details[recipe.id] = recipe
					end
				end
			else
				local list = P.DecodeIds(slot.parts[part])
				if not list then return false end
				for _, recipe in ipairs(list) do
					if not set[recipe] then
						set[recipe] = true
						ids[#ids + 1] = recipe
					end
				end
			end
		end
		-- every part arrived whole only if the numbers give the fingerprint the crafter sent
		if #ids > Config.ARTISAN_MAX_RECIPES or U.Fingerprint(ids) ~= slot.hash then return false end
		for recipe, detail in pairs(details) do
			if not (book[recipe] and book[recipe].src == "own") then
				book[recipe] = { name = detail.name, mats = detail.mats, src = "guild", out = book[recipe] and book[recipe].out or nil }
			end
		end
		member.profs[number] = { name = slot.pname, skill = slot.skill, hash = slot.hash, count = #ids, ids = set, at = ns.Now() }
	end
	if stale[sender] then
		stale[sender][number] = nil
		if next(stale[sender]) == nil then stale[sender] = nil end
	end
	Dirty()
	return true
end

Comms.On("AR", function(data, sender)
	if data.part > data.total then return end
	if (data.mode == "c") ~= (data.prof == CUSTOM) then return end
	incoming[sender] = incoming[sender] or {}
	local slot = incoming[sender][data.prof]
	if not slot or slot.hash ~= data.hash or slot.total ~= data.total or slot.mode ~= data.mode then
		slot = { hash = data.hash, total = data.total, mode = data.mode, parts = {}, got = 0 }
		incoming[sender][data.prof] = slot
	end
	slot.at, slot.pname, slot.skill = ns.Uptime(), data.pname, data.skill
	if not slot.parts[data.part] then
		slot.parts[data.part] = data.body
		slot.got = slot.got + 1
	end
	if slot.got == slot.total then
		incoming[sender][data.prof] = nil
		Commit(sender, data.prof, slot)
	end
end)

Comms.On("AN", function(data, sender)
	if not Artisans.IsProfession(data.prof, data.pname) then return end
	local member = Member(sender)
	local have = member.profs[data.prof]
	local recipes = P.DecodeRecipes(data.body)
	local ids
	if recipes then
		ids = {}
		for index, recipe in ipairs(recipes) do ids[index] = recipe.id end
	end
	local function Stale()
		stale[sender] = stale[sender] or {}
		stale[sender][data.prof] = { id = data.prof, hash = data.hash, skill = data.skill, count = data.count }
		ns.Fire("ARTISANS_CHANGED")
	end
	if not ids or not have or have.hash ~= data.prev then return Stale() end
	local all = U.Keys(have.ids)
	for _, recipe in ipairs(ids) do
		if not have.ids[recipe] then all[#all + 1] = recipe end
	end
	if #all > Config.ARTISAN_MAX_RECIPES or U.Fingerprint(all) ~= data.hash then return Stale() end
	for _, recipe in ipairs(recipes) do
		have.ids[recipe.id] = true
		if not (book[recipe.id] and book[recipe.id].src == "own") then
			book[recipe.id] = { name = recipe.name, mats = recipe.mats, src = "guild", out = book[recipe.id] and book[recipe.id].out or nil }
		end
	end
	have.hash, have.count, have.skill, have.at = data.hash, #all, data.skill, ns.Now()
	Dirty()
end)

------------------------------------------------------------------------------------------------------------
-- Asking

local function NextRequest()
	if requesting then return end
	local request = table.remove(requests, 1)
	if not request then return end
	requesting = true
	local have = catalog[request.member] and catalog[request.member].profs and catalog[request.member].profs[request.prof]
	Comms.Send("AQ", { target = request.member, prof = request.prof, mode = request.prof == CUSTOM and "f" or Config.ARTISAN_MODE,
		have = have and have.hash or "" }, { prio = 3 })
	ns.After(Config.ARTISAN_REQUEST_GAP, function()
		requesting = false
		NextRequest()
	end)
end

-- Ask online crafters for every profession whose copy here is out of date. Returns how many were asked.
function Artisans.RequestStale()
	local now, asked = ns.Uptime(), 0
	for member, profs in pairs(stale) do
		if member ~= ns.Me() and ns.Roster.IsOnline(member) then
			for number in pairs(profs) do
				local key = member .. ":" .. number
				if not requested[key] or now - requested[key] > 150 then
					requested[key] = now
					requests[#requests + 1] = { member = member, prof = number }
					asked = asked + 1
				end
			end
		end
	end
	NextRequest()
	return asked
end

-- How many professions of others are known to be out of date here, and how many of those are being fetched.
function Artisans.StaleCount()
	local count = 0
	for member, profs in pairs(stale) do
		if member ~= ns.Me() then count = count + U.Count(profs) end
	end
	return count, #requests + (requesting and 1 or 0)
end

------------------------------------------------------------------------------------------------------------
-- Searching

function Artisans.RecipeName(recipe)
	local known = book[recipe]
	if known and known.name and known.name ~= "" then return known.name end
	local name = Compat.SpellName(recipe)
	if name then return name end
	local row = Data().list[recipe]
	return (row and row[6]) or ("Recipe " .. recipe)
end

-- The materials of an entry : { { name, count, item }, ... } and whether every name is loaded.
function Artisans.Mats(entry)
	local out, whole = {}, true
	if entry.custom then return out, true end
	for _, mat in ipairs(Artisans.RecipeMats(entry.id) or {}) do
		local name = Artisans.ItemName(mat.item)
		if not name then whole = false end
		out[#out + 1] = { name = name or ("item " .. mat.item), count = mat.count, item = mat.item }
	end
	return out, whole
end

function Artisans.KnowsMats(entry)
	return entry.custom or (type(entry.id) == "number" and Artisans.RecipeMats(entry.id) ~= nil)
end

local function Build()
	local byKey, list = {}, {}
	for member, data in pairs(catalog) do
		if type(data) == "table" then
			for number, prof in pairs(data.profs or {}) do
				for recipe in pairs(prof.ids or {}) do
					local key = "r" .. recipe
					local entry = byKey[key]
					if not entry then
						entry = { key = key, id = recipe, name = Artisans.RecipeName(recipe), prof = prof.name or "?", crafters = {} }
						byKey[key] = entry
						list[#list + 1] = entry
					end
					entry.crafters[#entry.crafters + 1] = { name = member, skill = prof.skill or 0 }
				end
			end
			for key, custom in pairs(data.custom or {}) do
				local entry = { key = "c:" .. member .. ":" .. key, custom = true, name = custom.name, prof = custom.prof ~= "" and custom.prof or "Custom",
					matsText = custom.mats or "", crafters = { { name = member, skill = 0 } }, owner = member, ckey = key }
				list[#list + 1] = entry
			end
		end
	end
	-- What KinFolk knows of guildmates' recipes, where KinFolk is there : names only, read from its saved data
	-- and never sent on. A recipe Dawnwatch has too gets the crafter added ; one it has not gets an entry
	-- without a number or materials.
	local byName = {}
	for _, entry in ipairs(list) do
		if not entry.custom then byName[U.Fold(entry.prof) .. "\031" .. U.Fold(entry.name)] = entry end
	end
	for _, crafter in ipairs(ns.Bridges.KinFolkCrafters()) do
		for _, recipe in ipairs(Artisans.IsProfession(nil, crafter.prof) and crafter.recipes or {}) do
			local key = U.Fold(crafter.prof) .. "\031" .. U.Fold(recipe)
			local entry = byName[key]
			if not entry then
				entry = { key = "k:" .. U.Fold(crafter.prof) .. ":" .. U.Fold(recipe), name = recipe, prof = crafter.prof, crafters = {}, borrowed = "KinFolk" }
				byName[key] = entry
				list[#list + 1] = entry
			end
			local listed = false
			for _, have in ipairs(entry.crafters) do
				if have.name == crafter.name then listed = true end
			end
			if not listed then entry.crafters[#entry.crafters + 1] = { name = crafter.name, skill = crafter.skill, via = "KinFolk" } end
		end
	end
	table.sort(list, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.key < b.key
	end)
	index = list
	return list
end

-- The guild's recipe list. Built again only when a recipe list changed (Dirty) or KinFolk's reading did, never on a
-- roster update : nothing in it rests on the roster (0.31.0 ; with the Crafters page open, every roster update had
-- rebuilt it). KinFolk's saved data is read again at most once a minute, and a change tells BRIDGES_CHANGED.
local function Index()
	ns.Bridges.KinFolkCrafters()
	return index or Build()
end

-- The recipes nobody in the guild is known to have : those of the data, and those the player's own books list as
-- not learned, as entries like the guild's (no crafters ; `unlearned`, `skill`). Worked out again with the guild's
-- list ; a recipe the guild's list has, by number or by profession and name (KinFolk's), is left out.
local unknown, unknownFor
local dataNames, findText = {}, {}   -- [recipe] = the name shown ; the folded text a search reads (both kept)

local function ProfName(number, names)
	return names[number] or Data().profs[number]
end

local function Unknown()
	local list = Index()
	if unknown and unknownFor == list then return unknown end
	local have, haveName = {}, {}
	for _, entry in ipairs(list) do
		if type(entry.id) == "number" then have[entry.id] = true end
		if not entry.custom then haveName[U.Fold(entry.prof) .. "\031" .. U.Fold(entry.name)] = true end
	end
	-- a profession by the name the game gives it here (the player's books, a guildmate's), else the data's
	local names = {}
	for number, record in pairs(own) do
		if type(record) == "table" and type(record.name) == "string" then names[number] = record.name end
	end
	for _, data in pairs(catalog) do
		for number, prof in pairs(type(data) == "table" and type(data.profs) == "table" and data.profs or {}) do
			if type(prof) == "table" and type(prof.name) == "string" and not names[number] then names[number] = prof.name end
		end
	end
	local out = {}
	local function Add(recipe, prof, name, skill)
		if have[recipe] or type(prof) ~= "string" or not Artisans.IsProfession(nil, prof) then return end
		if haveName[U.Fold(prof) .. "\031" .. U.Fold(name)] then return end
		have[recipe] = true
		out[#out + 1] = { key = "u" .. recipe, id = recipe, name = name, prof = prof, crafters = {}, unlearned = true, skill = skill }
	end
	for recipe, row in pairs(Data().list) do
		local name = dataNames[recipe]
		if not name then
			name = Compat.SpellName(recipe) or row[6]
			dataNames[recipe] = name
		end
		Add(recipe, ProfName(row[1], names), name, row[2])
	end
	for _, recipe in ipairs(Artisans.Unlearned()) do Add(recipe.id, recipe.prof, recipe.name, Artisans.SkillOf(recipe.id)) end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	unknown, unknownFor = out, list
	return out
end

-- Does an unlearned recipe's name or one of its materials hold the (folded) text ? The material it matched by, or
-- true for the name ; nil. Read from the data's names, so a search never asks the game for a thousand items.
local function FindUnknown(entry, folded)
	local text = findText[entry.id]
	if not text then
		local words = { U.Fold(entry.name) }
		for _, mat in ipairs(Artisans.RecipeMats(entry.id) or {}) do words[#words + 1] = U.Fold(Data().items[mat.item] or Compat.ItemName(mat.item) or "") end
		text = table.concat(words, "\031")
		findText[entry.id] = text
	end
	if not text:find(folded, 1, true) then return nil end
	if U.Fold(entry.name):find(folded, 1, true) then return true end
	for _, mat in ipairs(Artisans.RecipeMats(entry.id) or {}) do
		local name = Data().items[mat.item] or Compat.ItemName(mat.item)
		if name and U.Fold(name):find(folded, 1, true) then return name end
	end
	return true
end

-- How many recipes each profession has : { [profession] = { all = n, known = learned in the guild } }, the data's
-- professions and the guild's.
function Artisans.RecipeCounts()
	local out = {}
	for _, entry in ipairs(Index()) do
		if not entry.custom then
			local count = out[entry.prof] or { all = 0, known = 0 }
			count.all, count.known = count.all + 1, count.known + 1
			out[entry.prof] = count
		end
	end
	for _, entry in ipairs(Unknown()) do
		local count = out[entry.prof] or { all = 0, known = 0 }
		count.all = count.all + 1
		out[entry.prof] = count
	end
	return out
end

-- Recipes whose name, or one of whose materials, holds the text.
-- filter : { prof = "name", online = true, crafter = "only what this guildmate makes", unlearned = true : and the
-- recipes nobody in the guild has learned, after those somebody has }
function Artisans.Search(text, filter)
	filter = filter or {}
	local mark = ns.Bridges.KinFolkMark()
	if mark ~= kinMark then kinMark, index = mark, nil end
	text = U.Trim(text or "")
	local out = {}
	for _, entry in ipairs(Index()) do
		local keep = not filter.prof or filter.prof == "" or entry.prof == filter.prof
		if keep and filter.crafter then
			keep = false
			for _, crafter in ipairs(entry.crafters) do
				if crafter.name == filter.crafter then
					keep = true
					break
				end
			end
		end
		if keep and filter.online then
			keep = false
			for _, crafter in ipairs(entry.crafters) do
				if ns.Roster.IsOnline(crafter.name) then
					keep = true
					break
				end
			end
		end
		if keep and text ~= "" then
			keep = U.Contains(entry.name, text)
			-- the rogue's Pick Lock is what opens a lockbox
			if not keep and entry.id == Config.PICK_LOCK then keep = U.Contains("lockbox lock box locked chest strongbox junkbox", text) end
			if not keep and entry.custom then keep = U.Contains(entry.matsText, text) end
			if not keep and not entry.custom then
				for _, mat in ipairs(Artisans.Mats(entry)) do
					if U.Contains(mat.name, text) then
						keep = true
						entry.byMat = mat.name
						break
					end
				end
			else
				entry.byMat = nil
			end
		elseif keep then
			entry.byMat = nil
		end
		if keep then out[#out + 1] = entry end
	end
	if filter.unlearned and not filter.crafter and not filter.online then
		local folded = U.Fold(text)
		for _, entry in ipairs(Unknown()) do
			if not filter.prof or filter.prof == "" or entry.prof == filter.prof then
				local found = text == "" or FindUnknown(entry, folded)
				if found then
					entry.byMat = type(found) == "string" and found or nil
					out[#out + 1] = entry
				end
			end
		end
	end
	return out
end

-- Who makes what, by profession : { [profession] = { { name, skill, count, via }, ... } }, read from the same
-- catalog the search reads. `count` is how many of that profession's recipes they make ; `via` is "KinFolk"
-- when every one of them is known only from KinFolk's data.
function Artisans.ByProfession()
	local mark = ns.Bridges.KinFolkMark()
	if mark ~= kinMark then kinMark, index = mark, nil end
	local out, seen = {}, {}
	for _, entry in ipairs(Index()) do
		local prof = entry.prof or "?"
		out[prof], seen[prof] = out[prof] or {}, seen[prof] or {}
		for _, crafter in ipairs(entry.crafters) do
			local row = seen[prof][crafter.name]
			if not row then
				row = { name = crafter.name, skill = 0, count = 0, via = crafter.via, lock = entry.id == Config.PICK_LOCK or nil }
				seen[prof][crafter.name] = row
				table.insert(out[prof], row)
			end
			row.count = row.count + 1
			if (tonumber(crafter.skill) or 0) > row.skill then row.skill = tonumber(crafter.skill) end
			if not crafter.via then row.via = nil end
		end
	end
	return out
end

-- Who makes it : online first, then the higher skill. { { name, online, skill, class }, ... }
function Artisans.Crafters(entry)
	local out = {}
	for _, crafter in ipairs(entry.crafters) do
		local member = ns.Roster.Get(crafter.name)
		out[#out + 1] = { name = crafter.name, skill = crafter.skill, via = crafter.via, online = ns.Roster.IsOnline(crafter.name),
			class = member and member.class or (crafter.name == ns.Me() and ns.MyClass() or nil), me = crafter.name == ns.Me() }
	end
	table.sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		if a.skill ~= b.skill then return a.skill > b.skill end
		return a.name < b.name
	end)
	return out
end

-- `all` : and every profession of the data (Show unlearned).
function Artisans.ProfessionNames(all)
	local seen, out = {}, {}
	for _, entry in ipairs(Index()) do
		if not seen[entry.prof] then
			seen[entry.prof] = true
			out[#out + 1] = entry.prof
		end
	end
	for _, entry in ipairs(all and Unknown() or {}) do
		if not seen[entry.prof] then
			seen[entry.prof] = true
			out[#out + 1] = entry.prof
		end
	end
	table.sort(out)
	return out
end

-- "4 Mithril Bar, 2 Core of Earth"
function Artisans.MatsText(entry)
	if entry.custom then return entry.matsText or "" end
	local words = {}
	for _, mat in ipairs(Artisans.Mats(entry)) do words[#words + 1] = mat.count .. " " .. mat.name end
	return table.concat(words, ", ")
end

-- The whisper a member sends a crafter. Never longer than a chat line. Since 0.18.5 the item and its materials are
-- the game's own links (the user : "link items/materials in whisper when asking a crafter"), as many as fit : first
-- everything linked, then the item linked and the materials named, then names only. A link is never cut.
function Artisans.WhisperText(entry, crafter)
	if entry.id == Config.PICK_LOCK then return "Hi " .. U.FirstName(crafter) .. "! Could you open a lockbox for me?" end
	local made = not entry.custom and Artisans.OutputOf(entry.id) or nil
	local itemLink = made and Compat.ItemLink(made) or nil
	-- `withMats` : and what it takes, when that is known
	local function Text(linkItem, linkMats, withMats)
		local text = "Hi " .. U.FirstName(crafter) .. "! Could you craft " .. ((linkItem and itemLink) or entry.name) .. " for me?"
		if not withMats then return text end
		local words = {}
		if entry.custom then
			if (entry.matsText or "") ~= "" then words[1] = entry.matsText end
		else
			for _, mat in ipairs(Artisans.Mats(entry)) do
				words[#words + 1] = mat.count .. " " .. ((linkMats and Compat.ItemLink(mat.item)) or mat.name)
			end
		end
		if #words == 0 then return text end
		return text .. " It takes " .. table.concat(words, ", ") .. "."
	end
	for _, way in ipairs({ { true, true, true }, { true, false, true }, { false, false, true }, { true, false, false } }) do
		local text = Text(way[1], way[2], way[3])
		if #text <= 250 then return text end
	end
	return U.Bytes(Text(false, false, false), 250)
end

-- What the player's own books list as not learned : { { id, name, prof }, ... }. Kept on this computer only.
function Artisans.Unlearned()
	local out = {}
	for _, record in pairs(own) do
		if type(record.unlearned) == "table" then
			for recipe, name in pairs(record.unlearned) do
				if type(recipe) == "number" and type(name) == "string" then
					out[#out + 1] = { id = recipe, name = name, prof = record.name or "?" }
				end
			end
		end
	end
	return out
end

-- The item a recipe makes, for its icon (0.14.1 : the recipe's own spell often has no picture of what it makes).
-- What the player's own book said ; else what the game says of the recipe (it answers for any recipe : its
-- crafting orders ask about recipes the player does not know) ; else the item of the recipe's name, when the
-- client knows it. Kept once found ; nil when nothing says.
local outLooked = {}       -- recipes asked about this session without an answer
function Artisans.OutputOf(recipe)
	if type(recipe) ~= "number" then return nil end
	local known = book[recipe]
	if type(known) == "table" and type(known.out) == "number" and known.out > 0 then return known.out end
	if type(outLooked[recipe]) == "number" then return outLooked[recipe] end
	if outLooked[recipe] then return nil end
	outLooked[recipe] = true
	local out
	local T = C_TradeSkillUI
	if type(T) == "table" and T.GetRecipeSchematic then
		local schematic = Try(T.GetRecipeSchematic, recipe, false)
		out = type(schematic) == "table" and Plain(schematic.outputItemID) or nil
	end
	if type(out) ~= "number" or out <= 0 then
		local row = Data().list[recipe] -- (0.30.0) what the data says the recipe makes
		out = row and row[3] > 0 and row[3] or nil
	end
	if type(out) ~= "number" or out <= 0 then
		out = Compat.ItemId(type(known) == "table" and known.name or Artisans.RecipeName(recipe))
	end
	if type(out) ~= "number" or out <= 0 then return nil end
	if type(known) == "table" then known.out = out else outLooked[recipe] = out end
	return out
end

-- The materials of a recipe as they are kept : { { item, count }, ... } ; nil when they are not known here.
function Artisans.RecipeMats(recipe)
	local known = book[recipe]
	if type(known) == "table" and type(known.mats) == "table" then return known.mats end
	-- (0.30.0) what the player's own book said of it unlearned, else what the data says, where nobody here told it
	return OwnUnlearnedMats(recipe) or DataMats(recipe)
end

-- The entry of a recipe in the guild's list (who makes it), by its number. nil when nobody is known to.
function Artisans.ByRecipe(recipe)
	local key = "r" .. tostring(recipe)
	for _, entry in ipairs(Index()) do
		if entry.key == key then return entry end
	end
	return nil
end

-- The player's own recipe that makes an item, when one of their books has one : { id, name, mats, yield, prof }.
-- Only the player's own : a guildmate's list tells a recipe's name and materials, not what comes out of it.
function Artisans.MakerOf(item)
	if not makers then
		makers = {}
		for _, record in pairs(own) do
			for recipe, detail in pairs(record.list) do
				local out = type(detail) == "table" and detail.out
				if type(out) == "number" and type(detail.mats) == "table" and #detail.mats > 0 then
					local had = makers[out]
					if not had or recipe < had.id then
						makers[out] = { id = recipe, name = detail.name, mats = detail.mats, yield = math.max(1, tonumber(detail.yield) or 1), prof = record.name }
					end
				end
			end
		end
	end
	return makers[item]
end

-- The number of a material by its name, among the materials of every recipe heard of : the whole name, or a
-- part of it that fits one material only. Returns the number and the name, or nil.
function Artisans.FindItem(text)
	text = U.Fold(U.Trim(text or ""))
	if text == "" then return nil end
	local seen, part, parts = {}, nil, 0
	for _, known in pairs(book) do
		for _, mat in ipairs(type(known) == "table" and type(known.mats) == "table" and known.mats or {}) do
			if not seen[mat.item] then
				seen[mat.item] = true
				local name = Compat.ItemName(mat.item)
				if name then
					local folded = U.Fold(name)
					if folded == text then return mat.item, name end
					if folded:find(text, 1, true) then part, parts = { mat.item, name }, parts + 1 end
				end
			end
		end
	end
	if parts == 1 then return part[1], part[2] end
	return nil
end

-- The player's own professions as read : { { name, skill, max, count, full, at }, ... }
function Artisans.Own()
	local out = {}
	for _, record in pairs(own) do
		out[#out + 1] = { name = record.name or "?", skill = record.skill or 0, max = record.max or 0, count = U.Count(record.list), full = record.full == true, at = record.at }
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- What a guildmate is known to make, for the roster's member card : the professions whose lists are here
-- ({ { id, name, skill, count }, ... } by name), how many recipes they wrote by hand, and how many
-- professions they told of whose list has not been fetched yet. Reads what is there and asks nobody.
function Artisans.ProfessionsOf(name)
	local out, written, waiting = {}, 0, 0
	local data = catalog[name]
	local profs = type(data) == "table" and type(data.profs) == "table" and data.profs or {}
	for id, prof in pairs(profs) do
		if type(id) == "number" and type(prof) == "table" then
			out[#out + 1] = { id = id, name = type(prof.name) == "string" and prof.name or "?", skill = tonumber(prof.skill) or 0, count = tonumber(prof.count) or 0 }
		end
	end
	if type(data) == "table" and type(data.custom) == "table" then written = U.Count(data.custom) end
	for id in pairs(stale[name] or {}) do
		if id ~= CUSTOM and not profs[id] then waiting = waiting + 1 end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return out, written, waiting
end

-- A member's skill in one profession, by its skill line or else its name, from their recipe lists ; nil when not
-- known or 0. Makes no table : Achievements asks it for every member and every profession on each roster update
-- (0.31.0 ; through ProfessionsOf that made about 730 KB of garbage a check in a guild of 141).
function Artisans.MemberSkill(name, line, profName)
	local data = catalog[name]
	local profs = type(data) == "table" and type(data.profs) == "table" and data.profs or nil
	if not profs then return nil end
	local prof = profs[line]
	if type(prof) ~= "table" and profName then
		prof = nil
		for id, entry in pairs(profs) do
			if type(id) == "number" and type(entry) == "table" and entry.name == profName then
				prof = entry
				break
			end
		end
	end
	local skill = type(prof) == "table" and tonumber(prof.skill) or 0
	return skill > 0 and skill or nil
end

function Artisans.Totals()
	local recipes, crafters = #(Index()), 0
	for _, data in pairs(catalog) do
		if type(data) == "table" and (next(data.profs or {}) ~= nil or next(data.custom or {}) ~= nil) then crafters = crafters + 1 end
	end
	return recipes, crafters
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local guild = Store.Guild()
	catalog = guild and guild.artisans or {}
	for _, data in pairs(catalog) do
		if type(data) == "table" and type(data.profs) == "table" then
			for id, prof in pairs(data.profs) do
				if not Artisans.IsProfession(id, type(prof) == "table" and prof.name or nil) then
					for recipe in pairs(type(prof) == "table" and type(prof.ids) == "table" and prof.ids or {}) do book[recipe] = nil end
					data.profs[id] = nil
				end
			end
		end
	end
	stale, incoming, requests = {}, {}, {}
	Mirror()
end

-- Until 0.10.2 the player was known by first name alone, and their own recipes stand in the guild's catalog
-- under it : beside the entry under their whole name that made two crafters of one character. The old entry is
-- a copy of the player's own book (Mirror writes that anew), so it is simply taken out : once the game's roster
-- has been read, and unless a guildmate really bears that one name.
local function OneName()
	local me = ns.Me()
	local first = me and U.FirstName(me) or nil
	if not first or first == me or not catalog[first] then return end
	if ns.Roster.Get(first) then return end
	catalog[first] = nil
	Dirty()
	ns.Fire("ARTISANS_CHANGED")
end

function Artisans.Init()
	local char, db = Store.Char(), Store.db
	own, customs = char.recipes, char.custom
	if type(db.recipeBook) ~= "table" then db.recipeBook = {} end
	book = db.recipeBook
	for id, record in pairs(own) do
		if type(record) ~= "table" or type(record.list) ~= "table" then
			own[id] = nil
		elseif not Artisans.IsProfession(id, record.name) then
			for recipe in pairs(record.list) do book[recipe] = nil end
			own[id] = nil
		end
	end
	local planned = false
	local function Soon()
		if planned then return end
		planned = true
		ns.After(Config.SCAN_DELAY, function()
			planned = false
			Artisans.Scan()
		end)
	end
	ns.OnEvent("TRADE_SKILL_SHOW", Soon)
	ns.OnEvent("TRADE_SKILL_LIST_UPDATE", Soon)
	ns.OnEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", Soon)
	ns.OnEvent("NEW_RECIPE_LEARNED", Soon)
	-- a rogue's lockpicking : at login, and whenever the game says the skill lines changed (a point gained)
	local skillsPlanned = false
	ns.OnEvent("SKILL_LINES_CHANGED", function()
		if skillsPlanned then return end
		skillsPlanned = true
		ns.After(2, function()
			skillsPlanned = false
			Artisans.ReadSkills()
		end)
	end)
	-- item names arrive late : lists that show them draw again
	local redraw = false
	ns.OnEvent("GET_ITEM_INFO_RECEIVED", function()
		outLooked = {} -- an item of a recipe's name may be known now
		if redraw then return end
		redraw = true
		ns.After(1, function()
			redraw = false
			ns.Fire("ARTISANS_CHANGED")
		end)
	end)
end

function Artisans.Ready()
	Bind()
	ns.After(3, Artisans.ReadSkills)
	ns.Commands.Add("forget", function(rest)
		local name = U.Trim(rest or "")
		if name == "" then return ns.Print("Type the profession you no longer have: /dw forget Tailoring") end
		if Artisans.Forget(name) then
			ns.Print(name .. " is off your list of professions" .. (Store.Setting("shareRecipes") and ", and your guildmates' lists follow within half a minute." or "."))
		else
			ns.Print("None of your professions read by Dawnwatch is called \"" .. name .. "\".")
		end
	end, "/dw forget <profession> - take a profession you no longer have off your list (and your guildmates')")
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("ROSTER_READ", OneName)
	ns.Listen("ME_CHANGED", function(name, was)
		if was and catalog[was] then catalog[was] = nil end
		Mirror()
	end)
	ns.Listen("BRIDGES_CHANGED", function(which) if which == "KinFolk" then index = nil end end)
	ns.Every(60, function()
		local now = ns.Uptime()
		for member, profs in pairs(incoming) do
			for number, slot in pairs(profs) do
				if now - slot.at > 180 then profs[number] = nil end -- an answer that never finished
			end
			if next(profs) == nil then incoming[member] = nil end
		end
	end)
end
