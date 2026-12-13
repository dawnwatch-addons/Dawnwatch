-- Dawnwatch: Santa's sleigh (the user, 2026-12-03: "add a reindeer sleigh with santa that flies by once every 10-30
-- seconds / use the in-game assets for reindeer and a dwarf santa if possible"). While the Christmas look is on
-- and the hub is open, every 10 to 30 seconds Great-father Winter's sleigh crosses above the window, pulled by four
-- reindeer, Great-father Winter waving ; each crossing goes the other way from the one before.
--
-- The reindeer and Great-father Winter are the game's own models, asked for by their display numbers in this
-- client's data (CreatureDisplayInfo of build 1.60.1.71037): 15903 the reindeer, 13369 Great-father Winter, the
-- dwarf of Ironforge (13370, Orgrimmar's, is an orc). This client has no sleigh model (it came with later
-- expansions), so the sleigh and its reins are Dawnwatch's own pictures (tools\dawnwatch_christmas.py).
--
-- Two model scenes with the same camera, one over the other : Great-father Winter in the one behind, so that the
-- drawn sleigh hides him below the waist ; the reindeer in the one in front, so that they hide the reins' ends. The
-- scenes are square, so the camera's field of view is the same across and up whichever way the game measures it :
-- a yard is UNIT window units both ways, and the pictures are placed from that. Code runs each frame only while
-- the sleigh is crossing (OnUpdate, about 7 seconds), and none of it takes the mouse.
local ADDON, ns = ...

local Kit = ns.Kit

local Sleigh = ns.Part("Sleigh")

local MEDIA = Kit.MEDIA .. "xmas_"

-- The game's models (display numbers) and their animations (AnimationData: 5 Run, 67 Wave).
Sleigh.REINDEER, Sleigh.WINTER = 15903, 13369
local RUN, WAVE = 5, 67

