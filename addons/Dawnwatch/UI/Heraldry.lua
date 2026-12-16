-- Original Crimson Dawn window ornament. Decorations never take input and
-- stay on their own layers so every page keeps its existing hit targets.
local _, ns = ...
local Kit = ns.Kit
local Heraldry = ns.Part("Heraldry")
Heraldry.RAIL = 40
Heraldry.RIBBON_HEIGHT = 445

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
	local medallion = Art(header, "hall_medallion", "ARTWORK")
	medallion:SetSize(64, 64)
	medallion:SetPoint("LEFT", header, "LEFT", 45, 0)
	local crest = Art(header, "crest", "OVERLAY")
	crest:SetSize(50, 50)
	crest:SetPoint("CENTER", medallion, "CENTER", 0, 0)
	Rule(header, 1, 1, -1, { .74, .51, .27, .53 })
	header.dwHallMedallion, header.dwHallCrest = medallion, crest
end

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
		if dir < 0 then flag:SetTexCoord(1, 0, 0, 1) end
		standards[#standards + 1] = flag
	end
	window.dwHallStandards = standards

	local border = CreateFrame("Frame", nil, window)
	border:SetPoint("TOPLEFT", window, "TOPLEFT", left - 8, -(top + 41))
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
