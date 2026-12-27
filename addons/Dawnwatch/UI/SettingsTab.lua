-- Dawnwatch: the Settings tab. Every switch in one place ; each says what it does when pointed at.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store
local C = Kit.C

local page
local checks, choices = {}, {}

local function Draw()
	for key, check in pairs(checks) do check:Set(Store.Setting(key)) end
	for key, choice in pairs(choices) do choice:Set(Store.Setting(key)) end
end

local function Build(frame)
	page = frame
	local width = ns.Hub.PAGE_WIDTH
	local column, y = 0, 0

	local function Heading(text)
		local heading = Kit.Heading(page, text)
		heading:SetPoint("TOPLEFT", page, "TOPLEFT", column, y)
		y = y - 20
	end
	local function Check(key, label, tip)
		local check = Kit.Check(page, label, function(value) Store.Set(key, value) end)
		check:SetPoint("TOPLEFT", page, "TOPLEFT", column, y)
		Kit.Tip(check, label, tip)
		checks[key] = check
		y = y - 24
	end
	local function Choice(key, label, options, tip)
		local text = Kit.Text(page, 12, "text")
		text:SetPoint("TOPLEFT", page, "TOPLEFT", column, y - 4)
		text:SetText(label)
		local choice = Kit.Choice(page, 190, options, function(value) Store.Set(key, value) end)
		choice:SetPoint("TOPLEFT", page, "TOPLEFT", column + 170, y)
		Kit.Tip(choice, label, tip)
		choices[key] = choice
		y = y - 28
	end

	Heading("When a guildmate calls for backup")
	Check("banner", "Show the banner", "The banner at the top of the screen with Show on Map and Ride to Aid.")
	Check("sound", "Play the sound", "The warning sound of an incoming call, and the small sounds when someone rides to your own call.")
	Check("chatLine", "Print a line in chat", "A chat line with links to click: Show on Map, Ride to Aid, Calls.")
	Check("nativeWaypoint", "Show on Map also sets the game's map pin", "Dawnwatch always draws its own pin. With this on it also sets the game's waypoint, which replaces a waypoint you had set yourself.")
	y = y - 10
	Heading("Your own calls")
	local lifetimes = {}
	for _, seconds in ipairs(Config.RALLY_LIFETIME_CHOICES) do lifetimes[#lifetimes + 1] = { seconds, (seconds / 60) .. " minutes" } end
	Choice("rallyLifetime", "An open call lasts", lifetimes, "How long your call stays open after your last update if you do not mark it secured. The length travels with the call, so every guildmate sees it end at the same moment. Default: 15 minutes.")
	Choice("deathAsk", "After a death, ask me", { { "never", "Never" }, { "seen", "Only when players killed me" }, { "always", "Every open-world death" } },
		"Whether a small offer of a call appears when you die outside instances, with Call Now. Never: nothing asks; /dw rally and the minimap button call as always, and the Automatic page has the call that goes out by itself when the same player kills you twice. Only when players killed me: asks when the game's death recap shows a hostile player among the last blows, and never after a death by creatures.")
	y = y - 10
	-- the window's size and style moved to the Look page in 0.17.0 : this page ran off its bottom
	Heading("The map, and other addons")
	Check("mapPins", "Show Dawnwatch's pins on the world map", "Calls, camps and guildmates who share their place. Off: only a place you ask to be shown is pinned. With OpenMap, the same switch is in its menu.")
	Check("useTrueSpy", "TrueSpy: mark enemies on its kill-on-sight list", "When TrueSpy is installed: Dawnwatch reads, and never changes, its kill-on-sight list and your wins and losses, and shows them on Watch, in the rally draft and on a call's banner.")
	Check("useAttune", "Attune: who is attuned to what", "When Attune is installed: Me, Attunements lists who in the guild is attuned to each raid and key, as far as Attune knows. Read from Attune's saved data on this computer; never sent on.")
	Check("useBagnon", "Bagnon: count my bank, and my other characters", "When Bagnon is installed: the plan and the Crafters page count your bank as Bagnon last saw it, even away from the bank, and the plan says what your other characters carry. Read from Bagnon's saved data on this computer; never sent on.")
	Check("useAuctionator", "Auctionator: auction prices", "When Auctionator is installed: the plan and the Crafters page say what a material costs at the auction house, as Auctionator last saw it.")
	Check("useKinFolk", "KinFolk: read what it knows of the guild", "When KinFolk is installed: Artisans also names crafters KinFolk knows of, from KinFolk's saved data on this computer, never sent on. Officers can also import its members' join dates and records for the whole guild (Officers, Paths Setup).")
	y = y - 6
	Heading("For officers")
	Check("devMode", "Developer mode: everyone's Dawnwatch version", "For officers: adds the Versions page (Officers section), with the version every guildmate runs, and where you tell the guild which version is on CurseForge so older ones are asked to update.  /dw versions")

	column, y = math.floor(width / 2) + 10, 0
	Heading("Field camps")
	Check("campRangeGate", "Show camps only within " .. Config.CAMP_RANGE_YARDS .. " yards", "Needs this client's distance in yards, which Dawnwatch checks against your own position. If the check fails the limit is not applied and the Camps tab says so. What Dawnwatch reports by itself is on the Automatic page.")
	y = y - 10
	Heading("Checks")
	local diag = Kit.Button(page, "Run Self-Check", 150, 26, "plain")
	diag:SetPoint("TOPLEFT", page, "TOPLEFT", column, y)
	diag:SetScript("OnClick", function() ns.Diag.Run() end)
	Kit.Tip(diag, "Self-check", "Prints what this client allows Dawnwatch to do, and asks whether a guildmate hears you.  /dw diag")
	local test = Kit.Button(page, "Send Myself a Test Call", 190, 26, "plain")
	test:SetPoint("LEFT", diag, "RIGHT", 8, 0)
	test:SetScript("OnClick", function() ns.Commands.Test("") end)
	Kit.Tip(test, "A test call", "Shows the banner, the chat line and the map pin of a made-up call on this computer only. Nothing is sent to the guild.  /dw test")
	y = y - 34
	local help = Kit.Text(page, 11, "dim")
	help:SetPoint("TOPLEFT", page, "TOPLEFT", column, y)
	help:SetWidth(width - column)
	help:SetHeight(4 * 14)
	help:SetWordWrap(true)
	help:SetJustifyH("LEFT")
	help:SetJustifyV("TOP")
	help:SetText("/dw help  every command.   What guildmates see of you: the Sharing page.\nThe window, its picture and names: the Look page.\nWhat you are told in chat, and in which tab: the Chat Box page.")
end

ns.Hub.AddTab({ key = "settings", title = "General", was = "Settings", section = "settings", order = 1, build = Build, refresh = Draw })
ns.Listen("SETTING_CHANGED", function(key)
	if key == "look" then ns.Print("The window style changes at your next /reload.") end
	if key ~= "lastTab" then
		ns.Hub.Refresh("settings")
		ns.Hub.Refresh("sharing")
		ns.Hub.Refresh("look")
		ns.Hub.Refresh("automatic")
		ns.Hub.Refresh("chatbox")
		ns.Hub.Refresh("notices")
	end
end)

------------------------------------------------------------------------------------------------------------
-- The Look page : the window, the picture in the band at its top and the names over it. All of it stays on
-- this computer, and all of it changes at once but the window's style.

local lookChecks, lookChoices, lookBoxes, lookState, lookFit = {}, {}, {}, nil, nil
local lookKeys            -- what the keys do now (0.19.0)

local SHAPES = { { 8, "Wide, 8 to 1 (1024 x 128)" }, { 4, "4 to 1 (1024 x 256)" }, { 2, "2 to 1 (1024 x 512)" },
	{ 1.75, "16 to 9 (a screenshot)" }, { 1.3125, "4 to 3" }, { 1, "Square" }, { 0, "Stretch it over the band" } }
-- (numbers a saved file gives back exactly : near enough to 16/9 and 4/3 for a picture)

-- The zooms offered, and the one chosen with Ctrl and the wheel when it is none of them.
local function Zooms()
	local list, now, had = {}, tonumber(Store.Setting("scale")) or 1, false
	for _, scale in ipairs(Config.SCALES) do
		list[#list + 1] = { scale, math.floor(scale * 100 + 0.5) .. "%" }
		if math.abs(scale - now) < 0.001 then had = true end
	end
	if not had then
		list[#list + 1] = { now, math.floor(now * 100 + 0.5) .. "%" }
		table.sort(list, function(a, b) return a[1] < b[1] end)
	end
	return list
end

local function DrawLook()
	for key, check in pairs(lookChecks) do check:Set(Store.Setting(key)) end
	if lookChoices.scale then lookChoices.scale:SetOptions(Zooms()) end
	for key, choice in pairs(lookChoices) do choice:Set(Store.Setting(key)) end
	if lookFit then
		local fitted = ns.Hub.fitted
		lookFit:SetText(fitted and ("Shown at " .. math.floor(fitted * 100 + 0.5) .. "%: the screen has no room for more.") or "")
		Kit.Colour(lookFit, "warn")
	end
	local name, place = ns.Hub.Names()
	local defaultName = ns.Hub.DefaultNames()
	local boxes = {
		{ lookBoxes.file, Store.Setting("bannerFile") or "" },
		{ lookBoxes.name, name ~= defaultName and name or "" },
		{ lookBoxes.place, place },
	}
	for _, pair in ipairs(boxes) do
		if pair[1] and not pair[1]:HasFocus() then pair[1]:SetText(pair[2] or "") end
	end
	if lookBoxes.name then lookBoxes.name.dwHint:SetText(defaultName and ("the guild's: " .. defaultName) or "the guild's name") end
	lookState:SetText(ns.Hub.BannerState())
	Kit.Colour(lookState, Store.Setting("bannerArt") == "own" and ns.Hub.BannerState():find("did not find", 1, true) and "warn" or "dim")
	if lookKeys and ns.Keys then
		local text = ns.Keys.Describe()
		lookKeys:SetText(text)
		Kit.Colour(lookKeys, text:find("NOT NOW", 1, true) and "warn" or "dim")
	end
end

local function BuildLook(frame)
	local width = ns.Hub.PAGE_WIDTH
	local half = math.floor(width / 2) - 10
	local column, y = 0, 0
	local function Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		y = y - 20
	end
	local function Label(text)
		local label = Kit.Text(frame, 12, "text")
		label:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y - 4)
		label:SetText(text)
	end
	local function Choice(key, label, options, tip)
		Label(label)
		local choice = Kit.Choice(frame, 220, options, function(value) Store.Set(key, value) end)
		choice:SetPoint("TOPLEFT", frame, "TOPLEFT", column + half - 220, y)
		Kit.Tip(choice, label, tip)
		lookChoices[key] = choice
		y = y - 28
	end
	local function Note(text, lines)
		local note = Kit.Text(frame, 11, "dim")
		note:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		note:SetWidth(half)
		note:SetHeight(lines * 14)
		note:SetWordWrap(true)
		note:SetJustifyV("TOP")
		note:SetText(text)
		y = y - lines * 14 - 6
		return note
	end

	Heading("Window")
	Choice("scale", "Zoom", Zooms(), "Everything in the window larger or smaller. Hold Ctrl and turn the mouse wheel on the grip in the window's bottom-right corner for a step at a time; drag that grip to give the pages more room.")
	Choice("textSize", "Text size", { { -1, "Smaller" }, { 0, "Normal" }, { 1, "Larger" }, { 2, "Largest" } },
		"The letters of every Dawnwatch window, at once. Larger letters need more room: make the window bigger with the grip in its corner.")
	local styles = { { "stone", "Dark stone" }, { "game", "Parchment" }, { "class", "My class" } }
	for _, theme in ipairs(Config.CLASS_THEMES) do styles[#styles + 1] = {theme[1], theme[2]} end
	Choice("look", "Window style", styles,
		"Choose any class for its colors and banner, or choose My class to follow your character. The style changes after /reload.")
	Choice("heraldry", "Crimson Hall", { { true, "Ribbon" }, { false, "Compact" } },
		"Ribbon adds the crimson standards, larger guild crest and gold page frame. Compact uses the old window width. Changes at the next /reload.")
	Choice("christmas", "Christmas look", { { "snow", "Snow and Santa's sleigh" }, { "flakes", "Falling snow only" },
		{ "sleigh", "Santa's sleigh only" }, { "still", "Nothing falling or flying" }, { "off", "Off" } },
		"From 1 December to 6 January: a garland with lights and bows across the top of the window, a Santa hat on the crest, gifts at its corners, snow falling round it, and Santa's sleigh flying by every 10 to 30 seconds (the game's own reindeer and Great-father Winter). On your screen only. The other choices keep the garland and leave out the snow, the sleigh or both.  /dw christmas, /dw christmas fly")
	local check = Kit.Check(frame, "Show the button on the minimap", function(value) Store.Set("minimapButton", value) end)
	check:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
	Kit.Tip(check, "Show the button on the minimap", "Click it to open the hub, right click to rally for backup, drag it round the rim. /dw works without it.")
	lookChecks.minimapButton = check
	local reset = Kit.Button(frame, "Reset Window", 110, 22, "plain")
	reset:SetPoint("TOPLEFT", frame, "TOPLEFT", column + half - 110, y)
	reset:SetScript("OnClick", function() ns.Hub.ResetWindow() end)
	Kit.Tip(reset, "Reset the window", "Its first size, 100% zoom, and the middle of the screen.  /dw reset window")
	y = y - 24
	lookFit = Kit.Text(frame, 11, "dim")
	lookFit:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
	lookFit:SetWidth(half)
	y = y - 18

	Heading("The picture at the top")
	Choice("bannerArt", "Picture", { { "dawn", "Window style default" }, { "theramore", "Theramore at dawn" }, { "sun", "The crimson sunrise" }, { "plain", "No picture" }, { "own", "My own picture" } },
		"Window style default shows the selected class banner, or Theramore at dawn with the standard styles. The crimson sunrise: the band of the first versions. My own picture: a file of yours, below.")
	Choice("bannerShift", "Show its", { { 0, "Top" }, { 0.25, "Upper part" }, { 0.5, "Middle" }, { 0.75, "Lower part" }, { 1, "Bottom" } },
		"The band is wider than it is high: of a picture that is taller, this part shows.")
	Choice("bannerShade", "Darken it", { { 0, "Not at all" }, { 0.2, "A little" }, { 0.4, "More" }, { 0.6, "Much" } },
		"A bright picture makes the names over it hard to read: drawn darker, they stand out.")
	y = y - 8
	Heading("My own picture")
	local file = Kit.Edit(frame, half - 90, 22, "banner-file", "a file name, e.g. banner.tga", 120)
	file:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 4, y)
	Kit.Tip(file, "Your own picture", "A file name alone is looked for in " .. Config.BANNER_FOLDER .. ". A folder and a file are looked for in Interface\\AddOns\\. A number is one of the game's own files. Press Enter, or Use It.")
	local function Use()
		file:ClearFocus()
		Store.Set("bannerFile", U.Clean(file:GetText(), 120))
		Store.Set("bannerArt", "own")
	end
	file.dwOnEnter = Use
	lookBoxes.file = file
	local use = Kit.Button(frame, "Use It", 80, 22, "plain")
	use:SetPoint("LEFT", file, "RIGHT", 6, 0)
	use:SetScript("OnClick", Use)
	Kit.Tip(use, "Use your own picture", "Shows the file named in the box at the top of the window.")
	y = y - 30
	Choice("bannerShape", "Its shape", SHAPES, "How wide your picture is against how high: Dawnwatch cannot ask the game. As wide as the band, the part chosen above shows.")
	lookState = Note("", 3)

	column, y = half + 20, 0
	Heading("Names over the picture")
	-- both kept at once, both read first : keeping one draws the page again, which fills the other box from
	-- what is kept, and a name typed there and not kept yet would be lost
	local function SaveNames()
		local name, place = lookBoxes.name:GetText(), lookBoxes.place:GetText()
		lookBoxes.name:ClearFocus()
		lookBoxes.place:ClearFocus()
		ns.Hub.SetName("name", name)
		ns.Hub.SetName("place", place)
	end
	local function NameBox(field, label, tag, hint, tip)
		Label(label)
		local box = Kit.Edit(frame, 250, 22, tag, hint, 40)
		box:SetPoint("TOPLEFT", frame, "TOPLEFT", column + half - 250, y)
		box.dwOnEnter = SaveNames
		Kit.Tip(box, label, tip)
		lookBoxes[field] = box
		y = y - 28
	end
	NameBox("name", "Guild", "banner-name", "the guild's name", "The name shown big at the top. Empty: the guild's own name. Press Enter to keep it.")
	NameBox("place", "Garrison or hall", "banner-place", "none", "Shown after the guild's name. Empty: none. Press Enter to keep it.")
	local save = Kit.Button(frame, "Save Names", 110, 22, "plain")
	save:SetPoint("TOPLEFT", frame, "TOPLEFT", column + half - 250, y)
	save:SetScript("OnClick", SaveNames)
	local reset = Kit.Button(frame, "Defaults", 90, 22, "plain")
	reset:SetPoint("LEFT", save, "RIGHT", 6, 0)
	reset:SetScript("OnClick", function()
		ns.Hub.SetName("name", nil)
		ns.Hub.SetName("place", nil)
	end)
	Kit.Tip(reset, "The names by default", "The guild's own name" .. ", and for " .. Config.GUILD_NAME .. " its " .. Config.GARRISON .. ".")
	y = y - 30
	Note("Kept on this computer for this guild only: a character in another guild shows that guild's name.", 2)
	y = y - 8
	Heading("Your own picture, step by step")
	Note("1. Make a picture 1024 pixels wide and 128 high (or 256, 512: say which under Its shape), saved as .tga (32-bit, not compressed) or .blp.\n"
		.. "2. Make a folder DawnwatchBanner in World of Warcraft\\_forever_\\Interface\\AddOns\\ and put it there. Updating Dawnwatch does not touch that folder.\n"
		.. "3. Close the game fully and start it again: the game finds a new file only when it starts.\n"
		.. "4. Type the file's name on the left, and press Use It.", 11)
	-- (0.19.0) the keys : J opens Dawnwatch, Shift+J the game's guild window, unless changed here
	if ns.Keys then
		Heading("Keys")
		Choice("keyOpen", "Opens Dawnwatch", ns.Keys.CHOICES, "The key that opens and closes Dawnwatch. It takes the key from the game, and from KinFolk's J option, while Dawnwatch runs; your own key bindings are never changed, and None gives the key back.  /dw keys")
		Choice("keyGuild", "Opens the guild window", ns.Keys.CHOICES, "The key for the game's own guild window, which J opened before. None: Dawnwatch leaves it alone.")
		lookKeys = Note("", 1)
	end
end

ns.Hub.AddTab({ key = "look", title = "Look", section = "settings", order = 2, build = BuildLook, refresh = DrawLook })
ns.Listen("KEYS_CHANGED", function() ns.Hub.Refresh("look") end)

------------------------------------------------------------------------------------------------------------
-- The Chat Box page (0.23.0) : where each kind of line nobody asked for goes, the main chat tab, another tab by its
-- name, or nowhere, and under each kind the switches of its lines (the same switches some other pages have too).

local boxChecks, boxChoices = {}, {}

-- The places a kind can go : the main tab, every other open tab by its name, nowhere ; a chosen tab that is not open
-- now stays in the list, saying where its lines go meanwhile.
local function Places(chosen)
	local Chatbox = ns.Chatbox
	local tabs = Chatbox.Tabs()
	local main = tabs[1].name
	local list, seen = { { Chatbox.MAIN, main .. " (the main tab)" } }, {}
	for index = 2, #tabs do
		local folded = string.lower(tabs[index].name)
		if not seen[folded] then
			seen[folded] = true
			list[#list + 1] = { tabs[index].name, tabs[index].name }
		end
	end
	if chosen ~= Chatbox.MAIN and chosen ~= Chatbox.OFF and not Chatbox.Find(chosen) then
		list[#list + 1] = { chosen, chosen .. " (not open: " .. main .. ")" }
	end
	list[#list + 1] = { Chatbox.OFF, "Nowhere" }
	return list
end

-- The value a kind shows : the open tab's own spelling of the name kept ("dawnwatch" shows as "Dawnwatch").
local function Shown(chosen)
	local index = chosen ~= ns.Chatbox.MAIN and chosen ~= ns.Chatbox.OFF and ns.Chatbox.Find(chosen)
	if not index then return chosen end
	for _, tab in ipairs(ns.Chatbox.Tabs()) do
		if tab.index == index then return tab.name end
	end
	return chosen
end

local function DrawChatbox()
	for key, check in pairs(boxChecks) do check:Set(Store.Setting(key)) end
	for _, kind in ipairs(ns.Chatbox.KINDS) do
		local choice = boxChoices[kind.key]
		if choice then
			local chosen = ns.Chatbox.Chosen(kind.key)
			choice:SetOptions(Places(chosen))
			choice:Set(Shown(chosen))
		end
	end
end

local function BuildChatbox(frame)
	local width = ns.Hub.PAGE_WIDTH
	local column, y = 0, 0
	local function Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		y = y - 20
	end
	local function Check(key, label, tip)
		local check = Kit.Check(frame, label, function(value) Store.Set(key, value) end)
		check:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 12, y)
		Kit.Tip(check, label, tip)
		boxChecks[key] = check
		y = y - 24
	end
	local function Kind(key)
		local kind
		for _, each in ipairs(ns.Chatbox.KINDS) do
			if each.key == key then kind = each end
		end
		Heading(kind.title)
		local label = Kit.Text(frame, 12, "text")
		label:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 12, y - 4)
		label:SetText("Show in")
		local choice = Kit.Choice(frame, 230, Places(ns.Chatbox.Chosen(key)), function(value) Store.Set(kind.setting, value) end)
		choice:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 80, y)
		Kit.Tip(choice, kind.title, kind.text .. " Nowhere: none of these lines in chat; sounds, banners and the pages stay as they are.")
		boxChoices[key] = choice
		y = y - 28
	end

	Kind("calls")
	Check("chatLine", "A guildmate's call coming in", "A chat line with links to click: Show on Map, Ride to Aid, Calls. The banner and the sound have their own switches on the General page.")
	y = y - 10
	Kind("enemies")
	Check("spyChat", "Each enemy that comes near", "Off: only a sound, and the scanner. Someone on a kill-on-sight list always gets a line. More on the Enemy Watch page (Rally).")
	Check("spyHeardChat", "What guildmates and my group see", "For sightings in the zone you are in, and for kill-on-sight names anywhere.")
	y = y - 10
	Kind("asks")
	Check("requestNotice", "Someone asks for something I can make", "A chat line when a crafting request is asked of you, or of the guild for a recipe you know.")
	Check("bankNotice", "Someone asks the bank (officers)", "For officers: a chat line when a guildmate asks for something from the guild bank.")
	Check("pollNotice", "A poll starts", "A chat line with the question.")

	column, y = math.floor(width / 2) + 10, 0
	Kind("news")
	Check("eventNotice", "A guild event is posted", "A chat line with what and when.")
	Check("welcomeOffer", "Someone joins the guild", "A line in chat with Welcome Them: one click says your welcome in guild chat. Nothing is said without the click.")
	Check("achieveNotice", "A guildmate earns an achievement", "A line in chat when someone in the guild becomes a master of a profession, reaches level 60 or earns another of Dawnwatch's achievements.")
	y = y - 10
	Kind("own")
	Check("farmNotice", "A material of my plan is complete", "A chat line when you have enough of one material, and a line and a sound when everything your plan takes is there.")
	y = y - 10
	Kind("updates")
	y = y - 12
	local help = Kit.Text(frame, 11, "dim")
	help:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
	help:SetWidth(width - column)
	help:SetHeight(6 * 14)
	help:SetWordWrap(true)
	help:SetJustifyH("LEFT")
	help:SetJustifyV("TOP")
	help:SetText("A tab of Dawnwatch's own: right-click a chat tab, choose Create New Window, give it a name (Dawnwatch, say), then pick it above. A tab that is closed, or that another character does not have, sends its lines to the main tab.\nAnswers to what you click or type in Dawnwatch show in the chat tab in front.")
end

ns.Hub.AddTab({ key = "chatbox", title = "Chat Box", section = "settings", order = 3, build = BuildChatbox, refresh = DrawChatbox })
ns.OnEvent("UPDATE_CHAT_WINDOWS", function() ns.Hub.Refresh("chatbox") end)

------------------------------------------------------------------------------------------------------------
-- The Notices page (0.24.0) : when a call is kept quiet (Features\Notices.lua, UI\Alert.lua), the bell by the minimap
-- (UI\Bell.lua), and the reminders it gives in a capital and at the bank.

local noticeChecks = {}

local function DrawNotices()
	for key, check in pairs(noticeChecks) do check:Set(Store.Setting(key)) end
end

local function BuildNotices(frame)
	local width = ns.Hub.PAGE_WIDTH
	local column, y = 0, 0
	local function Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		y = y - 20
	end
	local function Check(key, label, tip)
		local check = Kit.Check(frame, label, function(value) Store.Set(key, value) end)
		check:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 12, y)
		Kit.Tip(check, label, tip)
		noticeChecks[key] = check
		y = y - 24
	end
	local function Help(text, lines)
		local help = Kit.Text(frame, 11, "dim")
		help:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 12, y)
		help:SetWidth(math.floor(width / 2) - 24)
		help:SetHeight(lines * 14)
		help:SetWordWrap(true)
		help:SetJustifyH("LEFT")
		help:SetJustifyV("TOP")
		help:SetText(text)
		y = y - lines * 14 - 6
	end

	Heading("Keep calls quiet when")
	local TIPS = {
		battleground = "Inside a battleground or an arena.",
		instance = "Inside a dungeon or a raid.",
		combat = "While you are in a fight. Off as installed: a call in a fight is often the one that matters.",
		auction = "While the auction house is open.",
		mail = "While the mailbox is open.",
		bank = "While your bank or the guild vault is open.",
		trade = "While trading with someone, or while a vendor's window is open.",
	}
	for _, busy in ipairs(ns.Notices.BUSY) do
		Check(busy.setting, busy.title, TIPS[busy.key] .. " A call that comes then has no banner and no warning sound; it waits on the bell.")
	end
	y = y - 6
	Check("quietLater", "When I am done, show the call", "After the auction house, the mailbox, the bank, a trade, a vendor or a fight: the newest call still open shows its banner then. Not after a dungeon, raid or battleground: the bell keeps the call.")
	y = y - 4
	Help("A call kept quiet has no banner and no warning sound. Its chat line goes where the Chat Box page says (Calls for help).", 3)

	column, y = math.floor(width / 2) + 10, 0
	Heading("The bell")
	Check("bell", "Show the bell by the minimap", "A small bell that shows while something waits for you, with how many. Click: open the newest. Right click: dismiss it; Shift + right click: all. Shift + drag: move it. Off: calls kept quiet wait for you to be done, and reminders come as a chat line.")
	Check("bellSound", "A soft click when something comes to it", "Never the warning sound of a call.")
	local test = Kit.Button(frame, "Show me the bell", 140, 24, "plain")
	test:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 12, y - 2)
	test:SetScript("OnClick", function()
		ns.Bell.Test()
		ns.Print(Store.Setting("bell") and "A test notice is on the bell by the minimap." or "A test notice is waiting, but the bell is switched off above.")
	end)
	Kit.Tip(test, "Show me the bell", "Puts a test notice on the bell, to see where it is.")
	local back = Kit.Button(frame, "Put it back", 110, 24, "plain")
	back:SetPoint("LEFT", test, "RIGHT", 8, 0)
	back:SetScript("OnClick", function()
		ns.Bell.Reset()
		ns.Print("The bell is back beside the Dawnwatch minimap button.")
	end)
	Kit.Tip(back, "Put it back", "The bell's first place, beside the Dawnwatch minimap button, after you moved it with Shift + drag.")
	y = y - 36
	Heading("Remind me")
	Check("remindCity", "Of requests I can make, in a capital", "Arriving in Stormwind City, Ironforge, Darnassus, Orgrimmar, Thunder Bluff or Undercity: the bell says how many crafting requests you can make (asked of you, taken by you, or asked of the guild for a recipe you know and taken by nobody). Not again within 30 minutes unless one is new.")
	Check("remindBank", "Of the same, when I open my bank", "Opening your bank anywhere: the same reminder.")
	Check("remindVault", "Of bank requests waiting (officers, bankers)", "At the guild vault or in a capital: the bell says how many bank requests nobody has answered yet. Only for officers and bankers.")
	Check("remindInvites", "Of invite requests (if my rank can invite)", "When a guildmate whose rank cannot invite asks for someone to be invited: the bell says how many requests wait. Only if your rank can invite.")
	Check("remindPromotions", "Of promotion requests (officers)", "When a member asks the officers to look at their promotion: the bell says how many requests wait. Only for officers.")
	y = y - 4
	Help("With the bell switched off, reminders come as a chat line instead (Chat Box: Requests and polls).", 2)
