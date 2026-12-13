-- The game's own frame templates, as far as Dawnwatch's windows touch them : the parts a template gives a frame,
-- under the keys this build's XML gives them (read from refs\wow-ui-source, Blizzard_SharedXML), and nothing of
-- how they look. What a part looks like in the pictures is preview.py's guess.
--
-- A client with `noTemplates = true` has none of them : CreateFrame raises, as the game does for a template it
-- does not know. A client with `noArt = true` says "no such image" to every image of the game's.
local sim = ...

local T = sim.templates
local FONT = "Fonts\\FRIZQT__.TTF"

local function Texture(widget, key, layer, file)
	local texture = widget:CreateTexture(nil, layer or "BACKGROUND")
	if file then texture:SetTexture(file) end
	rawset(widget, key, texture)
	return texture
end

local function Text(widget, key, size)
	local text = widget:CreateFontString(nil, "OVERLAY")
	text:SetFont(FONT, size or 12, "")
	rawset(widget, key, text)
	return text
end

-- The frame pieces round a window or a well : the game lays them out by a layout's name.
local function NineSlice(widget, env, layout)
	local slice = env.CreateFrame("Frame", nil, widget)
	slice:SetAllPoints(widget)
	slice._template = "NineSlice:" .. layout
	rawset(slice, "SetCenterColor", function(self, r, g, b, a) self._center = { r, g, b, a or 1 } end)
	rawset(slice, "SetBorderColor", function(self, r, g, b, a) self._edge = { r, g, b, a or 1 } end)
	rawset(widget, "NineSlice", slice)
	return slice
end

local function Title(widget, env, left)
	local holder = env.CreateFrame("Frame", nil, widget)
	holder:SetPoint("TOPLEFT", widget, "TOPLEFT", left, -1)
	holder:SetPoint("TOPRIGHT", widget, "TOPRIGHT", -24, -1)
	holder:SetHeight(20)
	local text = Text(holder, "TitleText", 12)
	text:SetTextColor(1, 0.82, 0, 1)
	text:SetPoint("LEFT", holder, "LEFT", 0, 0)
	text:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	text:SetHeight(20)
	text:SetJustifyH("CENTER")
	rawset(widget, "TitleContainer", holder)
end

local function Stone(widget, left)
	local stone = Texture(widget, "Bg", "BACKGROUND", "Interface\\FrameGeneral\\UI-Background-Rock")
	stone:SetPoint("TOPLEFT", widget, "TOPLEFT", left, -21)
	stone:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", -2, 2)
end

T.UIPanelCloseButton = function(widget)
	widget:SetSize(24, 24)
	widget:SetScript("OnClick", function(self) self:GetParent():Hide() end)
end

T.DefaultPanelTemplate = function(widget, client, env)
	Stone(widget, 6)
	NineSlice(widget, env, "ButtonFrameTemplateNoPortrait")
	Title(widget, env, 30)
end

