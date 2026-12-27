-- Dawnwatch: the watch window (the scanner, in the code). A small list of the hostile players near : how dangerous,
-- who, level and class ; after them, the ones the group or the guild reports. It stands where the player puts it,
-- at the size the player drags it to, and scrolls with the mouse wheel when more are near than it holds.
--
-- 0.35.0, asked for in these words : "let it be scrollable, let targets be clickable, (so that they can easily be
-- clicked from the watch list and targetted in-game and attacked) Let it be resizable, and just more customizable".
--   * A click on a name targets them. Over each name lies one of the game's own secure buttons ; it runs /targetexact
--     with the whole name (and /startattack after it, when the player chose "target and attack"), as if the player had
--     typed it. The game targets only players near enough to be drawn : when a click finds nobody, the game's own
--     "Unknown unit." is left out and Dawnwatch says why in its own words.
--   * Those buttons are protected : in a fight no addon may show, hide, move, size or re-point them, nor the window
--     that holds them. So in a fight the window holds still. Each button keeps its name where it was (one who went
--     out of sight is marked gone), and whoever comes near in the fight is listed in the places left, on a panel
--     below when the window has no room ; those become clickable when the fight ends. Showing, hiding, moving,
--     sizing and scrolling wait for the end of the fight.
--   * "A click opens the Watch page" (Settings, Watch Window) keeps the window free in fights : no game button is
--     made, and a click opens the Watch page as it did before 0.35.0. Once made in a session, the buttons stay in it
--     (hidden, they still hold it in fights) until the next /reload.
--   * The player's choices (Settings, Watch Window) : what a click does, the text size, which columns show, the
--     order, the background, whether it shrinks to the names listed, locked or free ; and back to the first size.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store
local C = Kit.C

local Scanner = ns.Part("Scanner")

Scanner.MOST = 40                              -- places for names at once, however tall it is dragged
Scanner.MIN_WIDTH, Scanner.MAX_WIDTH, Scanner.MAX_HEIGHT = 170, 560, 820
Scanner.TEXT = {                               -- a place's height, the name's letters, the other columns' letters
	small = { row = 15, name = 10, small = 9 },
	normal = { row = 18, name = 12, small = 11 },
	large = { row = 23, name = 15, small = 13 },
}
Scanner.BACKS = { solid = { 1, 1 }, faint = { 0.45, 0.6 }, none = { 0, 0 } } -- share of the background, of the border
Scanner.MISS_GAP = 5                           -- seconds between two "not near enough" lines for the same name

local TOP, PAD = 26, 8

local frame, head, quiet, close, empty, thumb, tail, grip
local rows = {}          -- a plain button for each place : texts, tooltip, and the clicks no game button covers
local hits               -- the game's secure button over each place, while clicks target (nil until made)
local armed = {}         -- place -> the name its game button targets ; changed out of a fight only
local laid = 0           -- places laid out, out of a fight ; a fight keeps them
local offset = 0         -- scrolled past this many names
local byHand             -- opened or closed by hand this session : true, false, or nil when never touched
local clickAt, clickName = -100, nil -- the last plain click on a name, for the game's "Unknown unit." after it
local missed = {}        -- name -> when "not near enough" was last said

local function Fight() return type(InCombatLockdown) == "function" and InCombatLockdown() == true end

-- Does a click on a name target them ? ("target", "attack" ; "page" opens the Watch page)
local function Targeting() return Store.Setting("scannerClick") ~= "page" end

-- Does the game hold the window still now ? (its own buttons are in it, and there is a fight)
local function Held() return hits ~= nil and Fight() end
Scanner.Held = Held

local function Text() return Scanner.TEXT[Store.Setting("scannerText")] or Scanner.TEXT.normal end

local function Width()
	return U.Clamp(math.floor(tonumber(Store.db.hub.scanW) or Config.SCANNER_WIDTH), Scanner.MIN_WIDTH, Scanner.MAX_WIDTH)
end

