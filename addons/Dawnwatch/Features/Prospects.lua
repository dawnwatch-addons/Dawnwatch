-- Dawnwatch: potential members (0.19.0, the user: "a potential member view, that scans /who for guildless
-- characters in different zones, and keeps them in history as potential members. (make sure this doesnt use too
-- much memory, it should be a light feature and can be turned on and off)"). For officers ; off until switched on.
--
-- How it stays light :
--   * nothing runs by itself. Scan asks the server once, from a click (the game takes a /who from a click only),
--     for one zone ; the next click asks for the next zone. The answer is read once and let go.
--   * what is kept is one short line per player ("level|class|zone|first seen|last seen|times|state"), at most
--     Config.PROSPECTS_MOST of them, and one not seen again for Config.PROSPECTS_DAYS days is forgotten.
--   * switched off, answers are not even read ; Clear History empties the list.
-- A /who the player asks for in the game's own window is read as well while it is on : it costs nothing more.
-- Nothing of it is sent to anyone.
local ADDON, ns = ...

local Config, U, Store, Compat = ns.Config, ns.Util, ns.Store, ns.Compat

local Prospects = ns.Part("Prospects")

Prospects.STATES = { [""] = "New", C = "Whispered", R = "Recruit record", N = "Not interested" }

-- The zones asked for in turn when the client will not list its own (the classic world's, by name).
local ZONES = {
	"Alterac Mountains", "Arathi Highlands", "Ashenvale", "Azshara", "Badlands", "Blasted Lands", "Burning Steppes", "Darkshore",
	"Darnassus", "Deadwind Pass", "Desolace", "Dun Morogh", "Duskwood", "Dustwallow Marsh", "Eastern Plaguelands", "Elwynn Forest",
	"Felwood", "Feralas", "Hillsbrad Foothills", "Ironforge", "Loch Modan", "Moonglade", "Redridge Mountains", "Searing Gorge",
	"Silithus", "Silverpine Forest", "Stonetalon Mountains", "Stormwind City", "Stranglethorn Vale", "Swamp of Sorrows", "Tanaris",
	"Teldrassil", "The Barrens", "The Hinterlands", "Thousand Needles", "Un'Goro Crater", "Western Plaguelands", "Westfall",
	"Wetlands", "Winterspring",
}

local kept                -- saved, per guild : name -> "level|class|zone|first|last|times|state"
local zones               -- the zones to ask for, worked out once
local turn = 0            -- the last zone asked for, in turn
local asking              -- { zone, at, panels } : a scan the server has not answered yet
local lastAsk = -1000
Prospects.last = nil      -- what the last scan found : { zone, found, guildless, new, at }

------------------------------------------------------------------------------------------------------------
-- A line and back

local function Pack(entry)
	return table.concat({ entry.level, entry.class, entry.zone:gsub("|", ""), entry.first, entry.last, entry.times, entry.state }, "|")
end

local function Unpack(name, line)
	if type(name) ~= "string" or type(line) ~= "string" then return nil end
	local level, class, zone, first, last, times, state = line:match("^(%d*)|([A-Z]*)|([^|]*)|(%d+)|(%d+)|(%d+)|([CRN]?)$")
	if not level then return nil end
	return { name = name, level = tonumber(level) or 0, class = class, zone = zone, first = tonumber(first), last = tonumber(last), times = tonumber(times), state = state }
end

function Prospects.On()
	return Store.Setting("prospects") == true
end

function Prospects.Am()
	return ns.Officers.IsOfficer(ns.Me() or "")
end

-- Forget the oldest beyond the limit, and whoever was not seen for too long.
local function Prune()
	if not kept then return end
	local now, names = ns.Now(), {}
	for name, line in pairs(kept) do
		local entry = Unpack(name, line)
		if not entry or now - entry.last > Config.PROSPECTS_DAYS * 86400 or ns.Roster.Get(name) or (ns.Alts and ns.Alts.IsMine(name)) then
			kept[name] = nil
		else
			names[#names + 1] = entry
		end
	end
	if #names > Config.PROSPECTS_MOST then
		table.sort(names, function(a, b) return a.last < b.last end)
		for index = 1, #names - Config.PROSPECTS_MOST do kept[names[index].name] = nil end
	end
end

------------------------------------------------------------------------------------------------------------
-- Reading an answer

-- Take what a /who answered. Returns how many were found, how many had no guild, how many are new here.
local function Take(results)
	if not kept then return 0, 0, 0 end
	local now, guildless, new = ns.Now(), 0, 0
	local lowest = tonumber(Store.Setting("prospectLevel")) or 1
	for _, player in ipairs(results) do
		local name = player.name
		if name and name ~= ns.Me() then
			if player.guild ~= "" then
				kept[name] = nil -- found a guild of their own since
			elseif not ns.Roster.Get(name) and player.level >= lowest and not (ns.Alts and ns.Alts.IsMine(name)) then -- (0.42.0 : nor the account's own)
				guildless = guildless + 1
				local entry = Unpack(name, kept[name])
				if entry then
					entry.level, entry.zone, entry.last, entry.times = math.max(entry.level, player.level), player.zone, now, math.min(entry.times + 1, 999)
					if player.class ~= "" then entry.class = player.class end
				else
					new = new + 1
					entry = { level = player.level, class = player.class:gsub("[^A-Z]", ""), zone = player.zone, first = now, last = now, times = 1, state = "" }
				end
				kept[name] = Pack(entry)
			end
		end
	end
	Prune()
	return #results, guildless, new
end

local function Answered()
	if not Prospects.On() or not kept or not Prospects.Am() then
		asking = nil
		return
	end
	local found, guildless, new = Take(Compat.WhoResults())
	if asking then
		Prospects.last = { zone = asking.zone, found = found, guildless = guildless, new = new, at = ns.Now() }
		-- the game's own who window opens itself with an answer : closed again when it was Dawnwatch's question,
		-- then answers go back to chat (unless the player has that window open)
		local panels = asking.panels
		asking = nil
		ns.After(0, function()
			Compat.CloseWhoPanels(panels)
			Compat.WhoToChat()
		end)
	end
	ns.Fire("PROSPECTS_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- Asking

-- The zones asked for in turn : the client's own list where it gives one.
function Prospects.Zones()
	if not zones then zones = Compat.ZoneNames() or ZONES end
	return zones
end

-- The zone the player is in, by the game's name for it.
local function HereZone()
	for _, ask in ipairs({ "GetRealZoneText", "GetZoneText" }) do
		local text = Compat.Plain(Compat.Try(_G[ask]))
		if type(text) == "string" and text ~= "" then return U.Clean(text, 32) end
	end
	local here = ns.Geo.Here()
	local name = here and ns.Geo.MapName(here.map)
	-- ("Map 1429" is Geo's word for a map the game would not name)
	return type(name) == "string" and name ~= "" and not name:find("^Map [0-9]+$") and name or nil
end

-- The zone the next Scan asks for : the next in turn, or (prospectZone "here") the player's own.
function Prospects.NextZone()
	if Store.Setting("prospectZone") == "here" then return HereZone() end
	local list = Prospects.Zones()
	return list[(turn % #list) + 1]
end

-- Move the turn on or back (the < and > beside Scan).
function Prospects.Step(delta)
	local list = Prospects.Zones()
	turn = (turn + delta) % #list
	ns.Fire("PROSPECTS_CHANGED")
end

-- How long until Dawnwatch may ask again (0 : now).
function Prospects.Wait()
	return math.max(0, math.ceil(Config.WHO_GAP - (ns.Uptime() - lastAsk)))
end

-- Ask the server who is in the next zone. From the player's click only. Returns true and a sentence, or false
-- and why.
function Prospects.Scan()
	if not Prospects.Am() then return false, "Potential members are for officers." end
	if not Prospects.On() then return false, "Switch on Keep Potential Members first." end
	local state = Compat.WhoState()
	if state == "rule" then return false, "This realm's rules turn /who off: there is nothing to scan." end
	if state ~= "ok" then return false, "This client has no /who for addons." end
	if InCombatLockdown() then return false, "Not in a fight." end
	local wait = Prospects.Wait()
	if wait > 0 then return false, "The server answers one /who at a time: wait " .. wait .. " s." end
	local zone = Prospects.NextZone()
	if not zone then return false, "The game gives no name for where you are." end
	local lowest = math.max(1, tonumber(Store.Setting("prospectLevel")) or 1)
	-- the form of the game's own default /who (Blizzard_FriendsFrame\Camelot\FriendsFrame.lua:1448), its zone tag
	-- in the client's language
	local text = (Compat.GameText("WHO_TAG_ZONE") or "z-") .. '"' .. zone .. '" ' .. lowest .. "-" .. Compat.MaxLevel()
	local panels = Compat.WhoPanels()
	if not Compat.AskWho(text) then return false, "The game would not take the /who." end
	lastAsk = ns.Uptime()
	if Store.Setting("prospectZone") ~= "here" then turn = turn + 1 end
	asking = { zone = zone, at = lastAsk, panels = panels }
	local mine = asking
	ns.After(Config.WHO_WAIT, function()
		if asking ~= mine then return end
		asking = nil
		Compat.WhoToChat()
		Prospects.last = { zone = zone, found = 0, guildless = 0, new = 0, at = ns.Now(), unanswered = true }
		ns.Fire("PROSPECTS_CHANGED")
	end)
	ns.Fire("PROSPECTS_CHANGED")
	return true, "Asked who is in " .. zone .. "."
end

function Prospects.Asking()
	return asking and asking.zone or nil
end

------------------------------------------------------------------------------------------------------------
-- The list

-- filter : "new", "C", "R", "N", "all" (all but Not interested unless asked for), search : part of a name or zone.
function Prospects.List(filter, search)
	local out = {}
	for name, line in pairs(kept or {}) do
		local entry = Unpack(name, line)
		if entry then
			local wanted = (filter == "all" and entry.state ~= "N") or (filter == "new" and entry.state == "") or entry.state == filter
			if wanted and (not search or search == "" or U.Contains(name, search) or U.Contains(entry.zone, search)) then out[#out + 1] = entry end
		end
	end
	table.sort(out, function(a, b)
		if a.last ~= b.last then return a.last > b.last end
		return a.name < b.name
	end)
	return out
end

function Prospects.Get(name)
	return Unpack(name, kept and kept[name or ""])
end

function Prospects.Count()
	local count = 0
	for _ in pairs(kept or {}) do count = count + 1 end
	return count
end

function Prospects.Mark(name, state)
	local entry = Prospects.Get(name)
	if not entry or not Prospects.STATES[state] then return false, "They are not on the list any more." end
	entry.state = state
	kept[name] = Pack(entry)
	ns.Fire("PROSPECTS_CHANGED")
	return true
end

function Prospects.Forget(name)
	if not kept or not kept[name or ""] then return false, "They are not on the list any more." end
	kept[name] = nil
	ns.Fire("PROSPECTS_CHANGED")
	return true
end

function Prospects.Clear()
	if not kept then return false, "You are not in a guild." end
	for name in pairs(kept) do kept[name] = nil end
	Prospects.last = nil
	ns.Fire("PROSPECTS_CHANGED")
	return true
end

-- The officers' whisper to a potential member (Recruiting, Post), in a whisper to them : sent with the player's Enter.
function Prospects.Whisper(name)
	if not Prospects.Get(name) then return false, "They are not on the list any more." end
	local texts = ns.Posting and ns.Posting.Texts() or nil
	local text = texts and ns.Posting.Fill(texts.pitch, name) or ""
	if not Compat.DraftWhisper(name, text) then return false, "Could not open a whisper. Type /w " .. name end
	local entry = Prospects.Get(name)
	if entry.state == "" then Prospects.Mark(name, "C") end
	return true, "The whisper to " .. name .. " is in your chat box: press Enter to send it."
end

-- A recruit record for them (Recruiting, Recruits), with what /who told.
function Prospects.Recruit(name)
	local entry = Prospects.Get(name)
	if not entry then return false, "They are not on the list any more." end
	local id, why = ns.Recruits.Add(name)
	if not id then return false, why end
	if why ~= "already" then
		ns.Recruits.Set(id, { class = entry.class, level = entry.level, where = U.Clean("/who in " .. entry.zone, 40) })
	end
	Prospects.Mark(name, "R")
	return true, why == "already" and (name .. " has a recruit record already.") or (name .. " is on Recruits now, found with /who in " .. entry.zone .. ".")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	kept = Store.GuildPart("prospects")
	Prune()
	ns.Fire("PROSPECTS_CHANGED")
end

function Prospects.Describe()
	local state = Compat.WhoState()
	return (Prospects.On() and "on" or "off") .. ", " .. Prospects.Count() .. " kept; /who " .. (state == "ok" and "allowed" or (state == "rule" and "turned off by this realm's rules" or "missing"))
		.. "; zones " .. #Prospects.Zones() .. (zones == ZONES and " (Dawnwatch's list)" or " (the game's)")
end

function Prospects.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.OnEvent("WHO_LIST_UPDATE", Answered)
	-- someone on the list joined the guild : they are a member now, not a potential one
	ns.Listen("ROSTER_CHANGED", function()
		local before = Prospects.Count()
		Prune()
		if Prospects.Count() ~= before then ns.Fire("PROSPECTS_CHANGED") end
	end)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "prospects" or key == "prospectZone" or key == "prospectLevel" then ns.Fire("PROSPECTS_CHANGED") end
	end)
end
