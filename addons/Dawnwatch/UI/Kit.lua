-- Dawnwatch: the look, and the few widgets every window is made of.
--
-- Since 0.11.0 the windows are made of the game's own parts : its window frame with the round portrait, its
-- stone and marble grounds, its red buttons, tick boxes and edit boxes (the maker's word on the flat look of
-- 0.6.0 to 0.10.2 : "kind of square, basic"). What is Crimson Dawn's own stays : the crest in the portrait, a
-- crimson cast over the stone, antique gold for headings and lines, parchment for text, the rising sun behind
-- the guild's name.
--
-- How it is done, and why it cannot break a window :
--   * a part of the game's is asked for by its template's name ; a client that does not know the name raises,
--     that is caught, and the part is made plain instead (the flat look of old, part by part). Kit.missing
--     lists what was refused, for the self-check.
--   * the templates give the art ; every word is a text of Dawnwatch's own, so nothing depends on how a
--     template names its label.
--   * an image of the game's is set by file and the client says whether it has it ; without it a colour stands in.
--   * nothing secure is used, so every window may still be opened, closed and clicked in a fight.
--   * Settings has "Window style: plain" for whoever wants the flat look, or needs it.
--
-- Since 0.13.0 a page lies on parchment, the game's own (its achievement book's), as the maker's reference
-- picture had it : texts on it are dark ink, a colour written into a text is darkened until it reads there, a
-- panel or a list on it is a card of lighter parchment, headings are in the game's Morpheus letters. What is
-- not on parchment (the sidebar, the header, buttons, boxes to type in, windows of their own) stays dark, with
-- light letters. A frame says which it is by `dwGround` ("paper" or "dark") ; a text asks the frames it
-- stands in, nearest first. "Window style: dark stone" in Settings keeps the pages as they were.
-- And icons : the game's own, by file, by item, by spell, by class ; a question mark where the game has none.
local ADDON, ns = ...

local Kit = ns.Part("Kit")

Kit.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
Kit.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
Kit.TITLE_FONT = "Fonts\\MORPHEUS.TTF"      -- the game's own letters for quest titles (Blizzard_Fonts_Shared)

local C = {
	bg = { 0.075, 0.028, 0.032, 0.97 },        -- the window : near-black crimson
	panel = { 0.135, 0.042, 0.050, 0.96 },     -- a panel on it
	inset = { 0.050, 0.018, 0.022, 0.95 },     -- a well : lists, boxes to type in
	row = { 0.230, 0.062, 0.072, 0.90 },       -- a row under the mouse
	selected = { 0.420, 0.085, 0.100, 0.95 },  -- the selected row
	crimson = { 0.545, 0.090, 0.110, 1 },      -- deep crimson
	crimsonHi = { 0.700, 0.140, 0.160, 1 },
	gold = { 0.788, 0.635, 0.294, 1 },         -- antique gold
	goldHi = { 0.940, 0.810, 0.460, 1 },
	goldDim = { 0.470, 0.375, 0.180, 1 },
	text = { 0.930, 0.890, 0.800, 1 },         -- parchment
	dim = { 0.660, 0.610, 0.550, 1 },
	dark = { 0.090, 0.030, 0.030, 1 },         -- text on gold
	good = { 0.480, 0.820, 0.470, 1 },
	warn = { 0.960, 0.680, 0.260, 1 },
	bad = { 0.960, 0.380, 0.330, 1 },
	off = { 0.400, 0.370, 0.350, 1 },
}
Kit.C = C

-- The same colours as ink on parchment. Since 0.13.1 darker (the maker : "some of the fonts are hard to see on the
-- new backgrounds") : the faint ones most of all, which had been hardly darker than the page's edges.
local INK = {
	text = { 0.110, 0.060, 0.022, 1 },
	dim = { 0.240, 0.155, 0.080, 1 },
	gold = { 0.420, 0.070, 0.030, 1 },         -- headings : the crimson of old ink
	goldHi = { 0.290, 0.040, 0.018, 1 },
	goldDim = { 0.330, 0.220, 0.100, 1 },
	dark = { 0.090, 0.030, 0.030, 1 },
	good = { 0.030, 0.290, 0.020, 1 },
	warn = { 0.480, 0.200, 0.000, 1 },
	bad = { 0.550, 0.035, 0.015, 1 },
	off = { 0.290, 0.235, 0.180, 1 },
}
Kit.INK = INK
local NAMEOF = {}
for name, colour in pairs(C) do NAMEOF[colour] = name end
-- a card : lighter parchment lying on the page ; a deep one is opaque, for what lies over other things
local CARD, CARD_EDGE = { 1.000, 0.950, 0.810, 0.42 }, { 0.420, 0.270, 0.110, 0.85 }
local PICKED, HOVER = { 0.560, 0.360, 0.120, 0.30 }, { 0.470, 0.290, 0.090, 0.14 }

-- Over the game's own art : the cast that makes its grey stone and marble Crimson Dawn's.
local STONE = { 0.86, 0.50, 0.48 }
local MARBLE = { 0.70, 0.46, 0.46 }
local PLATE = { 0.110, 0.036, 0.042, 0.94 }

local function Tint(colour, rgb, factor, floor)
	for channel = 1, 3 do colour[channel] = floor + rgb[channel] * factor end
end

function Kit.Init()
	local look = ns.Store.Setting("look")
	local style = look
	if look == "class" then style = (ns.MyClass() or ""):lower() end
	local theme = ns.Config.CLASS_THEME_BY_STYLE[style]
	if not theme then return end
	local accent = theme[3]
	Kit.classTheme = style:upper()
	Tint(C.bg, accent, .075, .014)
	Tint(C.panel, accent, .135, .021)
	Tint(C.inset, accent, .055, .014)
	Tint(C.row, accent, .21, .025)
	Tint(C.selected, accent, .36, .035)
	Tint(C.crimson, accent, .45, .035)
	Tint(C.crimsonHi, accent, .63, .05)
	Tint(C.gold, accent, .74, .23)
	Tint(C.goldHi, accent, .54, .44)
	Tint(C.goldDim, accent, .48, .11)
	Tint(STONE, accent, .44, .23)
	Tint(MARBLE, accent, .35, .20)
	Tint(PLATE, accent, .10, .021)
end

local ART = {
	hover = "Interface\\QuestFrame\\UI-QuestTitleHighlight",
	knob = "Interface\\Buttons\\UI-ScrollBar-Knob",
	arrow = "common-dropdown-a-button",        -- an atlas
	parchment = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal",
	bar = "Interface\\AchievementFrame\\UI-Achievement-Category-Background",
	unknown = "Interface\\Icons\\INV_Misc_QuestionMark",
	-- not named by this build's interface files, only by the retail game's : used when the client has them
	online = "Interface\\COMMON\\Indicator-Green",
	offline = "Interface\\COMMON\\Indicator-Gray",
}
Kit.ART = ART

-- The professions' icons, by the name the profession book gives (retail's file names ; a question mark where
-- this client has none).
local PROFESSION = {
	["Alchemy"] = "Trade_Alchemy", ["Blacksmithing"] = "Trade_BlackSmithing", ["Enchanting"] = "Trade_Engraving",
	["Engineering"] = "Trade_Engineering", ["Leatherworking"] = "INV_Misc_ArmorKit_17", ["Tailoring"] = "Trade_Tailoring",
	["Cooking"] = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice", ["Fishing"] = "Trade_Fishing",
	["Mining"] = "Trade_Mining", ["Herbalism"] = "Trade_Herbalism", ["Skinning"] = "INV_Misc_Pelt_Wolf_01",
	["Lockpicking"] = "Spell_Nature_MoonKey",
}
function Kit.ProfessionIcon(name)
	local file = PROFESSION[name or ""]
	return file and ("Interface\\Icons\\" .. file) or "Interface\\Icons\\INV_Misc_Note_01"
end

------------------------------------------------------------------------------------------------------------
-- Asking the client for its own parts

Kit.missing = {}          -- template -> true once the client refused it

-- A frame from one of the game's templates, or a plain one : the frame, and whether the template was had. A plain
-- one only where this client refuses the template (the plain style a player could choose was taken out in 0.20.1).
local function Make(kind, name, parent, template)
	Kit.built = true
	if template and not Kit.missing[template] then
		local ok, frame = pcall(CreateFrame, kind, name, parent, template)
		if ok and frame then return frame, true end
		Kit.missing[template] = true
	end
	return CreateFrame(kind == "CheckButton" and "Button" or kind, name, parent), false
end
Kit.Make = Make

-- Do pages lie on parchment ? Only when the player chose Parchment ; Dark stone is the default (0.20.1). Read once :
-- a change of window style takes effect at the next /reload.
function Kit.Paper()
	if Kit.paper == nil then
		local store = ns.Store
		Kit.paper = (store and store.db and store.Setting("look") == "game") and true or false
	end
	return Kit.paper
end

-- Is this frame on parchment ? The nearest frame that says so decides.
function Kit.OnPaper(frame)
	local depth = 0
	while frame and depth < 40 do
		local ground = rawget(frame, "dwGround")
		if ground then return ground == "paper" end
		frame = frame.GetParent and frame:GetParent() or nil
		depth = depth + 1
	end
	return false
end

-- An image of the game's, by file : false when this client does not have it.
function Kit.Image(texture, file)
	local ok, has = pcall(texture.SetTexture, texture, file)
	return ok and has ~= false
end

-- The same for an image out of one of the game's sheets, by its atlas name.
function Kit.Atlas(texture, atlas)
	if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
	local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
	if not ok or not info then return false end
	return (pcall(texture.SetAtlas, texture, atlas, false))
end

-- The game's ready-check marks (0.32.0, the guild's paths) : "yes" a tick, "no" a cross, anything else the waiting
-- mark. This build's atlases first (UI-LFG-ReadyMark...), the older raid frame files where it has none.
local MARKS = {
	yes = { "UI-LFG-ReadyMark", "Interface\\RaidFrame\\ReadyCheck-Ready" },
	no = { "UI-LFG-DeclineMark", "Interface\\RaidFrame\\ReadyCheck-NotReady" },
	unknown = { "UI-LFG-PendingMark", "Interface\\RaidFrame\\ReadyCheck-Waiting" },
}
function Kit.Mark(texture, state)
	local pick = MARKS[state] or MARKS.unknown
	texture:SetTexCoord(0, 1, 0, 1)
	if Kit.Atlas(texture, pick[1]) then return true end
	return Kit.Image(texture, pick[2])
end

-- The game's icons the paths and the calls use (0.32.0, the guide's eight pictures, the user's pick : "using in-game
-- icons"). The guide's Route went with its maps (not built) ; Character is the sidebar's own already.
Kit.GAME_ICON = {
	paths = "Interface\\Icons\\INV_Misc_Map_01",
	notify = "Interface\\Icons\\INV_Letter_02",
	promote = "Interface\\Icons\\Spell_ChargePositive",
	deny = "Interface\\Icons\\Spell_ChargeNegative",
	eta = "Interface\\Icons\\INV_Misc_PocketWatch_01",
	motd = "Interface\\Icons\\INV_Scroll_03",
	news = "Interface\\Icons\\INV_Misc_Note_02",
}

------------------------------------------------------------------------------------------------------------
-- Colour, lines, texts

