-- Scenarios for 0.17.0 : the Look page (the window, the picture in the band at the top, the names over it) and
-- Auctionator's shopping list from the Plan page. Joined to scenarios.lua by run.py.

scenario("look: choose any named class theme and keep My class", function(sim, check)
	local A = Guild(sim, 1)
	local labels = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
	local current = "Dark stone"
	for _, label in ipairs(labels) do
		local style = label:lower()
		A:slash("/dw look")
		A:click(current .. "  v")
		check(A:button(label) ~= nil, label .. " appears in the window style picker")
		A:click(label)
		A:reload()
		A:slash("/dw look")
		check(A.ns.Store.Setting("look") == style and A.ns.Kit.classTheme == label:upper(),
			label .. " applies and is retained after reload")
		local texture = A.env.DawnwatchHub.banner._texture
		check(texture == "Interface\\AddOns\\Dawnwatch\\Media\\banner_" .. style .. ".tga", label .. " renders its banner", texture)
		local accent = A.ns.Config.CLASS_THEME_BY_STYLE[style][3]
		check(math.abs(A.ns.Kit.C.gold[1] - (.23 + accent[1] * .74)) < .001, label .. " applies its palette")
		current = label
	end
	A:click("Warrior  v")
	A:click("My class")
	A:reload()
	A:slash("/dw look")
	check(A.ns.Kit.classTheme == "DRUID", "My class still follows the player's class")
end)

scenario("look: class themes coexist with Crimson Hall and the original looks", function(sim, check)
	local A = Guild(sim, 1)
	A.ns.Store.Set("look", "rogue")
	A:reload()
	A:slash("/dw look")
	local hub = A.env.DawnwatchHub
	check(sim.visible(hub.dwHallStandards[1]), "class theme does not turn off the flowing ribbons")
	A:click("Window style default  v")
	A:click("Theramore at dawn")
	check(A.ns.Store.Setting("bannerArt") == "theramore" and hub.banner._texture == "Interface\\AddOns\\Dawnwatch\\Media\\banner",
		"Theramore remains selectable while a class palette is active")
	A:click("Ribbon  v")
	A:click("Compact")
	A:reload()
	A:slash("/dw look")
	check(A.ns.Kit.classTheme == "ROGUE" and not rawget(A.env.DawnwatchHub, "dwHallStandards"), "Compact is independent of the class palette")
	A:click("Rogue  v")
	A:click("Parchment")
	A:reload()
	A:slash("/dw look")
	check(A.ns.Kit.Paper() and not A.ns.Kit.classTheme, "Parchment still works without a class palette")
end)

