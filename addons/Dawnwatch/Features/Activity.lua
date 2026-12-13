-- Dawnwatch: guild activity and goals (0.18.0), for the Insights pages.
--
-- Activity : how many guildmates are online, hour by hour, counted from the guild roster by every Dawnwatch player
-- who is on, and shared so that the week fills in from everyone's hours. Counts only, never names. Kept for nine
-- weeks, by hour of the realm's week (so players in other time zones count the same hour) and shown in the
-- player's own clock.
--
-- Goals : what a player would like help with, whether they like to help, and when they usually play. Only what the
-- player ticks on the Needs page, told to the guild with their hello.
local ADDON, ns = ...

local U, P, Comms, Compat, Store = ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store

local Activity = ns.Part("Activity")

local WEEK, HOUR = 7 * 86400, 3600
local MONDAY = 4 * 86400        -- the first Monday after 1 Jan 1970 (a Thursday), 00:00 realm time
local KEPT_WEEKS = 9

Activity.WANTS = { L = "Levelling", G = "Gear and dungeons", A = "Attunements", P = "Professions", R = "Raiding basics", V = "PvP" }
Activity.WANT_ORDER = { "L", "G", "A", "P", "R", "V" }
Activity.PLAYS = { { 1, "Weekdays" }, { 2, "Weekends" }, { 4, "Mornings" }, { 8, "Afternoons" }, { 16, "Evenings" }, { 32, "Late nights" } }

local data                       -- the guild's : { weeks = { [week] = { [hour] = count } }, goals = { [name] = { wants, helper, plays, at } } }
local shared = {}                -- week .. ":" .. hour -> the highest count heard told for it

P.Define("AC", { { "week", P.Int(0, 999999), P.REQUIRED }, { "hour", P.Int(0, 167), P.REQUIRED }, { "count", P.Int(0, 1000), P.REQUIRED } })
P.Define("GL", { { "wants", P.Word(8) }, { "helper", P.Flag }, { "plays", P.Int(0, 63) } })

-- The realm's week and the hour of it for a moment : week number, 0 to 167 (0 : Monday 00:00 realm time).
function Activity.Slot(at)
	local since = (at or ns.Now()) - MONDAY
	return math.floor(since / WEEK), math.floor((since % WEEK) / HOUR)
end

local function Weeks()
	if not data then return {} end -- not in a guild : nothing counted, nothing kept
	data.weeks = data.weeks or {}
	return data.weeks
end

local function Note(week, hour, count)
	local weeks = Weeks()
	weeks[week] = weeks[week] or {}
	if (weeks[week][hour] or -1) < count then
		weeks[week][hour] = count
		return true
	end
	return false
end

-- Count who is online now, and tell the guild once an hour (one guildmate does it ; the others hear and stay quiet).
function Activity.Sample()
	if not data or not ns.Guild() then return end
	local total, online = ns.Roster.Counts()
	if not total or total == 0 then return end
	local week, hour = Activity.Slot()
	local changed = Note(week, hour, online)
	local key = week .. ":" .. hour
	if not shared[key] or shared[key] < online then
		shared[key] = shared[key] or -1
		ns.After(ns.Random(20, 600), function()
			local now = Weeks()[week] and Weeks()[week][hour] or 0
			if (shared[key] or -1) >= now then return end
			shared[key] = now
			Comms.Send("AC", { week = week, hour = hour, count = now }, { prio = 3, key = "AC" })
		end)
	end
	if changed then ns.Fire("ACTIVITY_CHANGED") end
end

Comms.On("AC", function(message)
	local week = Activity.Slot()
	if message.week > week or message.week < week - KEPT_WEEKS then return end
	local key = message.week .. ":" .. message.hour
	shared[key] = math.max(shared[key] or -1, message.count)
	if Note(message.week, message.hour, message.count) then ns.Fire("ACTIVITY_CHANGED") end
end)

------------------------------------------------------------------------------------------------------------
-- Reading

