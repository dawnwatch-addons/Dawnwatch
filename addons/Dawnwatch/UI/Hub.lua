-- Dawnwatch: the hub window. A header that is always there (crest, Rally for Backup, close), a sidebar of
-- sections down the left, the open section's pages listed under its name there (since 0.47.0 ; they were tabs across
-- the top of the page before), and a footer that says how the guild link is doing.
--
-- A page lives in a file of its own and adds itself :
--   Hub.AddTab({ key, title, section, order, build = function(page) end, refresh = function(page) end,
--                tick = function(page) end, badge = function() return number or nil end,
--                visible = function() return bool end })      -- optional : a page only some players see
-- `section` is one of the keys in SECTIONS below (a page without one is a section of its own). A section
-- shows in the sidebar once it has a page. A badge is a count of things waiting for the player ; a section
-- shows the sum of its pages' counts.
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local Hub = ns.Part("Hub")

local WINDOW = "DawnwatchHub"
-- the sidebar : 172 since 0.47.0 (160 before), for a page's name set in under its section and the count of what waits
-- beside it
local SIDEBAR, HEADER, FOOTER = 172, 110, 22
-- a section's row and a page's in the sidebar, from top to top : a page's gives way (never under PAGE_LEAST) when the
-- open section has more pages than the window is high for
local SECTION_ROW, PAGE_ROW, PAGE_LEAST = 26, 21, 15
-- what lies right of the guild's name on the band : Go To, Find, Rally for Backup, and the gaps between them
local FIND_WIDTH, GOTO_WIDTH = 170, 64
local BAND_RIGHT = 190 + 30 + FIND_WIDTH + 14 + GOTO_WIDTH + 8

