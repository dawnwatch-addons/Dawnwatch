-- Dawnwatch: who is in the guild, what they chose to tell about themselves, and where the ones who share it are.
--
--   roster     : name, rank, level, class, zone, online, the public note, and how long an offline member has
--                been away. Straight from the game's guild roster.
--   profile    : preferred role, PvE / PvP / RP interests, and which member this character is an alt of.
--                Opt-in (My Profile : "Share my profile") ; it rides on the hello each Dawnwatch sends once
--                after login.
--   mains      : a character says of itself "I am an alt of ...". Nobody can say it of another : the claim is
--                kept with its sender's profile. It counts while the named main is in the roster ; a chain
--                (an alt of an alt) ends at its top, and claims that run in a ring count for nothing.
--   notes      : what the player writes for themself about a member. Kept in the account's saved data per
--                guild. Never sent.
--   location   : opt-in (Nearby : "Share my location"), only while alive and outside instances, and kept by
--                others for two minutes at most. Shown only to guildmates looking at the same zone map.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Geo, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Geo, ns.Store

local Roster = ns.Part("Roster")

local members, sorted = {}, {}
local profiles = {}       -- the guild's saved table once the guild is known : name -> profile
local notes = {}          -- the player's own notes about members, saved per guild : name -> text
local links               -- mains and alts as the claims stand : { main = { [alt] = main }, alts = { [main] = { alt, ... } } } ; nil = work it out again
local locations = {}      -- name -> { map, x, y, at = game time } ; never saved
local lastRosterAsk, lastHelloReply, lastHello = -1000, -1000, -1000
local helloWanted         -- game time the player's own hello asked for answers
local sharing = false     -- a position has gone out that has not been taken back yet
local lastSent            -- { map, x, y, at }

------------------------------------------------------------------------------------------------------------
-- The roster

-- What a column sorts by : a group (the members without a value come last) and the value, smaller first.
local SORTS = {
	name = function(member) return 0, member.fold end,
	level = function(member) return 0, -member.level end,
	class = function(member)
		local class = U.ClassName(member.class)
		if class then return 0, class end
		return 1, ""
	end,
	rank = function(member) return 0, member.rankIndex end,
	zone = function(member)
		if member.online and member.zone ~= "" then return 0, U.Fold(member.zone) end
		return 1, ""
	end,
	-- last online : those online now, then the shortest absence, then those the game says nothing about
	seen = function(member)
		if member.online then return 0, 0 end
		if member.away then return 1, member.away end
		return 2, 0
	end,
}
Roster.SORTS = { "name", "level", "class", "rank", "zone", "seen" }

local function Order(key, reverse)
	local pick = SORTS[key] or SORTS.seen
	return function(a, b)
		local groupA, valueA = pick(a)
		local groupB, valueB = pick(b)
		if groupA ~= groupB then
			if reverse then return groupA > groupB end
			return groupA < groupB
		end
		if valueA ~= valueB then
			if reverse then return valueA > valueB end
			return valueA < valueB
		end
		if a.fold ~= b.fold then return a.fold < b.fold end
		return a.name < b.name
	end
end

function Roster.Refresh()
	local list = Compat.Roster()
	if not list then return false end
	members, sorted, links = {}, list, nil
	for _, member in ipairs(list) do
		member.fold = U.Fold(member.name)
		members[member.name] = member
	end
	table.sort(sorted, Order("seen"))
	for name in pairs(locations) do
		if members[name] and not members[name].online then locations[name] = nil end
	end
	ns.Fire("ROSTER_READ", sorted) -- a fresh read of the game's roster, for whoever compares one read with the last
	ns.Fire("ROSTER_CHANGED")
	return true
end

function Roster.Ask()
	local now = ns.Uptime()
	if now - lastRosterAsk < 10 then return end -- the game answers no faster
	lastRosterAsk = now
	Compat.RequestRoster()
end

function Roster.Get(name)
	return members[name]
end

-- The whole name of someone the channel names by first name alone. As far as is known the game writes a
-- sender with their surname ; should it leave it out, the roster knows whose first name that is, when it is
-- one member's only. Anything else comes back as it went in.
function Roster.Canon(name)
	if type(name) ~= "string" or members[name] or name:find(" ", 1, true) then return name end
	local me = ns.Me()
	if me and me ~= name and U.FirstName(me) == name then return me end
	local found
	for _, member in ipairs(sorted) do
		if member.name ~= name and U.FirstName(member.name) == name then
			if found then return name end -- two of that first name : nobody can say which
			found = member.name
		end
	end
	return found or name
