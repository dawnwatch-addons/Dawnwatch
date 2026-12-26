-- Dawnwatch: levelling speedruns by time played (0.43.0). The user, 2026-12-19 : "speedrunning leaderboards based on
-- user's /played".
--
-- The game tells an addon the time played when asked (RequestTimePlayed -> TIME_PLAYED_MSG : the total, and the time
-- at this level). total - time at this level is the time played when the level was reached : exact, whenever it is
-- read at that level. Dawnwatch asks after login and after every level up ; the game's own chat line ("Total time
-- played") is kept out of the chat only for the answers Dawnwatch asked for (the chat windows stop listening for that
-- one answer). A /played the player types shows as always.
--
-- A level reached before Dawnwatch watched has no time : the character is on the boards from the first level it was
-- seen at ("seen from level N"), never with a guess. Shared only with "Share my levelling times" (off until ticked),
-- beside the hello (message TP) : the level, the total, and the times at 10, 20, ... 60 and at the first level seen.
-- Officers may start a season (message SN) : its boards hold the characters Dawnwatch first saw at level 1 or 2 within
-- it, fresh runs only.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Speedrun = ns.Part("Speedrun")

Speedrun.MILESTONES = { 10, 20, 30, 40, 50, 60 }
Speedrun.NOW_DAYS = 14    -- "levelling now" : heard from within this many days, and below the top level
Speedrun.FRESH_LEVEL = 2  -- a run counts for a season when it was first seen at this level or lower

-- the level, the total, the times reached "10:7200,20:30000" and the moment it was first seen at level 1 or 2
P.Define("TP", { { "lv", P.Int(1, 99), P.REQUIRED }, { "total", P.Int(0), P.REQUIRED }, { "splits", P.Body(120) }, { "born", P.Int(0) } })
-- an officer's season : changed when rev is newer ; to = 0 while it runs
P.Define("SN", { { "rev", P.Int(1), P.REQUIRED }, { "name", P.Text(30) }, { "from", P.Int(0) }, { "to", P.Int(0) } })

local runs        -- what guildmates told : { [name] = { level, total, splits = { [level] = seconds }, born, at } }
local season      -- the guild's season as the officers set it : { rev, name, from, to, by }

local function Mine()
	local own = Store.CharPart("played")
	if type(own.splits) ~= "table" then own.splits = {} end
	return own
end

------------------------------------------------------------------------------------------------------------
-- Asking the game

local asking, hidden, levelSeen = false, {}, nil

