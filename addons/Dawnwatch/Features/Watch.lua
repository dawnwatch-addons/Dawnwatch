-- Dawnwatch: the watch list. Hostile players this client was allowed to see, kept on this character only
-- and never sent to anyone (a rally call is what shares an enemy, when the caller chooses to).
--
-- What the client allows : the combat log is closed to addons here, so nobody is "seen attacking". A hostile
-- player is seen when they are the target, the focus, under the mouse, or have a nameplate, and only when
-- the game does not hide their name. Where they were seen is where the player stood at that moment : the
-- client gives no position for another player.
--
-- Two things are worked out from what little there is, and both say "unknown" rather than guess :
--   * who struck first in an encounter : "you" when the player's own attack on that enemy came before any
--     damage to the player ; "them" when the player was hurt before attacking, exactly one hostile player was
--     seen in the encounter, and that player was aiming at the player ; otherwise unknown.
--   * who killed the player : counted against an enemy only when the game's own death recap names them as the
--     killing blow, or when the player names them (in the Watch tab, or by sending a rally call from the
--     place of the death with that enemy chosen). A likely name is offered, never counted by itself.
--
-- The death recap is the one thing here that says who struck : the last blows before a death, by name. Where
-- it can be read, a death is a player's doing only if a hostile player struck one of those blows ; a death by
-- creatures alone counts towards nothing, whoever stood by with the player in their sights. Where it cannot
-- be read, "was aiming at the player in the fight" is all there is.
--
-- Two things are told to the rest of the addon : DEATH_READ (the death, once the recap has been looked at),
-- and "killed twice" (PLAYER_HUNTED), when the same hostile player was on the player at two deaths not long
-- apart. Features\Rally.lua makes a call of that.
local ADDON, ns = ...

local Config, U, Compat, Geo, Store = ns.Config, ns.Util, ns.Compat, ns.Geo, ns.Store

local Watch = ns.Part("Watch")

local players, deaths = {}, {}
local encounter           -- { start, ended, damageAt, actAt, actTarget, hostiles = { [name] = { aimed, at } } }
local lastDamage, lastAct, lastActTarget   -- lastDamage and lastAct are { at = game time, order = n }
local order = 0           -- events are told apart by the order they came in : two can share an instant
local dirty = false
local plates = {}         -- nameplate token -> the hostile player's name, or true when the game hides the name
local peak = { count = 0, at = -1000 }   -- the most enemies counted at once lately
local fought = {}         -- name -> game time of the player's last attack on them

local function Touch()
	if dirty then return end
	dirty = true
	ns.After(0.5, function()
		dirty = false
		ns.Fire("WATCH_CHANGED")
	end)
end

------------------------------------------------------------------------------------------------------------
-- Seeing someone

function Watch.Observe(unit, how)
	if type(unit) ~= "string" or Compat.IsSecret(unit) then return nil end
	local found = Compat.HostilePlayer(unit)
	if not found then return nil end
	local now = ns.Now()
	local entry = players[found.name]
	if not entry then
		-- until 0.10.2 a hostile player was kept under their first name alone : the one seen now under their whole
		-- name takes that entry over, with what was known (two players of one first name were one entry then)
		local first = U.FirstName(found.name)
		local old = first ~= found.name and players[first] or nil
		if old and (not old.class or not found.class or old.class == found.class) then
			players[first], entry = nil, old
			entry.name = found.name
			players[found.name] = entry
		end
	end
	if not entry then
		-- where the watch rests (a battleground, a neutral town) the other side is just standing about : only
		-- someone the player targets is put on the list there
		if how ~= "target" and ns.Spy and ns.Spy.OffHere() then return nil end
		entry = { name = found.name, first = now, seen = 0, deaths = 0 }
		players[found.name] = entry
	end
	if found.class then entry.class = found.class end
	if found.level then entry.level = found.level end
	if found.race then entry.race = found.race end
	if found.guild then entry.guild = found.guild end
	local gap = now - (entry.last or 0)
	if gap > 60 then entry.seen = (entry.seen or 0) + 1 end
	entry.last, entry.how = now, how
	local here = Geo.Here()
	if here then entry.map, entry.x, entry.y, entry.place = here.map, here.x, here.y, here.place end
	if encounter and not encounter.ended then
		local hostile = encounter.hostiles[found.name] or {}
		hostile.at = ns.Uptime()
		if Compat.TargetsPlayer(unit) == true then hostile.aimed = true end
		encounter.hostiles[found.name] = hostile
	end
	Touch()
	ns.Fire("ENEMY_SEEN", entry, how, gap)
	return entry