end

function Roster.IsOnline(name)
	if name == ns.Me() then return true end
	local member = members[name]
	return member ~= nil and member.online == true
end

-- Small capitals for a name typed by hand : plain letters, and the accented capitals of western names (two
-- bytes, the first of them 195), named byte by byte like every other letter here.
local function FoldName(text)
	return (U.Fold(text):gsub("\195([\128-\150\152-\158])", function(second) return "\195" .. string.char(second:byte() + 32) end))
end

-- The member whose name is the text, whatever its capitals. For a name typed by hand.
function Roster.Find(text)
	local wanted = FoldName(U.Trim(text or ""))
	if wanted == "" then return nil end
	for _, member in ipairs(sorted) do
		if FoldName(member.name) == wanted then return member end
	end
	return nil
end

-- The main this character declares, when it can be told : a name short enough to travel whole, and not the
-- character's own.
local function OwnMain()
	local char = Store.Char()
	local main = char and char.profile.main
	if type(main) ~= "string" or main == "" or main == ns.Me() or #main > Config.MAIN_BYTES then return nil end
	return main
end

-- What a guildmate told of themselves, or nil. For the player's own name it is what guildmates are told : the
-- version always, the rest only while the profile is shared.
function Roster.Profile(name)
	if name == nil or name ~= ns.Me() then return profiles[name] end
	local char = Store.Char()
	if not char then return nil end
	local mine = { ver = ns.VERSION, seen = ns.Now() }
	if Store.Setting("shareProfile") then
		mine.role, mine.pve, mine.pvp, mine.rp = char.profile.role, char.profile.pve, char.profile.pvp, char.profile.rp
		mine.svc, mine.pvpmain = char.profile.svc, char.profile.pvpmain
		mine.main = OwnMain()
	end
	return mine
end

-- Does that guildmate run Dawnwatch (heard from within the last two weeks) ?
function Roster.HasDawnwatch(name)
	if name ~= nil and name == ns.Me() then return true end
	local profile = profiles[name]
	return type(profile) == "table" and ns.Now() - (profile.seen or 0) < 14 * 24 * 3600
end

local ROLES = { T = "Tank", H = "Healer", D = "Damage" }
Roster.ROLES = ROLES

-- the roles each class can play (a hunter, rogue, mage or warlock only deals damage)
local CAN = {
	WARRIOR = { T = true, D = true }, PALADIN = { T = true, H = true, D = true }, HUNTER = { D = true }, ROGUE = { D = true },
	PRIEST = { H = true, D = true }, SHAMAN = { H = true, D = true }, MAGE = { D = true }, WARLOCK = { D = true },
	DRUID = { T = true, H = true, D = true },
}

-- A guildmate's main role : "T", "H" or "D" as they shared it (My Profile), the player's own whether shared or not ;
-- "D" for a class that can play nothing else ; nil when not known. (Teams.RoleOf until 0.31.0, without the team.)
function Roster.RoleOf(name)
	local profile = Roster.Profile(name)
	local own = profile and profile.role
	if name ~= nil and name == ns.Me() then
		local char = Store.Char()
		own = char and char.profile and char.profile.role or own
	end
	if own and ROLES[own] then return own end
	local member = members[name]
	local can = member and CAN[member.class or ""]
	if can and not can.T and not can.H then return "D" end
	return nil
end