local function Paint(texture, colour)
	texture:SetColorTexture(colour[1], colour[2], colour[3], colour[4] or 1)
end
Kit.Paint = Paint

function Kit.Fill(frame, colour, layer)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints(frame)
	Paint(texture, colour)
	return texture
end

-- A line one pixel thick round a frame.
function Kit.Border(frame, colour, thickness)
	thickness = thickness or 1
	local edges = {}
	for index, spec in ipairs({
		{ "TOPLEFT", "TOPRIGHT", nil, thickness }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, thickness },
		{ "TOPLEFT", "BOTTOMLEFT", thickness, nil }, { "TOPRIGHT", "BOTTOMRIGHT", thickness, nil },
	}) do
		local edge = frame:CreateTexture(nil, "BORDER")
		edge:SetPoint(spec[1], frame, spec[1], 0, 0)
		edge:SetPoint(spec[2], frame, spec[2], 0, 0)
		if spec[3] then edge:SetWidth(spec[3]) else edge:SetHeight(spec[4]) end
		Paint(edge, colour)
		edges[index] = edge
	end
	frame.dwEdges = edges
	return edges
end

-- A colour made dark enough to read on parchment, keeping its hue : a light one is darkened to the brightness
-- of brown ink. Class colours stay told apart : white comes out grey, yellow olive, light blue a deep teal.
local function Darker(r, g, b)
	local light = 0.2126 * r + 0.7152 * g + 0.0722 * b
	if light <= 0.20 then return r, g, b end
	local k = 0.20 / light
	return r * k, g * k, b * k
end
Kit.Darker = Darker

-- The colours written into a text (|cAARRGGBB), made to read on parchment.
function Kit.Ink(text)
	if type(text) ~= "string" or not text:find("|c", 1, true) then return text end
	return (text:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(a, r, g, b)
		local R, G, B = Darker(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255)
		return string.format("|c%s%02x%02x%02x", a, math.floor(R * 255 + 0.5), math.floor(G * 255 + 0.5), math.floor(B * 255 + 0.5))
	end))
end

-- The size of letters, the player's to choose (Settings, Look : Text size) : every text Dawnwatch makes is
-- set through Kit.Font, which remembers its own size, so that a new choice reaches all of them at once.
Kit.textDelta = 0
local fonts = setmetatable({}, { __mode = "k" })   -- region -> { file, size, flags } as asked for

local function Letters(size)
	return math.max(8, size + Kit.textDelta)
end

-- Set a text's (or a box's) letters, at the size the player chose. Returns the region.
function Kit.Font(region, file, size, flags)
	fonts[region] = { file, size, flags or "" }
	region:SetFont(file, Letters(size), flags or "")
	return region
end

-- The player chose another text size : -1 smaller, 0 as made, 1 and 2 larger.
function Kit.SetTextSize(delta)
	delta = math.max(-1, math.min(2, math.floor(tonumber(delta) or 0)))
	if delta == Kit.textDelta then return false end
	Kit.textDelta = delta
	for region, font in pairs(fonts) do region:SetFont(font[1], Letters(font[2]), font[3]) end
	return true
end

-- A frame's width and height as plain numbers (0 when the client will not say).
function Kit.Size(frame)
	local width, height = frame:GetWidth(), frame:GetHeight()
	local secret = issecretvalue and ((width ~= nil and issecretvalue(width)) or (height ~= nil and issecretvalue(height)))
	if secret or type(width) ~= "number" then width = 0 end
	if secret or type(height) ~= "number" then height = 0 end
	return width, height
end

-- Lay a frame to its page's edges : its top-left corner `left` and `top` in from the page's, and its other
-- sides `right` and `bottom` in from the page's right and bottom edges. A side given as nil keeps the size the
-- frame was made with on that side. So a list made for the page's first size grows with the window.
function Kit.Stretch(frame, page, left, top, right, bottom)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", page, "TOPLEFT", left, -top)
	if right and bottom then
		frame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -right, bottom)
	elseif right then
		frame:SetPoint("TOPRIGHT", page, "TOPRIGHT", -right, -top)
	elseif bottom then
		frame:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", left, bottom)
	end
	return frame
end

-- A text. colour is a name from Kit.C or a colour. The game's own letters, with the shadow the game gives its
-- texts ; on parchment, dark ink with a faint light edge, as if pressed into the page.
function Kit.Text(parent, size, colour, justify, flags)
	local text = parent:CreateFontString(nil, "OVERLAY")
	local paper = Kit.OnPaper(parent)
	-- on parchment nothing smaller than 11 : the small letters were the hardest to read there
	if paper and (size or 12) < 11 then size = 11 end
	Kit.Font(text, Kit.FONT, size or 12, flags)
	-- every text a frame holds, for the title of a menu opened on it
	local texts = rawget(parent, "dwTexts")
	if not texts then
		texts = {}
		parent.dwTexts = texts
	end
	texts[#texts + 1] = text
	if paper then
		text.dwInk = true
		-- crisp ink : no shadow (a light one blurred the letters where the page is darker)
		text:SetShadowColor(0, 0, 0, 0)
		text:SetShadowOffset(0, 0)
		local set = text.SetText
		text.SetText = function(self, value) return set(self, Kit.Ink(value)) end
	else
		text:SetShadowColor(0, 0, 0, 0.85)
		text:SetShadowOffset(1, -1)
	end
	Kit.Colour(text, colour or "text")
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end

function Kit.Colour(text, colour)
	local name = type(colour) == "string" and colour or NAMEOF[colour]
	if rawget(text, "dwInk") then
		if name and INK[name] then
			colour = INK[name]
		else
			local r, g, b = Darker(colour[1], colour[2], colour[3])
			colour = { r, g, b, colour[4] }
		end
	else
		colour = type(colour) == "table" and colour or C[colour]
	end
	text:SetTextColor(colour[1], colour[2], colour[3], colour[4] or 1)
end

-- Letters for a title : the game's Morpheus.
function Kit.Title(text, size)
	return Kit.Font(text, Kit.TITLE_FONT, size or 15, "")
end

function Kit.Tip(widget, title, body)
	widget.dwTipTitle, widget.dwTipBody = title, body
	if widget.dwTipSet then return end
	widget.dwTipSet = true
	widget:HookScript("OnEnter", function(self)
		if not GameTooltip then return end
		-- an item's (or a spell's) own tooltip, with Dawnwatch's lines under it (Kit.LinkTip)
		if self.dwTipLink then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetHyperlink, GameTooltip, self.dwTipLink)
			for _, line in ipairs(self.dwTipLines or {}) do GameTooltip:AddLine(line, C.goldHi[1], C.goldHi[2], C.goldHi[3], true) end
			GameTooltip:Show()
			return
		end
		if not self.dwTipTitle then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.dwTipTitle, C.goldHi[1], C.goldHi[2], C.goldHi[3])
		-- the body : a text, or (0.18.3) a function giving a text or lines, worked out when pointed at ; a line is a
		-- text, or { text, colour name }
		local body = self.dwTipBody
		if type(body) == "function" then body = body(self) end
		if type(body) == "table" then
			for _, line in ipairs(body) do
				local text, colour = line, C.text
				if type(line) == "table" then text, colour = line[1], C[line[2]] or C.text end
				GameTooltip:AddLine(text ~= "" and text or " ", colour[1], colour[2], colour[3], true)
			end
		elseif type(body) == "string" then
			GameTooltip:AddLine(body, C.text[1], C.text[2], C.text[3], true)
		end
		GameTooltip:Show()
	end)
	widget:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- A small heading in gold capitals ; on parchment, in the game's title letters and crimson ink.
function Kit.Heading(parent, text)
	local heading = Kit.Text(parent, 11, "gold")
	if rawget(heading, "dwInk") then Kit.Title(heading, 13) end
	heading:SetText(string.upper(text))
	return heading
end

------------------------------------------------------------------------------------------------------------
-- Grounds : a plate (a panel lying on the window), a well (sunk into it : lists, boxes), a window

-- A plate : the game's tooltip frame, dark crimson with a line of gold round it. `border = false` : no line.
-- `name` makes it a frame of its own with that name (a banner, a notice).
function Kit.Panel(parent, colour, border, name)
	if not name and Kit.OnPaper(parent) then return Kit.Card(parent, colour == C.bg) end
	local frame, native = Make("Frame", name, parent, "TooltipBackdropTemplate")
	frame.dwNative, frame.dwLook, frame.dwGround = native, "plate", "dark"
	colour = colour or C.panel
	if native then
		local edge = border == false and { 0, 0, 0, 0 } or (border or C.goldDim)
		local fill = colour == C.panel and PLATE or colour
		if frame.SetBackdropColor then
			frame:SetBackdropColor(fill[1], fill[2], fill[3], fill[4] or 1)
			frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
		elseif frame.NineSlice and frame.NineSlice.SetCenterColor then
			frame.NineSlice:SetCenterColor(fill[1], fill[2], fill[3], fill[4] or 1)
			frame.NineSlice:SetBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
		end
	else
		frame.dwFill = Kit.Fill(frame, colour)
		if border ~= false then Kit.Border(frame, border or C.goldDim) end
	end
	return frame
end

-- A card : lighter parchment on parchment, with a line of brown round it. `deep` : the parchment itself, opaque,
-- for what lies over other things (a form over a list).
function Kit.Card(parent, deep)
	local frame = CreateFrame("Frame", nil, parent)
	frame.dwNative, frame.dwLook, frame.dwGround = false, "card", "paper"
	if deep then
		frame.dwFill = frame:CreateTexture(nil, "BACKGROUND")
		frame.dwFill:SetAllPoints(frame)
		if Kit.Image(frame.dwFill, ART.parchment) then
			frame.dwFill:SetTexCoord(0.08, 0.92, 0.12, 0.88)
		else
			Paint(frame.dwFill, { 0.80, 0.66, 0.44, 1 })
		end
	else
		frame.dwFill = Kit.Fill(frame, CARD)
	end
	Kit.Border(frame, CARD_EDGE)
	return frame
end

-- The parchment a page lies on, over a frame : the game's achievement parchment with a dark edge.
function Kit.PaperGround(frame)
	frame.dwGround, frame.dwLook = "paper", "paper"
	local art = frame:CreateTexture(nil, "BACKGROUND")
	art:SetAllPoints(frame)
	if Kit.Image(art, ART.parchment) then
		-- without most of its dark rim : stretched over a whole page the rim was a band of brown under the text
		art:SetTexCoord(0.06, 0.94, 0.10, 0.90)
	else
		Paint(art, { 0.74, 0.58, 0.36, 1 })
	end
	frame.dwArt = art
	-- and a light wash over it, for the ink
	frame.dwWash = frame:CreateTexture(nil, "BORDER")
	frame.dwWash:SetAllPoints(frame)
	Paint(frame.dwWash, { 1, 0.96, 0.84, 0.16 })
	Kit.Border(frame, { 0.10, 0.045, 0.030, 1 }, 2)
	return frame
end

-- A well : the game's inset frame over its marble ; on parchment, a card.
function Kit.Well(parent)
	if Kit.OnPaper(parent) then return Kit.Card(parent) end
	local frame, native = Make("Frame", nil, parent, "InsetFrameTemplate")
	frame.dwNative, frame.dwLook, frame.dwGround = native, "well", "dark"
	if native then
		if frame.Bg then frame.Bg:SetVertexColor(MARBLE[1], MARBLE[2], MARBLE[3], 1) end
	else
		frame.dwFill = Kit.Fill(frame, C.inset)
		Kit.Border(frame, C.goldDim)
	end
	return frame
