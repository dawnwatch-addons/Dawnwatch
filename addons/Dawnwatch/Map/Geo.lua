-- Dawnwatch: where things are. A place is { map = the game's map number, x = 0..1, y = 0..1, place = "text" }.
-- Map positions are the normalized ones the game's map uses (pins are placed with them) ; distances are in
-- world units, which the client documents as yards (C_Map.GetMapWorldSize), and are only trusted after the
-- conversion has been checked against the player's own world position (Geo.CheckConversion).
local ADDON, ns = ...

local U, Compat = ns.Util, ns.Compat
local Try, Plain = Compat.Try, Compat.Plain

local Geo = ns.Part("Geo")

Geo.conversion = nil      -- nil not checked yet, or { ok = bool, why = "...", off = yards }

local function Number(value)
	return type(value) == "number" and not Compat.IsSecret(value) and value == value
end

function Geo.Valid(map, x, y)
	return Number(map) and map >= 1 and map <= 999999 and map == math.floor(map)
		and Number(x) and Number(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

local function MapInfo(map)
	if not (C_Map and C_Map.GetMapInfo) then return nil end
	local info = Try(C_Map.GetMapInfo, map)
	if type(info) == "table" and not Compat.IsSecret(info) then return info end
	return nil
end

-- Does this client have that map ? (A number from another client need not exist here.)
function Geo.KnownMap(map)
	return MapInfo(map) ~= nil
end

function Geo.MapName(map)
	local info = MapInfo(map)
	local name = info and Plain(info.name)
	if type(name) == "string" and name ~= "" then return name end
	return "Map " .. tostring(map)
end

local function XY(vector)
	if type(vector) ~= "table" then return nil end
	local x, y
	if vector.GetXY then x, y = vector:GetXY() else x, y = vector.x, vector.y end
	if Number(x) and Number(y) then return x, y end
	return nil
end

local function Vector(x, y)
	if type(CreateVector2D) == "function" then return CreateVector2D(x, y) end
	return { x = x, y = y, GetXY = function(self) return self.x, self.y end }
end

-- Where the player stands : a place, or nil and why ("instance", "nomap", "noposition").
function Geo.Here()
	if Compat.InInstance() then return nil, "instance" end
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil, "nomap" end
	local map = Try(C_Map.GetBestMapForUnit, "player")
	if not Number(map) then return nil, "nomap" end
	local x, y = XY(Try(C_Map.GetPlayerMapPosition, map, "player"))
	if not x or not Geo.Valid(map, x, y) or (x == 0 and y == 0) then return nil, "noposition" end
	local place = type(GetSubZoneText) == "function" and Plain(Try(GetSubZoneText)) or nil
	if type(place) ~= "string" or place == "" then
		place = type(GetMinimapZoneText) == "function" and Plain(Try(GetMinimapZoneText)) or nil
	end
	if type(place) ~= "string" or place == Geo.MapName(map) then place = "" end
	return { map = map, x = x, y = y, place = U.Clean(place, 28) }
end

-- "Stranglethorn Vale 45.2, 61.0" ; with the place : "Stranglethorn Vale 45.2, 61.0 (Nesingwary's Expedition)"
function Geo.Describe(site, withPlace)
	if not site then return "an unknown place" end
	local text = string.format("%s %s, %s", Geo.MapName(site.map), U.Coord(site.x), U.Coord(site.y))
	if withPlace and site.place and site.place ~= "" then text = text .. " (" .. site.place .. ")" end
	return text
end

------------------------------------------------------------------------------------------------------------
-- The world behind the map

-- continent, x, y in world units, or nil.
function Geo.World(map, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos) or not Geo.Valid(map, x, y) then return nil end
	local continent, position = Try(C_Map.GetWorldPosFromMapPos, map, Vector(x, y))
	local wx, wy = XY(position)
	if not Number(continent) or not wx then return nil end
	return continent, wx, wy
end

-- Yards between two places, or nil when the client will not say (different continents, no conversion).
function Geo.Yards(a, b)
	local ca, ax, ay = Geo.World(a.map, a.x, a.y)
	local cb, bx, by = Geo.World(b.map, b.x, b.y)
	if not ca or not cb or ca ~= cb then return nil end
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

-- A place as it lies on another map (a zone seen on its continent's map, say) : x, y or nil when it is not on it.
function Geo.OnMap(site, map)
	if site.map == map then return site.x, site.y end
	if not (C_Map and C_Map.GetMapPosFromWorldPos) then return nil end
	local continent, wx, wy = Geo.World(site.map, site.x, site.y)
	if not continent then return nil end
	local _, position = Try(C_Map.GetMapPosFromWorldPos, continent, Vector(wx, wy), map)
	local x, y = XY(position)
	if not x or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	return x, y
end

-- Is the map-to-world conversion to be trusted for a range in yards ? Two checks, both where the player
-- stands : the conversion must land on the player's own world position, and the map's width by the conversion
-- must match the width in yards the client documents. The answer is kept for the session.
function Geo.CheckConversion()
	local here = Geo.Here()
	if not here then return Geo.conversion end
	local result = { ok = false }
	local continent, wx, wy = Geo.World(here.map, here.x, here.y)
	if not continent then
		result.why = "the client gives no world position for a map position"
	else
		local px, py = Try(UnitPosition, "player")
		if not (Number(px) and Number(py)) then
			result.why = "the client gives no world position for the player"
		else
			local off = math.min(math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2), math.sqrt((wx - py) ^ 2 + (wy - px) ^ 2))
			result.off = off
			local width = C_Map.GetMapWorldSize and Try(C_Map.GetMapWorldSize, here.map)
			local _, lx, ly = Geo.World(here.map, 0, 0.5)
			local _, rx, ry = Geo.World(here.map, 1, 0.5)
			if off > 10 then
				result.why = string.format("the conversion is %.0f yards off the player's own position", off)
			elseif not (Number(width) and width > 0 and lx and rx) then
				result.why = "the client does not give the map's width in yards"
			else
				local across = math.sqrt((lx - rx) ^ 2 + (ly - ry) ^ 2)
				result.width, result.across = width, across
				if math.abs(across - width) > width * 0.02 then
					result.why = string.format("the map is %.0f yards wide by the conversion and %.0f by the client", across, width)
				else
					result.ok = true
				end
			end
		end
	end
	Geo.conversion = result
	return result
end

function Geo.RangeTrusted()
	if Geo.conversion == nil then Geo.CheckConversion() end
	return Geo.conversion ~= nil and Geo.conversion.ok == true
end

------------------------------------------------------------------------------------------------------------
-- The game's own map pin (the waypoint)

local function Point(site)
	if UiMapPoint and UiMapPoint.CreateFromCoordinates then return UiMapPoint.CreateFromCoordinates(site.map, site.x, site.y) end
	return { uiMapID = site.map, position = Vector(site.x, site.y) }
end

function Geo.CanWaypoint(map)
	if not (C_Map and C_Map.SetUserWaypoint and C_Map.CanSetUserWaypointOnMap) then return false end
	return Plain(Try(C_Map.CanSetUserWaypointOnMap, map)) == true
end

function Geo.SetWaypoint(site)
	if not Geo.CanWaypoint(site.map) then return false end
	local ok = pcall(C_Map.SetUserWaypoint, Point(site))
	if not ok or Plain(Try(C_Map.HasUserWaypoint)) ~= true then return false end
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
	return true
end

-- Does the game's waypoint stand at this place ? Set there by Show on Map, or by a click on the map-pin link of a
-- call's chat line (the game's own code sets it then : Dawnwatch cannot tell the two apart, and need not).
local NEAR = 0.002 -- of the map's size : the chat link rounds a place to 1/10000
function Geo.WaypointAt(site)
	if not (site and C_Map and C_Map.GetUserWaypoint) then return false end
	if C_Map.HasUserWaypoint and Plain(Try(C_Map.HasUserWaypoint)) ~= true then return false end
	local point = Try(C_Map.GetUserWaypoint)
	if type(point) ~= "table" or Plain(point.uiMapID) ~= site.map or type(point.position) ~= "table" then return false end
	local x, y = Plain(point.position.x), Plain(point.position.y)
	if type(x) ~= "number" or type(y) ~= "number" then return false end
	return math.abs(x - site.x) <= NEAR and math.abs(y - site.y) <= NEAR
end

-- Take the game's waypoint away when it stands where a call or a camp was that has ended (0.18.4 ; guildmates,
-- 2026-11-24 : the "little pin deosnt go away after ending rally"). A waypoint the player set anywhere else stays.
function Geo.ClearWaypointAt(site)
	if not Geo.WaypointAt(site) or not C_Map.ClearUserWaypoint then return false end
	local ok = pcall(C_Map.ClearUserWaypoint)
	return ok