end

ns.Hub.AddTab({ key = "notices", title = "Notices", section = "settings", order = 4, build = BuildNotices, refresh = DrawNotices })

------------------------------------------------------------------------------------------------------------
-- The Automatic page : everything Dawnwatch does without being asked, each with its own switch.

local autoChecks, autoChoices = {}, {}
local autoWelcome

local function DrawAuto()
	for key, check in pairs(autoChecks) do check:Set(Store.Setting(key)) end
	for key, choice in pairs(autoChoices) do choice:Set(Store.Setting(key)) end
	if autoWelcome and not autoWelcome:HasFocus() then autoWelcome:SetText(Store.Setting("welcomeText") or "") end
end

local function BuildAuto(frame)
	local width = ns.Hub.PAGE_WIDTH
	local column, y = 0, 0
	local function Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		y = y - 20
	end
	local function Check(key, label, tip)
		local check = Kit.Check(frame, label, function(value) Store.Set(key, value) end)
		check:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		Kit.Tip(check, label, tip)
		autoChecks[key] = check
		y = y - 24
	end
	local function Note(text, lines)
		local note = Kit.Text(frame, 11, "dim")
		note:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		note:SetWidth(math.floor(width / 2) - 20)
		note:SetHeight(lines * 14)
		note:SetWordWrap(true)
		note:SetJustifyV("TOP")
		note:SetText(text)
		y = y - lines * 14 - 8
	end

	Heading("Calls for backup")
	Check("rallyCount", "Count the enemies and pick the attacker for me", "The draft opens with the number of hostile players in view and, when one of them is aiming at you, with that one as the attacker. You can change both; what you change stays as you set it.")
	Check("rallyRepeat", "Call for backup by itself when the same player kills me twice", "When you die in the open world and the same hostile player was on you at an earlier death in the last " .. (Config.REPEAT_WINDOW / 60) .. " minutes, your call goes out without a click: where you fell, that player, how many were about. You are told, with a button that calls it off. \"Was on you\" means the game's death recap shows them among the last blows that killed you; a death by creatures never counts, whoever stood by. It is not said in guild chat.")
	Check("rallyFollow", "Keep my open call's enemy count up to date", "While your call is open and more enemies come into view than it says, the call is sent again with the new number, twice a minute at most.")
	Check("secureOffer", "Ask me whether the area is secured", "When your call is open and no enemy has been seen for three minutes, you are asked once whether to mark the area secured. A call nobody closes stays open until it runs out.")
	Check("rallyChat", "Also say my call in guild chat", "Your click that sends a call also says one line in guild chat, for guildmates without Dawnwatch. The same switch is in the draft.")
	Check("rallyQuick", "Send a call with one click", "Off: Send arms the button and a second click sends. On: the first click sends.")
	Note("One call goes out without a click of yours: when the same player has killed you twice. Nothing is ever said in guild chat without one, and nothing pops up in a fight.", 3)
	y = y - 4
	-- (0.19.0) welcoming new members : a link in chat, one click says it
	Heading("New members")
	Check("welcomeOffer", "Offer to welcome new members", "When someone joins the guild, a line in chat with Welcome Them: one click says your welcome in guild chat. The same is a button on Guild, News. Nothing is said without the click.")
	autoWelcome = Kit.Edit(frame, math.floor(width / 2) - 24, 22, "welcome-line", "my welcome: " .. Config.WELCOME_LINE, 200)
	autoWelcome:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 4, y)
	autoWelcome.dwOnEnter = function(text)
		Store.Set("welcomeText", U.Clean(text, 200))
		autoWelcome:ClearFocus()
	end
	Kit.Tip(autoWelcome, "Your welcome", "{name} is their first name, {guild} the guild's name. Press Enter to keep it. Empty: \"" .. Config.WELCOME_LINE .. "\"")
	y = y - 30
	Note("{name}: their first name. {guild}: the guild's. Press Enter to keep it.", 1)

	column, y = math.floor(width / 2) + 10, 0
	Heading("Field camps")
	local text = Kit.Text(frame, 12, "text")
	text:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y - 4)
	text:SetText("When I light a campfire")
	local choice = Kit.Choice(frame, 190, { { "auto", "Report it by itself" }, { "ask", "Ask me" }, { "off", "Do nothing" } }, function(value) Store.Set("campAuto", value) end)
	choice:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 170, y)
	Kit.Tip(choice, "When I light a campfire", "Report it by itself: the camp goes on the guild's map where you stand, with the fire's grade; a tent or a chair you put up there is added. Ask me: the report opens for you to send. This tells the guild where you are at that moment.")
	autoChoices.campAuto = choice
	y = y - 28
	Check("campSpot", "Report a fire I sit down by", "This game puts a one-minute countdown on whoever sits by a campfire. When it appears on you at a fire nobody has reported, the fire goes on the guild's map: also one a stranger lit.")
	Check("campLeave", "Pack up my camp when I walk away", "A camp that was reported by itself is taken off the guild's map when you have been away from it for three minutes. A camp you reported or changed by hand is yours to pack up.")
	Note("An addon cannot see a fire in the world. Dawnwatch knows of one when someone who runs it lights it or sits by it.", 3)
	y = y - 6
	Heading("Crafting")
	Check("farmTracker", "Show the farm list on screen", "While your plan is short of something: a small list of what is still to get, following your bags by itself.  /dw farm")
	Check("achieveNotice", "Tell me when a guildmate earns an achievement", "A line in chat when someone in the guild becomes a master of a profession, reaches level 60 or earns another achievement while you are online. Everything earned is on Guild, Achievements.")
	Check("farmNotice", "Tell me when a material is complete", "A chat line when you have enough of one material, and a line and a sound when everything your plan takes is there.")
	Note("Read by itself as well: your recipes when you open your profession book, the guild bank when you open it at a vault.", 3)
	y = y - 6
	Heading("Loot")
	Check("useGargul", "Record what Gargul hands out", "When Gargul is installed: each item it awards in a raid led by a guildmate goes into the guild's loot history (Events & Groups, Guild Loot), with who got it, when, and whether it was off spec. The loot master's Dawnwatch records it; when the loot master has no Dawnwatch, a raider's does. Gargul itself is never changed. Off: you still see what guildmates recorded.")