-- The scenes : this square, a yard this many window units, the camera this many yards in front of the team at this
-- height (the scenes' middle), looking back at it (yaw pi : the team's right, +y, is the screen's right).
local SCENE, UNIT, DISTANCE, EYE = 320, 16, 25, 1.2
local FOV = 2 * math.atan((SCENE / 2) / (DISTANCE * UNIT))

-- The team flying right, in yards (x toward the camera, y to the right, z up) ; flying left it is mirrored. The
-- second of each pair runs a little behind the first, further from the camera ; the lead pair flies higher.
local TEAM = {
	{ x = 0, y = 0, z = 0.5 }, { x = -1.4, y = 0.35, z = 0.65 },
	{ x = 0, y = 4.6, z = 1 }, { x = -1.4, y = 4.95, z = 1.15 },
}
-- Great-father Winter, in the sleigh : a dwarf drawn half as big again, turned three quarters to the viewer.
local DRIVER = { y = -5.2, z = 0.1, scale = 1.5, yaw = math.pi / 4 }

-- The pictures (flying right), in window units from the scenes' middle : left, bottom, width, height. The reins run
-- from the sleigh's front into the near reindeer of the first pair, and from that pair into the lead pair.
local SLEIGH_BOX = { -122, -32, 96, 48 }
local REINS_BOX = { { -44, -14, 72, 28 }, { 18, 2, 82, 22 } }

-- The flight : how long a crossing takes, how far outside the window it starts and ends, how high above the window's
-- top its lowest part flies (at the ends ; this much higher in the middle, and bobbing this much), and how far the
-- team reaches below and above the scenes' middle. Where the screen has less room above the window, it flies lower.
Sleigh.SECONDS = 7.5
local OUTSIDE = 150
local CLEAR, ARC, BOB = 8, 24, 3
local BELOW, ABOVE = 32, 46
local EVERY_LOW, EVERY_HIGH = 10, 30

local window
local group, behind, art, front       -- what moves ; Great-father Winter's scene ; the pictures ; the reindeer's scene
local deer, driver = {}, nil
local sleighTexture, reinsTextures = nil, {}
local wanted = false
local flying, rightward, progress, waved, room = false, false, 0, false, 0
local generation, pending = 0, false
local flown, missed = 0, 0

------------------------------------------------------------------------------------------------------------
-- Making it

local function Scene()
	local scene = CreateFrame("ModelScene", nil, group)
	scene:SetAllPoints(group)
	scene:EnableMouse(false)
	scene:SetCameraPosition(DISTANCE, 0, EYE)
	scene:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
	scene:SetCameraFieldOfView(FOV)
	scene:SetCameraNearClip(0.5)
	scene:SetCameraFarClip(80)
	-- a light from the viewer's side, up and to the left, and enough light all round that nothing is black
	scene:SetLightVisible(true)
	scene:SetLightType(0) -- Directional (Enum.ModelLightType)
	scene:SetLightDirection(-0.75, 0.35, -0.55)
	scene:SetLightAmbientColor(0.62, 0.6, 0.64)
	scene:SetLightDiffuseColor(0.95, 0.9, 0.85)
	return scene
end

local function Actor(scene, display, scale)
	local actor = scene:CreateActor()
	actor:SetModelByCreatureDisplayID(display, false)
	actor:SetScale(scale)
	return actor
end

local function Build()
	group = CreateFrame("Frame", nil, window)
	group:SetSize(SCENE, SCENE)
	group:EnableMouse(false)
	group:Hide()
	behind = Scene()
	art = CreateFrame("Frame", nil, group)
	art:SetAllPoints(group)
	art:EnableMouse(false)
	front = Scene()
	sleighTexture = art:CreateTexture(nil, "ARTWORK")
	sleighTexture:SetTexture(MEDIA .. "sleigh")
	for index = 1, #REINS_BOX do
		reinsTextures[index] = art:CreateTexture(nil, "BORDER")
		reinsTextures[index]:SetTexture(MEDIA .. "reins")
	end
	driver = Actor(behind, Sleigh.WINTER, DRIVER.scale)
	for index = 1, #TEAM do deer[index] = Actor(front, Sleigh.REINDEER, 1) end
end

-- Above the window's edge (`base`, from UI\Christmas.lua) and under the garland : Great-father Winter, then the
-- sleigh and reins, then the reindeer.
local function Levels(base)
	local strata = window:GetFrameStrata() or "HIGH"
	for _, frame in ipairs({ group, behind, art, front }) do frame:SetFrameStrata(strata) end
	group:SetFrameLevel(base)
	behind:SetFrameLevel(base)
	art:SetFrameLevel(base + 1)
	front:SetFrameLevel(base + 2)
end

local function Place(texture, box, sign)
	local left, bottom, width, height = box[1], box[2], box[3], box[4]
	texture:ClearAllPoints()
	texture:SetSize(width, height)
	texture:SetPoint("BOTTOMLEFT", group, "CENTER", sign > 0 and left or -(left + width), bottom)
	if sign > 0 then texture:SetTexCoord(0, 1, 0, 1) else texture:SetTexCoord(1, 0, 0, 1) end
end

-- Turns the team and the pictures the way it flies, and sets the reindeer running (each a step apart).
local function Pose()
	local sign = rightward and 1 or -1
	for index, spot in ipairs(TEAM) do
		local actor = deer[index]
		actor:SetPosition(spot.x, sign * spot.y, spot.z)
		actor:SetYaw(sign * math.pi / 2)
		actor:SetAnimation(RUN, 0, 1, (index - 1) * 0.13)
	end
	-- an actor's place is in its own scaled units : the game draws it at place x scale (Blizzard's shop multiplies
	-- GetPosition by GetScale, "found through experimentation", Blizzard_CatalogShop_Model.lua), and 0.22.0 sat
	-- Great-father Winter half as far again behind his seat (the user: "santa isnt in the right spot")
	driver:SetPosition(0, sign * DRIVER.y / DRIVER.scale, DRIVER.z / DRIVER.scale)
	driver:SetYaw(sign * DRIVER.yaw)
	driver:SetAnimation(WAVE, 0, 1, 0)
	Place(sleighTexture, SLEIGH_BOX, sign)
	for index, texture in ipairs(reinsTextures) do Place(texture, REINS_BOX[index], sign) end
end

local function Loaded()
	if not (driver and driver:IsLoaded()) then return false end
	for _, actor in ipairs(deer) do
		if not actor:IsLoaded() then return false end
	end
	return true
end

------------------------------------------------------------------------------------------------------------
-- Flying

-- How far the screen reaches above the window's top, in the window's units.
local function Room()
	local top, screen = window:GetTop(), UIParent:GetTop()
	if not (top and screen) then return math.huge end
	local mine, theirs = window:GetEffectiveScale() or 1, UIParent:GetEffectiveScale() or 1
	return (screen * theirs - top * mine) / mine
