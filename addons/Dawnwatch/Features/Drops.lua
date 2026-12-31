-- Dawnwatch: loot and rolls in dungeons and raids (0.37.0), with or without Gargul. The user, 2026-12-13 : "it needs
-- to show loot history, even if gargul isnt installed, it should show loot/roll history for personal (your
-- dungeon,raids) and then guild-wide (different tabs)".
--
-- Read from the game's own loot lines (CHAT_MSG_LOOT ; unlike guild chat and /roll lines, the game does not hold them
-- back inside instances) : who received what, each Need, Greed, Disenchant and Pass, each roll's number, who won,
-- everyone passed. Their wordings are the client's own (LOOT_ITEM, LOOT_ROLL_WON ... read from _G), the English ones
-- when a client lacks one. The boss is the one ENCOUNTER_END said died in the last ten minutes, or the one the game's
-- loot history (C_LootHistory, where this client keeps one) names. Only in a dungeon or a raid (GetInstanceInfo :
-- "party" or "raid") ; the open world, battlegrounds and arenas are left out.
--
--   * mine : what this character got there, and every roll it made, won or lost, with who won and everyone's rolls ;
--     kept on this character only (Store.CharPart("loot")), uncommon and better, at most Drops.MINE_MOST, a year.
--   * the guild's : the rare and better items guildmates got there, how (Need 97, Greed, looted, from the loot master),
--     where and from which boss. Each member's Dawnwatch sends their own ; a guildmate's who has no Dawnwatch is sent
--     by one who saw it, after a short random wait, whoever is first. Settings, Sharing : "My rare finds" off sends
--     nothing. Sheets (Features\Sheets.lua) as LootLog's, kind GD : one an hour of the realm's clock, "D2026121320",
--     then "D2026121320b" when one is full ; anyone in the guild may add to one, they merge ; ninety days kept.
--   * Gargul's awards (Features\LootLog.lua) are shown with them on the Guild Loot page ; an item found and awarded
--     is one.
local ADDON, ns = ...

local U, P, Compat, Store, Sheets = ns.Util, ns.Protocol, ns.Compat, ns.Store, ns.Sheets

local Drops = ns.Part("Drops")

Drops.DAYS = 90                  -- the guild's finds are kept this long (as LootLog's awards)
Drops.MINE_DAYS = 365            -- the character's own
Drops.MINE_MOST = 1000
Drops.KEEP_QUALITY = 2           -- uncommon and better are kept as the character's own
Drops.SHARE_QUALITY = 3          -- rare and better go to the guild
local KEEP = Drops.DAYS * 86400
local FULL = 4200                -- a sheet's text past this begins the hour's next sheet
local MOST = 160                 -- the most finds one sheet may hold
local QUIET, LONGEST = 12, 45    -- finds are sent when none came for QUIET seconds, or LONGEST after the first
local WAIT_MIN, WAIT_MAX = 25, 70 -- a guildmate without Dawnwatch : the wait before writing down what they got
local SAME = 900                 -- the same item to the same member within this long is one find
local WON_THEN_GOT = 180         -- "won" then "receives loot" of the same item within this long : one
local OPEN_FOR = 600             -- a roll heard of and never ended is forgotten after this
local BOSS_FOR = 600             -- loot this soon after a boss died is that boss's
local ROLLS_KEPT = 10            -- the most rolls kept with one of the character's own
local SUFFIX = "bcdefghijklmnopqrstuvwxyz"

Drops.heard = { lines = 0, read = 0, rolls = 0, ended = 0, history = 0, bosses = 0 } -- for /dw diag

------------------------------------------------------------------------------------------------------------
-- The game's loot lines