end

------------------------------------------------------------------------------------------------------------
-- How many are about. Counted from what the client shows : every hostile player with a nameplate in view
-- (one whose name the game hides is counted without a name), and those targeted, focused or pointed at in the
-- last moments. The most counted at once is remembered a while : a death empties the view, and the call that
-- follows it should still say how many there were.

local function Count()
	local now, seen, count = ns.Now(), {}, 0
	for unit, name in pairs(plates) do
		if Compat.Plain(Compat.Try(UnitExists, unit)) == false then
			plates[unit] = nil -- gone without the game saying so
		elseif name == true then
			count = count + 1
		elseif not seen[name] then
			seen[name], count = true, count + 1
		end
	end
	-- whoever the player holds as target or focus is about, however long ago they were first seen
	for _, unit in ipairs({ "target", "focus" }) do
		local found = Compat.HostilePlayer(unit)
		if found and not seen[found.name] then seen[found.name], count = true, count + 1 end
	end
	for name, entry in pairs(players) do
		if not seen[name] and now - (entry.last or 0) <= Config.NEAR_WINDOW then seen[name], count = true, count + 1 end
	end
	return count, seen
end

local function Mark()
	local count, seen = Count()
	local now = ns.Uptime()
	if count >= peak.count or now - peak.at > Config.NEAR_PEAK then peak.count, peak.at = count, now end
	return count, seen
end

-- Who is aiming at the player right now, by name, as far as the client says ; and whether it would not say
-- of someone.
local function Aiming()
	local out, untold = {}, false
	local function Look(unit, name)
		local aims = Compat.TargetsPlayer(unit)
		if aims == true and name then out[name] = true elseif aims == nil then untold = true end
	end
	for unit, name in pairs(plates) do Look(unit, name ~= true and name or nil) end
	for _, unit in ipairs({ "target", "focus", "mouseover" }) do
		local found = Compat.HostilePlayer(unit)
		if found then Look(unit, found.name) end
	end
	if encounter then
		for name, hostile in pairs(encounter.hostiles) do
			if hostile.aimed then out[name] = true end
		end
	end
	return out, untold
end

