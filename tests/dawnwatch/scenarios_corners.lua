-- Scenarios for the buttons and paths of the newer pages that the other scenarios do not press.
-- Joined to scenarios.lua by run.py.

scenario("windows: Home leads everywhere, and the smaller buttons of Requests, Events and Officers", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	A.rankIndex, B.rankIndex, C.rankIndex = 0, 1, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	-- something of everything
	B:moveTo(1434, 0.4, 0.4)
	B.ns.Camps.Report({ site = B.ns.Geo.Here(), tier = 2, ready = "fire" })
	B.ns.Board.Post("N", "A note for the board", "")
	local call = B.ns.Rally.Call({ site = B.ns.Geo.Here() })
	local notice = A.ns.Officers.PostNotice("Tabards on Saturday", "")
	sim.advance(4)
	C.motd = "Welcome to Crimson Dawn."
	C:slash("/dw home")
	check(C:sees("Welcome to Crimson Dawn.") and C:sees("CALL FOR BACKUP") and C:sees("JOURNEYMAN CAMPFIRE") and C:sees("FROM THE OFFICERS") and C:sees("A note for the board"),
		"Home gathers the message of the day, live calls and camps, notices and posts")
	local function Row(client, text)
		for _, widget in ipairs(client.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "title") and widget.title._text and widget.title._text:find(text, 1, true) then return widget end
		end
	end
	C:click("Dismiss")
	Row(C, "Brann Oakheart, Stranglethorn"):Click()
	check(C.ns.Hub.Current() == "muster" and C:sees("Brann Oakheart"), "clicking a call on Home opens it on the Muster board")
	C:slash("/dw home")
	Row(C, "A note for the board"):Click()
	check(C.ns.Hub.Current() == "board", "clicking a post opens the Board")
	C:slash("/dw home")
	local online
	for _, widget in ipairs(C.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "where") and rawget(widget, "item") and widget.item.member.name == "Brann Oakheart" then online = widget end
	end
	online:Click()
	sim.advance(0.5)
	check(C.chatBox.shown and C.chatBox.target == "Brann Oakheart", "clicking someone under Online now drafts a whisper to them")
	C:type("home-find", "spurs")
	C:click("Find a Crafter")
	check(C.ns.Hub.Current() == "artisans" and C:box("recipe-search"):GetText() == "spurs", "Find a Crafter opens Artisans with the search typed in")
	C:slash("/dw home")
	C:type("home-find", "boots")
	C:enter("home-find")
	check(C:box("recipe-search"):GetText() == "boots", "and so does Enter in the box")

	-- Requests : cancel, whisper, the hand-over from Artisans, hiding
	local wish = C.ns.Requests.Ask({ item = "Mithril Spurs" })
	sim.advance(2)
	B:slash("/dw requests")
	C.chatBox.shown = false
	B:click("Whisper")
	sim.advance(0.5)
	check(B.chatBox.target == "Mira Vale" and B.chatBox.text == "About your request for Mithril Spurs: ", "Whisper on a request drafts a whisper to whoever asked", B.chatBox.text)
	C:slash("/dw requests")
	C:click("Cancel Request")
	sim.advance(2)
	check(B.ns.Requests.Get(wish).status == "X", "Cancel Request withdraws it for everyone")
	B.ns.Fire("OPEN_REQUEST", { item = "Copper Chain Boots", recipe = 3319, target = "Mira Vale" })
	check(B.ns.Hub.Current() == "requests" and B:box("request-item"):GetText() == "Copper Chain Boots" and B:box("request-target"):GetText() == "Mira Vale",
		"a request handed over from elsewhere arrives with the item and the crafter filled in")
	B:click("Ask the Guild")
	sim.advance(2)
	local asked = C.ns.Requests.List()[1]
	check(asked ~= nil and asked.recipe == 3319 and asked.target == "Mira Vale", "and keeps the recipe it was picked for", asked and asked.recipe)
	check(C.ns.Requests.book:Hide(asked.id) and #C.ns.Requests.List() == 0 and #B.ns.Requests.List() == 1, "a record hidden on one screen stays on the others")

	-- Events : the game's calendar row, and Whisper
	local run = B.ns.Outings.Post({ type = "E", when = sim.server + 7200, title = "Deadmines" })
	sim.advance(2)
	C.calendar = { { title = "Molten Core opens", month = 12, monthDay = 9, hour = 20, minute = 0 } }
	C:slash("/dw events")
	C.chatBox.shown = false
	C:click("Whisper")
	sim.advance(0.5)
	check(C.chatBox.target == "Brann Oakheart" and C.chatBox.text == "About Deadmines: ", "Whisper on an event drafts a whisper to its poster")
	Row(C, "Molten Core opens"):Click()
	check(C:sees("From the game's own guild calendar.") and C:button("Going") == nil, "an event of the game's calendar is shown read only, without sign-up buttons")

	-- Officers : withdraw a notice
	A:slash("/dw officers")
	Row(A, "Tabards on Saturday"):Click()
	A:click("Withdraw Notice")
	sim.advance(2)
	check(#C.ns.Officers.Notices() == 0, "an officer withdraws their own notice for everyone")
	-- a setting or a profile from someone the roster does not show
	local P = C.ns.Protocol
	local asks = C.rosterAsked or 0
	C:hear("Unknown Person", P.Encode("GO", { rev = math.floor(sim.server), officerRank = 9, pollsBy = "A" }))
	C:hear("Unknown Person", P.Encode("GP", { rev = math.floor(sim.server), motto = "x", about = "", link = "" }))
	check(C.ns.Officers.rejected["sender not in the roster"] == 2 and C.ns.Officers.Threshold() == 1, "a setting or a profile from a sender the roster does not show is refused")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("coverage: what the guild's crafters cover, what hangs on one of them, what nobody has yet", function(sim, check)
	local A, B, C = Guild(sim, 3)
	sim.items[2835], sim.items[2840], sim.items[2880], sim.items[2589] = "Rough Stone", "Copper Bar", "Weak Flux", "Linen Cloth"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = {
		[2660] = { name = "Rough Sharpening Stone", mats = { { 2835, 1 } } },
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } },
		[3319] = { name = "Copper Chain Boots", mats = { { 2840, 8 }, { 2880, 2 } } },
		[9999] = { name = "Runed Copper Belt", learned = false, mats = { { 2840, 10 } } },
		[9998] = { name = "Ironforge Breastplate", learned = false },
	} }
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 150, max = 150, recipes = {
		[2660] = { name = "Rough Sharpening Stone", mats = { { 2835, 1 } } },
		[9998] = { name = "Ironforge Breastplate" },
		[9999] = { name = "Runed Copper Belt", learned = false },
	} }
	C.book = { open = true, id = 197, name = "Tailoring", skill = 60, max = 75, recipes = { [2963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } } } } }
	for _, client in ipairs({ A, B, C }) do client:fire("TRADE_SKILL_SHOW") end
	sim.advance(45)
	check(A.ns.Artisans.lastScan.unlearned == 2 and #A.ns.Artisans.Search("Runed") == 0, "the read notes what the book lists as not learned, without adding it to the catalog")
	local before = #A.sent
	A:slash("/dw coverage")
	sim.advance(20)
	local asked = 0
	for index = before + 1, #A.sent do if A.sent[index].text:find("^1%^AQ%^") then asked = asked + 1 end end
	check(asked == 2, "looking at Coverage fetches the lists that are out of date", asked)
	local profs = A.ns.Coverage.Professions()
	check(#profs == 2 and profs[1].name == "Blacksmithing" and profs[1].recipes == 4 and #profs[1].crafters == 2 and profs[1].crafters[1].name == "Brann Oakheart"
		and profs[1].crafters[1].skill == 150 and profs[1].thin == 3 and profs[2].name == "Tailoring" and profs[2].thin == 1,
		"professions : crafters best first, recipes between them, how many hang on one crafter", #profs)
	check(A:sees("2 crafters, best Brann 150") and A:sees("4 recipes") and A:sees("3 by one only") and A:sees("3 crafters share recipes"), "and the page says so")
	check(A:sees("Copper Chain Pants") and A:sees("Ironforge Breastplate") and A:sees("Bolt of Linen Cloth") and not A:sees("Rough Sharpening Stone"),
		"the first list : what one crafter alone makes, not what two do")
	local function Row(client, text)
		for _, widget in ipairs(client.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "name") and widget.name._text == text then return widget end
		end
	end
	Row(A, "Tailoring"):Click()
	check(A:sees("Bolt of Linen Cloth") and not A:sees("Copper Chain Pants") and A:sees("Only Mira Vale makes Bolt of Linen Cloth (Tailoring 60)"), "a profession picked on the left narrows it")
	A:click("Show in Crafters")
	check(A.ns.Hub.Current() == "artisans" and A:box("recipe-search"):GetText() == "Bolt of Linen Cloth", "Show in Crafters finds the recipe there")
	-- nobody yet
	A:slash("/dw coverage")
	Row(A, "All professions"):Click()
	A:click("Made by one crafter only  v")
	A:click("Learned by nobody yet (from your own books)")
	local missing = A.ns.Coverage.Missing()
	check(#missing == 1 and missing[1].name == "Runed Copper Belt" and missing[1].prof == "Blacksmithing",
		"nobody yet : listed in the player's book, learned by no known crafter ; what a guildmate has learned is not on it", #missing)
	check(A:sees("Runed Copper Belt") and A:sees("is in your Blacksmithing book as not learned") and A:button("Show in Crafters") == nil, "the page lists it, with no button that leads nowhere")
	check(#C.ns.Coverage.Missing() == 0, "a character sees this list for its own professions only")
	-- the player learns it
	A.book.recipes[9999].learned = nil
	A:fire("NEW_RECIPE_LEARNED", 9999)
	sim.advance(30)
	check(#A.ns.Coverage.Missing() == 0 and #A.ns.Artisans.Unlearned() == 1, "once learned it leaves the list")
	-- asked for, no crafter
	C.ns.Requests.Ask({ item = "Arcanite Reaper" })
	C.ns.Requests.Ask({ item = "Copper Chain Boots" })
	sim.advance(3)
	local unmet = A.ns.Coverage.Unmet()
	check(#unmet == 1 and unmet[1].item == "Arcanite Reaper", "unmet : the request no known crafter can fill, not the one someone can", #unmet)
	A:click("Learned by nobody yet (from your own books)  v")
	A:click("Asked for, no crafter known")
	check(A:sees("Arcanite Reaper") and A:sees("asked by Mira Vale") and not A:sees("Copper Chain Boots"), "and the page lists it")
	A:click("Open Requests")
	check(A.ns.Hub.Current() == "requests", "Open Requests leads to the requests")
	-- across a reload, and with nothing known
	A:reload()
	sim.advance(2)
	check(#A.ns.Artisans.Unlearned() == 1, "what the book listed is kept across a reload")
	-- a partial read (no full list any more) still takes a newly learned recipe off the list
	A.env.C_TradeSkillUI.GetAllRecipeIDs = nil
	A.book.recipes[9998].learned = nil
	A:fire("NEW_RECIPE_LEARNED", 9998)
	sim.advance(30)
	check(A.ns.Artisans.lastScan.source == "filtered" and #A.ns.Artisans.Unlearned() == 0, "a partial read still takes a newly learned recipe off the list",
		tostring(A.ns.Artisans.lastScan.source) .. " " .. #A.ns.Artisans.Unlearned())
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X:slash("/dw coverage")
	check(X:sees("No recipes are known yet.") and #X.ns.Coverage.Professions() == 0, "with nothing known the page says how recipes come in")
	check(#A.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

scenario("artisans: a recipe is asked for from its page, of one crafter or of anyone who makes it", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[2840] = "Copper Bar"
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw artisans")
	sim.advance(20)
	check(A:sees("Who can make it?") and A:sees("Blacksmithing") and A:button("Request") == nil, "with nothing typed the page lists professions, not recipes")
	A:type("recipe-search", "copper chain")
	check(A:sees("Copper Chain Pants") and A:button("Request") ~= nil and A:button("Ask the Guild") ~= nil, "a guildmate's recipe has a Request button by its crafter and Ask the Guild beside its name")
	check(A:sees("Takes 4 [Copper Bar]"), "and says what it takes")
	A:click("Request")
	check(A.ns.Hub.Current() == "requests" and A:box("request-item"):GetText() == "Copper Chain Pants" and A:box("request-target"):GetText() == "Brann Oakheart",
		"Request opens Requests with the recipe and the crafter filled in")
	A:click("Ask the Guild")
	sim.advance(3)
	local request = B.ns.Requests.List()[1]
	check(request ~= nil and request.recipe == 2662 and request.target == "Brann Oakheart" and B:said("Song Sky asks you to make Copper Chain Pants."), "and the crafter is told it was asked of them")
	A:slash("/dw artisans")
	A:click("Ask the Guild")
	check(A.ns.Hub.Current() == "requests" and A:box("request-item"):GetText() == "Copper Chain Pants" and A:box("request-target"):GetText() == "",
		"Ask the Guild fills in the recipe and leaves the crafter open")
	A:click("Ask the Guild")
	sim.advance(3)
	check(#B.ns.Requests.List() == 2 and B.ns.Requests.List()[1].target == "" and B.ns.Requests.List()[1].recipe == 2662, "which asks every crafter who knows it")
	B:slash("/dw artisans")
	B:type("recipe-search", "copper chain")
	check(B:sees("Copper Chain Pants") and B:button("Request") == nil and B:button("Whisper") == nil, "the player's own recipe has no button to ask themself")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("windows: the hub names the player's own guild, whichever it is", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD })
	local N = sim.client("Nell Brightwater", { guild = "Night Owls" })
	local X = sim.client("Lone Wolf", {})
	sim.advance(45)
	A:slash("/dw")
	check(A:sees("Crimson Dawn  -  Theramore Garrison") and A:sees("The dawn holds the line."), "the guild Dawnwatch was made for keeps its garrison's name and its motto")
	N:slash("/dw")
	check(N:sees("Night Owls") and not N:sees("Crimson Dawn") and not N:sees("Theramore") and not N:sees("The dawn holds the line."),
		"another guild sees its own name, and nothing of Crimson Dawn's")
	X:slash("/dw")
	check(X:sees("No guild") and not X:sees("Crimson Dawn"), "a character without a guild sees that it has none")
	local before = #N.sent
	A.ns.Board.Post("N", "For Crimson Dawn only", "")
	sim.advance(5)
	check(#N.ns.Board.List() == 0, "and what one guild posts never reaches another")
	check(#A.errors == 0 and #N.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

scenario("crafters: professions to open, a crafter to pick, recipes as cards with what they take beside what you have", function(sim, check)
	local A, B, C = Guild(sim, 3)
	sim.items[2840], sim.items[2589], sim.items[2996] = "Copper Bar", "Linen Cloth", "Bolt of Linen Cloth"
	sim.outputs = { [2662] = 10001 } -- what the game says Copper Chain Pants makes
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = {
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } }, [993319] = { name = "Copper Chain Boots", mats = { { 2840, 8 } } } } }
	C.book = { open = true, id = 197, name = "Tailoring", skill = 60, max = 75, recipes = { [992963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } } } } }
	A.book = { open = true, id = 185, name = "Cooking", skill = 50, max = 75, recipes = { [992538] = { name = "Charred Wolf Meat", mats = {}, out = 2679 } } }
	A:fire("TRADE_SKILL_SHOW")
	B:fire("TRADE_SKILL_SHOW")
	C:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw crafters")
	sim.advance(20)
	check(A.ns.Hub.Current() == "artisans" and A:sees("Who can make it?") and A:sees("Search for an item or a material"), "/dw crafters opens the page, and it says what it is for")
	local function Tile(label)
		for _, widget in ipairs(A.widgets) do
			if rawget(widget, "dwSays") == label and sim.visible(widget) then return widget._parent.value._text, widget end
		end
	end
	check(Tile("Crafters") == "3" and Tile("Online now") == "2" and Tile("Professions") == "3" and Tile("Recipes") == "4" and Tile("Requests for you") == "0",
		"the numbers at a glance: crafters, online, professions, recipes, requests", table.concat({ Tile("Crafters"), Tile("Online now"), Tile("Professions"), (Tile("Recipes")) }, " "))
	-- a text in the list of the player's own professions
	local function InCorner(word)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "FontString" and widget._text == word and sim.visible(widget) then
				local up = widget._parent
				while up do
					if rawget(up, "dwTag") == "own-professions" then return true end
					up = up._parent
				end
			end
		end
		return false
	end
	check(A:sees("YOUR PROFESSIONS") and InCorner("Cooking") and InCorner("50"), "the player's own professions stand in the corner, with their skill")

	local function Row(text)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "title") then
				-- a profession's name is on its bar ; anything else's on the row
				for _, title in ipairs({ widget.title, rawget(widget, "barTitle") }) do
					if title._text and title._text:find(text, 1, true) and sim.visible(title) then return widget end
				end
			end
		end
	end
	-- nothing typed : the professions, closed
	check(A:sees("PROFESSIONS") and A:sees("SECONDARY PROFESSIONS") and Row("Blacksmithing") ~= nil and A:sees("1 crafter, 1 online") and Row("Brann Oakheart") == nil,
		"with nothing typed: the professions, primary and secondary, each with how many make it, closed")
	Row("Blacksmithing"):Click()
	check(Row("Brann Oakheart") ~= nil and A:sees("2 recipes") and A:sees("110") and A:button("Whisper") ~= nil, "a click opens a profession onto a table of its crafters")
	local brann = Row("Brann Oakheart")
	check(sim.visible(brann.class) and brann.class.dwArt._atlas == "classicon-warrior" and brann.lamp._texture == A.ns.Kit.ART.online
		and Row("Blacksmithing").barIcon.dwArt._texture == "Interface\\Icons\\Trade_BlackSmithing" and sim.visible(Row("Blacksmithing").bar),
		"a crafter has their class's icon and a green light ; a profession its icon, on a bar of the game's")
	Row("Blacksmithing"):Click()
	check(Row("Brann Oakheart") == nil, "and another closes it")
	Row("Cooking"):Click()
	check(Row("Song Sky") ~= nil and A:sees("you") and A:button("Whisper") == nil, "the player is among the crafters, with nothing to whisper themself")
	Row("Blacksmithing"):Click()
	-- a crafter picked : what they make
	Row("Brann Oakheart"):Click()
	check(A:sees("What Brann Oakheart makes") and A:sees("Blacksmithing 110, 2 recipes") and Row("Copper Chain Pants") ~= nil and Row("Copper Chain Boots") ~= nil
		and A:button("Back") ~= nil and A:button("Request") ~= nil, "a click on a crafter shows what they make, each with Request and Whisper")
	A:click("Request")
	check(A.ns.Hub.Current() == "requests" and A:box("request-target"):GetText() == "Brann Oakheart", "Request asks that crafter")
	A:slash("/dw crafters")
	check(A:sees("What Brann Oakheart makes"), "(back on the page, still on their list)")
	A:click("Back")
	check(not A:sees("What Brann Oakheart makes") and A:button("Back") == nil and Row("Blacksmithing") ~= nil, "Back brings every crafter back")

	-- something typed : the recipes as cards, what they take beside what the player has
	A.bags[2840] = 3
	A:type("recipe-search", "pants")
	check(Row("Copper Chain Pants") ~= nil and A:sees("Blacksmithing, 1 of 1 online") and A:sees("Takes 4 [Copper Bar]") and A:sees("(you have 3)")
		and Row("Brann Oakheart") ~= nil and A:button("Request") ~= nil and A:button("Ask the Guild") ~= nil and A:button("Add to Plan") ~= nil,
		"a search shows each recipe as a card: who makes it, what it takes and how much of it the player has")
	check(Row("Copper Chain Pants").icon.dwArt._texture == A.env.C_Item.GetItemIconByID(10001) and A:sees(A.ns.Kit.Inline(A.env.C_Item.GetItemIconByID(2840), 14) .. " ")
		and A:sees("|Hitem:2840|h[Copper Bar]|h"), "a guildmate's recipe shows the icon of what it makes (the game says), and each material its own", tostring(Row("Copper Chain Pants").icon.dwArt._texture))
	-- items as the game shows them : [Name], a link ; the game's tooltip over the name and over the icon
	local pants = Row("Copper Chain Pants")
	local tooltip = A.env.GameTooltip
	check(A:sees("[Copper Chain Pants]") and pants.title._text:find("|Hitem:10001|h[Copper Chain Pants]|h", 1, true) ~= nil, "a recipe's name is in brackets, a link to what it makes")
	pants._scripts.OnHyperlinkEnter(pants, "item:10001")
	check(tooltip._link == "item:10001", "pointing at the name shows the item's own tooltip")
	pants._scripts.OnHyperlinkLeave(pants)
	tooltip._link = nil
	pants.icon._scripts.OnEnter(pants.icon)
	check(tooltip._link == "item:10001", "and so does pointing at its icon")
	A.shift = true
	A.chatBox.text = ""
	-- 0.33.0 : the link that goes in is the game's own, waited for while the client has not the item yet
	local asked = A.itemRequests or 0
	pants._scripts.OnHyperlinkClick(pants, "item:10001", pants.title._text:match("|c%x+|Hitem:10001|h%[Copper Chain Pants%]|h|r"), "LeftButton")
	check(A.chatBox.text == "" and (A.itemRequests or 0) > asked, "the client has not the item yet: nothing goes in, the game is asked for it", A.chatBox.text)
	sim.items[10001] = "Copper Chain Pants"
	A:fire("GET_ITEM_INFO_RECEIVED", 10001, true)
	check(A.chatBox.shown and A.chatBox.text:find("|cnIQ2:|Hitem:10001::::::::60:::::::::|h[Copper Chain Pants]|h|r", 1, true) ~= nil,
		"when it comes, a shift-click on the name has linked it in chat: the game's own link, in a chat line opened for it", A.chatBox.text)
	A.chatBox.text = ""
	pants.icon._scripts.OnMouseUp(pants.icon, "LeftButton")
	check(A.chatBox.text:find("|Hitem:10001::::::::60:::::::::|h[Copper Chain Pants]|h", 1, true) ~= nil, "and on its icon, at once now", A.chatBox.text)
	A.chatBox.shown, A.chatBox.text = false, ""
	A.shift = nil
	pants.icon._scripts.OnMouseUp(pants.icon, "RightButton")
	check(A.ns.Kit.MenuOpen() == "Copper Chain Pants", "a right click on the icon is the line's : its menu")
	A.ns.Kit.CloseMenu()
	A:type("recipe-search", "boots")
	check(Row("Copper Chain Boots").icon.dwArt._texture == A.env.C_Spell.GetSpellTexture(993319) and Row("Copper Chain Boots").title._text:find("|Hspell:993319|h[Copper Chain Boots]|h", 1, true) ~= nil
		and Row("Copper Chain Boots").icon.dwLink == "spell:993319", "one whose item nothing tells (a recipe not in the list either) shows the recipe's own icon, and links the recipe")
	A:type("recipe-search", "bolt")
	check(Row("Bolt of Linen Cloth").icon.dwArt._texture == A.env.C_Item.GetItemIconByID(2996), "one whose name is an item the client knows shows that item")
	A.book.open = false -- the book closed : what it said is what was kept
	A:type("recipe-search", "wolf")
	check(Row("Charred Wolf Meat").icon.dwArt._texture == A.env.C_Item.GetItemIconByID(2679), "the player's own shows what their book said it makes")
	A:type("recipe-search", "pants")
	A.bags[2840] = 10
	A.ns.Hub.Refresh()
	check(A:sees("you have it all") and not A:sees("(you have"), "with enough in the bags, it says so")
	-- nothing matches : the guild can be asked anyway
	A:type("recipe-search", "Arcanite Reaper")
	check(A:sees("Nothing matches") and A:sees("no crafter listed yet") and A:button("Ask the Guild") ~= nil, "nothing matches: the guild can still be asked")
	A:click("Ask the Guild")
	check(A.ns.Hub.Current() == "requests" and A:box("request-item"):GetText() == "Arcanite Reaper" and A:box("request-target"):GetText() == "", "for what was typed")

	-- requests waiting for the player, on the tile
	C.ns.Requests.Ask({ item = "Charred Wolf Meat", recipe = 992538, target = "Song Sky" })
	sim.advance(3)
	A:slash("/dw crafters")
	A:type("recipe-search", "")
	check(Tile("Requests for you") == "1", "a request asked of the player shows on its tile")
	select(2, Tile("Requests for you")):Click()
	check(A.ns.Hub.Current() == "requests", "and a click on it opens Requests")

	-- only crafters who are online
	A:slash("/dw crafters")
	B:logout()
	sim.advance(2)
	A:click("Crafter online")
	A.ns.Hub.Refresh()
	check(Row("Brann Oakheart") == nil and A:sees("Nobody who makes it is online.") and Tile("Online now") == "1", "Crafter online leaves out who is not, and says when nobody is")
	A:click("Crafter online")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("crafters: a rogue's lockpicking is told, listed, searched as lockbox ; the player's professions scroll", function(sim, check)
	local A, B = Guild(sim, 2)
	B.skills = { [633] = { name = "Lockpicking", rank = 180, max = 225 } }
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(5)
	check(B.ns.Artisans.LockLine() == "Lockpicking 180 of 225, told to the guild", "a rogue's lockpicking is read from the game's skill lines", B.ns.Artisans.LockLine())
	check(A.ns.Artisans.LockLine() == "not a skill of this character", "and someone else has none", A.ns.Artisans.LockLine())
	sim.advance(60)
	A:slash("/dw crafters")
	sim.advance(20)
	local function Row(text)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "title") then
				for _, title in ipairs({ widget.title, rawget(widget, "barTitle") }) do
					if title._text and title._text:find(text, 1, true) and sim.visible(title) then return widget end
				end
			end
		end
	end
	check(Row("Lockpicking") ~= nil and Row("Lockpicking").barIcon.dwArt._texture == "Interface\\Icons\\Spell_Nature_MoonKey", "the guildmate's lockpicking is listed with the professions, with its icon")
	Row("Lockpicking"):Click()
	check(Row("Brann Oakheart") ~= nil and A:sees("180") and A:sees("opens lockboxes"), "opened, it shows the rogue, their skill, and what they do")
	A:type("recipe-search", "lockbox")
	check(Row("Pick Lock") ~= nil and A:sees("Bring the locked box to them: they open it for you.") and A:button("Add to Plan") == nil, "searching \"lockbox\" finds the rogue's Pick Lock, with nothing to plan")
	A:click("Whisper")
	sim.advance(1) -- the game fills the box a moment after it opens ; the words go in after that
	check(tostring(A.chatBox.text):find("Could you open a lockbox for me?", 1, true) ~= nil, "a whisper asks them to open a lockbox", tostring(A.chatBox.text))
	-- a point gained reaches the guild
	B.skills[633].rank = 185
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(70)
	local skill
	for _, row in ipairs(A.ns.Artisans.ByProfession()["Lockpicking"] or {}) do
		if row.name == "Brann Oakheart" then skill = row.skill end
	end
	check(skill == 185, "a point gained is told with the next hello", skill)

	-- the player's own professions : a list that scrolls, a click shows that profession
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	B:slash("/dw crafters")
	local own
	for _, widget in ipairs(B.widgets) do
		if rawget(widget, "dwTag") == "own-professions" then own = widget end
	end
	check(own ~= nil and #own.items == 2 and own._scripts.OnMouseWheel ~= nil, "the player's professions are a list that turns with the mouse wheel", own and #own.items)
	local first
	for _, row in ipairs(own.rows) do
		if sim.visible(row) and row.item and row.item.prof.name == "Blacksmithing" then first = row end
	end
	first:Click()
	check(B:button("Blacksmithing  v") ~= nil and B:sees("Copper Chain Pants") == false and B.ns.Hub.Current() == "artisans", "a click on one shows that profession's crafters")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)
