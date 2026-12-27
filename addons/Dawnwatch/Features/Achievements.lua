-- Dawnwatch: achievements, and the marks of master crafters.
--
-- Asked for on 2026-11-23 ("lets add achievements, and icons/markers for master crafters such as 300 herb, 300
-- alchemny, etc."). What a guildmate has earned is worked out from what Dawnwatch knows for certain of them : the
-- skill of each profession, and the level the guild roster shows. Gathering professions (Herbalism, Mining,
-- Skinning) have no book to read : every profession's skill comes from the game's skill lines
-- (C_SkillInfo.GetSkillLineInfoByID, the call the client's character pane uses for weapon skills). Each Dawnwatch
-- reads its own player's skills and tells them to the guild beside its hello (message SK : the hello is near the
-- size of a message already). An older Dawnwatch tells none ; then the skills its recipe lists carry stand in for
-- the professions it has a book for.
--
--   Master <profession>  that profession at Config.MASTER_SKILL (300, the top of this game's skills)
--   Two Masteries        two primary professions at 300
--   Level 60             the roster says level Config.MAX_LEVEL
--
-- A master is marked with the profession's icon in a ring of gold : by their name on the roster, on their card,
-- beside them among a profession's crafters. One earned while Dawnwatch watches (the skill or the level was known
-- below it before) is told in chat (Settings : "Tell me when a guildmate earns an achievement") ; one first seen
-- already earned is only noted.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Achievements = ns.Part("Achievements")

-- a player's skills : "171:300,182:300" (skill line : rank)
P.Define("SK", { { "skills", P.Body(160), P.REQUIRED } })

-- The professions by skill line (classic's numbers ; this build's profession books number them the same) :
-- the English name, the master's title, a primary profession. No Inscription and no Jewelcrafting : WoW Forever
-- has neither (the user, 2026-11-24).
local LINES = {
	[171] = { "Alchemy", "Master Alchemist", true }, [164] = { "Blacksmithing", "Master Blacksmith", true },
	[333] = { "Enchanting", "Master Enchanter", true }, [202] = { "Engineering", "Master Engineer", true },
	[182] = { "Herbalism", "Master Herbalist", true }, [165] = { "Leatherworking", "Master Leatherworker", true },
	[186] = { "Mining", "Master Miner", true }, [393] = { "Skinning", "Master Skinner", true },
	[197] = { "Tailoring", "Master Tailor", true },
	[185] = { "Cooking", "Master Cook" }, [129] = { "First Aid", "Master Field Medic" }, [356] = { "Fishing", "Master Angler" },
	[633] = { "Lockpicking", "Master Lockpicker" },
}
Achievements.LINES = LINES
local LINE_OF = {}
for line, row in pairs(LINES) do LINE_OF[row[1]] = line end

local mine = {}            -- [line] = rank : the player's own, as the game says
local known = {}           -- [member] = { skills = { [line] = rank }, at } : what guildmates told (the guild's saved data)
local earned = {}          -- [member] = { [key] = time first known earned | false : known not earned } (the guild's saved data)
Achievements.read = nil    -- for the self-check : how the player's own skills were read

------------------------------------------------------------------------------------------------------------
-- What there is to earn

local list
function Achievements.List()
	if list then return list end
	list = {
		{ key = "lvl", title = "Level " .. Config.MAX_LEVEL, text = "Reached level " .. Config.MAX_LEVEL .. ".", icon = "Interface\\Icons\\Achievement_Level_60", order = 1 },
		{ key = "two", title = "Two Masteries", text = "Two primary professions at " .. Config.MASTER_SKILL .. ".", icon = "Interface\\Icons\\INV_Misc_Trophy_Argent", order = 2 },
	}
	for line, row in pairs(LINES) do
		list[#list + 1] = { key = "m" .. line, line = line, title = row[2], text = row[1] .. " at " .. Config.MASTER_SKILL .. ".",
			icon = ns.Kit.ProfessionIcon(row[1]), order = row[3] and 3 or 4 }
	end
	table.sort(list, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.title < b.title
	end)
	return list
end

function Achievements.Find(key)
	for _, def in ipairs(Achievements.List()) do
		if def.key == key then return def end
	end
	return nil
end

-- A member's skill in a profession : what they told, else what their recipe lists say. nil when not known.
function Achievements.Skill(name, line)
	if name == ns.Me() and mine[line] then return mine[line] end
	local told = known[name]
	if type(told) == "table" and type(told.skills) == "table" and told.skills[line] then return told.skills[line] end
	local row = LINES[line]
	return ns.Artisans.MemberSkill(name, line, row and row[1])
end

-- Has the member earned it ? true, false, or nil when what it rests on is not known.
local function Has(name, key, member)
	if key == "lvl" then
		member = member or ns.Roster.Get(name)
		local level = member and tonumber(member.level) or 0
		if level <= 0 then return nil end
		return level >= Config.MAX_LEVEL
	end
	if key == "two" then
		local masters, any = 0, false
		for line, row in pairs(LINES) do
			if row[3] then
				local skill = Achievements.Skill(name, line)
				if skill then any = true end
				if skill and skill >= Config.MASTER_SKILL then masters = masters + 1 end
			end
		end
		if masters >= 2 then return true end
		if any or known[name] ~= nil or name == ns.Me() then return false end -- (not "x and false or nil" : that is always nil)
		return nil
	end
	local line = tonumber(key:sub(2))
	local skill = line and Achievements.Skill(name, line)
	if not skill then
		-- someone who told their skills and has none in it : known not to have it
		if known[name] ~= nil or name == ns.Me() then return false end
		return nil
	end
	return skill >= Config.MASTER_SKILL
end

-- Who has earned it : names, those online first.
function Achievements.Earners(key)
	local out = {}
	for _, member in ipairs(ns.Roster.List()) do
		if Has(member.name, key, member) then out[#out + 1] = member end
	end
	table.sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		return a.name < b.name
	end)
	local names = {}
	for index, member in ipairs(out) do names[index] = member.name end
	return names
end

-- What a member has earned : the achievements, in the list's order.
function Achievements.Of(name)
	local out = {}
	for _, def in ipairs(Achievements.List()) do
		if Has(name, def.key) then out[#out + 1] = def end
	end
	return out
end

-- Every player who has earned one, the most first (0.48.0). A player's alts count with their main, and an achievement
-- two of their characters have counts once. Those with as many share a rank.
-- { { name (the main), class, online, count, defs = { achievements }, names = { characters }, rank, me }, ... }
function Achievements.Board()
	local me, players, out = ns.Me(), {}, {}
	local mainOfMe = me and (ns.Roster.MainOf(me) or me)
	for _, member in ipairs(ns.Roster.List()) do
		local defs = Achievements.Of(member.name)
		if #defs > 0 then
			local main = ns.Roster.MainOf(member.name) or member.name
			local line = players[main]
			if not line then
				local known = ns.Roster.Get(main)
				line = { name = main, class = known and known.class or member.class, count = 0, has = {}, defs = {}, names = {} }
				players[main] = line
				out[#out + 1] = line
			end
			line.names[#line.names + 1] = member.name
			if member.online then line.online = true end
			if member.name == me or main == mainOfMe or ns.Alts.IsMine(member.name) then line.me = true end
			for _, def in ipairs(defs) do line.has[def.key] = true end
		end
	end
	for _, line in ipairs(out) do
		for _, def in ipairs(Achievements.List()) do
			if line.has[def.key] then line.defs[#line.defs + 1] = def end
		end
		line.count = #line.defs
		table.sort(line.names)
	end
	table.sort(out, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.name < b.name
	end)
	for index, line in ipairs(out) do
		line.rank = index > 1 and out[index - 1].count == line.count and out[index - 1].rank or index
	end
	return out
end

-- The masteries of a member, for their marks : { { line, title, prof, icon, text }, ... }
function Achievements.Marks(name)
	local out = {}
	for _, def in ipairs(Achievements.List()) do
		if def.line and Has(name, def.key) then
			out[#out + 1] = { line = def.line, title = def.title, prof = LINES[def.line][1], icon = def.icon, text = def.text }
		end
	end
	return out
end

-- Is this skill a master's ? For a crafter listed with their skill.
function Achievements.IsMaster(skill)
	return (tonumber(skill) or 0) >= Config.MASTER_SKILL
end

function Achievements.Title(prof)
	local line = LINE_OF[prof or ""]
	return line and LINES[line][2] or ("Master of " .. tostring(prof))
end

-- When it was first known earned, for the page.
function Achievements.Since(name, key)
	local when = earned[name] and earned[name][key]
	return type(when) == "number" and when or nil
end

------------------------------------------------------------------------------------------------------------
-- Noticing what is new

local function Check()
	local now, news = ns.Now(), {}
	for _, member in ipairs(ns.Roster.List()) do
		local name = member.name
		local mark = earned[name]
		if type(mark) ~= "table" then
			mark = {}
			earned[name] = mark
		end
		for _, def in ipairs(Achievements.List()) do
			local has = Has(name, def.key, member)
			if has == true and type(mark[def.key]) ~= "number" then
				-- known not to have it before : earned while watched ; never known before : only noted
				if mark[def.key] == false then news[#news + 1] = { name = name, def = def } end
				mark[def.key] = now
			elseif has == false and mark[def.key] == nil then
				mark[def.key] = false
			end
		end
	end
	if #news > 0 then
		if Store.Setting("achieveNotice") then
			for _, new in ipairs(news) do
				ns.Notify("news", "|cfff0cf75" .. (new.name == ns.Me() and "You earned " or (new.name .. " earned ")) .. new.def.title .. "!|r " .. new.def.text)
			end
		end
		ns.Fire("ACHIEVEMENTS_CHANGED")
	end
	return #news
end
Achievements.Check = Check

-- Worked out again at most once a second : the roster and the recipe lists change often.
local checkPlanned = false
local function CheckSoon()
	if checkPlanned then return end
	checkPlanned = true
	ns.After(1, function()
		checkPlanned = false
		Check()
	end)
end

------------------------------------------------------------------------------------------------------------
-- The player's own skills, and telling them

local tellPlanned = false
local function Tell()
	tellPlanned = false
	if not Store.Setting("shareRecipes") or not ns.Guild() then return end
	local parts = {}
	for line, rank in pairs(mine) do parts[#parts + 1] = line .. ":" .. rank end
	if #parts == 0 then return end
	table.sort(parts)
	Comms.Send("SK", { skills = table.concat(parts, ",") }, { prio = 3, key = "SK", unique = true })
end

function Achievements.TellSoon()
	if tellPlanned then return end
	tellPlanned = true
	ns.After(3, Tell)
end

function Achievements.ReadSkills()
	local S = C_SkillInfo
	if type(S) ~= "table" or not S.GetSkillLineInfoByID then
		Achievements.read = "this client has no skill lines for addons"
		return false
	end
	local changed, count = false, 0
	for line in pairs(LINES) do
		local info = Try(S.GetSkillLineInfoByID, line)
		local rank = type(info) == "table" and Plain(info.rank) or nil
		rank = (type(rank) == "number" and rank > 0) and math.floor(rank) or nil
		if rank then count = count + 1 end
		if mine[line] ~= rank then
			mine[line] = rank
			changed = true
		end
	end
	Achievements.read = count .. " professions read"
	ns.Fire("SKILLS_READ", mine, count) -- every read, changed or not : a dropped profession is confirmed by a second one
	if changed then
		Achievements.TellSoon()
		CheckSoon()
		ns.Fire("ACHIEVEMENTS_CHANGED")
	end
	return true
end

-- The player's own, in words, for the self-check : "Alchemy 300, Herbalism 300".
function Achievements.MineText()
	local words = {}
	for line, rank in pairs(mine) do words[#words + 1] = LINES[line][1] .. " " .. rank end
	table.sort(words)
	return #words > 0 and table.concat(words, ", ") or "none"
end

Comms.On("SK", function(data, sender)
	local skills = {}
	for entry in data.skills:gmatch("[^,]+") do
		local line, rank = entry:match("^(%d+):(%d+)$")
		line, rank = tonumber(line), tonumber(rank)
		if line and rank and LINES[line] and rank >= 1 and rank <= 999 then skills[line] = rank end
	end
	known[sender] = { skills = skills, at = ns.Now() }
	CheckSoon()
	ns.Fire("ACHIEVEMENTS_CHANGED")
end)

------------------------------------------------------------------------------------------------------------

local function Bind()
	local guild = Store.Guild()
	if not guild then
		known, earned = {}, {}
		return
	end
	if type(guild.skills) ~= "table" then guild.skills = {} end
	if type(guild.earned) ~= "table" then guild.earned = {} end
	known, earned = guild.skills, guild.earned
	for name, entry in pairs(known) do
		if type(name) ~= "string" or type(entry) ~= "table" or type(entry.skills) ~= "table" then known[name] = nil end
	end
	for name, marks in pairs(earned) do
		if type(name) ~= "string" or type(marks) ~= "table" then earned[name] = nil end
	end
end

-- For the self-check.
function Achievements.Describe()
	local count = 0
	for _, def in ipairs(Achievements.List()) do count = count + #Achievements.Earners(def.key) end
	return "your skills: " .. Achievements.MineText() .. " (" .. tostring(Achievements.read or "not read yet") .. "); " .. count .. " achievements earned in the guild"
end

function Achievements.Init()
	local planned = false
	ns.OnEvent("SKILL_LINES_CHANGED", function()
		if planned then return end
		planned = true
		ns.After(2, function()
			planned = false
			Achievements.ReadSkills()
		end)
	end)
end

function Achievements.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", function()
		Bind()
		CheckSoon()
	end)
	ns.Listen("HELLO_SENT", function() Achievements.TellSoon() end)
	for _, signal in ipairs({ "ROSTER_CHANGED", "ARTISANS_CHANGED" }) do
		ns.Listen(signal, function() CheckSoon() end)
	end
	ns.After(3, function()
		Achievements.ReadSkills()
		Check()
	end)
end
