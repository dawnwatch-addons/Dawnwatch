-- Dawnwatch 0.30.0 : the Crafters page's Show unlearned, from Data\Recipes.lua (tools\dawnwatch_recipes.py). The user,
-- 2026-12-05 : "every recipe shows when a checkbox is clicked 'show unlearned' ... so that people can plan crafts
-- even if the guild crafter is lacking".

scenario("crafters: Show unlearned lists every recipe, those nobody in the guild has learned too, and plans them", function(sim, check)
	local A = Guild(sim, 2)
	sim.items[2840] = "Copper Bar"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = {
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } },
	} }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw artisans")
	sim.advance(15)
	local data = A.ns.Compat.BigData("RECIPES") -- (0.31.0 : loaded on demand)
	check(type(data) == "table" and data.list[3918] ~= nil and data.profs[202] == "Engineering" and data.items[2835] == "Rough Stone", "(the recipe list is loaded)")
	local mine = {}
	for _, row in pairs(data.list) do mine[row[1]] = (mine[row[1]] or 0) + 1 end

	local function Row(text)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "title") then
				for _, title in ipairs({ widget.title, rawget(widget, "barTitle") }) do
					if title._text and title._text:find(text, 1, true) and sim.visible(title) then return widget end
				end
			end
		end
	end
	local function Labels(row)
		local out = {}
		for _, button in ipairs(row and rawget(row, "buttons") or {}) do
			if sim.visible(button) then out[#out + 1] = button:GetLabel() end
		end
		return table.concat(out, ",")
	end
	-- the page's list, every line of it (the client draws only those in view)
	local function Says(text)
		for _, widget in ipairs(A.widgets) do
			local items = rawget(widget, "items")
			if type(items) == "table" and rawget(widget, "dwRowHeight") == 22 and sim.visible(widget) then
				for _, item in ipairs(items) do
					if type(item.text) == "string" and item.text:find(text, 1, true) then return true end
				end
			end
		end
		return false
	end
	local function Press(row, label)
		for _, button in ipairs(row and rawget(row, "buttons") or {}) do
			if sim.visible(button) and button:GetLabel() == label then
				button:Click()
				sim.layout(A)
				return true
			end
		end
		return false
	end

	-- a recipe nobody has
	A:type("recipe-search", "rough blasting")
	check(A:sees("Nothing matches") and #A.ns.Artisans.Search("rough blasting") == 0, "unticked: a recipe nobody in the guild has learned is not found, as before")
	A:click("Show unlearned")
	local row = Row("Rough Blasting Powder")
	check(row ~= nil and A:sees("Engineering, skill 1, not learned in the guild"), "ticked: it is, with its profession, the skill to learn it and that nobody in the guild has it", row and row.sub._text)
	check(A:sees("Rough Stone"), "with what it takes, by the list's name while the game has not loaded the item")
	check(Labels(row) == "Add to Plan", "nobody to ask: Add to Plan only (no Ask the Guild, Request or Whisper)", Labels(row))
	check(Press(row, "Add to Plan") and A:said("Rough Blasting Powder is on your plan"), "Add to Plan takes it")
	local crafts = A.ns.Plan.Crafts()
	check(#crafts == 1 and crafts[1].id == 3918 and crafts[1].prof == "Engineering", "the plan holds the unlearned recipe", #crafts)
	local stone
	for _, need in ipairs(A.ns.Plan.Needs().list) do
		if need.item == 2835 then stone = need end
	end
	check(stone ~= nil and stone.need == 1 and stone.name == "Rough Stone", "and adds up what it takes, named by the list", stone and stone.name)
	check(A.ns.Artisans.OutputOf(3918) == 4357, "what it makes comes from the list when the game says nothing (its icon, its link)", A.ns.Artisans.OutputOf(3918))
	A:slash("/dw plan")
	check(A:sees("Engineering  -  not learned in the guild") and A:sees("Rough Stone"), "the Plan page shows it, saying nobody in the guild has learned it, and what it takes")
	A:slash("/dw artisans")

	-- the skill : where the list does not say it, the skill it turns yellow at, marked
	A:type("recipe-search", "fine leather cloak")
	check(A:sees("Leatherworking, skill ~70, not learned in the guild"), "a skill the list does not say is marked ~ (the skill it turns yellow at)")

	-- by a material : every recipe that uses it
	A:type("recipe-search", "mithril bar")
	local uses = 0
	for _, entry in pairs(data.list) do
		if ("," .. entry[5]):find(",3860:", 1, true) or entry[6]:lower():find("mithril bar", 1, true) then uses = uses + 1 end
	end
	local found = A.ns.Artisans.Search("mithril bar", { unlearned = true })
	check(#found == uses and uses > 40, "a material finds every recipe that uses it", #found .. " of " .. uses)
	check(A:sees("uses Mithril Bar"), "each saying so")
	check(Says("Showing 40 of " .. uses .. " recipes"), "forty at a time")

	-- Crafter online and Show unlearned do not go together
	A:type("recipe-search", "rough blasting")
	A:click("Crafter online")
	check(Row("Rough Blasting Powder") == nil and A:sees("Nothing matches"), "Crafter online unticks Show unlearned: nobody makes those")
	A:click("Show unlearned")
	check(Row("Rough Blasting Powder") ~= nil, "and Show unlearned unticks Crafter online")

	-- nothing typed : the professions, those nobody has too
	A:type("recipe-search", "")
	check(Row("Engineering") ~= nil and A:sees("no crafter in the guild; " .. mine[202] .. " recipes, " .. mine[202] .. " not learned"),
		"nothing typed: a profession nobody in the guild has shows too, with how many recipes it has")
	check(A:sees("1 crafter, 1 online; " .. mine[164] .. " recipes, " .. (mine[164] - 1) .. " not learned"),
		"one somebody has: its crafters, and its recipes with the guild's counted once (the list has them too)")
	Row("Engineering"):Click()
	sim.layout(A)
	check(A:sees("Nobody in the guild has it yet.") and A:sees(mine[202] .. " recipes in all, 0 learned in the guild."), "opened: nobody has it, and how many recipes it has")
	A:click("Every Recipe")
	check(A:button("Engineering  v") ~= nil, "Every Recipe chooses the profession")
	check(A:sees("EVERY RECIPE OF ENGINEERING: " .. mine[202] .. ", 0 LEARNED IN THE GUILD"), "and lists them all")
	local lowest
	for recipe, entry in pairs(data.list) do
		if entry[1] == 202 and (not lowest or entry[2] < lowest[2] or (entry[2] == lowest[2] and entry[6] < lowest[6])) then lowest = entry end
	end
	check(Row(lowest[6]) ~= nil, "by the skill they are learned at: the lowest first", lowest[6])
	A:click("Show unlearned")
	check(A:sees("All professions") and Row("Engineering") == nil, "unticked: a profession only the list has goes from the filter, back to every profession")

	-- one somebody has : learned and unlearned together, each once
	A:click("All professions  v")
	A:click("Blacksmithing")
	A:click("Show unlearned")
	check(A:sees("EVERY RECIPE OF BLACKSMITHING: " .. mine[164] .. ", 1 LEARNED IN THE GUILD"), "a profession chosen with Show unlearned: every recipe, the guild's among them")
	local all, learned = A.ns.Artisans.Search("", { prof = "Blacksmithing", unlearned = true }), 0
	for _, entry in ipairs(all) do
		if not entry.unlearned then learned = learned + 1 end
	end
	check(#all == mine[164] and learned == 1, "each once: the guild's Copper Chain Pants is not listed again as unlearned", #all .. ", " .. learned)
end)

scenario("crafters: an unlearned recipe of your own book that the list does not know is read with what it takes", function(sim, check)
	local A = Guild(sim, 1)
	sim.items[2672] = "Stringy Wolf Meat"
	A.book = { open = true, id = 185, name = "Cooking", skill = 50, max = 75, recipes = {
		[2538] = { name = "Charred Wolf Meat", mats = { { 2672, 1 } } },
		[2539] = { name = "Spiced Wolf Meat", mats = { { 2672, 1 }, { 2678, 1 } }, learned = false },
		[990777] = { name = "Forever Stew", mats = { { 2672, 2 } }, learned = false },
	} }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	local own
	for _, record in pairs(A.ns.Store.Char().recipes) do
		if record.name == "Cooking" then own = record end
	end
	check(own and own.unlearnedMats and own.unlearnedMats[990777] and own.unlearnedMats[990777].mats[1].count == 2 and own.unlearnedMats[2539] == nil,
		"the scan reads what an unlearned recipe takes only when the list does not know it")
	check(A.ns.Artisans.RecipeMats(990777) ~= nil and A.ns.Artisans.RecipeMats(990777)[1].item == 2672, "and the Plan can count it")
	A:slash("/dw artisans")
	A:click("Show unlearned")
	A:type("recipe-search", "stew")
	check(A:sees("Forever Stew") and A:sees("Cooking, not learned in the guild") and A:sees("Stringy Wolf Meat"), "Show unlearned lists it with what it takes (no skill: the list does not know it)")
	check(A:button("Add to Plan") ~= nil, "and it can be planned")
	A:type("recipe-search", "spiced wolf")
	check(#A.ns.Artisans.Search("spiced wolf", { unlearned = true }) == 1, "one both the book and the list have shows once")
	A:fire("TRADE_SKILL_SHOW")
	A.book.recipes[990777].learned = nil
	sim.advance(45)
	check(own.unlearnedMats[990777] == nil and A.ns.Artisans.ByRecipe(990777) ~= nil, "once learned it is the player's like any other")
end)
