-- Dawnwatch: its own pins on the world map. Plain frames laid on the map's canvas and placed by the same
-- normalized positions the map uses ; nothing is added to the game's own pin machinery, and the map is only
-- listened to (hooks), never changed. So a pin shows on every map this client can draw, whether or not that
-- map takes the game's waypoint.
--
-- Anything can supply pins : Pins.Source("rallies", function() return { pin, ... } end), a pin being
--   { key, map, x, y, kind = "rally" | "camp" | "mate" | "site", title, lines = { ... }, faded, onClick }
local ADDON, ns = ...

local Geo = ns.Geo

local Pins = ns.Part("Pins")

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local LOOK = {
	rally = { texture = "pin_rally", size = 34 },
	camp = { texture = "pin_camp", size = 28 },
	mate = { texture = "pin_mate", size = 16 },
	site = { texture = "pin_site", size = 26 },
}
local FOCUS_SHOWN = 90    -- seconds the ring round a pin just pointed at keeps pulsing

local sources, order = {}, {}
local pool, used = {}, 0
local hooked = false
Pins.focus = nil          -- { key, site, title, till }
Pins.shown = {}           -- what is on the map now : key -> pin (for tests and /dw diag)

function Pins.Source(name, fn)
	if not sources[name] then order[#order + 1] = name end
	sources[name] = fn
end

local function Map()
	local frame = WorldMapFrame
	if frame and frame.GetCanvas and frame.GetMapID then return frame end
	return nil
end

local function Tooltip(self)
	local pin = self.pin
	if not pin or not GameTooltip then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(pin.title or "Dawnwatch", 0.93, 0.80, 0.45)
	for _, line in ipairs(pin.lines or {}) do GameTooltip:AddLine(line, 0.93, 0.89, 0.80, true) end
	GameTooltip:Show()
end

local function Pulse(self, elapsed)
	self.clock = (self.clock or 0) + elapsed
	local wave = 0.5 + 0.5 * math.sin(self.clock * 5)
	self.ring:SetAlpha(0.35 + 0.65 * wave)
	local size = self.base * (1.5 + 0.35 * wave)
	self.ring:SetSize(size, size)
end

local function Acquire(canvas)
	used = used + 1
	local frame = pool[used]
	if not frame then
		frame = CreateFrame("Button", nil, canvas)
		frame.icon = frame:CreateTexture(nil, "ARTWORK")
		frame.icon:SetAllPoints(frame)
		frame.label = ns.Kit.Text(frame, 12, "goldHi")
		frame.label:SetPoint("CENTER")
		frame.ring = frame:CreateTexture(nil, "OVERLAY")
		frame.ring:SetPoint("CENTER", frame, "CENTER", 0, 0)
		frame.ring:SetTexture(MEDIA .. "pin_ring")
		frame:SetScript("OnEnter", Tooltip)
		frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		frame:SetScript("OnClick", function(self)
			if self.pin and self.pin.onClick then ns.Safely(self.pin.onClick, self.pin) end
		end)
		pool[used] = frame
	end
	return frame
end

-- The game restricts frame levels on the map during a fight (a lead : OpenMap waits for the fight's end to lift
-- other addons' icons). So a handful of pins are made ahead, outside a fight, at the level they need ; in a
-- fight a pin keeps the level it has.
local function Prepare(canvas, level)
	if ns.Compat.InCombat() then return end
	local before = used
	for _ = #pool + 1, 12 do
		local frame = Acquire(canvas)
		frame:SetFrameLevel(level)
		frame.dwLevelled = true
		frame:Hide()
	end
	used = before
end

local function Collect()
	local all = {}
	for _, name in ipairs(order) do
		local ok, list = pcall(sources[name])
		if ok and type(list) == "table" then
			for _, pin in ipairs(list) do all[#all + 1] = pin end
		end
	end
	local focus = Pins.focus
	if focus and focus.till > ns.Uptime() then
		local known = false
		for _, pin in ipairs(all) do
			if pin.key == focus.key then
				pin.focused, known = true, true
			end
		end
		-- a place pointed at that no source draws (where a whispering guildmate stands, say) gets a pin of its own
		if not known then
			all[#all + 1] = { key = focus.key, map = focus.site.map, x = focus.site.x, y = focus.site.y, kind = "site",
				title = focus.title or "Dawnwatch", lines = { Geo.Describe(focus.site, true) }, focused = true }
		end
	end
	return all
end

function Pins.Refresh()
	local map = Map()
	Pins.shown = {}
	for index = 1, #pool do pool[index]:Hide() end
	used = 0
	if not map or not map:IsShown() then return end
	local viewed = map:GetMapID()
	local canvas = map:GetCanvas()
	if not viewed or not canvas then return end
	local canvasScale = map.GetCanvasScale and map:GetCanvasScale() or 1
	if type(canvasScale) ~= "number" or canvasScale <= 0 then canvasScale = 1 end
	local scale = 1 / canvasScale
	local width, height = canvas:GetWidth(), canvas:GetHeight()
	local level = canvas:GetFrameLevel() + 2600
	-- OpenMap's stitched world (Features\Bridges.lua) : its art reaches high, and it shows places beyond the map underneath
	local art = ns.Bridges.ArtLevel()
	if art and art + 10 > level then level = art + 10 end
	local stitched = ns.Bridges.Stitched()
	local every = ns.Store.Setting("mapPins") ~= false
	local fight = ns.Compat.InCombat()
	Prepare(canvas, level)
	used = 0

	for _, pin in ipairs(Collect()) do
		local x, y = Geo.OnMap(pin, viewed)
		if stitched then
			local sx, sy = ns.Bridges.StitchedPoint(pin, viewed)
			if sx then x, y = sx, sy end
		end
		if x and (every or pin.focused) then
			local look = LOOK[pin.kind] or LOOK.site
			local frame = Acquire(canvas)
			frame.pin, frame.base = pin, look.size
			frame:SetScale(scale)
			frame:SetSize(look.size, look.size)
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", canvas, "TOPLEFT", (width * x) / scale, -(height * y) / scale)
			if not fight or not frame.dwLevelled then
				frame:SetFrameLevel(level + (pin.focused and 20 or (pin.kind == "rally" and 10 or 0)))
				frame.dwLevelled = true
			end
			frame.icon:SetTexture(MEDIA .. look.texture)
			frame.label:SetText(pin.label or "")
			frame:SetAlpha(pin.faded and 0.55 or 1)
			if pin.focused then
				frame.ring:Show()
				frame:SetScript("OnUpdate", Pulse)
			else
				frame.ring:Hide()
				frame:SetScript("OnUpdate", nil)
			end
			frame:Show()
			Pins.shown[pin.key] = pin
		end
	end
end

-- Point at a place : its pin gets a pulsing ring for a while.
function Pins.Focus(key, site, title)
	Pins.focus = { key = key, site = { map = site.map, x = site.x, y = site.y, place = site.place }, title = title, till = ns.Uptime() + FOCUS_SHOWN }
	Pins.Refresh()
end

function Pins.Unfocus(key)
	if Pins.focus and (key == nil or Pins.focus.key == key) then
		Pins.focus = nil
		Pins.Refresh()
	end
end

local function Hook()
	local map = Map()
	if hooked or not map then return end
	hooked = true
	map:HookScript("OnShow", Pins.Refresh)
	if type(map.OnMapChanged) == "function" then hooksecurefunc(map, "OnMapChanged", Pins.Refresh) end
	if type(map.OnCanvasScaleChanged) == "function" then hooksecurefunc(map, "OnCanvasScaleChanged", Pins.Refresh) end
end

function Pins.Login()
	Hook()
	ns.OnEvent("ADDON_LOADED", function() Hook() end)
	ns.Listen("PINS_CHANGED", Pins.Refresh)
	ns.OnEvent("PLAYER_REGEN_ENABLED", Pins.Refresh) -- the fight is over : every pin gets its proper level
end