end

-- A window : the game's own frame, title bar and close button ; with `crest`, the round portrait holds
-- Crimson Dawn's crest. Its fields : dwNative, dwTitle (the title's text), dwClose (the close button), dwTop
-- (how far below the top edge the title bar ends), dwInset (how far inside the side and bottom edges the
-- frame's own art ends). It is moved by dragging it ; `onMoved` hears of that.
function Kit.Window(name, width, height, title, crest, onMoved)
	local window, native = Make("Frame", name, UIParent, crest and "PortraitFrameTemplate" or "DefaultPanelTemplate")
	window:SetSize(width, height)
	window.dwNative, window.dwLook, window.dwGround = native, "window", "dark"
	local close
	if native then
		window.dwTitle = window.TitleContainer and window.TitleContainer.TitleText or nil
		if window.Bg then window.Bg:SetVertexColor(STONE[1], STONE[2], STONE[3], 1) end
		local portrait = crest and window.PortraitContainer and window.PortraitContainer.portrait
		if portrait then portrait:SetTexture(Kit.MEDIA .. "portrait") end
		-- an image added while the game runs is not found until it is started again : the crest of old stands in
		if portrait and not portrait:GetTexture() then portrait:SetTexture(Kit.MEDIA .. "crest") end
		close = crest and window.CloseButton or nil -- only the frame with a portrait brings its own
		if not close then
			close = Make("Button", nil, window, "UIPanelCloseButton")
			close:SetSize(24, 24)
			close:SetPoint("TOPRIGHT", window, "TOPRIGHT", 1, 0)
		end
		close.dwSays = "X"
		window.dwTop, window.dwInset = 22, 6
	end
	if not window.dwTitle then
		-- no title bar of the game's : a line of our own (and all of it, when the look is plain)
		if not native then
			Kit.Fill(window, C.bg)
			Kit.Border(window, C.gold)
		end
		window.dwTitle = Kit.Text(window, 14, "goldHi")
		window.dwTitle:SetPoint("TOPLEFT", window, "TOPLEFT", 12, native and -5 or -9)
		window.dwTop, window.dwInset = window.dwTop or 30, window.dwInset or 1
	end
	if not close then
		close = Kit.Button(window, "X", 22, 22, "plain")
		close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -5, -5)
	end
	window.dwTitle:SetText(title or "")
	close:SetScript("OnClick", function() window:Hide() end)
	window.dwClose = close
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if onMoved then ns.Safely(onMoved) end
	end)
	return window
end