-- The height the player gave it ; with "shrink to the names", the most it grows to.
local function Tall()
	local t = Text()
	return U.Clamp(math.floor(tonumber(Store.db.hub.scanH) or (TOP + Config.SCANNER_ROWS * t.row + PAD)), TOP + t.row + PAD, Scanner.MAX_HEIGHT)
end

-- How many names fit.
function Scanner.Places()
	return U.Clamp(math.floor((Tall() - TOP - PAD) / Text().row), 1, Scanner.MOST)
end

local function Place()
	frame:ClearAllPoints()
	local x, y = tonumber(Store.db.hub.scanX), tonumber(Store.db.hub.scanY)
	if x and y then
		frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
	else
		frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 150)
	end
end

-- The macro a name's game button runs.
function Scanner.Macro(name)
	return "/targetexact " .. name .. (Store.Setting("scannerClick") == "attack" and "\n/startattack [harm,nodead]" or "")
end

------------------------------------------------------------------------------------------------------------
-- The list, in the player's order

function Scanner.List()
	local list, count = ns.Spy.Nearby()
	local how = Store.Setting("scannerSort") or "threat"
	if how ~= "threat" then
		local function Level(item) return tonumber(item.entry and item.entry.level) or 99 end -- "??" : far above, so first
		table.sort(list, function(a, b)
			if (a.told == nil) ~= (b.told == nil) then return a.told == nil end -- what others report, after
			if (a.kos and true or false) ~= (b.kos and true or false) then return a.kos and true or false end
			if how == "newest" and a.age ~= b.age then return a.age < b.age end
			if how == "level" and Level(a) ~= Level(b) then return Level(a) > Level(b) end
			return a.name < b.name
		end)
	end
	return list, count
end

------------------------------------------------------------------------------------------------------------
-- Tooltip and clicks

local function ItemOf(self)
	if self.place then return rows[self.place] and rows[self.place].item end
	return self.item
end

local function ClickWords(clickable)
	local first
	if not Targeting() then
		first = "Click: the Watch page."
	elseif clickable then
		first = Store.Setting("scannerClick") == "attack" and "Click: target and attack." or "Click: target."
	elseif Scanner.noButtons then
		first = "This client gives Dawnwatch no target buttons: a click cannot target."
	else
		first = "Clickable when the fight ends: the game makes no new target button in a fight."
	end
	return first .. " Shift-click: kill on sight, on or off. Alt-click: ignore, on or off. Right-click: more."
end

local function Tooltip(self)
	local item = ItemOf(self)
	if not item or not GameTooltip then return end
	local entry = item.entry
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(ns.Spy.Described(entry), 1, 1, 1)
	if item.gone then
		GameTooltip:AddLine("Gone from sight. The list holds still until the fight ends.", C.dim[1], C.dim[2], C.dim[3], true)
	else
		GameTooltip:AddLine("Threat " .. item.threat .. " (" .. item.rank .. ")", item.colour[1], item.colour[2], item.colour[3])
	end
	local isKos, reason, whose, guild = ns.Spy.IsKos(entry.name)
	if isKos then
		GameTooltip:AddLine("Kill on sight" .. ns.Spy.Whose(whose, guild) .. (reason ~= "" and (": " .. reason) or ""), 1, 0.35, 0.3, true)
	end
	if item.told then
		GameTooltip:AddLine("Reported by " .. item.told .. " (" .. (item.source == "group" and "your group" or "your guild") .. "), " .. U.Since(item.age) .. ", at "
			.. ns.Geo.Describe(entry, false), C.text[1], C.text[2], C.text[3], true)
	elseif not item.gone then
		GameTooltip:AddLine((tonumber(entry.wins) or 0) .. " won, " .. (tonumber(entry.deaths) or 0) .. " lost; seen " .. U.Since(item.age), C.text[1], C.text[2], C.text[3])
	end
	if item.ignored then GameTooltip:AddLine("Ignored: never announced.", C.dim[1], C.dim[2], C.dim[3]) end
	GameTooltip:AddLine(ClickWords(self.place ~= nil), C.dim[1], C.dim[2], C.dim[3], true)
	GameTooltip:Show()