-- { count = the most counted lately, now = in view this moment, named = entries (the ones aiming at the player
-- first), aimed = the entry of one aiming at the player, or nil }
function Watch.Near()
	local count, seen = Mark()
	local aiming = Aiming()
	local named = {}
	for name in pairs(seen) do
		if players[name] then named[#named + 1] = players[name] end
	end
	table.sort(named, function(a, b)
		local aimedA, aimedB = aiming[a.name] or false, aiming[b.name] or false
		if aimedA ~= aimedB then return aimedA end
		if (a.last or 0) ~= (b.last or 0) then return (a.last or 0) > (b.last or 0) end
		return a.name < b.name
	end)
	return { count = math.max(count, peak.count), now = count, named = named, aimed = named[1] and aiming[named[1].name] and named[1] or nil }
end

-- Seconds since a hostile player was last seen : 0 while one is in view, nil when none was ever seen.
function Watch.Quiet()
	Count() -- drops nameplates that went without the game saying so
	if next(plates) ~= nil or Compat.HostilePlayer("target") then return 0 end
	local last
	for _, entry in pairs(players) do
		if entry.last and (not last or entry.last > last) then last = entry.last end
	end
	if not last then return nil end
	return math.max(0, ns.Now() - last)
end

------------------------------------------------------------------------------------------------------------
-- Encounters : who struck first

local function Verdict(name)
	local e = encounter
	if not e then return "unknown" end
	if e.actAt and e.actTarget == name and (not e.damageAt or e.actAt < e.damageAt) then return "you" end
	local hostile = e.hostiles[name]
	if e.damageAt and (not e.actAt or e.damageAt < e.actAt) and U.Count(e.hostiles) == 1 and hostile and hostile.aimed then return "them" end
	return "unknown"
end

local function Close()
	if not encounter then return end
	local now = ns.Now()
	for name in pairs(encounter.hostiles) do
		local entry = players[name]
		if entry then entry.opener, entry.openerAt = Verdict(name), now end
	end
	encounter = nil
	Touch()
end

local function CombatStarts()
	local now = ns.Uptime()
	if encounter and encounter.ended and now - encounter.ended < Config.ENCOUNTER_QUIET then
		encounter.ended = nil -- the same fight goes on
		return
	end
	Close()
	encounter = { start = now, hostiles = {} }
	-- the blow that started it can arrive a moment before the game says "in combat"
	if lastDamage and now - lastDamage.at < 2 then encounter.damageAt = lastDamage.order end
	if lastAct and now - lastAct.at < 2 then encounter.actAt, encounter.actTarget = lastAct.order, lastActTarget end
	Watch.Observe("target", "target")
	-- the ones already in view when the fight began belong to it
	for unit, name in pairs(plates) do
		if name ~= true then Watch.Observe(unit, "nameplate") end
	end
end

local function CombatEnds()
	if not encounter then return end
	encounter.ended = ns.Uptime()
	local mine = encounter
	ns.After(Config.ENCOUNTER_QUIET, function()
		if encounter == mine and mine.ended then Close() end
	end)
end

local function Hurt(_, kind)
	if Compat.IsSecret(kind) or kind ~= "WOUND" then return end
	order = order + 1
	lastDamage = { at = ns.Uptime(), order = order }
	if encounter and not encounter.damageAt then encounter.damageAt = order end
end

local function Acted(harmfulKnown)
	local found = Compat.HostilePlayer("target")
	if not found then return end
	order = order + 1
	lastAct, lastActTarget = { at = ns.Uptime(), order = order }, found.name
	fought[found.name] = ns.Uptime()
	if encounter and not encounter.actAt then encounter.actAt, encounter.actTarget = order, lastActTarget end
end

local function Cast(_, _, spellID)
	-- only a spell the client calls harmful counts as an attack ; when it will not say, nothing is assumed
	if Compat.IsSecret(spellID) or type(spellID) ~= "number" then return end
	if not (C_Spell and C_Spell.IsSpellHarmful) then return end
	if Compat.Plain(Compat.Try(C_Spell.IsSpellHarmful, spellID)) == true then Acted() end
end

function Watch.Opener(entry)
	if encounter and encounter.hostiles[entry.name] then return Verdict(entry.name) end
	return entry.opener or "unknown"
end

------------------------------------------------------------------------------------------------------------
-- Deaths

local function Count(death, name, evidence)
	if death.counted then return false end
	death.by, death.evidence, death.counted = name, evidence, true
	local entry = players[name]
	if not entry then
		entry = { name = name, first = death.at, last = death.at, seen = 0, deaths = 0 }
		players[name] = entry
	end
	entry.deaths = (entry.deaths or 0) + 1
	Touch()
	return true
end

-- Killed twice. The same hostile player was on the player at this death and at an earlier one not long ago :
-- named by the game's recap or by the player, or seen aiming at them in the fight. Who dealt the blow an addon
-- is not told here, so this is "very likely" and no death is counted against anyone for it. Each death belongs
-- to one pair only : it is told at every second death, not at every death after the first.
local function Suspects(death)
	local names = {}
	if type(death.by) == "string" then names[death.by] = true end
	for _, name in ipairs(type(death.on) == "table" and death.on or {}) do
		if type(name) == "string" then names[name] = true end
	end
	return names
end

local function Twice(death)
	if death.paired or death.safe then return nil end
	-- the one the game or the player named comes first, then the rest in the list's own order
	local mine = {}
	if type(death.by) == "string" then mine[#mine + 1] = death.by end
	for _, name in ipairs(death.on or {}) do mine[#mine + 1] = name end
	if #mine == 0 then return nil end
	for _, earlier in ipairs(deaths) do
		local apart = death.at - (tonumber(earlier.at) or 0)
		if earlier ~= death and not earlier.paired and not earlier.safe and apart >= 0 and apart <= Config.REPEAT_WINDOW then
			local theirs = Suspects(earlier)
			for _, name in ipairs(mine) do
				if theirs[name] then
					death.paired, earlier.paired = true, true
					ns.Fire("PLAYER_HUNTED", name, death, earlier)
					return name
				end
			end
		end
	end
	return nil
end

-- A name out of the death recap, as an entry of the list. The list holds what UnitName gave for a hostile
-- player, which on this client is one word. In what form the recap writes a player's name is not known (in two
-- days of the maker's play no recap name ever equalled a listed one), so a name of several words is also tried
-- by its first word, against someone seen in the last minutes only : a creature's name may begin with a word
-- some player is called.
local function Listed(name)
	if players[name] then return players[name] end
	local first = U.FirstName(name)
	local entry = first ~= "" and first ~= name and players[first] or nil
	if entry and ns.Now() - (entry.last or 0) <= Config.ENEMY_RECENT then return entry end
	return nil
end

-- What the death recap says of this death. Where it says anything, it decides who was on the player : the
-- hostile players among the last blows, the killing blow's first ; none, and the death is the creatures' doing.
-- death.rc keeps what was found as numbers, without a name, for the self-check and for reading back from disk.
local function Recap(death)
	local blows, newest = Compat.DeathRecap()
	if not blows then return end
	local me = ns.Me()
	local on, seen, told = {}, {}, false
	local facts = { n = #blows, players = 0, creatures = 0, pets = 0, hidden = 0, listed = 0, words = 0 }
	for _, blow in ipairs(blows) do
		local name, kind = blow.name, blow.kind
		if name or kind then told = true end
		if kind then facts.kinds = true end
		if name then
			local _, spaces = name:gsub(" ", " ")
			if spaces + 1 > facts.words then facts.words = spaces + 1 end
		end
		local entry = name and Listed(name) or nil
		local what
		if name and me and (name == me or name == U.FirstName(me)) then
			what = "self"
		elseif kind == "player" or (kind == nil and entry) then
			what = "player"
			facts.players = facts.players + 1
			if entry then facts.listed = facts.listed + 1 end
			local as = entry and entry.name or name
			if as and not seen[as] then
				seen[as] = true
				on[#on + 1] = as
			end
			if blow.killing and entry then Count(death, entry.name, "the death recap") end
		elseif kind == "pet" then
			what = "pet"
			facts.pets = facts.pets + 1
		elseif kind == "creature" or name then
			what = "creature" -- named, and not known to be a player
			facts.creatures = facts.creatures + 1
		else
			what = "hidden"
			facts.hidden = facts.hidden + 1
		end
		if blow.killing then facts.kb = what end
	end
	if type(newest) == "number" then
		-- how old the newest blow is, by whichever of the client's clocks the recap keeps time with
		local best
		for _, clock in ipairs({ ns.Now(), type(time) == "function" and time() or false, type(GetTime) == "function" and GetTime() or false }) do
			if type(clock) == "number" and (not best or math.abs(clock - newest) < best) then best = math.abs(clock - newest) end
		end
		facts.age = best and math.floor(best + 0.5) or nil
	end
	death.rc = facts
	if not told then return end -- every source hidden : as good as no recap
	death.recap = true
	while #on > Config.REPEAT_NAMES do table.remove(on) end
	death.on = on
	if #on > 0 then
		death.pvp = true
	elseif facts.pets == 0 and facts.hidden == 0 then
		death.pve = true -- creatures, the fall, the fire : nobody's kill
	end
end

local function Died(site)
	local now = ns.Now()
	local death = { at = now }
	if site then death.map, death.x, death.y, death.place = site.map, site.x, site.y, site.place end
	death.count = Watch.Near().count -- how many were about, before the view empties
	-- a death in a battleground or a neutral town counts towards no call (for those who left that switched on)
	if ns.Spy and ns.Spy.CallsOffHere() then death.safe = true end
	-- who was on the player : every hostile player seen aiming at them in this fight, or aiming at them now
	local on = {}
	for name in pairs((Aiming())) do on[#on + 1] = name end
	table.sort(on, function(a, b)
		local lastA, lastB = players[a] and players[a].last or 0, players[b] and players[b].last or 0
		if lastA ~= lastB then return lastA > lastB end
		return a < b
	end)
	death.on = on
	-- a likely name : the one hostile player of this encounter who was aiming at the player
	if encounter then
		local only, count, aimers = nil, 0, 0
		for name, hostile in pairs(encounter.hostiles) do
			count = count + 1
			if hostile.aimed then only, aimers = name, aimers + 1 end
		end
		if count == 1 and only then death.likely = only end
		-- the one enemy who was aiming at the player, others about or not : offered as the attacker in a call
		-- from the place of the death, and nothing more than offered
		if aimers == 1 then death.aimer = only end
	end
	if death.aimer then
		for index, name in ipairs(on) do
			if name == death.aimer then table.insert(on, 1, table.remove(on, index)) break end
		end
	end
	while #on > Config.REPEAT_NAMES do table.remove(on) end
	table.insert(deaths, 1, death)
	while #deaths > 30 do table.remove(deaths) end
	Close()
	-- the game's own recap, when an addon may read it : the killing blow by a hostile player we have seen
	ns.After(0.6, function()
		Recap(death)
		ns.Fire("DEATH_READ", death)
		Twice(death)
	end)
	Touch()
end

-- The player names who killed them (the newest death, or the one given).
function Watch.NameKiller(name, death)
	death = death or deaths[1]
	if not death or type(name) ~= "string" or name == "" then return false end
	return Count(death, name, "named by you")
end

function Watch.LastDeath()
	return deaths[1]
end

------------------------------------------------------------------------------------------------------------
-- Reading

function Watch.List()
	local out = {}
	for _, entry in pairs(players) do out[#out + 1] = entry end
	table.sort(out, function(a, b)
		if (a.last or 0) ~= (b.last or 0) then return (a.last or 0) > (b.last or 0) end
		return a.name < b.name
	end)
	return out
end

-- Hostile players seen within the last `seconds`, the ones aiming at the player first.
function Watch.Recent(seconds)
	local now, out = ns.Now(), {}
	for _, entry in pairs(players) do
		if now - (entry.last or 0) <= seconds then out[#out + 1] = entry end
	end
	local hostiles = encounter and encounter.hostiles or {}
	table.sort(out, function(a, b)
		local aimedA, aimedB = hostiles[a.name] and hostiles[a.name].aimed or false, hostiles[b.name] and hostiles[b.name].aimed or false
		if aimedA ~= aimedB then return aimedA end
		if a.last ~= b.last then return a.last > b.last end
		return a.name < b.name
	end)
	return out
end

function Watch.Get(name)
	return players[name]
end

-- Did the player attack that enemy within the last `seconds` ?
function Watch.Fought(name, seconds)
	local at = fought[name]
	return at ~= nil and ns.Uptime() - at <= seconds
end

-- An entry for a name known otherwise than by sight (an import, a list) : made if there is none.
function Watch.Ensure(name)
	if type(name) ~= "string" or name == "" then return nil end
	if not players[name] then
		players[name] = { name = name, first = ns.Now(), seen = 0, deaths = 0 }
		Touch()
	end
	return players[name]
end

function Watch.Forget(name)
	players[name] = nil
	Touch()
end

local function Prune()
	local now, list = ns.Now(), Watch.List()
	for index, entry in ipairs(list) do
		if index > Config.WATCH_MAX or now - (entry.last or 0) > Config.WATCH_KEPT then players[entry.name] = nil end
	end
end

------------------------------------------------------------------------------------------------------------

function Watch.Init()
	local watch = Store.Char().watch
	players, deaths = watch.players, watch.deaths
	for name, entry in pairs(players) do
		if type(entry) ~= "table" or entry.name ~= name then players[name] = nil end
	end
	Prune()

	ns.OnEvent("PLAYER_TARGET_CHANGED", function() Watch.Observe("target", "target") end)
	-- (0.48.0) the guild of someone in view, told after their name
	ns.OnEvent("PLAYER_GUILD_UPDATE", function(unit)
		if type(unit) == "string" and not Compat.IsSecret(unit) and unit ~= "player" then Watch.Observe(unit, "nameplate") end
	end)
	ns.OnEvent("PLAYER_FOCUS_CHANGED", function() Watch.Observe("focus", "focus") end)
	ns.OnEvent("UPDATE_MOUSEOVER_UNIT", function() Watch.Observe("mouseover", "mouseover") end)
	ns.OnEvent("NAME_PLATE_UNIT_ADDED", function(unit)
		if type(unit) ~= "string" or Compat.IsSecret(unit) then return end
		local entry = Watch.Observe(unit, "nameplate")
		plates[unit] = entry and entry.name or (Compat.HostileUnit(unit) and true or nil)
		if plates[unit] then
			Mark()
			Touch()
		end
	end)
	ns.OnEvent("NAME_PLATE_UNIT_REMOVED", function(unit)
		if type(unit) ~= "string" or Compat.IsSecret(unit) or not plates[unit] then return end
		plates[unit] = nil
		Touch()
	end)
	ns.Listen("ENTERING_WORLD", function() plates = {} end) -- another zone, another view
	ns.OnEvent("PLAYER_REGEN_DISABLED", CombatStarts)
	ns.OnEvent("PLAYER_REGEN_ENABLED", CombatEnds)
	ns.OnEvent("PLAYER_SWING", function() Acted() end)
	ns.OnPlayerEvent("UNIT_COMBAT", Hurt)
	ns.OnPlayerEvent("UNIT_SPELLCAST_SUCCEEDED", Cast)
	ns.Listen("PLAYER_DIED", Died)
end