end

-- A clickable map-pin link for chat, made by the game itself so that it is one the game accepts. The player's
-- own waypoint is put back afterwards. nil when this map takes no waypoint.
function Geo.Link(site)
	if not (site and Geo.CanWaypoint(site.map) and C_Map.GetUserWaypointHyperlink) then return nil end
	local before = Try(C_Map.GetUserWaypoint)
	local tracked = C_SuperTrack and Plain(Try(C_SuperTrack.IsSuperTrackingUserWaypoint)) == true
	if not pcall(C_Map.SetUserWaypoint, Point(site)) then return nil end
	local link = Try(C_Map.GetUserWaypointHyperlink)
	if type(before) == "table" then
		pcall(C_Map.SetUserWaypoint, before)
		if tracked then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
	elseif C_Map.ClearUserWaypoint then
		pcall(C_Map.ClearUserWaypoint)
	end
	if type(link) == "string" and link ~= "" and not Compat.IsSecret(link) then return link end
	return nil
end

-- The same kind of link for a line printed in the player's own chat, without touching the waypoint each
-- time. The game's map-pin link is the one thing that opens the map in a fight (its click runs the game's
-- own code), so every incoming call carries one. Its exact wording is the client's : the first link is made
-- by the client (Geo.Link), and when its numbers are the map and the position as expected, later links are
-- written after its pattern. If they are not, no later link is written.
local pattern -- nil not learned yet, false not usable, or { before, after }

