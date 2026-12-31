-- Dawnwatch: paths and promotions (0.32.0). The user ticked these from a guide written for a build made by someone
-- else (0.28.2-maps, never installed here), to be written anew in Dawnwatch : what each guild rank means, what it takes
-- to reach the next, a mark beside members who have it all, a request a member sends the officers, and the officers'
-- review, promotion and refusal.
--
--   * The rank a member holds is the game's, read from its roster. Dawnwatch never changes one by itself : Promote is
--     the game's own /gpromote, run by an officer's click on the game's secure button (UI\GameButton.lua), one rank a
--     click. Promoted is said only when the roster shows the new rank.
--   * The paths (which rank leads to which, and what each step asks) are the guild's officers' sheet, with Crimson
--     Dawn's ranks as they stand before anyone changes it. Ranks are matched by name, whatever the capitals ; a step
--     whose ranks the game does not have is left out, so another guild sees nothing until its officers write theirs.
--   * What only an officer can judge (helpful, raid ready, Dawnwatch confirmed by hand, an earlier start in the guild)
--     is an officers' sheet per member, merged, the newest word on each thing winning. It travels on the guild's
--     channel like everything else : every member's client can read it.
--   * "Two weeks in the guild" counts from the first time this computer saw the member online at that rank (no
--     daily logins, no hours) or from an earlier date an officer recognised. Each computer has its own first sight.
--   * A member whose rank has a step out of it may ask the officers for a review : one request open, fourteen days,
--     kept thirty, five minutes after a decision before another. Officers answer promoted or not.
--   * (0.40.0) A request names the rank asked for, and only a step out of the member's own rank can be asked for :
--     the next rank on their path, never one past it. Where a rank leads to two (Crimson Guard to Crimson Templar or
--     Dawn Rider ; any branch officers write on Paths Setup), the member picks which.
local ADDON, ns = ...

local Config, U, Store, Compat, P = ns.Config, ns.Util, ns.Store, ns.Compat, ns.Protocol
local Sheets = ns.Sheets

local Paths = ns.Part("Paths")

local DAY = 86400
local FORTNIGHT = 14 * DAY

-- What a step may ask, in the order they are shown.
Paths.LETTERS = "FIHRLP"
Paths.CRITERIA = {
	F = { name = "Two weeks in the guild", short = "two weeks" },
	I = { name = "Runs Dawnwatch", short = "Dawnwatch" },
	H = { name = "Helpful, in an officer's word", short = "helpful", officer = true },
	R = { name = "Raid ready, in an officer's word", short = "raid ready", officer = true },
	L = { name = "Level " .. Config.MAX_LEVEL, short = "level " .. Config.MAX_LEVEL },
	P = { name = "PvP as their main interest", short = "PvP first" },
	O = { name = "Overlord objectives", short = "two distinct approved Overlord objectives" },
}

-- Crimson Dawn's ranks, lowest first, and its standard steps (the guide of 2026-12-08). Words about a rank name
-- nobody : officers add names on Paths Setup if they like.
Paths.DEFAULT = {
	meanings = {
		{ "Initiate", "New recruit." },
		{ "Guardsman", "An Initiate who has been in the guild for two weeks." },
		{ "Crimson Guard", "A Guardsman who runs Dawnwatch and has shown helpful participation. Full membership, open before level 60." },
		{ "Crimson Templar", "Raid-ready PvE member, after a readiness review. The highest standard PvE rank." },
		{ "Dawn Rider", "Level 60 member whose main interest is PvP. The highest standard PvP rank." },
		{ "Inquisitor", "Appointed officer, supporting recruitment, events, ceremonies and guild records." },
		{ "Crimson Marshal", "Special PvE leadership appointment." },
		{ "DawnBringer", "Special PvP leadership appointment." },
		{ "High Inquisitor", "Leader of the Inquisitor Path." },
		{ "Highlord", "The Guild Master." },
	},
	steps = {
		{ "Initiate", "Guardsman", "F" },
		{ "Guardsman", "Crimson Guard", "IH" },
		{ "Crimson Guard", "Crimson Templar", "R" },
		{ "Crimson Guard", "Dawn Rider", "LP" },
	},
}

local MOST_MEANINGS, MOST_STEPS = 20, 12

------------------------------------------------------------------------------------------------------------
-- The paths : the officers' sheet "rules"

