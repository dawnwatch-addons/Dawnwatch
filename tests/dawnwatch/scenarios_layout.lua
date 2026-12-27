-- Scenarios for the sidebar : since 0.47.0 one list, the open section's pages under its name and no tabs (the user,
-- 2026-12-25: "there's a lot of tabs inside of the tabs", then of the three layouts in docs\dawnwatch-layouts\
-- sections.html "lets do c") ; and the Find box over the pages (0.28.0). Joined to scenarios.lua by run.py.

-- Every page in its section, in the sidebar's order.
local PLACES = {
	{ "home", "home" },
	{ "character", "mygear", "guide", "consumables", "wishlist", "myloot", "attunements", "profile", "uniforms" },
	{ "guild", "roster", "chat", "board", "polls", "news", "gear", "activity", "makeup", "nearby", "paths" },
	{ "hiscores", "kosboard", "patrolpoints", "speedruns", "achievements" },
	{ "raids", "events", "forming", "needs", "loothistory" },
	{ "crafting", "artisans", "plan", "requests", "coverage", "bank", "bankstock", "bankrequests", "bankledger" },
	{ "rally", "muster", "watch", "koslist", "avoid", "camps", "patrols", "overlordreport" },
	{ "officers", "officers", "promotions", "fieldreviews", "pathrules", "guildhistory", "guildinfo", "raidplanner", "versions" },
	{ "recruiting", "posting", "prospects", "recruits", "interview", "invites" },
	{ "settings", "settings", "sharing", "look", "chatbox", "notices", "automatic", "sounds", "enemies", "watchwindow", "places" },
}

