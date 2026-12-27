-- Dawnwatch: two pages of Settings. "Sounds" : for each kind of sound, whether it sounds and what it sounds
-- like, with a Test button ; whose sightings of enemies make a sound (the player's own, the group's, the
-- guild's) ; spoken alerts ; sounds of the player's own. "Enemies" : the watch for hostile players, when it
-- keeps quiet, what is shared with group and guild, the kill-on-sight list's rules, and TrueSpy's lists taken over.
-- "Watch Window" (0.35.0) : the small list of enemies near : when it shows, what a click on a name does (target,
-- or target and attack), text size, columns, order, background, size and lock.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store

local checks, choices, edits = {}, {}, {}
local ownList, snooze, importNote

local function Builder(frame)
	local b = { column = 0, y = 0 }
	function b.Heading(text)
		local heading = Kit.Heading(frame, text)
		heading:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
		b.y = b.y - 20
	end
	function b.Check(key, label, tip)
		local check = Kit.Check(frame, label, function(value) Store.Set(key, value) end)
		check:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
		Kit.Tip(check, label, tip)
		checks[key] = check
		b.y = b.y - 24
		return check
	end
	function b.Note(text, lines, width)
		local note = Kit.Text(frame, 11, "dim")
		note:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
		note:SetWidth(width or 330)
		note:SetHeight(lines * 14)
		note:SetWordWrap(true)
		note:SetJustifyV("TOP")
		note:SetText(text)
		b.y = b.y - lines * 14 - 6
		return note
	end
	return b
end

local function DrawAll()
	for key, check in pairs(checks) do check:Set(Store.Setting(key)) end
	for key, choice in pairs(choices) do
		if choice.dwSounds then
			local options = {}
			for _, sound in ipairs(ns.Sounds.Choices()) do options[#options + 1] = { sound.key, sound.name } end
			choice:SetOptions(options)
			local now = ns.Sounds.Of(choice.dwSounds)
			choice:Set(now and now.key or "none")
		else
			choice:Set(Store.Setting(key))
		end
	end
	for key, edit in pairs(edits) do
		if not edit:HasFocus() then edit:SetText(tostring(Store.Setting(key) or "")) end
	end
	if ownList then
		local items = {}
		for _, entry in ipairs(Store.Setting("soundFiles") or {}) do
			if type(entry) == "table" then items[#items + 1] = { key = entry.name, name = entry.name, file = tostring(entry.file) } end
		end
		ownList:SetItems(items, "None yet.")
	end
	if snooze then
		local left = ns.Spy.Snoozed()
		snooze:SetLabel(left and ("End the Quiet (" .. U.Span(left) .. " left)") or "Quiet for 15 Minutes")
		snooze:SetStyle(left and "crimson" or "plain")
	end
end

------------------------------------------------------------------------------------------------------------
-- Sounds

local function BuildSounds(frame)
	local b = Builder(frame)
	b.Heading("Sounds")
	b.Check("sound", "Sounds on", "The one switch over every sound below. Off: Dawnwatch is silent.")
	local label = Kit.Text(frame, 12, "text")
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", 194, -24)
	label:SetText("Played as")
	local channel = Kit.Choice(frame, 150, { { "Master", "Master sound" }, { "SFX", "Sound effects" }, { "Dialog", "Dialog" } }, function(value) Store.Set("soundChannel", value) end)
	channel:SetPoint("TOPLEFT", frame, "TOPLEFT", 262, -20)
	Kit.Tip(channel, "Played as", "Master sound is heard even with the game's sound effects switched off, at the master volume. The other two follow their own sliders in the game's sound options.")
	choices.soundChannel = channel
	b.y = b.y - 10

	b.Heading("What sounds, and what it sounds like")
	for _, kind in ipairs(ns.Sounds.KINDS) do
		local check = b.Check("sndOn_" .. kind.key, kind.title, "Untick it and this kind makes no sound. Its sound is chosen beside it; Test plays it now, whatever the switches say.")
		local choice = Kit.Choice(frame, 150, { { "none", "No sound" } }, function(value) Store.Set("snd_" .. kind.key, value) end)
		choice:SetPoint("TOPLEFT", frame, "TOPLEFT", 262, b.y + 24 + 1)
		choice.dwSounds = kind.key
		choices["snd_" .. kind.key] = choice
		local test = Kit.Button(frame, "Test", 48, 22, "plain")
		test:SetPoint("LEFT", choice, "RIGHT", 6, 0)
		test.dwSays = "Test " .. kind.key
		test:SetScript("OnClick", function()
			local played, why = ns.Sounds.Test(kind.key)
			if not played then ns.Print("That sound did not play: " .. tostring(why) .. ".") end
		end)
		Kit.Tip(test, "Test", "Plays this kind's sound now. If the game says it played nothing, Dawnwatch says so in chat: choose another.")
		b.y = b.y - 2
	end
	b.y = b.y - 8
	b.Heading("Enemies near: whose sightings make a sound")
	for _, source in ipairs(ns.Sounds.SOURCES) do
		b.Check("sndFrom_" .. source.key, source.title, source.key == "me" and "A hostile player you see yourself: target, mouseover, or a nameplate in view."
			or (source.key == "group" and "A hostile player someone in your party or raid sees, told over Dawnwatch. Only for sightings in the zone you are in."
				or "A hostile player a guildmate sees, told over Dawnwatch. Only for sightings in the zone you are in: the guild is everywhere."))
	end

	b.column, b.y = 480, 0
	b.Heading("Spoken alerts")
	b.Check("speech", "Say alerts aloud, in the game's voice", "When an enemy comes near and is announced, the line below is spoken with the game's text-to-speech voice. Needs sounds on, and a client that has the voice.")
	for _, spec in ipairs({ { "speechContact", "speech-contact", "An enemy" }, { "speechKos", "speech-kos", "Kill on sight" } }) do
		local name = Kit.Text(frame, 12, "text")
		name:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 4)
		name:SetText(spec[3])
		local edit = Kit.Edit(frame, 216, 22, spec[2], "what is said", 60)
		edit:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column + 96, b.y)
		edit.dwOnEnter = function(text) Store.Set(spec[1], U.Clean(text, 60)) end
		edit:HookScript("OnEditFocusLost", function(self)
			Store.Set(spec[1], U.Clean(self:GetText(), 60))
		end)
		edits[spec[1]] = edit
		b.y = b.y - 26
	end
	b.Note("{name} and {class} are filled in for each enemy.", 1, 310)
	b.y = b.y - 6

	b.Heading("Sounds of your own")
	local name = Kit.Edit(frame, 100, 22, "sound-name", "a name", 24)
	name:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
	local file = Kit.Edit(frame, 206, 22, "sound-file", "Interface\\AddOns\\...\\horn.ogg", 200)
	file:SetPoint("LEFT", name, "RIGHT", 8, 0)
	b.y = b.y - 28
	local add = Kit.Button(frame, "Add Sound", 100, 22, "plain")
	add:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
	add:SetScript("OnClick", function()
		local ok, why = ns.Sounds.AddFile(name:GetText(), file:GetText())
		if not ok then return ns.Print(why) end
		ns.Print("\"" .. U.Clean(name:GetText(), 24) .. "\" is among the sounds to choose from now.")
		name:SetText("")
		file:SetText("")
	end)
	Kit.Tip(add, "Add a sound of your own", "Give it a name and the path of a sound file as the game takes it (a .ogg, .mp3 or .wav under Interface\\AddOns\\...), or the name of a sound another addon registered with LibSharedMedia. A file added while the game runs is found after the game is started again.")
	b.y = b.y - 28
	ownList = Kit.List(frame, 314, 104, 20, function(row)
		row.name = Kit.Text(row, 12, "text")
		row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
		row.name:SetWidth(90)
		row.file = Kit.Text(row, 10, "dim")
		row.file:SetPoint("LEFT", row, "LEFT", 100, 0)
		row.file:SetWidth(186)
		row.drop = Kit.Button(row, "x", 18, 16, "plain")
		row.drop:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		row.drop:SetScript("OnClick", function(self)
			if self.name then ns.Sounds.RemoveFile(self.name) end
		end)
	end, function(row, item)
		row.name:SetText(item.name)
		-- a long path : its end is what tells files apart, so that is what shows
		local path = tostring(item.file or "")
		row.file:SetText(#path > 34 and ("..." .. path:sub(-31)) or path)
		row.drop.name = item.name
		row.drop.dwSays = "x " .. item.name
	end)
	ownList:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
end

------------------------------------------------------------------------------------------------------------
-- Enemies

local function BuildEnemies(frame)
	local b = Builder(frame)
	b.Heading("The watch")
	b.Check("spy", "Watch for hostile players near me", "Hostile players you target, point at or see a nameplate of are listed, scored for how dangerous they are, and announced with a sound. This game hides the fight itself from addons: nothing is known of a stealthed player or of what an enemy casts.")
	b.Check("spyChat", "A chat line for each enemy that comes near", "Off: only a sound, and the watch window. Someone on a kill-on-sight list always gets a line.")
	b.Check("spyKosOnly", "Announce only kill-on-sight names", "Everyone else is listed in silence.")
	b.Check("spyGrey", "Not for enemies far below my level", "An enemy " .. Config.SPY_GREY .. " or more levels below you is listed in silence. Kill-on-sight names are always announced.")
	b.y = b.y - 8
	b.Heading("Quiet (kill on sight still heard)") -- a heading as long as its column : 0.17.0 shortened two
	b.Check("spyQuietRest", "In cities and inns", "Where you rest, the other side's players are often just standing about.")
	b.Check("spyQuietInstance", "In instances and battlegrounds", "Forty enemies are noise.")
	b.Check("spyQuietTaxi", "While I ride a flight path", "Nothing at all is announced on a flight path, kill on sight or not: you cannot act on it.")
	b.Check("spyQuietUnflagged", "While my own PvP flag is down", "Nothing at all is announced while nobody can attack you.")
	snooze = Kit.Button(frame, "Quiet for 15 Minutes", 250, 24, "plain")
	snooze:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 2)
	snooze:SetScript("OnClick", function() ns.Spy.Snooze() end)
	Kit.Tip(snooze, "Quiet for a while", "No sound, chat line or spoken word for enemies near for 15 minutes; then they come back by themselves. The list goes on.  /dw snooze")
	b.y = b.y - 38
	b.Heading("The watch window (the small list of enemies near)")
	local window = Kit.Button(frame, "Watch Window Settings", 220, 24, "plain")
	window:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 2)
	window:SetScript("OnClick", function() ns.Hub.Open("watchwindow") end)
	Kit.Tip(window, "Watch window settings", "Its own page: when it is on screen, what a click on a name does (target them, or target and attack), text size, columns, order, background, size and lock.")
	b.y = b.y - 30
	b.Note("A click on a name there targets them.", 1, 380)

	b.column, b.y = 420, 0
	b.Heading("My group and my guild (not in chat)")
	b.Check("spyTell", "Tell them who I see", "A hostile player who comes near you is told to your party or raid and to your guild, to those who run Dawnwatch: name, class, level and where you stand. Not twice for the same enemy within two minutes.")
	b.Check("spyHearGroup", "Take what my party or raid sees", "Their sightings are listed in the scanner, marked with who reported them.")
	b.Check("spyHearGuild", "Take what my guild sees", "The same for guildmates, wherever they are.")
	b.Check("spyHeardChat", "A chat line for what they see", "For sightings in the zone you are in, and for kill-on-sight names anywhere.")
	b.y = b.y - 8
	b.Heading("Kill on sight")
	b.Check("kosShare", "Tell the guild my newest entries", "The newest " .. Config.KOS_SHARED .. " names on your list and the guilds you marked, with your reason, are told to guildmates who run Dawnwatch.")
	b.Check("kosGuild", "Guildmates' entries count for me too", "Someone a guildmate put on their list is announced as kill on sight here, with whose list it is.")
	b.Check("kosAuto", "Put whoever kills me twice on my list", "When the same hostile player has killed you twice within 15 minutes (the game's death recap decides), they go on your list with the reason \"Killed me twice\".")
	b.Check("kosSayGroup", "Say a sighting in party or raid chat", "Off as installed, because it is a chat line you did not click for: when a kill-on-sight name comes near, one line goes to your party or raid chat.")
	b.Check("kosSayGuild", "Say a sighting in guild chat", "The same in guild chat. Off as installed.")
	b.y = b.y - 8
	b.Heading("TrueSpy")
	local import = Kit.Button(frame, "Take Over TrueSpy's Lists", 230, 24, "plain")
	import:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 2)
	import:SetScript("OnClick", function()
		local counts, why = ns.Spy.ImportTrueSpy()
		if not counts then
			importNote:SetText(why)
			return ns.Print(why)
		end
		local text = "From TrueSpy: " .. counts.kos .. " kill-on-sight names, " .. counts.ignored .. " ignored names, " .. counts.records .. " win and loss records."
		importNote:SetText(text .. " TrueSpy's own data was not touched.")
		ns.Print(text)
	end)
	Kit.Tip(import, "Take over TrueSpy's lists", "Copies TrueSpy's kill-on-sight list with its reasons, its ignored names and its wins and losses into Dawnwatch. Nothing of yours here is overwritten, and TrueSpy's data is only read. TrueSpy must be installed and enabled on this character.")
	b.y = b.y - 32
	importNote = b.Note("", 3, 370)
