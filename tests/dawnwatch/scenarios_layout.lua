-- Scenarios for 0.28.0 : the sidebar in three groups (You, Guild, Leading) and a Find box over the pages (the
-- user, 2026-12-04: "some sections are hard to find, such as the gear page under raids", then, of the three
-- layouts in docs\dawnwatch-layouts, "lets do b with the search option added").
-- Joined to scenarios.lua by run.py.

-- Every page in its section, in the sidebar's order.
local PLACES = {
	{ "home", "home" },
	{ "character", "mygear", "guide", "consumables", "gear", "attunements", "wishlist", "achievements", "profile", "uniforms" },
	{ "chat", "chat" },
	{ "guild", "roster", "news", "nearby", "activity", "speedruns", "makeup", "invites", "paths" },
	{ "board", "board", "polls", "needs" },
	{ "rally", "muster", "watch", "patrols", "overlordreport", "leaderboard", "camps", "enemies", "watchwindow", "places" },
	{ "crafting", "artisans", "plan", "requests", "coverage" },
	{ "bank", "bank", "bankstock", "bankrequests", "bankledger" },
	{ "raids", "events", "forming", "myloot", "loothistory" },
	{ "officers", "officers", "versions", "promotions", "guildhistory", "pathrules", "fieldreviews", "guildinfo", "raidplanner" },
	{ "recruiting", "posting", "prospects", "recruits", "interview" },
	{ "settings", "settings", "look", "chatbox", "notices", "automatic", "sounds" },
}

-- The sidebar as it reads from the top : the groups' names (in capitals) and the sections' that show.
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