local function Needs(text)
	local out, seen = {}, {}
	for index = 1, #(text or "") do
		local letter = text:sub(index, index)
		if Paths.CRITERIA[letter] and not seen[letter] then
			seen[letter] = true
			out[#out + 1] = letter
		end
	end
	table.sort(out, function(a, b) return Paths.LETTERS:find(a, 1, true) < Paths.LETTERS:find(b, 1, true) end)
	return table.concat(out)
end
Paths.Needs = Needs

local function EncodeRules(fields)
	local meanings, steps = {}, {}
	for index, pair in ipairs(fields.meanings or {}) do
		if index > MOST_MEANINGS then break end
		meanings[#meanings + 1] = P.Esc(pair[1]) .. ":" .. P.Esc(pair[2])
	end
	for index, step in ipairs(fields.steps or {}) do
		if index > MOST_STEPS then break end
		steps[#steps + 1] = P.Esc(step[1]) .. ":" .. P.Esc(step[2]) .. ":" .. Needs(step[3])
	end
	return Sheets.Pack({ { "m", table.concat(meanings, ","), true }, { "s", table.concat(steps, ","), true } })
end

local function DecodeRules(text)
	local raw = Sheets.Unpack(text)
	local fields = { meanings = {}, steps = {} }
	for _, item in ipairs(U.Split(raw.m or "", ",")) do
		local rank, words = item:match("^([^:]*):([^:]*)$")
		if rank and #fields.meanings < MOST_MEANINGS then
			rank = U.Clean(P.Unesc(rank), 32)
			if rank ~= "" then fields.meanings[#fields.meanings + 1] = { rank, U.Clean(P.Unesc(words), 160) } end
		end
	end
	for _, item in ipairs(U.Split(raw.s or "", ",")) do
		local from, to, needs = item:match("^([^:]*):([^:]*):([A-Z]*)$")
		if from and #fields.steps < MOST_STEPS then
			from, to = U.Clean(P.Unesc(from), 32), U.Clean(P.Unesc(to), 32)
			if from ~= "" and to ~= "" and U.Fold(from) ~= U.Fold(to) then fields.steps[#fields.steps + 1] = { from, to, Needs(needs) } end
		end
	end
	return fields
end

local rules = Sheets.New({
	name = "pathrules", kind = "PR", scope = "P", word = true,
	editor = function(name, sheet, fields, id) return id == "rules" and ns.Officers.IsOfficer(name) end,
	encode = EncodeRules, decode = DecodeRules, keep = 30 * DAY,
})
Paths.rules = rules

-- The paths as they stand : the officers' sheet, or Crimson Dawn's. The second value names who wrote them (nil : the
-- defaults), the third when.
function Paths.Rules()
	local sheet = rules:Get("rules")
	if sheet then return sheet.fields, sheet.by, sheet.at end
	return Paths.DEFAULT, nil, nil
end

-- Officers only. fields = { meanings = { { rank, words } }, steps = { { from, to, needs } } } ; nil : back to the
-- defaults (the sheet is removed).
function Paths.SaveRules(fields)
	if not ns.Officers.Am() then return nil, "Only officers can change the paths." end
	if fields == nil then
		if not rules:Get("rules") then return true end
		return rules:Delete("rules")
	end
	if #(fields.steps or {}) > MOST_STEPS then return nil, "At most " .. MOST_STEPS .. " steps." end
	return rules:Write("rules", fields)
end

-- The paths as the officers type them on Paths Setup : a line "Rank: what it means" each, and a line
-- "From > To: letters" each step (letters from Paths.LETTERS).
function Paths.RulesText(fields)
	local meanings, steps = {}, {}
	for _, pair in ipairs(fields.meanings or {}) do meanings[#meanings + 1] = pair[1] .. ": " .. pair[2] end
	for _, step in ipairs(fields.steps or {}) do steps[#steps + 1] = step[1] .. " > " .. step[2] .. ": " .. step[3] end
	return table.concat(meanings, "\n"), table.concat(steps, "\n")
end

local function Lines(text)
	local out = {}
	for _, line in ipairs(U.Split(tostring(text or ""):gsub("\r", ""), "\n")) do
		line = U.Trim(line)
		if line ~= "" then out[#out + 1] = line end
	end
	return out
end

-- What was typed, read back : the fields, or nil and why (the first line that is not understood).
function Paths.ParseRules(meaningsText, stepsText)
	local fields = { meanings = {}, steps = {} }
	for _, line in ipairs(Lines(meaningsText)) do
		local rank, words = line:match("^([^:]+):(.*)$")
		rank = rank and U.Clean(rank, 32) or ""
		if rank == "" then return nil, "Not \"Rank: what it means\": " .. U.Clean(line, 40) end
		if #fields.meanings >= MOST_MEANINGS then return nil, "At most " .. MOST_MEANINGS .. " ranks." end
		fields.meanings[#fields.meanings + 1] = { rank, U.Clean(words, 160) }
	end
	for _, line in ipairs(Lines(stepsText)) do
		local from, to, letters = line:match("^([^>]+)>([^:]+):?(.*)$")
		from, to = from and U.Clean(from, 32) or "", to and U.Clean(to, 32) or ""
		if from == "" or to == "" then return nil, "Not \"From > To: letters\": " .. U.Clean(line, 40) end
		if U.Fold(from) == U.Fold(to) then return nil, "A step goes from one rank to another: " .. U.Clean(line, 40) end
		local typed = (letters or ""):gsub("[^A-Za-z]", "")
		local needs = Needs(typed:upper())
		if #needs ~= #typed then return nil, "Letters are " .. Paths.LETTERS .. ", each once: " .. U.Clean(line, 40) end
		if #fields.steps >= MOST_STEPS then return nil, "At most " .. MOST_STEPS .. " steps." end
		fields.steps[#fields.steps + 1] = { from, to, needs }
	end
	return fields
end

-- Ranks the paths name that the game's guild does not have (by name, whatever the capitals).
function Paths.Unknown(fields)
	local ranks, out, said = Paths.Ranks(), {}, {}
	local function Look(rank)
		if not Paths.PositionOf(rank, ranks) and not said[U.Fold(rank)] then
			said[U.Fold(rank)] = true
			out[#out + 1] = rank
		end
	end
	for _, pair in ipairs(fields.meanings or {}) do Look(pair[1]) end
	for _, step in ipairs(fields.steps or {}) do
		Look(step[1])
		Look(step[2])
	end
	return out
end

------------------------------------------------------------------------------------------------------------
-- The game's ranks

-- { [0] = name of the Guild Master's rank, ..., n = count } : the game's list, or the ranks someone holds. Read again
-- when the roster or the ranks change (every roster row asks : a list of hundreds reads it once).
local ranksRead
-- forgotten before anything else hears of a new roster (this file loads before the pages that listen too)
ns.Listen("ROSTER_CHANGED", function() ranksRead = nil end)
function Paths.Ranks()
	if ranksRead then return ranksRead end
	local names = Compat.RankNames()
	if not names then
		names = { n = 0 }
		for _, rank in ipairs(ns.Officers.Ranks()) do
			names[rank.index] = rank.name
			names.n = math.max(names.n, rank.index + 1)
		end
	end
	ranksRead = names
	return names
end

-- A rank's position (0 the Guild Master) by its name, whatever the capitals, or nil.
function Paths.PositionOf(rank, ranks)
	if type(rank) ~= "string" or rank == "" then return nil end
	ranks = ranks or Paths.Ranks()
	local wanted = U.Fold(rank)
	for position = 0, (ranks.n or 0) - 1 do
		if ranks[position] and U.Fold(ranks[position]) == wanted then return position end
	end
	return nil
end

-- What the paths say of a rank, by name.
function Paths.Meaning(rank)
	local wanted = U.Fold(rank or "")
	for _, pair in ipairs((Paths.Rules()).meanings or {}) do
		if U.Fold(pair[1]) == wanted then return pair[2] end
	end
	return nil
end

-- The steps out of a rank the game has, to a higher rank it has : { { to, position, needs }, ... }.
function Paths.StepsFrom(rank, ranks)
	ranks = ranks or Paths.Ranks()
	local from = Paths.PositionOf(rank, ranks)
	local out = {}
	if not from then return out end
	for _, step in ipairs((Paths.Rules()).steps or {}) do
		local to = Paths.PositionOf(step[2], ranks)
		if U.Fold(step[1]) == U.Fold(rank) and to and to < from then
			out[#out + 1] = { to = ranks[to], position = to, needs = step[3] }
		end
	end
	return out
end

-- 0.40.0 : the steps into a rank the game has, from a lower rank it has : { { from, position, needs }, ... }.
function Paths.StepsInto(rank, ranks)
	ranks = ranks or Paths.Ranks()
	local to = Paths.PositionOf(rank, ranks)
	local out = {}
	if not to then return out end
	for _, step in ipairs((Paths.Rules()).steps or {}) do
		local from = Paths.PositionOf(step[1], ranks)
		if U.Fold(step[2]) == U.Fold(rank) and from and from > to then
			out[#out + 1] = { from = ranks[from], position = from, needs = step[3] }
		end
	end
	return out
end

-- 0.40.0 : the ranks a member of `from` passes on the guild's paths to reach `to`, `to` last ({ "Guardsman",
-- "Crimson Guard", "Crimson Templar" } from Initiate), by the fewest steps ; {} for the same rank ; nil when no path
-- leads there.
function Paths.Route(from, to, ranks)
	ranks = ranks or Paths.Ranks()
	local start, goal = Paths.PositionOf(from, ranks), Paths.PositionOf(to, ranks)
	if not start or not goal then return nil end
	if start == goal then return {} end
	local cameFrom, queue, head = { [start] = false }, { start }, 1
	while queue[head] do
		local here = queue[head]
		head = head + 1
		for _, step in ipairs(Paths.StepsFrom(ranks[here], ranks)) do
			if cameFrom[step.position] == nil then
				cameFrom[step.position] = here
				if step.position == goal then
					local route, at = {}, goal
					while at ~= start do
						table.insert(route, 1, ranks[at])
						at = cameFrom[at]
					end
					return route
				end
				queue[#queue + 1] = step.position
			end
		end
	end
	return nil
end

-- 0.40.0 : the guild's members who hold a rank now, online first, then by name.
function Paths.Holders(rank)
	local out, wanted = {}, U.Fold(rank or "")
	for _, member in ipairs(ns.Roster.List()) do
		if U.Fold(member.rank or "") == wanted then out[#out + 1] = member end
	end
	table.sort(out, function(a, b)
		if (a.online and true or false) ~= (b.online and true or false) then return a.online and true or false end
		return a.name < b.name
	end)
	return out
end

-- 0.40.0 : where a rank stands for a member (the player when name is nil) : "mine" their rank ; "next" a step out of
-- it ; "later" further along their paths (the route comes second) ; "below" under their rank ; "apart" above it but on
-- no path of theirs ; "appointed" above it, and no step on the guild's paths leads there ; nil when the roster or
-- the rank is not known.
function Paths.Relation(rank, name)
	local member = ns.Roster.Get(name or ns.Me())
	local ranks = Paths.Ranks()
	local target = Paths.PositionOf(rank, ranks)
	if not member or not target then return nil end
	local own = Paths.PositionOf(member.rank, ranks) or member.rankIndex
	if not own then return nil end
	if target == own then return "mine" end
	if target > own then return "below" end
	for _, step in ipairs(Paths.StepsFrom(member.rank, ranks)) do
		if step.position == target then return "next" end
	end
	local route = Paths.Route(member.rank, rank, ranks)
	if route then return "later", route end
	if #Paths.StepsInto(rank, ranks) == 0 then return "appointed" end
	return "apart"
end

-- "Crimson Templar or Dawn Rider", "A, B or C"
function Paths.Either(names)
	if #names <= 1 then return names[1] or "" end
	return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

------------------------------------------------------------------------------------------------------------
-- What officers judged : a sheet per member

local function EncodeFacts(fields)
	local items = {}
	for _, letter in ipairs({ "F", "I", "H", "R" }) do
		local fact = fields.facts[letter]
		if fact then items[#items + 1] = letter .. ":" .. U.Base36(fact.value) .. ":" .. P.Esc(fact.by) .. ":" .. U.Base36(fact.at) end
	end
	return Sheets.Pack({ { "w", fields.who }, { "f", table.concat(items, ","), true } })
end

local function DecodeFacts(text)
	local raw = Sheets.Unpack(text)
	local who = Sheets.Text(raw.w, 48)
	if who == "" then return nil end
	local fields = { who = who, facts = {} }
	for _, item in ipairs(U.Split(raw.f or "", ",")) do
		local letter, value, by, at = item:match("^([FIHR]):([0-9a-z]+):([^:]*):([0-9a-z]+)$")
		if letter then
			by = U.Clean(P.Unesc(by), 48)
			value, at = tonumber(value, 36), tonumber(at, 36)
			if value and at and by ~= "" then fields.facts[letter] = { value = value, by = by, at = at } end
		end
	end
	return fields
end

-- Two officers writing the same member's sheet at once : each word kept, the newer on the same thing.
local function MergeFacts(fields, other)
	local grew = false
	if U.Fold(fields.who) ~= U.Fold(other.who or "") then return fields, false end
	for letter, fact in pairs(other.facts or {}) do
		local had = fields.facts[letter]
		if not had or fact.at > had.at or (fact.at == had.at and fact.by > had.by) then
			fields.facts[letter] = fact
			grew = true
		end
	end
	return fields, grew
end

local facts = Sheets.New({
	name = "pathfacts", kind = "PF", scope = "F",
	editor = function(name) return ns.Officers.IsOfficer(name) end,
	encode = EncodeFacts, decode = DecodeFacts, merge = MergeFacts,
	keep = 30 * DAY,
	lapsed = function(sheet, now)
		local newest = 0
		for _, fact in pairs(sheet.fields and sheet.fields.facts or {}) do newest = math.max(newest, fact.at) end
		return now - newest > 365 * DAY
	end,
})
Paths.facts = facts

local judged -- folded name -> { letter -> fact }, and the sheet that holds them ; built when first asked for

local function Judged()
	if judged then return judged end
	judged = {}
	for _, sheet in ipairs(facts:List()) do
		local key = U.Fold(sheet.fields.who)
		local entry = judged[key] or { facts = {}, sheet = sheet.id }
		for letter, fact in pairs(sheet.fields.facts) do
			local had = entry.facts[letter]
			if not had or fact.at > had.at then entry.facts[letter] = fact end
		end
		judged[key] = entry
	end
	return judged
end

-- What officers said of a member : { F = { value, by, at }, I = ..., H = ..., R = ... } (any may be missing).
function Paths.FactsOf(name)
	local entry = Judged()[U.Fold(name or "")]
	return entry and entry.facts or {}
end

-- An officer's word on one thing : H helpful, R raid ready, I Dawnwatch confirmed (1 yes, 0 no), F the member has
-- been in the guild since that time (realm clock).
function Paths.Judge(name, letter, value)
	if not ns.Officers.Am() then return nil, "Only officers can record this." end
	if not ({ F = true, I = true, H = true, R = true })[letter] then return nil, "Not something an officer records." end
	local member = ns.Roster.Get(name)
	if not member then return nil, "Nobody of that name is in the roster." end
	value = math.floor(tonumber(value) or 0)
	if letter == "F" and (value <= 0 or value > ns.Now()) then return nil, "That date is not in the past." end
	local entry = Judged()[U.Fold(member.name)]
	local sheet = entry and facts:Get(entry.sheet)
	local fields = { who = member.name, facts = {} }
	if sheet then
		for key, fact in pairs(sheet.fields.facts) do fields.facts[key] = fact end
	end
	fields.facts[letter] = { value = value, by = ns.Me(), at = ns.Now() }
	return facts:Write(sheet and sheet.id or nil, fields)
end

------------------------------------------------------------------------------------------------------------
-- What KinFolk recorded (0.34.0) : an officer imports it once, while KinFolk is still installed, and it goes to the
-- guild as a few sheets "kin1", "kin2", ... of one import (the same stamp `t`), so that every member's Dawnwatch has
-- the join dates after KinFolk is gone. A newer import replaces the older whole. Read : Paths.KinOf(name).

Paths.KIN_MOST_SHEETS = 8
Paths.KIN_SHEET_TEXT = 3600     -- letters of members in one sheet at most (a sheet travels in 24 parts at most)
Paths.KIN_CHANGES = 3           -- rank changes shared for each member (0.36.0), the latest an officer was named for
Paths.KIN_STEPS = {             -- KinFolk's path steps, in the order they are told (Bridges.KIN_STEPS)
	{ "T", "trial passed" }, { "E", "first guild event" }, { "V", "two guild events" }, { "R", "first raid" },
	{ "N", "three raid nights" }, { "G", "raid regular" }, { "P", "a profession at 300" }, { "B", "gave 3 items to the guild bank" },
	{ "C", "made a craft the guild needed" }, { "O", "filled in My goals" },
}
local KIN_LETTERS = "TEVRNGPBCO"
local KIN_HOW = { g = true, t = true, s = true, f = true }

local function B36(value) return value and U.Base36(value) or "" end
local function From36(text)
	local value = text ~= "" and tonumber(text, 36) or nil
	return value and value > 0 and value or nil
end

local function KinLine(item)
	local ticks = {}
	for index = 1, #KIN_LETTERS do
		local letter = KIN_LETTERS:sub(index, index)
		if item.ticks and item.ticks[letter] then ticks[#ticks + 1] = letter .. U.Base36(item.ticks[letter]) end
	end
	return table.concat({ P.Esc(item.name), B36(item.joined), item.joined and item.how or "", item.rankAt and P.Esc(item.rank) or "", B36(item.rankAt),
		B36(item.welcomedAt), item.welcomedAt and item.welcomedBy and P.Esc(item.welcomedBy) or "", table.concat(ticks) }, ":")
end

-- 0.36.0 : who invited the member and the latest rank changes an officer was named for, in a field of their own
-- ("x", which 0.34 and 0.35 pass over) : name:inviter:changes, a change being at+up+rank+by, changes joined by "*".
local function KinExtra(item)
	local changes = {}
	for index, change in ipairs(item.changes or {}) do
		if index > Paths.KIN_CHANGES then break end
		changes[#changes + 1] = table.concat({ B36(change.at), change.up and "1" or "0", P.Esc(change.to or ""), P.Esc(change.by or "") }, "+")
	end
	if not item.invitedBy and #changes == 0 then return nil end
	return table.concat({ P.Esc(item.name), P.Esc(item.invitedBy or ""), table.concat(changes, "*") }, ":")
end

local function EncodeKin(fields)
	local lines, extras = {}, {}
	for _, item in ipairs(fields.members or {}) do
		lines[#lines + 1] = KinLine(item)
		extras[#extras + 1] = KinExtra(item)
	end
	local packed = { { "t", U.Base36(fields.t) }, { "n", fields.n }, { "m", table.concat(lines, ","), true } }
	if #extras > 0 then packed[#packed + 1] = { "x", table.concat(extras, ","), true } end
	return Sheets.Pack(packed)
end

local function DecodeKin(text)
	local raw = Sheets.Unpack(text)
	local t, n = tonumber(raw.t or "", 36), tonumber(raw.n or "")
	if not t or not n or n < 1 or n > Paths.KIN_MOST_SHEETS then return nil end
	local fields = { t = t, n = n, members = {} }
	for _, line in ipairs(U.Split(raw.m or "", ",")) do
		local part = U.Split(line, ":")
		local name = #part == 8 and U.Clean(P.Unesc(part[1]), 48) or ""
		if name ~= "" then
			local item = { name = name, joined = From36(part[2]), rankAt = From36(part[5]), welcomedAt = From36(part[6]), ticks = {} }
			item.how = item.joined and KIN_HOW[part[3]] and part[3] or nil
			if not item.how then item.joined = nil end
			item.rank = item.rankAt and U.Clean(P.Unesc(part[4]), 32) or nil
			if item.rank == "" then item.rank, item.rankAt = nil, nil end
			item.welcomedBy = item.welcomedAt and part[7] ~= "" and U.Clean(P.Unesc(part[7]), 48) or nil
			for letter, value in part[8]:gmatch("([A-Z])([0-9a-z]+)") do
				if KIN_LETTERS:find(letter, 1, true) then item.ticks[letter] = From36(value) end
			end
			fields.members[#fields.members + 1] = item
		end
	end
	-- 0.36.0 : the inviters and rank changes
	local byName = {}
	for _, item in ipairs(fields.members) do byName[item.name] = item end
	for _, line in ipairs(U.Split(raw.x or "", ",")) do
		local part = U.Split(line, ":")
		local item = #part == 3 and byName[U.Clean(P.Unesc(part[1]), 48)]
		if item then
			local inviter = U.Clean(P.Unesc(part[2]), 48)
			item.invitedBy = inviter ~= "" and inviter or nil
			item.changes = {}
			for _, text in ipairs(U.Split(part[3], "*")) do
				local bits = U.Split(text, "+")
				local at = #bits == 4 and From36(bits[1]) or nil
				local to = at and U.Clean(P.Unesc(bits[3]), 32) or ""
				if at and to ~= "" and #item.changes < Paths.KIN_CHANGES then
					local by = U.Clean(P.Unesc(bits[4]), 48)
					item.changes[#item.changes + 1] = { at = at, up = bits[2] == "1", to = to, by = by ~= "" and by or nil }
				end
			end
		end
	end
	return fields
end

local kinBook = Sheets.New({
	name = "pathkin", kind = "PK", scope = "D", word = true,
	editor = function(name, sheet, fields, id) return ns.Officers.IsOfficer(name) and type(id) == "string" and id:match("^kin%d$") ~= nil end,
	encode = EncodeKin, decode = DecodeKin, keep = 30 * DAY,
})
Paths.kin = kinBook

local kinRead -- folded name -> item, from the newest whole import ; built when first asked for

local function Kin()
	if kinRead then return kinRead end
	kinRead = { map = {} }
	local newest
	for _, sheet in ipairs(kinBook:List()) do
		if not newest or sheet.fields.t > newest.fields.t then newest = sheet end
	end
	if newest then
		kinRead.t, kinRead.by, kinRead.parts, kinRead.of = newest.fields.t, newest.by, 0, newest.fields.n
		for _, sheet in ipairs(kinBook:List()) do
			if sheet.fields.t == newest.fields.t then
				kinRead.parts = kinRead.parts + 1
				for _, item in ipairs(sheet.fields.members) do kinRead.map[U.Fold(item.name)] = item end
			end
		end
	end
	return kinRead
end

-- What KinFolk recorded of a member, as imported : { name, joined, how, rank, rankAt, welcomedAt, welcomedBy, ticks },
-- or nil.
function Paths.KinOf(name)
	return Kin().map[U.Fold(name or "")]
end

-- The import as it stands : { at, by, members, parts, of } or nil when there was none.
function Paths.KinImport()
	local read = Kin()
	if not read.t then return nil end
	local count = 0
	for _ in pairs(read.map) do count = count + 1 end
	return { at = read.t, by = read.by, members = count, parts = read.parts, of = read.of }
end

-- Officers, with KinFolk installed : read what it recorded and send it to the guild. Returns a summary
-- { members, joined, welcomed, ticks, sheets } or nil and why.
function Paths.ImportKinFolk()
	if not ns.Officers.Am() then return nil, "Only officers can import from KinFolk." end
	local list, why = ns.Bridges.KinFolkMembers()
	if not list then return nil, why end
	if #list == 0 then return nil, "KinFolk has nothing about anyone in the roster now." end
	local stamp = ns.Now()
	local sheets, current, size = {}, {}, 0
	for _, item in ipairs(list) do
		local length = #KinLine(item) + #(KinExtra(item) or "") + 2
		if size + length > Paths.KIN_SHEET_TEXT and #current > 0 then
			sheets[#sheets + 1] = current
			current, size = {}, 0
		end
		current[#current + 1] = item
		size = size + length
	end
	sheets[#sheets + 1] = current
	if #sheets > Paths.KIN_MOST_SHEETS then return nil, "KinFolk holds more than Dawnwatch can send at once (" .. #list .. " members)." end
	for index, members in ipairs(sheets) do
		local ok, failed = kinBook:Write("kin" .. index, { t = stamp, n = #sheets, members = members })
		if not ok then return nil, failed or "The guild's channel would not take it." end
	end
	for index = #sheets + 1, Paths.KIN_MOST_SHEETS do
		if kinBook:Get("kin" .. index) then kinBook:Delete("kin" .. index) end
	end
	kinRead = nil
	local summary = { members = #list, joined = 0, invited = 0, welcomed = 0, ticks = 0, sheets = #sheets }
	for _, item in ipairs(list) do
		if item.joined then summary.joined = summary.joined + 1 end
		if item.invitedBy then summary.invited = summary.invited + 1 end
		if item.welcomedAt then summary.welcomed = summary.welcomed + 1 end
		for _ in pairs(item.ticks) do summary.ticks = summary.ticks + 1 end
	end
	ns.Fire("PATHS_CHANGED", "kin")
	-- this computer's own history takes KinFolk's record again (an officer imports when there is more of it)
	if ns.History then ns.History.FromKinFolk() end
	return summary
end

-- What an import sent, in words.
function Paths.ImportWords(summary)
	return "Imported " .. summary.members .. " members: " .. summary.joined .. " join dates, " .. (summary.invited or 0) .. " inviters, "
		.. summary.welcomed .. " welcomes, " .. summary.ticks .. " path steps; sent to the guild in " .. summary.sheets .. (summary.sheets == 1 and " part." or " parts.")
end

------------------------------------------------------------------------------------------------------------
-- Since when a member has been seen at their rank (this computer's own sight)

local seen -- name -> { rank = folded rank, at } (Store.GuildPart)

local function Seen()
	seen = seen or Store.GuildPart("paths_seen") or {}
	return seen
end

local function Watch()
	local book = Store.GuildPart("paths_seen")
	if not book then return end
	seen = book
	local now = ns.Now()
	for _, member in ipairs(ns.Roster.List()) do
		local rank = U.Fold(member.rank or "")
		local had = book[member.name]
		if rank ~= "" and (not had or had.rank ~= rank) and (member.online or member.name == ns.Me()) then
			book[member.name] = { rank = rank, at = now }
		end
	end
	-- whoever left the roster is forgotten after three months
	for name, entry in pairs(book) do
		if type(entry) ~= "table" or type(entry.at) ~= "number" then
			book[name] = nil
		elseif not ns.Roster.Get(name) and now - entry.at > 90 * DAY then
			book[name] = nil
		end
	end
end

-- When the member joined, as far as anything says : the earliest of KinFolk's record (imported, 0.34.0 ; not a date
-- KinFolk only knows as "already there"), an officer's recognised date and a join in this computer's guild news
-- (the game's guild log, its chat line, the roster). Then how it is known : "kinfolk", "officer" or "news".
function Paths.JoinedAt(name)
	local at, how = nil, nil
	local function Earlier(when, kind)
		if type(when) == "number" and when > 0 and (not at or when < at) then at, how = when, kind end
	end
	local kin = Paths.KinOf(name)
	if kin and kin.joined and kin.how ~= "f" then Earlier(kin.joined, "kinfolk") end
	local said = Paths.FactsOf(name).F
	if said then Earlier(said.value, "officer") end
	Earlier(ns.News and ns.News.Joined(name), "news")
	-- 0.36.0 : the guild's history kept on this computer (the game's guild log, KinFolk here)
	if ns.History then
		local first, from = ns.History.FirstJoined(name)
		Earlier(first, from)
	end
	return at, how
end

-- When the member's time in the guild counts from : the earliest of this computer's first sight of them online at
-- their rank, an officer's recognised date, KinFolk's record (0.34.0 ; "kinfolk", or "kinfolk-by" for a member
-- KinFolk found already there : in the guild by then at the latest) and a join in this computer's guild news.
-- Then how it is known : "seen", "officer", "kinfolk", "kinfolk-by" or "news".
function Paths.Since(name)
	local member = ns.Roster.Get(name)
	local entry = Seen()[member and member.name or name]
	local at, how = nil, nil
	if entry and member and entry.rank == U.Fold(member.rank or "") then at, how = entry.at, "seen" end
	local joined, from = Paths.JoinedAt(name)
	if joined and (not at or joined < at) then at, how = joined, from end
	local kin = Paths.KinOf(name)
	if kin and kin.joined and kin.how == "f" and (not at or kin.joined < at) then at, how = kin.joined, "kinfolk-by" end
	return at, how
end

-- How Since's answer reads : "seen since 8 Dec", "joined 5 Nov (KinFolk's record)" ...
function Paths.SinceWords(name, at, how)
	if how == "officer" then
		local said = Paths.FactsOf(name).F
		return "since " .. Paths.Day(at) .. ", recognised by " .. (said and said.by or "an officer")
	elseif how == "kinfolk" then
		return "joined " .. Paths.Day(at) .. " (KinFolk's record)"
	elseif how == "kinfolk-by" then
		return "in the guild by " .. Paths.Day(at) .. " (KinFolk's record)"
	elseif how == "news" then
		return "joined " .. Paths.Day(at) .. " (guild news)"
	elseif how == "log" then
		return "joined " .. Paths.Day(at) .. " (the guild log)"
	end
	return "seen since " .. Paths.Day(at)
end

-- What KinFolk recorded of a member besides the join, in words for the officers : { "welcomed by X, 6 Nov",
-- "Guardsman since 20 Nov", "first raid 6 Dec", ... } (the rank only while they still hold it).
function Paths.KinWords(name)
	local kin = Paths.KinOf(name)
	local out = {}
	if not kin then return out end
	if kin.welcomedAt then out[#out + 1] = "welcomed" .. (kin.welcomedBy and (" by " .. kin.welcomedBy) or "") .. ", " .. Paths.Day(kin.welcomedAt) end
	local member = ns.Roster.Get(name)
	if kin.rankAt and member and U.Fold(kin.rank or "") == U.Fold(member.rank or "") then out[#out + 1] = member.rank .. " since " .. Paths.Day(kin.rankAt) end
	for _, step in ipairs(Paths.KIN_STEPS) do
		if kin.ticks[step[1]] then out[#out + 1] = step[2] .. ", " .. Paths.Day(kin.ticks[step[1]]) end
	end
	return out
end

------------------------------------------------------------------------------------------------------------
-- Guild anniversaries (0.34.0) : a whole number of months since a member joined (Paths.JoinedAt), on the day of the
-- month they joined (the month's last day when it is shorter), at 1, 3 and 6 months and then every year.

local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local function DaysIn(year, month)
	if month == 2 and year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) then return 29 end
	return MONTH_DAYS[month]
end

-- The whole months between the join and that day, if that day is a monthly anniversary of it ; else nil.
function Paths.MonthsOn(joined, at)
	local from, to = Compat.DateParts(joined), Compat.DateParts(at)
	if not from or not to then return nil end
	local months = (to.year - from.year) * 12 + (to.month - from.month)
	if months < 1 or to.day ~= math.min(from.day, DaysIn(to.year, to.month)) then return nil end
	return months
end

local function Celebrated(months)
	return months == 1 or months == 3 or months == 6 or (months >= 12 and months % 12 == 0)
end

-- Today's guild anniversaries among the roster : { { name, months, joined }, ... }, the longest first.
function Paths.Anniversaries(at)
	at = at or ns.Now()
	local out = {}
	for _, member in ipairs(ns.Roster.List()) do
		local joined = Paths.JoinedAt(member.name)
		local months = joined and Paths.MonthsOn(joined, at)
		if months and Celebrated(months) then out[#out + 1] = { name = member.name, months = months, joined = joined } end
	end
	table.sort(out, function(a, b)
		if a.months ~= b.months then return a.months > b.months end
		return a.name < b.name
	end)
	return out
end

-- "1 month", "3 months", "1 year", "2 years"
function Paths.MonthsText(months)
	if months >= 12 and months % 12 == 0 then
		local years = months / 12
		return years == 1 and "1 year" or (years .. " years")
	end
	return months == 1 and "1 month" or (months .. " months")
end

------------------------------------------------------------------------------------------------------------
-- A member's progress

-- "8 Dec" by the computer's clock (a realm time ; the two differ by hours at most, and a day is what counts here)
local function Day(at)
	local parts = Compat.DateParts(at)
	if not parts then return "a while ago" end
	local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
	return parts.day .. " " .. months[parts.month]
end
Paths.Day = Day

-- One thing a step asks, for that member : "yes", "no" or "unknown", and the evidence in words.
function Paths.Check(letter, name, qualifyingPatrols)
	local member = ns.Roster.Get(name)
	local said = Paths.FactsOf(name)
	if letter == "F" then
		local since, how = Paths.Since(name)
		if not since then return "unknown", "not seen online at this rank yet" end
		local due = since + FORTNIGHT
		local whence = Paths.SinceWords(name, since, how)
		if ns.Now() >= due then return "yes", whence end
		local days = math.ceil((due - ns.Now()) / DAY)
		return "no", whence .. "; two weeks on " .. Day(due) .. " (" .. days .. (days == 1 and " day)" or " days)")
	elseif letter == "I" then
		if ns.Roster.HasDawnwatch(name) then return "yes", name == ns.Me() and "this is Dawnwatch" or "heard from it lately" end
		if said.I and said.I.value == 1 then return "yes", "confirmed by " .. said.I.by end
		return "unknown", "unconfirmed: not heard from in two weeks"
	elseif letter == "H" or letter == "R" then
		local fact = said[letter]
		if fact and fact.value == 1 then return "yes", "said by " .. fact.by .. ", " .. Day(fact.at) end
		if fact then return "no", "not yet, said " .. fact.by .. ", " .. Day(fact.at) end
		return "no", "no officer has said yet"
	elseif letter == "L" then
		local level = member and member.level or 0
		if level >= Config.MAX_LEVEL then return "yes", "level " .. level end
		return "no", level > 0 and ("level " .. level) or "level not known"
	elseif letter == "O" then
		local count = qualifyingPatrols or (ns.Patrols and ns.Patrols.PromotionCredit(name)) or 0
		return count >= 2 and "yes" or "no", math.min(count, 2) .. " of 2 Overlord objectives approved"
	elseif letter == "P" then
		local profile = ns.Roster.Profile(name)
		if type(profile) == "table" and profile.pvpmain then return "yes", "says so on My Profile" end
		if name == ns.Me() and not Store.Setting("shareProfile") then return "unknown", "your profile is not shared (My Profile)" end
		-- a hello without the profile reads the same as one with nothing ticked
		return "no", "not said on a shared My Profile"
	end
	return "unknown", ""
end

-- { member, rank, position, steps = { { to, position, needs, checks = { { letter, state, text } }, ready } }, ready }
-- for a roster member, or nil.
function Paths.Progress(name)
	local member = ns.Roster.Get(name)
	if not member then return nil end
	local ranks = Paths.Ranks()
	local out = { member = member, rank = member.rank, position = Paths.PositionOf(member.rank, ranks) or member.rankIndex, steps = {} }
	if ns.Patrols then out.qualifyingPatrols, out.starterPatrols = ns.Patrols.PromotionCredit(member.name) end
	for _, step in ipairs(Paths.StepsFrom(member.rank, ranks)) do
		-- a step that asks nothing is the officers' choice alone : never marked ready by itself
		local item = { to = step.to, position = step.position, needs = step.needs, checks = {}, ready = step.needs ~= "" }
		for index = 1, #step.needs do
			local letter = step.needs:sub(index, index)
			local state, text = Paths.Check(letter, member.name, out.qualifyingPatrols)
			item.checks[#item.checks + 1] = { letter = letter, state = state, text = text }
			if state ~= "yes" then item.ready = false end
		end
		out.steps[#out.steps + 1] = item
		if item.ready then out.ready = item end
	end
	return out
end

-- The first step a member is ready for (their next rank's name), or nil. Never changes a rank.
function Paths.Eligible(name)
	local progress = Paths.Progress(name)
	return progress and progress.ready and progress.ready.to or nil
end

------------------------------------------------------------------------------------------------------------
-- Requests : a member asks the officers for a review

-- `to` (0.40.0) : the rank asked for, one step out of `rank` on the guild's paths ; a request from 0.39 and before
-- has none (a review of the member's path).
local requests = ns.Ledger.New({
	name = "promotions", kind = "PN", scope = "J",
	fields = { { "rank", P.Text(32), P.REQUIRED }, { "note", P.Text(80) }, { "to", P.Text(32) } },
	closed = { "D", "X" },                     -- promoted ; withdrawn (or done with after a no)
	life = Config.PROMOTION_LIFE, keep = Config.PROMOTION_KEEP, maxOwn = 1,
	answer = { kind = "PD", fields = { { "verdict", P.Enum(nil, "P", "N"), P.REQUIRED }, { "word", P.Text(60) } },
		accept = function(sender) return ns.Officers.IsOfficer(sender), "not an officer" end },
})
Paths.requests = requests

-- The officers' newest answer to a request, or nil.
local function Verdict(record)
	local newest
	for _, answer in ipairs(requests:Answers(record)) do
		if ns.Officers.IsOfficer(answer.who) and (not newest or answer.rev > newest.rev) then newest = answer end
	end
	return newest
end
Paths.Verdict = Verdict

-- Has the member risen above the rank they asked from ?
local function Risen(record)
	local member = ns.Roster.Get(record.owner)
	if not member then return false end
	local was = Paths.PositionOf(record.rank)
	local now = Paths.PositionOf(member.rank) or member.rankIndex
	return was ~= nil and now ~= nil and now < was
end

-- "promoted", "denied", "withdrawn", "expired" or "open" ; the officers' answer too.
function Paths.StateOf(record)
	local verdict = Verdict(record)
	if record.status == "D" or Risen(record) or (verdict and verdict.verdict == "P") then return "promoted", verdict end
	if verdict and verdict.verdict == "N" then return "denied", verdict end
	if record.status == "X" then return "withdrawn" end
	if not requests:IsOpen(record) then return "expired" end
	return "open"
end

-- The player's newest request (open or not), or nil.
function Paths.MyRequest()
	local mine
	for _, record in ipairs(requests:List(nil, true)) do
		if requests:IsMine(record) and (not mine or record.created > mine.created) then mine = record end
	end
	return mine
end

-- A member's open request, or nil.
function Paths.RequestOf(name)
	local wanted = U.Fold(name or "")
	for _, record in ipairs(requests:List()) do
		if U.Fold(record.owner) == wanted and Paths.StateOf(record) == "open" then return record end
	end
	return nil
end

-- The rank a request asks for (0.40.0) : its `to` while that is still one step out of the rank it was asked from on
-- the guild's paths, else nil (a request of 0.39 or before : a review ; or the paths changed since).
function Paths.Asked(record)
	local to = type(record) == "table" and record.to
	if type(to) ~= "string" or to == "" then return nil end
	for _, step in ipairs(Paths.StepsFrom(record.rank)) do
		if U.Fold(step.to) == U.Fold(to) then return step.to end
	end
	return nil
end

-- May the player ask for that rank (0.40.0 : only a step out of their own rank, the next rank on their path ; with
-- no rank named, their rank must lead to one only), and if not, why. Third : the rank the request would ask for.
function Paths.CanAsk(to)
	if not ns.Guild() then return false, "You are not in a guild." end
	local member = ns.Roster.Get(ns.Me())
	if not member then return false, "The guild's roster has not loaded yet." end
	local steps = Paths.StepsFrom(member.rank)
	if #steps == 0 then return false, "Your rank has no step after it on the guild's paths: what comes next is the leaders' choice." end
	local names = {}
	for _, step in ipairs(steps) do names[#names + 1] = step.to end
	local target
	if to == nil then
		if #steps > 1 then return false, member.rank .. " leads to " .. Paths.Either(names) .. ": pick the rank you want to ask for." end
		target = steps[1].to
	else
		local relation, route = Paths.Relation(to)
		if relation == "next" then
			target = Paths.Ranks()[Paths.PositionOf(to)]
		elseif relation == "mine" then
			return false, "You are " .. member.rank .. " already."
		elseif relation == "below" then
			return false, to .. " is below your rank."
		elseif relation == "later" then
			return false, "You can ask only for the next rank on your path: " .. route[1] .. " comes before " .. route[#route] .. "."
		elseif relation == "appointed" then
			return false, to .. " is appointed by the guild's leaders: nobody asks for it."
		elseif relation == "apart" then
			return false, to .. " is not on your path: " .. member.rank .. " leads to " .. Paths.Either(names) .. "."
		else
			return false, "The guild has no rank called " .. tostring(to) .. "."
		end
	end
	local mine = Paths.MyRequest()
	if mine then
		local state, verdict = Paths.StateOf(mine)
		if state == "open" then return false, "Your request is with the officers." end
		if verdict and ns.Now() - (verdict.at or 0) < Config.PROMOTION_PAUSE then
			return false, "An officer answered just now: you can ask again in a few minutes."
		end
	end
	return true, nil, target
end

-- Notify an officer : ask for a rank (one step out of the player's own ; nil when their rank leads to one only).
-- Returns the request's id, or nil and why.
function Paths.Ask(note, to)
	local can, why, target = Paths.CanAsk(to)
	if not can then return nil, why end
	-- an answered request still open (a no) is closed first : one open request each
	local mine = Paths.MyRequest()
	if mine and requests:IsOpen(mine) then requests:Close(mine.id, "X") end
	return requests:Create({ rank = ns.Roster.Get(ns.Me()).rank, note = U.Clean(note or "", 80), to = target })
end

function Paths.Withdraw()
	local mine = Paths.MyRequest()
	if not mine or Paths.StateOf(mine) ~= "open" then return false, "You have no open request." end
	return requests:Close(mine.id, "X")
end

-- An officer's no. It changes no rank.
function Paths.Deny(id, word)
	if not ns.Officers.Am() then return false, "Only officers can answer a request." end
	local record = requests:Get(id)
	if not record then return false, "That request is gone." end
	if Paths.StateOf(record) ~= "open" then return false, "That request is answered already." end
	return requests:Answer(id, { verdict = "N", word = U.Clean(word or "", 60) })
end

-- Open requests no officer has answered : for officers, else 0.
function Paths.Waiting()
	if not ns.Officers.Am() then return 0 end
	local count = 0
	for _, record in ipairs(requests:List()) do
		if Paths.StateOf(record) == "open" then count = count + 1 end
	end
	return count
end

-- The officers' list : open requests first (oldest first), then members ready for a step who did not ask, then
-- (everyone) the rest whose rank has a step out of it. { { name, record, ready, kind = "asked" | "ready" | "path" } }
function Paths.Inbox(everyone)
	local out, listed = {}, {}
	local open = {}
	for _, record in ipairs(requests:List()) do
		if Paths.StateOf(record) == "open" and ns.Roster.Get(record.owner) then open[#open + 1] = record end
	end
	table.sort(open, function(a, b) return a.created < b.created end)
	for _, record in ipairs(open) do
		if not listed[record.owner] then
			listed[record.owner] = true
			out[#out + 1] = { name = record.owner, record = record, ready = Paths.Eligible(record.owner), to = Paths.Asked(record), kind = "asked" }
		end
	end
	local ready, rest = {}, {}
	local ranks = Paths.Ranks()
	for _, member in ipairs(ns.Roster.List()) do
		if not listed[member.name] then
			local to = Paths.Eligible(member.name)
			if to then
				ready[#ready + 1] = { name = member.name, ready = to, kind = "ready" }
			elseif everyone and #Paths.StepsFrom(member.rank, ranks) > 0 then
				rest[#rest + 1] = { name = member.name, kind = "path" }
			end
		end
	end
	local function ByName(a, b) return a.name < b.name end
	table.sort(ready, ByName)
	table.sort(rest, ByName)
	for _, item in ipairs(ready) do out[#out + 1] = item end
	for _, item in ipairs(rest) do out[#out + 1] = item end
	return out
end

------------------------------------------------------------------------------------------------------------
-- Promote : the game's /gpromote, one rank a click (UI\GameButton.lua runs it)

-- What an officer's Promote would do for that member and that rank : ok, or false and why ; then how many clicks
-- (ranks) it takes.
function Paths.CanPromote(name, to)
	if not ns.Officers.Am() then return false, "Only officers promote from Dawnwatch." end
	if Compat.CanPromote() == false then return false, "Your rank cannot promote in the game (the guild's rank settings)." end
	local member = ns.Roster.Get(name)
	if not member then return false, "Nobody of that name is in the roster." end
	if member.name == ns.Me() then return false, "Not yourself." end
	local ranks = Paths.Ranks()
	local from, target = Paths.PositionOf(member.rank, ranks) or member.rankIndex, Paths.PositionOf(to, ranks)
	if not target then return false, "The game has no rank called " .. tostring(to) .. "." end
	if target >= from then return false, member.name .. " is " .. member.rank .. " already." end
	local mine = ns.Roster.Get(ns.Me())
	local own = mine and (Paths.PositionOf(mine.rank, ranks) or mine.rankIndex)
	if not own or target <= own then return false, "The game only lets you promote to a rank below your own." end
	-- a step of two ranks or more, begun : the rank between is passed on the way (Crimson Guard to Dawn Rider
	-- goes through Crimson Templar), and what the step asks was met when it began
	local going = Paths.Promoting(member.name)
	if going and going.target == target then
		if going.state == "waiting" then return false, "Waiting for the roster to show the last click.", from - target end
		if going.state == "unconfirmed" then return false, "The roster has not shown the last click yet: look in the game's guild window.", from - target end
		if going.state == "moved" then return true, nil, from - target end
	end
	local progress = Paths.Progress(member.name)
	local step
	for _, item in ipairs(progress and progress.steps or {}) do
		if item.position == target then step = item end
	end
	if not step then return false, member.rank .. " does not lead to " .. ranks[target] .. " on the guild's paths." end
	if not step.ready and step.needs ~= "" then return false, member.name .. " does not meet everything " .. ranks[target] .. " asks yet." end
	return true, nil, from - target
end

local promoting -- { who, from, target, clicked, state = "waiting" | "unconfirmed" | "moved" | "promoted" }

function Paths.Promoting(name)
	if promoting and (not name or U.Fold(promoting.who) == U.Fold(name)) then return promoting end
	return nil
end

-- The game's slash command the secure button runs for one rank up.
function Paths.PromoteMacro(name)
	return "/gpromote " .. name
end

local function Settle()
	-- told once : the roster is read again and again after it (0.48.1)
	if not promoting or promoting.state == "promoted" then return end
	local member = ns.Roster.Get(promoting.who)
	if not member then return end
	local now = Paths.PositionOf(member.rank) or member.rankIndex
	if now == promoting.target then
		promoting.state = "promoted"
		-- their request, if they asked, is answered for the guild's records (the roster shows them risen already)
		for _, record in ipairs(requests:List()) do
			if record.owner == member.name and not Verdict(record) then requests:Answer(record.id, { verdict = "P", word = "" }) end
		end
		ns.Notify("asks", member.name .. " is " .. member.rank .. " now, as the guild's roster shows.")
		ns.Fire("PATHS_CHANGED", "promoted", member.name)
	elseif now < promoting.from and now > promoting.target then
		-- one rank of a longer step : the next click is the officer's
		promoting.state, promoting.from = "moved", now
		ns.Fire("PATHS_CHANGED", "moved", member.name)
	end
end

-- The officer clicked Promote : the game was asked to move them up one rank. Promoted is said only when the
-- roster shows it ; after 20 seconds without it the result is unconfirmed, and the roster is watched two more
-- minutes without asking the game again.
function Paths.Clicked(name, to)
	local member = ns.Roster.Get(name)
	if not member then return end
	local from = Paths.PositionOf(member.rank) or member.rankIndex
	local target = Paths.PositionOf(to)
	if not target then return end
	promoting = { who = member.name, from = from, target = target, to = to, clicked = ns.Uptime(), state = "waiting" }
	local mine = promoting
	ns.After(2, Compat.RequestRoster)
	ns.After(Config.PROMOTE_WAIT, function()
		if promoting ~= mine or mine.state ~= "waiting" then return end
		-- a step of two ranks that moved one in time stays "moved" (Settle) ; this is the case where nothing showed
		mine.state = "unconfirmed"
		Compat.RequestRoster()
		ns.Fire("PATHS_CHANGED", "unconfirmed", mine.who)
	end)
	ns.After(Config.PROMOTE_WAIT + Config.PROMOTE_WATCH, function()
		if promoting == mine and mine.state ~= "promoted" then
			promoting = nil
			ns.Fire("PATHS_CHANGED", "watched", mine.who)
		end
	end)
	ns.Fire("PATHS_CHANGED", "clicked", member.name)
end

------------------------------------------------------------------------------------------------------------
-- On the bell, for officers (Settings, Notices : Of promotion requests)

local function Words(count) return count .. (count == 1 and " promotion request waits" or " promotion requests wait") end

local function Recount()
	local Notices = ns.Notices
	if not Notices or not Notices.Get("promotions") then return end
	local count = Paths.Waiting()
	if count == 0 or not Store.Setting("remindPromotions") then Notices.Remove("promotions") else Notices.Reword("promotions", Words(count)) end
end

local function Remind(id)
	local record = requests:Get(id)
	if not record or requests:IsMine(record) or not Store.Setting("remindPromotions") or not ns.Officers.Am() or not ns.Notices then return end
	local count = Paths.Waiting()
	if count == 0 then return end
	ns.Notices.Tell({ key = "promotions", kind = "promotions", text = Words(count), open = function() ns.Hub.Open("promotions") end }, "promotions")
end

-- The player's own request closes when the roster shows them risen, whoever promoted them and however.
local function Done()
	for _, record in ipairs(requests:List()) do
		if requests:IsMine(record) and Risen(record) then
			requests:Close(record.id, "D")
			local member = ns.Roster.Get(record.owner)
			ns.Notify("asks", "You are " .. (member and member.rank or "promoted") .. " now, as the guild's roster shows: your request for a review is done.  /dw paths")
		end
	end
end

function Paths.Login()
	ns.Listen("PATHFACTS_CHANGED", function()
		judged = nil
		ns.Fire("PATHS_CHANGED", "facts")
	end)
	ns.Listen("PATHRULES_CHANGED", function() ns.Fire("PATHS_CHANGED", "rules") end)
	ns.Listen("PATHKIN_CHANGED", function()
		kinRead = nil
		ns.Fire("PATHS_CHANGED", "kin")
	end)
	ns.Listen("PROMOTIONS_CHANGED", function()
		Recount()
		ns.Fire("PATHS_CHANGED", "requests")
	end)
	ns.Listen("PROMOTIONS_NEW", Remind)
	ns.Listen("PROMOTIONS_ANSWERED", function(id, who)
		local record = requests:Get(id)
		if not record then return end
		local state, verdict = Paths.StateOf(record)
		if verdict and verdict.who == who then
			if state == "denied" then
				ns.Notify("asks", who .. " looked at your promotion request and did not promote you this time"
					.. (verdict.word ~= "" and (" (\"" .. verdict.word .. "\")") or "") .. ".  /dw paths")
			end -- promoted : said when the roster shows it (Done)
		end
	end)
	ns.OnEvent("GUILD_RANKS_UPDATE", function()
		ranksRead = nil
		ns.Fire("PATHS_CHANGED", "ranks")
	end)
	ns.Listen("ROSTER_CHANGED", function()
		Watch()
		Done()
		Settle()
		Recount()
		ns.Fire("PATHS_CHANGED", "roster")
	end)
	ns.Listen("GUILD_CHANGED", function()
		seen, judged, promoting, ranksRead, kinRead = nil, nil, nil, nil, nil
	end)
end

-- "paths: Crimson Dawn's defaults, 4 steps ; requests: 1 open ; promote in the game: yes ; from KinFolk: 138 members ..."
function Paths.Describe()
	local fields, by = Paths.Rules()
	local open = 0
	for _, record in ipairs(requests:List()) do
		if Paths.StateOf(record) == "open" then open = open + 1 end
	end
	local can = Compat.CanPromote()
	local kin = Paths.KinImport()
	return (by and ("set by " .. by) or "the defaults") .. ", " .. #(fields.steps or {}) .. " steps; requests: "
		.. open .. " open; promote in the game: " .. (can == nil and "the game does not say" or (can and "yes" or "no"))
		.. "; from KinFolk: " .. (kin and (kin.members .. " members, imported by " .. tostring(kin.by) .. " on " .. Day(kin.at)
			.. (kin.parts < kin.of and (" (" .. kin.parts .. " of " .. kin.of .. " parts here)") or "")) or "nothing imported")
end