end

ns.Hub.AddTab({ key = "automatic", title = "Automatic", section = "settings", order = 5, build = BuildAuto, refresh = DrawAuto })

------------------------------------------------------------------------------------------------------------
-- The Sharing page (0.48.0) : every switch for what goes to the guild, in one place. They were on seven pages ; those
-- that belong to what a page shows (Speedruns, Attunements, Nearby, My Profile, Enemy Watch) are there as well.

local shareChecks = {}

local function DrawSharing()
	for key, check in pairs(shareChecks) do check:Set(Store.Setting(key) and true or false) end
end

local function BuildSharing(frame)
	local width = ns.Hub.PAGE_WIDTH
	local half = math.floor(width / 2)
	local column, y = 0, 0
	local function Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		y = y - 20
	end
	-- a switch with a line under it that says who sees what
	local function Check(key, label, line, tip)
		local check = Kit.Check(frame, label, function(value) Store.Set(key, value and true or false) end)
		check:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		Kit.Tip(check, label, tip)
		shareChecks[key] = check
		local text = Kit.Text(frame, 11, "dim")
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", column + 24, y - 21)
		text:SetWidth(half - 44)
		text:SetText(line)
		y = y - 42
	end
	local function Note(text, lines)
		local note = Kit.Text(frame, 11, "dim")
		note:SetPoint("TOPLEFT", frame, "TOPLEFT", column, y)
		note:SetWidth(half - 20)
		note:SetHeight(lines * 14)
		note:SetWordWrap(true)
		note:SetJustifyV("TOP")
		note:SetText(text)
		y = y - lines * 14 - 8
	end

	Heading("Shared until you switch it off")
	Check("shareRecipes", "My recipes and professions", "Crafters: what you can make.", "Recipes Dawnwatch reads when you open your own profession book are told to guildmates who ask for them. Off: they stay on this computer.")
	Check("shareGear", "My gear", "Guild Gear: what you wear.", "Guildmates with Dawnwatch see what you wear on Guild, Guild Gear, with the game's own tooltips. Off: your gear stays on this computer.")
	Check("shareAttune", "My attunements", "Attunements: raids and keys.", "Which raids and keys you are attuned to, and how far along you are.")
	Check("shareLoot", "My rare finds", "Guild Loot: dungeon and raid loot.", "Rare and better items you get in a dungeon or a raid go into the guild's loot history (Events & Groups, Guild Loot), with how you got them (Need 97, looted, from the loot master), where and from which boss. When a guildmate without Dawnwatch gets one in your group, your Dawnwatch may send theirs. Off: nothing is sent; your own My Loot page keeps everything as before.")
	Check("sharePrices", "Auction prices", "Plan and Crafters: from your Auctionator.", "Dawnwatch asks guildmates (and your group) on the same server type for fresher prices than yours, and answers their questions with what your Auctionator has seen. The freshest price is used. Off: neither.")
	Check("kosShare", "My kill-on-sight marks", "KOS List: your newest " .. Config.KOS_SHARED .. ".", "The newest " .. Config.KOS_SHARED .. " names on your list and the guilds you marked, with your reason, are told to guildmates who run Dawnwatch.")
	Check("spyTell", "Enemies I see", "Watch: who, and where you stand.", "A hostile player who comes near you is told to your party or raid and to your guild, to those who run Dawnwatch: name, class, level and where you stand. Not twice for the same enemy within two minutes.")

	column, y = half + 10, 0
	Heading("Shared only if you switch it on")
	Check("sharePlayed", "My levelling times", "Speedruns: tick it to be on the board.", "The level of each character you play, its time played, and the time played when it reached 10, 20, ... 60. Log in once on each character so its time is read.")
	Check("shareProfile", "My profile", "Roster: role, interests and main.", "Your role, what you enjoy and your main then show in guildmates' rosters. Me, My Profile, says exactly what they see.")
	Check("shareLocation", "My location", "Nearby: your place on the zone map.", "Sent only while you are alive and in the open world, and forgotten by others after two minutes.")
	y = y - 6
	Heading("Shared by what you do")
	Note("What you post (requests, events, wishlist, votes, calls) is seen by the guild. A campfire you light tells its place: Automatic has that switch.", 3)
	y = y - 6
	Heading("Always shared")
	Note("Your Dawnwatch version, how many guildmates were online each hour, and your kill-on-sight score once you have one.", 3)
end

ns.Hub.AddTab({ key = "sharing", title = "Sharing", section = "settings", order = 1.5, build = BuildSharing, refresh = DrawSharing })
