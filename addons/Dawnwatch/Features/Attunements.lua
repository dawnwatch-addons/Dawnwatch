-- Dawnwatch: attunement coverage, from the Attune addon.
--
-- Asked for on 2026-11-23 ("intergrate it with 'attune' addon and add an attunement coverage section"), and on
-- 2026-11-24 ("I should be able to view all of my guild member's attunement status' too ... coverage of who's
-- attuned for what, and how far along the questline/attunement they are").
--
-- Attune tracks the player's own characters step by step ; of guildmates it knows only what its own guild survey
-- brought in, which is often nothing (read from the maker's disk, 2026-11-24 : three guildmates, never surveyed).
-- So since 0.18.1 each player's Dawnwatch tells the guild what Attune knows of the player's own character :
-- each attunement's percent and its next step (message AU). And a guildmate who runs Dawnwatch without Attune is
-- asked which of the attunements' quests they have done (AK, with the quest numbers from the asker's own Attune ;
-- they answer AB, a bit a quest) : their progress is then worked out here from the quests, as near as quests tell
-- it. Nothing of Attune is ever written ; its data and words are read where it is installed.
--
-- Where a guildmate's progress comes from, best first : their own Dawnwatch telling Attune's numbers ; Attune's
-- own survey ; their done quests. A guildmate with neither Dawnwatch nor Attune cannot be seen.
--
-- Without Attune on the player's own computer (0.18.2) : Dawnwatch has no list of attunements of its own, so a
-- guildmate who tells their progress also tells, for the raids and keys they have started, the attunement's name
-- and their next step in words (message AW). The page then shows the guild's progress from that ; only the
-- player's own progress needs Attune.
local ADDON, ns = ...

local Config, U, P, Comms, Store, Compat = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store, ns.Compat

local Attunements = ns.Part("Attunements")

local ORDER = { raids = 1, keys = 2, misc = 3, dungeons = 4, other = 5 }
Attunements.GROUP_NAMES = { raids = "Raid", keys = "Key", misc = "Other", dungeons = "Dungeon quests", other = "Other" }
local QUEST_STEPS = { ["Pick Up"] = true, ["Turn In"] = true, ["Quest"] = true }
local MOST_QUESTS = 240
local ASK_FLOOR, ANSWER_FLOOR = 600, 600

P.Define("AU", { { "part", P.Int(1, 9), P.REQUIRED }, { "of", P.Int(1, 9), P.REQUIRED }, { "body", P.Body(200), P.REQUIRED } })
P.Define("AK", { { "set", P.Word(14), P.REQUIRED }, { "part", P.Int(1, 9), P.REQUIRED }, { "of", P.Int(1, 9), P.REQUIRED }, { "ids", P.Body(200), P.REQUIRED } })
P.Define("AB", { { "set", P.Word(14), P.REQUIRED }, { "bits", P.Word(60), P.REQUIRED } })
P.Define("AW", { { "part", P.Int(1, 9), P.REQUIRED }, { "of", P.Int(1, 9), P.REQUIRED }, { "body", P.Body(200), P.REQUIRED } })

local data = { shared = {}, probes = {}, sets = {}, words = {} }
-- toons : Attune's characters, read again after five seconds ; memo : what Of worked out for each member, kept for
-- the moment (the page asks it for every member on every row : thousands of times a look before 0.29.1)
local cache = { at = -1000, toons = {}, memo = {}, memoAt = nil }

-- What is known has changed : work it out again.
local function Changed()
	cache.memo = {}
end
local gathering = {}             -- sender .. set -> { of, parts }
local askedAt, answered, planned = nil, {}, false

local function Toons()
	local now = ns.Uptime()
	if now - cache.at >= 5 then
		cache.at, cache.toons = now, ns.Bridges.AttuneToons()
		Changed()
	end
	return cache.toons
end

-- Read Attune's characters again at the next look (the page asks for it when it draws). Its list and steps are
-- its data files : Bridges reads those once.
function Attunements.Again()
	cache.at = -1000
	Changed()
end

-- The attunements of the player's side, as Attune lists them : { { id, name, short, group, icon }, ... }, raids
-- first, each group in Attune's own order. `groups` : a set of group words to keep ; nil keeps them all.
-- Attunements as guildmates with Attune named them (for a player without it) : the same shape, no icon of Attune's.
local LETTER = { raids = "r", keys = "k", misc = "m", dungeons = "d", other = "o" }
local GROUP = { r = "raids", k = "keys", m = "misc", d = "dungeons", o = "other" }
local function Heard()
	local out = {}
	for id, word in pairs(data.words or {}) do
		out[#out + 1] = { id = id, name = word.name, short = word.short, group = word.group, icon = "Interface\\Icons\\INV_Misc_Key_03", heard = true }
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return out
end

-- Is the list of attunements Attune's own (on this computer), or only what guildmates told ?
function Attunements.FromAttune()
	return #ns.Bridges.AttuneList() > 0
end

function Attunements.List(groups)
	local faction = Compat.Plain(Compat.Try(UnitFactionGroup, "player"))
	local out = {}
	local defs = ns.Bridges.AttuneList()
	if #defs == 0 then defs = Heard() end
	for index, def in ipairs(defs) do
		if (def.faction == nil or def.faction == "Both" or def.faction == faction) and (not groups or groups[def.group]) then
			def.order = index
			out[#out + 1] = def
		end
	end
	table.sort(out, function(a, b)
		local ga, gb = ORDER[a.group] or 9, ORDER[b.group] or 9
		if ga ~= gb then return ga < gb end
		return a.order < b.order
	end)
	return out
end

-- An attunement's steps, as Attune counts them (Bridges.AttuneSteps).
local NO_STEPS = {}
function Attunements.Steps(id)
	return ns.Bridges.AttuneSteps()[tostring(id)] or NO_STEPS
end

function Attunements.Step(id, sid)
	for _, step in ipairs(Attunements.Steps(id)) do
		if step.sid == sid then return step end
	end
	return nil
end

local VERB = { ["Pick Up"] = "Pick up", ["Turn In"] = "Turn in", ["Item"] = "Get", ["Kill"] = "Kill", ["Interact"] = "Talk to", ["Click"] = "Use", ["Rep"] = "Reputation with" }

-- A step in words : "Turn in Attunement to the Core (Blackrock Mountain)".
function Attunements.StepText(step)
	if not step then return nil end
	local Word = ns.Bridges.AttuneWord
	local what
	if QUEST_STEPS[step.type] then
		what = Word("Q1_" .. step.ref) or (C_QuestLog and C_QuestLog.GetTitleForQuestID and Compat.Plain(Compat.Try(C_QuestLog.GetTitleForQuestID, step.ref))) or ("quest " .. step.ref)
	elseif step.type == "Item" then
		what = Word("I_" .. step.ref) or Compat.ItemName(step.ref) or ("item " .. step.ref)
	elseif step.type == "Kill" or step.type == "Interact" then
		what = Word("N1_" .. step.ref) or ("npc " .. step.ref)
	end
	local text = step.text ~= "" and step.text or ((VERB[step.type] and (VERB[step.type] .. " ") or "") .. (type(what) == "string" and what or step.type))
	return text .. (step.place ~= "" and (" (" .. step.place .. ")") or "")
end

------------------------------------------------------------------------------------------------------------
-- What the player's own Attune knows of the player's character, told to the guild (AU)

local function Own()
	local toon = Toons()[ns.Me() or ""]
	if toon and toon.own then return toon end
	return nil
end

local function OwnEntries()
	local toon = Own()
	if not toon then return nil end
	local out = {}
	for _, def in ipairs(ns.Bridges.AttuneList()) do
		local pct = toon.attuned[def.id]
		local id = tonumber(def.id)
		if id and pct and pct > 0 then out[#out + 1] = U.Base36(id) .. "." .. U.Base36(pct) .. "." .. (toon.next[def.id] and U.Base36(toon.next[def.id]) or "") end
	end
	return out
end

local lastTold
local function Tell()
	planned = false
	if not ns.Guild() or Store.Setting("shareAttune") == false then return end
	local entries = OwnEntries()
	if not entries then return end
	local parts, body, size = {}, {}, 0
	for _, entry in ipairs(entries) do
		if size + #entry + 1 > 190 then
			parts[#parts + 1] = table.concat(body, ",")
			body, size = {}, 0
		end
		body[#body + 1] = entry
		size = size + #entry + 1
	end
	parts[#parts + 1] = table.concat(body, ",")
	if #parts > 9 then return end
	lastTold = table.concat(parts, "/")
	for index, text in ipairs(parts) do
		Comms.Send("AU", { part = index, of = #parts, body = text }, { prio = 3, key = "AU" .. index })
	end
	-- and, for guildmates without Attune, the raids' and keys' names and the next step in words
	local toon = Own()
	local words, wordParts, used = {}, {}, 0
	for _, def in ipairs(Attunements.List({ raids = true, keys = true })) do
		if (toon.attuned[def.id] or 0) > 0 and tonumber(def.id) then
			local sid = toon.next[def.id]
			local step = sid and Attunements.StepText(Attunements.Step(def.id, sid)) or ""
			words[#words + 1] = U.Base36(tonumber(def.id)) .. ":" .. (LETTER[def.group] or "o") .. ":" .. P.Esc(U.Clean(def.short, 12)) .. ":" .. P.Esc(U.Clean(def.name, 40)) .. ":" .. P.Esc(U.Clean(step, 60))
		end
	end
	local body = {}
	for _, word in ipairs(words) do
		if used + #word + 1 > 190 then
			wordParts[#wordParts + 1] = table.concat(body, ",")
			body, used = {}, 0
		end
		if #word <= 190 then
			body[#body + 1] = word
			used = used + #word + 1
		end
	end
	if #body > 0 then wordParts[#wordParts + 1] = table.concat(body, ",") end
	for index = 1, math.min(#wordParts, 9) do
		Comms.Send("AW", { part = index, of = math.min(#wordParts, 9), body = wordParts[index] }, { prio = 3, key = "AW" .. index })
	end
end

function Attunements.TellSoon(delay)
	if planned then return end
	planned = true
	ns.After(delay or 6, Tell)
end

Comms.On("AU", function(message, sender)
	local entry = data.shared[sender]
	if message.part == 1 or type(entry) ~= "table" then
		entry = { pct = {}, next = {}, at = ns.Now() }
		data.shared[sender] = entry
	end
	entry.at = ns.Now()
	for item in (message.body .. ","):gmatch("([^,]*),") do
		local aid, pct, sid = item:match("^([0-9a-z]+)%.([0-9a-z]+)%.([0-9a-z]*)$")
		aid, pct = U.FromBase36(aid or ""), U.FromBase36(pct or "")
		if aid and pct and pct <= 100 then
			entry.pct[tostring(aid)] = pct
			entry.next[tostring(aid)] = sid ~= "" and U.FromBase36(sid) or nil
		end
	end
	Changed()
	ns.Fire("ATTUNEMENTS_CHANGED", sender)
end)

Comms.On("AW", function(message, sender)
	local entry = data.shared[sender]
	if type(entry) ~= "table" then
		entry = { pct = {}, next = {}, at = ns.Now() }
		data.shared[sender] = entry
	end
	if message.part == 1 or type(entry.text) ~= "table" then entry.text = {} end
	data.words = data.words or {}
	for item in (message.body .. ","):gmatch("([^,]*),") do
		local aid, letter, short, name, step = item:match("^([0-9a-z]+):(%a):([^:]*):([^:]*):([^:]*)$")
		aid = U.FromBase36(aid or "")
		if aid and GROUP[letter] then
			name = U.Clean(P.Unesc(name), 40)
			if name ~= "" then data.words[tostring(aid)] = { name = name, short = U.Clean(P.Unesc(short), 12), group = GROUP[letter], at = ns.Now() } end
			step = U.Clean(P.Unesc(step), 60)
			entry.text[tostring(aid)] = step ~= "" and step or nil
		end
	end
	Changed()
	ns.Fire("ATTUNEMENTS_CHANGED", sender)
end)

------------------------------------------------------------------------------------------------------------
-- A guildmate with Dawnwatch and without Attune : which of the attunements' quests they have done (AK, AB)

-- The quests of the raids' and keys' attunements, by number : the list, and its fingerprint.
function Attunements.QuestList()
	local seen, ids = {}, {}
	for _, def in ipairs(Attunements.List({ raids = true, keys = true })) do
		for _, step in ipairs(Attunements.Steps(def.id)) do
			if QUEST_STEPS[step.type] and step.ref > 0 and not seen[step.ref] then
				seen[step.ref] = true
				ids[#ids + 1] = step.ref
			end
		end
	end
	table.sort(ids)
	while #ids > MOST_QUESTS do table.remove(ids) end
	return ids, U.Fingerprint(ids)
end

-- Ask the guild (at most every ten minutes ; `force` : now) : guildmates without Attune answer with their quests.
function Attunements.Ask(force)
	if not ns.Guild() or not ns.Bridges.HasAttune() or Store.Setting("useAttune") == false then return false end
	local now = ns.Uptime()
	if not force and askedAt and now - askedAt < ASK_FLOOR then return false end
	local ids, set = Attunements.QuestList()
	if #ids == 0 then return false end
	askedAt = now
	data.sets[set] = ids
	Changed()
	local words = {}
	for index, id in ipairs(ids) do words[index] = U.Base36(id) end
	local parts, body, size = {}, {}, 0
	for _, word in ipairs(words) do
		if size + #word + 1 > 190 then
			parts[#parts + 1] = table.concat(body, ",")
			body, size = {}, 0
		end
		body[#body + 1] = word
		size = size + #word + 1
	end
	parts[#parts + 1] = table.concat(body, ",")
	if #parts > 9 then return false end
	for index, text in ipairs(parts) do
		Comms.Send("AK", { set = set, part = index, of = #parts, ids = text }, { prio = 3, key = "AK" .. index })
	end
	return true
end

local function QuestDone(id)
	local done = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
	if type(done) ~= "function" then return false end
	return Compat.Plain(Compat.Try(done, id)) == true
end

-- The player's answer : a bit for each quest of the list, in hexadecimal.
local function Bits(ids)
	local out = {}
	for start = 1, #ids, 4 do
		local value = 0
		for offset = 0, 3 do
			value = value * 2
			if ids[start + offset] and QuestDone(ids[start + offset]) then value = value + 1 end
		end
		out[#out + 1] = string.format("%x", value)
	end
	return table.concat(out)
end

Comms.On("AK", function(message, sender)
	local key = sender .. "\031" .. message.set
	local gather = gathering[key]
	if not gather or gather.of ~= message.of then
		gather = { of = message.of, parts = {} }
		gathering[key] = gather
	end
	gather.parts[message.part] = message.ids
	for part = 1, gather.of do
		if not gather.parts[part] then return end
	end
	gathering[key] = nil
	local ids = {}
	for word in (table.concat(gather.parts, ",") .. ","):gmatch("([^,]*),") do
		local id = U.FromBase36(word)
		if id and id > 0 and #ids < MOST_QUESTS then ids[#ids + 1] = id end
	end
	if U.Fingerprint(ids) ~= message.set then return end
	data.sets[message.set] = ids
	Changed()
	-- whose own Attune knows the player tells that instead ; otherwise the quests, once in a while for each list
	if Own() then return Attunements.TellSoon(4) end
	if Store.Setting("shareAttune") == false then return end
	local now = ns.Uptime()
	if answered[message.set] and now - answered[message.set] < ANSWER_FLOOR then return end
	answered[message.set] = now
	ns.After(ns.Random(1, 8), function()
		Comms.Send("AB", { set = message.set, bits = Bits(ids) }, { prio = 3, key = "AB" })
	end)
end)

Comms.On("AB", function(message, sender)
	if not message.bits:find("^[0-9a-f]*$") then return end
	data.probes[sender] = { set = message.set, bits = message.bits, at = ns.Now() }
	Changed()
	ns.Fire("ATTUNEMENTS_CHANGED", sender)
end)

-- Progress worked out from done quests : every step up to the furthest quest done counts, and the level steps
-- the member's level passes. Returns { [id] = percent }, { [id] = next step } ; nil when the list is not known.
local function FromQuests(name, probe)
	if not Attunements.FromAttune() then return nil end -- the steps are Attune's : without it here, nothing to work from
	local ids = data.sets[probe.set]
	if not ids then return nil end
	local done = {}
	for index, id in ipairs(ids) do
		local digit = tonumber(probe.bits:sub(math.floor((index - 1) / 4) + 1, math.floor((index - 1) / 4) + 1), 16) or 0
		local place = 2 ^ (3 - (index - 1) % 4)
		if math.floor(digit / place) % 2 == 1 then done[id] = true end
	end
	local member = ns.Roster.Get(name)
	local level = member and member.level or 0
	local pct, next = {}, {}
	for _, def in ipairs(Attunements.List({ raids = true, keys = true })) do
		local steps = Attunements.Steps(def.id)
		if #steps > 0 then
			local furthest, last = -1, -1
			for _, step in ipairs(steps) do
				if QUEST_STEPS[step.type] then
					last = math.max(last, step.stage)
					if done[step.ref] then furthest = math.max(furthest, step.stage) end
				end
			end
			-- the last quest of the chain turned in : attuned, its closing step with it
			if last >= 0 and furthest >= last then furthest = math.huge end
			local count, first = 0, nil
			for _, step in ipairs(steps) do
				if step.stage <= furthest or (step.type == "Level" and level > 0 and level >= step.ref) then
					count = count + 1
				elseif not first then
					first = step.sid
				end
			end
			pct[def.id] = math.floor(100 * count / #steps)
			next[def.id] = first
		end
	end
	return pct, next
end

------------------------------------------------------------------------------------------------------------
-- Reading

-- Does a guildmate's entry in Attune say anything (its survey reached them, or it holds progress) ?
local function Meaningful(toon)
	if toon.own or (toon.survey or 0) > 0 then return true end
	for _, def in ipairs(ns.Bridges.AttuneList()) do
		if (toon.attuned[def.id] or 0) > 0 then return true end
	end
	return false
end

-- What is known of a guildmate's attunements : { how = "attune" | "dawnwatch" | "quests", pct = { [id] = n },
-- next = { [id] = step number }, at } ; nil when nothing is. Worked out once a moment (a frame of the game) for
-- each member, and again when anything known changed or the roster was read again (a new level counts).
local Work
function Attunements.Of(name)
	local toons = Toons()
	local now = ns.Uptime()
	if cache.memoAt ~= now then
		cache.memo, cache.memoAt = {}, now
	end
	local member = ns.Roster.Get(name)
	local kept = cache.memo[name]
	if kept and kept.member == member then return kept.info end
	local info = Work(name, toons)
	cache.memo[name] = { member = member, info = info }
	return info
end

function Work(name, toons)
	local toon = toons[name]
	if name == ns.Me() and toon and toon.own then return { how = "own", pct = toon.attuned, next = toon.next, at = ns.Now() } end
	local shared = data.shared[name]
	if type(shared) == "table" and next(shared.pct) ~= nil then return { how = "dawnwatch", pct = shared.pct, next = shared.next, text = shared.text, at = shared.at } end
	if toon and Meaningful(toon) then return { how = "attune", pct = toon.attuned, next = toon.next or {} } end
	local probe = data.probes[name]
	if type(probe) == "table" then
		local pct, next = FromQuests(name, probe)
		if pct then return { how = "quests", pct = pct, next = next, at = probe.at } end
	end
	return nil
end

Attunements.SOURCE = { own = "your own Attune", dawnwatch = "their own Dawnwatch and Attune", attune = "Attune's guild survey", quests = "their completed quests (as near as quests tell)" }

-- Who of the guild has it : { done = { names }, going = { { name, pct, next } }, none = { names }, known, total }.
-- `keep(member)` narrows the guildmates counted.
function Attunements.Coverage(id, keep)
	id = tostring(id)
	local done, going, none, known, total = {}, {}, {}, 0, 0
	for _, member in ipairs(ns.Roster.List()) do
		if not keep or keep(member) then
			total = total + 1
			local info = Attunements.Of(member.name)
			if info then
				known = known + 1
				local pct = info.pct[id] or 0
				if pct >= 100 then
					done[#done + 1] = member.name
				elseif pct > 0 then
					going[#going + 1] = { name = member.name, pct = pct, next = info.next[id], how = info.how }
				else
					none[#none + 1] = member.name
				end
			end
		end
	end
	table.sort(done)
	table.sort(none)
	table.sort(going, function(a, b)
		if a.pct ~= b.pct then return a.pct > b.pct end
		return a.name < b.name
	end)
	return { done = done, going = going, none = none, known = known, total = total }
end

-- One member's progress on one attunement : percent, or nil when it is not known.
function Attunements.Progress(name, id)
	local info = Attunements.Of(name)
	return info and info.pct[tostring(id)] or nil
end

-- The next step of a member on an attunement, in words (nil : none known).
function Attunements.NextText(name, id)
	local info = Attunements.Of(name)
	if not info then return nil end
	local sid = info.next[tostring(id)]
	local step = sid and Attunements.Step(id, sid)
	if step then return Attunements.StepText(step) end
	return info.text and info.text[tostring(id)] or nil
end

-- For the self-check.
function Attunements.Describe()
	if not ns.Bridges.HasAttune() then return "Attune not found here; " .. U.Count(data.shared) .. " guildmates' attunements told by their Dawnwatch, " .. U.Count(data.words or {}) .. " attunements named by them" end
	local defs = Attunements.List()
	local by = { own = 0, dawnwatch = 0, attune = 0, quests = 0 }
	for _, member in ipairs(ns.Roster.List()) do
		local info = Attunements.Of(member.name)
		if info then by[info.how] = by[info.how] + 1 end
	end
	return #defs .. " attunements listed by Attune; guildmates known: " .. (by.dawnwatch + by.attune + by.quests + by.own) .. " (" .. by.dawnwatch .. " from their Dawnwatch, "
		.. by.attune .. " from Attune's survey, " .. by.quests .. " from quests)" .. (Store.Setting("useAttune") == false and " (reading Attune switched off)" or "")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local guild = Store.Guild()
	if not guild then
		data = { shared = {}, probes = {}, sets = {}, words = {} }
		Changed()
		return
	end
	if type(guild.attune) ~= "table" then guild.attune = {} end
	data = guild.attune
	Changed()
	for _, key in ipairs({ "shared", "probes", "sets", "words" }) do
		if type(data[key]) ~= "table" then data[key] = {} end
	end
	for name, entry in pairs(data.shared) do
		if type(name) ~= "string" or type(entry) ~= "table" or type(entry.pct) ~= "table" or type(entry.next) ~= "table" then data.shared[name] = nil end
	end
	for name, probe in pairs(data.probes) do
		if type(name) ~= "string" or type(probe) ~= "table" or type(probe.bits) ~= "string" or type(probe.set) ~= "string" then data.probes[name] = nil end
	end
	for set, ids in pairs(data.sets) do
		if type(set) ~= "string" or type(ids) ~= "table" then data.sets[set] = nil end
	end
end

function Attunements.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("HELLO_SENT", function() Attunements.TellSoon(8) end)
	Attunements.TellSoon(14)
	-- Attune's numbers move as the player quests : told again when they changed
	ns.Every(300, function()
		cache.at = -1000
		local entries = OwnEntries()
		if entries and table.concat(entries, ",") ~= (lastTold and lastTold:gsub("/", ",") or "") then Attunements.TellSoon(2) end
	end)
end