-- "Healer - PvP, RP" or "" when nothing was shared.
function Roster.ProfileText(profile)
	if type(profile) ~= "table" then return "" end
	local parts, likes = {}, {}
	if ROLES[profile.role or ""] then parts[#parts + 1] = ROLES[profile.role] end
	if profile.pve then likes[#likes + 1] = "PvE" end
	if profile.pvp then likes[#likes + 1] = profile.pvpmain and "PvP first" or "PvP" end
	if profile.rp then likes[#likes + 1] = "RP" end
	if profile.svc then likes[#likes + 1] = "Inquisitor service" end
	if #likes > 0 then parts[#parts + 1] = table.concat(likes, ", ") end
	return table.concat(parts, " - ")
end

------------------------------------------------------------------------------------------------------------
-- Mains and alts

-- The claim a member makes, when it can stand : the named main is another member of the roster.
local function Claim(name)
	if not members[name] then return nil end
	local profile = Roster.Profile(name)
	local main = type(profile) == "table" and profile.main
	if type(main) ~= "string" or main == name or not members[main] then return nil end
	return main
end

-- Where the chain of claims that starts at a member ends. nil for a member who claims nothing that stands.
local function Top(name)
	local seen, at = { [name] = true }, name
	while true do
		local above = Claim(at)
		if not above then break end
		if seen[above] then
			-- The claims run in a ring, and those in it count for nothing. A member on the ring has no main ;
			-- one whose chain leads into it belongs to the member of the ring it reaches.
			if above == name then return nil end
			return above
		end
		seen[above] = true
		at = above
	end
	if at == name then return nil end
	return at
end

local function Links()
	if links then return links end
	local map = { main = {}, alts = {} }
	for _, member in ipairs(sorted) do
		local top = Top(member.name)
		if top then
			map.main[member.name] = top
			map.alts[top] = map.alts[top] or {}
			table.insert(map.alts[top], member.name)
		end
	end
	for _, list in pairs(map.alts) do table.sort(list) end
	links = map
	return map
end

-- The member this one is an alt of, by its own word, or nil. Always a main : an alt of an alt gives the top.
function Roster.MainOf(name)
	return Links().main[name]
end

-- The members who named this one as their main, by name. Empty for an alt.
function Roster.AltsOf(name)
	local out = {}
	for index, alt in ipairs(Links().alts[name] or {}) do out[index] = alt end
	return out
end

-- The player changed their own profile : mains and alts are worked out again, and the guild is told soon.
function Roster.ProfileChanged()
	links = nil
	if Store.Setting("shareProfile") then Roster.HelloSoon() end
	ns.Fire("PROFILE_CHANGED") -- what reads profiles (the guild's paths) reads the player's own again
end

------------------------------------------------------------------------------------------------------------
-- Private notes. The player's own words about a member : saved, shown on the member's card, never sent.

function Roster.Note(name)
	return notes[name] or ""
end

function Roster.SetNote(name, text)
	if type(name) ~= "string" or name == "" then return end
	text = U.Clean(text, Config.NOTE_LETTERS)
	notes[name] = text ~= "" and text or nil
end

------------------------------------------------------------------------------------------------------------
-- Lists

local function Matches(member, text)
	if U.Contains(member.name, text) or U.Contains(member.zone, text) or U.Contains(U.ClassName(member.class) or "", text)
		or U.Contains(member.rank, text) or U.Contains(member.note, text) or U.Contains(notes[member.name] or "", text) then return true end
	return U.Contains(Roster.ProfileText(Roster.Profile(member.name)), text)
end

-- Alts follow their main : every member of the list, and after each the alts of theirs that are in it too.
-- An alt whose main is not in the list keeps its own place. Returns the list and who stands under whom.
local function Grouped(list)
	local map = Links()
	local listed, waiting, under, out = {}, {}, {}, {}
	for _, member in ipairs(list) do listed[member.name] = true end
	for _, member in ipairs(list) do
		local main = map.main[member.name]
		if main and listed[main] then
			waiting[main] = waiting[main] or {}
			table.insert(waiting[main], member)
			under[member.name] = main
		end
	end
	for _, member in ipairs(list) do
		if not under[member.name] then
			out[#out + 1] = member
			for _, alt in ipairs(waiting[member.name] or {}) do out[#out + 1] = alt end
		end
	end
	return out, under
end

-- The members. filter : { online = true, text = "...", class = "MAGE", dawnwatch = true, group = true,
--   sort = "name" | "level" | "class" | "rank" | "zone" | "seen", reverse = true }
-- Without a sort : those online first, then the shortest absence, by name. With `group`, alts follow their
-- main, and a second value says who stands under whom : { [alt] = main }.
-- Unknown dates and any active linked character exclude a family from review.
-- Characters that did not declare an alt relationship cannot be grouped.
local function InactiveFamilies(days)
	local out = {}
	if not (ns.Officers and ns.Officers.Am()) then return out end
	local map = Links()
	for _, member in ipairs(sorted) do
		local main = map.main[member.name] or member.name
		if out[main] == nil then out[main] = true end
		if member.online or type(member.away) ~= "number" or member.away < days * 24 then out[main] = false end
	end
	return out
end

function Roster.List(filter)
	filter = filter or {}
	local reviewing = tonumber(filter.inactiveDays)
	local inactive = reviewing and InactiveFamilies(reviewing)
	local families = (filter.mains or reviewing) and Links()
	local out = {}
	for _, member in ipairs(sorted) do
		local keep = not filter.online or member.online
		if keep and filter.role and filter.role ~= "" then keep = (Roster.RoleOf(member.name) or "?") == filter.role end
		if keep and filter.rank ~= nil then keep = member.rankIndex == filter.rank end
		if keep and filter.mains then keep = not families.main[member.name] end
		if keep and reviewing then keep = inactive[families.main[member.name] or member.name] == true end
		if keep and filter.scope == "max" then keep = member.level >= Config.MAX_LEVEL end
		if keep and filter.scope == "active" then keep = ns.Activity and ns.Activity.ActiveWithin(member, 14) end
		if keep and filter.class and filter.class ~= "" then keep = member.class == filter.class end
		if keep and filter.dawnwatch then keep = Roster.HasDawnwatch(member.name) end
		if keep and filter.text and filter.text ~= "" then keep = Matches(member, filter.text) end
		if keep then out[#out + 1] = member end
	end
	if (SORTS[filter.sort or ""] and filter.sort ~= "seen") or filter.reverse then table.sort(out, Order(filter.sort, filter.reverse)) end
	if filter.group then return Grouped(out) end
	return out
end

-- Explicit allowlist, in the caller's displayed order: never serialize private
-- or officer notes, locations, last seen, or officer judgments.
local function ExportCell(value)
	return (tostring(value or ""):gsub("[%c]", " "))
end

local function CSV(value)
	local cell = ExportCell(value)
	if cell:match("^%s*[=+@-]") then cell = "'" .. cell end
	return '"' .. cell:gsub('"', '""') .. '"'
end

function Roster.ExportShown(rows, format)
	local csv = format == "csv"
	local lines = { csv and "Name,Level,Class,Role,Rank,Status" or "Name | Level | Class | Role | Rank | Status" }
	local fenceChar = string.char(96)
	for _, member in ipairs(rows) do
		local fields = {
			member.name or "", member.level or "", U.ClassName(member.class) or "",
			ROLES[Roster.RoleOf(member.name)] or "Unknown", member.rank or "",
			member.online and "Online" or "Offline",
		}
		for index, value in ipairs(fields) do
			fields[index] = csv and CSV(value) or ExportCell(value):gsub("[@|<>" .. fenceChar .. "]", " ")
		end
		lines[#lines + 1] = table.concat(fields, csv and "," or " | ")
	end
	if csv then return table.concat(lines, "\r\n") end
	local fence = string.rep(fenceChar, 3)
	return fence .. "\n" .. table.concat(lines, "\n") .. "\n" .. fence
end

function Roster.Counts()
	local online = 0
	for _, member in ipairs(sorted) do
		if member.online then online = online + 1 end
	end
	return #sorted, online
end

local function Plural(count, word, brief, short)
	if short then return count .. " " .. brief end
	return count .. " " .. word .. (count == 1 and "" or "s")
end

-- An absence in words, from hours : "3 days", or short for a column : "3 d". nil when it is not known.
function Roster.AwayText(hours, short)
	if type(hours) ~= "number" then return nil end
	if hours < 1 then return short and "< 1 h" or "less than an hour" end
	if hours < 48 then return Plural(math.floor(hours), "hour", "h", short) end
	local days = math.floor(hours / 24)
	if days < 60 then return Plural(days, "day", "d", short) end
	if days < 730 then return Plural(math.floor(days / 30), "month", "mo", short) end
	return Plural(math.floor(days / 365), "year", "y", short)
end

------------------------------------------------------------------------------------------------------------
-- Hello : once after login, and again when the player changes what they share.

function Roster.Hello(want)
	local settings, mine = Store.Settings(), Store.Char().profile
	local data = { ver = ns.VERSION, nonce = U.Base36(math.random(1, 1600000)), want = want and true or false }
	if settings.shareProfile then
		data.role, data.pve, data.pvp, data.rp = mine.role, mine.pve, mine.pvp, mine.rp
		data.svc, data.pvpmain = mine.svc, mine.pvpmain
		data.main = OwnMain()
	end
	data.profs = P.EncodeProfs(ns.Artisans.Digest())
	if ns.RELEASED then data.rel = true end -- a copy packed for a release says so (Features\Versions.lua)
	lastHello = ns.Uptime()
	if want then helloWanted = lastHello end
	local sent, why = Comms.Send("H", data, { prio = 2, key = "H", unique = true })
	ns.Fire("HELLO_SENT", want) -- what goes beside the hello (the skills : Features\Achievements.lua)
	return sent, why
end

-- The player changed their profile or what they share : tell the guild, but not on every click.
local helloPlanned = false
function Roster.HelloSoon()
	if helloPlanned or not ns.IsReady() then return end
	helloPlanned = true
	ns.After(math.max(5, 30 - (ns.Uptime() - lastHello)), function()
		helloPlanned = false
		Roster.Hello(false)
	end)
end

Comms.On("H", function(data, sender)
	local profs = P.DecodeProfs(data.profs)
	if not profs then return end
	local profile = profiles[sender]
	if type(profile) ~= "table" then profile = {} end
	profile.ver, profile.role, profile.pve, profile.pvp, profile.rp = data.ver, data.role, data.pve, data.pvp, data.rp
	profile.svc, profile.pvpmain = data.svc, data.pvp and data.pvpmain or false -- PvP first only with PvP
	profile.rel = data.rel or nil -- their copy came packed for a release (0.40.0)
	-- "I am an alt of ..." is the sender's word about the sender, and is kept nowhere but with the sender.
	-- Whether it counts is settled when it is read (Claim) : the roster may not be here yet.
	profile.main = (data.main ~= "" and data.main ~= sender) and data.main or nil
	profile.seen = ns.Now()
	profiles[sender] = profile
	links = nil
	if not members[sender] then Roster.Ask() end -- someone who joined after the roster was loaded
	if helloWanted and ns.Uptime() - helloWanted < 60 and not data.want then Comms.MarkReach(sender) end
	ns.Fire("PROFILE_HEARD", sender, profs)
	ns.Fire("ROSTER_CHANGED")
	if data.want then
		local now = ns.Uptime()
		if now - lastHelloReply >= Config.HELLO_REPLY_FLOOR then
			lastHelloReply = now
			ns.After(ns.Random(Config.HELLO_REPLY_MIN, Config.HELLO_REPLY_MAX), function() Roster.Hello(false) end)
		end
	end
end)

------------------------------------------------------------------------------------------------------------
-- Locations

local function Unshare()
	if not sharing then return end
	sharing, lastSent = false, nil
	Comms.Send("L", { map = 0 }, { prio = 3, key = "L" })
end

local function ShareTick()
	if not Store.Setting("shareLocation") or Compat.IsDead() then return Unshare() end
	local here = Geo.Here()
	if not here then return Unshare() end
	local now = ns.Uptime()
	local due
	if not lastSent then
		due = true
	else
		local moved = lastSent.map ~= here.map or math.abs(lastSent.x - here.x) + math.abs(lastSent.y - here.y) >= Config.LOCATION_MOVED
		due = (moved and now - lastSent.at >= Config.LOCATION_MOVING) or now - lastSent.at >= Config.LOCATION_HEARTBEAT
	end
	if not due then return end
	if Comms.Send("L", { map = here.map, x = here.x, y = here.y }, { prio = 3, key = "L" }) then
		sharing = true
		lastSent = { map = here.map, x = here.x, y = here.y, at = now }
	end
end

Comms.On("L", function(data, sender)
	if data.map == 0 or not data.x or not data.y then
		if locations[sender] then
			locations[sender] = nil
			ns.Fire("LOCATIONS_CHANGED")
		end
		return
	end
	locations[sender] = { map = data.map, x = data.x, y = data.y, at = ns.Uptime() }
	ns.Fire("LOCATIONS_CHANGED")
end)

local function Sweep()
	local now, changed = ns.Uptime(), false
	for name, spot in pairs(locations) do
		if now - spot.at > Config.LOCATION_TTL then
			locations[name] = nil
			changed = true
		end
	end
	if changed then ns.Fire("LOCATIONS_CHANGED") end
end

-- Guildmates who share their location and stand on the zone map the player is on, nearest first :
-- { { name, x, y, map, age, yards or nil }, ... }
function Roster.Nearby()
	local here = Geo.Here()
	local out = {}
	if not here then return out, "You have no map position here." end
	local now, trusted = ns.Uptime(), Geo.RangeTrusted()
	for name, spot in pairs(locations) do
		if spot.map == here.map and now - spot.at <= Config.LOCATION_TTL and name ~= ns.Me() then
			local entry = { name = name, map = spot.map, x = spot.x, y = spot.y, age = now - spot.at }
			if trusted then entry.yards = Geo.Yards(here, spot) end
			entry.sort = entry.yards or (math.abs(here.x - spot.x) + math.abs(here.y - spot.y)) * 100000
			out[#out + 1] = entry
		end
	end
	table.sort(out, function(a, b)
		if a.sort ~= b.sort then return a.sort < b.sort end
		return a.name < b.name
	end)
	return out
end

function Roster.SharedCount()
	return U.Count(locations)
end

------------------------------------------------------------------------------------------------------------
-- Whispers and invitations. A whisper is only ever a draft : the chat box opens with the text in it.

-- "I'm at <pin>" for a whisper. where = "here" or "fell". nil when there is no place to tell.
function Roster.PlaceText(where)
	local site
	if where == "fell" then site = ns.Rally.DeathSite() else site = Geo.Here() end
	if not site then return nil end
	local link = Geo.Link(site)
	local words = where == "fell" and "I fell at " or "I'm at "
	return words .. (link or Geo.Describe(site, true))
end

function Roster.Whisper(name, text)
	local member = members[name]
	local ok = Compat.DraftWhisper(member and member.raw or name, text or "")
	if not ok then ns.Print("The chat box would not open. Whisper " .. name .. ": " .. (text or "")) end
	return ok
end

-- Ask the game to invite a guildmate to the player's group. Called from the player's click and from nowhere
-- else, and only for someone the roster shows online. Returns true, or false and why.
function Roster.Invite(name)
	local member = members[name]
	if not member or not member.online or name == ns.Me() then return false, "Only a guildmate who is online can be invited." end
	if not Compat.Invite(member.raw or name) then return false, "The game did not take the invitation." end
	return true
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local guild = Store.Guild()
	profiles = guild and guild.profiles or {}
	notes = Store.GuildPart("notes") or {}
	-- whatever a file held there that is not a note goes
	for name, text in pairs(notes) do
		if type(name) ~= "string" or type(text) ~= "string" or text == "" then notes[name] = nil end
	end
	locations, links = {}, nil
end

function Roster.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("ME_CHANGED", function() links = nil end)
	Roster.Refresh()
	Roster.Ask()
	local planned = false
	ns.OnEvent("GUILD_ROSTER_UPDATE", function()
		if planned then return end
		planned = true
		ns.After(1, function()
			planned = false
			Roster.Refresh()
		end)
	end)
	ns.OnEvent("PLAYER_DEAD", function() Unshare() end)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "shareLocation" then ShareTick() end
		if key == "shareProfile" then links = nil end
		if key == "shareProfile" or key == "shareRecipes" then Roster.HelloSoon() end
	end)
	ns.Every(Config.LOCATION_CHECK, function()
		ShareTick()
		Sweep()
	end)
	-- once after login : say hello, and ask what is going on
	ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX), function()
		Roster.Hello(true)
		Comms.Send("Q", { scope = "RBC" }, { prio = 2, key = "Q" })
	end)
	ns.Pins.Source("mates", function()
		local out = {}
		for _, mate in ipairs(Roster.Nearby()) do
			local member = members[mate.name]
			out[#out + 1] = { key = "mate:" .. mate.name, map = mate.map, x = mate.x, y = mate.y, kind = "mate",
				title = mate.name, lines = { (member and U.ClassName(member.class) or "Guildmate") .. (member and member.level > 0 and (" " .. member.level) or ""),
					"Seen " .. U.Since(mate.age), "Click to draft a whisper" },
				onClick = function() Roster.Whisper(mate.name, "") end }
		end
		return out
	end)
	ns.Listen("LOCATIONS_CHANGED", function() ns.Fire("PINS_CHANGED") end)
end