-- The sidebar as it reads from the top : the sections, and the open one's pages.
local function Sidebar(sim, client)
	local side = client.env.DawnwatchHub.side
	local shown = {}
	for _, widget in ipairs(client.widgets) do
		if widget._parent == side and widget._kind == "Button" and sim.visible(widget) then
			local label = rawget(widget, "dwLabel")
			local says = label and label:GetText() or string.upper(rawget(widget, "dwSays") or "?")
			shown[#shown + 1] = { says, sim.rect(widget)[4] }
		end
	end
	table.sort(shown, function(a, b) return a[2] > b[2] end)
	local out = {}
	for index, item in ipairs(shown) do out[index] = item[1] end
	return table.concat(out, ", ")
end

local function Officer(sim, client, on)
	client.rankIndex = on and 0 or 3
	client:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(3)
end

scenario("layout: every page in its place, one section open at a time, Officers for officers only", function(sim, check)
	local A, B = Guild(sim, 2)
	Officer(sim, A, true)
	Officer(sim, B, false)
	A.ns.Store.Set("devMode", true)

	-- every page where layout C put it, the old pages and words all there
	local keys, want = {}, {}
	for _, page in ipairs(A.ns.Hub.Keys()) do keys[#keys + 1] = page.section .. ":" .. page.key end
	for _, place in ipairs(PLACES) do
		for index = 2, #place do want[#want + 1] = place[1] .. ":" .. place[index] end
	end
	check(table.concat(keys, " ") == table.concat(want, " "), "every page in its section, in order", table.concat(keys, " "))
	check(#keys == 65, "65 pages including the dev features and three test tabs (0.41.0: My Gear, 0.43.0: Speedruns, 0.45.0: Consumables, 0.46.0: KOS List, Avoid List, 0.48.0: Kill on Sight, Sharing)", #keys)

	-- an officer : every section, closed but for the one on screen
	A:slash("/dw home")
	check(Sidebar(sim, A) == "Home, Me, Guild, Hiscores, Events & Groups, Crafting & Bank, War, Officers, Recruiting, Settings",
		"an officer's sidebar, with Settings at the foot", Sidebar(sim, A))
	A:click("Hiscores")
	check(A.ns.Hub.Current() == "kosboard" and Sidebar(sim, A) == "Home, Me, Guild, Hiscores, Kill on Sight, Patrol Points, Speedruns, Achievements, Events & Groups, Crafting & Bank, War, Officers, Recruiting, Settings",
		"a click opens Hiscores: the boards stand under it", Sidebar(sim, A))
	check(A:button("Kill on Sight").dwStyle == "crimson" and A:button("Hiscores").dwStyle == "plain", "the page on screen is the one marked")
	A:click("Achievements")
	check(A.ns.Hub.Current() == "achievements" and A:button("Achievements").dwStyle == "crimson" and A:button("Kill on Sight").dwStyle == "plain", "a click on a page opens it")
	A:click("War")
	check(A.ns.Hub.Current() == "muster" and A:button("Speedruns") == nil and A:button("KOS List") ~= nil and A:button("Avoid List") ~= nil,
		"another section opens, and the first one closes")
	A:click("Officers")
	check(A.ns.Hub.Current() == "officers" and A:button("Notices & Profile") ~= nil and A:button("Versions") ~= nil, "Officers opens on Notices & Profile")
	A:click("Settings")
	check(A.ns.Hub.Current() == "settings" and A:button("General") ~= nil and A:button("Enemy Watch") ~= nil and A:button("Watch Window") ~= nil and A:button("Places") ~= nil
		and Sidebar(sim, A):find("Recruiting, Settings, General", 1, true) ~= nil, "Settings opens in its turn, with the enemy watch's switches", Sidebar(sim, A))

	-- a page has the room the tabs took
	local page, hub = nil, sim.rect(A.env.DawnwatchHub)
	for _, widget in ipairs(A.widgets) do if rawget(widget, "dwPage") == "settings" then page = sim.rect(widget) end end
	check(page and hub[4] - page[4] < 125, "the page begins right under the band", page and hub[4] - page[4])

	-- what waits : beside the closed section, and beside the page once it is open
	local trial = A.ns.Recruits.Add("Lia Brightwater")
	A.ns.Recruits.Set(trial, { status = "T", trial = A.ns.Now() - 8 * 86400 })
	sim.advance(2)
	A:slash("/dw home")
	local function Waits(name)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "FontString" and sim.visible(widget) and widget._parent and rawget(widget._parent, "dwLabel")
				and widget._parent.dwLabel ~= widget and widget._parent.dwLabel._text == name and (widget._text or "") ~= "" then return widget._text end
		end
	end
	check(Waits("Recruiting") == "1", "a recruit's check-in due is counted beside Recruiting", Waits("Recruiting"))
	A:slash("/dw prospects")
	check(Waits("Recruits") == "1" and Waits("Recruiting") == nil, "and beside Recruits once the section is open", Waits("Recruits"))

	-- a member : no Officers ; Recruiting holds Invites, and Post for a rank that may invite (0.40.0)
	B.canInvite = false
	B:slash("/dw home")
	check(Sidebar(sim, B) == "Home, Me, Guild, Hiscores, Events & Groups, Crafting & Bank, War, Recruiting, Settings", "a member's sidebar: no Officers", Sidebar(sim, B))
	B:click("Recruiting")
	check(B.ns.Hub.Current() == "invites" and B:button("Post") == nil and B:button("Prospects") == nil, "a member's Recruiting: Invites", B.ns.Hub.Current())
	B.canInvite = true
	B:slash("/dw posting")
	check(B.ns.Hub.Current() == "posting" and B:button("Invites") ~= nil and B:button("Prospects") == nil and B:button("Recruits") == nil and B:button("Interview") == nil,
		"a member whose rank may invite has Post as well, and nothing of the officers'")
	B.canInvite = false

	-- the old words still lead somewhere
	for word, page in pairs({ insights = "activity", events = "events", camps = "camps", loot = "loothistory", gargul = "loothistory", muster = "muster", calls = "muster",
		leaderboard = "kosboard", points = "patrolpoints", standing = "patrolpoints", sharing = "sharing", enemies = "enemies", makeup = "makeup", needs = "needs", history = "loothistory", gear = "gear", guide = "guide", settings = "settings" }) do
		A:slash("/dw " .. word)
		check(A.ns.Hub.Current() == page, "/dw " .. word .. " opens " .. page, A.ns.Hub.Current())
	end
	for word, section in pairs({ character = "character", members = "guild", guild = "guild", raids = "raids", war = "rally", hiscores = "hiscores", highscores = "hiscores", me = "character" }) do
		A:slash("/dw " .. word)
		check(select(2, A.ns.Hub.Current()) == section, "/dw " .. word .. " opens the " .. section .. " section", select(2, A.ns.Hub.Current()))
	end
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("layout: Find a page by its name, its old name or what it holds ; Go To lists every section", function(sim, check)
	local A, B = Guild(sim, 2)
	Officer(sim, A, true)
	Officer(sim, B, false)
	local Hub = A.ns.Hub
	local function First(client, text)
		local hits = client.ns.Hub.Find(text)
		return hits[1] and hits[1].key or nil, hits
	end
	check(First(A, "gear") == "gear" and First(A, "gear guide") == "guide", "a page's name: gear (Guild Gear's old one), gear guide")
	check(First(A, "guild leaderboard") == "patrolpoints" and First(A, "sharing") == "sharing" and First(A, "kos") ~= nil and First(A, "avoid") == "avoid", "the leaderboard by its old name, the avoid list")
	check(First(A, "notices") == "notices", "a name typed whole comes before a longer one that begins with it: Notices, then Notices & Profile", First(A, "notices"))
	check(First(A, "enchant") == "gear", "what a page holds: enchant finds Gear", First(A, "enchant"))
	check(First(A, "muster") == "muster" and First(A, "loot history") == "loothistory" and First(A, "makeup") == "makeup", "a page's old name: muster, loot history, makeup")
	check(First(A, "gargul") == "loothistory" and First(A, "bis") == "guide" and First(A, "dkp") == nil and First(A, "sr") == nil,
		"its /dw words: gargul, bis ; none of the raid tools' (0.31.0)", First(A, "dkp"))
	check(First(A, "events & groups") == "events" and First(A, "events & loot") == "events" and First(A, "raids & events") == "events", "a section's name lists its pages, and its old name (0.40.0)", First(A, "events & loot"))
	local _, many = First(A, "a")
	check(#many == 0, "one letter finds nothing")
	_, many = First(A, "the")
	check(#many == 8, "eight at most", #many)
	check(First(A, "zzyzx") == nil, "nonsense finds nothing")
	check(First(A, "prospects") == "prospects" and First(B, "prospects") == nil, "an officers' page is found by officers only")

	-- the box on the band
	A:slash("/dw home")
	local hub = A.env.DawnwatchHub
	local find, rally, goTo, name = sim.rect(A:box("hub-search")), sim.rect(A:button("Rally for Backup")), sim.rect(A:button("Go To")), sim.rect(hub.under)
	check(find[3] <= rally[1] and goTo[3] <= find[1] and name[3] <= goTo[1], "Go To, Find and Rally for Backup stand in a row, right of the guild's name",
		string.format("name %d, go to %d-%d, find %d-%d, rally %d", name[3], goTo[1], goTo[3], find[1], find[3], rally[1]))
	check(A:sees("Crimson Dawn  -  Theramore Garrison"), "which still reads whole")
	A:type("hub-search", "enchant")
	check(A:button("find: Guild Gear") ~= nil and A:button("find: Guild Gear").dwStyle == "crimson", "typing lists the pages found, the first marked")
	A:enter("hub-search")
	check(Hub.Current() == "gear" and A:box("hub-search"):GetText() == "" and not hub.found:IsShown(), "Enter opens the first, and empties the box")
	A:type("hub-search", "loot history")
	A:click("find: Guild Loot")
	check(Hub.Current() == "loothistory" and not hub.found:IsShown(), "a click opens the one clicked")
	A:type("hub-search", "zzyzx")
	check(A:button("find: nothing") ~= nil and A:sees("No page has that in its name or what it holds."), "nothing found is said")
	A:enter("hub-search")
	check(Hub.Current() == "loothistory", "and Enter then stays on the page")
	A:type("hub-search", "camps")
	A:box("hub-search")._scripts.OnEscapePressed(A:box("hub-search"))
	check(A:box("hub-search"):GetText() == "" and not hub.found:IsShown(), "Escape empties the box and closes the list")
	A:type("hub-search", "points")
	A:click("Home")
	check(not hub.found:IsShown(), "another page closes the list")
	A:slash("/dw find wishlist")
	check(A:box("hub-search"):GetText() == "wishlist" and A:button("find: Wishlist") ~= nil, "/dw find puts the words in the box and lists the pages")
	A:enter("hub-search")
	check(Hub.Current() == "wishlist", "(Enter: Wishlist)")

	-- Go To : the menu a right click opens, where it can be seen
	A:click("Go To")
	check(A.ns.Kit.MenuOpen() == "Go to" and A:button("menu: Me") ~= nil and A:button("menu: Hiscores") ~= nil and A:button("menu: Events & Groups") ~= nil and A:button("menu: Wishlist") ~= nil,
		"Go To opens the menu of every section, and the pages of the one on screen")
	A:click("menu: Events & Groups")
	check(select(2, Hub.Current()) == "raids" and Hub.Current() == "loothistory", "(to Events & Groups, on the page of it last looked at)")
	B.canInvite = false -- (0.40.0 : a member whose rank may invite has Recruiting's Post)
	B:slash("/dw home")
	B:click("Go To")
	check(B:button("menu: Officers") == nil and B:button("menu: Recruiting") ~= nil, "a member's menu has no Officers")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("layout: Sharing has every switch for what goes to the guild, and they are the pages' own", function(sim, check)
	local A = Guild(sim, 1)
	A:slash("/dw sharing")
	check(A.ns.Hub.Current() == "sharing" and (A:sees("Shared until you switch it off") or A:sees("SHARED UNTIL YOU SWITCH IT OFF")), "/dw sharing opens the page")
	for label, key in pairs({ ["My recipes and professions"] = "shareRecipes", ["My gear"] = "shareGear", ["My attunements"] = "shareAttune", ["My rare finds"] = "shareLoot",
		["Auction prices"] = "sharePrices", ["My kill-on-sight marks"] = "kosShare", ["Enemies I see"] = "spyTell",
		["My levelling times"] = "sharePlayed", ["My profile"] = "shareProfile", ["My location"] = "shareLocation" }) do
		local before = A.ns.Store.Setting(key) and true or false
		A:click(label)
		check((A.ns.Store.Setting(key) and true or false) == not before, label .. " switches " .. key)
		A:click(label)
		check((A.ns.Store.Setting(key) and true or false) == before, label .. " switches it back")
	end
	-- a share setting with no switch here would be one nobody finds
	for key, value in pairs(A.ns.DefaultSettings) do
		if type(value) == "boolean" and key:find("^share") then check(({ shareRecipes = 1, shareGear = 1, shareAttune = 1, shareLoot = 1, sharePrices = 1, sharePlayed = 1, shareProfile = 1, shareLocation = 1 })[key] ~= nil, key .. " is on the Sharing page") end
	end
	A:click("My levelling times")
	A:slash("/dw speedruns")
	check(A.ns.Store.Setting("sharePlayed") == true, "ticked on Sharing, it is on for Speedruns")
	A:slash("/dw settings")
	check(not A:sees("My gear"), "General has none of them any more")
	check(#A.errors == 0, "none of it raised an error", A.errors[1])
end)
