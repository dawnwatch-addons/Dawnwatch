-- Dawnwatch: the farm list on screen. What the plan is still short of, with the player's count beside each,
-- following the bags by itself. There while something is missing and gone when everything is there. Plain
-- frames, so it shows in a fight ; it can be dragged elsewhere and stays where it was put.
local ADDON, ns = ...

local Config, U, Kit, Compat, Store = ns.Config, ns.Util, ns.Kit, ns.Compat, ns.Store
local C = Kit.C

local Farm = ns.Part("FarmList")

local WIDTH, ROW = 236, 16
local frame
local lines = 0

local function Place()
	frame:ClearAllPoints()
	local x, y = tonumber(Store.db.hub.farmX), tonumber(Store.db.hub.farmY)
	if x and y then
		frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
	else
		frame:SetPoint("LEFT", UIParent, "LEFT", 30, 60) -- clear of the middle, and of the quest list on the right
	end
end

local function Build()
	if frame then return end
	frame = Kit.Panel(UIParent, C.bg, C.goldDim, "DawnwatchFarm")
	frame:SetFrameStrata("MEDIUM")
	frame:SetFrameLevel(20)
	frame:SetSize(WIDTH, 24 + ROW)
	frame:Hide()
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		local ux, uy = UIParent:GetCenter()
		if Compat.Plain(x) and Compat.Plain(y) and Compat.Plain(ux) and Compat.Plain(uy) then
			Store.db.hub.farmX, Store.db.hub.farmY = x - ux, y - uy
		end
	end)
	Place()
	local head = Kit.Heading(frame, "Farm list")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -6)
	local close = Kit.Button(frame, "x", 18, 16, "plain")
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -3)
	close:SetScript("OnClick", function()
		Store.Set("farmTracker", false)
		ns.Print("The farm list is hidden. /dw farm shows it again; the Plan page has it all.")
	end)
	Kit.Tip(close, "Hide", "Hides the farm list. /dw farm shows it again. Drag the list to move it.")
	local open = Kit.Button(frame, "plan", 40, 16, "plain")
	open:SetPoint("RIGHT", close, "LEFT", -4, 0)
	open:SetScript("OnClick", function() ns.Hub.Open("plan") end)
	Kit.Tip(open, "Open the plan", "The Plan page: the recipes, everything they take, and where each material turned up before.")
	frame.rows = {}
	for index = 1, Config.FARM_ROWS + 1 do
		local count = Kit.Text(frame, 11, "text", "RIGHT")
		count:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -22 - (index - 1) * ROW)
		count:SetWidth(64)
		local name = Kit.Text(frame, 11, "text")
		name:SetPoint("TOPLEFT", frame, "TOPLEFT", 76, -22 - (index - 1) * ROW)
		name:SetWidth(WIDTH - 82)
		frame.rows[index] = { count = count, name = name }
	end
end

local function Draw()
	local rows = Store.Setting("farmTracker") and ns.Plan.Farm() or {}
	local missing = 0
	for _, row in ipairs(rows) do
		if row.missing > 0 then missing = missing + 1 end
	end
	if missing == 0 then
		lines = 0
		if frame then frame:Hide() end
		return
	end
	Build()
	lines = math.min(#rows, Config.FARM_ROWS)
	local more = #rows - lines
	for index, parts in ipairs(frame.rows) do
		local row = index <= lines and rows[index] or nil
		if row then
			parts.count:SetText(row.have .. " / " .. row.need)
			parts.name:SetText(Kit.Inline(Kit.ItemIcon(row.item), 12) .. " " .. row.name) -- with its icon (0.18.5)
			Kit.Colour(parts.count, row.missing > 0 and "goldHi" or "good")
			Kit.Colour(parts.name, row.missing > 0 and "text" or "good")
		elseif index == lines + 1 and more > 0 then
			parts.count:SetText("")
			parts.name:SetText("and " .. more .. " more")
			Kit.Colour(parts.name, "dim")
		end
		parts.count:SetShown(row ~= nil)
		parts.name:SetShown(row ~= nil or (index == lines + 1 and more > 0))
	end
	frame:SetSize(WIDTH, 28 + (lines + (more > 0 and 1 or 0)) * ROW)
	frame:Show()
end

-- How many materials the list shows now (0 when it is not on screen).
function Farm.Shown()
	return frame ~= nil and frame:IsShown() and lines or 0
end

function Farm.Login()
	ns.Listen("PLAN_CHANGED", Draw)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "farmTracker" then Draw() end
	end)
	Draw()
end
