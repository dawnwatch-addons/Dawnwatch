-- Dawnwatch: defensive, read-only objective snapshots from an installed Overlord.
-- Verified against Overlord 2.8.6 Fronts.lua and Zones.lua. Overlord has no public
-- completion subscription API; its shared capture state is not personal kill or
-- capture evidence. Never mutate its registry, activate a front, or award its feats.
local ADDON, ns = ...

local Overlord = ns.Part("Overlord")
local Compat = ns.Compat
local STATUSES = { locked = true, available = true, in_progress = true, captured = true }

local function Readable(value)
	local ok, secret = pcall(Compat.IsSecret, value)
	return ok and secret == false
end

local function Read(object, key)
	if not Readable(object) or type(object) ~= "table" then return nil end
	local ok, value = pcall(function() return object[key] end)
	if ok and Readable(value) then return value, true end
end

local function Table(value)
	return Readable(value) and type(value) == "table" and value or nil
end

local function Finite(value)
	return Readable(value) and type(value) == "number" and value == value
		and value > -math.huge and value < math.huge
end

local function Text(value, limit)
	if not Readable(value) or type(value) ~= "string" then return nil end
	local text = ns.Util.Clean(value, limit or 100)
	return text ~= "" and text or nil
end

local function ID(value)
	return Readable(value) and type(value) == "string" and #value <= 80
		and value:match("^[%w_%-]+$") and value or nil
end

local function Provider()
	local addon = Table(Read(_G, "Overlord"))
	if not addon then return nil, "Overlord is not installed or loaded." end
	local version = Read(addon, "Version")
	if type(version) ~= "string" or not version:match("^2%.8%.%d+$") then
		return nil, "This Overlord layout has not been verified. Custom patrol destinations remain available."
	end
	if Read(addon, "IsInitialized") ~= true then return nil, "Overlord is still initializing." end
	local fronts, zones = Table(Read(addon, "Fronts")), Table(Read(addon, "Zones"))
	if not fronts or not zones or not Table(Read(fronts, "Registry")) or not Table(Read(fronts, "Order"))
		or type(Read(fronts, "GetMapID")) ~= "function" then
		return nil, "Overlord objective locations are unavailable in this version."
	end
	return { addon = addon, fronts = fronts, zones = zones, version = version }
end

function Overlord.Available()
	local provider, reason = Provider()
	return provider ~= nil, reason
end

local function Snapshot(p, front, frontId, zone, map)
	local id, center = ID(Read(zone, "id")), Table(Read(zone, "center"))
	local x, y = Read(center, 1), Read(center, 2)
	if not id or not Finite(x) or not Finite(y) or x < 0 or x > 100 or y < 0 or y > 100 then return nil end
	local attackable, confirmed = false, false
	local check = Read(p.zones, "IsZoneAttackable")
	if type(check) == "function" then
		local ok, value = pcall(check, p.zones, zone)
		if ok and Readable(value) and type(value) == "boolean" then attackable, confirmed = value, true end
	end
	local status, owner = Read(zone, "status"), Read(zone, "owner")
	if type(status) ~= "string" or not STATUSES[status] then status = "unknown" end
	if owner ~= "Alliance" and owner ~= "Horde" then owner = nil end
	local updated, captured = Read(zone, "updatedAt"), Read(zone, "capturedTime")
	local unconfirmed, syncKnown = Read(zone, "_loginSyncUnconfirmed")
	local synchronized = syncKnown == true and unconfirmed ~= true
	return { id = id, frontId = frontId, frontName = Text(Read(front, "mapName")) or frontId,
		name = Text(Read(zone, "name")) or id, map = map, x = x / 100, y = y / 100,
		status = status, owner = owner, attackable = attackable and synchronized, attackableConfirmed = confirmed,
		source = "Overlord", version = p.version, dynamic = true, synchronized = synchronized,
		updatedAt = Finite(updated) and updated >= 0 and updated or nil,
		capturedAt = Finite(captured) and captured >= 0 and captured or nil,
		isCapital = Read(zone, "isCapital") == true, readAt = ns.Now() }
end

-- Returns copies; a caller can annotate a patrol without altering Overlord.
-- An objective's current owner/status can change after this snapshot was read.
function Overlord.Objectives()
	local p, reason = Provider()
	if not p then return {}, reason end
	local registry, order = Read(p.fronts, "Registry"), Read(p.fronts, "Order")
	local result, seen = {}, {}
	for i = 1, 64 do
		local frontId = ID(Read(order, i))
		if not frontId then break end
		local front = Table(Read(registry, frontId))
		local zones = Table(Read(front, "zones"))
		local ok, map = pcall(Read(p.fronts, "GetMapID"), p.fronts, frontId)
		if ok and Finite(map) and map >= 1 and map <= 999999 and map == math.floor(map) and zones then
			for j = 1, 256 do
				local zone = Table(Read(zones, j))
				if not zone then break end
				local entry = Snapshot(p, front, frontId, zone, map)
				if entry and not seen[entry.id] then
					seen[entry.id], result[#result + 1] = true, entry
				end
			end
		end
	end
	table.sort(result, function(a, b)
		if a.attackable ~= b.attackable then return a.attackable end
		if a.frontName ~= b.frontName then return a.frontName < b.frontName end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return result, #result == 0 and "Overlord has no readable objective destinations yet." or nil
end

-- Select using the current provider snapshot, measured from the route's regroup stop.
Overlord.RECENT_SECONDS = 30 * 60
function Overlord.ClosestRecent(site)
	local rows, why = Overlord.Objectives()
	local now, closest, distance = ns.Now()
	for _, objective in ipairs(rows) do
		local updated = objective.updatedAt
		-- Overlord's attackability check is for starting a new assault.
		-- A fight already in progress is still a destination.
		local eligible = objective.status == "in_progress" or (objective.status == "available" and objective.attackable)
		if objective.synchronized and eligible and updated
			and updated >= now - Overlord.RECENT_SECONDS and updated <= now then
			local yards = ns.Geo.Yards(site, objective)
			if yards and (not distance or yards < distance or (yards == distance and objective.id < closest.id)) then
				closest, distance = objective, yards
			end
		end
	end
	if not closest then return nil, why or "No reachable Overlord objective was active in the past 30 minutes." end
	return closest, nil, distance
end

function Overlord.Get(id)
	if not ID(id) then return nil end
	for _, objective in ipairs(Overlord.Objectives()) do if objective.id == id then return objective end end
end