function Geo.ChatLink(site)
	if not (site and Geo.CanWaypoint(site.map)) then return nil end
	local x, y = math.floor(site.x * 10000 + 0.5), math.floor(site.y * 10000 + 0.5)
	if pattern then return pattern.before .. site.map .. ":" .. x .. ":" .. y .. pattern.after end
	if pattern == false then return nil end
	local link = Geo.Link(site)
	pattern = false
	if not link then return nil end
	local from, to, map, lx, ly = link:find("Hworldmap:(%d+):(%d+):(%d+)")
	if from and tonumber(map) == site.map and math.abs(tonumber(lx) - x) <= 1 and math.abs(tonumber(ly) - y) <= 1 then
		pattern = { before = link:sub(1, from + 9), after = link:sub(to + 1) }
	end
	return link
end

------------------------------------------------------------------------------------------------------------
-- Show on Map

-- Open the world map on a zone. Returns true when it shows that zone ; false and "combat" when the player is
-- in a fight and the map is closed : the game refuses to let an addon open a panel then
-- (UIParentPanelManager.lua, CheckProtectedFunctionsAllowed), so it is not even asked.
function Geo.OpenMap(map)
	local frame = WorldMapFrame
	local shown = frame and frame.IsShown and frame:IsShown()
	if not shown then
		if Compat.InCombat() then return false, "combat" end
		if type(OpenWorldMap) == "function" then pcall(OpenWorldMap, map) end
		shown = frame and frame.IsShown and frame:IsShown()
	end
	if not shown then return false end
	if frame.GetMapID and frame.SetMapID and frame:GetMapID() ~= map then pcall(frame.SetMapID, frame, map) end
	return not frame.GetMapID or frame:GetMapID() == map
end

-- Point the player at a place : Dawnwatch's own pin always, the game's waypoint when the map takes one and
-- the player has not switched that off, and the world map opened on the right zone.
-- Returns { known, pin, waypoint, opened } so the caller can say what happened.
function Geo.Show(site, key, title)
	local result = { known = Geo.KnownMap(site.map), pin = false, waypoint = false, opened = false }
	if not Geo.Valid(site.map, site.x, site.y) then return result end
	ns.Pins.Focus(key, site, title)
	result.pin = result.known
	if ns.Store.Setting("nativeWaypoint") then result.waypoint = Geo.SetWaypoint(site) end
	if result.known then
		local opened, why = Geo.OpenMap(site.map)
		result.opened, result.combat = opened, why == "combat"
	end
	if ns.Bridges.GlideTo(site) then result.glided = true end -- OpenMap's stitched map moves to the place
	ns.Pins.Refresh()
	return result
end

-- What Show on Map did, in a line for chat.
function Geo.ShowReport(site, result)
	local where = Geo.Describe(site, true)
	if not result.known then
		return "This client does not know that map. The call is at " .. where .. "."
	end
	local text
	if result.opened then
		text = "Map opened on " .. where .. "."
	elseif result.combat then
		text = "Pin placed at " .. where .. ". The game does not let an addon open the map in a fight: press M"
		local link = Geo.ChatLink(site)
		text = text .. (link and (", or click " .. link .. ".") or ".")
	else
		text = "Pin placed at " .. where .. ". Open your map (M) to see it."
	end
	if result.waypoint then text = text .. " The game's map pin is set there too." end
	return text
end
