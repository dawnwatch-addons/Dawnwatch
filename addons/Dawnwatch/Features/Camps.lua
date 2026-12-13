-- Dawnwatch: Crimson Field Camps. A guildmate lights a camp and tells the guild what is ready there.
--
-- A camp belongs to whoever reported it (the same rule as rally calls : the owner's name is in the id). The
-- owner can update it or pack it up. It is gone 30 minutes after its last update. One camp per guildmate.
--
-- Who sees a camp's pin : guildmates standing on the same zone map, and within Config.CAMP_RANGE_YARDS when
-- the range gate is on (Settings) AND this client's map-to-world conversion has been checked this session
-- (Geo.CheckConversion). When the conversion cannot be checked the gate cannot be applied : pins then show
-- for the whole zone map, and Camps.RangeNote() says so.
--
-- A camp reports itself (Settings, Automatic ; each part has its own switch) :
--   * the player lights a campfire, or puts up a tent or a chair : the cast is recognised (Config.CAMP_CASTS)
--     and the camp is reported where the player stands, with the fire's grade as its tier.
--   * the player sits down by a fire : this game puts a one-minute countdown on whoever sits by a campfire
--     (Config.CAMP_SIT_AURAS), whoever lit it. A fire nobody has reported is put on the guild's map ; the
--     player's own camp is renewed while they sit by it.
--   * the player walks away from a camp that reported itself : it is packed up.
--   * the player puts something down (an iron oven, an anvil, a loom : Config.CAMP_THINGS) : at their own camp it is
--     added to what is ready ; at a guildmate's camp it is told to the guild (message CA), every copy of that camp
--     shows it at once, and the camp's owner adds it to the camp itself ; where no camp stands, it makes one.
-- An addon cannot see a fire in the world : it sees the player's own cast, and the countdown on the player.
-- So a fire is known when someone with Dawnwatch lights it or sits by it, and not before.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Geo, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Geo, ns.Store

local Camps = ns.Part("Camps")

-- Something put down at a guildmate's camp : the camp, the word, and the grade of a fire when it is one.
P.Define("CA", { { "id", P.Id, P.REQUIRED }, { "thing", P.Text(30), P.REQUIRED }, { "fire", P.Int(0, 9, 0) } })

local camps = {}          -- id -> { id, owner, rev, status = "O" | "P", map, x, y, tier, ready, building, got,
                          --         how = "L" lit | "S" sat by | "-", auto = reported by itself (the owner's copy only) }
local resent = {}
Camps.rejected = {}
Camps.castSeen = nil      -- { spell, name, at, what } : the last cast recognised as building a camp
Camps.castLog = {}        -- the player's last casts with "camp" in their name, known or not : { spell, name, known }
Camps.sitting = false     -- a campfire's countdown stands on the player
local awaySince           -- game time the player was first seen away from their own camp

local function Reject(reason)
	Camps.rejected[reason] = (Camps.rejected[reason] or 0) + 1
end

function Camps.IsStanding(camp, now)
	return camp.status == "O" and (now or ns.Now()) < camp.rev + Config.CAMP_TTL
end

function Camps.IsMine(camp)
	return camp.owner == ns.Me()
end

function Camps.Mine()
	local now = ns.Now()
	for _, camp in pairs(camps) do
		if Camps.IsMine(camp) and Camps.IsStanding(camp, now) then return camp end
	end
	return nil
end

function Camps.TierName(tier)
	return Config.CAMP_TIERS[tier] or ("Tier " .. tostring(tier))
end

function Camps.Site(camp)
	return { map = camp.map, x = camp.x, y = camp.y }
end

-- Every standing camp, newest update first.
function Camps.List()
	local now, out = ns.Now(), {}
	for _, camp in pairs(camps) do
		if Camps.IsStanding(camp, now) then out[#out + 1] = camp end
	end
	table.sort(out, function(a, b)
		if a.rev ~= b.rev then return a.rev > b.rev end
		return a.id < b.id
	end)
	return out
end

-- Is the range gate in force, and if not, why.
function Camps.RangeGated()
	return Store.Setting("campRangeGate") and Geo.RangeTrusted()
end

function Camps.RangeNote()
	if not Store.Setting("campRangeGate") then return "Range limit off: camps show across the whole zone map." end
	if Geo.RangeTrusted() then return "Camps show within " .. Config.CAMP_RANGE_YARDS .. " yards on your zone map." end
	local why = Geo.conversion and Geo.conversion.why or "not checked yet (no map position here)"
	return "Range limit not applied: this client's distance in yards is unverified (" .. why .. "). Camps show across the whole zone map."
end

-- Camps the player should see pins for : same zone map, and in range when the gate is in force.
function Camps.Visible()
	local here = Geo.Here()
	local out = {}
	if not here then return out end
	local gated = Camps.RangeGated()
	for _, camp in ipairs(Camps.List()) do
		if camp.map == here.map then
			local yards = Geo.RangeTrusted() and Geo.Yards(here, Camps.Site(camp)) or nil
			if not gated or (yards and yards <= Config.CAMP_RANGE_YARDS) or Camps.IsMine(camp) then
				out[#out + 1] = { camp = camp, yards = yards }
			end
		end
	end
	return out
end

local function Changed(id)
	-- a camp packed up is not pointed at any more by the game's waypoint (0.18.4)
	local camp = id and camps[id]
	if camp and camp.status ~= "O" then Geo.ClearWaypointAt(Camps.Site(camp)) end
	ns.Fire("CAMPS_CHANGED", id)
	ns.Fire("PINS_CHANGED")
end

local function Announce(camp, prio)
	return Comms.Send("C", { id = camp.id, rev = camp.rev, status = camp.status, map = camp.map, x = camp.x, y = camp.y,
		tier = camp.tier, ready = camp.ready, building = camp.building, how = camp.how }, { prio = prio or 2, key = "C:" .. camp.id })
end

-- Is that place the camp's own spot ? In yards where they can be trusted, by the map otherwise.
local function Same(camp, site)
	if camp.map ~= site.map then return false end
	if Geo.RangeTrusted() then
		local yards = Geo.Yards(Camps.Site(camp), site)
		if yards then return yards <= Config.CAMP_SAME_YARDS end
	end
	return math.abs(camp.x - site.x) <= Config.CAMP_SAME_MAP and math.abs(camp.y - site.y) <= Config.CAMP_SAME_MAP
end

-- The standing camp at a place : the player's own before a guildmate's. nil when none is known there.
function Camps.At(site)
	local found
	for _, camp in ipairs(Camps.List()) do
		if Same(camp, site) then
			if Camps.IsMine(camp) then return camp end
			found = found or camp
		end
	end
	return found
end

-- A camp as one line of guild chat : plain words.
function Camps.ChatText(camp)
	local text = (Camps.IsMine(camp) and "My camp is at " or (camp.owner .. "'s camp is at ")) .. Geo.Describe(Camps.Site(camp), true) .. ": " .. Camps.TierName(camp.tier) .. "."
	local ready = Camps.ReadyText(camp)
	if ready ~= "" then text = text .. " Ready: " .. ready .. "." end
	if camp.building ~= "" then text = text .. " Under construction: " .. camp.building .. "." end
	return U.Bytes(U.Clean(text), 250)
end

-- Report a camp, or update the player's standing one. draft = { site, tier, ready, building } ; a camp that
-- reports itself adds how ("L" the player lit it, "S" the player sat down by it) and auto = true.
function Camps.Report(draft)
	local me = ns.Me()
	if not me or not ns.Guild() then return nil, "You are not in a guild." end
	local camp = Camps.Mine()
	local site = draft.site or (camp and Camps.Site(camp))
	if not (site and Geo.Valid(site.map, site.x, site.y)) then return nil, "There is no map position to report." end
	local fresh = camp == nil
	if fresh then
		local now = ns.Now()
		local nonce = (tonumber(Store.Char().revs.nonce) or 0) + 1
		Store.Char().revs.nonce = nonce
		camp = { id = P.MakeId(me, now, nonce), owner = me, got = now }
	end
	camp.rev, camp.status = Store.NextRev("camp"), "O"
	camp.map, camp.x, camp.y = site.map, site.x, site.y
	camp.tier = U.Clamp(math.floor(tonumber(draft.tier) or camp.tier or 1), 1, math.min(9, #Config.CAMP_TIERS))
	camp.ready, camp.building = U.Clean(draft.ready or "", 60), U.Clean(draft.building or "", 60)
	camp.how = (draft.how == "L" or draft.how == "S") and draft.how or (camp.how == "L" and "L" or "-")
	camp.auto = draft.auto and true or nil -- a report by hand makes the camp the player's own to pack up
	awaySince = nil
	local sent, why = Announce(camp)
	if not sent then return nil, "The camp could not be reported: " .. tostring(why) .. "." end
	camps[camp.id] = camp
	Changed(camp.id)
	return camp.id
end

function Camps.PackUp(id)
	local camp = camps[id]
	if not camp then return false, "That camp is gone." end
	if not Camps.IsMine(camp) then return false, "Only the camp's owner can pack it up." end
	if not Camps.IsStanding(camp) then return false, "That camp is gone already." end
	camp.status, camp.rev = "P", Store.NextRev("camp")
	Announce(camp)
	Changed(id)
	return true
end

Comms.On("C", function(data, sender)
	if P.OwnerOf(data.id) ~= sender then return Reject("not the owner") end
	local now = ns.Now()
	if data.rev > now + Config.RALLY_FUTURE_SLACK then return Reject("dated ahead") end
	if data.rev + Config.CAMP_TTL < now then return Reject("too old") end
	local camp = camps[data.id]
	if camp then
		if data.rev <= camp.rev then return Reject("not newer") end
		if camp.status == "P" and data.status == "O" then return Reject("already packed up") end
	else
		camp = { id = data.id, owner = sender, got = now }
		camps[data.id] = camp
		if data.status == "O" then ns.Fire("CAMP_NEW", data.id) end
	end
	camp.rev, camp.status, camp.map, camp.x, camp.y = data.rev, data.status, data.map, data.x, data.y
	camp.tier, camp.ready, camp.building, camp.how = data.tier, data.ready, data.building, data.how
	-- what guildmates put down there that the owner has now written in is no longer theirs to show
	if type(camp.extra) == "table" then
		for word in pairs(camp.extra) do
			if U.Contains(camp.ready or "", word) then camp.extra[word] = nil end
		end
	end
	-- one camp per guildmate : a newer one replaces the older
	if camp.status == "O" then
		for id, other in pairs(camps) do
			if id ~= camp.id and other.owner == sender and other.status == "O" and other.rev < camp.rev then other.status = "P" end
		end
	end
	Changed(camp.id)
	-- Two guildmates sat down by the same unreported fire at the same moment : one pin is enough. Whoever lit
	-- the fire keeps theirs ; of two who only sat by it, the earlier report stays. Both clients work this out
	-- alike, so exactly one of them packs up.
	local mine = Camps.Mine()
	if mine and mine.auto and mine.how == "S" and camp.status == "O" and Same(mine, Camps.Site(camp)) then
		local _, theirs, theirNonce = P.ParseId(camp.id)
		local _, ours, ourNonce = P.ParseId(mine.id)
		if camp.how == "L" or theirs < ours or (theirs == ours and (camp.owner < mine.owner or (camp.owner == mine.owner and theirNonce < ourNonce))) then
			Camps.PackUp(mine.id)
		end
	end
end)

Comms.On("Q", function(data)
	if not data.scope:find("C", 1, true) then return end
	local mine = Camps.Mine()
	if not mine then return end
	local now = ns.Uptime()
	if resent.at and now - resent.at < Config.SYNC_REPLY_FLOOR then return end
	resent.at = now
	ns.After(ns.Random(1, 8), function()
		if camps[mine.id] == mine and Camps.IsStanding(mine) then Announce(mine, 3) end
	end)
end)

------------------------------------------------------------------------------------------------------------
-- A camp that reports itself

-- "fire" and "tent" : "fire, tent". What is there already stays as it was written.
local function With(ready, word)
	if ready == "" then return word end
	if U.Contains(ready, word) then return ready end
	local longer = ready .. ", " .. word
	if #longer > 60 then return ready end
	return longer
end

-- "an iron oven", "a loom"
local function Article(word)
	return (word:find("^[aeiouAEIOU]") and "an " or "a ") .. word
end

-- What is ready at a camp : what its owner wrote, then what guildmates put down there since.
function Camps.ReadyText(camp)
	local words, extra = {}, {}
	if camp.ready and camp.ready ~= "" then words[1] = camp.ready end
	for word, by in pairs(type(camp.extra) == "table" and camp.extra or {}) do extra[#extra + 1] = word .. " (put down by " .. by .. ")" end
	table.sort(extra)
	for _, word in ipairs(extra) do words[#words + 1] = word end
	return table.concat(words, ", ")
end

-- Something put down at a camp by someone who does not own it. The owner's client adds it to the camp and
-- tells everyone ; any other keeps it beside the camp until the owner has.
local function Added(camp, word, fire, by)
	if not Camps.IsStanding(camp) or word == "" then return end
	if Camps.IsMine(camp) then
		local ready = With(camp.ready, word)
		if ready == camp.ready and fire <= camp.tier then return end
		if Camps.Report({ site = Camps.Site(camp), tier = math.max(camp.tier, fire), ready = ready, building = camp.building, how = camp.how, auto = camp.auto }) then
			ns.Notify("own", by .. " put down " .. Article(word) .. " at your camp: it is on the camp's list.")
		end
		return
	end
	if U.Contains(camp.ready or "", word) then return end
	if type(camp.extra) ~= "table" then camp.extra = {} end
	if camp.extra[word] then return end
	camp.extra[word] = by
	Changed(camp.id)
end

Comms.On("CA", function(data, sender)
	local camp = camps[data.id]
	if not camp then return Reject("added to an unknown camp") end
	if sender == camp.owner then return end -- the owner tells its camp whole
	Added(camp, U.Clean(data.thing or "", 30), U.Clamp(tonumber(data.fire) or 0, 0, 9), sender)
end)

-- Said once a camp went on the map by itself, and the first time ever with how to change that.
local function Told(kind, site)
	ns.Notify("own", (kind == "spotted" and "The fire you sat down by is on the guild's map: " or "Your camp is on the guild's map: ")
		.. Geo.Describe(site) .. ". /dw camp adds a word or packs it up.")
	if type(Store.db.told) ~= "table" then Store.db.told = {} end
	if not Store.db.told.campAuto then
		Store.db.told.campAuto = true
		ns.Notify("own", "Dawnwatch reports campfires by itself, and takes yours off the map when you walk away. Settings, Automatic, changes that.")
	end
end

-- what = { fire = tier }, { thing = "tent" } or { spotted = true }. Returns the camp's id and "lit" or
-- "spotted" when a camp went on the map that was not there, the id alone when the player's own was updated.
local function Auto(site, what)
	local mine, at = Camps.Mine(), Camps.At(site)
	if mine and not Same(mine, site) then mine = nil end
	if what.spotted then
		if at then
			-- a camp is known here : the player's own is renewed while they sit by it
			if Camps.IsMine(at) and ns.Now() - at.rev >= Config.CAMP_REFRESH then
				return (Camps.Report({ site = Camps.Site(at), tier = at.tier, ready = at.ready, building = at.building, how = at.how, auto = at.auto }))
			end
			return nil
		end
		if not Store.Setting("campSpot") then return nil end
		local id = Camps.Report({ site = site, tier = 1, ready = "fire", building = "", how = "S", auto = true })
		return id, id and "spotted" or nil
	end
	if mine then
		-- more at the player's own camp : a better fire names it, a tent or a chair is added to what is ready
		return (Camps.Report({ site = Camps.Site(mine), tier = math.max(mine.tier, what.fire or 1), ready = With(mine.ready, what.fire and "fire" or what.thing),
			building = mine.building, how = "L", auto = mine.auto }))
	end
	if at then
		-- a guildmate's camp stands here already : one pin is enough ; what the player put down is added to it
		if what.thing or (what.fire or 0) > at.tier then
			local word, fire = what.thing or "fire", what.fire or 0
			Comms.Send("CA", { id = at.id, thing = word, fire = fire }, { prio = 2 })
			Added(at, word, fire, ns.Me())
		end
		return nil
	end
	local id = Camps.Report({ site = site, tier = what.fire or 1, ready = what.fire and "fire" or what.thing, building = "", how = "L", auto = true })
	return id, id and "lit" or nil
end

-- A cast that builds a camp : known by its number, or by its name on an English client (but making a
-- campfire kit is a cast of the same name as lighting one : a recipe is never taken for a fire).
local function Cast(_, _, spellID)
	if Compat.IsSecret(spellID) or type(spellID) ~= "number" then return end
	local name = Compat.SpellName(spellID)
	local what = Config.CAMP_CASTS[spellID]
	if not what and Config.CAMP_THINGS[spellID] then what = { thing = Config.CAMP_THINGS[spellID] } end
	if not what and name and not Config.CAMP_NOT_CASTS[spellID] and not Compat.IsRecipe(spellID) then
		what = Config.CAMP_CAST_NAMES[name] or (Config.CAMP_THING_NAMES[name] and { thing = Config.CAMP_THING_NAMES[name] }) or nil
	end
	-- for /dw diag : what the player really cast that has to do with camping, known here or not
	if name and (what or U.Contains(name, "camp") or U.Contains(name, "tent")) then
		table.insert(Camps.castLog, 1, { spell = spellID, name = name, known = what ~= nil })
		while #Camps.castLog > 6 do table.remove(Camps.castLog) end
	end
	if not what then return end
	Camps.castSeen = { spell = spellID, name = name, at = ns.Now(), what = what.fire and "fire" or what.thing }
	local mode = Store.Setting("campAuto")
	if mode == "off" or Compat.InInstance() or not ns.Guild() then return end
	if mode == "ask" then
		if what.fire then ns.After(0.5, function() ns.Fire("CAMP_OFFER") end) end
		return
	end
	-- the fire stands where the player stands now ; a moment later they may have walked on
	local site = Geo.Here()
	if not site then return end
	local id, kind = Auto(site, what)
	if id and kind then Told(kind, site) end
end

-- The player sits by a fire, as far as the client says. A fire nobody reported goes on the map ; the player's
-- own camp is renewed.
local function SitLook()
	if not Camps.sitting or not ns.Guild() then return end
	local site = Geo.Here()
	if not site then return end
	local id, kind = Auto(site, { spotted = true })
	if id and kind then Told(kind, site) end
end

local function Sat()
	local sits = Compat.HasAura(Config.CAMP_SIT_AURAS)
	if sits == nil or sits == Camps.sitting then return end -- when the client will not say, what was known stands
	Camps.sitting = sits
	if sits then
		Camps.satSeen = ns.Now()
		SitLook()
	end
end

-- Is the player away from that camp ? true or false ; nil when it cannot be told (inside an instance).
local function Away(camp)
	local here = Geo.Here()
	if not here then return nil end
	if here.map ~= camp.map then return true end
	if Geo.RangeTrusted() then
		local yards = Geo.Yards(here, Camps.Site(camp))
		if yards then return yards > Config.CAMP_LEFT_YARDS end
	end
	return math.abs(here.x - camp.x) > Config.CAMP_LEFT_MAP or math.abs(here.y - camp.y) > Config.CAMP_LEFT_MAP
end

-- A camp that reported itself is packed up when its owner has been away from it a few minutes.
local function Leaving()
	local mine = Camps.Mine()
	if not mine or not mine.auto or not Store.Setting("campLeave") then
		awaySince = nil
		return
	end
	local away = Away(mine)
	if away == nil then return end
	if not away then
		awaySince = nil
		return
	end
	awaySince = awaySince or ns.Uptime()
	if ns.Uptime() - awaySince < Config.CAMP_LEFT_AFTER then return end
	awaySince = nil
	local where = Geo.Describe(Camps.Site(mine))
	if Camps.PackUp(mine.id) then ns.Notify("own", "You left your camp at " .. where .. ": it is off the guild's map.") end
end

local function Prune()
	local now, changed = ns.Now(), false
	for id, camp in pairs(camps) do
		if now > camp.rev + Config.CAMP_TTL + 60 then
			Geo.ClearWaypointAt(Camps.Site(camp))
			camps[id] = nil
			changed = true
		end
	end
	if changed then Changed() end
end

local function Bind()
	local guild = Store.Guild()
	camps = guild and guild.camps or {}
	for id, camp in pairs(camps) do
		local owner = P.OwnerOf(id)
		if not (type(camp) == "table" and camp.id == id and owner and camp.owner == owner and type(camp.rev) == "number"
			and (camp.status == "O" or camp.status == "P") and Geo.Valid(camp.map, camp.x, camp.y)) then
			camps[id] = nil
		end
	end
	Prune()
end

function Camps.Init()
	-- a camp switched off under the old name of the switch stays off
	local settings = Store.Settings()
	if settings.campOffer == false then settings.campAuto = "off" end
	settings.campOffer = nil
	ns.OnPlayerEvent("UNIT_SPELLCAST_SUCCEEDED", Cast)
	ns.OnPlayerEvent("UNIT_AURA", Sat)
end

function Camps.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Every(30, Prune)
	ns.Every(20, function()
		Sat()
		SitLook() -- still sitting : the player's own camp is renewed when it is due
		Leaving()
	end)
	ns.Pins.Source("camps", function()
		local out, now = {}, ns.Now()
		for _, seen in ipairs(Camps.Visible()) do
			local camp = seen.camp
			local lines = { Camps.TierName(camp.tier) }
			if camp.how == "S" then lines[#lines + 1] = "A fire found burning: " .. camp.owner .. " sat down by it" end
			if camp.ready ~= "" then lines[#lines + 1] = "Ready: " .. camp.ready end
			if camp.building ~= "" then lines[#lines + 1] = "Under construction: " .. camp.building end
			if seen.yards then lines[#lines + 1] = string.format("%.0f yards away", seen.yards) end
			lines[#lines + 1] = "Updated " .. U.Since(now - camp.rev)
			out[#out + 1] = { key = "camp:" .. camp.id, map = camp.map, x = camp.x, y = camp.y, kind = "camp",
				title = camp.owner .. "'s camp", lines = lines, onClick = function() ns.Fire("OPEN_TAB", "camps") end }
		end
		return out
	end)
end
