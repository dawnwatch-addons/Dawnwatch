-- Dawnwatch: the loot history (0.31.0). The user, 2026-12-11 : loot is handed out with Gargul and raids are planned on
-- Discord, so the raid tools went ; "I still want a loot history to know which people recieved what armor when we do
-- raids." Every item Gargul awards in a raid led by a guildmate is written down here and shared with the guild : what,
-- to whom, when, in which raid, and whether it went off spec, to a soft reserve or to the disenchanter.
--
-- Gargul is only listened to, through the events it opens to other addons (_G.Gargul.Events : GL.ITEM_AWARDED,
-- GL.ITEM_AWARD_EDITED, GL.ITEM_UNAWARDED), and its saved award history is only read. Nothing of Gargul's is changed.
--
-- Who writes an award down : the loot master's own Dawnwatch, at once. A loot master who runs Gargul but not Dawnwatch
-- still sends each award to the raiders' Gargul ; then the guildmates in the raid write it down, the first of them
-- after a short random wait (the others see it arrive and leave it). A raid whose loot master is not in the guild is
-- not the guild's : nothing of it is written down.
--
-- The awards live in sheets (Features\Sheets.lua), one for each hour of the realm's clock in which something was
-- awarded ("A2026121120", then "A2026121120b" when one is full). Anyone in the guild may add to one ; sheets merge,
-- so two who write at once both keep what the other added. An award Gargul takes back is marked gone, not dropped,
-- so that an older copy cannot bring it back ; an edit (another winner, off spec) carries a number that only grows.
-- Awards are sent a few seconds after the last of a boss's drops, together. Ninety days are kept.
local ADDON, ns = ...

local U, P, Compat, Store, Sheets = ns.Util, ns.Protocol, ns.Compat, ns.Store, ns.Sheets

local LootLog = ns.Part("LootLog")

LootLog.DAYS = 90
local KEEP = LootLog.DAYS * 86400
local FULL = 4200             -- a sheet's text past this begins the hour's next sheet (24 parts of about 200)
local MOST_AWARDS = 160       -- the most awards one sheet may hold, read or written
local QUIET, LONGEST = 12, 45 -- awards are sent when none came for QUIET seconds, or LONGEST after the first
local WAIT_MIN, WAIT_MAX = 25, 70 -- a raider's wait before writing down what a loot master without Dawnwatch gave
local IMPORT_AFTER = 90       -- Gargul's own history is looked through this long after login, when the guild has answered
local DISENCHANT = "||de||"   -- Gargul's name for the disenchanter (Gargul's Exporter.disenchantedItemIdentifier)
local SUFFIX = "bcdefghijklmnopqrstuvwxyz"

------------------------------------------------------------------------------------------------------------
-- A sheet as text : b=<base>;z=<raid>,<raid>;a=<award>,<award>
-- an award : key:item:to:at:flags:version:raid  (item, at - base, version and raid in base 36 ; raid 0 : not known ;
-- flags : o off spec, r soft reserved, d disenchanted, x gone)

local function ValidKey(key)
	return type(key) == "string" and #key >= 6 and #key <= 20 and key:find("^%w+$") ~= nil
end

local function SortAwards(list)
	table.sort(list, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.key < b.key
	end)
end