-- The usual count for each hour of the week, over the last four weeks (those that have it), in the player's own
-- clock : grid[day][hour] (day 1 Monday .. 7 Sunday, hour 0 .. 23), and how many of the 168 hours have a count.
function Activity.Usual(weeksBack)
	local now = Activity.Slot()
	local sums, counts = {}, {}
	for week = now - (weeksBack or 4) + 1, now do
		for hour, count in pairs(Weeks()[week] or {}) do
			sums[hour] = (sums[hour] or 0) + count
			counts[hour] = (counts[hour] or 0) + 1
		end
	end
	local grid, filled = {}, 0
	for day = 1, 7 do grid[day] = {} end
	local base = now * WEEK + MONDAY
	for hour = 0, 167 do
		if counts[hour] then
			filled = filled + 1
			local parts = Compat.DateParts(base + hour * HOUR)
			if parts then
				local day = ((parts.wday + 5) % 7) + 1 -- the game's 1 Sunday .. 7 Saturday : 1 Monday .. 7 Sunday here
				grid[day][parts.hour] = sums[hour] / counts[hour]
			end
		end
	end
	return grid, filled
end

-- The busiest hour (day, hour, average) and the busiest day (day, average over its counted hours).
function Activity.Busiest(grid)
	local bestDay, bestHour, best = nil, nil, -1
	local dayBest, dayAverage = nil, -1
	for day = 1, 7 do
		local sum, count = 0, 0
		for hour = 0, 23 do
			local value = grid[day][hour]
			if value then
				sum, count = sum + value, count + 1
				if value > best then bestDay, bestHour, best = day, hour, value end
			end
		end
		if count > 0 and sum / count > dayAverage then dayBest, dayAverage = day, sum / count end
	end
	return bestDay, bestHour, best, dayBest, dayAverage
end

