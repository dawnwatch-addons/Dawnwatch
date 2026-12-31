-- Dawnwatch: the New Year fireworks (the user, 2026-12-30: "lets transition everyones clients from a christmas theme,
-- to a new years theme, via the world of warcraft fireworks and whatnot"). While the New Year look is on
-- (UI\Christmas.lua, 27 December to 6 January) and the hub is open, a few rockets go up behind the window every 10 to
-- 25 seconds and burst round its top and sides.
--
-- They are the game's own fireworks, the ones its firework items set off, by their file numbers in this client's data
-- (SpellVisualEffectName of build 1.60.1.71619). Read from the model files : a rocket climbs 8.33 yards in 1.5
-- seconds, going 2.78 yards forward ; it bursts there, and its sparks fly on for 3 seconds. The model starts over
-- after 3 seconds, so a shell is faded and put away before its second burst.
--
-- Behind each burst lies a soft one of Dawnwatch's own (tools\dawnwatch_newyear.py) ; where the game has not loaded
-- its model, that one goes up alone. Bursts are kept at least 1.6 seconds apart and Dawnwatch's own swell and fade
-- softly : nothing flashes quickly. No sound is played. Code runs each frame only while a shell is up, and none of
-- it takes the mouse.
local ADDON, ns = ...

local Kit = ns.Kit

local Fireworks = ns.Part("Fireworks")

-- The game's models, and the colour of Dawnwatch's own burst behind each.
Fireworks.SHELLS = {
	{ 166167, { 1, 0.36, 0.3 } },    -- Fireworks_Red_01
	{ 166165, { 0.45, 0.66, 1 } },   -- Fireworks_Blue_01
	{ 166166, { 0.45, 0.95, 0.5 } }, -- Fireworks_Green_01
	{ 166170, { 1, 0.82, 0.36 } },   -- Fireworks_YellowRose
	{ 166168, { 1, 0.5, 0.36 } },    -- Fireworks_RedStreaks_01
	{ 166169, { 1, 0.95, 0.88 } },   -- Fireworks_RWB_01, red, white and blue
}
local FORWARD, CLIMB = 2.78, 8.33     -- where the model bursts, in yards from where it starts

-- Seconds of a shell's life : the burst, when it starts to fade, when it is put away (before the model's second
-- burst at 4.5). How long to wait for the game's model before Dawnwatch's own goes up alone.
Fireworks.BURST = 1.5
local FADE, OVER, PATIENCE = 2.9, 4.2, 1

-- A shell's scene : this square, a yard this many window units, the camera this far off, its eye a yard under the
-- burst (the sparks fall). Square, so the field of view is the same across and up (UI\Sleigh.lua).
local SCENE, UNIT, DISTANCE, UNDER = 300, 14, 25, 1
local FOV = 2 * math.atan((SCENE / 2) / (DISTANCE * UNIT))
local OWN_SIZE = 150

-- A volley : how many shells, how far apart, and the rest before the next ; the first one soon after the window opens.
local SHELLS_LOW, SHELLS_HIGH = 3, 5
local APART_LOW, APART_HIGH = 1.6, 2.6
local REST_LOW, REST_HIGH = 10, 25
local FIRST_LOW, FIRST_HIGH = 1.5, 3
local PADS = 4                         -- shells in the air at once, at most

local window
local pads = {}
local wanted, pending = false, false
local generation, fired, alone = 0, 0, 0
local places = {}                      -- the last two places used

------------------------------------------------------------------------------------------------------------
-- Making them