-- The sidebar, top to bottom (0.47.0 ; layout C of docs\dawnwatch-layouts\sections.html, the user on 2026-12-25: "there's
-- a lot of tabs inside of the tabs ... right now its hard to find a lot of stuff", then "lets do c"). One section is open
-- at a time, its pages listed under it. `foot` keeps a section at the bottom while it is closed. `about` : what the
-- section is for, at the top of its tooltip (0.18.3). The keys are /dw words : a key whose section went away (chat,
-- board, bank) is a page's word, or one in Commands' ALIAS. `was` : names it had, for Find.
local SECTIONS = {
	{ key = "home", title = "Home", icon = "Spell_Arcane_TeleportTheramore",
		about = "The guild at a glance: the message of the day, open calls and camps, the newest posts, who is online." },
	{ key = "character", title = "Me", was = "Character", icon = "INV_Chest_Chain_05",
		about = "Your own character: easy upgrades for your level, best in slot, consumables, your wishlist and loot, attunements, your profile and the guild's uniforms." },
	{ key = "guild", title = "Guild", was = "Members Chat Board", icon = "INV_Shirt_GuildTabard_01",
		about = "The guild and its people: the roster, chat, posts and polls, news, what guildmates wear, when they are on, who is near, and the ranks." },
	{ key = "hiscores", title = "Hiscores", icon = "INV_Misc_Coin_02",
		about = "Who is best at what: kills on sight and patrol points, levelling speedruns, achievements." },
	{ key = "raids", title = "Events & Groups", was = "Events & Loot Raids & Events", icon = "INV_Misc_Head_Dragon_01",
		about = "Playing together: guild events, groups forming now, who wants help with what, and what the guild's groups looted." },
	{ key = "crafting", title = "Crafting & Bank", was = "Bank", icon = "Trade_BlackSmithing",
		about = "Who makes what, your crafting plan and requests, and the guild bank: what it holds and asking for something from it." },
	{ key = "rally", title = "War", was = "Rally", icon = "Ability_Warrior_BattleShout",
		about = "World PvP: calls for backup, enemies you saw, everyone the guild marked kill on sight, whom to avoid, camps and patrols." },
	{ key = "officers", title = "Officers", icon = "INV_Crown_01",
		about = "For officers: notices to the guild and its profile, promotions, reports to review, the guild's records, and the raid planner." },
	{ key = "recruiting", title = "Recruiting", icon = "INV_Misc_GroupNeedMore",
		about = "Bringing people in: requests to invite someone, the guild's ads, and for officers players without a guild, recruit records and interviews." },
	{ key = "settings", title = "Settings", foot = true, icon = "INV_Misc_Wrench_01",
		about = "Every switch: what you share, what you are told, the window's look, chat lines, notices, sounds, and the enemy watch." },
}

-- What each page holds, in one line : in its section's tooltip and its own tab's (0.18.3 ; the user, 2026-11-24:
-- "its not clear as to which tab achievements are under until you explore the whole interface by hand"). A page
-- may say it itself (`about` in Hub.AddTab) ; a page with neither is caught by the tests.
local ABOUT = {
	uniforms = "Five optional Crimson Dawn uniforms on your own character in 3D, with item sources.",
	forming = "Guild groups forming now, including guild listings visible in the native Group Finder.",
	bankledger = "Read-only vault balance and native transactions, when accessible.",
	home = "The guild at a glance, and a box to find who makes something.",
	patrols = "Crimson Path PvE and gold patrols, Dawn Path Overlord objectives, and completion reports.",
	muster = "Every open call for backup, who is riding to it, and how long ago.",
	watch = "Hostile players you targeted, pointed at or saw, and your kill-on-sight list.",
	roster = "Filter by role, rank or main and export the shown roster, with a card for the one you pick.",
	news = "Who joined, left, changed rank or gained a level.",
	nearby = "Guildmates who share where they are, on your zone's map.",
	profile = "Your role, what you enjoy, and which character is your main.",
	achievements = "Who has earned the most, and each achievement: masters of each profession (300), Two Masteries and level 60.",
	chat = "Guild chat. Click a name to whisper.",
	artisans = "Search a recipe or a material: who can make it, and what it takes. Show unlearned: every recipe, to plan.",
	plan = "The recipes you mean to make, what they take, and a farm list of what you lack.",
	requests = "Ask a crafter, or everyone who knows the recipe, to make something for you.",
	coverage = "Which professions the guild has, what only one crafter makes, what nobody has learned.",
	bank = "The guild bank tab by tab, slot by slot, as last read at a vault: click an item to ask for it.",
	bankstock = "Everything the guild bank holds in one list, to search; ask for an item from it.",
	bankrequests = "Ask the officers and bankers for something from the bank; they answer here. KinFolk's requests show too.",
	events = "Guild events: Going, Maybe or Not Going, with your role.",
	attunements = "Who in the guild is attuned to each raid and key, and how far along everyone is.",
	gear = "What guildmates wear, with enchants and a 3D model, their average item level, and who wears an item.",
	wishlist = "The items you want most from raids.",
	myloot = "What you looted and won in dungeons and raids, and every roll you made, with who won and everyone's rolls.",
	loothistory = "What guildmates got in dungeons and raids (rare and better) and Gargul's raid awards: by run, or by member and item.",
	activity = "When guildmates are online, by day and hour.",
	makeup = "The guild's classes, levels and roles; click a class or role to open its roster.",
	needs = "Who would like help with what, who can help, and the guild's gaps.",
	board = "Short guild posts, with the officers' notices first.",
	polls = "A question with up to four answers, one vote each.",
	camps = "Campfires and camps on the guild's map.",
	raidplanner = "Officers can build private 10-, 20- and 40-player raid lineups with reserves.",
	officers = "Who counts as an officer, the guild's profile, and notices to the guild.",
	posting = "The guild's ads: post one in General, Trade or any channel you are in with a click (officers and the ranks that may invite); officers write them and the whispers to potential and new members.",
	prospects = "Players without a guild that /who showed, zone by zone: whisper them, or give them a recruit record.",
	recruits = "A record for each recruit: notes, trial and check-ins.",
	interview = "The guild's interview questions, ready to whisper.",
	settings = "Calls, the map, other addons, the self-check.",
	sharing = "What guildmates see of you: recipes, gear, attunements, loot, levelling times, profile, location, each with a switch.",
	look = "The window: zoom, text size, the picture across the top, names, style, and the Christmas and New Year looks.",
	chatbox = "What Dawnwatch tells you in chat, by kind: each kind in a chat tab of your choice, or nowhere.",
	notices = "Calls kept quiet while you are busy (dungeons, battlegrounds, the auction house...), the bell by the minimap, reminders of requests in a capital.",
	automatic = "What Dawnwatch does without being asked, each with a switch.",
	sounds = "Each warning sound: choose it, test it, switch it off.",
	enemies = "The enemy watch: announcements, kill on sight, what is shared, TrueSpy.",
	watchwindow = "The watch window: when it shows, a click on a name targets them (or attacks), text, columns, order, size, lock.",
	places = "Where the enemy watch rests: battlegrounds, sanctuaries and neutral towns.",
	versions = "Everyone's Dawnwatch version, and the version on CurseForge (officers).",
}
local sectionOf = {}      -- section key -> { key, title, pages = { def, ... }, button, count, last = page key }
for index, section in ipairs(SECTIONS) do
	section.pages, section.order = {}, index
	sectionOf[section.key] = section
end

local pages = {}          -- page key -> def
local window, current     -- current = the page key on screen

-- The page's first size : every page is laid out for it, and since 0.18.0 laid to the page's edges as well, so
-- that it grows when the window does (the grip in its corner). The window is never made smaller than this.
Hub.PAGE_WIDTH = Config.HUB_WIDTH - 24
Hub.PAGE_HEIGHT = Config.HUB_HEIGHT - HEADER - FOOTER - 24
local PAGE_TOP = HEADER + 8
local RAIL, PAGE_LEFT = 0, SIDEBAR + 12
local MIN_WIDTH, MIN_HEIGHT = Config.HUB_WIDTH + SIDEBAR, Config.HUB_HEIGHT
local RIGHT_GAP = MIN_WIDTH - PAGE_LEFT - Hub.PAGE_WIDTH        -- from the page's right edge to the window's
local BOTTOM_GAP = MIN_HEIGHT - PAGE_TOP - Hub.PAGE_HEIGHT      -- and from its bottom edge
Hub.MIN_WIDTH, Hub.MIN_HEIGHT = MIN_WIDTH, MIN_HEIGHT

-- A frame of a page laid out for its first size : x, y its top-left corner on the page, w, h its size then.
-- `wide` : it grows to the right with the page ; `tall` : downwards. What lies right of a growing frame is
-- pinned to the page's right edge (Hub.Right), what lies below one to its bottom (Hub.Below).
function Hub.Grow(frame, page, x, y, w, h, wide, tall)
	return Kit.Stretch(frame, page, x, y, wide and (Hub.PAGE_WIDTH - x - w) or nil, tall and (Hub.PAGE_HEIGHT - y - h) or nil)
end

-- Keep a frame where it was against the page's right edge (its top as it was).
function Hub.Right(frame, page, x, y, w)
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", page, "TOPRIGHT", -(Hub.PAGE_WIDTH - x - w), -y)
	return frame
end

-- Keep a frame where it was against the page's bottom edge (its left as it was) ; `right` : and its right edge.
function Hub.Below(frame, page, x, y, h, right)
	frame:ClearAllPoints()
	local bottom = Hub.PAGE_HEIGHT - y - h
	if right then
		frame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -(Hub.PAGE_WIDTH - x - frame:GetWidth()), bottom)
	else
		frame:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, bottom)
	end
	return frame
end

-- The page's size now.
function Hub.PageSize()
	if not window then return Hub.PAGE_WIDTH, Hub.PAGE_HEIGHT end
	local wide, tall = Kit.Size(window)
	if wide <= 0 then wide, tall = MIN_WIDTH, MIN_HEIGHT end
	return math.max(Hub.PAGE_WIDTH, wide - PAGE_LEFT - RIGHT_GAP), math.max(Hub.PAGE_HEIGHT, tall - PAGE_TOP - BOTTOM_GAP)
end