-- The global's name, what it says, the English wording, what its arguments are (in the game's order), the choice it
-- tells, and whether it is about the player. Tried in this order : the more particular first (several of them read
-- as a looser one too : "You won" as "%s won", "x2." as part of an item).
local LINES = {
	{ "LOOT_ITEM_SELF_MULTIPLE", "got", "You receive loot: %sx%d.", { "item", "count" }, nil, true },
	{ "LOOT_ITEM_SELF", "got", "You receive loot: %s.", { "item" }, nil, true },
	{ "LOOT_ITEM_MULTIPLE", "got", "%s receives loot: %sx%d.", { "who", "item", "count" } },
	{ "LOOT_ITEM", "got", "%s receives loot: %s.", { "who", "item" } },
	{ "LOOT_ROLL_YOU_WON_NO_SPAM_NEED", "won", "You won: %2$s |cff818181(Need - %1$d)|r", { "roll", "item" }, "n", true },
	{ "LOOT_ROLL_YOU_WON_NO_SPAM_GREED", "won", "You won: %2$s |cff818181(Greed - %1$d)|r", { "roll", "item" }, "g", true },
	{ "LOOT_ROLL_YOU_WON_NO_SPAM_DE", "won", "You won: %2$s |cff818181(Disenchant - %1$d)|r", { "roll", "item" }, "d", true },
	{ "LOOT_ROLL_WON_NO_SPAM_NEED", "won", "%1$s won: %3$s |cff818181(Need - %2$d)|r", { "who", "roll", "item" }, "n" },
	{ "LOOT_ROLL_WON_NO_SPAM_GREED", "won", "%1$s won: %3$s |cff818181(Greed - %2$d)|r", { "who", "roll", "item" }, "g" },
	{ "LOOT_ROLL_WON_NO_SPAM_DE", "won", "%1$s won: %3$s |cff818181(Disenchant - %2$d)|r", { "who", "roll", "item" }, "d" },
	{ "LOOT_ROLL_YOU_WON", "won", "You won: %s", { "item" }, nil, true },
	{ "LOOT_ROLL_WON", "won", "%s won: %s", { "who", "item" } },
	{ "LOOT_ROLL_ALL_PASSED", "passed", "Everyone passed on: %s", { "item" } },
	{ "LOOT_ROLL_ROLLED_NEED", "rolled", "Need Roll - %d for %s by %s", { "roll", "item", "who" }, "n" },
	{ "LOOT_ROLL_ROLLED_GREED", "rolled", "Greed Roll - %d for %s by %s", { "roll", "item", "who" }, "g" },
	{ "LOOT_ROLL_ROLLED_DE", "rolled", "Disenchant Roll - %d for %s by %s", { "roll", "item", "who" }, "d" },
	{ "LOOT_ROLL_NEED_SELF", "chose", "You have selected Need for: %s", { "item" }, "n", true },
	{ "LOOT_ROLL_GREED_SELF", "chose", "You have selected Greed for: %s", { "item" }, "g", true },
	{ "LOOT_ROLL_DISENCHANT_SELF", "chose", "You have selected Disenchant for: %s", { "item" }, "d", true },
	{ "LOOT_ROLL_NEED", "chose", "%s has selected Need for: %s", { "who", "item" }, "n" },
	{ "LOOT_ROLL_GREED", "chose", "%s has selected Greed for: %s", { "who", "item" }, "g" },
	{ "LOOT_ROLL_DISENCHANT", "chose", "%s has selected Disenchant for: %s", { "who", "item" }, "d" },
	{ "LOOT_ROLL_PASSED_SELF_AUTO", "chose", "You automatically passed on: %s because you cannot loot that item.", { "item" }, "p", true },
	{ "LOOT_ROLL_PASSED_SELF", "chose", "You passed on: %s", { "item" }, "p", true },
	{ "LOOT_ROLL_PASSED_AUTO", "chose", "%s automatically passed on: %s because he cannot loot that item.", { "who", "item" }, "p" },
	{ "LOOT_ROLL_PASSED_AUTO_FEMALE", "chose", "%s automatically passed on: %s because she cannot loot that item.", { "who", "item" }, "p" },
	{ "LOOT_ROLL_PASSED", "chose", "%s passed on: %s", { "who", "item" }, "p" },
}