local function Pad()
	local pad = { frame = CreateFrame("Frame", nil, window) }
	pad.frame:SetSize(SCENE, SCENE)
	pad.frame:EnableMouse(false)
	pad.frame:Hide()
	local function Own(file)
		local texture = pad.frame:CreateTexture(nil, "ARTWORK")
		texture:SetTexture(Kit.MEDIA .. file)
		texture:SetBlendMode("ADD")
		return texture
	end
	pad.glow, pad.burst, pad.spark = Own("xmas_glow"), Own("newyear_burst"), Own("newyear_star")
	pad.spark:SetSize(12, 12)
	local scene = CreateFrame("ModelScene", nil, pad.frame)
	scene:SetAllPoints(pad.frame)
	scene:EnableMouse(false)
	scene:SetCameraPosition(DISTANCE, 0, CLIMB - UNDER)
	scene:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
	scene:SetCameraFieldOfView(FOV)
	scene:SetCameraNearClip(0.5)
	scene:SetCameraFarClip(80)
	pad.scene, pad.actor = scene, scene:CreateActor()
	return pad
end

-- Behind the window, so that a burst shows round it and never over a page.
local function Levels()
	local strata, level = window:GetFrameStrata() or "HIGH", window:GetFrameLevel()
	for _, pad in ipairs(pads) do
		pad.frame:SetFrameStrata(strata)
		pad.scene:SetFrameStrata(strata)
		pad.frame:SetFrameLevel(math.max(0, level - 2))
		pad.scene:SetFrameLevel(math.max(0, level - 1))
	end
end

------------------------------------------------------------------------------------------------------------
-- One shell

-- How far the screen reaches above the window's top, in the window's units.
local function Room()
	local top, screen = window:GetTop(), UIParent:GetTop()
	if not (top and screen) then return math.huge end
	local mine, theirs = window:GetEffectiveScale() or 1, UIParent:GetEffectiveScale() or 1
	return (screen * theirs - top * mine) / mine
end