-- The grip in a window's bottom-right corner, the game's own (the one its chat windows have) : drag it to size
-- the window within the bounds it was given (SetResizeBounds) ; Ctrl and the mouse wheel over it zoom.
-- onSized() hears when a drag ends, onZoom(step) of the wheel (+1 bigger, -1 smaller) ; may(), when given, is asked
-- before each drag and refuses it with false (0.35.0 : the watch window, locked or held still in a fight).
function Kit.Grip(window, onSized, onZoom, may)
	local grip = CreateFrame("Button", nil, window)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
	grip:SetFrameLevel(window:GetFrameLevel() + 30)
	grip.dwLook, grip.dwSays = "grip", "grip"
	local face = grip:CreateTexture(nil, "ARTWORK")
	face:SetAllPoints(grip)
	if Kit.Image(face, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") then
		local glow = grip:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints(grip)
		Kit.Image(glow, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	else
		Paint(face, C.goldDim)
	end
	window:SetResizable(true)
	local function Done()
		if not window.dwSizing then return end
		window.dwSizing = nil
		window:StopMovingOrSizing()
		if onSized then ns.Safely(onSized) end
	end
	grip:SetScript("OnMouseDown", function(_, mouse)
		if mouse ~= "LeftButton" then return end
		if may and not may() then return end
		window.dwSizing = true
		window:StartSizing("BOTTOMRIGHT")
	end)
	grip:SetScript("OnMouseUp", Done)
	grip:SetScript("OnHide", Done)
	grip:EnableMouseWheel(true)
	grip:SetScript("OnMouseWheel", function(_, step)
		if onZoom and type(IsControlKeyDown) == "function" and IsControlKeyDown() then ns.Safely(onZoom, step) end
	end)
	Kit.Tip(grip, "Size", "Drag to make the window bigger or smaller. Hold Ctrl and turn the mouse wheel here to zoom.")
	window.dwGrip = grip
	return grip
end

------------------------------------------------------------------------------------------------------------
-- Buttons

local STYLES = {
	gold = { fill = C.gold, hover = C.goldHi, text = C.dark, edge = C.goldHi, word = C.goldHi, over = { 1, 1, 1, 1 } },
	crimson = { fill = C.crimson, hover = C.crimsonHi, text = C.text, edge = C.gold, word = { 1, 1, 1, 1 }, over = { 1, 1, 1, 1 } },
	plain = { fill = C.panel, hover = C.row, text = C.gold, edge = C.goldDim, word = C.goldHi, over = { 1, 1, 1, 1 } },
	danger = { fill = { 0.36, 0.05, 0.05, 1 }, hover = { 0.62, 0.10, 0.10, 1 }, text = C.text, edge = C.bad, word = C.bad, over = { 1, 0.6, 0.55, 1 } },
}

local function Dress(button)
	local style = STYLES[button.dwStyle]
	local on = button:IsEnabled()
	local colour
	if button.dwNative then
		-- the game's red button : only the word changes ; the one that is "on" keeps the game's highlight
		colour = on and (button.dwOver and style.over or style.word) or C.off
		if button.dwStyle == "crimson" and on then button:LockHighlight() else button:UnlockHighlight() end
	else
		Paint(button.dwFill, on and (button.dwOver and style.hover or style.fill) or C.inset)
		colour = on and style.text or C.off
		for _, edge in ipairs(button.dwEdges) do Paint(edge, on and style.edge or C.goldDim) end
	end
	button.dwLabel:SetTextColor(colour[1], colour[2], colour[3], 1)
end

local function Methods(button)
	function button:SetLabel(text) self.dwLabel:SetText(text) end
	function button:GetLabel() return self.dwLabel:GetText() end
	function button:SetOn(on)
		self:SetEnabled(on and true or false)
		self.dwDress(self)
	end
	function button:SetStyle(name)
		self.dwStyle = name
		self.dwDress(self)
	end
	button:SetScript("OnEnter", function(self) self.dwOver = true self.dwDress(self) end)
	button:SetScript("OnLeave", function(self) self.dwOver = false self.dwDress(self) end)
end

-- A button : the game's red one. Its own methods : SetLabel(text), GetLabel(), SetOn(bool), SetStyle(name).
-- Styles : plain ; gold (the one thing a window is for) ; crimson (the one that is on, of several) ; danger.
function Kit.Button(parent, label, width, height, style)
	local button, native = Make("Button", nil, parent, not Kit.classTheme and "UIPanelButtonTemplate" or nil)
	button:SetSize(width or 120, height or 24)
	button.dwNative, button.dwLook, button.dwGround = native, "button", "dark"
	button.dwStyle = STYLES[style or "plain"] and (style or "plain") or "plain"
	if not native then
		button.dwFill = Kit.Fill(button, C.panel)
		Kit.Border(button, C.goldDim)
	end
	button.dwLabel = Kit.Text(button, (height or 24) >= 30 and 14 or 12, "gold", "CENTER")
	button.dwLabel:SetPoint("CENTER", button, "CENTER", 0, native and 1 or 0)
	button.dwLabel:SetText(label or "")
	button.dwDress = Dress
	Methods(button)
	Dress(button)
	-- the buttons a frame holds : a menu opened on a line of a list offers them
	local own = rawget(parent, "dwButtons")
	if not own then
		own = {}
		parent.dwButtons = own
	end
	own[#own + 1] = button
	return button
end

-- A line to click in a list of places to go (the hub's sidebar, a menu) : no box round it, the game's own
-- glow under the mouse, and a bar of crimson with a gold edge when it is the one chosen.
local function DressRow(row)
	local on = row:IsEnabled()
	local chosen = row.dwStyle == "crimson"
	row.dwFill:SetShown(chosen)
	row.dwMark:SetShown(chosen)
	row.dwGlow:SetShown((row.dwOver and on and not chosen) and true or false)
	local colour = (rawget(row, "dwHeading") and C.goldHi) or not on and C.off or (chosen and C.goldHi) or (row.dwOver and { 1, 1, 1, 1 }) or C.gold
	row.dwLabel:SetTextColor(colour[1], colour[2], colour[3], 1)
end

-- `icon` : a file of the game's, shown before the words.
function Kit.Nav(parent, label, width, height, icon)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width or 120, height or 24)
	row.dwStyle, row.dwLook, row.dwGround = "plain", "nav", "dark"
	row.dwFill = Kit.Fill(row, { C.crimson[1], C.crimson[2], C.crimson[3], 0.85 })
	row.dwMark = row:CreateTexture(nil, "BORDER")
	row.dwMark:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.dwMark:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.dwMark:SetWidth(3)
	Paint(row.dwMark, C.goldHi)
	row.dwGlow = row:CreateTexture(nil, "ARTWORK")
	row.dwGlow:SetAllPoints(row)
	if not Kit.classTheme and Kit.Image(row.dwGlow, ART.hover) then
		row.dwGlow:SetBlendMode("ADD")
		row.dwGlow:SetVertexColor(1, 0.72, 0.60, 0.9)
	else
		Paint(row.dwGlow, C.row)
	end
	row.dwLabel = Kit.Text(row, 13, "gold", "LEFT")
	row.dwLabel:SetPoint("LEFT", row, "LEFT", 12, 0)
	if icon then
		local size = math.max(12, (height or 24) - 8)
		row.dwIcon = Kit.Icon(row, size)
		row.dwIcon:SetPoint("LEFT", row, "LEFT", 8, 0)
		row.dwIcon:SetIcon(icon)
		row.dwLabel:SetPoint("LEFT", row, "LEFT", 8 + size + 8, 0)
	end
	row.dwLabel:SetText(label or "")
	row.dwDress = DressRow
	Methods(row)
	DressRow(row)
	return row
end

-- A line to click that reads as the page's own text (0.18.0) : ink on parchment, light letters on stone ; a wash
-- under the mouse, a darker one when picked. `heading` : in the title letters, crimson ink. Its own methods are a
-- button's : SetLabel, GetLabel, SetOn, SetStyle ("crimson" : picked, "plain").
function Kit.Slot(parent, label, width, height, heading)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width or 120, height or 18)
	row.dwStyle, row.dwLook = "plain", "slot"
	local paper = Kit.OnPaper(parent)
	row.dwFill = Kit.Fill(row, { 0, 0, 0, 0 })
	row.dwGlow = row:CreateTexture(nil, "BORDER")
	row.dwGlow:SetAllPoints(row)
	Paint(row.dwGlow, paper and HOVER or C.row)
	row.dwGlow:Hide()
	row.dwLabel = Kit.Text(row, 12, heading and "gold" or "text", "LEFT")
	if heading then Kit.Title(row.dwLabel, 13) end
	row.dwLabel:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.dwLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.dwLabel:SetText(label or "")
	row.dwDress = function(self)
		local picked = self.dwStyle == "crimson"
		Paint(self.dwFill, picked and (paper and PICKED or C.selected) or { 0, 0, 0, 0 })
		self.dwGlow:SetShown((self.dwOver and self:IsEnabled() and not picked) and true or false)
		Kit.Colour(self.dwLabel, not self:IsEnabled() and "off" or (heading and "gold" or "text"))
	end
	Methods(row)
	row.dwDress(row)
	return row
end

-- A box to tick, with its words : as wide as both, so that what stands beside it can be placed by it. The box
-- is the game's own tick box ; a click on the box or on the words turns it. Its own methods : Set(bool), Get().
function Kit.Check(parent, label, onChange)
	local check = CreateFrame("Button", nil, parent)
	check:SetSize(22 + 7 * #label, 20)
	local box, native = Make("CheckButton", nil, check, "UICheckButtonTemplate")
	check.dwNative, check.dwLook, check.dwBox = native, "check", box
	if native then
		box:SetSize(24, 24)
		box:SetPoint("LEFT", check, "LEFT", -3, 0)
	else
		box:SetSize(16, 16)
		box:SetPoint("LEFT", check, "LEFT", 0, 0)
		box:EnableMouse(false) -- the whole line is the button
		Kit.Fill(box, C.inset)
		Kit.Border(box, C.goldDim)
		check.dwMark = box:CreateTexture(nil, "ARTWORK")
		check.dwMark:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
		check.dwMark:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
		Paint(check.dwMark, C.goldHi)
		check.dwMark:Hide()
	end
	check.dwLabel = Kit.Text(check, 12, "text")
	check.dwLabel:SetPoint("LEFT", check, "LEFT", 22, 0)
	check.dwLabel:SetText(label)
	check.dwValue = false
	function check:Set(value)
		self.dwValue = value and true or false
		if self.dwNative then self.dwBox:SetChecked(self.dwValue) else self.dwMark:SetShown(self.dwValue) end
	end
	function check:Get() return self.dwValue end
	local function Turned(value)
		check:Set(value)
		ns.Compat.Sound("click")
		if onChange then ns.Safely(onChange, check.dwValue) end
	end
	check:SetScript("OnClick", function(self) Turned(not self.dwValue) end)
	if native then
		-- the game's tick box has turned its own tick by the time it says it was clicked
		box:SetScript("OnClick", function(self) Turned(self:GetChecked()) end)
		-- and what the line says when pointed at, it says when the box is
		box:SetScript("OnEnter", function() local shown = check:GetScript("OnEnter") if shown then shown(check) end end)
		box:SetScript("OnLeave", function() local gone = check:GetScript("OnLeave") if gone then gone(check) end end)
	end
	return check
end

------------------------------------------------------------------------------------------------------------
-- Boxes to type in. `tag` names the box (the tests find it by that). A box whose tag says "search" is the
-- game's search box, with its looking glass.

function Kit.Edit(parent, width, height, tag, hint, letters)
	local search = type(tag) == "string" and tag:find("search", 1, true) ~= nil
	local box, native = Make("EditBox", nil, parent, search and "SearchBoxTemplate" or "InputBoxTemplate")
	box:SetSize(width, height or 22)
	box.dwNative, box.dwLook, box.dwGround = native, "edit", "dark"
	Kit.Font(box, Kit.FONT, 12, "")
	box:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
	box:SetAutoFocus(false)
	box:ClearFocus() -- a new box may take the keyboard before it is told not to ; never in the middle of a fight
	local inset = native and (search and 18 or 3) or 6
	box:SetTextInsets(inset, native and search and 18 or inset, 0, 0)
	box:SetMaxLetters(letters or 60)
	box.dwTag = tag
	if native then
		if search and box.Instructions then box.Instructions:SetText("") end -- the hint is Dawnwatch's own, below
	else
		Kit.Fill(box, C.inset)
		Kit.Border(box, C.goldDim)
	end
	box.dwHint = Kit.Text(box, 12, "off")
	box.dwHint:SetPoint("LEFT", box, "LEFT", inset, 0)
	box.dwHint:SetText(hint or "")
	local function Hint(self) self.dwHint:SetShown(self:GetText() == "" and not self:HasFocus()) end
	-- the game's search box keeps its own doings (its cross to empty it) : Dawnwatch's come after them
	local Set = (native and search) and box.HookScript or box.SetScript
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		if self.dwOnEnter then ns.Safely(self.dwOnEnter, self:GetText()) end
	end)
	Set(box, "OnEditFocusGained", function(self)
		Hint(self)
	end)
	Set(box, "OnEditFocusLost", Hint)
	Set(box, "OnTextChanged", function(self, typed)
		Hint(self)
		if self.dwOnChange then ns.Safely(self.dwOnChange, self:GetText(), typed) end
	end)
	return box
end

-- Names to pick under a box (0.40.0, the Add a Member window's name). While the box has the keyboard, up to `rows`
-- of what source(text) gives ({ name =, detail = }, best first) show in a panel under it, over whatever lies there.
-- Up and Down, or Tab and Shift+Tab, mark one ; Enter or a click takes it : the box gets the name, then
-- pick(name, entry) is called. Escape, Enter with none marked, or the box hidden, hides the panel ; Enter with none
-- marked is still the box's own. Like the game's own suggestions (Blizzard_AutoComplete\AutoComplete.lua:346-365).
-- The box gains box.dwSuggest = { Refresh(), Hide(), Shown() }.
function Kit.Suggest(box, source, pick, rows)
	rows = rows or 6
	local ROW = 20
	local width = math.max(160, (Kit.Size(box)))
	local panel = Kit.Panel(UIParent, C.bg, C.gold)
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	panel:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
	panel:EnableMouse(true)
	panel:Hide()
	panel.rows = {}
	local shown, marked, picking = {}, 0, false
	local function Mark(index)
		marked = index
		for at, row in ipairs(panel.rows) do row:SetStyle(at == marked and "crimson" or "plain") end
	end
	local function Take(index)
		local entry = shown[index]
		panel:Hide()
		if not entry then return end
		picking = true
		box:SetText(entry.name)
		picking = false
		box:SetCursorPosition(#entry.name)
		if pick then ns.Safely(pick, entry.name, entry) end
	end
	local function Fill()
		shown = {}
		if not box:IsVisible() or not box:HasFocus() then return panel:Hide() end
		local ok, list = pcall(source, box:GetText() or "")
		if ok and type(list) == "table" then
			for _, entry in ipairs(list) do
				if #shown >= rows then break end
				if type(entry) == "table" and type(entry.name) == "string" and entry.name ~= "" then shown[#shown + 1] = entry end
			end
		end
		if #shown == 0 then return panel:Hide() end
		for index, entry in ipairs(shown) do
			local row = panel.rows[index]
			if not row then
				row = Kit.Nav(panel, "", width - 8, ROW)
				row.dwDetail = Kit.Text(row, 11, "dim", "RIGHT")
				row.dwDetail:SetPoint("RIGHT", row, "RIGHT", -8, 0)
				row.dwDetail:SetWidth(math.floor(width * 0.48))
				row:SetScript("OnClick", function(self) Take(self.dwIndex) end)
				panel.rows[index] = row
			end
			row.dwIndex = index
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -4 - (index - 1) * ROW)
			row.dwLabel:SetText(entry.name)
			row.dwDetail:SetText(entry.detail or "")
			row.dwSays = "suggest: " .. entry.name
			row:Show()
		end
		for index = #shown + 1, #panel.rows do panel.rows[index]:Hide() end
		panel:SetSize(width, #shown * ROW + 8)
		Mark(0)
		panel:Show()
		panel:Raise()
	end
	local function Step(back)
		if not panel:IsShown() or #shown == 0 then return end
		local index = marked + (back and -1 or 1)
		if index < 1 then index = #shown elseif index > #shown then index = 1 end
		Mark(index)
	end
	box:HookScript("OnTextChanged", function() if not picking then Fill() end end)
	box:HookScript("OnEditFocusGained", Fill)
	box:HookScript("OnEditFocusLost", function() if not panel:IsMouseOver() then panel:Hide() end end)
	box:HookScript("OnHide", function() panel:Hide() end)
	box:SetScript("OnArrowPressed", function(_, key)
		if key == "UP" then Step(true) elseif key == "DOWN" then Step(false) end
	end)
	box:SetScript("OnTabPressed", function() Step(type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true) end)
	local enter, escape = box:GetScript("OnEnterPressed"), box:GetScript("OnEscapePressed")
	box:SetScript("OnEnterPressed", function(self, ...)
		if panel:IsShown() and marked > 0 then return Take(marked) end
		panel:Hide()
		if enter then enter(self, ...) end
	end)
	box:SetScript("OnEscapePressed", function(self, ...)
		panel:Hide()
		if escape then escape(self, ...) end
	end)
	box.dwSuggest = { Refresh = Fill, Hide = function() panel:Hide() end, Shown = function() return panel:IsShown() and #shown or 0 end }
	return panel
end

-- A line to copy out (0.40.0) : a slash command the game takes only when the player types or pastes it. The game
-- lets no addon copy for the player, so the box holds the line and Select() marks it all, ready for Ctrl+C. What is
-- typed into it is put back. Its own methods : SetLine(text), Select().
function Kit.CopyLine(parent, width, height, tag)
	local box = Kit.Edit(parent, width, height, tag, "", 255)
	local line = ""
	local putting = false
	function box:SetLine(text)
		line = tostring(text or "")
		putting = true
		self:SetText(line)
		putting = false
	end
	function box:Select()
		self:SetFocus()
		self:HighlightText()
	end
	box:HookScript("OnTextChanged", function(self)
		if putting or self:GetText() == line then return end
		putting = true
		self:SetText(line) -- what is typed in is not kept : the line is what the game will be given
		putting = false
		self:HighlightText()
	end)
	box:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
	return box
end

-- A box for pasting many lines into (an export copied out of a web page), or for showing text to copy out.
-- It shows what fits and keeps the rest. Its own methods : GetText(), SetText(text), Select() (take the keyboard
-- and mark everything, ready for Ctrl+C).
function Kit.Paste(parent, width, height, tag, hint)
	local frame = Kit.Well(parent)
	frame:SetSize(width, height)
	frame:SetClipsChildren(true)
	local box = CreateFrame("EditBox", nil, frame)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:ClearFocus()
	Kit.Font(box, Kit.FONT, 11, "")
	box:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
	box:SetMaxLetters(0) -- as much as is pasted
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -6)
	box:SetWidth(width - 14)
	box.dwTag = tag
	local note = Kit.Text(frame, 11, "off")
	note:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -6)
	note:SetWidth(width - 14)
	note:SetWordWrap(true)
	note:SetText(hint or "")
	local function Hint() note:SetShown(box:GetText() == "" and not box:HasFocus()) end
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEditFocusGained", Hint)
	box:SetScript("OnEditFocusLost", Hint)
	box:SetScript("OnTextChanged", Hint)
	frame:EnableMouse(true)
	frame:SetScript("OnMouseDown", function() box:SetFocus() end)
	frame:SetScript("OnHide", function() box:ClearFocus() end)
	-- laid to a page's edges, it follows the page when the window grows
	frame:SetScript("OnSizeChanged", function(self)
		local wide = Kit.Size(self)
		if wide > 20 then
			box:SetWidth(wide - 14)
			note:SetWidth(wide - 14)
		end
	end)
	function frame:GetText() return box:GetText() end
	function frame:SetText(text)
		box:SetText(text or "")
		Hint()
	end
	function frame:Select()
		box:SetFocus()
		box:HighlightText()
	end
	frame.dwBox = box
	return frame
end

-- A box for one long line, shown wrapped over as many lines as it takes (0.19.1, the user: "one textbox line for a
-- guild message isnt a lot of room"). What it holds is still one line : Enter does not start a new one, it is the
-- box's Enter (dwOnEnter), and the breaks in a pasted text become spaces. Its own methods, as a box's : GetText(),
-- SetText(text), HasFocus(), SetFocus(), ClearFocus(), Insert(text) (at the cursor), SetHint(text) (shown while it
-- is empty) ; its fields dwOnChange(text, typed) and dwOnEnter(text), as Kit.Edit's.
function Kit.Lines(parent, width, height, tag, hint, letters)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(width, height)
	frame.dwNative, frame.dwLook, frame.dwGround = false, "edit", "dark"
	Kit.Fill(frame, C.inset)
	Kit.Border(frame, C.goldDim)
	frame:SetClipsChildren(true)
	local box = CreateFrame("EditBox", nil, frame)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:ClearFocus()
	Kit.Font(box, Kit.FONT, 12, "")
	box:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
	box:SetMaxLetters(letters or 255)
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -6)
	box:SetWidth(width - 14)
	box.dwTag = tag
	local note = Kit.Text(frame, 12, "off")
	note:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -6)
	note:SetWidth(width - 14)
	note:SetWordWrap(true)
	note:SetText(hint or "")
	local function Hint() note:SetShown(box:GetText() == "" and not box:HasFocus()) end
	-- Enter : the game may say so (OnEnterPressed), put a line break in, or both ; whichever comes, once a key press
	local entered
	local function Enter()
		local now = GetTime()
		if entered == now then return end
		entered = now
		box:ClearFocus()
		if frame.dwOnEnter then ns.Safely(frame.dwOnEnter, box:GetText()) end
	end
	local before = ""
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", Enter)
	box:SetScript("OnEditFocusGained", Hint)
	box:SetScript("OnEditFocusLost", Hint)
	box:SetScript("OnTextChanged", function(self, typed)
		local text = self:GetText()
		if text:find("[\r\n]") then
			local plain = text:gsub("[\r\n]", "")
			local at = self:GetCursorPosition() or #plain
			if typed and plain == before then
				-- a line break and nothing else : Enter was pressed
				self:SetText(plain)
				self:SetCursorPosition(math.min(at, #plain))
				Hint()
				return Enter()
			end
			text = text:gsub("%s*[\r\n]+%s*", " ")
			self:SetText(text)
			self:SetCursorPosition(math.min(at, #text))
			return
		end
		before = text
		Hint()
		if frame.dwOnChange then ns.Safely(frame.dwOnChange, text, typed) end
	end)
	frame:EnableMouse(true)
	frame:SetScript("OnMouseDown", function() box:SetFocus() end)
	frame:SetScript("OnHide", function() box:ClearFocus() end)
	function frame:GetText() return box:GetText() end
	function frame:SetText(text)
		box:SetText(text or "")
		Hint()
	end
	function frame:HasFocus() return box:HasFocus() end
	function frame:SetFocus() box:SetFocus() end
	function frame:ClearFocus() box:ClearFocus() end
	function frame:Insert(text)
		box:SetFocus()
		box:Insert(text)
	end
	function frame:SetHint(text)
		note:SetText(text or "")
		Hint()
	end
	frame.dwBox = box
	Hint()
	return frame
end

------------------------------------------------------------------------------------------------------------
-- A list that scrolls. Only the rows that fit are made ; the mouse wheel moves through the items.
--   build(row)                      make the row's texts and buttons, once
--   fill(row, item, selected)       show an item in a row
-- Its own methods : SetItems(items), Select(key), Selected(), and the field onSelect(item).
-- An item may carry `key` ; the selected item is remembered by it.

-- Since 0.18.0 a list follows its own size : laid to a page's edges (Kit.Stretch) it shows more rows, and wider
-- ones, when the window grows. Rows are made as they are first needed and kept.
function Kit.List(parent, width, height, rowHeight, build, fill)
	local list = Kit.Well(parent)
	list:SetSize(width, height)
	list.items, list.offset, list.rows = {}, 0, {}
	list.dwRowHeight = rowHeight
	local pad = list.dwNative and 4 or 2
	local paper = Kit.OnPaper(list)
	local visible = 0
	local track = list:CreateTexture(nil, "ARTWORK")
	local knob = Kit.Image(track, ART.knob)
	if knob then
		track:SetSize(14, 20)
		track:SetTexCoord(0.20, 0.80, 0.125, 0.875)
	else
		track:SetWidth(3)
		Paint(track, C.gold)
	end
	list.dwEmpty = Kit.Text(list, 12, "dim", "CENTER")
	list.dwEmpty:SetPoint("CENTER", list, "CENTER", 0, 0)
	list.dwEmpty:SetWidth(width - 30)
	list.dwEmpty:SetWordWrap(true)

	-- the list's size now : what it was made with until the client says otherwise
	local function Measure()
		local wide, tall = Kit.Size(list)
		if wide <= 0 then wide = width end
		if tall <= 0 then tall = height end
		return wide, tall
	end

	local function Draw()
		local count = #list.items
		local _, tall = Measure()
		list.offset = math.max(0, math.min(list.offset, count - visible))
		for index = visible + 1, #list.rows do list.rows[index]:Hide() end
		for index = 1, visible do
			local row = list.rows[index]
			local item = list.items[list.offset + index]
			row.item = item
			if item then
				local selected = item.key ~= nil and item.key == list.selected
				Paint(row.dwFill, selected and (paper and PICKED or C.selected) or { 0, 0, 0, 0 })
				-- an item marked `still` is something to read, not to click : no glow under the mouse
				row.dwGlow:SetShown((row.dwOver and not selected and not item.still) and true or false)
				ns.Safely(fill, row, item, selected)
				row:Show()
			else
				row:Hide()
			end
		end
		if count > visible then
			local span = tall - 2 * pad
			local size = knob and 20 or math.max(14, span * visible / count)
			if not knob then track:SetHeight(size) end
			track:ClearAllPoints()
			track:SetPoint("TOPRIGHT", list, "TOPRIGHT", knob and -1 or -2, -pad - (span - size) * list.offset / (count - visible))
			track:Show()
		else
			track:Hide()
		end
		list.dwEmpty:SetShown(count == 0)
	end

	local function MakeRow(index)
		local row = CreateFrame("Button", nil, list)
		row:SetSize(Measure() - 10 - (knob and 6 or 0), rowHeight)
		row:SetPoint("TOPLEFT", list, "TOPLEFT", pad, -pad - (index - 1) * rowHeight)
		row.dwFill = Kit.Fill(row, { 0, 0, 0, 0 })
		row.dwGlow = row:CreateTexture(nil, "BORDER")
		row.dwGlow:SetAllPoints(row)
		if paper then
			Paint(row.dwGlow, HOVER)
		elseif not Kit.classTheme and Kit.Image(row.dwGlow, ART.hover) then
			row.dwGlow:SetBlendMode("ADD")
			row.dwGlow:SetVertexColor(1, 0.72, 0.60, 0.8)
		else
			Paint(row.dwGlow, C.row)
		end
		row.dwGlow:Hide()
		row:SetScript("OnEnter", function(self)
			self.dwOver = true
			Draw()
		end)
		row:SetScript("OnLeave", function(self)
			self.dwOver = false
			Draw()
		end)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, mouse)
			if not self.item then return end
			if mouse == "RightButton" then return Kit.RowMenu(list, self) end
			list.selected = self.item.key
			Draw()
			if list.onSelect then ns.Safely(list.onSelect, self.item) end
		end)
		ns.Safely(build, row)
		list.rows[index] = row
		return row
	end

	-- as many rows as the list is tall, each as wide as it is
	local function Fit()
		local wide, tall = Measure()
		visible = math.max(1, math.floor((tall - 2 * pad) / rowHeight))
		for index = #list.rows + 1, visible do MakeRow(index) end
		for _, row in ipairs(list.rows) do row:SetWidth(math.max(20, wide - 10 - (knob and 6 or 0))) end
		list.dwEmpty:SetWidth(math.max(40, wide - 30))
	end
	Fit()
	list:SetScript("OnSizeChanged", function()
		Fit()
		Draw()
		if list.onResize then ns.Safely(list.onResize, list) end
	end)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		list.offset = list.offset - delta * 2
		Draw()
	end)

	function list:SetItems(items, emptyText)
		self.items = items or {}
		self.dwEmpty:SetText(emptyText or "")
		Draw()
	end
	function list:Select(key)
		self.selected = key
		Draw()
	end
	function list:Selected()
		for _, item in ipairs(self.items) do
			if item.key ~= nil and item.key == self.selected then return item end
		end
		return nil
	end
	Draw()
	return list
end

------------------------------------------------------------------------------------------------------------
-- A record (0.36.0's Promotions, shared since 0.40.0) : lines of text that scroll, read only, each with a check mark
-- or not. Items { text, colour, mark ("yes" / "no" / "unknown"), pad, still = true } ; Kit.Wrap cuts a long line.

-- A long line in pieces that fit (about six pixels a letter at the record's size).
function Kit.Wrap(text, letters)
	local lines, line = {}, ""
	for piece in tostring(text or ""):gmatch("%S+") do
		if line ~= "" and #line + 1 + #piece > letters then
			lines[#lines + 1] = line
			line = piece
		else
			line = line == "" and piece or (line .. " " .. piece)
		end
	end
	if line ~= "" then lines[#lines + 1] = line end
	return lines
end

local function RecordRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(13, 13)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.text = Kit.Text(row, 11, "text")
	row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.text:SetPoint("RIGHT", row, "RIGHT", -16, 0)
	row.text:SetWordWrap(false)
end

local function RecordFill(row, item)
	row.text:ClearAllPoints()
	row.icon:SetShown(item.mark ~= nil)
	if item.mark then Kit.Mark(row.icon, item.mark) end
	row.text:SetPoint("LEFT", row, "LEFT", item.mark and 22 or (item.pad or 4), 0)
	row.text:SetPoint("RIGHT", row, "RIGHT", -16, 0)
	row.text:SetText(item.text)
	Kit.Colour(row.text, item.colour or "text")
end

function Kit.Record(parent, width, height)
	return Kit.List(parent, width, height, 16, RecordRow, RecordFill)
end

-- A record's lines are written with these : head(text, colour) ; line(text, colour, mark), cut to the record's width.
function Kit.RecordWriter(record)
	local items = {}
	local wide = record and Kit.Size(record) or 0
	local letters = math.max(40, math.floor(((wide > 0 and wide or 470) - 30) / 6))
	local function Head(text, colour)
		items[#items + 1] = { text = text, colour = colour or "gold", still = true }
	end
	local function Line(text, colour, mark)
		for index, piece in ipairs(Kit.Wrap(text, letters - (mark and 3 or 0))) do
			items[#items + 1] = { text = piece, colour = colour, mark = index == 1 and mark or nil, pad = index > 1 and (mark and 22 or 14) or nil, still = true }
		end
	end
	return items, Head, Line
end

------------------------------------------------------------------------------------------------------------
-- A choice among a few : a button that shows the current one and opens a short menu.
-- options = { { value, text }, ... }. Its own methods : Set(value), Get(), SetOptions(options).
-- With the game's art it carries the game's arrow ; without, the letter v stands for one.

local menu, context       -- a choice's list ; the menu at the mouse (below)

local function CloseMenu()
	if menu then menu:Hide() end
	if context then context:Hide() end
end
Kit.CloseMenu = CloseMenu

local function OpenMenu(owner)
	if not menu then
		menu = Kit.Panel(UIParent, C.bg, C.gold)
		menu:SetClampedToScreen(true)
		menu:SetFrameStrata("FULLSCREEN_DIALOG")
		menu.rows = {}
		menu:Hide()
	end
	if menu:IsShown() and menu.owner == owner then return CloseMenu() end
	menu.owner = owner
	local options = owner.dwOptions
	local width = math.max(owner:GetWidth(), 120)
	local pad = menu.dwNative and 4 or 1
	for index, option in ipairs(options) do
		local row = menu.rows[index]
		if not row then
			row = Kit.Nav(menu, "", width, 22)
			menu.rows[index] = row
		end
		row:SetSize(width - 2 * pad, 22)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -pad - (index - 1) * 22)
		row:SetLabel(option[2])
		row:SetStyle(option[1] == owner.dwValue and "crimson" or "plain")
		row:SetScript("OnClick", function()
			CloseMenu()
			owner:Set(option[1])
			if owner.dwOnPick then ns.Safely(owner.dwOnPick, option[1]) end
		end)
		row:Show()
	end
	for index = #options + 1, #menu.rows do menu.rows[index]:Hide() end
	menu:SetSize(width, #options * 22 + 2 * pad)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -1)
	menu:Show()
end

function Kit.Choice(parent, width, options, onPick)
	local choice = Kit.Button(parent, "", width, 22, "plain")
	choice.dwOptions, choice.dwOnPick, choice.dwLook = options, onPick, "choice"
	local arrow = choice:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(16, 16)
	arrow:SetPoint("RIGHT", choice, "RIGHT", -4, 0)
	choice.dwArrow = Kit.Atlas(arrow, ART.arrow)
	if not choice.dwArrow then arrow:Hide() end
	function choice:Set(value)
		self.dwValue = value
		local text = "?"
		for _, option in ipairs(self.dwOptions) do
			if option[1] == value then text = option[2] end
		end
		-- what a choice is called, whatever stands for its arrow
		self.dwSays = text .. "  v"
		self:SetLabel(self.dwArrow and text or self.dwSays)
	end
	function choice:Get() return self.dwValue end
	function choice:SetOptions(list)
		self.dwOptions = list
		self:Set(self.dwValue)
	end
	choice:SetScript("OnClick", function(self) OpenMenu(self) end)
	choice:HookScript("OnHide", CloseMenu)
	if options[1] then choice:Set(options[1][1]) end
	return choice
end

------------------------------------------------------------------------------------------------------------
-- Icons, lights, bars

-- An icon of the game's, in a thin dark frame. Its own methods :
--   SetIcon(file or file number)  an image ; a question mark where the client has none
--   SetItem(itemID), SetSpell(spellID)  the item's or the spell's own icon
--   SetClass(token)                the class's round icon (an atlas)
-- Each says whether it showed something of the game's.
function Kit.Icon(parent, size)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(size, size)
	frame.dwLook = "icon"
	frame.dwEdge = frame:CreateTexture(nil, "BORDER")
	frame.dwEdge:SetAllPoints(frame)
	Paint(frame.dwEdge, { 0.06, 0.03, 0.02, 0.95 })
	local art = frame:CreateTexture(nil, "ARTWORK")
	art:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
	art:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
	frame.dwArt = art
	function frame:SetIcon(file)
		art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		self.dwEdge:Show()
		local ok = file ~= nil and Kit.Image(art, file)
		if not ok and not Kit.Image(art, ART.unknown) then
			Paint(art, C.goldDim)
			return false
		end
		return ok and true or false
	end
	function frame:SetItem(item) return self:SetIcon(Kit.ItemIcon(item)) end
	-- a link ("item:2840") : the game's tooltip when the icon is pointed at ; nil : the icon is only a picture
	function frame:SetLink(link, shown)
		self.dwLink, self.dwLinkText = link, shown
		self:EnableMouse(link ~= nil)
	end
	frame:SetScript("OnEnter", function(self)
		if not (self.dwLink and GameTooltip) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetHyperlink, GameTooltip, self.dwLink)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function(self) if self.dwLink and GameTooltip then GameTooltip:Hide() end end)
	frame:SetScript("OnMouseUp", function(self, button)
		if self.dwLink and button == "LeftButton" and Kit.ChatLinkClick() then return Kit.ChatLink(self.dwLinkText or self.dwLink) end
		-- the row it lies in (an icon may lie in a row of marks inside the row)
		local up = self:GetParent()
		for _ = 1, 3 do
			if not up then break end
			local ok, click = pcall(up.GetScript, up, "OnClick")
			if ok and click then return click(up, button) end
			up = up:GetParent()
		end
	end)
	-- A picture only, until SetLink gives it a tooltip of its own : the mouse goes through it to the slot or row it
	-- lies on. This client turns the mouse on for a frame given the scripts above ; 0.20.0's bank slots showed their
	-- tooltip only at their rims, the icon taking the mouse over the rest (the user: "they dont show up unless you
	-- mousover on a precise section of the item"). After the scripts, so that they do not turn it on again.
	frame:EnableMouse(false)
	function frame:SetSpell(spell) return self:SetIcon(Kit.SpellIcon(spell)) end
	function frame:SetClass(token)
		local ok = type(token) == "string" and Kit.Atlas(art, "classicon-" .. string.lower(token))
		if ok then
			art:SetTexCoord(0, 1, 0, 1)
			self.dwEdge:Hide()
			return true
		end
		return self:SetIcon(nil)
	end
	return frame
end

-- The file number of an item's icon, or nil.
local QUESTION = 134400 -- the game's question mark : what it gives for an item it has not loaded yet
function Kit.ItemIcon(item)
	if not item then return nil end
	local icon
	local get = C_Item and C_Item.GetItemIconByID or GetItemIcon
	if type(get) == "function" then
		local ok, found = pcall(get, item)
		icon = ok and ns.Compat.Plain(found) or nil
	end
	if (icon == nil or icon == QUESTION) then
		-- the client's own item data : no waiting for the server (0.18.5)
		local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
		if type(instant) == "function" then
			local ok, _, _, _, _, found = pcall(instant, item)
			found = ok and ns.Compat.Plain(found) or nil
			if type(found) == "number" or type(found) == "string" then icon = found end
		end
	end
	return (type(icon) == "number" or type(icon) == "string") and icon or nil
end

-- The file number of a spell's icon (a recipe is a spell), or nil.
function Kit.SpellIcon(spell)
	local get = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
	if type(get) ~= "function" or not spell then return nil end
	local ok, icon = pcall(get, spell)
	icon = ok and ns.Compat.Plain(icon) or nil
	return (type(icon) == "number" or type(icon) == "string") and icon or nil
end

-- An icon written into a text : |T...|t, cut like the framed ones.
function Kit.Inline(file, size)
	if not file then return "" end
	size = size or 14
	return "|T" .. tostring(file) .. ":" .. size .. ":" .. size .. ":0:0:64:64:5:59:5:59|t"
end

-- A light : green for someone online, grey for someone not. Its own method : SetOn(bool).
function Kit.Lamp(parent, size)
	local lamp = parent:CreateTexture(nil, "ARTWORK")
	lamp:SetSize(size or 12, size or 12)
	lamp.dwLook = "lamp"
	function lamp:SetOn(on)
		self.dwOn = on and true or false
		if not Kit.Image(self, on and ART.online or ART.offline) then
			self:SetSize(size and size * 0.7 or 8, size and size * 0.7 or 8)
			Paint(self, on and C.good or C.off)
		end
	end
	lamp:SetOn(false)
	return lamp
end

------------------------------------------------------------------------------------------------------------
-- Charts (0.18.0) : plain textures, sized from the frame they lie in, so they follow the window when it grows.
-- A value's colour is a colour, a class's token (its own colour) or nothing (crimson ink).

local CLASS_RGB = {
	WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 }, ROGUE = { 1.00, 0.96, 0.41 },
	PRIEST = { 0.86, 0.86, 0.86 }, SHAMAN = { 0.00, 0.44, 0.87 }, MAGE = { 0.41, 0.80, 0.94 }, WARLOCK = { 0.58, 0.51, 0.79 },
	DRUID = { 1.00, 0.49, 0.04 },
}
Kit.CLASS_RGB = CLASS_RGB

local function Hue(colour)
	if type(colour) == "string" and CLASS_RGB[colour] then return CLASS_RGB[colour] end
	if type(colour) == "table" then return colour end
	return { 0.62, 0.10, 0.08 }
end

-- Bars : labelled bars, one a row. Its own method : SetData({ { label, value, colour, text, tip }, ... }, most) ;
-- `text` is what is written after the bar (the value by default), `most` the value of a full bar.
function Kit.Bars(parent, width, rowHeight, rows, labelWidth)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(width, rowHeight * rows)
	frame.dwLook, frame.dwRows = "bars", {}
	labelWidth = labelWidth or 110
	for index = 1, rows do
		local row = CreateFrame("Frame", nil, frame)
		row:SetHeight(rowHeight - 2)
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(index - 1) * rowHeight)
		row:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -(index - 1) * rowHeight)
		row.label = Kit.Text(row, 11, "text")
		row.label:SetPoint("LEFT", row, "LEFT", 2, 0)
		row.label:SetWidth(labelWidth - 6)
		row.track = row:CreateTexture(nil, "BORDER")
		row.track:SetPoint("LEFT", row, "LEFT", labelWidth, 0)
		row.track:SetHeight(math.max(4, rowHeight - 8))
		Paint(row.track, { 0.35, 0.22, 0.10, 0.12 })
		row.bar = row:CreateTexture(nil, "ARTWORK")
		row.bar:SetPoint("LEFT", row, "LEFT", labelWidth, 0)
		row.bar:SetHeight(math.max(4, rowHeight - 8))
		row.value = Kit.Text(row, 11, "text", "RIGHT")
		row.value:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		row.value:SetWidth(64)
		row:EnableMouse(true)
		row:SetScript("OnMouseUp", function(self, button)
			if button == "LeftButton" and self.dwPick then ns.Safely(self.dwPick) end
		end)
		frame.dwRows[index] = row
	end
	function frame:SetData(data, most)
		self.dwData, self.dwMost = data, most
		local wide = Kit.Size(self)
		if wide <= 0 then wide = width end
		local room = math.max(10, wide - labelWidth - 70)
		local top = most or 0
		for _, entry in ipairs(data) do top = math.max(top, entry.value or 0) end
		for index, row in ipairs(self.dwRows) do
			local entry = data[index]
			row.dwPick = entry and entry.onPick or nil
			row:SetShown(entry ~= nil)
			if entry then
				row.label:SetText(entry.label or "")
				local share = top > 0 and (entry.value or 0) / top or 0
				row.track:SetWidth(room)
				row.bar:SetWidth(math.max(1, room * share))
				local hue = Hue(entry.colour)
				Paint(row.bar, { hue[1], hue[2], hue[3], 0.85 })
				row.bar:SetShown((entry.value or 0) > 0)
				row.value:SetText(entry.text or tostring(entry.value or 0))
				Kit.Tip(row, entry.label or "", entry.tip)
			end
		end
	end
	frame:SetScript("OnSizeChanged", function(self) if self.dwData then self:SetData(self.dwData, self.dwMost) end end)
	return frame
end

-- Columns : upright bars side by side, a label under each and the value over it. SetData as for Bars.
function Kit.Columns(parent, width, height, count)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(width, height)
	frame.dwLook, frame.dwCols = "columns", {}
	for index = 1, count do
		local col = CreateFrame("Frame", nil, frame)
		col.bar = col:CreateTexture(nil, "ARTWORK")
		col.bar:SetPoint("BOTTOM", col, "BOTTOM", 0, 16)
		col.label = Kit.Text(col, 10, "dim", "CENTER")
		col.label:SetPoint("BOTTOM", col, "BOTTOM", 0, 2)
		col.value = Kit.Text(col, 10, "text", "CENTER")
		col:EnableMouse(true)
		frame.dwCols[index] = col
	end
	function frame:SetData(data, most)
		self.dwData, self.dwMost = data, most
		local wide, tall = Kit.Size(self)
		if wide <= 0 then wide, tall = width, height end
		local each = wide / count
		local top = most or 0
		for _, entry in ipairs(data) do top = math.max(top, entry.value or 0) end
		local room = math.max(4, tall - 34)
		for index, col in ipairs(self.dwCols) do
			local entry = data[index]
			col:ClearAllPoints()
			col:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", (index - 1) * each, 0)
			col:SetSize(math.max(4, each), tall)
			col:SetShown(entry ~= nil)
			if entry then
				local size = top > 0 and room * (entry.value or 0) / top or 0
				col.bar:SetSize(math.max(3, each * 0.62), math.max(1, size))
				local hue = Hue(entry.colour)
				Paint(col.bar, { hue[1], hue[2], hue[3], 0.85 })
				col.bar:SetShown((entry.value or 0) > 0)
				col.label:SetWidth(each)
				col.label:SetText(entry.label or "")
				col.value:ClearAllPoints()
				col.value:SetPoint("BOTTOM", col, "BOTTOM", 0, 18 + size)
				col.value:SetWidth(each)
				col.value:SetText(entry.text or tostring(entry.value or 0))
				Kit.Tip(col, entry.label or "", entry.tip)
			end
		end
	end
	frame:SetScript("OnSizeChanged", function(self) if self.dwData then self:SetData(self.dwData, self.dwMost) end end)
	return frame
end

-- A heat map : rows by columns of cells, from pale (few) to deep crimson (many) ; a cell with no value is left
-- blank. Row labels on the left, every `step`-th column labelled on top. SetData(grid, most, tip(row, column, value)).
function Kit.Heat(parent, rows, columns, rowLabels, columnLabel, step)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(400, 140)
	frame.dwLook, frame.dwCells = "heat", {}
	frame.dwLabels, frame.dwTops = {}, {}
	for row = 1, rows do
		local label = Kit.Text(frame, 10, "dim", "RIGHT")
		label:SetText(rowLabels[row] or "")
		frame.dwLabels[row] = label
		frame.dwCells[row] = {}
		for column = 1, columns do
			local cell = CreateFrame("Frame", nil, frame)
			cell.fill = cell:CreateTexture(nil, "ARTWORK")
			cell.fill:SetAllPoints(cell)
			cell:EnableMouse(true)
			frame.dwCells[row][column] = cell
		end
	end
	for column = 1, columns, step or 3 do
		local top = Kit.Text(frame, 10, "dim", "LEFT")
		top:SetText(columnLabel(column))
		frame.dwTops[column] = top
	end
	local function Layout(self)
		local wide, tall = Kit.Size(self)
		if wide <= 0 then wide, tall = 400, 140 end
		local cellW, cellH = (wide - 40) / columns, (tall - 14) / rows
		for row = 1, rows do
			self.dwLabels[row]:ClearAllPoints()
			self.dwLabels[row]:SetPoint("RIGHT", self, "TOPLEFT", 34, -14 - (row - 0.5) * cellH)
			self.dwLabels[row]:SetWidth(34)
			for column = 1, columns do
				local cell = self.dwCells[row][column]
				cell:ClearAllPoints()
				cell:SetPoint("TOPLEFT", self, "TOPLEFT", 40 + (column - 1) * cellW, -14 - (row - 1) * cellH)
				cell:SetSize(math.max(1, cellW - 1), math.max(1, cellH - 1))
			end
		end
		for column, top in pairs(self.dwTops) do
			top:ClearAllPoints()
			top:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 40 + (column - 1) * cellW, -12)
		end
	end
	function frame:SetData(grid, most, tip)
		self.dwGrid, self.dwMost, self.dwTipFn = grid, most, tip
		Layout(self)
		local top = most or 0
		for row = 1, rows do
			for column = 1, columns do top = math.max(top, (grid[row] or {})[column] or 0) end
		end
		for row = 1, rows do
			for column = 1, columns do
				local value = (grid[row] or {})[column]
				local cell = self.dwCells[row][column]
				if value == nil then
					Paint(cell.fill, { 0.40, 0.30, 0.20, 0.08 })
				else
					local share = top > 0 and value / top or 0
					Paint(cell.fill, { 0.98 - 0.42 * share, 0.86 - 0.78 * share, 0.62 - 0.56 * share, 0.30 + 0.65 * share })
				end
				if tip then Kit.Tip(cell, tip(row, column, value)) end
			end
		end
	end
	frame:SetScript("OnSizeChanged", function(self) if self.dwGrid then self:SetData(self.dwGrid, self.dwMost, self.dwTipFn) end end)
	return frame
end

-- A bar of the game's achievement book, dark with a copper rim, to lie across a list as a heading : what is
-- written on it is light. A frame of its own (dwGround "dark") ; it takes no clicks, the row under it does.
function Kit.Bar(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar.dwGround, bar.dwLook = "dark", "bar"
	local art = bar:CreateTexture(nil, "BACKGROUND")
	art:SetAllPoints(bar)
	if Kit.Image(art, ART.bar) then
		art:SetTexCoord(0, 0.6640625, 0, 1)
	else
		Paint(art, { 0.16, 0.07, 0.05, 0.95 })
		Kit.Border(bar, C.goldDim)
	end
	bar.dwArt = art
	return bar
end

------------------------------------------------------------------------------------------------------------
-- Menus at the mouse (asked for on 2026-11-23 : "everything should be right clickable and have some sort of
-- selection/index menu depending"). A right click on a line of a list offers what can be done with that line : its
-- own buttons, and whatever its page adds ; on a section or a tab, the pages there are to go to ; on the window,
-- every section. Nothing in them is secure, so they open in a fight like the rest.
--   entries = { { text, func, disabled = bool, checked = bool, heading = bool, indent = bool }, ... }
-- A line is found by the tests as "menu: <its text>".

function Kit.Menu(title, entries)
	CloseMenu()
	if type(entries) ~= "table" or #entries == 0 then return nil end
	if not context then
		context = Kit.Panel(UIParent, C.bg, C.gold, "DawnwatchMenu")
		context:SetFrameStrata("FULLSCREEN_DIALOG")
		context:SetClampedToScreen(true)
		context:EnableMouse(true)
		context.rows = {}
		context.title = Kit.Text(context, 12, "goldHi")
		context.title:SetPoint("TOPLEFT", context, "TOPLEFT", 10, -8)
		context:Hide()
		if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "DawnwatchMenu") end -- Escape closes it
		-- a click anywhere else closes it too
		context:RegisterEvent("GLOBAL_MOUSE_DOWN")
		context:SetScript("OnEvent", function(self)
			if self:IsShown() and not self:IsMouseOver() then self:Hide() end
		end)
	end
	local width = 150
	for _, entry in ipairs(entries) do width = math.max(width, 44 + 7 * #(entry.text or "")) end
	if title and title ~= "" then width = math.max(width, 24 + 7 * #title) end
	width = math.min(width, 320)
	local top = (title and title ~= "") and 26 or 6
	context.title:SetText(title or "")
	context.title:SetWidth(width - 20)
	context.title:SetShown(top > 6)
	for index, entry in ipairs(entries) do
		local row = context.rows[index]
		if not row then
			row = Kit.Nav(context, "", width - 8, 20)
			row:SetScript("OnClick", function(self)
				local act = self.dwAct
				context:Hide()
				if act then ns.Safely(act) end
			end)
			context.rows[index] = row
		end
		row:SetSize(width - 8, 20)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", context, "TOPLEFT", 4, -top - (index - 1) * 20)
		row.dwHeading = entry.heading and true or nil
		row.dwAct = (not entry.heading and not entry.disabled) and entry.func or nil
		row.dwLabel:SetText((entry.indent and "    " or "") .. (entry.text or ""))
		row.dwSays = "menu: " .. (entry.text or "")
		row.dwStyle = entry.checked and "crimson" or "plain"
		row:SetOn(not entry.heading and not entry.disabled)
		row:Show()
	end
	for index = #entries + 1, #context.rows do context.rows[index]:Hide() end
	context:SetSize(width, top + #entries * 20 + 6)
	local x, y = 0, 0
	if type(GetCursorPosition) == "function" then
		local ok, cx, cy = pcall(GetCursorPosition)
		cx, cy = ok and ns.Compat.Plain(cx) or nil, ok and ns.Compat.Plain(cy) or nil
		if type(cx) == "number" and type(cy) == "number" then x, y = cx, cy end
	end
	local scale = UIParent:GetEffectiveScale()
	scale = (type(scale) == "number" and scale > 0) and scale or 1
	context:ClearAllPoints()
	context:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - 6, y / scale + 6)
	context:Show()
	ns.Compat.Sound("click")
	return context
end

-- Is the menu at the mouse open ? Its title, then.
function Kit.MenuOpen()
	return context ~= nil and context:IsShown() and (context.title:GetText() or "") or nil
end

local function Plainly(text)
	text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", "")
	if #text > 44 then text = text:sub(1, 42) .. ".." end
	return text
end

-- The menu of a line of a list : open it (what a left click does), the buttons on it, what its page adds
-- (list.onMenu(item, entries, row)). A line that offers nothing opens the index of where to go (Kit.Index).
-- list.selectWord(item) names the first line ("Open"), list.menuTitle(item) the menu.
function Kit.RowMenu(list, row)
	local item = row.item
	if not item then return nil end
	local entries = {}
	if list.onSelect and not item.still then
		entries[#entries + 1] = { text = list.selectWord and list.selectWord(item) or "Open", func = function()
			list:Select(item.key)
			if list.onSelect then ns.Safely(list.onSelect, item) end
		end }
	end
	for _, button in ipairs(rawget(row, "dwButtons") or {}) do
		if button:IsShown() then
			local label = button.GetLabel and button:GetLabel() or ""
			if #label <= 2 then label = rawget(button, "dwTipTitle") or "Remove" end
			entries[#entries + 1] = { text = label, disabled = not button:IsEnabled(), func = function() button:Click() end }
		end
	end
	if list.onMenu then ns.Safely(list.onMenu, item, entries, row) end
	if #entries == 0 then
		if Kit.Index then return Kit.Index() end
		entries[1] = { text = "Nothing to do with this line", disabled = true }
	end
	local title = list.menuTitle and list.menuTitle(item) or nil
	if not title then
		for _, text in ipairs(rawget(row, "dwTexts") or {}) do
			if text:IsShown() and (text:GetText() or "") ~= "" then
				title = text:GetText()
				break
			end
		end
	end
	return Kit.Menu(title and Plainly(title) or nil, entries)
end

------------------------------------------------------------------------------------------------------------
-- Items as the game shows them (asked for on 2026-11-23 : "show the tooltip of the item when moused over, the
-- name should also be in [ ]") : a name in brackets in its quality's colour, as an item link ; the game's own
-- tooltip over it ; a shift-click puts it into the chat line, as the game's own links do.

local QUALITY = { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80", [7] = "ff00ccff" }

-- "|cff1eff00|Hitem:2840|h[Copper Bar]|h|r". `itemString` : what follows "item:" when there is more than the number
-- (an enchant, a random suffix : "12345:1503:0:0:0:0:-12").
function Kit.ItemLink(item, name, itemString)
	name = name or ns.Compat.ItemName(item) or ("item " .. tostring(item))
	local quality
	if C_Item and C_Item.GetItemQualityByID then quality = ns.Compat.Plain(ns.Compat.Try(C_Item.GetItemQualityByID, item)) end
	return "|c" .. (QUALITY[quality] or QUALITY[1]) .. "|Hitem:" .. (itemString or tostring(item)) .. "|h[" .. tostring(name) .. "]|h|r"
end

-- A spell's (a recipe's, when what it makes is not known) : "|cff71d5ff|Hspell:2662|h[Copper Chain Pants]|h|r"
function Kit.SpellLink(spell, name)
	return "|cff71d5ff|Hspell:" .. tostring(spell) .. "|h[" .. tostring(name) .. "]|h|r"
end

-- Is this a click that links into the chat line (shift, as the game sets it) ?
function Kit.ChatLinkClick()
	if type(IsModifiedClick) == "function" then
		local ok, yes = pcall(IsModifiedClick, "CHATLINK")
		if ok and yes == true then return true end
	end
	return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true
end

-- Put a link into the chat line (0.33.0 ; the user, 2026-12-11 : "sometimes when linking from gear guide, things dont
-- actually link to chat"). Three causes, all mended here :
--   a link made by Dawnwatch (its own colour, a short item string ; "item 1234" in white when the client had not the
--     item yet) : the chat line takes it, the server does not pass it on. Now an item's link is the game's own
--     (C_Item.GetItemInfo, as the bags give it), a spell's too (C_Spell.GetSpellLink) ;
--   the client has not the item yet : the game asks the server for it and the link goes in when it comes
--     (GET_ITEM_INFO_RECEIVED), if within LINK_WAIT seconds ;
--   no chat line open : the game's InsertLink does nothing then. Now a chat line is opened with the link in it, as
--     the game's own shift-click on an item in the bags does (ChatFrameUtil.LinkItem).
-- `text` : a link, or a bare "item:2840" / "spell:2662". Returns true when the link went in, "waiting" when it waits
-- for the item, false when it could not.
Kit.LINK_WAIT = 5
local linkWaiting         -- { body, at } : the item string waiting for its item ; one at a time, the last click wins
local linkListening

local function Insert(link)
	local util = ChatFrameUtil
	local active = util and util.GetActiveWindow or ChatEdit_GetActiveWindow
	local ok, box = false, nil
	if type(active) == "function" then ok, box = pcall(active) end
	local insert = util and util.InsertLink or ChatEdit_InsertLink
	if type(insert) == "function" then
		local done, inserted = pcall(insert, link)
		if done and (inserted or (ok and box)) then return true end
	end
	local open = util and util.OpenChat or ChatFrame_OpenChat
	if type(open) == "function" and (pcall(open, link)) then return true end
	return false
end

-- The game's own link for the item string or spell inside `text` ; nil and the item string when the client has not
-- the item yet (the game is asked for it) ; nil, nil when `text` holds no item or spell.
local function GameLink(text)
	local body = text:match("|H(item:[%-%d:]+)|h") or text:match("^(item:[%-%d:]+)$")
	if body then
		local get = C_Item and C_Item.GetItemInfo or GetItemInfo
		local _, link = ns.Compat.Try(get, body)
		link = ns.Compat.Plain(link)
		if type(link) == "string" and link:find("|Hitem:", 1, true) and link:find("|h[", 1, true) then return link, body end
		local id = tonumber(body:match("^item:(%d+)"))
		if id then ns.Compat.Try(C_Item and C_Item.RequestLoadItemDataByID, id) end
		return nil, body
	end
	local spell = tonumber(text:match("|Hspell:(%d+)") or text:match("^spell:(%d+)$") or "")
	if spell then
		local get = C_Spell and C_Spell.GetSpellLink or GetSpellLink
		local link = ns.Compat.Plain(ns.Compat.Try(get, spell))
		if type(link) == "string" and link:find("|H", 1, true) then return link, nil end
	end
	return nil, nil
end

local function Listen()
	if linkListening then return end
	linkListening = true
	ns.OnEvent("GET_ITEM_INFO_RECEIVED", function(item, success)
		local waiting = linkWaiting
		if not waiting then return end
		if ns.Uptime() - waiting.at > Kit.LINK_WAIT then
			linkWaiting = nil
			return
		end
		if tonumber(item) ~= tonumber(waiting.body:match("^item:(%d+)")) then return end
		linkWaiting = nil
		local link = success ~= false and GameLink(waiting.body) or nil
		if link then
			Insert(link)
		else
			ns.Print("Dawnwatch: the game does not know that item, so it cannot go in a chat line.")
		end
	end)
end

function Kit.ChatLink(text)
	if type(text) ~= "string" or text == "" then return false end
	local link, body = GameLink(text)
	if link then
		linkWaiting = nil
		return Insert(link)
	end
	if body then
		Listen()
		linkWaiting = { body = body, at = ns.Uptime() }
		return "waiting"
	end
	if text:find("|H", 1, true) then return Insert(text) end -- another kind of link, as it is
	return false
end

-- Open a link as a click in the game's chat does : an item's own window, a ctrl-click to try it on, and so on.
function Kit.OpenLink(link, shown, button)
	local open = SetItemRef
	if type(open) ~= "function" or type(link) ~= "string" then return false end
	return (pcall(open, link, shown or link, button or "LeftButton"))
end

-- The links in this frame's texts show the game's tooltip when pointed at ; a shift-click links them in chat.
-- `open` (0.18.5) : a plain click opens them too, as in the game's chat (guild chat in the window).
function Kit.Links(frame, open)
	if frame.SetHyperlinksEnabled then frame:SetHyperlinksEnabled(true) end
	if open and frame.EnableMouse then frame:EnableMouse(true) end
	frame:SetScript("OnHyperlinkEnter", function(self, link)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		pcall(GameTooltip.SetHyperlink, GameTooltip, link)
		GameTooltip:Show()
	end)
	frame:SetScript("OnHyperlinkLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	frame:SetScript("OnHyperlinkClick", function(_, link, shown, button)
		if Kit.ChatLinkClick() then return Kit.ChatLink(shown or link) end
		if open then Kit.OpenLink(link, shown, button) end
	end)
end

-- A widget's tooltip : that of an item or spell ("item:2840", "spell:2662"), with Dawnwatch's lines under it.
function Kit.LinkTip(widget, link, lines)
	Kit.Tip(widget, nil, nil)
	widget.dwTipLink, widget.dwTipLines = link, lines
end

------------------------------------------------------------------------------------------------------------
-- Marks : a row of small icons in rings of gold (a member's masteries). Its own method : Set(marks), marks =
-- { { icon, title, text }, ... } ; each says its title and text when pointed at ; a click goes on to the row.

function Kit.Marks(parent, count, size)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(count * (size + 2), size)
	holder.dwLook, holder.icons = "marks", {}
	for index = 1, count do
		local icon = Kit.Icon(holder, size)
		icon:SetPoint("LEFT", holder, "LEFT", (index - 1) * (size + 2), 0)
		Paint(icon.dwEdge, C.goldHi)
		icon:EnableMouse(true)
		icon:Hide()
		holder.icons[index] = icon
	end
	function holder:Set(marks)
		marks = marks or {}
		for index, icon in ipairs(self.icons) do
			local mark = marks[index]
			if mark then
				icon:SetIcon(mark.icon)
				Paint(icon.dwEdge, C.goldHi)
				Kit.Tip(icon, mark.title, mark.text)
				icon:Show()
			else
				icon:Hide()
			end
		end
		self.dwShown = math.min(#marks, #self.icons)
		self:SetWidth(math.max(1, self.dwShown) * (size + 2)) -- as wide as the marks shown, not as many as it can hold
	end
	return holder
end

function Kit.ReadText(parent, x, y, right, bottom, size, colour)
	local frame = CreateFrame("Frame", nil, parent)
	Kit.Stretch(frame, parent, x, y, right, bottom)
	local scroll = CreateFrame("ScrollFrame", nil, frame)
	Kit.Stretch(scroll, frame, 0, 0, 40, 0)
	scroll:SetClipsChildren(true)
	scroll:EnableMouseWheel(true)
	local child = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(child)
	local label = Kit.Text(child, size, colour)
	label:SetPoint("TOPLEFT", child, "TOPLEFT")
	label:SetWordWrap(true); label:SetJustifyV("TOP")
	local up = Kit.Button(frame, "Up", 34, 22, "plain")
	up:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	local down = Kit.Button(frame, "Down", 34, 22, "plain")
	down:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	local function Layout(reset)
		local width, height = Kit.Size(scroll)
		if width <= 0 or height <= 0 then return end
		child:SetWidth(width); label:SetWidth(width)
		local textHeight = label:GetStringHeight() or 0
		child:SetHeight(math.max(height, textHeight + 4))
		local limit = math.max(0, child:GetHeight() - height)
		scroll:SetVerticalScroll(reset and 0 or math.min(scroll:GetVerticalScroll(), limit))
		up:SetShown(limit > 0); down:SetShown(limit > 0)
		up:SetOn(scroll:GetVerticalScroll() > 0)
		down:SetOn(scroll:GetVerticalScroll() < limit)
	end
	local function Move(step)
		local _, height = Kit.Size(scroll)
		local limit = math.max(0, child:GetHeight() - height)
		scroll:SetVerticalScroll(math.max(0, math.min(limit, scroll:GetVerticalScroll() + step)))
		Layout(false)
	end
	up:SetScript("OnClick", function() Move(-90) end)
	down:SetScript("OnClick", function() Move(90) end)
	scroll:SetScript("OnMouseWheel", function(_, delta) Move(-delta * 36) end)
	scroll:SetScript("OnSizeChanged", function() Layout(false) end)
	function frame:SetText(value)
		local changed = label:GetText() ~= (value or "")
		label:SetText(value or "")
		Layout(changed)
	end
	return frame
end