scenario("look: the picture at the top and the names over it are the player's to choose", function(sim, check)
	local A, B = Guild(sim, 2)
	local X = sim.client("Odo Fenn", { guild = "Lantern Watch" })
	sim.advance(30)
	A:slash("/dw look")
	local hub = A.env.DawnwatchHub
	local band = hub.banner
	check(A.ns.Hub.Current() == "look" and hub.under._text == "Crimson Dawn  -  Theramore Garrison", "the Look page ; the guild Dawnwatch was made for shows its garrison", hub.under._text)
	local crop = hub.bandHeight / math.max(hub.bandWidth, 1024) * 8
	check(band._texture == "Interface\\AddOns\\Dawnwatch\\Media\\banner" and math.abs(band._coords[3] - (1-crop)/2) < 0.001 and math.abs(band._coords[4] - (1+crop)/2) < 0.001,
		"Theramore at dawn by default, its middle rows shown as before", band._coords and table.concat(band._coords, " "))
	X:slash("/dw look")
	check(X.env.DawnwatchHub.under._text == "Lantern Watch", "another guild shows its own name and no garrison", X.env.DawnwatchHub.under._text)

	-- the names
	A:type("banner-name", "The Crimson Dawn")
	A:enter("banner-name")
	check(hub.under._text == "The Crimson Dawn  -  Theramore Garrison", "a name of the player's own, at once", hub.under._text)
	A:type("banner-place", "Northwatch Hold")
	A:click("Save Names")
	check(hub.under._text == "The Crimson Dawn  -  Northwatch Hold", "and a garrison of their own", hub.under._text)
	A:type("banner-place", "Tol Barad")
	A:type("banner-name", "Dawn")
	A:enter("banner-name")
	check(hub.under._text == "Dawn  -  Tol Barad", "Enter in one box keeps both : what was typed in the other is not lost", hub.under._text)
	A:type("banner-name", "The Crimson Dawn")
	A:type("banner-place", "Northwatch Hold")
	A:enter("banner-place")
	A:type("banner-place", "")
	A:enter("banner-place")
	check(hub.under._text == "The Crimson Dawn", "no garrison at all", hub.under._text)
	A:type("banner-name", "Crimson|cffff0000Red")
	A:enter("banner-name")
	check(hub.under._text == "Crimsoncffff0000Red", "what is typed cannot colour or link anything", hub.under._text)
	A:type("banner-name", "The Crimson Dawn")
	A:enter("banner-name")
	A:reload()
	sim.advance(30)
	A:slash("/dw look")
	hub = A.env.DawnwatchHub
	check(hub.under._text == "The Crimson Dawn" and A:box("banner-name"):GetText() == "The Crimson Dawn", "kept across a reload, and shown in the boxes", hub.under._text)
	local kept = A.ns.Store.Setting("bannerNames")
	check(type(kept["Crimson Dawn"]) == "table" and kept["Crimson Dawn"].name == "The Crimson Dawn" and kept["Crimson Dawn"].place == "", "kept for this guild only")
	A:click("Defaults")
	check(hub.under._text == "Crimson Dawn  -  Theramore Garrison" and next(A.ns.Store.Setting("bannerNames")) == nil, "Defaults: the guild's own name and garrison again", hub.under._text)
	A:type("banner-name", "Crimson Dawn")
	A:enter("banner-name")
	check(next(A.ns.Store.Setting("bannerNames")) == nil, "a name that is the default is not kept as the player's own")

	-- the picture
	band = hub.banner
	A:click("Window style default  v")
	A:click("No picture")
	check(A.ns.Store.Setting("bannerArt") == "plain" and not sim.visible(band), "no picture")
	A:click("No picture  v")
	A:click("The crimson sunrise")
	check(sim.visible(band) and band._texture == "Interface\\AddOns\\Dawnwatch\\Media\\header", "the crimson sunrise of old")
	A:type("banner-file", "guildhall.tga")
	A:click("Use It")
	check(A.ns.Store.Setting("bannerArt") == "own" and band._texture == "Interface\\AddOns\\DawnwatchBanner\\guildhall.tga", "a file name alone is looked for in a folder of its own", tostring(band._texture))
	check(A:sees("Your own picture: Interface\\AddOns\\DawnwatchBanner\\guildhall.tga is shown."), "the page says what shows")
	-- its shape and part : 4 to 1, its top, then its bottom
	A:click("Wide, 8 to 1 (1024 x 128)  v")
	A:click("4 to 1 (1024 x 256)")
	A:click("Middle  v")
	A:click("Top")
	local part = 4 / (hub.bandWidth / hub.bandHeight)
	check(band._coords[1] == 0 and band._coords[2] == 1 and band._coords[3] == 0 and math.abs(band._coords[4] - part) < 0.001, "as wide as the band, the top of a taller picture", table.concat(band._coords, " "))
	A:click("Top  v")
	A:click("Bottom")
	check(math.abs(band._coords[4] - 1) < 0.001 and math.abs(band._coords[3] - (1 - part)) < 0.001, "or its bottom", table.concat(band._coords, " "))
	A:click("4 to 1 (1024 x 256)  v")
	A:click("Stretch it over the band")
	check(band._coords[1] == 0 and band._coords[2] == 1 and band._coords[3] == 0 and band._coords[4] == 1, "or all of it, stretched")
	A:click("Not at all  v")
	A:click("Much")
	check(math.abs(band._SetVertexColor[1] - 0.4) < 0.001, "darkened, for the names to stand out")
	-- a folder and file, and one of the game's files by number
	A:type("banner-file", "MyGuildArt/top.blp")
	A:enter("banner-file")
	check(band._texture == "Interface\\AddOns\\MyGuildArt\\top.blp", "a folder and a file are looked for in AddOns", tostring(band._texture))
	A:type("banner-file", "136235")
	A:enter("banner-file")
	check(band._texture == 136235, "a number is one of the game's files")
	-- a file that is not there : Theramore stands in, and the page says why
	A.missingFiles = { ["Interface\\AddOns\\DawnwatchBanner\\lost.tga"] = true }
	A:type("banner-file", "lost.tga")
	A:click("Use It")
	check(band._texture == "Interface\\AddOns\\Dawnwatch\\Media\\banner" and A:sees("the game did not find Interface\\AddOns\\DawnwatchBanner\\lost.tga"), "a file the game does not find : Theramore at dawn, and the page says so")
	check(A:sees("started again"), "with what to do about it")
	A:slash("/dw diag")
	check(A:said("Band: Your own picture: the game did not find Interface\\AddOns\\DawnwatchBanner\\lost.tga"), "and the self-check too")
	-- the Settings page itself has room again : what moved is on the Look page
	A:slash("/dw settings")
	check(A:button("Show the button on the minimap") == nil and A:sees("the Look page"), "the window's own settings are on the Look page now")
	check(#A.errors == 0 and #B.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

-- Auctionator's interface, with its shopping lists : lists[name] = { search strings }
local function Shopper(client, prices, lists, old)
	local api = {
		GetAuctionPriceByItemID = function(caller, item) return prices[item] end,
		GetAuctionAgeByItemID = function() return 0 end,
	}
	if not old then
		api.ConvertToSearchString = function(caller, term)
			assert(caller == "Dawnwatch" and type(term.searchString) == "string", "a search term")
			return "\"" .. term.searchString .. "\"" .. (term.isExact and ";exact" or "") .. ";" .. tostring(term.quantity or "")
		end
		api.ConvertFromSearchString = function(caller, line)
			return { searchString = line:match("^\"(.-)\"") or line }
		end
		api.GetShoppingListItems = function(caller, name)
			if not lists[name] then error("Contact the maintainer of " .. caller .. ": List does not exist") end
			return lists[name]
		end
		api.CreateShoppingList = function(caller, name, lines)
			assert(caller == "Dawnwatch" and type(lines) == "table", "a list")
			lists[name] = lines
		end
	end
	client.env.Auctionator = { API = { v1 = api } }
end

scenario("plan: what the plan is short of goes on Auctionator's shopping list", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.advance(30)
	sim.items[2840], sim.items[2589], sim.items[2592] = "Copper Bar", "Linen Cloth", "Wool Cloth"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 10 }, { 2589, 4 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	A.ns.Plan.Add(A.ns.Artisans.ByRecipe(2662), 1)
	A.bags[2840] = 2
	A.bags[2589] = 4
	A.ns.Plan.SetBreakdown(A.ns.Plan.Breakdown()) -- reckon again
	local lists = { ["Dawnwatch plan"] = { "\"Wool Cloth\";exact;5" } }
	Shopper(A, { [2840] = 500 }, lists)
	A:slash("/dw plan")
	check(A:button("Auctionator List") ~= nil, "with Auctionator, the plan offers its shopping list")
	A:click("Auctionator List")
	local made = lists["Dawnwatch plan"]
	check(#made == 1 and made[1] == "\"Copper Bar\";exact;8", "the list is made anew : what is short, by its exact name, with how many", table.concat(made, " | "))
	check(A:said("now holds what your plan is short of: 1 item") and A:said("Auctionator, Shopping"), "the player is told where to find it")
	-- one material, put beside what the list holds
	lists["Dawnwatch plan"] = { "\"Wool Cloth\";exact;5", "\"Copper Bar\";exact;3" }
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.mat and widget.item.mat.item == 2840 then row = widget end
	end
	row:Click("RightButton")
	check(A.ns.Kit.MenuOpen() == "Copper Bar" and A:button("menu: Add to Auctionator's Shopping List") ~= nil, "a material's menu offers the shopping list")
	A:click("menu: Add to Auctionator's Shopping List")
	made = lists["Dawnwatch plan"]
	check(#made == 2 and made[1] == "\"Wool Cloth\";exact;5" and made[2] == "\"Copper Bar\";exact;8", "what the list held stays ; the same item's line is replaced, not doubled", table.concat(made, " | "))
	check(A:said("Put Copper Bar on Auctionator's shopping list"), "and the player is told")
	-- a material put on with no list there yet
	lists["Dawnwatch plan"] = nil
	row:Click("RightButton")
	A:click("menu: Add to Auctionator's Shopping List")
	made = lists["Dawnwatch plan"]
	check(made ~= nil and #made == 1 and made[1] == "\"Copper Bar\";exact;8", "with no list yet, one is made", made and table.concat(made, " | "))
	-- nothing short : the button is there but has nothing to do
	A.bags[2840] = 10
	A.ns.Plan.SetBreakdown(A.ns.Plan.Breakdown())
	A.ns.Hub.Refresh("plan")
	check(A.ns.Plan.Shop() == nil and select(2, A.ns.Plan.Shop()) == "Nothing on your plan is short.", "with nothing short, no list is made")
	-- an Auctionator without shopping lists in its interface
	Shopper(A, { [2840] = 500 }, lists, true)
	A.ns.Hub.Refresh("plan")
	check(A:button("Auctionator List") == nil and not A.ns.Bridges.CanShop(), "an older Auctionator: no button")
	A:slash("/dw diag")
	check(A:said("Auctionator its prices read") and not A:said("its shopping lists open"), "the self-check says what Auctionator offers")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)
