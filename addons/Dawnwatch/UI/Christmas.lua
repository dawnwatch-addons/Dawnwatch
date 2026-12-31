-- Dawnwatch: the Christmas look (the user, 2026-12-02: "for dawnwatch, similar to kinfolk lets add a little
-- animated christmas theme/framing for the window. (optional of course)"). From 1 December to 6 January the hub
-- wears a garland of pine with snow on it across its top, hung from crimson bows with a bauble under each, a
-- string of lights that brighten and soften slowly, a strand down each side ending in holly, a Santa hat on the
-- crest, gifts at its two bottom corners, and snow falling round it ; since 0.22.0 Santa's sleigh flies by every
-- 10 to 30 seconds (UI\Sleigh.lua). Settings, Look: snow and sleigh (as installed), snow only, sleigh only, neither,
-- or off ; /dw christmas. It is on this screen only : nothing of it is sent.
--
-- From 27 December the same pieces are dressed for the New Year (the user, 2026-12-30: "lets transition everyones
-- clients from a christmas theme, to a new years theme, via the world of warcraft fireworks and whatnot"): gold
-- tinsel, hanging stars, a party hat, a crate of rockets, confetti for the snow, and the game's own fireworks for
-- the sleigh (UI\Fireworks.lua). Both looks share one setting, so whoever left Christmas out gets no New Year either.
--
-- The art is Dawnwatch's own, drawn by tools\dawnwatch_christmas.py in the window's units ; KinFolk's look was the
-- idea, none of its code or art is here. Everything moves by the game's own animations (an animation group per
-- flake and per light), so no Dawnwatch code runs each frame: a flake runs a few lines when it starts to fall
-- again. All of it stops while the window is closed, and none of it takes the mouse.
local ADDON, ns = ...

local U, Store, Compat, Kit = ns.Util, ns.Store, ns.Compat, ns.Kit

local Christmas = ns.Part("Christmas")

local MEDIA, NEWYEAR = Kit.MEDIA .. "xmas_", Kit.MEDIA .. "newyear_"
-- The pieces with a New Year picture (tools\dawnwatch_newyear.py), drawn to the same size and lines ; the bow, the
-- bulbs and their glow serve both.
local REDRESSED = { swag = true, side = true, baubles = true, holly = true, hat = true, gifts = true, flake = true, star = true }

-- The garland across the top hangs in swags of about this width (an odd number of them, so that the middle one
-- dips under the title), each drawn this high from this far above the window's top edge. Its line, as drawn :
-- this far below the edge where two swags meet, this far in the middle of one ; the pine is this thick round it.
local SWAG_WIDTH, SWAG_HEIGHT, SWAG_RISE = 180, 48, 10
local SWAG_ENDS, SWAG_DEEPEST, PINE = 1, 24, 9
-- Where the garland runs in the game's frame: the title is centred between the portrait (58 in) and the close
-- button (24 from the right), and the garland ends this far from the right, clear of the close button.
local TITLE_LEFT, TITLE_RIGHT, CLEAR_RIGHT = 58, 24, 44
-- A strand down each side : its size as drawn, where it starts below the top (under the portrait on the left,
-- under the close button on the right), how far it swings out, and how far its line lies from its own edge.
local STRAND_WIDTH, STRAND_HEIGHT, STRAND_LEFT_TOP, STRAND_RIGHT_TOP, STRAND_SWING, STRAND_LINE = 30, 200, 54, 28, 7, 15
-- The window's edge lies this far inside the strand's line.
local EDGE = 2
-- The gifts at the bottom corners: drawn this size, and reaching this far over the window's edge.
local GIFT_WIDTH, GIFT_HEIGHT, GIFT_OVER = 72, 60, 4
-- The hat: drawn this size, its top-left corner this far from the window's (right, up), on the portrait's crest.
local HAT_WIDTH, HAT_HEIGHT, HAT_X, HAT_Y = 74, 56, -13, 29

-- Lights : a bulb about every this many units of garland, in these colours in turn (red, gold, green, blue, warm
-- white). Each brightens and softens over 1.3 to 2.1 seconds, never on and off, and no two in step, so nothing
-- flashes (safe for players who must avoid flashing light).
local BULB_SPACING = 42
local BULB_COLOURS = { { 1, 0.3, 0.26 }, { 1, 0.8, 0.32 }, { 0.42, 0.95, 0.5 }, { 0.42, 0.68, 1 }, { 1, 0.92, 0.74 } }
-- The New Year's : the bulbs in gold, warm white and crimson, the confetti in gold, crimson, silver and blue.
local NEWYEAR_BULBS = { { 1, 0.78, 0.3 }, { 1, 0.94, 0.78 }, { 1, 0.36, 0.3 } }
local CONFETTI = { { 1, 0.8, 0.34 }, { 0.92, 0.24, 0.26 }, { 0.92, 0.94, 1 }, { 1, 0.9, 0.62 }, { 0.42, 0.62, 1 } }
local BAUBLES = 4          -- crimson, gold, silver, sapphire, side by side in xmas_baubles
local FAIRY_LIGHTS = 5     -- small lights along each side strand

-- Snow : how many flakes fall on each side, how far round the window they fall (above it, from twice as high),
-- and how fast (units a second).
local FLAKES = { top = 80, bottom = 56, left = 34, right = 34 }
local BAND = 40
local FALL_SLOW, FALL_FAST = 16, 28

-- The season, on this computer's calendar: 1 December to 6 January ; the New Year's look from 27 December.
local LAST_JANUARY_DAY = 6
local NEWYEAR_DAY = 27

local window             -- the hub (Christmas.Attach)
local deco, snow         -- the frame of the garland and all on it ; the frame of the falling snow
local swags, bows, hung, bulbs = {}, {}, {}, {}   -- the top garland's pieces, laid again when the window's width changes
local lights = {}        -- every light that pulses : { glow, bulb, groups = { ... } }
local flakes = {}
local laidWidth
local dressed = {}       -- every texture with a picture for each look : { texture, name }
local worn               -- the look they wear now

Christmas.trying = false -- /dw christmas now, /dw newyear now : that look ("christmas", "newyear"), for this session only

local function Random(low, high)
	return ns.Random(low, high)
end

------------------------------------------------------------------------------------------------------------
-- When, and what was chosen

function Christmas.InSeason()
	if Christmas.trying then return true end
	local today = Compat.DateParts()
	if not today then return false end
	return today.month == 12 or (today.month == 1 and (tonumber(today.day) or 99) <= LAST_JANUARY_DAY)
end

-- Which look it is today : "christmas" or "newyear".
function Christmas.Theme()
	if Christmas.trying then return Christmas.trying end
	local today = Compat.DateParts()
	if today and Christmas.InSeason() and (today.month == 1 or (tonumber(today.day) or 0) >= NEWYEAR_DAY) then return "newyear" end
	return "christmas"
end

-- What moves, for each choice : falling snow, the sleigh ; at New Year, the confetti and the fireworks. "snow" is everything (as installed ; it meant snow alone
-- in 0.21.0, so a player who kept it gets the sleigh too), "still" nothing (as in 0.21.0, where it was "no falling
-- snow"). Anything else saved reads as snow.
local MOVES = { snow = { true, true }, flakes = { true, false }, sleigh = { false, true }, still = { false, false } }
Christmas.CHOICES = { "snow", "flakes", "sleigh", "still", "off" }

function Christmas.Chosen()
	local value = Store.Setting("christmas")
	if MOVES[value] or value == "off" then return value end
	return "snow"
end

function Christmas.On()
	return Christmas.Chosen() ~= "off" and Christmas.InSeason()
end

function Christmas.Snowing()
	return Christmas.On() and MOVES[Christmas.Chosen()][1]
end

function Christmas.Flying()
	return Christmas.On() and MOVES[Christmas.Chosen()][2]
end

-- The choice with snow, or the sleigh, turned on or off and the other kept as it is.
local function With(snowing, sleigh)
	for value, moves in pairs(MOVES) do
		if moves[1] == snowing and moves[2] == sleigh then return value end
	end
end

------------------------------------------------------------------------------------------------------------
-- Pieces

-- `always` : the Christmas picture in both looks.
local function Tex(parent, file, layer, sub, always)
	local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if REDRESSED[file] and not always then
		dressed[#dressed + 1] = { texture, file }
		texture:SetTexture((worn == "newyear" and NEWYEAR or MEDIA) .. file)
	else
		texture:SetTexture(MEDIA .. file)
	end
	return texture
end

-- An animation group that takes a texture's alpha from low to high and back, slowly, for ever.
local function Pulse(texture, low, high, seconds)
	local group = texture:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	local fade = group:CreateAnimation("Alpha")
	fade:SetFromAlpha(low)
	fade:SetToAlpha(high)
	fade:SetDuration(seconds)
	fade:SetSmoothing("IN_OUT")
	texture:SetAlpha(low)
	return group
end

local function Tint(light, colour)
	light.glow:SetVertexColor(colour[1], colour[2], colour[3], 1)
	light.bulb:SetVertexColor(colour[1], colour[2], colour[3], 1)
end

-- A light : its glow (added, so it brightens what is under it) and, for a bulb, the bulb, pulsing together.
local function Light(size, colour, withBulb)
	local light = { groups = {} }
	local seconds = Random(1.3, 2.1)
	light.glow = Tex(deco, "glow", "BORDER")
	light.glow:SetBlendMode("ADD")
	light.glow:SetSize(size, size)
	light.groups[1] = Pulse(light.glow, 0.25, 0.9, seconds)
	if withBulb then
		light.bulb = Tex(deco, "bulb", "ARTWORK", -2)
		light.bulb:SetSize(7, 12)
		light.groups[2] = Pulse(light.bulb, 0.7, 1, seconds)
	else
		light.bulb = Tex(deco, "flake", "ARTWORK", 3, true)
		light.bulb:SetSize(3, 3)
		light.groups[2] = Pulse(light.bulb, 0.6, 1, seconds)
	end
	Tint(light, colour)
	lights[#lights + 1] = light
	return light
end

-- The colour of the garland's bulb of this number, in the look worn now.
local function BulbColour(index)
	local colours = worn == "newyear" and NEWYEAR_BULBS or BULB_COLOURS
	return colours[(index - 1) % #colours + 1]
end

-- Sets one light pulsing, at a moment of its own so that no two pulse together.
local function Start(light)
	ns.After(Random(0, 2.5), function()
		if not (deco and deco:IsVisible()) or light.off then return end
		for _, group in ipairs(light.groups) do
			if not group:IsPlaying() then group:Play() end
		end
	end)
end

local function ShowLight(light, shown)
	light.glow:SetShown(shown)
	light.bulb:SetShown(shown)
	light.off = not shown
	if not shown then
		for _, group in ipairs(light.groups) do group:Stop() end
	end
end

-- One of the four baubles, its top at x, y (the window's units from its top-left corner).
local function Bauble(index, x, y)
	local bauble = Tex(deco, "baubles", "ARTWORK", 2)
	local cell = 1 / BAUBLES
	bauble:SetTexCoord((index - 1) * cell, index * cell, 0, 1)
	bauble:SetSize(14, 17)
	bauble:SetPoint("TOP", window, "TOPLEFT", x, y)
	return bauble
end

------------------------------------------------------------------------------------------------------------
-- The garland across the top : laid again whenever the window's width changes

-- Where the garland runs : under the title's middle in the game's frame, its own edges in a plain one.
local function Span(width)
	if window.dwNative then
		local right = width - CLEAR_RIGHT
		local middle = (TITLE_LEFT + width - TITLE_RIGHT) / 2
		return 2 * middle - right, right
	end
	return 10, width - 34
end

-- How far below the top edge the garland's line is, at a fraction (0 to 1) of a swag's width.
local function Sag(along)
	local u = 2 * along - 1
	return SWAG_ENDS + (SWAG_DEEPEST - SWAG_ENDS) * (1 - u * u)
end

local function Lay()
	local width = window:GetWidth()
	if not width or width <= 0 then return end
	laidWidth = width
	local left, right = Span(width)
	local span = math.max(SWAG_WIDTH * 0.6, right - left)
	local count = math.max(1, 2 * math.floor((span / SWAG_WIDTH - 1) / 2 + 0.5) + 1)
	local each = span / count
	for index = 1, math.max(count, #swags) do
		local swag = swags[index]
		if index <= count then
			if not swag then
				swag = Tex(deco, "swag", "ARTWORK", 1)
				swags[index] = swag
			end
			swag:ClearAllPoints()
			swag:SetPoint("TOPLEFT", window, "TOPLEFT", left + (index - 1) * each, SWAG_RISE)
			swag:SetSize(each, SWAG_HEIGHT)
			swag:Show()
		elseif swag then
			swag:Hide()
		end
	end
	-- a bow where two swags meet and at both ends, and a bauble hanging under each bow between them
	for index = 0, math.max(count, #bows - 1) do
		local bow, bauble = bows[index + 1], hung[index + 1]
		if index <= count then
			local x = left + index * each
			if not bow then
				bow = Tex(deco, "bow", "OVERLAY", 0)
				bow:SetSize(30, 26)
				bows[index + 1] = bow
			end
			bow:ClearAllPoints()
			bow:SetPoint("TOPLEFT", window, "TOPLEFT", x - 15, -SWAG_ENDS + 10)
			bow:Show()
			local inner = index > 0 and index < count
			if inner and not bauble then
				bauble = Bauble((index - 1) % BAUBLES + 1, x, -SWAG_ENDS - 17)
				hung[index + 1] = bauble
			end
			if bauble then
				bauble:ClearAllPoints()
				bauble:SetPoint("TOP", window, "TOPLEFT", x, -SWAG_ENDS - 17)
				bauble:SetShown(inner)
			end
		else
			if bow then bow:Hide() end
			if bauble then bauble:Hide() end
		end
	end
	-- the bulbs, hanging from the underside of each swag, the same number in every swag
	local perSwag = math.max(2, math.floor(each / BULB_SPACING))
	local wanted = count * perSwag
	for index = 1, math.max(wanted, #bulbs) do
		local light = bulbs[index]
		if index <= wanted then
			local new = not light
			if new then
				light = Light(22, BulbColour(index), true)
				bulbs[index] = light
			end
			local swag, step = math.floor((index - 1) / perSwag), (index - 1) % perSwag
			local along = (step + 0.5) / perSwag
			local x, y = left + (swag + along) * each, -(Sag(along) + PINE * 0.55)
			light.bulb:ClearAllPoints()
			light.bulb:SetPoint("TOP", window, "TOPLEFT", x, y)
			light.glow:ClearAllPoints()
			light.glow:SetPoint("CENTER", window, "TOPLEFT", x, y - 7)
			if light.off then ShowLight(light, true) end
			if (new or light.restart) and deco:IsVisible() then Start(light) end
			light.restart = nil
		elseif light then
			ShowLight(light, false)
			light.restart = true
		end
	end
end

------------------------------------------------------------------------------------------------------------
-- What does not move with the width : the strands, the hat, the gifts

local function Strand(onRight)
	local strand = Tex(deco, "side", "ARTWORK", 0)
	strand:SetSize(STRAND_WIDTH, STRAND_HEIGHT)
	local top = onRight and STRAND_RIGHT_TOP or STRAND_LEFT_TOP
	local function X(down)
		-- the strand's line, `down` units below its top, as an offset from the window's edge (outwards < 0)
		return EDGE - STRAND_SWING * math.abs(math.sin(math.pi * down / (STRAND_HEIGHT / 2)))
	end
	if onRight then
		strand:SetTexCoord(1, 0, 0, 1)
		strand:SetPoint("TOPRIGHT", window, "TOPRIGHT", STRAND_LINE - EDGE, -top)
	else
		strand:SetPoint("TOPLEFT", window, "TOPLEFT", EDGE - STRAND_LINE, -top)
	end
	local function Place(region, point, down, dy)
		local x = X(down)
		if onRight then
			region:SetPoint(point, window, "TOPRIGHT", -x, -(top + down) + (dy or 0))
		else
			region:SetPoint(point, window, "TOPLEFT", x, -(top + down) + (dy or 0))
		end
	end
	for index = 1, FAIRY_LIGHTS do
		local light = Light(14, { 1, 0.9, 0.7 }, false)
		local down = STRAND_HEIGHT * (index - 0.5) / FAIRY_LIGHTS
		Place(light.bulb, "CENTER", down)
		Place(light.glow, "CENTER", down)
	end
	-- holly where it ends, and a bauble hanging from it
	local holly = Tex(deco, "holly", "OVERLAY", 1)
	holly:SetSize(26, 22)
	if onRight then holly:SetTexCoord(1, 0, 0, 1) end
	Place(holly, "CENTER", STRAND_HEIGHT - 4)
	local bauble = Tex(deco, "baubles", "ARTWORK", 2)
	local index = onRight and 2 or 1
	bauble:SetTexCoord((index - 1) / BAUBLES, index / BAUBLES, 0, 1)
	bauble:SetSize(14, 17)
	Place(bauble, "TOP", STRAND_HEIGHT + 3)
end

local function Hat()
	-- a part of the game's template is a field of the frame, or nothing where the frame is plain
	local container = rawget(window, "PortraitContainer")
	if not (window.dwNative and container and rawget(container, "portrait")) then return end
	local hat = Tex(deco, "hat", "OVERLAY", 2)
	hat:SetSize(HAT_WIDTH, HAT_HEIGHT)
	hat:SetPoint("TOPLEFT", window, "TOPLEFT", HAT_X, HAT_Y)
	deco.hat = hat
end

local function Gifts()
	local right = Tex(deco, "gifts", "OVERLAY", 0)
	right:SetSize(GIFT_WIDTH, GIFT_HEIGHT)
	right:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", -GIFT_OVER, 0)
	local left = Tex(deco, "gifts", "OVERLAY", 0)
	left:SetTexCoord(1, 0, 0, 1)
	left:SetSize(GIFT_WIDTH, GIFT_HEIGHT)
	left:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", GIFT_OVER, 0)
end

------------------------------------------------------------------------------------------------------------
-- Snow

-- A new fall for a flake : where it starts (the window's units from its top-left corner, y up), how far it falls
-- and drifts, and how long it takes. Asked when it is made and each time its fall ends (OnLoop).
local function Fall(flake)
	local width, height = window:GetWidth(), window:GetHeight()
	local side, x, y, drop = flake.side, 0, 0, 0
	if side == "top" then
		-- from above the window, settling on its top edge
		x, y = Random(-BAND, width + BAND), Random(8, 2 * BAND)
		drop = y + Random(-2, 6)
	elseif side == "bottom" then
		x, y = Random(-BAND, width + BAND), -height + Random(-8, 2)
		drop = Random(40, 2.5 * BAND)
	else
		x = side == "left" and Random(-BAND, -8) or Random(width + 8, width + BAND)
		y, drop = Random(2 * BAND, -height + 20), Random(60, 160)
	end
	drop = math.max(drop, 10)
	local seconds = math.max(drop / Random(FALL_SLOW, FALL_FAST), 1.6)
	local sway = Random(3, 9) * (math.random() < 0.5 and -1 or 1)
	flake.texture:ClearAllPoints()
	flake.texture:SetPoint("CENTER", window, "TOPLEFT", x, y)
	-- two halves, drifting one way and then back : a flake flutters as it falls
	flake.first:SetOffset(sway, -drop / 2)
	flake.first:SetDuration(seconds / 2)
	flake.second:SetOffset(-sway * Random(0.4, 1.2), -drop / 2)
	flake.second:SetDuration(seconds / 2)
	flake.hide:SetStartDelay(math.max(0, seconds / 2 - 0.7))
end

-- Snow is white ; confetti has its colours. (The alpha is set again after the colour, which carries one of its own.)
local function Colour(flake, index)
	local colour = worn == "newyear" and CONFETTI[(index - 1) % #CONFETTI + 1] or { 1, 1, 1 }
	flake.texture:SetVertexColor(colour[1], colour[2], colour[3], 1)
	flake.texture:SetAlpha(flake.alpha)
end

local function Flake(side)
	local star = math.random() < 0.15
	local texture = Tex(snow, star and "star" or "flake", "ARTWORK", 0)
	local size = star and Random(7, 11) or Random(3, 6)
	texture:SetSize(size, size)
	local alpha = Random(0.6, 1)
	local group = texture:CreateAnimationGroup()
	group:SetLooping("REPEAT")
	local flake = { side = side, texture = texture, group = group, alpha = alpha }
	flake.first = group:CreateAnimation("Translation")
	flake.first:SetOrder(1)
	flake.second = group:CreateAnimation("Translation")
	flake.second:SetOrder(2)
	local show = group:CreateAnimation("Alpha")
	show:SetOrder(1)
	show:SetFromAlpha(0)
	show:SetToAlpha(alpha)
	show:SetDuration(0.7)
	flake.hide = group:CreateAnimation("Alpha")
	flake.hide:SetOrder(2)
	flake.hide:SetFromAlpha(alpha)
	flake.hide:SetToAlpha(0)
	flake.hide:SetDuration(0.7)
	group:SetScript("OnLoop", function() Fall(flake) end)
	Fall(flake)
	flakes[#flakes + 1] = flake
	Colour(flake, #flakes)
end

local function PlaySnow(on)
	for _, flake in ipairs(flakes) do
		if on then
			if not flake.group:IsPlaying() then flake.group:Play() end
		else
			flake.group:Stop()
		end
	end
end

local function PlayLights(on)
	for _, light in ipairs(lights) do
		for _, group in ipairs(light.groups) do group:Stop() end
		if on and not light.off then Start(light) end
	end
end

------------------------------------------------------------------------------------------------------------
-- Building, showing, hiding

-- Over the window's frame (the game's template puts it at level 500, the portrait at 400) so the garland lies over
-- the top edge and the hat over the portrait's ring ; under the title (510), and the close button is lifted above
-- it. The snow lies under all of it : it falls outside the window, behind the frame's edge where it touches it.
-- Santa's sleigh takes the three levels just over the edge, under the garland (it flies behind the hat and bows).
-- Returns the sleigh's first level.
local function Levels()
	local slice = rawget(window, "NineSlice")
	local edge = slice and slice.GetFrameLevel and slice:GetFrameLevel() or (window:GetFrameLevel() + 60)
	local over = edge + 5
	deco:SetFrameStrata(window:GetFrameStrata() or "HIGH")
	snow:SetFrameStrata(window:GetFrameStrata() or "HIGH")
	deco:SetFrameLevel(over)
	snow:SetFrameLevel(window:GetFrameLevel() + 1)
	for _, part in ipairs({ window.dwClose, rawget(window, "TitleContainer") or false }) do
		if part and part.GetFrameLevel and part:GetFrameLevel() <= over then part:SetFrameLevel(over + 2) end
	end
	return edge + 1
end

local function Build()
	deco = CreateFrame("Frame", nil, window)
	deco:SetAllPoints(window)
	deco:EnableMouse(false)
	snow = CreateFrame("Frame", nil, window)
	snow:SetAllPoints(window)
	snow:EnableMouse(false)
	Lay()
	Strand(false)
	Strand(true)
	Hat()
	Gifts()
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do
		for _ = 1, FLAKES[side] do Flake(side) end
	end
end

-- Puts today's look on every piece already made.
local function Wear(theme)
	if worn == theme then return end
	worn = theme
	for _, piece in ipairs(dressed) do piece[1]:SetTexture((theme == "newyear" and NEWYEAR or MEDIA) .. piece[2]) end
	for index, light in ipairs(bulbs) do Tint(light, BulbColour(index)) end
	for index, flake in ipairs(flakes) do Colour(flake, index) end
end

-- Shows or hides it all as the season and the player's choice say, and sets it moving while the window is open.
function Christmas.Refresh()
	if not window then return end
	local on, theme = Christmas.On(), Christmas.Theme()
	if on then Wear(theme) end
	if on and not deco then Build() end
	if not deco then return end
	local sleighLevel = Levels()
	if on and window:GetWidth() ~= laidWidth then Lay() end
	deco:SetShown(on)
	snow:SetShown(Christmas.Snowing())
	local open = window:IsShown()
	PlaySnow(open and Christmas.Snowing())
	PlayLights(open and on)
	local flying = open and Christmas.Flying()
	if ns.Sleigh then ns.Sleigh.Set(window, flying and theme == "christmas", sleighLevel) end
	if ns.Fireworks then ns.Fireworks.Set(window, flying and theme == "newyear") end
end

local function Stop()
	PlaySnow(false)
	PlayLights(false)
	if ns.Sleigh then ns.Sleigh.Stop() end
	if ns.Fireworks then ns.Fireworks.Stop() end
end

-- Called once, when the hub is made (UI\Hub.lua), after its own scripts are set.
function Christmas.Attach(frame)
	window = frame
	frame:HookScript("OnShow", function() ns.Safely(Christmas.Refresh) end)
	frame:HookScript("OnHide", function() ns.Safely(Stop) end)
	frame:HookScript("OnSizeChanged", function()
		if deco and deco:IsShown() then ns.Safely(Lay) end
	end)
	ns.Safely(Christmas.Refresh)
end

-- What it is doing, in words (/dw diag and the Look page).
function Christmas.Describe()
	if Christmas.Chosen() == "off" then return "off (chosen on the Look page)" end
	if not Christmas.InSeason() then return "waits for 1 December (it shows until 6 January)" end
	local text = Christmas.Words()
	if Christmas.trying then text = text .. " (shown out of season for this session)" end
	if not deco then return text .. "; not drawn yet (the window has not been opened)" end
	local falling, pulsing = 0, 0
	for _, flake in ipairs(flakes) do
		if flake.group:IsPlaying() then falling = falling + 1 end
	end
	for _, light in ipairs(lights) do
		if light.groups[1]:IsPlaying() then pulsing = pulsing + 1 end
	end
	text = text .. "; " .. falling .. " of " .. #flakes .. (Christmas.Theme() == "newyear" and " pieces of confetti falling, " or " flakes falling, ") .. pulsing .. " lights glowing" .. ((window and window:IsShown()) and "" or " (the window is closed)")
	if Christmas.Flying() then
		if Christmas.Theme() == "newyear" then
			if ns.Fireworks then text = text .. "; fireworks: " .. ns.Fireworks.Describe() end
		elseif ns.Sleigh then
			text = text .. "; the sleigh: " .. ns.Sleigh.Describe()
		end
	end
	return text
end

-- Counts, for the tests : flakes, flakes falling, lights hung (not put away when the window narrowed), lights
-- glowing, garland swags shown.
function Christmas.Counts()
	local falling, hung, pulsing, shown = 0, 0, 0, 0
	for _, flake in ipairs(flakes) do
		if flake.group:IsPlaying() then falling = falling + 1 end
	end
	for _, light in ipairs(lights) do
		if not light.off then hung = hung + 1 end
		if light.groups[1]:IsPlaying() then pulsing = pulsing + 1 end
	end
	for _, swag in ipairs(swags) do
		if swag:IsShown() then shown = shown + 1 end
	end
	return #flakes, falling, hung, pulsing, shown
end

------------------------------------------------------------------------------------------------------------
-- The switch

local WORDS = { on = "snow", all = "snow", off = "off", still = "still", quiet = "still", nosnow = "sleigh", nosleigh = "flakes",
	noconfetti = "sleigh", nofireworks = "flakes" }
local TITLES = { christmas = "Christmas look", newyear = "New Year look" }
local IN_WORDS = {
	christmas = { snow = "on, with falling snow and Santa's sleigh", flakes = "on, with falling snow, no sleigh",
		sleigh = "on, with Santa's sleigh, no falling snow", still = "on, nothing falling or flying", off = "off" },
	newyear = { snow = "on, with confetti and fireworks", flakes = "on, with confetti, no fireworks",
		sleigh = "on, with fireworks, no confetti", still = "on, nothing falling or flying", off = "off" },
}
local ON_THE_LOOK_PAGE = {
	christmas = { snow = "Snow and Santa's sleigh", flakes = "Falling snow only", sleigh = "Santa's sleigh only",
		still = "Nothing falling or flying", off = "Off" },
	newyear = { snow = "Confetti and fireworks", flakes = "Falling confetti only", sleigh = "Fireworks only",
		still = "Nothing falling or flying", off = "Off" },
}
local TIPS = {
	christmas = "From 1 to 26 December: a garland with lights and bows across the top of the window, a Santa hat on the crest, gifts at its corners, snow falling round it, and Santa's sleigh flying by every 10 to 30 seconds (the game's own reindeer and Great-father Winter). From 27 December to 6 January it becomes the New Year look, with fireworks. On your screen only. The other choices keep the garland and leave out the snow, the sleigh or both.  /dw christmas, /dw christmas fly",
	newyear = "From 27 December to 6 January: gold tinsel with lights and stars across the top of the window, a party hat on the crest, a crate of rockets at its corners, confetti falling round it, and the game's own fireworks bursting behind it. On your screen only, without sound. The other choices keep the tinsel and leave out the confetti, the fireworks or both. The Christmas look, 1 to 26 December, follows the same choice.  /dw newyear, /dw newyear fire",
}

-- The choice in words : here, in chat and on the self-check.
function Christmas.Words(chosen, theme)
	return IN_WORDS[theme or Christmas.Theme()][chosen or Christmas.Chosen()]
end

-- Today's look by its name ; and its choices and what it is, for the Look page.
function Christmas.Title() return TITLES[Christmas.Theme()] end
function Christmas.Options()
	local options, words = {}, ON_THE_LOOK_PAGE[Christmas.Theme()]
	for index, value in ipairs(Christmas.CHOICES) do options[index] = { value, words[value] } end
	return options, TIPS[Christmas.Theme()]
end

-- When each shows, and how to see it at another time.
local function When(theme)
	if theme == "newyear" then return "from 27 December to 6 January; /dw newyear now shows it until you log out" end
	return "from 1 December to 6 January, dressed for the New Year from the 27th; /dw christmas now shows it until you log out"
end

local function Say(theme)
	local chosen = Christmas.Chosen()
	local text = Christmas.Words(chosen, theme)
	if chosen ~= "off" and not (Christmas.InSeason() and Christmas.Theme() == theme) then text = text .. ". It shows " .. When(theme) end
	ns.Print("The " .. TITLES[theme] .. " is " .. text .. ".")
end

-- The sleigh across, or a volley of fireworks, now, to look at it.
local function Fly(theme)
	local was = Christmas.Chosen()
	if was == "off" or not MOVES[was][2] then Store.Set("christmas", With(was ~= "off" and MOVES[was][1], true)) end
	Christmas.Refresh()
	if not (Christmas.On() and Christmas.Theme() == theme) then
		return ns.Print("The " .. TITLES[theme] .. " shows " .. When(theme) .. ".")
	end
	if not (window and window:IsShown()) then ns.Hub.Open() end
	if theme == "newyear" then
		if ns.Fireworks.Fire() then return ns.Print("Happy New Year! Up they go.") end
		return ns.Print("The fireworks wait until the window is open.")
	end
	local ok, why = ns.Sleigh.Fly()
	if ok then return ns.Print("Here comes Santa's sleigh.") end
	if why == "flying" then return ns.Print("Santa's sleigh is crossing now.") end
	return ns.Print("Santa's sleigh is waiting for the game's reindeer and Great-father Winter; try again in a moment.")
end

local function Command(rest, theme)
	local word = U.Fold(U.Trim(rest or ""))
	if word == "now" then
		Christmas.trying = theme
		if Christmas.Chosen() == "off" then Store.Set("christmas", "snow") end
		Christmas.Refresh()
		return ns.Print("The " .. TITLES[theme] .. " shows until you log out, whatever the date.")
	end
	if word == "fly" or word == "fire" then return Fly(theme) end
	local chosen = WORDS[word]
	local now = Christmas.Chosen()
	local moves = MOVES[now] or { true, true }
	if word == "snow" or word == "confetti" then
		chosen = With(now == "off" or not moves[1], now == "off" or moves[2])
	elseif word == "sleigh" or word == "fireworks" then
		chosen = With(now == "off" or moves[1], now == "off" or not moves[2])
	elseif word == "" then
		chosen = now == "off" and "snow" or "off"
	end
	if not chosen then
		if theme == "newyear" then
			return ns.Print("/dw newyear  on, off, confetti (on or off), fireworks (on or off), fire (some fireworks now), or now (shown whatever the date until you log out).")
		end
		return ns.Print("/dw christmas  on, off, snow (falling snow on or off), sleigh (Santa's sleigh on or off), fly (the sleigh across now), or now (shown out of season until you log out).")
	end
	Store.Set("christmas", chosen)
	Say(theme)
end

function Christmas.Login()
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "christmas" then Christmas.Refresh() end
	end)
	local function ForChristmas(rest) return Command(rest, "christmas") end
	ns.Commands.Add("christmas", ForChristmas, "/dw christmas - the Christmas look round the window: on, off, snow (falling snow on or off), sleigh (Santa's sleigh on or off), fly")
	ns.Commands.Add("xmas", ForChristmas)
	ns.Commands.Add("newyear", function(rest) return Command(rest, "newyear") end,
		"/dw newyear - the New Year look round the window: on, off, confetti (on or off), fireworks (on or off), fire")
end