local function Encode(fields)
	local awards = fields and fields.awards
	if type(awards) ~= "table" then return nil end
	local base
	for _, award in ipairs(awards) do base = math.min(base or award.at, award.at) end
	base = base or 0
	local raids, raidAt, out = {}, {}, {}
	for index, award in ipairs(awards) do
		local raid = 0
		if award.raid and award.raid ~= "" then
			raid = raidAt[award.raid]
			if not raid then
				raids[#raids + 1] = award.raid
				raid = #raids
				raidAt[award.raid] = raid
			end
		end
		local flags = (award.os and "o" or "") .. (award.sr and "r" or "") .. (award.de and "d" or "") .. (award.gone and "x" or "")
		out[index] = P.Esc(award.key) .. ":" .. U.Base36(award.item) .. ":" .. P.Esc(award.to or "") .. ":" .. U.Base36(award.at - base)
			.. ":" .. flags .. ":" .. U.Base36(award.v or 1) .. ":" .. U.Base36(raid)
	end
	return Sheets.Pack({ { "b", U.Base36(base) }, { "z", raids }, { "a", table.concat(out, ","), true } })
end

local function Decode(text)
	local raw = Sheets.Unpack(text)
	local base = U.FromBase36(raw.b or "")
	if not base then return nil end
	local raids = Sheets.List(raw.z, 40, 40)
	local awards, seen = {}, {}
	if raw.a and raw.a ~= "" then
		for _, item in ipairs(U.Split(raw.a, ",")) do
			local key, id, to, at, flags, version, raid = item:match("^([^:]+):([0-9a-z]+):([^:]*):([0-9a-z]+):([ordx]*):([0-9a-z]+):([0-9a-z]+)$")
			if not key then return nil end
			key, id, at, version, raid = P.Unesc(key), U.FromBase36(id), U.FromBase36(at), U.FromBase36(version), U.FromBase36(raid)
			if not ValidKey(key) or not id or id <= 0 or not at or not version or version < 1 or not raid or (raid > 0 and not raids[raid]) then return nil end
			if seen[key] or #awards >= MOST_AWARDS then return nil end
			seen[key] = true
			local award = { key = key, item = id, to = U.Clean(P.Unesc(to), 48), at = base + at, v = version, raid = raid > 0 and raids[raid] or nil,
				os = flags:find("o", 1, true) ~= nil, sr = flags:find("r", 1, true) ~= nil, de = flags:find("d", 1, true) ~= nil, gone = flags:find("x", 1, true) ~= nil }
			if award.to == "" and not award.de then return nil end
			awards[#awards + 1] = award
		end
	end
	SortAwards(awards)
	return { awards = awards }
end

-- Of two copies of an award : the higher version ; at the same version the one taken back.
local function Newer(a, b)
	if a.v ~= b.v then return a.v > b.v end
	return a.gone and not b.gone
end

-- What `other` holds that `fields` lacks, or holds in a newer version, goes into fields. Returns fields, and whether any did.
local function Merge(fields, other)
	local at, grew = {}, false
	for index, award in ipairs(fields.awards) do at[award.key] = index end
	for _, award in ipairs(other.awards or {}) do
		local index = at[award.key]
		if not index then
			if #fields.awards < MOST_AWARDS then
				fields.awards[#fields.awards + 1] = award
				at[award.key] = #fields.awards
				grew = true
			end
		elseif Newer(award, fields.awards[index]) then
			fields.awards[index] = award
			grew = true
		end
	end
	if grew then SortAwards(fields.awards) end
	return fields, grew
end

local function SheetTime(id)
	local year, month, day, hour = tostring(id):match("^A(%d%d%d%d)(%d%d)(%d%d)(%d%d)%l?$")
	if not year then return nil end
	return tonumber(year), tonumber(month), tonumber(day), tonumber(hour)
end

local book = Sheets.New({
	name = "lootlog", kind = "GA", scope = "H", word = true,
	-- anyone in the guild may add to the guild's loot history (the channel is the guild's own)
	editor = function(name, sheet, fields, id) return type(name) == "string" and SheetTime(id) ~= nil end,
	encode = Encode,
	decode = Decode,
	merge = Merge,
	keep = 7 * 86400,
	lapsed = function(sheet, now)
		local newest = 0
		for _, award in ipairs(sheet.fields and sheet.fields.awards or {}) do newest = math.max(newest, award.at) end
		return newest > 0 and now - newest > KEEP
	end,
})
LootLog.book = book

------------------------------------------------------------------------------------------------------------
-- Reading

local drafts              -- sheet id -> { awards = {...} } : written down here, not sent yet (Store.GuildPart)
local index, list         -- key -> award, and every award newest first, built when first asked for
local flushAt, flushFirst

local function Drafts()
	drafts = drafts or Store.GuildPart("lootlog_unsent") or {}
	return drafts
end

local function Build()
	index, list = {}, {}
	local where = {}
	local function Take(award, id)
		local had = index[award.key]
		if not had or Newer(award, had) then
			index[award.key] = award
			where[award.key] = id
		end
	end
	for _, sheet in ipairs(book:List()) do
		for _, award in ipairs(sheet.fields.awards) do Take(award, sheet.id) end
	end
	for id, draft in pairs(Drafts()) do
		for _, award in ipairs(draft.awards or {}) do Take(award, id) end
	end
	for _, award in pairs(index) do list[#list + 1] = award end
	table.sort(list, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	LootLog.where = where
	return index, list
end

local function Changed()
	index, list = nil, nil
	ns.Fire("LOOT_LOG_CHANGED")
end

-- Every award kept, newest first. With `since`, only those since then ; with `gone`, those taken back as well.
function LootLog.List(since, gone)
	if not list then Build() end
	local out = {}
	for _, award in ipairs(list) do
		if since and award.at < since then break end
		if gone or not award.gone then out[#out + 1] = award end
	end
	return out
end

function LootLog.Get(key)
	if not index then Build() end
	return index[key]
end

-- The awards of one guildmate, newest first.
function LootLog.Of(name)
	local out = {}
	for _, award in ipairs(LootLog.List()) do
		if award.to == name then out[#out + 1] = award end
	end
	return out
end

-- "off spec, soft reserved" ; "disenchanted"
function LootLog.How(award)
	if award.de then return "disenchanted" end
	local parts = {}
	if award.sr then parts[#parts + 1] = "soft reserved" end
	if award.os then parts[#parts + 1] = "off spec" end
	return table.concat(parts, ", ")
end

-- The raids : awards in the same raid on the same evening, by the player's own clock (a raid past midnight stays one).
-- { { key, raid, at (its first award), awards = { newest first }, raiders (how many got something) }, ... } newest first
function LootLog.Raids(since)
	local raids, byKey = {}, {}
	for _, award in ipairs(LootLog.List(since)) do
		-- the evening : six hours back, so that one after midnight counts with the evening before
		local evening = Compat.DateText("%Y%m%d", award.at - 6 * 3600) or "?"
		local key = evening .. "\031" .. (award.raid or "")
		local raid = byKey[key]
		if not raid then
			raid = { key = key, raid = award.raid, at = award.at, awards = {}, names = {}, raiders = 0 }
			byKey[key] = raid
			raids[#raids + 1] = raid
		end
		raid.awards[#raid.awards + 1] = award
		raid.at = math.min(raid.at, award.at)
		if not award.de and not raid.names[award.to] then
			raid.names[award.to] = true
			raid.raiders = raid.raiders + 1
		end
	end
	table.sort(raids, function(a, b) return a.at > b.at end)
	return raids
end

------------------------------------------------------------------------------------------------------------
-- Writing down

local function Size(fields)
	local text = Encode(fields)
	return text and #text or math.huge
end

-- The sheet an award goes into : the one that holds it already, else its hour's first with room for it.
local function SheetFor(award)
	if not index then Build() end
	local held = LootLog.where and LootLog.where[award.key]
	if held then return held end
	local hour = "A" .. (Compat.DateText("!%Y%m%d%H", award.at) or "")
	if not SheetTime(hour) then return nil end
	for step = 0, #SUFFIX do
		local id = hour .. (step == 0 and "" or SUFFIX:sub(step, step))
		local fields = { awards = {} }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		if Drafts()[id] then Merge(fields, Drafts()[id]) end
		local probe = { awards = { award } }
		Merge(probe, fields)
		if #probe.awards <= MOST_AWARDS and Size(probe) <= FULL then return id end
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

-- Send what was written down here : each sheet whole, with what the guild holds of it.
function Flush()
	flushAt, flushFirst = nil, nil
	if not ns.Guild() then return end
	local left = false
	for id, draft in pairs(Drafts()) do
		local fields = { awards = {} }
		local sheet = book:Get(id)
		if sheet then Merge(fields, sheet.fields) end
		Merge(fields, draft)
		if book:Write(id, fields) then
			Drafts()[id] = nil
		else
			left = true
		end
	end
	Changed()
	if left then
		flushFirst = ns.Uptime() - LONGEST + 60 -- try again in a minute
		FlushSoon()
	end
end

-- Write an award down here, to be sent with the others of its boss. Returns whether anything changed.
local function Put(award)
	local had = LootLog.Get(award.key)
	if had and not Newer(award, had) then return false end
	local id = SheetFor(award)
	if not id then return false end
	local draft = Drafts()[id]
	if not draft then
		draft = { awards = {} }
		Drafts()[id] = draft
	end
	Merge(draft, { awards = { award } })
	Changed()
	FlushSoon()
	return true
end

-- Gargul's award as Dawnwatch keeps it, or nil when it cannot be read.
local function FromGargul(entry, here)
	if type(entry) ~= "table" or Compat.IsSecret(entry) then return nil end
	local checksum = Compat.Plain(entry.checksum)
	if type(checksum) ~= "string" then return nil end
	local key = checksum:gsub("[^%w]", ""):sub(1, 12)
	if not ValidKey(key) then return nil end
	local item = tonumber(Compat.Plain(entry.itemID))
	local link = Compat.Plain(entry.itemLink)
	if not item and type(link) == "string" then item = tonumber(link:match("item:(%d+)")) end
	if not item or item <= 0 or item > 999999 then return nil end
	local to = Compat.Plain(entry.awardedTo)
	if type(to) ~= "string" or to == "" then return nil end
	local de = to == DISENCHANT
	if not de then
		to = ns.Roster.Canon(U.Name(to))
		if type(to) ~= "string" or to == "" then return nil end
	end
	local now = ns.Now()
	local at = tonumber(Compat.Plain(entry.timestamp)) or now
	if at > now + 300 or at < now - KEEP then return nil end
	local raid
	if here then
		local name, kind = Compat.Try(GetInstanceInfo)
		name, kind = Compat.Plain(name), Compat.Plain(kind)
		if type(name) == "string" and name ~= "" and (kind == "raid" or kind == "party") then raid = U.Clean(name, 40) end
	end
	return { key = key, item = item, to = de and "" or U.Clean(to, 48), at = math.floor(at), v = 1, raid = raid,
		os = Compat.Plain(entry.OS) == true, sr = Compat.Plain(entry.SR) == true, de = de }
end

-- What Gargul did, written down : "new", "edit" or "gone".
local function Record(award, change)
	local had = LootLog.Get(award.key)
	if change == "new" then
		if had then return false end
		return Put(award)
	end
	if not had then
		if change == "gone" then return false end
		return Put(award)
	end
	local copy = U.Copy(had)
	if change == "gone" then
		if had.gone then return false end
		copy.gone = true
	else
		if had.to == award.to and had.os == award.os and had.sr == award.sr and had.de == award.de and not had.gone then return false end
		copy.to, copy.os, copy.sr, copy.de, copy.gone = award.to, award.os, award.sr, award.de, false
	end
	copy.v = had.v + 1
	return Put(copy)
end

-- Does the log already say what Gargul did ?
local function Says(award, change)
	local had = LootLog.Get(award.key)
	if change == "new" then return had ~= nil end
	if change == "gone" then return had == nil or had.gone end
	return had ~= nil and had.to == award.to and had.os == award.os and had.de == award.de and not had.gone
end

-- Who writes this one down : the loot master's own Dawnwatch now ; a raider's, later, when the loot master has none.
local function Heard(entry, change, imported)
	if not Store.Setting("useGargul") or not ns.Guild() then return end
	local award = FromGargul(entry, not imported)
	if not award then return end
	local by = Compat.Plain(entry.awardedBy)
	by = type(by) == "string" and ns.Roster.Canon(U.Name(by)) or nil
	LootLog.heard = (LootLog.heard or 0) + 1
	if by and by == ns.Me() then return Record(award, change) end
	if not by or not ns.Roster.Get(by) then return end -- not a guild raid
	if ns.Roster.HasDawnwatch(by) then return end -- theirs writes it down (and takes in its own Gargul's history)
	LootLog.waits = (LootLog.waits or 0) + 1
	ns.After(imported and ns.Random(1, 20) or ns.Random(WAIT_MIN, WAIT_MAX), function()
		-- sent at once : the other raiders waiting on the same award see it arrive before their own wait is over
		if not Says(award, change) and Record(award, change) and not imported then Flush() end
	end)
end

-- An officer takes an award out of the record (it was a mistake) ; it is marked gone for everyone.
function LootLog.Remove(key)
	if not ns.Officers.Am() then return false, "Only an officer can take something out of the loot history." end
	local had = LootLog.Get(key)
	if not had or had.gone then return false, "It is not in the loot history." end
	Record(had, "gone")
	return true
end

------------------------------------------------------------------------------------------------------------
-- Gargul

local hooked = false

local function Gargul()
	local gargul = rawget(_G, "Gargul")
	if type(gargul) ~= "table" or Compat.IsSecret(gargul) then return nil end
	local events = gargul.Events
	if type(events) ~= "table" or type(events.register) ~= "function" then return nil end
	return gargul, events
end

function LootLog.HasGargul()
	return Gargul() ~= nil
end

function LootLog.Hooked()
	return hooked
end

local function Hook()
	if hooked then return true end
	local _, events = Gargul()
	if not events then return false end
	local function On(change)
		return function(_, entry) ns.Safely(Heard, entry, change) end
	end
	local ok = pcall(function()
		events:register("Dawnwatch.LootLog.Awarded", "GL.ITEM_AWARDED", On("new"))
		events:register("Dawnwatch.LootLog.Edited", "GL.ITEM_AWARD_EDITED", On("edit"))
		events:register("Dawnwatch.LootLog.Unawarded", "GL.ITEM_UNAWARDED", On("gone"))
	end)
	hooked = ok
	return ok
end

-- Gargul's own history : awards made before Dawnwatch listened (an update, Dawnwatch off), within the ninety days.
local function Import()
	if not Store.Setting("useGargul") then return 0 end
	local saved = rawget(_G, "GargulDB")
	local history = type(saved) == "table" and not Compat.IsSecret(saved) and saved.AwardHistory
	if type(history) ~= "table" or Compat.IsSecret(history) then return 0 end
	local count = 0
	for _, entry in pairs(history) do
		if count >= 400 then break end
		count = count + 1
		Heard(entry, "new", true)
	end
	return count
end

------------------------------------------------------------------------------------------------------------

function LootLog.Describe()
	local sheets, waiting = #book:List(), 0
	for _, draft in pairs(Drafts()) do waiting = waiting + #(draft.awards or {}) end
	local gargul = not Store.Setting("useGargul") and "switched off (Settings)" or (hooked and "listened to" or (Gargul() and "there, not listened to yet" or "not installed"))
	return #LootLog.List() .. " awards in " .. sheets .. " sheets, " .. waiting .. " waiting to be sent ; Gargul " .. gargul
		.. (LootLog.heard and (", " .. LootLog.heard .. " heard") or "") .. (LootLog.waits and (", " .. LootLog.waits .. " waited on for a loot master without Dawnwatch") or "")
end

function LootLog.Init()
	ns.Listen(book.signal, Changed)
	ns.Listen("GUILD_CHANGED", function()
		drafts = nil
		Changed()
	end)
end

function LootLog.Ready()
	Hook()
	-- Gargul loaded after Dawnwatch (it should not : it is among the addons Dawnwatch loads after)
	if not hooked then
		ns.OnEvent("ADDON_LOADED", function(name)
			if name == "Gargul" then Hook() end
		end)
	end
	if next(Drafts()) then FlushSoon() end
	ns.After(IMPORT_AFTER, function() ns.Safely(Import) end)
end