-- The chat windows stop listening for the one answer Dawnwatch asked for, and listen again right after it.
local function Quiet()
	for index = 1, (tonumber(NUM_CHAT_WINDOWS) or 10) do
		local frame = _G["ChatFrame" .. index]
		if frame and frame.IsEventRegistered and Try(frame.IsEventRegistered, frame, "TIME_PLAYED_MSG") then
			Try(frame.UnregisterEvent, frame, "TIME_PLAYED_MSG")
			hidden[#hidden + 1] = frame
		end
	end
end

local function Loud()
	for _, frame in ipairs(hidden) do Try(frame.RegisterEvent, frame, "TIME_PLAYED_MSG") end
	hidden = {}
end

function Speedrun.Ask()
	if asking or type(RequestTimePlayed) ~= "function" then return false end
	asking = true
	Quiet()
	local ok = Try(RequestTimePlayed) ~= false
	Speedrun.asked = (Speedrun.asked or 0) + 1
	ns.After(10, function()
		-- no answer : the chat listens again all the same
		if asking then
			asking = false
			Loud()
		end
	end)
	return ok
end

local tellPlanned = false
local function TellSoon()
	if tellPlanned then return end
	tellPlanned = true
	ns.After(4, function()
		tellPlanned = false
		Speedrun.Tell()
	end)
end

-- The account's characters in this guild, each as last read : the boards show them beside the character played now
-- (0.46.0 ; before, only that one). Kept here only ; guildmates hear of each from itself.
local function Remember()
	local own, me = Mine(), ns.Me()
	if not runs or not me or not own.total or not own.level then return end
	local splits = {}
	for level, seconds in pairs(own.splits) do splits[level] = seconds end
	runs[me] = { level = own.level, total = own.total, splits = splits, born = own.born, at = own.at, first = own.first, mine = true }
end

-- What the game answered : the total and the time at this level, in seconds.
function Speedrun.Record(total, atLevel)
	total, atLevel = Plain(total), Plain(atLevel)
	if type(total) ~= "number" or type(atLevel) ~= "number" or total < 0 or atLevel < 0 or atLevel > total then return end
	local own = Mine()
	local level = math.max(Compat.Level() or 0, levelSeen or 0)
	if level < 1 then return end
	own.total, own.atLevel, own.level, own.at = math.floor(total), math.floor(atLevel), level, ns.Now()
	local reached = math.floor(total - atLevel)
	local changed = false
	if own.splits[level] == nil then
		own.splits[level], changed = reached, true
		if level == 1 then own.splits[1] = 0 end
	end
	if not own.first or level < own.first then own.first = level end
	if not own.born and level <= Speedrun.FRESH_LEVEL then own.born, changed = ns.Now(), true end
	Remember()
	if changed and Store.Setting("sharePlayed") then TellSoon() end
	ns.Fire("PLAYED_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- Telling and hearing

local function Encode(own)
	local parts, seen = {}, {}
	local function Add(level)
		local seconds = own.splits[level]
		if seconds and not seen[level] then
			seen[level] = true
			parts[#parts + 1] = level .. ":" .. math.floor(seconds)
		end
	end
	if own.first then Add(own.first) end
	for _, level in ipairs(Speedrun.MILESTONES) do Add(level) end
	return table.concat(parts, ",")
end

local function Decode(text, total)
	local splits, last = {}, -1
	for entry in tostring(text or ""):gmatch("[^,]+") do
		local level, seconds = entry:match("^(%d+):(%d+)$")
		level, seconds = tonumber(level), tonumber(seconds)
		if not level or level < 1 or level > 99 or seconds > total then return nil end
		splits[level] = seconds
	end
	-- times grow with the level
	local levels = {}
	for level in pairs(splits) do levels[#levels + 1] = level end
	table.sort(levels)
	for _, level in ipairs(levels) do
		if splits[level] < last then return nil end
		last = splits[level]
	end
	return splits
end

function Speedrun.Tell()
	if not Store.Setting("sharePlayed") or not ns.Guild() then return false end
	local own = Mine()
	if not own.total or not own.level then return false end
	return Comms.Send("TP", { lv = own.level, total = own.total, splits = Encode(own), born = own.born }, { prio = 3, key = "TP", unique = true })
end

Comms.On("TP", function(data, sender)
	if not runs then return end
	local splits = Decode(data.splits, data.total)
	if not splits then return end
	runs[sender] = { level = data.lv, total = data.total, splits = splits, born = data.born, at = ns.Now() }
	ns.Fire("PLAYED_CHANGED")
end)

local function AnnounceSeason(prio)
	if not season or not season.rev then return end
	Comms.Send("SN", { rev = season.rev, name = season.name or "", from = season.from or 0, to = season.to or 0 }, { prio = prio or 2, key = "SN", unique = true })
end

Comms.On("SN", function(data, sender)
	if not runs then return end
	if not ns.Officers.IsOfficer(sender) then return end
	if data.rev > ns.Now() + 180 then return end
	if season.rev and data.rev <= season.rev then return end
	season.rev, season.name, season.from, season.to, season.by = data.rev, data.name, data.from, data.to ~= 0 and data.to or nil, sender
	ns.Fire("PLAYED_CHANGED")
end)

-- a newcomer asks for the officers' settings : an officer repeats the season too
Comms.On("Q", function(data)
	if not data.scope:find("O", 1, true) or not season or not season.rev or not ns.Officers.Am() then return end
	ns.After(ns.Random(4, 18), function() AnnounceSeason(3) end)
end)

------------------------------------------------------------------------------------------------------------
-- Seasons

function Speedrun.Season()
	if not season or not season.rev or not season.from then return nil end
	return season
end

function Speedrun.StartSeason(name)
	if not ns.Officers.Am() then return nil, "Only officers start a season." end
	name = U.Clean(name or "", 30)
	if name == "" then name = "Season of " .. date("%B %Y") end
	local now = ns.Now()
	season.rev, season.name, season.from, season.to, season.by = now, name, now, nil, ns.Me()
	AnnounceSeason(2)
	ns.Fire("PLAYED_CHANGED")
	return true
end

function Speedrun.EndSeason()
	if not ns.Officers.Am() then return nil, "Only officers end a season." end
	if not Speedrun.Season() or season.to then return nil, "No season is running." end
	local now = math.max(ns.Now(), (season.rev or 0) + 1)
	season.rev, season.to, season.by = now, now, ns.Me()
	AnnounceSeason(2)
	ns.Fire("PLAYED_CHANGED")
	return true
end

------------------------------------------------------------------------------------------------------------
-- Boards

-- Every run known : guildmates' (those still in the roster) and the character's own. { name, class, level, total,
-- splits, born, at, own (this character), alt (another of the account's), first, hidden (not shared) }
function Speedrun.Runs()
	local out = {}
	for name, run in pairs(runs or {}) do
		local member = ns.Roster.Get(name)
		if member and name ~= ns.Me() then
			local first = run.first
			for level in pairs(run.splits) do first = math.min(first or level, level) end
			out[#out + 1] = { name = name, class = member.class, level = math.max(run.level, member.level or 0), total = run.total, splits = run.splits,
				born = run.born, at = run.at, first = first, alt = run.mine, hidden = run.mine and not Store.Setting("sharePlayed") or nil }
		end
	end
	local own = Mine()
	if own.total then
		out[#out + 1] = { name = ns.Me(), class = ns.MyClass(), level = own.level, total = own.total, splits = own.splits, born = own.born,
			at = own.at, own = true, first = own.first, hidden = not Store.Setting("sharePlayed") }
	end
	return out
end

local function InSeason(run, which)
	if not which then return true end
	return run.born ~= nil and run.born >= which.from and (not which.to or run.born <= which.to)
end

-- The board : kind "to10" ... "to60" (the time played when the level was reached, fastest first) or "now" (below the
-- top level, heard from lately : the time each level took since it was first seen, fastest first) or "all" (everyone,
-- the highest level first, then the least time : played when that level was reached, or in all when not known). class : a class
-- token or nil ; inSeason : only the season's fresh runs. Rows : { rank, name, class, seconds, level, first, own, hidden }.
function Speedrun.Board(kind, class, inSeason)
	local rows, which = {}, inSeason and Speedrun.Season() or nil
	if inSeason and not which then return rows end
	local target = tonumber((kind or ""):match("^to(%d+)$"))
	local now = ns.Now()
	for _, run in ipairs(Speedrun.Runs()) do
		if (not class or run.class == class) and InSeason(run, which) then
			if target and run.splits[target] then
				rows[#rows + 1] = { name = run.name, class = run.class, seconds = run.splits[target], level = run.level, first = run.first, own = run.own, alt = run.alt, hidden = run.hidden }
			elseif kind == "all" then
				local reached = run.splits[run.level]
				rows[#rows + 1] = { name = run.name, class = run.class, seconds = reached or run.total, level = run.level, first = run.first, own = run.own,
					alt = run.alt, hidden = run.hidden, reached = reached ~= nil, all = true }
			elseif kind == "now" and run.level < Config.MAX_LEVEL and now - (run.at or 0) < Speedrun.NOW_DAYS * 86400 and run.first and run.level > run.first then
				local pace = (run.total - (run.splits[run.first] or 0)) / (run.level - run.first)
				rows[#rows + 1] = { name = run.name, class = run.class, seconds = pace, level = run.level, first = run.first, own = run.own, alt = run.alt, hidden = run.hidden, pace = true }
			end
		end
	end
	table.sort(rows, function(a, b)
		if kind == "all" and a.level ~= b.level then return a.level > b.level end
		if a.seconds ~= b.seconds then return a.seconds < b.seconds end
		return a.name < b.name
	end)
	for index, row in ipairs(rows) do row.rank = index end
	return rows
end

-- "2 d 3 h", "5 h 12 m", "14 m"
function Speedrun.Duration(seconds)
	seconds = math.floor(tonumber(seconds) or 0)
	local days, hours, minutes = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if days > 0 then return days .. " d " .. hours .. " h" end
	if hours > 0 then return hours .. " h " .. minutes .. " m" end
	return math.max(minutes, seconds > 0 and 1 or 0) .. " m"
end

-- The player's own, in words : "level 23, 9 h 41 m played ; 10 in 1 h 50 m, 20 in 7 h 2 m (seen from level 4)".
function Speedrun.MineText()
	local own = Mine()
	if not own.total then return "not read yet" end
	local parts = {}
	for _, level in ipairs(Speedrun.MILESTONES) do
		if own.splits[level] then parts[#parts + 1] = level .. " in " .. Speedrun.Duration(own.splits[level]) end
	end
	return "level " .. own.level .. ", " .. Speedrun.Duration(own.total) .. " played" .. (#parts > 0 and ("; " .. table.concat(parts, ", ")) or "")
		.. (own.first and own.first > 1 and (" (seen from level " .. own.first .. ")") or "")
end

function Speedrun.Describe()
	local count = 0
	for _, run in pairs(runs or {}) do
		if not run.mine then count = count + 1 end
	end
	local which = Speedrun.Season()
	return "Speedruns: yours " .. Speedrun.MineText() .. (Store.Setting("sharePlayed") and ", shared" or ", not shared") .. "; " .. count
		.. " guildmates' runs heard; asked the game " .. (Speedrun.asked or 0) .. " times"
		.. (which and ("; season \"" .. tostring(which.name) .. "\"" .. (which.to and " (ended)" or "")) or "")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local part = Store.GuildPart("speedruns")
	if not part then
		runs, season = nil, nil
		return
	end
	if type(part.runs) ~= "table" then part.runs = {} end
	if type(part.season) ~= "table" then part.season = {} end
	runs, season = part.runs, part.season
	for name, run in pairs(runs) do
		if type(name) ~= "string" or type(run) ~= "table" or type(run.splits) ~= "table" or type(run.total) ~= "number" then runs[name] = nil end
	end
end

function Speedrun.Init()
	ns.OnEvent("TIME_PLAYED_MSG", function(total, atLevel)
		Speedrun.Record(total, atLevel)
		if asking then
			asking = false
			ns.After(0, Loud)
		end
	end)
	ns.OnEvent("PLAYER_LEVEL_UP", function(level)
		levelSeen = tonumber(Plain(level))
		ns.After(2, Speedrun.Ask)
	end)
end

function Speedrun.Ready()
	Bind()
	Remember()
	ns.Listen("GUILD_CHANGED", function()
		Bind()
		Remember()
		ns.Fire("PLAYED_CHANGED")
	end)
	ns.Listen("HELLO_SENT", function() if Store.Setting("sharePlayed") then TellSoon() end end)
	ns.Listen("SETTING_CHANGED", function(key, value)
		if key == "sharePlayed" and value then TellSoon() end
	end)
	ns.After(8, Speedrun.Ask)
end

function Speedrun.Login()
	ns.Commands.Add("speedruns", function() ns.Fire("OPEN_SPEEDRUNS") end, "/dw speedruns - the guild's levelling speedruns by time played")
end