local function Escape(text)
	return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- A wording as a Lua pattern, and for each capture the number of the argument it is (a wording may reorder them :
-- "%2$s").
function Drops.Compile(format)
	local parts, order, count, position = { "^" }, {}, 0, 1
	while position <= #format do
		local first, last, number, kind = format:find("%%(%d?)%$?([sd])", position)
		if not first then
			parts[#parts + 1] = Escape(format:sub(position))
			break
		end
		parts[#parts + 1] = Escape(format:sub(position, first - 1))
		count = count + 1
		order[#order + 1] = number ~= "" and tonumber(number) or count
		parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
		position = last + 1
	end
	parts[#parts + 1] = "$"
	return table.concat(parts), order
end

local compiled
local function Compiled()
	if compiled then return compiled end
	compiled = {}
	for _, line in ipairs(LINES) do
		local wording = Compat.GameText(line[1]) or line[3]
		local pattern, order = Drops.Compile(wording)
		compiled[#compiled + 1] = { pattern = pattern, order = order, kind = line[2], args = line[4], choice = line[5], self = line[6] }
	end
	return compiled
end

-- A line read : { kind, who, item, roll, count, choice, self }, or nil when it is none of the game's loot lines.
function Drops.Read(text)
	if type(text) ~= "string" or Compat.IsSecret(text) then return nil end
	for _, line in ipairs(Compiled()) do
		local captures = { text:match(line.pattern) }
		if captures[1] ~= nil then
			local out = { kind = line.kind, choice = line.choice, self = line.self }
			for index, value in ipairs(captures) do
				local meaning = line.args[line.order[index]]
				if meaning then out[meaning] = value end
			end
			out.roll, out.count = tonumber(out.roll), tonumber(out.count)
			return out
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Items, names, places

local QUALITY = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

-- An item from a link : { link, id, quality }, or nil.
local function Item(text)
	if type(text) ~= "string" then return nil end
	local id = U.ItemLink(text)
	if not id or id <= 0 or id > 9999999 then return nil end
	local link = text:match("|c[^|]*|Hitem:.-|h.-|h|r") or text:match("|Hitem:.-|h.-|h") or text
	local quality = tonumber(text:match("|cnIQ(%d):"))
	if not quality then
		local colour = text:match("|c%x%x(%x%x%x%x%x%x)")
		quality = colour and QUALITY[colour:lower()]
	end
	if not quality then
		local get = C_Item and C_Item.GetItemInfo or GetItemInfo
		quality = tonumber(Compat.Plain(select(3, Compat.Try(get, id))))
	end
	return { link = link:sub(1, 255), id = id, quality = quality or 0 }
end
Drops.Item = Item

-- A name in a line, as the roster has it ; the player's own for "You" (and for a line about the player).
local function Who(text, self)
	if self then return ns.Me() end
	if type(text) ~= "string" or Compat.IsSecret(text) then return nil end
	text = text:match("|Hplayer:.-|h%[?(.-)%]?|h") or text
	if text == (Compat.GameText("YOU") or "You") then return ns.Me() end
	local name = U.Name(text)
	return name and ns.Roster.Canon(name) or nil
end

-- Where the player is : { place, raid } in a dungeon or a raid, else nil.
local function Where()
	local name, kind = Compat.Try(GetInstanceInfo)
	name, kind = Compat.Plain(name), Compat.Plain(kind)
	if type(name) ~= "string" or name == "" or (kind ~= "party" and kind ~= "raid") then return nil end
	return { place = U.Clean(name, 40), raid = kind == "raid" }
end
Drops.Where = Where

local boss -- { name, at, place } : the last boss that died here

local function Boss(where)
	if boss and ns.Now() - boss.at <= BOSS_FOR and where and boss.place == where.place then return boss.name end
	return nil
end

-- The loot method is the loot master's ?
local function Master()
	if not (C_PartyInfo and C_PartyInfo.GetLootMethod) then return false end
	local method = Compat.Plain(Compat.Try(C_PartyInfo.GetLootMethod))
	return method == 2
end

------------------------------------------------------------------------------------------------------------
-- The character's own

local function Mine()
	local book = Store.CharPart("loot")
	if type(book.list) ~= "table" then book.list = {} end
	return book.list
end

local function Changed()
	ns.Fire("FINDS_CHANGED")
end

local function KeepMine(entry)
	local list = Mine()
	list[#list + 1] = entry
	while #list > Drops.MINE_MOST do table.remove(list, 1) end
	Changed()
end

-- What the character got and rolled for, newest first, since `since`.
function Drops.Mine(since)
	local list, out = Mine(), {}
	for index = #list, 1, -1 do
		local entry = list[index]
		if since and entry.a < since then break end
		out[#out + 1] = entry
	end
	return out
end

-- "Need 97" ; "Greed" ; "passed" ...
local CHOICE = { n = "Need", g = "Greed", d = "Disenchant", p = "Passed" }
Drops.CHOICE = CHOICE

function Drops.ChoiceText(choice, roll)
	local word = CHOICE[choice] or "?"
	return roll and (word .. " " .. roll) or word
end

-- Everyone's rolls on one of the character's own, by first name : "Brann Need 97, you Need 34, Mira passed".
function Drops.RollsText(entry)
	local parts = {}
	for _, roll in ipairs(entry.k or {}) do
		local who, choice, number = tostring(roll):match("^(.-):(%a):(%d*)$")
		if who then
			local name = who == ns.Me() and "you" or (U.FirstName(who) or who)
			parts[#parts + 1] = name .. " " .. (choice == "p" and "passed" or Drops.ChoiceText(choice, tonumber(number)))
		end
	end
	return table.concat(parts, ", ")
end

-- How the character got it, or how the roll went : "won on Need 97" ; "looted" ; "Need 34, won by Brann Oakheart (Need 97)"
function Drops.MineText(entry)
	if entry.to then -- traded on (Features\Trades.lua)
		local had = U.Copy(entry)
		had.to = nil
		return (entry.h == "m" and "master loot" or Drops.MineText(had)) .. "; traded to " .. entry.to
	end
	if entry.h == "l" then return "looted" end
	if entry.h == "m" then return "from the loot master" end
	if entry.h == "t" then return "traded by " .. tostring(entry.f) end
	if entry.h then return "won on " .. Drops.ChoiceText(entry.h, entry.r) end
	local mine = entry.s == "p" and "passed" or ("rolled " .. Drops.ChoiceText(entry.s, entry.r))
	if entry.e then return mine .. "; everyone passed" end
	if entry.w then return mine .. "; won by " .. entry.w .. (entry.ws and (" (" .. Drops.ChoiceText(entry.ws, entry.wr) .. ")") or "") end
	return mine
end

-- Did the character roll for it ? (Looted, from the loot master and traded are none.)
function Drops.Rolled(entry)
	return entry.s ~= nil or (entry.h ~= nil and entry.h ~= "l" and entry.h ~= "m" and entry.h ~= "t")
end

-- The last `days` days, without what was traded on : { items, epics, rolls, won, best }
function Drops.MyCounts(days)
	local counts = { items = 0, epics = 0, rolls = 0, won = 0, best = nil }
	for _, entry in ipairs(Drops.Mine(ns.Now() - days * 86400)) do
		if entry.h and not entry.to then
			counts.items = counts.items + 1
			if (entry.q or 0) >= 4 then counts.epics = counts.epics + 1 end
		end
		if Drops.Rolled(entry) and entry.s ~= "p" then
			counts.rolls = counts.rolls + 1
			if entry.h then counts.won = counts.won + 1 end
			if entry.r and (not counts.best or entry.r > counts.best) then counts.best = entry.r end
		end
	end
	return counts
end

------------------------------------------------------------------------------------------------------------
-- The guild's : a sheet as text : b=<base>;z=<place>,<place>;y=<boss>,<boss>;a=<find>,<find>
-- a find : key:item:to:at:how:roll:place:boss:flags:version (item, at - base, roll, place, boss and version base 36 ;
-- roll empty : none ; place, boss 0 : not known ; how n Need, g Greed, d Disenchant, l looted, m from the loot master ;
-- flags r in a raid, x taken out)

local function ValidKey(key)
	return type(key) == "string" and #key >= 6 and #key <= 20 and key:find("^%w+$") ~= nil
end

local function SortFinds(list)
	table.sort(list, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.key < b.key
	end)
end

local function Indexed(list, at, value)
	if not value or value == "" then return 0 end
	local index = at[value]
	if not index then
		list[#list + 1] = value
		index = #list
		at[value] = index
	end
	return index
end

local function Encode(fields)
	local finds = fields and fields.finds
	if type(finds) ~= "table" then return nil end
	local base
	for _, find in ipairs(finds) do base = math.min(base or find.at, find.at) end
	base = base or 0
	local places, placeAt, bosses, bossAt, out = {}, {}, {}, {}, {}
	for index, find in ipairs(finds) do
		local place, killed = Indexed(places, placeAt, find.place), Indexed(bosses, bossAt, find.boss)
		out[index] = P.Esc(find.key) .. ":" .. U.Base36(find.item) .. ":" .. P.Esc(find.to) .. ":" .. U.Base36(find.at - base) .. ":" .. find.how
			.. ":" .. (find.roll and U.Base36(find.roll) or "") .. ":" .. U.Base36(place) .. ":" .. U.Base36(killed)
			.. ":" .. (find.raid and "r" or "") .. (find.gone and "x" or "") .. ":" .. U.Base36(find.v or 1)
	end
	return Sheets.Pack({ { "b", U.Base36(base) }, { "z", places }, { "y", bosses }, { "a", table.concat(out, ","), true } })
end

local function Decode(text)
	local raw = Sheets.Unpack(text)
	local base = U.FromBase36(raw.b or "")
	if not base then return nil end
	local places, bosses = Sheets.List(raw.z, 40, 40), Sheets.List(raw.y, 40, 60)
	local finds, seen = {}, {}
	if raw.a and raw.a ~= "" then
		for _, item in ipairs(U.Split(raw.a, ",")) do
			local key, id, to, at, how, roll, place, killed, flags, version =
				item:match("^([^:]+):([0-9a-z]+):([^:]+):([0-9a-z]+):([ngdlm]):([0-9a-z]*):([0-9a-z]+):([0-9a-z]+):([rx]*):([0-9a-z]+)$")
			if not key then return nil end
			key, id, at, version = P.Unesc(key), U.FromBase36(id), U.FromBase36(at), U.FromBase36(version)
			place, killed = U.FromBase36(place), U.FromBase36(killed)
			roll = roll ~= "" and U.FromBase36(roll) or nil
			if not ValidKey(key) or not id or id <= 0 or not at or not version or version < 1 or not place or not killed then return nil end
			if (place > 0 and not places[place]) or (killed > 0 and not bosses[killed]) or (roll and roll > 1000) then return nil end
			if seen[key] or #finds >= MOST then return nil end
			seen[key] = true
			to = U.Clean(P.Unesc(to), 48)
			if to == "" then return nil end
			finds[#finds + 1] = { key = key, item = id, to = to, at = base + at, how = how, roll = roll, v = version,
				place = place > 0 and places[place] or nil, boss = killed > 0 and bosses[killed] or nil,
				raid = flags:find("r", 1, true) ~= nil, gone = flags:find("x", 1, true) ~= nil }
		end
	end
	SortFinds(finds)
	return { finds = finds }
end

-- Of two copies of a find : the higher version ; at the same version the one taken out.
local function Newer(a, b)
	if a.v ~= b.v then return a.v > b.v end
	return a.gone and not b.gone
end

local function Merge(fields, other)
	local at, grew = {}, false
	for index, find in ipairs(fields.finds) do at[find.key] = index end
	for _, find in ipairs(other.finds or {}) do
		local index = at[find.key]
		if not index then
			if #fields.finds < MOST then
				fields.finds[#fields.finds + 1] = find
				at[find.key] = #fields.finds
				grew = true
			end
		elseif Newer(find, fields.finds[index]) then
			fields.finds[index] = find
			grew = true
		end
	end
	if grew then SortFinds(fields.finds) end
	return fields, grew
end

local function SheetTime(id)
	local year, month, day, hour = tostring(id):match("^D(%d%d%d%d)(%d%d)(%d%d)(%d%d)%l?$")
	if not year then return nil end
	return tonumber(year), tonumber(month), tonumber(day), tonumber(hour)
end

local book = Sheets.New({
	name = "drops", kind = "GD", scope = "L", word = true,
	-- anyone in the guild may add to the guild's finds (the channel is the guild's own)
	editor = function(name, sheet, fields, id) return type(name) == "string" and SheetTime(id) ~= nil end,
	encode = Encode,
	decode = Decode,
	merge = Merge,
	keep = 7 * 86400,
	lapsed = function(sheet, now)
		local newest = 0
		for _, find in ipairs(sheet.fields and sheet.fields.finds or {}) do newest = math.max(newest, find.at) end
		return newest > 0 and now - newest > KEEP
	end,
})
Drops.book = book

local drafts              -- sheet id -> { finds = {...} } : written down here, not sent yet
local index, list, where  -- key -> find, every find newest first, key -> its sheet ; built when first asked for
local flushAt, flushFirst

local function Drafts()
	drafts = drafts or Store.GuildPart("drops_unsent") or {}
	return drafts
end

local function Build()
	index, list, where = {}, {}, {}
	local function Take(find, id)
		local had = index[find.key]
		if not had or Newer(find, had) then
			index[find.key] = find
			where[find.key] = id
		end
	end
	for _, sheet in ipairs(book:List()) do
		for _, find in ipairs(sheet.fields.finds) do Take(find, sheet.id) end
	end
	for id, draft in pairs(Drafts()) do
		for _, find in ipairs(draft.finds or {}) do Take(find, id) end
	end
	for _, find in pairs(index) do list[#list + 1] = find end
	table.sort(list, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
end

local function GuildChanged()
	index, list, where = nil, nil, nil
	ns.Fire("FINDS_CHANGED")
end

-- Every find kept, newest first ; the same item to the same member within a quarter of an hour once (two who saw it
-- may both have written it down). With `since`, only those since then ; with `gone`, those taken out as well.
function Drops.List(since, gone)
	if not list then Build() end
	local out, last = {}, {}
	for _, find in ipairs(list) do
		if since and find.at < since then break end
		local same = find.to .. "\031" .. find.item
		if (gone or not find.gone) and not (last[same] and last[same] - find.at <= SAME) then
			out[#out + 1] = find
			last[same] = find.at
		end
	end
	return out
end

function Drops.Get(key)
	if not index then Build() end
	return index[key]
end

-- Is that member's getting that item, about then, already written down ?
local function Held(to, item, at)
	if not list then Build() end
	for _, find in ipairs(list) do
		if find.to == to and find.item == item and math.abs(find.at - at) <= SAME then return true end
	end
	return false
end

local function Size(fields)
	local text = Encode(fields)
	return text and #text or math.huge
end

local function SheetFor(find)
	if not index then Build() end
	local held = where[find.key]
	if held then return held end
	local hour = "D" .. (Compat.DateText("!%Y%m%d%H", find.at) or "")
	if not SheetTime(hour) then return nil end
	for step = 0, #SUFFIX do
		local id = hour .. (step == 0 and "" or SUFFIX:sub(step, step))
		local fields = { finds = {} }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		if Drafts()[id] then Merge(fields, Drafts()[id]) end
		local probe = { finds = { find } }
		Merge(probe, fields)
		if #probe.finds <= MOST and Size(probe) <= FULL then return id end
	end
	return nil
end

local Flush

local function FlushSoon()
	local now = ns.Uptime()
	flushFirst = flushFirst or now
	local at = math.min(now + QUIET, flushFirst + LONGEST)
	if flushAt and flushAt <= at then return end
	flushAt = at
	ns.After(at - now, function()
		if flushAt and ns.Uptime() >= flushAt - 0.01 then Flush() end
	end)
end

function Flush()
	flushAt, flushFirst = nil, nil
	if not ns.Guild() then return end
	local left = false
	for id, draft in pairs(Drafts()) do
		local fields = { finds = {} }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		Merge(fields, draft)
		if book:Write(id, fields) then
			Drafts()[id] = nil
		else
			left = true
		end
	end
	GuildChanged()
	if left then
		flushFirst = ns.Uptime() - LONGEST + 60
		FlushSoon()
	end
end

local function Put(find)
	local had = Drops.Get(find.key)
	if had and not Newer(find, had) then return false end
	local id = SheetFor(find)
	if not id then return false end
	local draft = Drafts()[id]
	if not draft then
		draft = { finds = {} }
		Drafts()[id] = draft
	end
	Merge(draft, { finds = { find } })
	GuildChanged()
	FlushSoon()
	return true
end

-- A key the same on every computer that writes the same find down : the item, the member, the five minutes.
local function Key(to, item, at)
	local sum = 0
	for position = 1, #to do sum = (sum * 31 + to:byte(position)) % 1679616 end
	return U.Base36(item) .. "t" .. U.Base36(math.floor(at / 300)) .. "w" .. U.Base36(sum)
end
Drops.Key = Key

-- A guildmate got an item here : written down for the guild (rare and better ; theirs, or one of theirs who has no
-- Dawnwatch).
local function Share(to, item, how, roll, place)
	if (item.quality or 0) < Drops.SHARE_QUALITY or not Store.Setting("shareLoot") then return end
	if not ns.Guild() or not to or not ns.Roster.Get(to) then return end
	local now = ns.Now()
	local find = { key = Key(to, item.id, now), item = item.id, to = to, at = now, how = how, roll = roll,
		place = place.place, boss = Boss(place), raid = place.raid, v = 1 }
	if to == ns.Me() then return Put(find) end
	if ns.Roster.HasDawnwatch(to) then return end -- theirs writes it down
	Drops.waits = (Drops.waits or 0) + 1
	ns.After(ns.Random(WAIT_MIN, WAIT_MAX), function()
		if not Held(to, item.id, now) and Put(find) then Flush() end
	end)
end

-- An officer takes a find out (it was a mistake) ; it is marked gone for everyone.
function Drops.Remove(key)
	if not ns.Officers.Am() then return false, "Only an officer can take something out of the loot history." end
	local had = Drops.Get(key)
	if not had or had.gone then return false, "It is not in the loot history." end
	local copy = U.Copy(had)
	copy.gone, copy.v = true, had.v + 1
	Put(copy)
	return true
end

------------------------------------------------------------------------------------------------------------
-- What the lines tell

local open = {}    -- rolls heard of and not ended, oldest first : { link, item, at, where, choices = { [who] = { s, r } }, order }
local ended = {}   -- item .. "\031" .. winner (or "") -> when : a roll ended, so that the game's history and the lines
                   -- telling the same end make one (by the item's number : the two may write its link differently)
local seen = {}    -- who .. "\031" .. item -> { at, place, boss, raid } : who was seen getting what, for its trade
local won = {}     -- who .. "\031" .. item -> when they won it : "receives loot" after it is the same item

local function Open(item, here)
	local now = ns.Now()
	for position = #open, 1, -1 do
		if now - open[position].at > OPEN_FOR then table.remove(open, position) end
	end
	for _, drop in ipairs(open) do
		if drop.link == item.link then return drop end
	end
	local drop = { link = item.link, item = item, at = now, where = here, boss = Boss(here), choices = {}, order = {} }
	open[#open + 1] = drop
	return drop
end

local function Choose(drop, who, choice, roll)
	if not who or not choice then return end
	local had = drop.choices[who]
	if not had then
		had = {}
		drop.choices[who] = had
		drop.order[#drop.order + 1] = who
	end
	had.s = choice
	if roll then
		had.r = roll
		Drops.heard.rolls = Drops.heard.rolls + 1
	end
end

local RANK = { n = 1, d = 2, g = 3, p = 4 }

local function RollList(drop)
	local rolls = {}
	for _, who in ipairs(drop.order) do rolls[#rolls + 1] = { who = who, s = drop.choices[who].s, r = drop.choices[who].r } end
	table.sort(rolls, function(a, b)
		if RANK[a.s] ~= RANK[b.s] then return (RANK[a.s] or 9) < (RANK[b.s] or 9) end
		if (a.r or -1) ~= (b.r or -1) then return (a.r or -1) > (b.r or -1) end
		return a.who < b.who
	end)
	local out = {}
	for position = 1, math.min(#rolls, ROLLS_KEPT) do
		local roll = rolls[position]
		out[position] = roll.who .. ":" .. roll.s .. ":" .. (roll.r or "")
	end
	return out
end

-- A roll ended : who won it (nil : everyone passed).
local function End(item, winner, here)
	local now = ns.Now()
	local mark = item.id .. "\031" .. (winner or "")
	if ended[mark] and now - ended[mark] < WON_THEN_GOT then return end
	ended[mark] = now
	Drops.heard.ended = Drops.heard.ended + 1
	local drop
	for pass = 1, 2 do
		for position, open1 in ipairs(open) do
			if (pass == 1 and open1.link == item.link) or (pass == 2 and open1.item.id == item.id) then
				drop = table.remove(open, position)
				break
			end
		end
		if drop then break end
	end
	drop = drop or { link = item.link, item = item, at = now, where = here, boss = Boss(here), choices = {}, order = {} }
	local me = ns.Me()
	local mine, theirs = drop.choices[me], winner and drop.choices[winner]
	local place = drop.where or here
	if winner then
		won[winner .. "\031" .. item.id] = now
		seen[winner .. "\031" .. item.id] = { at = now, place = place.place, boss = drop.boss or Boss(place), raid = place.raid }
	end
	if winner == me then
		KeepMine({ a = now, l = item.link, i = item.id, q = item.quality, p = place.place, t = place.raid or nil, b = drop.boss or Boss(place),
			h = mine and mine.s ~= "p" and mine.s or "n", r = mine and mine.r, k = RollList(drop) })
	elseif mine then
		KeepMine({ a = now, l = item.link, i = item.id, q = item.quality, p = place.place, t = place.raid or nil, b = drop.boss or Boss(place),
			s = mine.s, r = mine.r, w = winner, ws = theirs and theirs.s, wr = theirs and theirs.r, e = winner == nil or nil, k = RollList(drop) })
	end
	if winner then Share(winner, item, theirs and theirs.s ~= "p" and theirs.s or "n", theirs and theirs.r, place) end
end

local function Got(item, who, count, here)
	local now = ns.Now()
	local mark = who .. "\031" .. item.id
	if won[mark] and now - won[mark] < WON_THEN_GOT then
		won[mark] = nil
		return
	end
	seen[mark] = { at = now, place = here.place, boss = Boss(here), raid = here.raid }
	local how = Master() and "m" or "l"
	if who == ns.Me() and (item.quality or 0) >= Drops.KEEP_QUALITY then
		KeepMine({ a = now, l = item.link, i = item.id, q = item.quality, n = count and count > 1 and count or nil, p = here.place,
			t = here.raid or nil, b = Boss(here), h = how })
	end
	Share(who, item, how, nil, here)
end

-- One of the game's loot lines heard.
function Drops.Hear(text)
	Drops.heard.lines = Drops.heard.lines + 1
	local line = Drops.Read(text)
	if not line then return end
	local here = Where()
	if not here then return end
	local item = Item(line.item)
	if not item then return end
	Drops.heard.read = Drops.heard.read + 1
	local who = line.kind ~= "passed" and Who(line.who, line.self) or nil
	if line.kind ~= "passed" and not who then return end
	if line.kind == "got" then
		Got(item, who, line.count, here)
	elseif line.kind == "chose" or line.kind == "rolled" then
		Choose(Open(item, here), who, line.choice, line.roll)
	elseif line.kind == "won" then
		if line.choice then Choose(Open(item, here), who, line.choice, line.roll) end
		End(item, who, here)
	elseif line.kind == "passed" then
		End(item, nil, here)
	end
end

-- The game's loot history says a drop changed : its winner and everyone's rolls, where this client keeps one.
local STATE = { [0] = "n", [1] = "n", [2] = "g", [3] = "g", [5] = "p" }

function Drops.HistoryDrop(encounter, key)
	if Compat.IsSecret(encounter) or Compat.IsSecret(key) then return end
	if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
	local here = Where()
	if not here then return end
	local info = Compat.Try(C_LootHistory.GetSortedInfoForDrop, encounter, key)
	if type(info) ~= "table" or Compat.IsSecret(info) then return end
	local item = Item(Compat.Plain(info.itemHyperlink))
	if not item then return end
	local winner = type(info.winner) == "table" and Who(Compat.Plain(info.winner.playerName)) or nil
	if not winner and Compat.Plain(info.allPassed) ~= true then return end
	Drops.heard.history = Drops.heard.history + 1
	local drop = Open(item, here)
	if C_LootHistory.GetInfoForEncounter then
		local encounterInfo = Compat.Try(C_LootHistory.GetInfoForEncounter, encounter)
		local name = type(encounterInfo) == "table" and Compat.Plain(encounterInfo.encounterName)
		if type(name) == "string" and name ~= "" then drop.boss = U.Clean(name, 60) end
	end
	for _, roll in ipairs(type(info.rollInfos) == "table" and info.rollInfos or {}) do
		local who = type(roll) == "table" and Who(Compat.Plain(roll.playerName)) or nil
		local choice = who and STATE[Compat.Plain(roll.state)]
		if choice then Choose(drop, who, choice, tonumber(Compat.Plain(roll.roll))) end
	end
	if winner and not drop.choices[winner] then
		Choose(drop, winner, STATE[Compat.Plain(info.winner.state)] or "n", tonumber(Compat.Plain(info.winner.roll)))
	end
	End(item, winner, here)
end

------------------------------------------------------------------------------------------------------------
-- Loot traded on (Features\Trades.lua hears the trades)

-- The character traded an item away : the newest of its own of that item, got within `within` seconds and not traded
-- yet, says to whom from now on. Returns it, or nil when the item was no loot of theirs.
function Drops.TradedAway(item, to, within)
	for _, entry in ipairs(Drops.Mine(ns.Now() - within)) do
		if entry.i == item and entry.h and not entry.to then
			entry.to = to
			Changed()
			return entry
		end
	end
	return nil
end

-- Where someone got that item : { at, place, boss, raid }, seen here or among the guild's finds ; nil when not known.
function Drops.LootOf(who, item, within)
	local since = ns.Now() - within
	local had = seen[who .. "\031" .. item]
	if had and had.at >= since then return had end
	for _, one in ipairs(Drops.Guild(since)) do
		if one.item == item and (one.to == who or one.first == who) then return one end
	end
	return nil
end

-- The character got an item by trade.
function Drops.TradedHere(item, from, source)
	if (item.quality or 0) < Drops.KEEP_QUALITY then return end
	KeepMine({ a = ns.Now(), l = item.link, i = item.id, q = item.quality, p = source.place, t = source.raid or nil, b = source.boss, h = "t", f = from })
end

-- Each trade put to the find it moved : the newest of that item its giver held then. The entry's `to` is who has it now,
-- `first` who got it, `trades` the trades, oldest first. A giver whose copies of the item were one find (two within a
-- quarter of an hour) and who has traded that one already : another entry like it. A trade whose find is not known (not
-- arrived yet) stands by itself.
local function JoinTrades(out, since)
	if not ns.Trades then return end -- a new file the running game has not loaded yet
	local byItem = {}
	for _, one in ipairs(out) do
		byItem[one.item] = byItem[one.item] or {}
		table.insert(byItem[one.item], one)
	end
	for _, trade in ipairs(ns.Trades.List(since)) do
		local held, twin
		for _, one in ipairs(byItem[trade.item] or {}) do
			local age = trade.at - one.at
			if age >= -120 and age <= ns.Trades.WITHIN then -- (two computers' clocks)
				if one.to == trade.from and (not held or one.at > held.at) then held = one end
				if one.first == trade.from and (not twin or one.at > twin.at) then twin = one end
			end
		end
		if not held then
			held = { key = "T" .. trade.key, item = trade.item, to = trade.from, at = twin and twin.at or trade.at, how = twin and twin.how,
				roll = twin and twin.roll, place = twin and twin.place, boss = twin and twin.boss, raid = twin and twin.raid }
			out[#out + 1] = held
			byItem[trade.item] = byItem[trade.item] or {}
			table.insert(byItem[trade.item], held)
		end
		held.first = held.first or held.to
		held.trades = held.trades or {}
		table.insert(held.trades, trade)
		held.to = trade.to
	end
end

------------------------------------------------------------------------------------------------------------
-- The guild's, with Gargul's awards and the trades

-- How a find came : "Need 97" ; "looted" ; "from the loot master" ; for one of Gargul's : "Gargul, off spec" ; and who
-- traded it on : "traded by Song, then Brann, looted"
local How
function Drops.HowText(find)
	local how = How(find)
	if not find.trades then return how end
	local by = {}
	for index, trade in ipairs(find.trades) do by[index] = U.FirstName(trade.from) or trade.from end
	return "traded by " .. table.concat(by, ", then ") .. (how ~= "" and (", " .. how) or "") -- first : a narrow list cuts the end
end

function How(find)
	if not find.award and not find.how then return "" end
	if find.award then
		local how = ns.LootLog.How(find.award)
		return "Gargul" .. (how ~= "" and (", " .. how) or "")
	end
	if find.how == "l" then return "looted" end
	if find.how == "m" then return "from the loot master" end
	return Drops.ChoiceText(find.how, find.roll)
end

-- Every find and every one of Gargul's awards since `since`, newest first ; an award and a find of the same item to
-- the same member within half an hour are one (the award, with the find's place and boss).
-- { key, item, to, at, how, roll, place, boss, raid, award (Gargul's), find (Dawnwatch's), first, trades (JoinTrades) }
function Drops.Guild(since)
	-- the finds by member and item, so that each award looks at its own few and not at ninety days of them
	local out, byWho = {}, {}
	for _, find in ipairs(Drops.List(since)) do
		local one = { key = find.key, item = find.item, to = find.to, at = find.at, how = find.how, roll = find.roll,
			place = find.place, boss = find.boss, raid = find.raid, find = find }
		out[#out + 1] = one
	end
	JoinTrades(out, since)
	-- under everyone who held it : whoever Gargul gave it to may have traded it on
	for _, one in ipairs(out) do
		local function Under(who)
			local mark = tostring(who) .. "\031" .. tostring(one.item)
			byWho[mark] = byWho[mark] or {}
			table.insert(byWho[mark], one)
		end
		Under(one.first or one.to)
		for _, trade in ipairs(one.trades or {}) do Under(trade.to) end
	end
	for _, award in ipairs(ns.LootLog.List(since)) do
		local same
		if not award.de then
			for _, one in ipairs(byWho[tostring(award.to) .. "\031" .. tostring(award.item)] or {}) do
				-- (a loot master may award it long after taking it, and trade it after that)
				local last = one.trades and one.trades[#one.trades].at or one.at
				if not one.award and award.at >= one.at - 1800 and award.at <= last + 1800 then same = one break end
			end
		end
		if same then
			same.award, same.place = award, same.place or award.raid
		else
			out[#out + 1] = { key = "G" .. award.key, item = award.item, to = award.to, at = award.at, place = award.raid, raid = true, award = award }
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

-- Runs : the finds of one place, each within two hours of the one before (oldest first while gathering).
-- { { key, place, raid, at (the first), last, items = { newest first }, members (how many got something) }, ... } newest first
function Drops.Runs(entries, placeOf)
	local runs, open1 = {}, {}
	for position = #entries, 1, -1 do
		local entry = entries[position]
		local place, at = placeOf(entry) or "?", entry.at or entry.a
		local run = open1[place]
		if not run or at - run.last > 2 * 3600 then
			run = { key = place .. "\031" .. at, place = place, raid = false, at = at, last = at, items = {}, names = {}, members = 0 }
			open1[place] = run
			runs[#runs + 1] = run
		end
		table.insert(run.items, 1, entry)
		run.last = at
		run.raid = run.raid or entry.raid == true or entry.t == true
		local who = entry.to
		if who and who ~= "" and not run.names[who] then
			run.names[who] = true
			run.members = run.members + 1
		end
	end
	table.sort(runs, function(a, b) return a.at > b.at end)
	return runs
end

-- For /dw diag.
function Drops.Describe()
	local heard, waiting = Drops.heard, 0
	for _, draft in pairs(Drafts()) do waiting = waiting + #(draft.finds or {}) end
	return string.format("%d loot lines heard, %d read in a dungeon or raid, %d rolls, %d ended, %d from the game's loot history, %d bosses; "
		.. "%d of mine kept; %d guild finds in %d sheets, %d waiting to be sent%s%s", heard.lines, heard.read, heard.rolls, heard.ended, heard.history,
		heard.bosses, #Mine(), #Drops.List(), #book:List(), waiting, Store.Setting("shareLoot") and "" or "; sharing switched off (Settings, Sharing)",
		Drops.waits and (", " .. Drops.waits .. " waited on for a guildmate without Dawnwatch") or "")
end

------------------------------------------------------------------------------------------------------------

local function Tidy()
	local list1, cut = Mine(), ns.Now() - Drops.MINE_DAYS * 86400
	local keep = {}
	for _, entry in ipairs(list1) do
		if type(entry) == "table" and type(entry.a) == "number" and entry.a >= cut and type(entry.i) == "number" then keep[#keep + 1] = entry end
	end
	while #keep > Drops.MINE_MOST do table.remove(keep, 1) end
	Store.CharPart("loot").list = keep
end

function Drops.Init()
	ns.Listen(book.signal, GuildChanged)
	ns.Listen("GUILD_CHANGED", function()
		drafts = nil
		GuildChanged()
	end)
end

function Drops.Login()
	Tidy()
end

function Drops.Ready()
	ns.OnEvent("CHAT_MSG_LOOT", function(text) ns.Safely(Drops.Hear, text) end)
	ns.OnEvent("LOOT_HISTORY_UPDATE_DROP", function(encounter, key) ns.Safely(Drops.HistoryDrop, encounter, key) end)
	ns.OnEvent("ENCOUNTER_END", function(id, name, difficulty, size, success)
		if Compat.IsSecret(name) or Compat.IsSecret(success) or success ~= 1 or type(name) ~= "string" then return end
		local here = Where()
		if not here then return end
		boss = { name = U.Clean(name, 60), at = ns.Now(), place = here.place }
		Drops.heard.bosses = Drops.heard.bosses + 1
	end)
	if next(Drafts()) then FlushSoon() end
end
