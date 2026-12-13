-- Scenarios for 0.18.5 (the user, 2026-11-24 : "INSCRIPTION isnt in wow forever, the master icons on the guild roster
-- cover peoples names. we should show icons of materials in the plan interface, we should show icons of gear in the
-- gear interface. we should let linked itemms be clicked on in guild chat. we should link items/materials in whisper
-- when asking a crafter for something"). Joined to scenarios.lua by run.py.

local function RowOf(sim, client, test)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and test(widget.item) then return widget end
	end
	return nil
end

local function GameLink(client, id)
	local _, link = client.env.C_Item.GetItemInfo(id)
	return link
end

scenario("items: no Inscription ; the roster's marks never cover a name", function(sim, check)
	local A, B = Guild(sim, 2)
	check(A.ns.Achievements.LINES[773] == nil and A.ns.Achievements.Find("m773") == nil, "Inscription is not a profession here")
	check(A.ns.Achievements.LINES[755] == nil and A.ns.Achievements.Find("m755") == nil, "nor Jewelcrafting (0.18.6)")
	A:slash("/dw achievements")
	check(not A:sees("Master Scribe") and not A:sees("Master Jewelcrafter"), "the Achievements page has neither")
	B.skills = { [164] = { name = "Blacksmithing", rank = 300, max = 300 }, [186] = { name = "Mining", rank = 300, max = 300 } }
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(15)
	A:slash("/dw roster")
	sim.advance(2)
	local row = RowOf(sim, A, function(item) return item.member and item.member.name == "Brann Oakheart" end)
	check(row ~= nil and row.marks.dwShown == 2, "Brann's two marks are on the roster")
	local name, marks = sim.rect(row.name), sim.rect(row.marks)
	check(marks[1] >= name[3], "the marks begin where the name's room ends : they cover no letter of it", string.format("name ends %.1f, marks begin %.1f", name[3], marks[1]))
	local level = sim.rect(row.level)
	check(marks[1] + 2 * 15 <= level[1] + 2, "and they end before the level column", string.format("marks end %.1f, level begins %.1f", marks[1] + 30, level[1]))
	local plain = RowOf(sim, A, function(item) return item.member and item.member.name == "Song Sky" end)
	check(plain and plain.name._width == 126, "a name with no marks has the whole column", plain and plain.name._width)
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("items: a rogue's poisons are not a profession : not read, not told, not planned, dropped where kept", function(sim, check)
	-- KinFolk knows of poisons too
	sim.addons["Song Sky"] = { kinfolk = { guild = GUILD, crafters = { brann = { name = "Brann Oakheart", professions = {
		Poisons = { skill = 200, recipes = { "Deadly Poison" } }, Alchemy = { skill = 100, recipes = { "Minor Healing Potion" } } } } } } }
	local A, B = Guild(sim, 2)
	sim.items[2892], sim.items[5173] = "Deadly Poison", "Deathweed"
	-- the rogue opens the Poisons window
	B.book = { open = true, id = 40, name = "Poisons", skill = 230, max = 300, recipes = { [2835] = { name = "Deadly Poison", mats = { { 5173, 1 } }, out = 2892 } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	check(#B.ns.Artisans.Own() == 0 and B.ns.Artisans.lastScan.problem == "Poisons are a rogue's own skill, not a profession: left out", "the Poisons window is not read", B.ns.Artisans.lastScan.problem)
	A:slash("/dw artisans")
	sim.advance(20)
	check(#A.ns.Artisans.Search("Deadly Poison") == 0 and #A.ns.Artisans.ProfessionsOf("Brann Oakheart") == 0, "nobody is listed as making poisons")
	check(#A.ns.Artisans.Search("Minor Healing") == 1, "(KinFolk's other professions still count)")

	-- an older Dawnwatch that still tells its poisons
	B.ns.Store.Char().recipes[40] = { id = 40, name = "Poisons", skill = 230, max = 300, full = true, at = sim.server, list = { [2835] = { name = "Deadly Poison", mats = { { 5173, 1 } } } } }
	B.ns.Roster.Hello(false)
	sim.advance(30)
	A:slash("/dw artisans")
	sim.advance(20)
	check(#A.ns.Artisans.Search("Deadly Poison") == 0 and #A.ns.Artisans.ProfessionsOf("Brann Oakheart") == 0 and A.ns.Artisans.StaleCount() == 0, "what an older Dawnwatch tells of poisons is left out, and not asked for")
	-- its whole list, or a few new ones, sent anyway
	local P, U = A.ns.Protocol, A.ns.Util
	A:hear("Brann Oakheart", P.Encode("AR", { prof = 40, pname = "Poisons", skill = 230, hash = U.Fingerprint({ 2835 }), count = 1, part = 1, total = 1, mode = "i", body = U.Base36(2835) }))
	check(#A.ns.Artisans.ProfessionsOf("Brann Oakheart") == 0, "a whole list of poisons is not taken")
	A:hear("Brann Oakheart", P.Encode("AN", { prof = 40, pname = "Poisons", skill = 231, prev = "x", hash = "y", count = 2, body = P.EncodeRecipe({ id = 2836, name = "Deadly Poison II", mats = {} }) }))
	check(A.ns.Artisans.StaleCount() == 0 and #A.ns.Artisans.Search("Deadly Poison") == 0, "nor a few new poisons")

	-- kept before 0.18.7 : the player's own, a guildmate's, a plan
	A.ns.Store.Char().recipes[40] = { id = 40, name = "Poisons", skill = 100, max = 150, full = true, at = sim.server, list = { [2835] = { name = "Deadly Poison", mats = { { 5173, 1 } } } } }
	A.ns.Store.Guild().artisans["Brann Oakheart"] = { profs = { [40] = { name = "Poisons", skill = 230, hash = "x", count = 1, ids = { [2835] = true }, at = sim.server } }, custom = {} }
	table.insert(A.ns.Store.CharPart("plan").crafts, { id = 2835, name = "Deadly Poison", prof = "Poisons", count = 2 })
	A:reload()
	sim.advance(10)
	check(A.ns.Store.Char().recipes[40] == nil and #A.ns.Artisans.Own() == 0, "the player's own poisons, read before, are dropped")
	check(#A.ns.Artisans.ProfessionsOf("Brann Oakheart") == 0, "and a guildmate's")
	check(#A.ns.Plan.Crafts() == 0, "and poisons put on the plan", #A.ns.Plan.Crafts())
	local ok, why = A.ns.Plan.Add({ id = 2835, name = "Deadly Poison", prof = "Poisons" }, 1)
	check(not ok and why == "Poisons are not a profession: they are not planned.", "and none can be planned", why)
	A:slash("/dw coverage")
	check(not A:sees("Poisons"), "Coverage has no Poisons")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("items: icons on the plan, the farm list and the gear page", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[2840], sim.items[10001] = "Copper Bar", "Copper Chain Pants"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 50, max = 75, recipes = {
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } }, out = 10001 },
	} }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A.ns.Plan.Add(A.ns.Artisans.ByRecipe(2662), 1)
	A:slash("/dw plan")
	sim.advance(2)
	local need = RowOf(sim, A, function(item) return item.mat and item.mat.item == 2840 end)
	check(need and sim.visible(need.icon) and need.icon.dwArt._texture == A.env.C_Item.GetItemIconByID(2840), "a material on the plan shows its icon")
	check(need and need.icon.dwLink == "item:2840", "with the game's tooltip when pointed at")
	local name, icon = sim.rect(need.name), sim.rect(need.icon)
	check(icon[3] <= name[1], "beside its name, not over it")
	local craft = RowOf(sim, A, function(item) return item.craft and item.craft.id == 2662 end)
	check(craft and craft.icon.dwArt._texture == A.env.C_Item.GetItemIconByID(10001), "a recipe on the plan shows what it makes")
	check(A.env.DawnwatchFarm and A.env.DawnwatchFarm:IsShown() and A:sees(A.ns.Kit.Inline(A.env.C_Item.GetItemIconByID(2840), 12) .. " Copper Bar"), "the farm list too")

	-- an icon the game will not give by number : the client's own item data gives it
	A.noItemIcons = true
	check(A.ns.Kit.ItemIcon(2840) == 140000 + 2840, "an item's icon from the client's own data when the game gives none by number", A.ns.Kit.ItemIcon(2840))
	A.noItemIcons = nil

	-- the gear page
	sim.items[16866] = "Helm of Might"
	B.equipped = { [1] = "16866:0:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	A:slash("/dw gear")
	sim.advance(2)
	local helm = RowOf(sim, A, function(item) return item.label == "Head" end)
	check(helm and sim.visible(helm.icon) and helm.icon.dwArt._texture == A.env.C_Item.GetItemIconByID(16866) and helm.icon._width == 24, "each piece of gear shows its icon, larger than before (24 since 0.25.0)")
	-- an item the game had not loaded : its name comes when the game has fetched it
	sim.items[16867] = "Legplates of Might"
	B.equipped[7] = "16867:0:0:0:0:0:0"
	A.itemsUnloaded = true
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	A:slash("/dw gear")
	check(not A:sees("[Legplates of Might]"), "(not loaded yet)")
	A.itemsUnloaded = nil
	A:fire("GET_ITEM_INFO_RECEIVED", 16867, true)
	sim.advance(2)
	check(A:sees("[Legplates of Might]"), "the page draws again when the game has fetched it")
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)

scenario("items: links in guild chat open when clicked ; a crafter's whisper links the item and what it takes", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[2840], sim.items[2852] = "Copper Bar", "Copper Chain Pants"
	local bars, pants = GameLink(A, 2840), GameLink(A, 2852)
	check(bars ~= nil and pants ~= nil, "(the game makes the links)")
	-- guild chat with an item link in it
	sim.guildChat(GUILD, "Brann Oakheart", "anyone need " .. bars .. "?")
	sim.advance(2)
	A:slash("/dw chat")
	local lines = A.ns.Chat.Lines()
	check(lines[#lines] and lines[#lines].text == "anyone need " .. bars .. "?", "the line keeps its link")
	local view
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwTag") == "chat-view" then view = widget end
	end
	check(view and view._hyperlinks == true and view._mouse == true, "the chat's links answer the mouse")
	view._scripts.OnHyperlinkClick(view, "item:2840", bars, "LeftButton")
	check(A.itemRef and A.itemRef[1] == "item:2840" and A.itemRef[2] == bars and A.itemRef[3] == "LeftButton", "a click opens the item as the game's chat does")
	A.itemRef = nil
	A.shift = true
	view._scripts.OnHyperlinkClick(view, "item:2840", bars, "LeftButton")
	A.shift = nil
	check(A.itemRef == nil and A.chatBox.text:find(bars, 1, true), "a shift-click puts it in the chat line instead")
	view._scripts.OnHyperlinkEnter(view, "item:2840")
	check(A.env.GameTooltip._link == "item:2840", "pointed at : the item's own tooltip")

	-- whispering a crafter
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 50, max = 75, recipes = {
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } }, out = 2852 },
		[2663] = { name = "Copper Bracers", mats = { { 50001, 1 }, { 50002, 2 }, { 50003, 3 }, { 50004, 4 }, { 50005, 5 }, { 50006, 6 } }, out = 2853 },
	} }
	sim.items[2853] = "Copper Bracers"
	for index = 1, 6 do sim.items[50000 + index] = "Material " .. index end
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw artisans")
	sim.advance(20)
	local entry = A.ns.Artisans.ByRecipe(2662)
	local text = A.ns.Artisans.WhisperText(entry, "Brann Oakheart")
	check(text == "Hi Brann! Could you craft " .. pants .. " for me? It takes 4 " .. bars .. ".", "the whisper links the item and what it takes", text)
	-- every link too long for one chat line : the item linked, the materials by name
	text = A.ns.Artisans.WhisperText(A.ns.Artisans.ByRecipe(2663), "Brann Oakheart")
	check(#text <= 250 and text:find(GameLink(A, 2853), 1, true) and text:find("1 Material 1, 2 Material 2", 1, true), "too long with every link : the materials by name", text)
	-- items the game has not loaded : names, never a link written by hand
	A.itemsUnloaded = true
	text = A.ns.Artisans.WhisperText(entry, "Brann Oakheart")
	A.itemsUnloaded = nil
	check(not text:find("|H", 1, true) and text:find("Copper Chain Pants", 1, true), "items the game has not loaded : their names", text)
	-- the button on Crafters drafts it
	A:type("recipe-search", "Copper Chain")
	sim.advance(1)
	A:click("Whisper")
	sim.advance(1)
	check(A.chatBox.text:find(pants, 1, true) ~= nil, "the Whisper button drafts it with the links", A.chatBox.text)
	check(#A.errors + #B.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1])
end)