scenario("layout: every page in its place, the sidebar in three groups, Leading for officers only", function(sim, check)
	local A, B = Guild(sim, 2)
	Officer(sim, A, true)
	Officer(sim, B, false)
	A.ns.Store.Set("devMode", true)

	-- every page where layout B put it, the old pages and words all there
	local keys, want = {}, {}
	for _, page in ipairs(A.ns.Hub.Keys()) do keys[#keys + 1] = page.section .. ":" .. page.key end
	for _, place in ipairs(PLACES) do
		for index = 2, #place do want[#want + 1] = place[1] .. ":" .. place[index] end
	end
	check(table.concat(keys, " ") == table.concat(want, " "), "every page in its section, in order", table.concat(keys, " "))
	check(#keys == 61, "61 pages including the dev features and three test tabs (0.41.0: My Gear, 0.43.0: Speedruns, 0.45.0: Consumables)", #keys)

	-- an officer : the three groups, every section
	A:slash("/dw home")
	check(Sidebar(sim, A) == "YOU, Home, Character, GUILD, Chat, Members, Board, Rally, Crafting, Bank, Events & Loot, LEADING, Officers, Recruiting, Settings",
		"an officer's sidebar: You, Guild and Leading, with Settings at the foot", Sidebar(sim, A))
	check(A.env.DawnwatchHub.side and A:button("Leading").state:GetText() == "Fold", "an officer's Leading is open, and can be folded")
	A:click("Character")
	check(A.ns.Hub.Current() == "mygear" and A:button("Gear Guide") ~= nil and A:button("Gear") ~= nil and A:button("Attunements") ~= nil and A:button("Wishlist") ~= nil
		and A:button("Achievements") ~= nil and A:button("My Profile") ~= nil, "Character opens on My Gear (0.41.0), with the Gear Guide, Gear, Attunements, Wishlist, Achievements and My Profile beside it")
	A:click("Gear")
	check(A.ns.Hub.Current() == "gear", "Gear is one click from Character")
	A:click("Events & Loot")
	check(A.ns.Hub.Current() == "events" and A:button("My Loot") ~= nil and A:button("Guild Loot") ~= nil and A:button("Reserves") == nil and A:button("Gear") == nil,
		"Events & Loot: Events, My Loot and Guild Loot, nothing of the raid tools, and no gear")
	check(A:button("Raid Tools") == nil, "no Raid Tools section (0.31.0)")
	A:click("Officers")
	check(A:button("Versions") ~= nil, "Versions is under Officers")
	A:click("Settings")
	check(A.ns.Hub.Current() == "settings" and A:button("General") ~= nil and A:button("Enemy Watch") == nil and A:button("Versions") == nil, "Settings opens on General, without the enemy watch or Versions")

	-- a member : nothing of Leading is theirs since 0.31.0 (its Raid Tools went), so it does not show at all ; unless
	-- (0.40.0) their rank may invite, which gives them Recruiting's Post
	B.canInvite = false
	B:slash("/dw home")
	check(Sidebar(sim, B) == "YOU, Home, Character, GUILD, Chat, Members, Board, Rally, Crafting, Bank, Events & Loot, Settings", "a member's sidebar: no Leading", Sidebar(sim, B))
	check(B:button("Leading") == nil, "no Leading heading for a member")
	B.canInvite = true
	B:slash("/dw home")
	check(Sidebar(sim, B) == "YOU, Home, Character, GUILD, Chat, Members, Board, Rally, Crafting, Bank, Events & Loot, LEADING, Recruiting, Settings",
		"a member whose rank may invite: Leading with Recruiting", Sidebar(sim, B))
	B:click("Recruiting")
	check(B.ns.Hub.Current() == "posting" and B:button("Prospects") == nil and B:button("Recruits") == nil and B:button("Interview") == nil,
		"which holds Post only")
	B.canInvite = false
	-- an officer folds Leading : its name kept, the sections away
	A:slash("/dw home")
	A:click("Leading")
	check(Sidebar(sim, A) == "YOU, Home, Character, GUILD, Chat, Members, Board, Rally, Crafting, Bank, Events & Loot, LEADING, Settings"
		and A:button("Leading").state:GetText() == "Show", "folded, Leading keeps its name and says it can be shown", Sidebar(sim, A))
	A:reload()
	A:slash("/dw home")
	check(A:button("Officers") == nil and A.ns.Store.db.hub.groups.leading == "folded", "and stays folded after a reload")
	-- something waiting in a folded section is counted on the group's name, so that nothing is missed
	check(A:button("Leading").count:GetText() == "", "nothing waits in Leading yet", A:button("Leading").count:GetText())
	local trial = A.ns.Recruits.Add("Lia Brightwater")
	A.ns.Recruits.Set(trial, { status = "T", trial = A.ns.Now() - 8 * 86400 })
	sim.advance(2)
	A:slash("/dw home")
	check(A:button("Leading").count:GetText() == "1", "a recruit's check-in due is counted on the folded Leading", A:button("Leading").count:GetText())
	-- the page on screen keeps its section in the sidebar, folded or not
	A:slash("/dw recruits")
	check(A.ns.Hub.Current() == "recruits" and A:button("Recruiting") ~= nil, "/dw recruits opens it all the same, and its section shows while it is open")
	A:click("Home")
	check(A:button("Recruiting") == nil, "and folds away again once another page is open")
	A:click("Leading")
	check(A:button("Officers") ~= nil and A:button("Recruiting") ~= nil and A.ns.Store.db.hub.groups.leading == "open", "a second click shows it again")

	-- the old words still lead somewhere
	for word, page in pairs({ insights = "activity", events = "events", camps = "camps", loot = "loothistory", gargul = "loothistory", muster = "muster", calls = "muster",
		enemies = "enemies", makeup = "makeup", needs = "needs", history = "loothistory", gear = "gear", guide = "guide", settings = "settings" }) do
		A:slash("/dw " .. word)
		check(A.ns.Hub.Current() == page, "/dw " .. word .. " opens " .. page, A.ns.Hub.Current())
	end
	for word, section in pairs({ character = "character", members = "guild", guild = "guild", raids = "raids" }) do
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
	check(First(A, "gear") == "gear" and First(A, "gear guide") == "guide", "a page's name: gear, gear guide")
	check(First(A, "enchant") == "gear", "what a page holds: enchant finds Gear", First(A, "enchant"))
	check(First(A, "muster") == "muster" and First(A, "loot history") == "loothistory" and First(A, "makeup") == "makeup", "a page's old name: muster, loot history, makeup")
	check(First(A, "gargul") == "loothistory" and First(A, "bis") == "guide" and First(A, "dkp") == nil and First(A, "sr") == nil,
		"its /dw words: gargul, bis ; none of the raid tools' (0.31.0)", First(A, "dkp"))
	check(First(A, "events & loot") == "events" and First(A, "raids & events") == "events", "a section's name lists its pages, and its old name (0.40.0)", First(A, "events & loot"))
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
	check(A:button("find: Gear") ~= nil and A:button("find: Gear").dwStyle == "crimson", "typing lists the pages found, the first marked")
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

	-- Go To : the menu a right click opens, where it can be seen, with the groups as headings
	A:click("Go To")
	check(A:button("menu: YOU") ~= nil and A:button("menu: GUILD") ~= nil and A:button("menu: LEADING") ~= nil, "with the sidebar's groups as headings, in capitals as there")
	check(A.ns.Kit.MenuOpen() == "Go to" and A:button("menu: Character") ~= nil and A:button("menu: Events & Loot") ~= nil and A:button("menu: Wishlist") ~= nil,
		"Go To opens the menu of every section, and the pages of the one on screen")
	A:click("menu: Events & Loot")
	check(select(2, Hub.Current()) == "raids" and Hub.Current() == "loothistory", "(to Events & Loot, on the page of it last looked at)")
	B.canInvite = false -- (0.40.0 : a member whose rank may invite has Recruiting's Post)
	B:slash("/dw home")
	B:click("Go To")
	check(B:button("menu: LEADING") == nil and B:button("menu: Officers") == nil, "a member's menu has nothing of Leading")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)