function Hub.AddTab(def)
	local section = sectionOf[def.section or def.key]
	if not section then
		-- a page nobody placed gets a section of its own, above Settings
		section = { key = def.section or def.key, title = def.title, pages = {}, order = #SECTIONS }
		table.insert(SECTIONS, #SECTIONS, section)
		sectionOf[section.key] = section
	end
	def.sectionKey = section.key
	pages[def.key] = def
	table.insert(section.pages, def)
	table.sort(section.pages, function(a, b) return (a.order or 0) < (b.order or 0) end)
end

-- What a page holds, in one line ("" : nothing written for it).
function Hub.About(key)
	local def = pages[key]
	return def and def.about or ABOUT[key] or ""
end

-- A section's tooltip : what it is for, then each page the player may see with what it holds (its count of
-- things waiting), then what a click does.
local Seen, Count
local function SectionTip(section)
	local lines = { section.about or "" }
	local shown = {}
	for _, def in ipairs(section.pages) do
		if Seen(def) then shown[#shown + 1] = def end
	end
	if #shown > 1 then
		lines[#lines + 1] = ""
		for _, def in ipairs(shown) do
			local count = Count(def)
			lines[#lines + 1] = "|cfff0cf75" .. def.title .. (count > 0 and (" (" .. count .. ")") or "") .. ":|r  " .. Hub.About(def.key)
		end
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = { #shown > 1 and "Click: open it.  Right-click: go straight to one of its pages." or ("Click: open it.  /dw " .. (shown[1] and shown[1].key or section.key)), "dim" }
	return lines
end

-- A page's tooltip in the sidebar : what the page holds, its name before 0.28.0 when it had another (`was` in Hub.AddTab), and its word.
local function PageTip(def)
	local lines = { Hub.About(def.key) }
	if def.was then lines[#lines + 1] = { "Called " .. def.was .. " before Dawnwatch " .. (def.wasIn or "0.28.0") .. ".", "dim" } end
	lines[#lines + 1] = ""
	lines[#lines + 1] = { "/dw " .. def.key .. "   Right-click: the pages here, as a menu.", "dim" }
	return lines
end

-- Find (0.28.0) : the pages the player may see that answer to every word typed, the best first. A word counts most
-- at the start of the page's name, then inside it, then in its old name, its /dw words (its key and Commands'
-- ALIAS), its section's name, and last in what the page holds (Hub.About) : "enchant" finds Gear, "dkp" Points,
-- "muster" Calls. Returns { { key, title, section = section title }, ... }, at most `limit` (8).
local function Spaced(text)
	return " " .. U.Fold(text):gsub("[^%w']", " ") .. " "
end

function Hub.Find(text, limit)
	local words = {}
	for word in U.Fold(text):gmatch("[%w']+") do words[#words + 1] = word end
	if #words == 0 or #table.concat(words) < 2 then return {} end
	local alias = ns.Commands and ns.Commands.ALIAS or {}
	local hits = {}
	local rank = 0
	for _, section in ipairs(SECTIONS) do
		for _, def in ipairs(section.pages) do
			rank = rank + 1
			if Seen(def) then
				local name, was, other = Spaced(def.title), Spaced(def.was or ""), Spaced(def.key .. " " .. (def.was or ""))
				for word, target in pairs(alias) do
					if target == def.key then other = other .. word .. " " end
				end
				-- a section's old name too (0.40.0 : Raids & Events, now Events & Loot)
				local place, about = Spaced(section.title .. " " .. (section.was or "")), Spaced(Hub.About(def.key))
				local score = 0
				for _, word in ipairs(words) do
					local at = " " .. word
					local best = (name:sub(1, #at) == at and 100) or (name:find(at, 1, true) and 80) or (name:find(word, 1, true) and 50)
						or (other:find(at, 1, true) and 45) or (place:find(at, 1, true) and 30) or (about:find(at, 1, true) and 20) or 0
					if best == 0 then
						score = nil
						break
					end
					score = score + best
				end
				-- the page's very name, typed whole, before the pages whose names only begin with it (gear : Gear, then Gear Guide)
				-- and first of all one whose old name it is : who types it knew the page by it (0.47.0 : gear, Guild Gear)
				if score and name == Spaced(text) then score = score + 50 end
				if score and was == Spaced(text) then score = score + 100 end
				if score then hits[#hits + 1] = { key = def.key, title = def.title, section = section.title, score = score, rank = rank } end
			end
		end
	end
	table.sort(hits, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.rank < b.rank
	end)
	for index = #hits, (limit or 8) + 1, -1 do hits[index] = nil end
	return hits
end

local function SavePlace()
	if not window then return end
	local x, y = window:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local scale = window:GetScale()
	if not (Compat.Plain(x) and Compat.Plain(y) and Compat.Plain(ux) and Compat.Plain(uy)) then return end
	Store.db.hub.x, Store.db.hub.y = x * scale - ux, y * scale - uy
end

-- The screen's size in the units the window is placed in (UIParent's) : 768 / the UI scale high, and as wide as the
-- screen's shape makes it. nil when the client will not say.
local function Screen()
	local wide, tall = Kit.Size(UIParent)
	if wide <= 0 or tall <= 0 then return nil end
	return wide, tall
end

-- The zoom the player chose, and the one the window is shown at : never so large that the window leaves the
-- screen. The window's own size comes first : one made bigger on a large screen is made smaller again (down to
-- its first size) before the zoom gives way.
function Hub.Fit()
	local chosen = U.Clamp(tonumber(Store.Setting("scale")) or 1, 0.5, 2)
	local wide = U.Clamp(tonumber(Store.db.hub.w) or MIN_WIDTH, MIN_WIDTH, 4000)
	local tall = U.Clamp(tonumber(Store.db.hub.h) or MIN_HEIGHT, MIN_HEIGHT, 3000)
	local screenWide, screenTall = Screen()
	local scale = chosen
	if screenWide then
		wide = math.min(wide, math.max(MIN_WIDTH, screenWide / chosen))
		tall = math.min(tall, math.max(MIN_HEIGHT, screenTall / chosen))
		scale = math.min(chosen, screenWide / wide, screenTall / tall)
	end
	return chosen, scale, wide, tall, screenWide, screenTall
end

local function Place()
	local chosen, scale, wide, tall, screenWide, screenTall = Hub.Fit()
	Hub.fitted = scale < chosen - 0.001 and scale or nil
	window:SetScale(scale)
	window:SetSize(wide, tall)
	if window.SetResizeBounds then
		window:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, screenWide and math.max(MIN_WIDTH, screenWide / scale) or 4000,
			screenTall and math.max(MIN_HEIGHT, screenTall / scale) or 3000)
	end
	window:ClearAllPoints()
	local x, y = tonumber(Store.db.hub.x), tonumber(Store.db.hub.y)
	if x and y then
		window:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
	else
		window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

-- The grip was let go : the window's new size is kept (and where it now stands).
local function SaveSize()
	if not window then return end
	local wide, tall = Kit.Size(window)
	if wide > 0 and tall > 0 then
		Store.db.hub.w, Store.db.hub.h = math.floor(math.max(MIN_WIDTH, wide) + 0.5), math.floor(math.max(MIN_HEIGHT, tall) + 0.5)
	end
	SavePlace()
	Place()
end

-- Ctrl and the mouse wheel on the grip : the zoom a step up or down, as on the Look page.
local function Zoom(step)
	local now = U.Clamp(tonumber(Store.Setting("scale")) or 1, 0.5, 2)
	local new = U.Clamp(math.floor((now + (step > 0 and 0.05 or -0.05)) * 100 + 0.5) / 100, 0.6, 1.6)
	if new ~= now then Store.Set("scale", new) end
end

-- Size, zoom and place back to how they started.
function Hub.ResetWindow()
	Store.db.hub.x, Store.db.hub.y, Store.db.hub.w, Store.db.hub.h = nil, nil, nil, nil
	if Store.Setting("scale") ~= 1 then Store.Set("scale", 1.0) end
	if window then Place() end
end

-- The names over the band : the player's own for this guild when they gave some (Settings, Look), else the
-- guild's name, and for the guild Dawnwatch was made for its garrison's. Kept per guild, so that a character
-- in another guild does not wear them. Returns the name (nil : no guild, none given) and the place ("" : none).
local function NamesKept()
	local all = Store.Setting("bannerNames")
	if type(all) ~= "table" then all = {} end
	return all, ns.Guild() or ""
end

function Hub.Names()
	local guild = ns.Guild()
	local all, key = NamesKept()
	local own = type(all[key]) == "table" and all[key] or {}
	local name = type(own.name) == "string" and own.name ~= "" and own.name or guild
	local place = type(own.place) == "string" and own.place or (guild == Config.GUILD_NAME and Config.GARRISON or "")
	return name, place
end

-- The names by default (what Hub.Names gives when the player gave none).
function Hub.DefaultNames()
	local guild = ns.Guild()
	return guild, guild == Config.GUILD_NAME and Config.GARRISON or ""
end

-- field : "name" or "place". A text that is the default, or nil, goes back to the default ; a place of "" is
-- none at all.
function Hub.SetName(field, text)
	local all, key = NamesKept()
	local own = type(all[key]) == "table" and all[key] or {}
	local name, place = Hub.DefaultNames()
	text = text ~= nil and U.Clean(text, 40) or nil
	if field == "name" then
		own.name = (text ~= nil and text ~= "" and text ~= name) and text or nil
	else
		own.place = (text ~= nil and text ~= place) and text or nil
	end
	all[key] = next(own) and own or nil
	Store.Set("bannerNames", all)
end

local function Under()
	local name, place = Hub.Names()
	if not name then return "No guild" end
	return place ~= "" and (name .. "  -  " .. place) or name
end

-- The player's own picture as the game is to find it : a game file's number, a path from Interface\, a folder
-- and file within Interface\AddOns\, or a file name alone in Config.BANNER_FOLDER. nil when none is given.
function Hub.BannerFile()
	local text = U.Trim(Store.Setting("bannerFile") or ""):gsub("/", "\\")
	if text == "" then return nil end
	if text:find("^%d+$") then return tonumber(text) end
	if U.Fold(text):find("^interface\\") then return text end
	if text:find("\\", 1, true) then return "Interface\\AddOns\\" .. text end
	return Config.BANNER_FOLDER .. text
end

-- The band's picture as chosen, laid over the band. Shown at its own size where it is Dawnwatch's ; the player's
-- own is fitted by the shape they gave it : as wide as the band, and the part of it they chose shown.
local function Dress()
	if not window then return end
	local dawn, w, h = window.banner, window.bandWidth, window.bandHeight
	local art = Store.Setting("bannerArt")
	local shift = U.Clamp(tonumber(Store.Setting("bannerShift")) or 0.5, 0, 1)
	dawn:ClearAllPoints()
	dawn:Show()
	window.bannerLost = nil
	local function Ours()
		dawn:SetAllPoints(window.header)
		if dawn:SetTexture(Kit.MEDIA .. "banner") == false or not dawn:GetTexture() then return false end
		if w <= 1024 then
			-- at its own size : as much of its width as the band has, and its rows the player chose
			local top = shift * (128 - h)
			dawn:SetTexCoord(0, w / 1024, top / 128, math.min(1, (top + h) / 128))
		else
			-- a window made wider than the picture : all of its width, drawn larger, and the rows that then fit
			local part = math.min(1, (h / w) * 1024 / 128)
			local top = shift * (1 - part)
			dawn:SetTexCoord(0, 1, top, top + part)
		end
		return true
	end
	local function Sun()
		-- the crimson sunrise of old, at its own size by the crest
		dawn:ClearAllPoints()
		dawn:SetTexture(Kit.MEDIA .. "header")
		dawn:SetPoint("TOPLEFT", window.header, "TOPLEFT", 0, 0)
		dawn:SetSize(512, h)
		local top = shift * (128 - h)
		dawn:SetTexCoord(0, 1, top / 128, math.min(1, (top + h) / 128))
	end
	if art == "plain" then
		dawn:Hide()
	elseif art == "sun" then
		Sun()
	elseif art == "own" or (art == "dawn" and Kit.classTheme) then
		local themed = art == "dawn"
		local file = themed and (Kit.MEDIA .. "banner_" .. Kit.classTheme:lower() .. ".tga") or Hub.BannerFile()
		if not file or dawn:SetTexture(file) == false or not dawn:GetTexture() then
			window.bannerLost = file or ""
			if not Ours() then Sun() end
		else
			dawn:SetAllPoints(window.header)
			local shape, band = themed and 8 or (tonumber(Store.Setting("bannerShape")) or 8), w / h
			if shape <= 0 then
				dawn:SetTexCoord(0, 1, 0, 1)
			elseif shape < band then
				-- taller than the band : all of its width, and the chosen part of its height
				local part = shape / band
				local top = shift * (1 - part)
				dawn:SetTexCoord(0, 1, top, top + part)
			else
				local part = band / shape
				dawn:SetTexCoord((1 - part) / 2, (1 + part) / 2, 0, 1)
			end
		end
	elseif not Ours() then
		-- an image added while the game runs is not found until it is started again : the band of old stands in
		Sun()
	end
	local shade = 1 - U.Clamp(tonumber(Store.Setting("bannerShade")) or 0, 0, 0.8)
	dawn:SetVertexColor(shade, shade, shade, 1)
	window.under:SetText(Under())
end

-- What the band shows, in words (the Look page and /dw diag).
function Hub.BannerState()
	local art = Store.Setting("bannerArt")
	if art == "dawn" and Kit.classTheme then
		local theme = Config.CLASS_THEME_BY_STYLE[Kit.classTheme:lower()]
		return window and window.bannerLost and (theme[2] .. " picture unavailable. Showing Theramore.") or (theme[2] .. " theme picture.")
	end
	if art == "own" then
		local file = Hub.BannerFile()
		if not file then return "Your own picture: no file given yet, so Theramore at dawn shows." end
		if window and window.bannerLost then
			return "Your own picture: the game did not find " .. tostring(file) .. ". A file put there while the game runs is found only after the game is started again."
		end
		return "Your own picture: " .. tostring(file) .. (window and " is shown." or ".")
	end
	return ({ dawn = "Theramore at dawn.", sun = "The crimson sunrise.", plain = "No picture." })[art] or "Theramore at dawn."
end

local function Footer()
	if not window then return end
	window.under:SetText(Under())
	local Comms = ns.Comms
	local text, colour
	if not ns.Guild() then
		text, colour = "You are not in a guild: Dawnwatch has nobody to talk to.", "warn"
	elseif not Comms.registered then
		text, colour = "The game refused Dawnwatch's message prefix: nothing can be sent.", "bad"
	elseif Comms.held then
		text, colour = "The game is holding guild messages back right now. " .. Comms.Waiting() .. " waiting; they go out by themselves.", "warn"
	elseif Comms.reach then
		text, colour = "Guild link: " .. Comms.reach.by .. " heard you " .. U.Since(ns.Now() - Comms.reach.at) .. ".", "dim"
	else
		text, colour = "Guild link: nobody has answered yet this session.", "dim"
	end
	window.footer:SetText(text)
	Kit.Colour(window.footer, colour)
	-- Add Member : for everyone in a guild ; it says when guildmates are waiting for the player to invite someone
	if window.inviteHow then window.inviteHow:SetShown(ns.Guild() ~= nil) end
	if window.addMember and ns.Invites then
		window.addMember:SetShown(ns.Guild() ~= nil and Config.CLICK_INVITE == true)
		local waiting = ns.Invites.Waiting()
		window.addMember:SetLabel(waiting > 0 and ("Add Member (" .. waiting .. ")") or "Add Member")
	end
end

Seen = function(def)
	return def.visible == nil or (def.visible() and true or false)
end

-- Does a section have a page the player may see, and how many ?
local function Several(section)
	local several = 0
	for _, def in ipairs(section.pages) do
		if Seen(def) then several = several + 1 end
	end
	return several
end

-- A page's row under its section's name, made when it is first shown.
local function PageRow(def)
	if def.button then return def.button end
	local row = Kit.Nav(window.side, def.title, window.side:GetWidth() - 22, 20)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then return Hub.Index(def.sectionKey) end
		Hub.Open(def.key)
	end)
	Kit.Tip(row, def.title, function() return PageTip(def) end)
	def.count = Kit.Text(row, 11, "goldHi", "RIGHT")
	def.count:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.dwLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0) -- a name longer than the row (large letters) ends in dots
	row.dwLabel:SetWordWrap(false)
	def.button = row
	return row
end

-- The sidebar : a section shows when one of its pages does ; the open one's pages stand under it (0.47.0), when it
-- has more than one. Settings stays at the foot until it is the open one.
local function Layout()
	local here = current and pages[current] and pages[current].sectionKey
	local shown, open = 0, 0
	for _, section in ipairs(SECTIONS) do
		if section.button then
			local several = Several(section)
			section.button:SetShown(several > 0)
			section.open = section.key == here and several > 1
			if several > 0 then shown = shown + 1 end
			if section.open then open = several end
		end
		for _, def in ipairs(section.pages) do
			if def.button and not (section.open and Seen(def)) then def.button:Hide() end
		end
	end
	local _, tall = Kit.Size(window.side)
	local step = PAGE_ROW
	if open > 0 and tall > 0 then step = U.Clamp((tall - 14 - shown * SECTION_ROW) / open, PAGE_LEAST, PAGE_ROW) end
	local down = 6
	for _, section in ipairs(SECTIONS) do
		if section.button and section.button:IsShown() then
			section.button:ClearAllPoints()
			if section.foot and not section.open then
				section.button:SetPoint("BOTTOMLEFT", window.side, "BOTTOMLEFT", 4, 6)
			else
				section.button:SetPoint("TOPLEFT", window.side, "TOPLEFT", 4, -down)
				down = down + SECTION_ROW
			end
			-- the page's own row carries the mark when there is one
			section.button:SetStyle(section.key == here and not section.open and "crimson" or "plain")
			if section.open then
				for _, def in ipairs(section.pages) do
					if Seen(def) then
						local row = PageRow(def)
						row:SetHeight(step - 1)
						row:ClearAllPoints()
						row:SetPoint("TOPLEFT", window.side, "TOPLEFT", 18, -down)
						row:SetStyle(def.key == current and "crimson" or "plain")
						row:Show()
						down = down + step
					end
				end
				down = down + 2
			end
		end
	end
end

Count = function(def)
	local badge = def.badge and def.badge() or nil
	return tonumber(badge) or 0
end

-- What waits, as a number : beside each page of the open section, and beside a closed section for all of its pages.
local function Badges()
	for _, section in ipairs(SECTIONS) do
		if section.button then
			local total = 0
			for _, def in ipairs(section.pages) do
				local count = Seen(def) and Count(def) or 0
				total = total + count
				if def.count then def.count:SetText(count > 0 and tostring(count) or "") end
			end
			section.count:SetText(total > 0 and not section.open and tostring(total) or "")
		end
	end
end

local Select

local function Draw()
	if not window or not window:IsShown() then return end
	local def = pages[current]
	if def and not Seen(def) then return Select(nil) end -- the page on screen is no longer the player's to see
	Layout()
	if def and def.refresh then ns.Safely(def.refresh, def.page) end
	Badges()
	Footer()
	local mine = ns.Rally.Mine()
	window.rally:SetLabel(mine and "Update Your Call" or "Rally for Backup")
end

-- `asSection` : the key is a section's, whatever page may share its name (a click in the sidebar). Without it a
-- key that names a page opens that page : until 0.10.2 the tab of a page named like its section (Settings,
-- Board) led back to the section's last page, so there was no way from Automatic back to Settings.
Select = function(key, asSection)
	local section = key and (asSection or not pages[key]) and sectionOf[key]
	if section and #section.pages > 0 then
		-- a section : the page of it last looked at, or the first the player may see
		local last = pages[section.last or ""]
		key = nil
		if last and Seen(last) then
			key = last.key
		else
			for _, def in ipairs(section.pages) do
				if Seen(def) then
					key = def.key
					break
				end
			end
		end
	end
	if not key or not pages[key] or not Seen(pages[key]) then
		for _, first in ipairs(SECTIONS) do
			for _, def in ipairs(first.pages) do
				if Seen(def) then
					key = def.key
					break
				end
			end
			if key and pages[key] and Seen(pages[key]) then break end
		end
	end
	local def = pages[key]
	section = sectionOf[def.sectionKey]
	section.last, current = key, key
	Store.Set("lastTab", key)
	for _, other in pairs(pages) do
		if other == def and not other.page then
			other.page = CreateFrame("Frame", nil, window)
			other.page.dwPage = other.key -- (the sketches check that nothing runs off a page)
			if window.paper then
				other.page.dwGround = "paper"
				other.page:SetFrameLevel(window.paper:GetFrameLevel() + 2)
			elseif window.dwHallBorder then
				other.page:SetFrameLevel(window.dwHallBorder:GetFrameLevel() + 1)
			end
			other.page:SetSize(Hub.PAGE_WIDTH, Hub.PAGE_HEIGHT)
			other.page:SetPoint("TOPLEFT", window, "TOPLEFT", PAGE_LEFT, -PAGE_TOP)
			other.page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -RIGHT_GAP, BOTTOM_GAP)
			ns.Safely(other.build, other.page)
		end
		if other.page then other.page:SetShown(other == def) end
	end
	Layout()
	Kit.CloseMenu()
	if window.found then window.found:Hide() end
	Draw()
end

-- The list under the Find box : the pages found for what is typed in it, the first to be opened by Enter.
local function Found(text)
	local list = window.found
	local hits = Hub.Find(text)
	list.hits = hits
	if not tostring(text or ""):find("%S") then return list:Hide() end
	local rows = math.max(1, #hits)
	for index = 1, rows do
		local row = list.rows[index]
		if not row then
			row = Kit.Nav(list, "", FIND_WIDTH + 130 - 8, 20)
			row:SetScript("OnClick", function(self)
				if not self.dwKey then return end
				window.find:SetText("")
				window.find:ClearFocus()
				list:Hide()
				Hub.Open(self.dwKey)
			end)
			list.rows[index] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4 - (index - 1) * 20)
		local hit = hits[index]
		row.dwKey = hit and hit.key or nil
		row.dwLabel:SetText(hit and (hit.title .. "  |cff9d8c70" .. hit.section .. "|r") or "No page has that in its name or what it holds.")
		row.dwSays = hit and ("find: " .. hit.title) or "find: nothing"
		row.dwStyle = index == 1 and hit and "crimson" or "plain"
		row:SetOn(hit ~= nil)
		row:Show()
	end
	for index = rows + 1, #list.rows do list.rows[index]:Hide() end
	list:SetHeight(8 + rows * 20)
	list:Show()
end

local function Build()
	-- Give the banners their own gutters, not space already used by buttons or pages.
	local hall = ns.Heraldry and Store.Setting("heraldry") == true
	RAIL = hall and ns.Heraldry.RAIL or 0
	PAGE_LEFT, MIN_WIDTH = RAIL + SIDEBAR + 12, Config.HUB_WIDTH + SIDEBAR + 2 * RAIL
	RIGHT_GAP = MIN_WIDTH - PAGE_LEFT - Hub.PAGE_WIDTH
	Hub.MIN_WIDTH = MIN_WIDTH
	window = Kit.Window(WINDOW, MIN_WIDTH, MIN_HEIGHT, "Dawnwatch", true, SavePlace)
	window:SetFrameStrata("HIGH")
	window:SetFrameLevel(10)
	window:SetToplevel(true)
	window:Hide()
	local top, inset = window.dwTop, window.dwInset
	Kit.Tip(window.dwClose, "Close", "Escape closes the window too. /dw opens it again.")

	-- the band under the title bar : Theramore at dawn behind the guild's name (Media\banner, painted for
	-- Dawnwatch by tools\dawnwatch_banner.py), and the thing people open the window for.
	local header = CreateFrame("Frame", nil, window)
	header:SetPoint("TOPLEFT", window, "TOPLEFT", inset, -top)
	header:SetPoint("TOPRIGHT", window, "TOPRIGHT", -inset + 2, -top)
	header:SetHeight(HEADER - top)
	Kit.Fill(header, { 0.06, 0.02, 0.03, 1 })
	-- the picture is the player's to choose (Settings, Look) : Dress() lays it over the band
	local dawn = header:CreateTexture(nil, "BACKGROUND", nil, 1) -- under the frame's own corner piece, which is of this level
	window.header, window.banner = header, dawn
	window.bandWidth, window.bandHeight = MIN_WIDTH - 2 * inset + 2, HEADER - top
	-- Crimson Hall's shade on the band ; the guild's crest stays in the round portrait in the corner (0.39.1)
	if hall then ns.Heraldry.Header(header) end
	local titleSize = hall and 17 or 19
	local under = Kit.Title(Kit.Text(header, titleSize, "goldHi", "LEFT"), titleSize)
	local left = window.dwNative and 66 or 12
	under:SetPoint("LEFT", header, "LEFT", left, window.dwNative and -6 or 0)
	window.bandRight = BAND_RIGHT + (hall and 32 or 0)
	under:SetWidth(window.bandWidth - left - window.bandRight) -- up to Go To, Find and Rally for Backup
	window.under, window.underLeft = under, left
	Dress()
	local line = header:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
	line:SetHeight(1)
	Kit.Paint(line, C.gold)

	window.rally = Kit.Button(header, "Rally for Backup", 190, 32, "gold")
	window.rally:SetPoint("RIGHT", header, "RIGHT", hall and -44 or -12, 0)
	window.rally:SetScript("OnClick", function() ns.RallyDraft.Open() end)
	Kit.Tip(window.rally, "Rally for backup", "Call the guild to where you are, or to where you fell. Nothing is sent until you confirm.  /dw rally")

	-- Find (0.28.0) : any page by its name, its old name or what it holds ; Enter opens the first found
	local find = Kit.Edit(header, FIND_WIDTH, 22, "hub-search", "Find a page", 40)
	find:SetPoint("RIGHT", window.rally, "LEFT", -14, 0)
	find.dwOnChange = function(text) Found(text) end
	find.dwOnEnter = function()
		local first = window.found.hits and window.found.hits[1]
		find:SetText("")
		window.found:Hide()
		if first then Hub.Open(first.key) end
	end
	find:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
		window.found:Hide()
	end)
	Kit.Tip(find, "Find a page", { "Type a page's name, its name before 0.28.0, or what you are after: enchants, reserves, DKP, recipes.",
		"", { "Enter: open the first page found.  Escape: empty the box.  /dw find <words>", "dim" } })
	window.find = find
	local found = Kit.Panel(window, C.bg, C.gold)
	found:SetFrameStrata("DIALOG")
	found:SetSize(FIND_WIDTH + 130, 28)
	found:SetPoint("TOPRIGHT", find, "BOTTOMRIGHT", 0, -4)
	found:EnableMouse(true)
	found.rows = {}
	found:Hide()
	-- a click anywhere but on the list or the box closes it
	found:RegisterEvent("GLOBAL_MOUSE_DOWN")
	found:SetScript("OnEvent", function(self)
		if self:IsShown() and not self:IsMouseOver() and not find:IsMouseOver() then self:Hide() end
	end)
	window.found = found

	-- Go To : the menu of every section and page that a right click on the window opens, where it can be seen
	local goTo = Kit.Button(header, "Go To", GOTO_WIDTH, 22, "plain")
	goTo:SetPoint("RIGHT", find, "LEFT", -8, 0)
	goTo:SetScript("OnClick", function() Hub.Index() end)
	Kit.Tip(goTo, "Go to", "Every section and page, as a menu. A right click anywhere on the window opens it too.")
	window.goTo = goTo

	-- the sidebar : a well with one line per section that has a page
	local side = Kit.Well(window)
	if rawget(side, "Bg") then side.Bg:SetVertexColor(0.38, 0.24, 0.24, 1) end -- darker than other wells, as the page is light
	side:SetPoint("TOPLEFT", window, "TOPLEFT", RAIL + inset + 2, -(HEADER + 5))
	side:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", RAIL + inset + 2, inset + 2)
	side:SetWidth(SIDEBAR - inset - 6)
	window.side = side
	for _, section in ipairs(SECTIONS) do
		if #section.pages > 0 then
			local button = Kit.Nav(side, section.title, SIDEBAR - inset - 14, SECTION_ROW - 1, section.icon and ("Interface\\Icons\\" .. section.icon))
			button:SetPoint("TOPLEFT", side, "TOPLEFT", 4, -6) -- Layout() puts it in its place
			button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			button:SetScript("OnClick", function(_, mouse)
				if mouse == "RightButton" then return Hub.Index(section.key) end
				Hub.Open(section.key, true)
			end)
			Kit.Tip(button, section.title, function() return SectionTip(section) end)
			section.button = button
			section.count = Kit.Text(button, 12, "goldHi", "RIGHT")
			section.count:SetPoint("RIGHT", button, "RIGHT", -8, 0)
			section.count:SetWidth(30)
		end
	end
	-- the parchment the pages lie on, as large as the window makes the page
	if Kit.Paper() then
		local paper = CreateFrame("Frame", nil, window)
		paper:SetPoint("TOPLEFT", window, "TOPLEFT", PAGE_LEFT - 8, -(PAGE_TOP - 6))
		paper:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -(RIGHT_GAP - 6), BOTTOM_GAP - 6)
		paper:SetFrameLevel(window:GetFrameLevel() + 1)
		Kit.PaperGround(paper)
		window.paper = paper
	end

	if hall then ns.Heraldry.Frame(window, PAGE_TOP, PAGE_LEFT, RIGHT_GAP, BOTTOM_GAP, window.paper ~= nil) end

	-- Add Member (0.25.1 ; the user : "an add member button thats easily visible to all members on the bottom right of
	-- the window") : for everyone in a guild, left of the grip. Right click : the invite requests.
	local add = Kit.Button(window, "Add Member", 124, 24, "gold")
	add:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -24, 5)
	add:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	add:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then return Hub.Open("invites") end
		ns.InviteDialog.Open()
	end)
	Kit.Tip(add, "Add a member", function() return ns.Invites.Tip() end)
	window.addMember = add
	-- 0.43.1 : while Add Member is off (Config.CLICK_INVITE), what to type in its place
	local how
	if not Config.CLICK_INVITE then
		add:Hide()
		how = Kit.Text(window, 11, "gold", "RIGHT")
		how:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -26, 10)
		how:SetText("To invite: type /ginvite Name in chat")
		window.inviteHow = how
		local tip = CreateFrame("Frame", nil, window)
		tip:SetPoint("TOPLEFT", how, "TOPLEFT", 0, 2)
		tip:SetPoint("BOTTOMRIGHT", how, "BOTTOMRIGHT", 0, -2)
		Kit.Tip(tip, "Adding a member", function() return { ns.InviteDialog.HowTo(), { "The Add Member button is off for now: the game refused its invite.", "dim" } } end)
	end

	window.footer = Kit.Text(window, 11, "dim")
	window.footer:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAGE_LEFT, 8)
	window.footer:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -(RIGHT_GAP + 250), 8)
	local version = Kit.Text(window, 11, "off", "RIGHT")
	version:SetPoint("RIGHT", how or add, "LEFT", -10, how and 0 or -1)
	version:SetText("Dawnwatch " .. ns.VERSION)

	window:SetScript("OnShow", function() Draw() end)
	-- a right click anywhere on the window that is not a line or a button : every section
	window:SetScript("OnMouseUp", function(_, mouse) if mouse == "RightButton" then Hub.Index() end end)
	window:SetScript("OnHide", function()
		Kit.CloseMenu()
		window.found:Hide()
	end)
	-- the grip in the corner : bigger or smaller, down to the size every page was laid out for ; the band and
	-- what is laid to the page's edges follow
	Kit.Grip(window, SaveSize, Zoom)
	window:SetScript("OnSizeChanged", function()
		local wide = Kit.Size(window)
		if wide <= 0 then return end
		window.bandWidth = wide - 2 * inset + 2
		window.under:SetWidth(math.max(60, window.bandWidth - window.underLeft - window.bandRight))
		Dress()
		Layout() -- the open section's pages fit the new height
	end)
	Hub.look = (window.dwNative and "the game's own frame" or "plain") .. (window.paper and ", pages on parchment" or "")
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end -- Escape closes it
	Layout()
	Place()
	-- in December, the Christmas look, then the New Year's (UI\Christmas.lua) : hooked last, after the window's own scripts are set
	if ns.Christmas then ns.Christmas.Attach(window) end
