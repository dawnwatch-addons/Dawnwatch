-- Dawnwatch: /dw and its words, and the entry in the game's addon list by the minimap.
local ADDON, ns = ...

local U, Geo, Store = ns.Util, ns.Geo, ns.Store

local Commands = ns.Part("Commands")

local HELP = {
	"/dw - open or close the hub",
	"/dw rally - call the guild for backup (a draft; nothing is sent until you confirm)",
	"/dw find <words> - find a page by its name, its old name or what it holds",
	"/dw muster (or calls) - the board of calls and who rides",
	"/dw patrols, overlordreport, leaderboard - field assignments and guild points",
	"/dw raidplanner - open the private officer raid lineup planner",
	"/dw uniforms - Crimson Dawn dress-up guide, on your own character in 3D",
	"/dw secure - mark your own call secured",
	"/dw home; me: mygear, guide, consumables, wishlist, myloot (also rolls), attunements, profile, uniforms - open that page",
	"/dw guild: roster, chat, board, polls, news, gear, activity, makeup, nearby, paths",
	"/dw hiscores: leaderboard (also kosboard), speedruns, achievements - who is best at what",
	"/dw war: muster, watch, koslist, avoid, camps, patrols, overlordreport - calls, enemies and field camps",
	"/dw crafting: artisans, plan, requests, coverage, bank (the vault, slot by slot), stock (one list), bankrequests, bankledger (officers and bankers)",
	"/dw raids (Events & Groups): events, forming, needs, loothistory (also loot, guildloot) - guild events, groups forming now, who wants help, the guild's loot",
	"/dw officers, promotions, guildhistory, pathrules; recruiting: post (the guild's ads; also for the ranks that may invite), prospects (players without a guild), recruits, interview, invites - for officers",
	"/dw settings, look, chatbox, notices, automatic, sounds, enemies, watchwindow, places - the switches",
	"/dw camp - report a field camp where you stand, or update yours (a campfire you light reports itself)",
	"/dw farm - show or hide the farm list of your plan on screen",
	"/dw sound on|off - the sound of an incoming call",
	"/dw share on|off - sharing your location with the guild",
	"/dw test - a made-up call on this computer only, to see the banner and the pin",
	"/dw test <map> <x> <y> - the same at a place of your choosing (x and y as on the map, 0 to 100)",
	"/dw diag - what this client allows Dawnwatch to do",
	"/dw text smaller|normal|larger|largest - the size of Dawnwatch's letters; /dw look for the window, zoom and picture",
	"/dw reset window - the window's first size, zoom and place",
	"/dw versions - (officers, developer mode on the General page of Settings) everyone's Dawnwatch version, and the version on CurseForge",
}

-- other words for a page ; every page and section also answers to its own key (/dw roster, /dw crafting)
local ALIAS = { avoidlist = "avoid", blacklist = "avoid", ninjas = "avoid", kill = "koslist", leaderboard = "kosboard", standing = "patrolpoints", points = "patrolpoints", sharing = "sharing", privacy = "sharing", campaigns = "patrols", crafts = "artisans", options = "settings", calls = "muster", groups = "forming", lfg = "forming", vault = "bank", ledger = "bankledger", stock = "bankstock", items = "bankstock", raid = "raids",
	auto = "automatic", planner = "plan", mats = "plan", crafters = "artisans", craft = "artisans",
	wish = "wishlist", loot = "loothistory", gargul = "loothistory", awards = "loothistory",
	history = "loothistory", guildloot = "loothistory", rolls = "myloot", myrolls = "myloot", mydrops = "myloot", recruit = "recruits", version = "versions", dev = "versions", classes = "makeup", online = "activity", goals = "needs", window = "look",
	post = "posting", ads = "posting", ad = "posting", prospect = "prospects", who = "prospects", recruitment = "recruiting",
	bell = "notices", quiet = "notices", reminders = "notices",
	-- 0.28.0 : the words of sections that went away, and of the new ones and new names
	insights = "activity", roles = "makeup", helpwanted = "needs", char = "character", me = "character",
	members = "guild", war = "rally", highscores = "hiscores", hiscore = "hiscores", scores = "hiscores", leaderboards = "hiscores", general = "settings", enemy = "enemies", scanner = "watchwindow", targets = "watchwindow",
	gearguide = "guide", bis = "guide",
	consumable = "consumables", consumes = "consumables", flasks = "consumables", flask = "consumables", elixirs = "consumables", food = "consumables", potions = "consumables",
	-- 0.32.0 : the guild's paths, and what the game shows the guild
	ranks = "paths", rank = "paths", promotion = "paths", path = "paths", promote = "promotions", pathsetup = "pathrules",
	rules = "pathrules", info = "guildinfo", ginfo = "guildinfo", guildnews = "guildinfo",
	-- 0.34.0 : KinFolk's records imported (Paths Setup), and the guild anniversaries on News
	kinfolk = "pathrules", import = "pathrules", guildlog = "guildhistory", joins = "guildhistory", departures = "guildhistory", record = "promotions", anniversaries = "news", anniversary = "news" }
Commands.ALIAS = ALIAS -- for the hub's Find