end

local function Leave() if GameTooltip then GameTooltip:Hide() end end

local function Key(fn) return type(fn) == "function" and fn() and true or false end

-- Right, shift and alt clicks, wherever they land : the menu, kill on sight, ignore. True when it was one of them.
local function Other(name, mouse)
	if mouse == "RightButton" then
		local mine = ns.Spy.KosList and select(3, ns.Spy.IsKos(name)) == "you"
		local entries = {
			{ text = "Show on the Watch Page", func = function()
				ns.Hub.Open("watch")
				ns.Fire("WATCH_SELECT", name)
			end },
			{ text = mine and "Off the Kill-on-Sight List" or "Kill on Sight", func = function()
				if mine then ns.Spy.Unkos(name) else ns.Spy.Kos(name) end
			end },
			{ text = ns.Spy.IsIgnored(name) and "Stop Ignoring" or "Ignore", func = function() ns.Spy.Ignore(name, not ns.Spy.IsIgnored(name)) end },
			{ text = "Watch Window Settings", func = function() ns.Hub.Open("watchwindow") end },
		}
		local line = ns.Spy.GuildMenu and ns.Spy.GuildMenu(name)
		if line then table.insert(entries, 3, line) end
		Kit.Menu(name, entries)
		return true
	end
	if Key(IsShiftKeyDown) then
		if ns.Spy.KosList and select(3, ns.Spy.IsKos(name)) == "you" then ns.Spy.Unkos(name) else ns.Spy.Kos(name) end
		return true
	elseif Key(IsAltKeyDown) then
		ns.Spy.Ignore(name, not ns.Spy.IsIgnored(name))
		return true
	end
	return false
end

-- A click on a place no game button covers : clicks open the Watch page, or the name came in a fight, or this
-- client has no such buttons.
local function Clicked(self, mouse)
	local item = self.item
	if not item or Other(item.name, mouse) then return end
	if not Targeting() then
		ns.Hub.Open("watch")
		ns.Fire("WATCH_SELECT", item.name)
	elseif Scanner.noButtons then
		ns.Print("This client gives Dawnwatch none of the game's target buttons: a click cannot target " .. item.name .. ". Right-click for more.")
	else
		ns.Print(item.name .. " can be clicked when the fight ends: the game makes no new target button in a fight. The names above target as before.")
	end
end

-- Before the game's button acts (on the release) : a plain left click is about to target.
local function PreClick(self, mouse, down)
	if down or mouse ~= "LeftButton" or Key(IsShiftKeyDown) or Key(IsAltKeyDown) or Key(IsControlKeyDown) then return end
	clickAt, clickName = ns.Uptime(), armed[self.place]
end

-- After it acted : the right, shift and alt clicks are Dawnwatch's own.
local function PostClick(self, mouse, down)
	if down then return end
	local name = armed[self.place]
	if name then Other(name, mouse) end
end

-- The game's "Unknown unit." just after a click on a name : the one clicked is not near enough to be targeted.
local function Filter(_, _, message)
	if type(message) ~= "string" or message ~= (ERR_UNIT_NOT_FOUND or "Unknown unit.") or ns.Uptime() - clickAt > 1 then return false end
	local name, now = clickName, ns.Uptime()
	clickAt = -100
	if name and now - (missed[name] or -100) >= Scanner.MISS_GAP then
		missed[name] = now
		ns.After(0, function() ns.Print(name .. " is not near enough to target: the game targets only players drawn around you.") end)
	end
	return true
end

------------------------------------------------------------------------------------------------------------
-- The game's buttons

