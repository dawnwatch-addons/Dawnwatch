-- Dawnwatch: the Gear page's model (0.25.0). The one picked, in three dimensions, in what they wear : turned by
-- dragging, brought closer with the mouse wheel, weapons drawn or sheathed.
--
-- Who it shows, as this build allows (FrameAPIDressUpModel, FrameAPICharacterModelBase) :
--   the player : as they are (SetUnit "player") ;
--   a guildmate in the player's group, online and close enough for the game to draw : as they are (SetUnit on
--   their group unit : their own race, face and gear) ;
--   anyone else : their gear tried on the player's own character (SetUnit "player", Undress, TryOn each item, the
--   weapons with their enchant's glow). The game has nothing to give a model someone's looks from afar, and the
--   page says so.
local ADDON, ns = ...

local Config, U, Kit, Compat = ns.Config, ns.Util, ns.Kit, ns.Compat
local Try, Plain = Compat.Try, Compat.Plain

local GearModel = {}
ns.GearModel = GearModel

GearModel.ROTATION = 0.4    -- radians : a little turned, as the game's own models stand
GearModel.DRAG = 0.010      -- radians a pixel of dragging (the game's MODELFRAME_DRAG_ROTATION_CONSTANT)
GearModel.ZOOM_MAX, GearModel.ZOOM_STEP = 0.8, 0.15 -- the game's MODELFRAME_MAX_PLAYER_ZOOM and _ZOOM_STEP
local HANDS = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT" }
-- (0.45.0) what TryOn answers for an item the client has still to load : that piece is not on the model yet
local PENDING = Enum and Enum.ItemTryOnReason and Enum.ItemTryOnReason.DataPending or 3
local RETRIES = 10           -- the player's own model may not be ready just after logging in : asked again, once a second

local CAPTIONS = {
	self = "You, as you are",
	unit = "As they are: in your group, close by",
	tried = "Their gear, on your own character",
}
-- (0.27.0) the Gear Guide's : its caption is the page's
local WHY = {
	self = "What you wear now. Drag to turn, the mouse wheel to come closer.",
	unit = "They are in your group and close enough for the game to draw them: their own looks and gear.",
	tried = "The game draws someone else only when they are in your group and close by. Until then their gear is tried on your own character, each weapon with its enchant.",
	guide = "These items tried on your own character. One the client has not loaded yet shows once it has.",
}

local function Apply(view)
	local model = view.model
	model:SetSheathed(view.sheathed and true or false)
	model:SetRotation(view.rotation, false)
	model:SetPortraitZoom(view.zoom)
end

-- Dress the model for `name` ; `entry` is what Gear.Of(name) holds. Nothing is done again for the same person in
-- the same gear (the page draws often). `as` (0.27.0, the Gear Guide) : { key, caption } : the items tried on the
-- player's own character, whoever's they are.
local function Dress(view, name, entry, again, as)
	local model = view.model
	local unit = not as and name ~= ns.Me() and Compat.UnitInSight(name) or nil
	local mode = as and "guide" or (name == ns.Me() and "self" or (unit and "unit" or "tried"))
	name = as and as.key or name
	local strings = {}
	for _, slot in ipairs(ns.Gear.SLOTS) do
		local item = entry and entry.slots[slot[1]]
		if item then strings[#strings + 1] = slot[1] .. "=" .. ns.Gear.ItemString(item) end
	end
	local signature = mode .. "|" .. tostring(name) .. "|" .. (unit or "") .. "|" .. table.concat(strings, ",")
	if signature == view.signature and not again then return end
	view.signature, view.mode, view.who = signature, mode, name
	view.caption:SetText(as and as.caption or CAPTIONS[mode])
	-- the player's own model is drawn from their character : not before the game has it ready
	local ready = Plain(Try(IsUnitModelReadyForUI, "player"))
	if ready == false and (mode ~= "unit") then
		view.caption:SetText("Your character is not ready to draw yet...")
		view.signature = nil
		view.tries = (view.tries or 0) + 1
		if view.tries <= RETRIES then
			ns.After(1, function()
				if view.who == name and view.frame:IsVisible() then Dress(view, not as and name or nil, entry, true, as) end
			end)
		end
		return
	end
	view.tries = 0
	view.tried = {}
	local pending = false
	if mode == "unit" then
		model:SetUnit(unit, false)
	else
		model:SetUnit("player", false)
		if mode == "tried" or mode == "guide" then
			model:Undress()
			for _, slot in ipairs(ns.Gear.SLOTS) do
				local item = entry and entry.slots[slot[1]]
				if item then
					local hand = HANDS[slot[1]]
					local enchant = hand and (item.enchant or 0) > 0 and item.enchant or nil
					if Plain(model:TryOn("item:" .. ns.Gear.ItemString(item), hand, enchant)) == PENDING then
						pending = true
						Compat.ItemName(item.id) -- the game is asked for it when it has not the name
					end
					view.tried[#view.tried + 1] = slot[1]
				end
			end
		end
	end
	Apply(view)
	-- (0.45.0) dressed again once a second until every piece is loaded, while the same is shown
	view.waits = pending and (again == "pending" and (view.waits or 0) + 1 or 1) or 0
	if pending and view.waits <= RETRIES then
		ns.After(1, function()
			if view.signature ~= signature then return end
			if view.frame:IsVisible() then return Dress(view, not as and name or nil, entry, "pending", as) end
			view.signature = nil -- the page was left half dressed : dressed anew when it is back
		end)
	end
end

-- The model's frame in `parent` : view.frame (to place), view:Show(name, entry), view:Clear(), view:Reset().
function GearModel.Make(parent, width, height)
	local view = { rotation = GearModel.ROTATION, zoom = 0, sheathed = false }
	local frame = Kit.Well(parent)
	frame:SetSize(width, height)
	view.frame = frame
	view.caption = Kit.Text(frame, 11, "gold", "CENTER")
	view.caption:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6)
	view.caption:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
	view.caption:SetWordWrap(true)
	local ok, model = pcall(CreateFrame, "DressUpModel", nil, frame)
	if not ok or not model then
		view.caption:SetText("This game gives no 3D model here.")
		function view:Show() end
		function view:Clear() end
		function view:Reset() end
		function view:Wear() end
		return view
	end
	view.model = model
	model:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -34)
	model:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 32)
	model:SetKeepModelOnHide(true)
	model:EnableMouse(true)
	model:EnableMouseWheel(true)

	-- turning : drag with the left button ; the wheel : closer, farther
	model:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			view.dragging = true
			view.lastX = (GetCursorPosition())
		end
	end)
	model:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" then view.dragging = false end
	end)
	model:SetScript("OnHide", function() view.dragging = false end)
	model:SetScript("OnUpdate", function()
		if not view.dragging then return end
		local x = (GetCursorPosition())
		if type(x) ~= "number" or type(view.lastX) ~= "number" then return end
		view.rotation = (view.rotation + (x - view.lastX) * GearModel.DRAG) % (2 * math.pi)
		view.lastX = x
		model:SetRotation(view.rotation, false)
	end)
	model:SetScript("OnMouseWheel", function(_, delta)
		view.zoom = math.max(0, math.min(GearModel.ZOOM_MAX, view.zoom + (delta or 0) * GearModel.ZOOM_STEP))
		model:SetPortraitZoom(view.zoom)
	end)
	Kit.Tip(model, "3D model", function() return WHY[view.mode or "self"] .. "\n\nDrag to turn, the mouse wheel to come closer." end)

	-- a narrow model (the Gear Guide's sets) : narrower buttons
	local narrow = (width or 210) < 170
	local reset = Kit.Button(frame, "Reset", narrow and 54 or 64, 22)
	reset:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 6, 6)
	reset:SetScript("OnClick", function() view:Reset() end)
	Kit.Tip(reset, "Reset", "Turn it back and step back to where it started.")
	local sheathe = Kit.Button(frame, "Sheathe", narrow and 72 or 82, 22)
	sheathe:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
	sheathe:SetScript("OnClick", function()
		view.sheathed = not view.sheathed
		sheathe:SetLabel(view.sheathed and "Draw" or "Sheathe")
		model:SetSheathed(view.sheathed)
	end)
	Kit.Tip(sheathe, "Weapons", "Put the weapons away, or take them in hand.")
	view.reset, view.sheathe = reset, sheathe

	function view:Show(name, entry)
		frame:Show()
		Dress(view, name, entry)
	end
	-- (0.27.0) items = { [slot] = item number } tried on the player's own character ; `key` names what they are
	function view:Wear(key, items, caption)
		frame:Show()
		local entry = { slots = {} }
		for slot, id in pairs(items or {}) do entry.slots[slot] = { id = id, enchant = 0, suffix = 0 } end
		Dress(view, nil, entry, false, { key = tostring(key), caption = caption or "" })
	end
	function view:Clear()
		view.signature, view.who, view.mode = nil, nil, nil
		model:ClearModel()
		view.caption:SetText("")
	end
	function view:Reset()
		view.rotation, view.zoom = GearModel.ROTATION, 0
		Apply(view)
	end
	return view
end
