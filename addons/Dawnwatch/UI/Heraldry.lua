-- Original Crimson Dawn window ornament. Decorations never take input and
-- stay on their own layers so every page keeps its existing hit targets.
local _, ns = ...
local Kit = ns.Kit
local Heraldry = ns.Part("Heraldry")
Heraldry.RAIL = 40
Heraldry.RIBBON_HEIGHT = 445
-- Media\hall_standard is 64 x 512, its cloth in the left 44 columns : 44 x 512 is the shape it is shown at,
-- RAIL - 2 by RIBBON_HEIGHT (tools\dawnwatch_crimson_hall_assets.py draws it so)
Heraldry.STANDARD_WIDTH = 44

local function Art(frame, file, layer, sub)
	local texture = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if not Kit.Image(texture, Kit.MEDIA .. file) then texture:Hide() end
	return texture
end

local function Rule(frame, left, right, y, color, height)
	local line = frame:CreateTexture(nil, "BORDER", nil, 1)
	line:SetPoint("TOPLEFT", frame, "TOPLEFT", left, y)
	line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -right, y)
	line:SetHeight(height or 1)
	Kit.Paint(line, color)
	return line
end

function Heraldry.Header(header)
	local shade = header:CreateTexture(nil, "BORDER")
	shade:SetAllPoints(header)
	Kit.Paint(shade, { .06, .018, .035, .43 })
	-- The guild's crest is not drawn here : it stays in the game's round portrait in the window's corner, as in
	-- every style (0.39.1 : 0.39.0 hid the portrait for a medallion in this band, and the corner's ring stood empty)
	Rule(header, 1, 1, -1, { .74, .51, .27, .53 })
end

-- top : the page's top edge from the window's (PAGE_TOP) ; left : its left edge ; right, bottom : the gaps from its
-- right and bottom edges to the window's
function Heraldry.Frame(window, top, left, right, bottom, parchment)
	local rail = CreateFrame("Frame", nil, window)
	rail:SetAllPoints(window)
	rail:SetFrameLevel(window:GetFrameLevel() + 4)
	rail:EnableMouse(false)
	window.dwHallRail = rail
	-- A continuous header seam ties the two turned shoulders together.
	-- The ribbons are fixed-length and never stretch as the window resizes.
	local shoulder = (window.dwTop or 22) - 1
	Rule(rail, 6, 6, -shoulder, { .41, .058, .104, .96 }, 6)
	window.dwHallSeam = Rule(rail, 6, 6, -(shoulder + 3), { .84, .59, .33, .88 })
	local standards = {}
	for _, side in ipairs({ "LEFT", "RIGHT" }) do
		local dir = side == "LEFT" and 1 or -1
		local flag = Art(rail, "hall_standard", "ARTWORK")
		flag:SetSize(Heraldry.RAIL - 2, Heraldry.RIBBON_HEIGHT)
		flag:SetPoint("TOP" .. side, rail, "TOP" .. side, dir * 4, -shoulder)
		-- only the cloth's columns of the picture, at the shape it was drawn (0.39.1 : was squeezed to a third)
		local cloth = Heraldry.STANDARD_WIDTH / 64
		if dir < 0 then flag:SetTexCoord(cloth, 0, 0, 1) else flag:SetTexCoord(0, cloth, 0, 1) end
		standards[#standards + 1] = flag
	end
	window.dwHallStandards = standards

	-- the page's frame lies round the page as the parchment does : its top edge between the page's tabs and the page
	-- (0.39.3 ; it was 7 points down the page, through every page's first row : the user's screenshot of Members,
	-- the search box, the check boxes and the lists' buttons on the line)
	local border = CreateFrame("Frame", nil, window)
	border:SetPoint("TOPLEFT", window, "TOPLEFT", left - 8, -(top - 6))
	border:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -(right - 8), bottom - 6)
	border:SetFrameLevel(window:GetFrameLevel() + 1)
	border:EnableMouse(false)
	window.dwHallBorder = border
	if not parchment then
		Kit.Fill(border, { .065, .035, .052, .98 })
		local water = Art(border, "crest", "BORDER")
		water:SetSize(300, 300)
		water:SetPoint("CENTER", border, "CENTER", 0, 0)
		water:SetAlpha(.027)
	end
	Kit.Border(border, { .56, .39, .23, .76 }, 1)
	for _, edge in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local x = edge:find("LEFT", 1, true) and 1 or -1
		local y = edge:find("TOP", 1, true) and 1 or -1
		local trim = Art(border, "hall_corner", "OVERLAY")
		trim:SetSize(18, 18)
		trim:SetPoint(edge, border, edge, 2 * x, -2 * y)
		trim:SetTexCoord(x == 1 and 0 or 1, x == 1 and 1 or 0, y == 1 and 0 or 1, y == 1 and 1 or 0)
	end
end

function Heraldry.Section(label)
	local rule = label:CreateTexture(nil, "BACKGROUND")
	rule:SetPoint("BOTTOMLEFT", label, "BOTTOMLEFT", 6, 0)
	rule:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", -6, 0)
	rule:SetHeight(1)
	Kit.Paint(rule, { .61, .40, .24, .63 })
end