end

-- A menu of where to go : a section's pages ; with no key, every section, and the pages of the one on screen.
function Hub.Index(sectionKey)
	local entries = {}
	local function Pages(section, indent)
		for _, def in ipairs(section.pages) do
			if Seen(def) then
				local count = Count(def)
				entries[#entries + 1] = { text = def.title .. (count > 0 and ("  (" .. count .. ")") or ""), indent = indent,
					checked = def.key == current, func = function() Hub.Open(def.key) end }
			end
		end
	end
	local section = sectionKey and sectionOf[sectionKey]
	if section then
		Pages(section)
		return Kit.Menu(section.title, entries)
	end
	local here = current and pages[current] and pages[current].sectionKey
	for _, other in ipairs(SECTIONS) do
		local seen, total = 0, 0
		for _, def in ipairs(other.pages) do
			if Seen(def) then seen, total = seen + 1, total + Count(def) end
		end
		if seen > 0 then
			entries[#entries + 1] = { text = other.title .. (total > 0 and ("  (" .. total .. ")") or ""), checked = other.key == here,
				func = function() Hub.Open(other.key, true) end }
			if other.key == here and seen > 1 then Pages(other, true) end
		end
	end
	return Kit.Menu("Go to", entries)
end

-- /dw find <words> : the window open, with the words in its Find box and the pages found under it.
function Hub.Search(text)
	Hub.Open()
	text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	window.find:SetText(text)
	if text == "" then window.find:SetFocus() else Found(text) end