end

------------------------------------------------------------------------------------------------------------
-- Places : where the watch and the calls that go out by themselves rest

local placeList, placeNow

local function DrawPlaces()
	DrawAll()
	if placeList then
		local items = {}
		for _, name in ipairs(ns.Spy.SafePlaces()) do items[#items + 1] = { key = name, name = name } end
		placeList:SetItems(items, "No neutral places. The watch is awake everywhere but in battlegrounds and sanctuaries.")
	end
	if placeNow then
		local place, kind = ns.Spy.Place()
		local names = ns.Compat.PlaceNames()
		local text = "You are in " .. (names[1] or "a place the game does not name") .. (names[2] and (", " .. names[2]) or "") .. "."
		if place then
			text = text .. "\n" .. (kind == "battleground" and "A battleground" or (place == "a sanctuary" and "A sanctuary" or "A neutral place")) .. ": the watch "
				.. (ns.Spy.OffHere() and "rests" or "is awake") .. " here, and calls by themselves " .. (ns.Spy.CallsOffHere() and "rest." or "go out.")
		else
			text = text .. "\nNothing special: the watch is awake here."
		end
		placeNow:SetText(text)
	end
end

local function BuildPlaces(frame)
	local b = Builder(frame)
	b.Heading("Where the watch and the calls rest")
	b.Check("spyOffBattleground", "The watch rests in battlegrounds and arenas", "No list, no sound, no chat line, nothing told to group or guild, and nobody put on the Watch list unless you target them. Forty enemies are not news.")
	b.Check("spyOffNeutral", "The watch rests in neutral places", "The same in the places on the list below, and wherever the game says you stand in a sanctuary: there the other side is just standing about.")
	b.Check("rallyOffSafe", "No call goes out by itself there", "A death in a battleground or a neutral place counts towards no \"killed twice\" call, and nothing asks after it. A call you make yourself with Rally for Backup always goes.")
	b.y = b.y - 8
	b.Heading("Neutral places")
	placeList = Kit.List(frame, 380, 224, 20, function(row)
		row.name = Kit.Text(row, 12, "text")
		row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
		row.name:SetWidth(300)
		row.drop = Kit.Button(row, "x", 18, 16, "plain")
		row.drop:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		row.drop:SetScript("OnClick", function(self)
			if self.name then ns.Spy.RemovePlace(self.name) end
		end)
	end, function(row, item)
		row.name:SetText(item.name)
		row.drop.name = item.name
		row.drop.dwSays = "x " .. item.name
	end)
	placeList:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
	b.y = b.y - 232
	local name = Kit.Edit(frame, 200, 22, "place-name", "a place's name", 40)
	name:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y)
	local add = Kit.Button(frame, "Add Place", 90, 22, "plain")
	add:SetPoint("LEFT", name, "RIGHT", 8, 0)
	local function Add()
		local ok, why = ns.Spy.AddPlace(name:GetText())
		if not ok then return ns.Print(why) end
		name:SetText("")
	end
	add:SetScript("OnClick", Add)
	name.dwOnEnter = Add
	Kit.Tip(add, "Add a place", "The name as the game writes it over the minimap when you are there: a town, or a whole zone.")

	b.column, b.y = 420, 0
	b.Heading("Where you are now")
	placeNow = b.Note("", 4, 370)
	local here = Kit.Button(frame, "Add Where I Stand", 180, 24, "plain")
	here:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 2)
	here:SetScript("OnClick", function()
		local place = ns.Compat.PlaceNames()[1]
		if not place then return ns.Print("The game names no place here.") end
		local ok, why = ns.Spy.AddPlace(place)
		ns.Print(ok and (place .. " is a neutral place now.") or why)
	end)
	Kit.Tip(here, "Add where I stand", "Puts the place you stand in on the list, by the name the game gives it.  /dw safe does the same, and takes it off again.")
	local reset = Kit.Button(frame, "The List as Installed", 180, 24, "plain")
	reset:SetPoint("LEFT", here, "RIGHT", 8, 0)
	reset:SetScript("OnClick", function() ns.Spy.ResetPlaces() end)
	Kit.Tip(reset, "The list as installed", "Booty Bay, Ratchet, Gadgetzan, Everlook and the other neutral towns Dawnwatch came with. Places you added are taken off.")
	b.y = b.y - 40
	b.Note("A neutral place is told by its name, as an English game writes it. Battlegrounds and sanctuaries the game itself tells Dawnwatch of. In a city of your own side the watch is only quiet, not asleep (Enemy Watch).", 5, 370)