local function MakeHits()
	if hits or Scanner.noButtons or Fight() or not frame then return end
	local made = {}
	for place = 1, Scanner.MOST do
		local hit, native = Kit.Make("Button", nil, frame, "SecureActionButtonTemplate")
		if not native then
			hit:Hide()
			Scanner.noButtons = true
			return
		end
		hit.place = place
		hit:RegisterForClicks("AnyUp", "AnyDown")
		hit:SetAttribute("useOnKeyDown", false) -- on the release, whatever "cast on key down" says
		hit:SetAttribute("type1", "macro")      -- a plain left click only : with a key held, or another button, the
		hit:SetAttribute("macrotext", "")       -- game does nothing (SecureButton_GetModifiedAttribute), and PostClick acts
		hit:SetFrameLevel(frame:GetFrameLevel() + 6)
		hit:SetScript("PreClick", PreClick)
		hit:SetScript("PostClick", PostClick)
		hit:HookScript("OnEnter", Tooltip)
		hit:HookScript("OnLeave", Leave)
		hit:Hide()
		made[place] = hit
	end
	hits = made
	local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	if type(add) == "function" and not Scanner.filtered then
		Scanner.filtered = true
		add("CHAT_MSG_SYSTEM", Filter)
	end
end

-- Point each game button at the name its place shows (out of a fight only).
local function Arm(shown)
	if not hits or Fight() then return end
	local t, width = Text(), Width()
	for place, hit in ipairs(hits) do
		local item = Targeting() and place <= laid and shown[place] or nil
		if item then
			local macro = Scanner.Macro(item.name)
			if hit:GetAttribute("macrotext") ~= macro then hit:SetAttribute("macrotext", macro) end
			hit:ClearAllPoints()
			hit:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -TOP - (place - 1) * t.row)
			hit:SetSize(width - 18, t.row)
			if not hit:IsShown() then hit:Show() end
			armed[place] = item.name
		else
			if hit:IsShown() then hit:Hide() end
			armed[place] = nil
		end
	end
end

------------------------------------------------------------------------------------------------------------
-- Drawing

local function Shade(panel)
	local back = Scanner.BACKS[Store.Setting("scannerBack")] or Scanner.BACKS.solid
	local fill, edge = C.bg, C.gold
	if panel.dwNative and panel.SetBackdropColor then -- the game's backdrop ; a plain frame has none
		panel:SetBackdropColor(fill[1], fill[2], fill[3], (fill[4] or 1) * back[1])
		panel:SetBackdropBorderColor(edge[1], edge[2], edge[3], (edge[4] or 1) * back[2])
	elseif panel.dwNative and panel.NineSlice and panel.NineSlice.SetCenterColor then
		panel.NineSlice:SetCenterColor(fill[1], fill[2], fill[3], (fill[4] or 1) * back[1])
		panel.NineSlice:SetBorderColor(edge[1], edge[2], edge[3], (edge[4] or 1) * back[2])
	elseif panel.dwFill then
		panel.dwFill:SetAlpha(back[1])
	end
end

-- The places, their columns and letters, for the size and choices of now (out of a fight).
local function Layout()
	if not frame or Held() then return end
	local t, width = Text(), Width()
	laid = Scanner.Places()
	frame:SetWidth(width)
	head:SetWidth(width - 86)
	empty:SetWidth(width - 18)
	local pip = Store.Setting("scannerPip") ~= false
	local classWidth = Store.Setting("scannerClass") ~= false and (62 + (t.small - 11) * 5) or 0
	local levelWidth = Store.Setting("scannerLevel") ~= false and (20 + (t.small - 11) * 2) or 0
	local ageWidth = Store.Setting("scannerAge") and (40 + (t.small - 11) * 4) or 0
	for index = 1, Scanner.MOST do
		local row = rows[index]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -TOP - (index - 1) * t.row)
		row:SetSize(width - 18, t.row)
		Kit.Font(row.name, Kit.FONT, t.name)
		for _, part in ipairs({ row.level, row.class, row.age }) do Kit.Font(part, Kit.FONT, t.small) end
		local x = width - 14 -- from the right (the scroll mark just beyond) : class, level, seen ; the name takes what is left
		for _, column in ipairs({ { row.class, classWidth }, { row.level, levelWidth }, { row.age, ageWidth } }) do
			local part, wide = column[1], column[2]
			part:ClearAllPoints()
			part:SetPoint("LEFT", row, "LEFT", x - wide, 0)
			part:SetWidth(math.max(1, wide))
			part:SetShown(wide > 0)
			if wide > 0 then x = x - wide - 3 end
		end
		row.pip:SetShown(pip)
		local left = pip and 16 or 4
		row.name:ClearAllPoints()
		row.name:SetPoint("LEFT", row, "LEFT", left, 0)
		row.name:SetWidth(math.max(40, x - left))
	end
	if frame.SetResizeBounds then frame:SetResizeBounds(Scanner.MIN_WIDTH, TOP + t.row + PAD, Scanner.MAX_WIDTH, Scanner.MAX_HEIGHT) end
	grip:SetShown(not Store.Setting("scannerLock"))
	Shade(frame)
	Shade(tail)