end
-- a line of a list that offers nothing : where to go from here
Kit.Index = function()
	return Hub.Index(current and pages[current] and pages[current].sectionKey or nil)
end

-- Open the hub on a page or a section (by key), or on the page last used.
function Hub.Open(key, asSection)
	if not window then Build() end
	Select(key or current or Store.Setting("lastTab"), asSection)
	window:Show()
	Draw()
end

function Hub.Close()
	if window then window:Hide() end
end

function Hub.IsOpen()
	return window ~= nil and window:IsShown()
end

function Hub.Toggle()
	if Hub.IsOpen() then Hub.Close() else Hub.Open() end
end

-- The key of the page on screen, and of its section.
function Hub.Current()
	return current, current and pages[current].sectionKey or nil
end

-- Every page, in the sidebar's order : { { key, title, section, seen }, ... } (seen : the player may see it).
function Hub.Keys()
	local out = {}
	for _, section in ipairs(SECTIONS) do
		for _, def in ipairs(section.pages) do out[#out + 1] = { key = def.key, title = def.title, section = section.key, seen = Seen(def) } end
	end
	return out
end

-- Is there a page or section of that name the player may see ? For /dw <word>.
function Hub.Has(key)
	if pages[key] then return Seen(pages[key]) end
	local section = sectionOf[key]
	if not section then return false end
	for _, def in ipairs(section.pages) do
		if Seen(def) then return true end
	end
	return false
end

-- Draw the page again if it is the one on screen (or whatever is on screen when no key is given).
function Hub.Refresh(key)
	if Hub.IsOpen() and (key == nil or key == current) then
		Draw()
	elseif Hub.IsOpen() then
		Badges()
		Footer()
	end
end

function Hub.Login()
	Kit.SetTextSize(Store.Setting("textSize"))
	ns.Listen("SETTING_CHANGED", function(key, value)
		if key == "scale" and window then
			Place()
			Hub.Refresh()
		end
		if type(key) == "string" and key:find("^banner%u") then Dress() end
		if key == "textSize" and Kit.SetTextSize(value) then
			ns.Fire("TEXT_SIZE_CHANGED")
			Hub.Refresh()
		end
	end)
	-- another screen, another UI scale : the window is fitted again, so it never leaves the screen
	for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
		ns.OnEvent(event, function()
			if not window then return end
			Place()
			Hub.Refresh()
		end)
	end
	ns.Listen("GUILD_CHANGED", function() Dress() end)
	ns.Listen("OPEN_TAB", function(key) Hub.Open(key) end)
	for _, signal in ipairs({ "COMMS_HELD", "COMMS_REACH", "READY", "GUILD_CHANGED" }) do
		ns.Listen(signal, function() if Hub.IsOpen() then Footer() end end)
	end
	-- ages and countdowns move on while the window is open
	ns.Every(1, function()
		if not Hub.IsOpen() then return end
		local def = pages[current]
		if def and def.tick then ns.Safely(def.tick, def.page) end
	end)
	ns.Every(15, function()
		if Hub.IsOpen() then
			Badges()
			Footer()
		end
	end)
end
