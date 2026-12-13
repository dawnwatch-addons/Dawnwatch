-- Dawnwatch: the notice bell beside the minimap (0.24.0). It shows only while something waits in Features\Notices.lua :
-- a call that came while the player was busy, requests the player can make in a capital, bank requests for officers.
--   click               opens the newest (a call's banner and the Muster board ; the Requests page)
--   right-click         dismisses the newest ; with Shift, all of them
--   Shift + drag        moves it anywhere ; Settings, Notices puts it back
-- Its own frame on the screen, not the minimap's child : collectors of minimap buttons leave it alone, and it does not
-- hide with the Dawnwatch minimap button. Pictures drawn by tools\dawnwatch_art.py (bell, badge, pin_ring).
local ADDON, ns = ...

local U, Kit, Store, Compat = ns.Util, ns.Kit, ns.Store, ns.Compat

local Bell = ns.Part("Bell")

local bell
local GLOW_SECONDS = 4
local SHOWN_IN_TOOLTIP = 8
local BESIDE = 0.5 -- radians clockwise from the Dawnwatch minimap button, round the rim

-- Beside the Dawnwatch minimap button on the minimap's rim, or where the player put it.
local function Place()
	if not bell then return end
	bell:ClearAllPoints()
	local x, y = tonumber(Store.db.hub.bellX), tonumber(Store.db.hub.bellY)
	if x and y then
		bell:SetPoint("CENTER", UIParent, "CENTER", x, y)
	elseif type(Minimap) == "table" then
		local angle = (tonumber(Store.db.hub.minimapAngle) or 3.5) - BESIDE
		local radius = (Compat.Plain(Minimap:GetWidth()) or 140) / 2 + 6
		bell:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	else
		bell:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -190, -40)
	end
end

-- A soft pulse for a few seconds when something new comes ; never a flash.
local function Glow()
	if not bell then return end
	local started = ns.Uptime()
	bell.glow:Show()
	bell:SetScript("OnUpdate", function()
		local age = ns.Uptime() - started
		if age >= GLOW_SECONDS then
			bell.glow:Hide()
			bell:SetScript("OnUpdate", nil)
			return
		end
		bell.glow:SetAlpha(0.25 + 0.45 * (0.5 - 0.5 * math.cos(age * math.pi)))
	end)
end

-- Is the game's tooltip showing for the bell ? (asked as the build's own action buttons ask it)
local function Owns()
	return bell ~= nil and GameTooltip ~= nil and GameTooltip:IsShown() and GameTooltip.GetOwner ~= nil and GameTooltip:GetOwner() == bell
end

local function Tooltip(self)
	if not GameTooltip then return end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Dawnwatch", 0.94, 0.81, 0.46)
	local all = ns.Notices.List()
	for index, notice in ipairs(all) do
		if index > SHOWN_IN_TOOLTIP then
			GameTooltip:AddLine("and " .. (#all - SHOWN_IN_TOOLTIP) .. " more", 0.66, 0.61, 0.55)
			break
		end
		GameTooltip:AddLine(notice.text .. "  |cffa89c8c" .. U.Since(ns.Now() - notice.at) .. "|r", 0.93, 0.89, 0.80)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click: open the newest", 0.66, 0.61, 0.55)
	GameTooltip:AddLine("Right click: dismiss the newest; Shift + right click: all", 0.66, 0.61, 0.55)
	GameTooltip:AddLine("Shift + drag: move the bell", 0.66, 0.61, 0.55)
	GameTooltip:Show()
end

local function Build()
	if bell then return end
	bell = CreateFrame("Button", "DawnwatchBell", UIParent)
	bell:SetSize(28, 28)
	bell:SetFrameStrata("MEDIUM")
	bell:SetFrameLevel(9)
	bell:SetMovable(true)
	bell:SetClampedToScreen(true)
	bell.glow = bell:CreateTexture(nil, "BACKGROUND")
	bell.glow:SetPoint("TOPLEFT", bell, "TOPLEFT", -9, 9)
	bell.glow:SetPoint("BOTTOMRIGHT", bell, "BOTTOMRIGHT", 9, -9)
	bell.glow:SetTexture(Kit.MEDIA .. "pin_ring")
	bell.glow:SetBlendMode("ADD")
	bell.glow:Hide()
	local face = bell:CreateTexture(nil, "ARTWORK")
	face:SetAllPoints(bell)
	face:SetTexture(Kit.MEDIA .. "bell")
	bell.badge = CreateFrame("Frame", nil, bell)
	bell.badge:SetSize(17, 17)
	bell.badge:SetPoint("CENTER", bell, "TOPRIGHT", -3, -3)
	local disc = bell.badge:CreateTexture(nil, "ARTWORK")
	disc:SetAllPoints(bell.badge)
	disc:SetTexture(Kit.MEDIA .. "badge")
	bell.count = Kit.Text(bell.badge, 10, "goldHi", "CENTER", "OUTLINE")
	bell.count:SetPoint("CENTER", bell.badge, "CENTER", 0, 0)
	bell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	bell:RegisterForDrag("LeftButton")
	bell:SetScript("OnClick", function(_, which)
		if which == "RightButton" then
			if IsShiftKeyDown and IsShiftKeyDown() then ns.Notices.DismissAll() else ns.Notices.Dismiss() end
		else
			ns.Notices.Open()
		end
	end)
	bell:SetScript("OnDragStart", function(self)
		if IsShiftKeyDown and IsShiftKeyDown() then
			self.moving = true
			self:StartMoving()
		end
	end)
	bell:SetScript("OnDragStop", function(self)
		if not self.moving then return end
		self.moving = nil
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		local cx, cy = UIParent:GetCenter()
		x, y, cx, cy = Compat.Plain(x), Compat.Plain(y), Compat.Plain(cx), Compat.Plain(cy)
		if x and y and cx and cy then
			Store.db.hub.bellX, Store.db.hub.bellY = math.floor(x - cx + 0.5), math.floor(y - cy + 0.5)
		end
		Place()
	end)
	bell:SetScript("OnEnter", Tooltip)
	bell:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	bell:Hide()
	Place()
end

local function Apply(key, new)
	local count = ns.Notices.Count()
	if count == 0 or not Store.Setting("bell") then
		if bell then
			bell:Hide()
			if Owns() then GameTooltip:Hide() end
		end
		return
	end
	Build()
	bell.count:SetText(count > 99 and "99+" or tostring(count))
	bell:Show()
	if new then Glow() end
	if Owns() then Tooltip(bell) end
end

-- Back beside the minimap button.
function Bell.Reset()
	Store.db.hub.bellX, Store.db.hub.bellY = nil, nil
	Place()
end

function Bell.Shown()
	return bell ~= nil and bell:IsShown()
end

function Bell.Frame() return bell end

-- A notice to see the bell with : Settings, Notices has the button.
function Bell.Test()
	local wasOn = Store.Setting("bell")
	ns.Notices.Add({ key = "test", kind = "test", text = "A test notice: what waits for you shows here",
		open = function() ns.Print("That was a test notice. A call or a request opens its own page from here.") end })
	return wasOn
end

function Bell.Login()
	ns.Listen("NOTICES_CHANGED", Apply)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "bell" then Apply() end
	end)
end