-- Where the next one bursts, from the window's top-left corner (y up) : over the left or right half of the top, or
-- beside the left or right edge ; never where one of the last two did.
local function Spot()
	local free = {}
	for place = 1, 4 do
		if place ~= places[1] and place ~= places[2] then free[#free + 1] = place end
	end
	local place = free[math.random(#free)]
	places[2], places[1] = places[1], place
	local width, height = window:GetWidth() or 0, window:GetHeight() or 0
	if place <= 2 then
		local x = width * (place == 1 and ns.Random(0.05, 0.45) or ns.Random(0.55, 0.95))
		return x, math.max(10, math.min(ns.Random(55, 110), Room() - 30))
	end
	local out = ns.Random(45, 105)
	return place == 3 and -out or width + out, -height * ns.Random(0.05, 0.5)
end

local function Land(pad)
	pad.up = false
	pad.frame:SetScript("OnUpdate", nil)
	pad.frame:Hide()
end

-- Draws Dawnwatch's own burst as it stands at a moment of the shell's life.
local function Draw(pad)
	local at = pad.age - Fireworks.BURST
	local most = pad.game and 0.45 or 1
	pad.spark:SetShown(at < 0 and not pad.game)
	pad.burst:SetShown(at >= 0)
	pad.glow:SetShown(at >= 0)
	if at < 0 then
		local along = 1 - pad.age / Fireworks.BURST
		pad.spark:ClearAllPoints()
		pad.spark:SetPoint("CENTER", pad.frame, "CENTER", -pad.sign * FORWARD * UNIT * along, UNDER * UNIT - CLIMB * UNIT * along * along)
		return
	end
	local grown = 1 - (1 - math.min(1, at / 1.4)) ^ 3
	local size = OWN_SIZE * (0.25 + 0.75 * grown)
	local seen = math.min(1, at / 0.35) * math.max(0, math.min(1, (OVER - pad.age) / (OVER - Fireworks.BURST - 0.5)))
	pad.burst:SetSize(size, size)
	pad.burst:SetAlpha(most * seen)
	pad.glow:SetSize(size * 1.2, size * 1.2)
	pad.glow:SetAlpha(0.4 * seen)
end

local function Step(pad, elapsed)
	elapsed = tonumber(elapsed) or 0
	if pad.waiting then
		pad.waiting = pad.waiting + elapsed
		if pad.actor:IsLoaded() then
			pad.game = true
			pad.actor:SetAnimation(0, 0, 1, 0)
		elseif pad.waiting < PATIENCE then
			return
		else
			alone = alone + 1
		end
		pad.waiting = nil
		return Draw(pad)
	end
	pad.age = pad.age + elapsed
	if pad.age >= OVER then return Land(pad) end
	if pad.game and pad.age > FADE then pad.actor:SetAlpha(1 - (pad.age - FADE) / (OVER - FADE)) end
	Draw(pad)
end

-- Sends one up now, if it can. Returns true, or false and why not.
function Fireworks.Launch()
	if not (window and wanted and window:IsShown()) then return false, "closed" end
	local pad
	for index = 1, PADS do
		pads[index] = pads[index] or Pad()
		if not pads[index].up then pad = pads[index] break end
	end
	if not pad then return false, "busy" end
	Levels()
	-- another model than this pad's last one, so that the game starts its sparks afresh
	local pick = math.random(#Fireworks.SHELLS)
	if pick == pad.last then pick = pick % #Fireworks.SHELLS + 1 end
	pad.last = pick
	local file, colour = Fireworks.SHELLS[pick][1], Fireworks.SHELLS[pick][2]
	local x, y = Spot()
	pad.sign = math.random() < 0.5 and -1 or 1
	pad.age, pad.waiting, pad.game, pad.up = 0, 0, false, true
	pad.frame:ClearAllPoints()
	pad.frame:SetPoint("CENTER", window, "TOPLEFT", x, y - UNDER * UNIT)
	for _, texture in ipairs({ pad.glow, pad.burst }) do
		texture:ClearAllPoints()
		texture:SetPoint("CENTER", pad.frame, "CENTER", 0, UNDER * UNIT)
	end
	for _, texture in ipairs({ pad.glow, pad.burst, pad.spark }) do
		texture:SetVertexColor(colour[1], colour[2], colour[3], 1)
		texture:Hide()
	end
	pad.actor:SetModelByFileID(file)
	-- the model goes forward as it climbs : turned to the side, it starts that far short of the scene's middle
	pad.actor:SetPosition(0, -pad.sign * FORWARD, 0)
	pad.actor:SetYaw(pad.sign * math.pi / 2)
	pad.actor:SetAlpha(1)
	pad.frame:Show()
	pad.frame:SetScript("OnUpdate", function(_, elapsed) ns.Safely(Step, pad, elapsed) end)
	fired = fired + 1
	return true
end

------------------------------------------------------------------------------------------------------------
-- Volleys

local function Later(seconds, fn)
	generation = generation + 1
	pending = true
	local mine = generation
	ns.After(seconds, function()
		if mine ~= generation then return end
		pending = false
		fn()
	end)
end

local function Volley(left)
	left = left or math.random(SHELLS_LOW, SHELLS_HIGH)
	Fireworks.Launch()
	if left > 1 then
		Later(ns.Random(APART_LOW, APART_HIGH), function() Volley(left - 1) end)
	else
		Later(ns.Random(REST_LOW, REST_HIGH), Volley)
	end
end

-- A volley now (/dw newyear fire). Returns true, or false and why not.
function Fireworks.Fire()
	if not (window and wanted and window:IsShown()) then return false, "closed" end
	Later(0, Volley)
	return true
end

-- From the New Year look, whenever it is shown again or its choice changes : `on` while the window is open with the
-- fireworks chosen.
function Fireworks.Set(frame, on)
	window = frame
	wanted = on and true or false
	if not wanted then return Fireworks.Stop() end
	if not pending then Later(ns.Random(FIRST_LOW, FIRST_HIGH), Volley) end
end

-- Puts every shell away at once and forgets the next (the window closed, or the fireworks were turned off).
function Fireworks.Stop()
	generation = generation + 1
	pending = false
	for _, pad in ipairs(pads) do Land(pad) end
end

-- What they are doing, in words (/dw diag).
function Fireworks.Describe()
	local text = fired .. " sent up so far"
	if alone > 0 then text = text .. ", " .. alone .. " without the game's own model" end
	return text
end

-- For the tests : how they stand.
function Fireworks.State()
	return { pads = pads, pending = pending, fired = fired, alone = alone }
end
