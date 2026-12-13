-- Dawnwatch: a button on the minimap's rim. Left click opens or closes the hub, right click opens the rally
-- draft, dragging moves it round the rim. Its own small frame : no library, nothing of the minimap is changed.
-- Settings has the switch to hide it ; /dw always works without it.
local ADDON, ns = ...

local Kit, Store, Compat = ns.Kit, ns.Store, ns.Compat

local Button = ns.Part("MinimapButton")

local button
local DEFAULT_ANGLE = 3.5 -- radians, counter-clockwise from the right : a little below the left side

local function Place()
	if not button then return end
	local angle = tonumber(Store.db.hub.minimapAngle) or DEFAULT_ANGLE
	local radius = (Compat.Plain(Minimap:GetWidth()) or 140) / 2 + 6
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- While it is dragged : follow the mouse round the rim.
local function Follow()
	local mx, my = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local px, py = GetCursorPosition()
	if not (Compat.Plain(mx) and Compat.Plain(my) and Compat.Plain(scale) and px and py) or scale == 0 then return end
	Store.db.hub.minimapAngle = math.atan2(py / scale - my, px / scale - mx)
	Place()
end

local function Build()
	if button or type(Minimap) ~= "table" or type(GetCursorPosition) ~= "function" then return end
	button = CreateFrame("Button", "DawnwatchMinimapButton", Minimap)
	button:SetSize(30, 30)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	local disc = button:CreateTexture(nil, "BACKGROUND")
	disc:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
	disc:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
	disc:SetTexture(Kit.MEDIA .. "pin_mate")   -- a round gold-rimmed disc, drawn for the map
	local crest = button:CreateTexture(nil, "ARTWORK")
	crest:SetPoint("TOPLEFT", button, "TOPLEFT", 6, -5)
	crest:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -6, 5)
	crest:SetTexture(Kit.MEDIA .. "icon")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnClick", function(_, which)
		if which == "RightButton" then ns.RallyDraft.Open() else ns.Hub.Toggle() end
	end)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Follow) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Dawnwatch", 0.94, 0.81, 0.46)
		GameTooltip:AddLine("Click: open the hub", 0.93, 0.89, 0.80)
		GameTooltip:AddLine("Right click: rally for backup", 0.93, 0.89, 0.80)
		GameTooltip:AddLine("Drag: move this button", 0.66, 0.61, 0.55)
		local open = 0
		for _, call in ipairs(ns.Rally.List()) do
			if ns.Rally.State(call) == "open" then open = open + 1 end
		end
		if open > 0 then GameTooltip:AddLine(open .. (open == 1 and " call for backup is open" or " calls for backup are open"), 0.96, 0.38, 0.33) end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	Place()
end

local function Apply()
	if Store.Setting("minimapButton") then
		Build()
		if button then button:Show() end
	elseif button then
		button:Hide()
	end
end

function Button.Shown()
	return button ~= nil and button:IsShown()
end

function Button.Login()
	Apply()
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "minimapButton" then Apply() end
	end)
end