-- More words, added by the parts that own them : Commands.Add("poll", function(rest) ... end, "help line")
local extra = {}
function Commands.Add(word, fn, help)
	extra[word] = fn
	if help then HELP[#HELP + 1] = help end
end

local function OnOff(word, key, label)
	if word ~= "on" and word ~= "off" then
		return ns.Print(label .. " is " .. (Store.Setting(key) and "on" or "off") .. ".")
	end
	Store.Set(key, word == "on")
	ns.Print(label .. " is now " .. word .. ".")
end

-- A made-up call that never leaves this computer.
function Commands.Test(rest)
	local map, x, y = rest:match("^(%d+) +([%d%.]+) +([%d%.]+)")
	local site
	if map then
		site = { map = tonumber(map), x = tonumber(x) / 100, y = tonumber(y) / 100, place = "" }
		if not Geo.Valid(site.map, site.x, site.y) then return ns.Print("That is not a place: /dw test <map number> <x 0-100> <y 0-100>") end
	else
		local here = Geo.Here()
		if not here then return ns.Print("No map position here. Try /dw test <map number> <x> <y>.") end
		-- a little way off, so the pin is not under the player's own arrow
		site = { map = here.map, x = U.Clamp(here.x + 0.06, 0.02, 0.98), y = U.Clamp(here.y - 0.05, 0.02, 0.98), place = here.place }
	end
	ns.Rally.Test(site, { name = "Test Raider", class = "ROGUE", level = 40 })
	ns.Print("That was a test call. Nothing was sent to the guild.")
end

function Commands.Run(text)
	local word, rest = U.Trim(text or ""):match("^([^ ]*) *(.-)$")
	word = U.Fold(word or "")
	if word == "" then
		ns.Hub.Toggle()
	elseif word == "rally" or word == "backup" then
		ns.RallyDraft.Open()
	elseif word == "secure" or word == "secured" then
		local mine = ns.Rally.Mine()
		if not mine then return ns.Print("You have no open call.") end
		local ok, why = ns.Rally.Secure(mine.id)
		if not ok then ns.Print(why) end
	elseif word == "find" then
		ns.Hub.Search(rest)
	elseif word == "camp" then
		ns.CampReport.Open()
	elseif word == "farm" then
		local on = not Store.Setting("farmTracker")
		Store.Set("farmTracker", on)
		ns.Print(on and (ns.Plan.Needs().missing > 0 and "The farm list is on screen." or "The farm list shows while your plan is short of something. /dw plan")
			or "The farm list is hidden.")
	elseif word == "raidplanner" or word == "raidplan" then
		if ns.RaidPlanner.CanOpen() then ns.Hub.Open("raidplanner") end
		ns.RaidPlanner.Open()
	elseif extra[word] then
		extra[word](rest)
	elseif ns.Hub.Has(ALIAS[word] or word) then
		ns.Hub.Open(ALIAS[word] or word)
	elseif word == "sound" then
		OnOff(U.Fold(rest), "sound", "The sound of an incoming call")
	elseif word == "share" then
		OnOff(U.Fold(rest), "shareLocation", "Sharing your location")
	elseif word == "test" then
		Commands.Test(rest)
	elseif word == "diag" then
		ns.Diag.Run()
	elseif word == "reset" and U.Fold(rest):find("^window") then
		ns.Hub.ResetWindow()
		ns.Print("The window is back to its first size, 100% zoom, in the middle of the screen.")
	elseif word == "text" then
		local sizes = { smaller = -1, small = -1, normal = 0, larger = 1, large = 1, largest = 2 }
		local size = sizes[U.Fold(rest)]
		if not size then return ns.Print("/dw text smaller | normal | larger | largest") end
		Store.Set("textSize", size)
		ns.Print("Text size: " .. U.Fold(rest) .. ".")
	else
		for _, line in ipairs(HELP) do ns.Print(line) end
	end
end

SLASH_DAWNWATCH1 = "/dw"
SLASH_DAWNWATCH2 = "/dawnwatch"
SlashCmdList["DAWNWATCH"] = function(text) ns.Safely(Commands.Run, text) end

-- The game's list of addons by the minimap.
function Dawnwatch_OnAddonCompartmentClick()
	ns.Hub.Toggle()
end

-- Parts that live in files added by an update. The game does not load a file that was not there when it was
-- started, so after an update taken in with /reload they are missing until the game is started again.
function Commands.Missing()
	local missing = {}
	for _, part in ipairs({ "Sounds", "Spy", "Scanner", "Plan", "Prices", "Achievements", "Attunements", "Gear", "Sheets", "Wishlist", "LootLog", "Recruits", "Activity", "Versions", "Posting", "Prospects", "Welcome", "Keys", "Invites", "InviteDialog", "Guide", "Consumables", "History", "Drops", "Trades", "Patrols", "Overlord", "Heraldry", "Forming", "NativeGroups", "VaultLedger", "RaidPlanner", "KosBoard", "KosBoardView", "Avoid", "AvoidWarning" }) do
		if not ns[part] then missing[#missing + 1] = part end
	end
	return missing
end

function Commands.Ready()
	if #Commands.Missing() > 0 then
		ns.After(4, function()
			ns.Print("|cffff6a5aDawnwatch was updated while the game was running, and part of it could not be loaded.|r Close the game and start it again: /reload is not enough for new files.")
		end)
	end
	ns.After(8, function()
		local open = 0
		for _, call in ipairs(ns.Rally.List()) do
			if ns.Rally.State(call) == "open" then open = open + 1 end
		end
		if open > 0 then ns.Notify("calls", open .. (open == 1 and " call is" or " calls are") .. " open. /dw muster") end
	end)
end