end

-- Where the scenes' middle is at a moment of the crossing (0 to 1), from the window's top-left corner.
local function Where(at)
	local width = window:GetWidth() or 0
	local from, to = -OUTSIDE, width + OUTSIDE
	if not rightward then from, to = to, from end
	local lowest = CLEAR + ARC * math.sin(math.pi * at) + BOB * math.sin(6 * math.pi * at)
	local short = math.min(0, room - (CLEAR + ARC + BOB + BELOW + ABOVE))
	return from + (to - from) * at, BELOW + lowest + short
end
Sleigh.Where = function(at) return Where(at) end

local function Move()
	local x, y = Where(progress)
	group:ClearAllPoints()
	group:SetPoint("CENTER", window, "TOPLEFT", x, y)
end

local function Land()
	flying = false
	if group then
		group:SetScript("OnUpdate", nil)
		group:Hide()
	end
end

local function Step(_, elapsed)
	progress = progress + (tonumber(elapsed) or 0) / Sleigh.SECONDS
	if progress >= 1 then return Land() end
	if not waved and progress >= 0.45 then
		-- a second wave as it passes the middle
		waved = true
		driver:SetAnimation(WAVE, 0, 1, 0)
	end
	Move()
end

local Schedule

-- Sends the sleigh across now, if it can : the window open, the sleigh wanted, the game's models there. Returns
-- true, or false and why not.
function Sleigh.Fly()
	if not (window and wanted and window:IsShown()) then return false, "closed" end
	if flying then return false, "flying" end
	if not group then Build() end
	-- the next one, 10 to 30 seconds after this one starts (never while this one is still crossing)
	Schedule(math.max(ns.Random(EVERY_LOW, EVERY_HIGH), Sleigh.SECONDS + 1))
	if not Loaded() then
		missed = missed + 1
		return false, "loading"
	end
	rightward = not rightward
	Pose()
	room, progress, waved, flying = Room(), 0, false, true
	Move()
	group:Show()
	group:SetScript("OnUpdate", function(self, elapsed) ns.Safely(Step, self, elapsed) end)
	flown = flown + 1
	return true
end

Schedule = function(delay)
	generation = generation + 1
	pending = true
	local mine = generation
	ns.After(delay or ns.Random(EVERY_LOW, EVERY_HIGH), function()
		if mine ~= generation then return end
		pending = false
		-- still crossing (the frames ran slower than the clock) : the next one just after it lands, so the chain of
		-- crossings never ends while the window is open
		if flying then return Schedule(Sleigh.SECONDS * (1 - progress) + 1) end
		Sleigh.Fly()
	end)
end

------------------------------------------------------------------------------------------------------------
-- From the Christmas look

-- Called whenever the Christmas look is shown again or its choice changes : `on` while the window is open with the
-- sleigh chosen ; `base` the frame level above the window's edge.
function Sleigh.Set(frame, on, base)
	window = frame
	wanted = on and true or false
	if not wanted then return Sleigh.Stop() end
	if not group then Build() end
	Levels(base)
	if not flying and not pending then Schedule() end
end

-- Lands at once and forgets the next crossing (the window closed, or the sleigh was turned off).
function Sleigh.Stop()
	generation = generation + 1
	pending = false
	Land()
end

-- What it is doing, in words (/dw diag).
function Sleigh.Describe()
	if not group then return "not made yet" end
	local text = flown .. " crossing" .. (flown == 1 and "" or "s") .. " so far"
	if not Loaded() then
		text = text .. "; waiting for the game's reindeer (" .. Sleigh.REINDEER .. ") and Great-father Winter (" .. Sleigh.WINTER .. ")"
		if missed > 0 then text = text .. ", " .. missed .. " crossing" .. (missed == 1 and "" or "s") .. " missed" end
	else
		text = text .. "; the game's reindeer and Great-father Winter are there"
	end
	if flying then text = text .. "; crossing now" elseif pending then text = text .. "; the next within 30 s" end
	return text
end

-- For the tests : how it stands.
function Sleigh.State()
	return { made = group ~= nil, flying = flying, rightward = rightward, pending = pending, flown = flown, missed = missed,
		progress = progress, group = group, behind = behind, art = art, front = front, deer = deer, driver = driver,
		sleigh = sleighTexture, reins = reinsTextures }
end