T.PortraitFrameTemplate = function(widget, client, env)
	Stone(widget, 2)
	-- the frame's edge and its title at the levels the game's template gives them (SharedUIPanelTemplates.xml:381,
	-- :600), so that what is laid over the edge can be checked against them (0.21.0)
	NineSlice(widget, env, "PortraitFrameTemplate"):SetFrameLevel(500)
	Title(widget, env, 58)
	widget.TitleContainer:SetFrameLevel(510)
	local holder = env.CreateFrame("Frame", nil, widget)
	holder:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, 0)
	holder:SetSize(62, 62)
	holder:SetFrameLevel(400)
	local portrait = Texture(holder, "portrait", "ARTWORK")
	portrait:SetSize(62, 62)
	portrait:SetPoint("TOPLEFT", holder, "TOPLEFT", -5, 7)
	rawset(widget, "PortraitContainer", holder)
	local close = env.CreateFrame("Button", nil, widget, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", widget, "TOPRIGHT", 1, 0)
	rawset(widget, "CloseButton", close)
end

T.InsetFrameTemplate = function(widget, client, env)
	local marble = Texture(widget, "Bg", "BACKGROUND", "Interface\\FrameGeneral\\UI-Background-Marble")
	marble:SetAllPoints(widget)
	NineSlice(widget, env, "InsetFrameTemplate")
end

T.TooltipBackdropTemplate = function(widget, client, env)
	local slice = NineSlice(widget, env, "TooltipDefaultLayout")
	slice._center, slice._edge = { 0.09, 0.09, 0.19, 1 }, { 1, 1, 1, 1 }
	rawset(widget, "SetBackdropColor", function(self, r, g, b, a) slice._center = { r, g, b, a or 1 } end)
	rawset(widget, "SetBackdropBorderColor", function(self, r, g, b, a) slice._edge = { r, g, b, a or 1 } end)
end

T.UIPanelButtonTemplate = function(widget)
	for _, key in ipairs({ "Left", "Middle", "Right" }) do Texture(widget, key, "BACKGROUND", "Interface\\Buttons\\UI-Panel-Button-Up") end
end

T.UICheckButtonTemplate = function(widget)
	widget:SetSize(32, 32)
	local text = Text(widget, "Text", 10)
	text:SetPoint("LEFT", widget, "RIGHT", -2, 0)
end

T.InputBoxTemplate = function(widget)
	for _, key in ipairs({ "Left", "Middle", "Right" }) do Texture(widget, key, "BACKGROUND", "Interface\\Common\\Common-Input-Border") end
end

T.SearchBoxTemplate = function(widget, client, env)
	T.InputBoxTemplate(widget)
	local icon = Texture(widget, "searchIcon", "OVERLAY")
	icon:SetSize(14, 14)
	icon:SetPoint("LEFT", widget, "LEFT", 1, -2)
	local clear = env.CreateFrame("Button", nil, widget)
	clear:SetSize(17, 17)
	clear:SetPoint("RIGHT", widget, "RIGHT", -3, 0)
	clear:Hide()
	rawset(widget, "clearButton", clear)
	local words = Text(widget, "Instructions", 10)
	words:SetPoint("LEFT", widget, "LEFT", 16, 0)
end

sim.extend(function(client, env)
	env.C_Texture = env.C_Texture or {}
	-- an item's or a spell's icon : a file number (the game's numbers are larger ; these only need to differ)
	env.C_Item.GetItemIconByID = function(id) if client.noItemIcons then return nil end return type(id) == "number" and 130000 + id or nil end
	-- what the player wears : client.equipped = { [slot] = "12345:1503:0:0:0:0:-12" } (what follows "item:")
	env.GetInventoryItemLink = function(unit, slot)
		local worn = unit == "player" and client.equipped and client.equipped[slot]
		if not worn then return nil end
		local id = tonumber(worn:match("^(%d+)"))
		return "|cff1eff00|Hitem:" .. worn .. "::::|h[" .. tostring(sim.items[id] or "item") .. "]|h|r"
	end
	-- an item's level : sim.ilvl[id], else 50
	env.C_Item.GetDetailedItemLevelInfo = function(item)
		local id = tonumber(tostring(item):match("item:(%d+)"))
		return id and ((sim.ilvl and sim.ilvl[id]) or 50) or nil
	end
	-- the game's rules for this realm : client.preset (0 Classic, 1 Enhanced), client.hardcore
	env.C_GameRules = {
		GetForeverExperiencePreset = function() return client.preset or 0 end,
		IsHardcoreActive = function() return client.hardcore == true end,
	}
	-- the character's skill lines : client.skills = { [skill line] = { name, rank, max } } (a rogue's Lockpicking is 633)
	env.C_SkillInfo = {
		GetSkillLineInfoByID = function(id)
			local skill = client.skills and client.skills[id]
			if not skill then return nil end
			return { skillID = id, name = skill.name, isHeader = false, isCollapsed = false, rank = skill.rank, tempPoints = 0, modifier = 0,
				maxRank = skill.max, isAbandonable = false, stepCost = 0, rankCost = 0, minLevel = 0, costType = 0, parentSkillLineID = 0 }
		end,
		GetNumSkillLines = function() return 0 end,
		GetSkillLineInfo = function() return nil end,
	}
	env.C_Spell.GetSpellTexture = function(id) return type(id) == "number" and 140000 + id or nil end
	env.C_Texture.GetAtlasInfo = function(atlas)
		assert(type(atlas) == "string", "GetAtlasInfo: an atlas is named by a string")
		if client.noArt then return nil end
		return { width = 16, height = 16 }
	end
end)