end

------------------------------------------------------------------------------------------------------------
-- Watch Window : the small list of enemies near (UI\Scanner.lua)

local windowNote

local function DrawWindow()
	DrawAll()
	if not windowNote then return end
	local Scanner = ns.Scanner
	local text = Scanner.Places() .. " names fit at the height you gave it"
		.. (Store.Setting("scannerFit") ~= false and "; with fewer near it shrinks to them." or "; it keeps that height with fewer near.")
	if Scanner.noButtons then
		text = text .. "\nThis client gives Dawnwatch none of the game's target buttons: a click cannot target here."
	elseif Scanner.Held() then
		text = text .. "\nIn a fight now: the window holds still until it ends."
	end
	windowNote:SetText(text)
end

local function BuildWindow(frame)
	local b = Builder(frame)
	local function Pick(key, label, width, options, tip)
		local text = Kit.Text(frame, 12, "text")
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 4)
		text:SetText(label)
		local choice = Kit.Choice(frame, width, options, function(value) Store.Set(key, value) end)
		choice:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column + 96, b.y)
		Kit.Tip(choice, label, tip)
		choices[key] = choice
		b.y = b.y - 28
		return choice
	end
	b.Heading("On screen")
	Pick("scanner", "Shows", 230, { { "near", "While enemies are near" }, { "always", "Always" }, { "hand", "Only when I open it" } },
		"It is a list and asks nothing. /dw scan shows or hides it by hand, whatever is chosen here.")
	b.y = b.y - 6
	b.Heading("A click on a name")
	Pick("scannerClick", "Does", 230, { { "target", "Targets them" }, { "attack", "Targets them and attacks" }, { "page", "Opens the Watch page" } },
		"Targets them: one of the game's own buttons lies over each name and runs /targetexact with the whole name, as if you had typed it. "
		.. "Targets them and attacks: /startattack after it. The game targets only players near enough to be drawn around you.")
	b.Note("The game's target buttons cannot change in a fight, so then the window holds still: the names in it keep their buttons, "
		.. "and whoever comes near in the fight is listed below them, clickable when the fight ends. Moving, sizing and scrolling wait too. "
		.. "\"Opens the Watch page\" keeps the window free in fights (from the next /reload, once it has had target buttons).", 5, 380)
	b.Note("Shift-click: kill on sight. Alt-click: ignore. Right-click: a menu.", 1, 380)
	b.y = b.y - 4
	b.Heading("Look")
	Pick("scannerText", "Text size", 160, { { "small", "Small" }, { "normal", "Normal" }, { "large", "Large" } }, "The size of the names and of the columns beside them.")
	Pick("scannerSort", "Order", 230, { { "threat", "Most dangerous first" }, { "newest", "Newest first" }, { "level", "Highest level first" }, { "name", "By name" } },
		"Kill-on-sight names come first in every order, and those your group or guild reports come after the ones you see yourself.")
	Pick("scannerBack", "Background", 160, { { "solid", "Solid" }, { "faint", "Faint" }, { "none", "None" } }, "Faint or none: the world shows through it; the names stay as they are.")

	b.column, b.y = 420, 0
	b.Heading("Columns")
	b.Check("scannerPip", "The threat mark (a coloured dot)", "Its colour says how dangerous they are; the tooltip says it in full.")
	b.Check("scannerLevel", "Level", "\"??\" when the game hides it, far above yours, or nobody knows it.")
	b.Check("scannerClass", "Class, or who reported them", "\"via\" and a first name for those your group or guild reports.")
	b.Check("scannerAge", "How long ago they were seen", "\"now\" for this last minute.")
	b.y = b.y - 8
	b.Heading("Size and place")
	b.Check("scannerFit", "Shrink to the names listed", "Off: it keeps the height you dragged it to, however few are near.")
	b.Check("scannerLock", "Lock it where it stands", "Ticked: it cannot be dragged or sized.")
	local reset = Kit.Button(frame, "First Size and Place", 200, 24, "plain")
	reset:SetPoint("TOPLEFT", frame, "TOPLEFT", b.column, b.y - 2)
	reset:SetScript("OnClick", function()
		local ok, why = ns.Scanner.Reset()
		ns.Print(ok and "The watch window is back at its first size and place." or why)
	end)
	Kit.Tip(reset, "First size and place", "Bottom left of the screen, " .. Config.SCANNER_ROWS .. " names tall, as installed.")
	local open = Kit.Button(frame, "Show or Hide It", 150, 24, "plain")
	open:SetPoint("LEFT", reset, "RIGHT", 8, 0)
	open:SetScript("OnClick", function() ns.Scanner.Show() end)
	Kit.Tip(open, "Show or hide it", "/dw scan does the same.")
	b.y = b.y - 34
	b.Note("Drag its bottom-right corner to size it, and the window itself to move it. The mouse wheel over it scrolls when more are near than fit.", 2, 370)
	windowNote = b.Note("", 3, 370)
end

ns.Hub.AddTab({ key = "sounds", title = "Sounds", section = "settings", order = 6, build = BuildSounds, refresh = DrawAll })
ns.Hub.AddTab({ key = "watchwindow", title = "Watch Window", section = "settings", order = 8, build = BuildWindow, refresh = DrawWindow })
ns.Hub.AddTab({ key = "places", title = "Places", section = "settings", order = 9, build = BuildPlaces, refresh = DrawPlaces })
ns.Hub.AddTab({ key = "enemies", title = "Enemy Watch", was = "Enemies", section = "settings", order = 7, build = BuildEnemies, refresh = DrawAll })
ns.Listen("SETTING_CHANGED", function(key)
	if key ~= "lastTab" then
		ns.Hub.Refresh("sounds")
		ns.Hub.Refresh("enemies")
		ns.Hub.Refresh("places")
		ns.Hub.Refresh("watchwindow")
	end
end)
ns.Listen("SPY_CHANGED", function()
	ns.Hub.Refresh("enemies")
	ns.Hub.Refresh("places")
end)