end

local function Fill(row, item)
	if item.gone then
		Kit.Paint(row.pip, { 0.5, 0.5, 0.5, 0.6 })
		row.name:SetText(item.name)
		row.level:SetText("")
		row.class:SetText("gone")
		row.age:SetText("")
		row:SetAlpha(0.5)
		return
	end
	local entry = item.entry
	Kit.Paint(row.pip, { item.colour[1], item.colour[2], item.colour[3], item.told and 0.45 or 1 })
	row.name:SetText((item.kos and "|cffff4a3aKOS|r " or "") .. U.ClassText(entry.class, entry.name))
	row.level:SetText(tonumber(entry.level) and tostring(entry.level) or "??")
	row.class:SetText(item.told and ("via " .. U.FirstName(item.told)) or (U.ClassName(entry.class) or ""))
	row.age:SetText(item.age < 60 and "now" or U.Ago(item.age))
	row:SetAlpha(item.ignored and 0.45 or 1)
end

local function Draw()
	if not frame or not frame:IsShown() then return end
	local list, count = Scanner.List()
	local fight = Held()
	if laid == 0 then laid = Scanner.Places() end
	local shown, behind = {}, 0
	if fight then
		-- the game's buttons keep their names where they are ; whoever came in the fight takes the places left
		local byName, used, free = {}, {}, {}
		for _, item in ipairs(list) do byName[item.name] = item end
		for place = 1, laid do
			local name = armed[place]
			if name then
				shown[place] = byName[name] or { name = name, gone = true, entry = ns.Watch.Get(name) or { name = name } }
				used[name] = true
			else
				free[#free + 1] = place
			end
		end
		local nextFree = 1
		for _, item in ipairs(list) do
			if not used[item.name] then
				if free[nextFree] then
					shown[free[nextFree]] = item
					nextFree = nextFree + 1
				else
					behind = behind + 1
				end
			end
		end
	else
		offset = U.Clamp(offset, 0, math.max(0, #list - laid))
		for place = 1, laid do shown[place] = list[offset + place] end
	end
	local resting = ns.Spy.OffHere()
	local left = ns.Spy.Snoozed()
	head:SetText("WATCH   " .. (resting and "resting" or (#list == 0 and "nobody near" or (#list .. " near")))
		.. (count > #list and ("  (" .. count .. " counted)") or "") .. (behind > 0 and ("  +" .. behind) or ""))
	quiet:SetLabel(left and "loud" or "quiet")
	quiet:SetStyle(left and "crimson" or "plain")
	local last = 0
	for place = 1, Scanner.MOST do
		local row, item = rows[place], place <= laid and shown[place] or nil
		row.item = item
		if item then
			Fill(row, item)
			row:Show()
			last = place
		else
			row:Hide()
		end
	end
	Arm(shown)
	empty:SetShown(last == 0)
	empty:SetText(not Store.Setting("spy") and "The watch is off (Settings, Enemy Watch)." or (resting and ("The watch rests here: " .. resting .. "."))
		or (left and ("Quiet for " .. U.Span(left) .. " more.") or "No hostile player in sight."))
	local t = Text()
	-- the scroll mark : where the names shown stand in the whole list
	local more = not fight and #list > laid
	thumb:SetShown(more)
	if more then
		local area = laid * t.row
		local size = math.max(10, math.floor(area * laid / #list))
		thumb:ClearAllPoints()
		thumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -TOP - math.floor((area - size) * offset / math.max(1, #list - laid)))
		thumb:SetSize(3, size)
	end
	if fight then
		-- the window cannot grow in a fight : names below its edge get a panel of their own under it
		local room = math.max(1, math.floor(((select(2, Kit.Size(frame))) - TOP - PAD) / t.row + 0.01))
		local over = last - room
		tail:SetShown(over > 0)
		if over > 0 then tail:SetHeight(over * t.row + PAD) end
	else
		tail:Hide()
		local height = Store.Setting("scannerFit") ~= false and (TOP + math.max(1, last) * t.row + PAD) or (TOP + laid * t.row + PAD)
		if math.abs((select(2, Kit.Size(frame))) - height) > 0.5 then frame:SetHeight(height) end
	end
end

local function Scroll(step)
	if not frame or Held() then return end -- in a fight the game's buttons keep their names where they are
	offset = math.max(0, offset - (step > 0 and 1 or -1))
	Draw()
end

local function Sized()
	local width, height = Kit.Size(frame)
	if width > 0 then Store.db.hub.scanW = math.floor(width + 0.5) end
	if height > 0 then Store.db.hub.scanH = math.floor(height + 0.5) end
	Layout()
	Draw()
end

local function Build()
	if frame then return end
	frame = Kit.Panel(UIParent, C.bg, C.gold, "DawnwatchScanner")
	frame:SetSize(Width(), TOP + Text().row + PAD)
	frame:SetFrameStrata("MEDIUM")
	frame:SetFrameLevel(30)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, step) Scroll(step) end)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if Store.Setting("scannerLock") then return end
		if Held() then return ns.Print("The watch window moves when the fight ends: the game holds its target buttons still in a fight.") end
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		local ux, uy = UIParent:GetCenter()
		if ns.Compat.Plain(x) and ns.Compat.Plain(y) and ns.Compat.Plain(ux) and ns.Compat.Plain(uy) then
			Store.db.hub.scanX, Store.db.hub.scanY = x - ux, y - uy
		end
	end)
	frame:Hide()
	Place()
	-- below it, for the names that come in a fight when it has no room (not one of the game's buttons : free to change)
	tail = Kit.Panel(UIParent, C.bg, C.gold)
	tail:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 4)
	tail:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, 4)
	tail:SetHeight(TOP)
	tail:SetFrameStrata("MEDIUM")
	tail:SetFrameLevel(29)
	tail:Hide()
	frame:HookScript("OnHide", function() tail:Hide() end)
	head = Kit.Text(frame, 11, "gold")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 9, -8)
	head:SetWordWrap(false)
	close = Kit.Button(frame, "x", 18, 18, "plain")
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -5)
	close:SetScript("OnClick", function() Scanner.Show(false) end)
	Kit.Tip(close, "Close the watch window", "/dw scan brings it back. Settings, Watch Window says when it shows by itself.")
	quiet = Kit.Button(frame, "quiet", 46, 18, "plain")
	quiet:SetPoint("RIGHT", close, "LEFT", -3, 0)
	quiet:SetScript("OnClick", function() ns.Spy.Snooze() end)
	Kit.Tip(quiet, "Quiet for a while", "No sound, chat line or spoken word for enemies near for 15 minutes, then they come back by themselves. The list goes on.  /dw snooze")
	empty = Kit.Text(frame, 11, "dim")
	empty:SetPoint("TOPLEFT", frame, "TOPLEFT", 9, -TOP - 2)
	thumb = frame:CreateTexture(nil, "OVERLAY")
	Kit.Paint(thumb, C.goldDim)
	thumb:Hide()
	for index = 1, Scanner.MOST do
		local row = CreateFrame("Button", nil, frame)
		row.pip = row:CreateTexture(nil, "ARTWORK")
		row.pip:SetSize(8, 8)
		row.pip:SetPoint("LEFT", row, "LEFT", 3, 0)
		row.name = Kit.Text(row, 12, "text")
		row.name:SetWordWrap(false)
		row.level = Kit.Text(row, 11, "text", "RIGHT")
		row.class = Kit.Text(row, 11, "dim")
		row.class:SetWordWrap(false)
		row.age = Kit.Text(row, 11, "dim", "RIGHT")
		row:SetScript("OnEnter", Tooltip)
		row:SetScript("OnLeave", Leave)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", Clicked)
		row:Hide()
		rows[index] = row
	end
	grip = Kit.Grip(frame, Sized, nil, function()
		if Store.Setting("scannerLock") then return false end
		if Held() then
			ns.Print("The watch window changes size when the fight ends: the game holds its target buttons still in a fight.")
			return false
		end
		return true
	end)
	Layout()
end

------------------------------------------------------------------------------------------------------------
-- On screen or not

-- Should it be on screen now ?
local function Wanted()
	if not Store.Setting("spy") then return byHand == true end
	if byHand ~= nil then return byHand end
	local when = Store.Setting("scanner")
	if when == "always" then return true end
	if when == "near" then return #(ns.Spy.Nearby()) > 0 end
	return false
end

local function Update()
	local want = Wanted()
	if want and not frame then Build() end
	if not frame then return end
	if Targeting() and not hits then MakeHits() end
	if want ~= frame:IsShown() and not Held() then -- in a fight the game decides : when it ends
		if want then Layout() end
		frame:SetShown(want)
	end
	Draw()
end

-- Show or hide it by hand ; with nothing said, the other way round.
function Scanner.Show(on)
	if on == nil then on = not (frame and frame:IsShown()) end
	byHand = on and true or false
	-- closing it by hand while it shows by itself holds until nobody is near ; then it is its own again
	Update()
	if Held() and frame:IsShown() ~= byHand then
		ns.Print("The watch window " .. (byHand and "opens" or "closes") .. " when the fight ends: the game holds its target buttons still in a fight.")
	end
end

function Scanner.IsShown()
	return frame ~= nil and frame:IsShown()
end

-- Back to the first size and place.
function Scanner.Reset()
	if Held() then return false, "When the fight ends: the game holds the watch window still in a fight." end
	local hub = Store.db.hub
	hub.scanW, hub.scanH, hub.scanX, hub.scanY = nil, nil, nil, nil
	offset = 0
	if frame then
		Place()
		Layout()
		Update()
	end
	return true
end

-- The names it lists, top to bottom ; the name each game button targets, by place (false : none) ; a place's
-- game button ; scrolling by names (+1 up, -1 down), and how many names it is scrolled past. For the tests, and the
-- settings page.
function Scanner.Names()
	local out = {}
	for _, row in ipairs(rows) do
		if row.item and row:IsShown() then out[#out + 1] = row.item.name end
	end
	return out
end

function Scanner.Armed()
	local out = {}
	for place = 1, laid do out[place] = armed[place] or false end
	return out
end

function Scanner.Hit(place) return hits and hits[place] or nil end

function Scanner.Tail() return tail end

function Scanner.Scroll(step) Scroll(step) end

function Scanner.Offset() return offset end

function Scanner.Login()
	for _, signal in ipairs({ "SPY_CHANGED", "WATCH_CHANGED", "KOS_CHANGED" }) do ns.Listen(signal, Update) end
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "scanner" or key == "spy" then byHand = nil end
		if type(key) == "string" and key:find("^scanner") then Layout() end
		Update()
	end)
	-- what waited for the end of the fight
	ns.OnEvent("PLAYER_REGEN_ENABLED", function()
		if not frame then return end
		ns.After(0, function()
			Layout()
			Update()
		end)
	end)
	ns.Every(5, function()
		-- closed by hand, and now nobody is near : back to showing by itself the next time someone is
		if byHand == false and #(ns.Spy.Nearby()) == 0 then byHand = nil end
		Update()
	end)
	ns.Commands.Add("scan", function() Scanner.Show() end, "/dw scan - show or hide the watch window (the list of enemies near)")
end