-- The average online of each of the last `count` weeks (oldest first) : { { week, average, hours } }.
function Activity.WeeklyAverages(count)
	local now = Activity.Slot()
	local out = {}
	for week = now - (count or 8) + 1, now do
		local sum, hours = 0, 0
		for _, value in pairs(Weeks()[week] or {}) do sum, hours = sum + value, hours + 1 end
		out[#out + 1] = { week = week, average = hours > 0 and sum / hours or nil, hours = hours, start = week * WEEK + MONDAY }
	end
	return out
end

-- Joins and departures in each of those weeks (from the guild's news).
function Activity.Comings(weeks)
	local out = {}
	for index, entry in ipairs(weeks) do out[index] = { joined = 0, left = 0 } end
	for _, news in ipairs(ns.News.List("people")) do
		for index, entry in ipairs(weeks) do
			if news.at >= entry.start and news.at < entry.start + WEEK then
				if news.kind == "join" then out[index].joined = out[index].joined + 1 else out[index].left = out[index].left + 1 end
			end
		end
	end
	return out
end

-- When guildmates were last on, from the roster : online now, within a day, a week, a month, longer, not known.
function Activity.Recency()
	local out = { now = 0, day = 0, week = 0, month = 0, longer = 0, unknown = 0 }
	for _, member in ipairs(ns.Roster.List()) do
		if member.online then out.now = out.now + 1
		elseif type(member.away) ~= "number" then out.unknown = out.unknown + 1
		elseif member.away <= 24 then out.day = out.day + 1
		elseif member.away <= 24 * 7 then out.week = out.week + 1
		elseif member.away <= 24 * 30 then out.month = out.month + 1
		else out.longer = out.longer + 1 end
	end
	return out
end

-- Was this guildmate on within the last `days` days ?
function Activity.ActiveWithin(member, days)
	if member.online then return true end
	return type(member.away) == "number" and member.away <= days * 24
end

------------------------------------------------------------------------------------------------------------
-- Goals

local function Own()
	local own = Store.CharPart("goals")
	if type(own.wants) ~= "string" then own.wants = "" end
	if type(own.plays) ~= "number" then own.plays = 0 end
	own.helper = own.helper == true
	return own
end

function Activity.MyGoals()
	return Own()
end

local planned = false
local function Tell()
	planned = false
	local own = Own()
	if own.wants == "" and not own.helper and own.plays == 0 and not own.told then return end
	own.told = own.wants ~= "" or own.helper or own.plays ~= 0
	Comms.Send("GL", { wants = own.wants, helper = own.helper, plays = own.plays }, { prio = 3, key = "GL" })
end

local function TellSoon(delay)
	if planned then return end
	planned = true
	ns.After(delay or 4, Tell)
end

-- Change the player's goals : wants (a set of letters), helper, plays (bits of Activity.PLAYS).
function Activity.SetGoals(values)
	local own = Own()
	if values.wants ~= nil then
		local letters = {}
		for _, key in ipairs(Activity.WANT_ORDER) do
			if values.wants:find(key, 1, true) then letters[#letters + 1] = key end
		end
		own.wants = table.concat(letters)
	end
	if values.helper ~= nil then own.helper = values.helper and true or false end
	if values.plays ~= nil then own.plays = U.Clamp(math.floor(values.plays), 0, 63) end
	ns.Fire("GOALS_CHANGED", ns.Me())
	TellSoon(2)
end

Comms.On("GL", function(message, sender)
	if not data then return end
	data.goals = data.goals or {}
	local wants = {}
	for _, key in ipairs(Activity.WANT_ORDER) do
		if (message.wants or ""):find(key, 1, true) then wants[#wants + 1] = key end
	end
	if #wants == 0 and not message.helper and (message.plays or 0) == 0 then
		data.goals[sender] = nil
	else
		data.goals[sender] = { wants = table.concat(wants), helper = message.helper == true, plays = message.plays or 0, at = ns.Now() }
	end
	ns.Fire("GOALS_CHANGED", sender)
end)

-- A guildmate's goals (the player's own included), or nil.
function Activity.Goals(name)
	if name == ns.Me() then
		local own = Own()
		if own.wants == "" and not own.helper and own.plays == 0 then return nil end
		return own
	end
	return data and data.goals and data.goals[name] or nil
end

-- "Evenings and late nights, on weekends"
function Activity.PlaysText(plays)
	plays = plays or 0
	local times, days = {}, {}
	for _, pair in ipairs(Activity.PLAYS) do
		if plays % (pair[1] * 2) >= pair[1] then
			if pair[1] <= 2 then days[#days + 1] = U.Fold(pair[2]) else times[#times + 1] = U.Fold(pair[2]) end
		end
	end
	if #times == 0 and #days == 0 then return "not said" end
	local text = #times > 0 and table.concat(times, ", ") or "any time"
	return text .. (#days > 0 and (", on " .. table.concat(days, " and ")) or "")
end

function Activity.WantsText(wants)
	local words = {}
	for _, key in ipairs(Activity.WANT_ORDER) do
		if (wants or ""):find(key, 1, true) then words[#words + 1] = Activity.WANTS[key] end
	end
	return table.concat(words, ", ")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	data = Store.GuildPart("activity")
	if not data then return end
	if type(data.weeks) ~= "table" then data.weeks = {} end
	if type(data.goals) ~= "table" then data.goals = {} end
	local now = Activity.Slot()
	for week, hours in pairs(data.weeks) do
		local sound = type(week) == "number" and week <= now and week > now - KEPT_WEEKS and type(hours) == "table"
		if sound then
			for hour, count in pairs(hours) do
				if type(hour) ~= "number" or hour < 0 or hour > 167 or type(count) ~= "number" then hours[hour] = nil end
			end
		else
			data.weeks[week] = nil
		end
	end
	for name, goals in pairs(data.goals) do
		if type(name) ~= "string" or type(goals) ~= "table" or type(goals.wants) ~= "string" then data.goals[name] = nil end
	end
end

function Activity.Describe()
	local _, filled = Activity.Usual()
	return filled .. " of 168 hours of the week counted"
end

function Activity.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("HELLO_SENT", function() TellSoon(6) end)
	TellSoon(10)
	ns.After(20, Activity.Sample)
	ns.Every(300, Activity.Sample)
end
