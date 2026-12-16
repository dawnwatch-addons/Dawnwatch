-- Scenarios for 0.27.0 (the user, 2026-12-03 : "a way to view your raid Pre-Bis, bis, tier 0.5 set, etc. ... i want
-- it to be easy to look at recommended prebis, top 10 items below prebis, bis, top 5 below bis, tier 0.5 sets, pvp
-- sets, etc. so that a person can make their own loadouts as well"; the plan : docs\dawnwatch-0.24-plan.md, part E).
-- The Gear Guide reads Data\GearGuide.lua, the real data ; the checks look its lists up rather than naming items, so
-- that they hold when the tool runs again. Joined to scenarios.lua by run.py. Every name is invented.

local function GuideData(client) return client.ns.Compat.BigData("GEARGUIDE") end -- (0.31.0 : loaded on demand)

-- every item of the data gets a name, as the client would give it
local function NameItems(sim, client)
	for id in pairs(GuideData(client).ITEMS) do sim.items[id] = sim.items[id] or ("Gear " .. id) end
end

local function GuideFolk(sim)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR", level = 60 })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "DRUID", level = 60 })
	sim.advance(45)
	NameItems(sim, A)
	-- (0.33.0 : the page opens on Raid BiS ; these scenarios are about the lists before the raids)
	for _, client in ipairs({ A, B, C }) do client.ns.Guide.SetPhase("pre") end
	return A, B, C
end

-- the list of a guide's own picks, ranks and the best by score, as the data has them
local function Pairs(list)
	local out = {}
	for index = 1, #(list or {}) - 1, 2 do out[#out + 1] = { list[index], list[index + 1] } end
	return out
end

-- A slot of the doll : its button clicked
local function ClickSlot(sim, client, slot, mouse)
	for _, widget in ipairs(client.widgets) do
		if rawget(widget, "slot") == slot and rawget(widget, "glow") and sim.visible(widget) then
			widget._scripts.OnClick(widget, mouse or "LeftButton")
			sim.layout(client)
			return true
		end
	end
	return false
end

-- The visible rows of the Gear Guide's lists : { { widget, item } } in screen order
local function Rows(sim, client)
	local out = {}
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if type(item) == "table" and rawget(widget, "under") and sim.visible(widget) then out[#out + 1] = { widget = widget, item = item } end
	end
	table.sort(out, function(a, b) return sim.rect(a.widget)[4] > sim.rect(b.widget)[4] end)
	return out
end

local function ClickRow(sim, client, test, mouse)
	for _, row in ipairs(Rows(sim, client)) do
		if test(row.item) then
			row.widget._scripts.OnClick(row.widget, mouse or "LeftButton")
			sim.layout(client)
			return row.item
		end
	end
	return nil
end

-- the line under an item's name in the visible rows, colours taken out
local function UnderOf(sim, client, id)
	for _, row in ipairs(Rows(sim, client)) do
		if row.item.id == id then return (row.widget.under._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	end
	return nil
end

-- the section of the next best by score of a slot's lists
local function NextOf(client, key, guideKey, slot)
	for _, section in ipairs(client.ns.Guide.Sections(key, guideKey, slot, false)) do
		if section.kind == "next" then return section end
	end
end

-- turn the mouse wheel over the visible list of the Gear Guide (negative : down)
local function Wheel(sim, client, delta)
	for _, widget in ipairs(client.widgets) do
		local items = rawget(widget, "items")
		if type(items) == "table" and widget._scripts and widget._scripts.OnMouseWheel and sim.visible(widget) and items[1] and (items[1].label or items[1].heading) then
			widget._scripts.OnMouseWheel(widget, delta)
		end
	end
	sim.layout(client)
end

local function VisibleModel(sim, client)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "DressUpModel" and sim.visible(widget) then return widget end
	end
end

local function Tried(model, id)
	for _, tried in ipairs(model and model._tried or {}) do
		if tonumber(tried.link:match("^item:(%d+)")) == id then return tried end
	end
	return nil
end

scenario("guide: each guide's picks on the doll ; a slot's lists : the guide's own, the next 10 by score, PvP rewards", function(sim, check)
	local A = GuideFolk(sim)
	local G, data = A.ns.Guide, GuideData(A)
	check(G.Loaded() and #data.SPECS == 28, "the data is in the addon: 28 specs", #data.SPECS)
	local fury = data.LISTS["fury-warrior"]
	-- the weapons : fury's guide names a main hand and an off hand, arms' a two-hander
	check(G.Weapons("fury-warrior", "method") == "1h" and G.Weapons("arms-warrior", "method") == "2h", "the weapons follow the guide: fury one hand and off hand, arms a two-hander")
	local picks = G.Picks("fury-warrior", "method", false)
	check(picks[1].id == fury.HEAD.best[1] and picks[16].id == fury.MAINHAND.best[1] and picks[17].id == fury.OFFHAND.best[1], "Method.gg's picks go on the doll, the weapons in both hands")
	check(picks[11].id == fury.FINGER.best[1] and picks[12].id == fury.FINGER.best[2] and picks[11].id ~= picks[12].id, "two rings, not the same one twice")
	local twoHanded = G.Picks("fury-warrior", "method", true)
	check(#G.Recommended("fury-warrior", "method", "TWOHAND") == 0 and twoHanded[16].id == fury.TWOHAND.ranked[1] and twoHanded[16].fallback and twoHanded[17] == nil,
		"a two-hander leaves the off hand empty ; where the guide names none, the best by score stands in, marked")

	-- a slot's lists, by Method.gg
	local sections = G.Sections("fury-warrior", "method", 1, false)
	check(sections[1].title == "Method.gg's pick" and sections[1].rows[1].id == fury.HEAD.best[1], "first Method.gg's pick", sections[1].title)
	local nextOnes
	for _, section in ipairs(sections) do if section.kind == "next" then nextOnes = section end end
	local listed = {}
	for _, id in ipairs(fury.HEAD.best or {}) do listed[id] = true end
	for _, id in ipairs(fury.HEAD.alt or {}) do listed[id] = true end
	local clean, ordered = true, true
	for index, row in ipairs(nextOnes and nextOnes.rows or {}) do
		if listed[row.id] then clean = false end
		if index > 1 and (row.score or 0) > (nextOnes.rows[index - 1].score or 0) then ordered = false end
	end
	check(nextOnes and #nextOnes.rows == 10 and nextOnes.title == "The next 10 by Dawnwatch's score", "then the next 10 by score", nextOnes and #nextOnes.rows)
	check(clean and ordered, "none of them the guide's own, the best first")
	local pvp = sections[#sections].kind == "pvp" and sections[#sections] or sections[#sections - 1]
	local firstPvp -- (0.33.0 : the first the player's side, the Alliance here, may have)
	for _, pair in ipairs(Pairs(fury.HEAD.pvp)) do
		local item = data.ITEMS[pair[1]]
		if not firstPvp and not (item and item[7] == 2) then firstPvp = pair[1] end
	end
	check(pvp and pvp.kind == "pvp" and pvp.rows[1].id == firstPvp, "and PvP rewards apart (the player's side's)")

	-- Wowhead's list : its ranks, in its order
	local wowhead = G.Sections("fury-warrior", "wowhead", 1, false)[1]
	local wh = Pairs(fury.HEAD.wh)
	check(wowhead.title == "Wowhead's list, best first" and wowhead.rows[1].id == wh[1][1] and wowhead.rows[1].rank == G.RANKS[wh[1][2]] and #wowhead.rows == #wh,
		"Wowhead's list for the slot, with its ranks (BiS, Great, Good, Option)", wowhead.title)
	-- a tab of Wowhead's guide : survival's Full melee
	local guides = G.GuidesOf("survival-hunter")
	local keys = {}
	for _, guide in ipairs(guides) do keys[#keys + 1] = guide.key end
	check(table.concat(keys, ",") == "method,wowhead,wowhead:Full melee,score", "each of Wowhead's tabs is a guide to choose", table.concat(keys, ","))
	local survival = data.LISTS["survival-hunter"]
	local full = G.Sections("survival-hunter", "wowhead:Full melee", 1, false)[1]
	check(full.rows[1].id == survival.HEAD.whv["Full melee"][1] and full.rows[2].id == survival.HEAD.whv["Full melee"][3], "and the tab's own list", full.rows[2].id)
	-- Discipline : Wowhead's only
	check(G.GuidesOf("discipline-priest")[1].key == "wowhead", "a spec only Wowhead covers starts with Wowhead")

	-- Dawnwatch's score
	local scored = G.Sections("fury-warrior", "score", 1, false)
	local racePick = G.RacePicks("fury-warrior", false, "pre", G.Race("fury-warrior"))[1].id
	check(scored[1].rows[1].id == racePick and #scored[2].rows == 10, "by score : the best (0.33.0 : the pick for the race), then the next 10")

	-- the spec : the talents' tree with the most points, else the class's first ; a choice is kept
	check(G.Chosen() == "arms-warrior", "no talents told : the class's first spec", (G.Chosen()))
	A.talents = { { "Arms", 5 }, { "Fury", 31 }, { "Protection", 0 } }
	check(G.Chosen() == "fury-warrior", "the tree with the most points", (G.Chosen()))
	G.Choose("protection-warrior")
	local key, guideKey = G.Chosen()
	check(key == "protection-warrior" and guideKey == "method", "the player's choice wins, with its first guide")
	A:reload()
	check(A.ns.Guide.Chosen() == "protection-warrior", "and is kept")
	for _, client in ipairs({ A }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("guide, page: the doll and the picks, a slot's list, try it on ; marks : worn, in the bags, a guildmate makes it or wears it", function(sim, check)
	local A, B = GuideFolk(sim)
	local data = GuideData(A)
	local fury = data.LISTS["fury-warrior"]
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	local head, hands = fury.HEAD.best[1], fury.HANDS.best[1]
	local nextHead = NextOf(A, "fury-warrior", "method", 1).rows[2].id
	sim.items[hands] = "Wolfhide Gauntlets"
	-- the player wears the head pick, has the next best in the bags ; a guildmate wears it and makes the gloves
	A.equipped = { [1] = head .. ":0:0:0:0:0:0" }
	A.bags[nextHead] = 1
	local neck = fury.NECK.best[1]
	A.banked[neck] = 1
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	B.equipped = { [1] = nextHead .. ":0:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	B.book = { open = true, id = 165, name = "Leatherworking", skill = 300, max = 300, recipes = { [779001] = { name = "Wolfhide Gauntlets", mats = { { 4304, 8 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(90)

	A:slash("/dw guide")
	check(A.ns.Hub.Current() == "guide" and A:sees("Gear Guide") and A:sees("Method.gg's picks: Fury Warrior"), "/dw guide opens it on the player's own spec, Method.gg's picks")
	sim.advance(30) -- looking fetched the guild's recipe lists that were out of date
	check(A:sees("Pre-raid: gear from outside the raids, for gearing up.") and A:button("Pre-raid  v"), "it says the lists are pre-raid, with the choice of phase")
	local rows = Rows(sim, A)
	check(#rows >= 8 and rows[1].item.label == "Head" and rows[1].item.id == head, "every slot's pick, the head first", rows[1] and rows[1].item.label)
	check(UnderOf(sim, A, head):find("you wear it", 1, true) ~= nil, "the head : you wear it", UnderOf(sim, A, head))
	check(UnderOf(sim, A, neck):find("in your bank", 1, true) ~= nil, "the neck : in your bank", UnderOf(sim, A, neck))
	local model = VisibleModel(sim, A)
	check(model and model._unit == "player" and model._undressed and Tried(model, head) and Tried(model, fury.MAINHAND.best[1]), "the picks on the player's own character in 3D")
	check(A:sees("Method.gg's picks, on you"), "and the model says so")

	-- the head's list
	check(ClickSlot(sim, A, 1), "(the head's slot)")
	check(A:sees("Head: Fury Warrior") and A:sees("Method.gg's pick") and A:sees("The next 10 by Dawnwatch's score") and A:sees("PvP rewards"), "a click on a slot : its list, in sections")
	check(UnderOf(sim, A, nextHead):find("in your bags", 1, true) ~= nil and UnderOf(sim, A, nextHead):find("worn by Brann Oakheart", 1, true) ~= nil,
		"marks : in your bags, worn by a guildmate", UnderOf(sim, A, nextHead))
	ClickRow(sim, A, function(item) return item.id == nextHead end)
	check(Tried(VisibleModel(sim, A), nextHead) and not Tried(VisibleModel(sim, A), head) and A:sees("(on the model)"), "a click on an item tries it on the model, in place of the pick")
	A:click("All Slots")
	check(A:sees("Method.gg's picks: Fury Warrior"), "All Slots goes back")
	ClickSlot(sim, A, 1, "RightButton")
	A:click("menu: Take It off the Model")
	check(Tried(VisibleModel(sim, A), head), "the slot's menu takes it off again")

	-- the gloves : a guildmate makes them ; ask, or plan the materials
	check(UnderOf(sim, A, hands):find("Brann Oakheart makes it", 1, true) ~= nil, "a guildmate who makes the item is named", UnderOf(sim, A, hands))
	ClickRow(sim, A, function(item) return item.id == hands end, "RightButton")
	check(A:button("menu: Ask a Crafter to Make It") and A:button("menu: Put Its Materials on My Plan"), "its menu offers to ask a crafter and to plan the materials")
	A:click("menu: Ask a Crafter to Make It")
	check(A.ns.Hub.Current() == "requests", "asking opens Requests with it filled in")
	A:slash("/dw guide")
	-- the guide and the weapons
	A.ns.Guide.Choose(nil, "wowhead")
	check(A:sees("Wowhead's picks: Fury Warrior"), "another guide : its picks")
	check(A:button("Main + off hand"), "fury's lists have both : the weapons are a choice")
	A:click("Main + off hand")
	check(A:button("Two-hander") and A.ns.Guide.Weapons("fury-warrior", "wowhead") == "2h", "and a click shows the two-hander")
	Wheel(sim, A, -6)
	check(A:sees("the two-hander takes both hands"), "the off hand says why it is empty (further down)")
	for _, client in ipairs({ A, B }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("guide, loadouts: new from the picks, an item put in, a two-hander empties the off hand, renamed, copied out, pasted in, deleted with two clicks", function(sim, check)
	local A, B = GuideFolk(sim)
	local data = GuideData(A)
	local fury = data.LISTS["fury-warrior"]
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	sim.itemStats[fury.HEAD.best[1]] = { ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 12 }
	sim.itemStats[fury.CHEST.best[1]] = { ITEM_MOD_STRENGTH_SHORT = 15 }
	A:slash("/dw guide loadouts")
	check(A:sees("No loadouts yet."), "no loadouts yet : the page says how to make one")
	A:click("New")
	A:click("menu: From Method.gg's picks")
	local loadouts = A.ns.Guide.Loadouts()
	local loadout = loadouts[1]
	local picks = A.ns.Guide.Picks("fury-warrior", "method", false)
	check(#loadouts == 1 and loadout.name == "Fury Warrior" and loadout.slots[1] == picks[1].id and loadout.slots[17] == picks[17].id, "a loadout from the picks, named for the spec")
	check(A:said("Loadout \"Fury Warrior\" made from Method.gg's picks."), "chat says so")
	Wheel(sim, A, -40)
	check(A:sees("Strength 35") and A:sees("Stamina 12") and A:sees("Their stats, added up"), "its totals, further down : the stats added up")
	Wheel(sim, A, 40)
	-- the head : one of the next best
	ClickSlot(sim, A, 1)
	local nextHead = NextOf(A, "fury-warrior", "method", 1).rows[1].id
	ClickRow(sim, A, function(item) return item.id == nextHead end)
	check(A.ns.Guide.Loadout(loadout.id).slots[1] == nextHead and A:said("is in \"Fury Warrior\""), "a click on an item puts it in the slot")
	-- found by name : any head the class can wear, listed or not ; not another class's
	local fury_ = GuideData(A).LISTS["fury-warrior"].HEAD
	local listed = {}
	for _, field in ipairs({ "best", "alt" }) do for _, id in ipairs(fury_[field] or {}) do listed[id] = true end end
	for _, field in ipairs({ "wh", "ranked", "pvp" }) do
		local list = fury_[field] or {}
		for index = 1, #list - 1, 2 do listed[list[index]] = true end
	end
	local hidden, other
	for id, entry in pairs(GuideData(A).ITEMS) do
		if entry[1] == "HEAD" and not listed[id] and (entry[6] or 0) > 0 then
			if entry[6] % 2 == 1 and (not hidden or id < hidden) then hidden = id end
			if entry[6] % 2 == 0 and (not other or id < other) then other = id end
		end
	end
	sim.items[hidden], sim.items[other] = "Helm of the Hidden Vale", "Hidden Vale Cowl"
	check(A:box("guide-find") ~= nil, "a slot's list has a box to find an item by name")
	A:type("guide-find", "hidden VALE")
	check(A:sees("Found by name: \"hidden VALE\"") and UnderOf(sim, A, hidden) ~= nil and UnderOf(sim, A, other) == nil and A:sees("1 item"),
		"Find by name : a head a warrior can wear that no list holds ; not one only another class wears", hidden .. " " .. other)
	check(A:sees("Any item Fury Warrior can wear here, best first."), "the line under the title says what the search covers")
	ClickRow(sim, A, function(item) return item.id == hidden end)
	check(A.ns.Guide.Loadout(loadout.id).slots[1] == hidden, "a found item goes in the slot")
	A:type("guide-find", "zzqq")
	check(A:sees("Nothing for this slot that Fury Warrior can wear has that in its name."), "nothing found : said so")
	A.itemsUnloaded = true
	A:type("guide-find", "vale")
	check(A:sees("have no name from the game yet"), "names the game has not given yet : said so")
	A.itemsUnloaded = nil
	A:type("guide-find", "")
	check(A:sees("The next 10 by Dawnwatch's score"), "the box emptied : the slot's lists again")
	A:type("guide-find", "hidden")
	ClickSlot(sim, A, 2)
	check(A:box("guide-find"):GetText() == "" and A:sees("Neck: Fury Warrior"), "another slot : the box starts empty")
	A.ns.Guide.Put(loadout.id, 1, nextHead)
	-- a two-hander in the main hand : the off hand empties
	local great = A.ns.Guide.Recommended("fury-warrior", "method", "TWOHAND")[1] or { id = fury.TWOHAND.ranked[1] }
	A.ns.Guide.Put(loadout.id, 16, great.id)
	check(A.ns.Guide.Loadout(loadout.id).slots[17] == nil, "a two-hander empties the off hand")
	A.ns.Guide.Put(loadout.id, 17, fury.OFFHAND.ranked[1])
	check(A.ns.Guide.Loadout(loadout.id).slots[16] == nil, "and an off-hand item takes the two-hander's place")
	-- renamed
	A:click("All Slots")
	A:type("loadout-name", "Dagger night; fun")
	A:enter("loadout-name")
	check(A.ns.Guide.Loadout(loadout.id).name == "Dagger night, fun", "renamed (a ; is no part of a name)", A.ns.Guide.Loadout(loadout.id).name)
	-- copied out, pasted in on a guildmate's computer
	A:click("Copy Out")
	local line = A.ns.Guide.Export(loadout.id)
	check(line:match("^Dawnwatch loadout 1;fury%-warrior;[%d=,]+;Dagger night, fun$") ~= nil and A:said("press Ctrl+C"), "Copy Out : the loadout as one line", line)
	B:slash("/dw guide loadouts")
	B:click("Paste In")
	B:type("loadout-paste", line)
	B:click("Add")
	local pasted = B.ns.Guide.Loadouts()[1]
	local same = pasted ~= nil
	for slot, id in pairs(A.ns.Guide.Loadout(loadout.id).slots) do if not pasted or pasted.slots[slot] ~= id then same = false end end
	check(same and pasted.name == "Dagger night, fun" and B:said("added"), "pasted in : the same items, the same name")
	B:click("Paste In")
	B:type("loadout-paste", "Dawnwatch loadout 2;fury-warrior;1=12345;Later")
	B:click("Add")
	check(B:said("comes from a newer Dawnwatch") and #B.ns.Guide.Loadouts() == 1, "a line from a newer Dawnwatch is refused")
	B:type("loadout-paste", "hello there")
	B:click("Add")
	check(B:said("That is not a Dawnwatch loadout."), "and anything else")
	check(#A.ns.Guide.Loadouts() == 1, "each character's own : the paste made none on the first computer")
	-- deleted : two clicks
	A:click("Done")
	A:click("Delete")
	check(#A.ns.Guide.Loadouts() == 1 and A:button("Sure?"), "one click asks")
	A:click("Sure?")
	check(#A.ns.Guide.Loadouts() == 0 and A:said("deleted"), "the second deletes")
	-- at most 20
	for index = 1, 21 do A.ns.Guide.NewLoadout("Many", "fury-warrior", {}) end
	check(#A.ns.Guide.Loadouts() == 20, "at most 20 loadouts", #A.ns.Guide.Loadouts())
	A:reload()
	check(#A.ns.Guide.Loadouts() == 20 and A.ns.Guide.Loadouts()[2].name == "Many 2", "kept for the character, names not repeated")
	for _, client in ipairs({ A, B }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("guide, sets: by kind and class ; a version for each role, the one for the spec ; bonuses ; a loadout from a set", function(sim, check)
	local _, _, C = GuideFolk(sim)
	local G, data = C.ns.Guide, GuideData(C)
	C.talents = { { "Balance", 0 }, { "Feral Combat", 31 }, { "Restoration", 0 } }
	check(G.Chosen() == "feral-dps-druid", "Feral Combat's points : the cat's lists", (G.Chosen()))
	local forever
	for _, set in ipairs(G.Sets("dungeon2", "DRUID")) do if #set.items > 8 then forever = set end end
	check(forever and forever.name == "Feralheart Raiment" and #G.Pieces(forever) == 8, "the druid's tier 0.5 : WoW Forever's, 8 slots")
	local head = G.Pieces(forever)[1]
	local version = G.Version("feral-dps-druid", head.items)
	local most = -1
	for _, id in ipairs(head.items) do most = math.max(most, G.Score("feral-dps-druid", "HEAD", id) or -1) end
	check(#head.items > 1 and G.Score("feral-dps-druid", "HEAD", version) == most and version ~= head.items[1],
		"a slot holds a version for each role ; the cat's is the best scored (here not the set's first)", version)
	check(#G.Sets("dungeon2", "WARRIOR") >= 1 and #G.Sets("dungeon2", nil) > #G.Sets("dungeon2", "DRUID"), "by class, or every class's")
	-- the page
	C.equipped = { [1] = version .. ":0:0:0:0:0:0" }
	C:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(12)
	C:slash("/dw guide sets")
	check(C:button("Tier 1 (raid tokens)  v") ~= nil, "(0.33.0 : the sets open on tier 1)")
	C:click("Tier 1 (raid tokens)  v")
	C:click("Dungeon set 2 (tier 0.5)")
	check(C:sees("Dungeon set 2 (tier 0.5)") and C:sees("Feralheart Raiment") and C:sees("a version per role") and C:sees("Classic's numbers"),
		"Sets : tier 0.5 first ; WoW Forever's and Classic's sets of one name told apart")
	check(C:sees("A version for each role in a slot, all counting towards the one set.") and C:sees("best for Feral (cat) Druid"), "WoW Forever's first : the version for the spec marked")
	check(C:sees("You wear 1 of 8") and C:sees("1/8") and UnderOf(sim, C, version):find("you wear it", 1, true) ~= nil, "what the player wears of it")
	Wheel(sim, C, -60)
	check(C:sees("you wear 1") and C:sees("(2) +8 All Resistances."), "the bonuses below the pieces")
	Wheel(sim, C, 60)
	local model = VisibleModel(sim, C)
	check(model and Tried(model, version), "the set on a model, the spec's versions")
	C:click("Every class")
	check(C:sees("Battlegear of Heroism"), "Every class : the other classes' sets too")
	C:click("Every class")
	C:click("Make a Loadout")
	local loadout = G.Loadouts()[1]
	local feet
	for _, piece in ipairs(G.Pieces(forever)) do if piece.slot == 8 then feet = G.Version("feral-dps-druid", piece.items) end end
	check(loadout and loadout.name == "Feralheart Raiment" and loadout.slots[1] == version and loadout.slots[8] == feet and loadout.slots[2] ~= nil and G.View() == "loadouts",
		"Make a Loadout : the set's pieces, the other slots from the guide, shown in My Loadouts")
	check(C:said("the set's pieces, the other slots from Method.gg's picks"), "chat says what is in it")
	for _, client in ipairs({ C }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("guide, the Gear page: the player's own items marked against the chosen guide ; /dw diag", function(sim, check)
	local A, B = GuideFolk(sim)
	local data = GuideData(A)
	local fury = data.LISTS["fury-warrior"]
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	local below
	for _, pair in ipairs(Pairs(fury.WAIST.ranked)) do if pair[2] < 80 and not below then below = pair[1] end end
	A.equipped = { [1] = fury.HEAD.best[1] .. ":0:0:0:0:0:0", [7] = fury.LEGS.alt and fury.LEGS.alt[1] and (fury.LEGS.alt[1] .. ":0:0:0:0:0:0") or nil,
		[6] = below .. ":0:0:0:0:0:0" }
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	B.equipped = { [1] = fury.HEAD.best[1] .. ":0:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	A.ns.Fire("OPEN_GEAR", A.ns.Me())
	sim.layout(A)
	local function Versus(label)
		for _, widget in ipairs(A.widgets) do
			local entry = rawget(widget, "item")
			if rawget(widget, "versus") and type(entry) == "table" and entry.label == label and sim.visible(widget) then
				return (widget.versus._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			end
		end
	end
	check(Versus("Head") == "BiS", "the guide's pick : BiS", Versus("Head"))
	check(Versus("Waist") == "score " .. A.ns.Guide.Score("fury-warrior", "WAIST", below), "another : its score", Versus("Waist"))
	check(A:sees("Marks: against Method.gg, Fury Warrior (Gear Guide)."), "the page says against what")
	A.ns.Fire("OPEN_GEAR", B.ns.Me())
	sim.layout(A)
	check(Versus("Head") == "", "a guildmate's gear is not marked", Versus("Head"))
	A:slash("/dw diag")
	check(A:said("Gear Guide: 28 specs, " .. (function() local n = 0 for _ in pairs(data.ITEMS) do n = n + 1 end return n end)() .. " items, " .. #data.SETS .. " sets"), "/dw diag : the guide's data")
	for _, client in ipairs({ A, B }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

-- 0.33.0 (the user, 2026-12-11) : "since the raids are out now, we want to have a 'bis' (from the new bosses (confirmed
-- loot)) and then pre-bis for people gearing up for raids" ; "horde only items should not show for alliance characters,
-- vice versa" ; "take into account character racials too" ; "sometimes when linking from gear guide, things dont
-- actually link to chat".
local function FromRaids(source)
	source = tostring(source or "")
	return source:find("Hyjal Summit", 1, true) or source:find("The Barrow Deeps", 1, true) or source:find("Onyxia's Lair", 1, true)
		or source:find("Tier 1: ", 1, true)
end

scenario("guide, raids: Raid BiS from the raids' known loot and tier 1, by score ; for the player's race ; Pre-raid a choice away", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	A.me.race = "Dwarf"
	sim.advance(45)
	NameItems(sim, A)
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	local G, data = A.ns.Guide, GuideData(A)
	check(G.HasRaid() and G.Phase() == "raid", "the guide starts on Raid BiS")
	local key, guideKey = G.Chosen()
	check(key == "fury-warrior" and guideKey == "score" and #G.GuidesOf(key) == 2, "with the raids Dawnwatch's score comes first (0.39.2: then Wowhead's raid set)")
	check(G.MyRace() == 3 and G.Race(key) == 3, "the picks are for the player's race: a Dwarf", tostring(G.MyRace()))
	local _, line = G.Racials(3)
	check(line and line:find("less hit", 1, true) ~= nil, "a Dwarf's racials that count: less hit from gear", line)
	local _, orc = G.Racials(2)
	check(orc and orc:find("none of its racials", 1, true) ~= nil, "an Orc's: none changes which gear is best", orc)
	-- the doll : the data's picks for a Dwarf, with the raids
	local raid = data.PICKS[key].raid
	local picks = G.Picks(key, "score", false)
	local set = raid.sets[raid.races[3].one]
	local same, fromRaids = true, 0
	for slot, id in pairs(set) do
		if not picks[slot] or picks[slot].id ~= id or picks[slot].race ~= 3 then same = false end
		if FromRaids(G.Item(id) and G.Item(id).source) then fromRaids = fromRaids + 1 end
	end
	check(same and picks[1] ~= nil, "Raid BiS on the doll: the data's picks for a Dwarf")
	check(fromRaids >= 3, "several of them drop in the raids or are tier 1", fromRaids)
	-- a slot's list : the raid BiS, the next 5, no PvP rewards
	local sections = G.Sections(key, "score", 1, false)
	check(sections[1].title == "Raid BiS by Dawnwatch's score, for a Dwarf" and sections[1].rows[1].id == picks[1].id, "a slot's list: the Raid BiS for the race", sections[1].title)
	check(sections[2].title == "The next 5 by score" and #sections[2].rows == 5 and #sections == 2, "then the next 5 (no PvP rewards with the raids)", sections[2] and sections[2].title)
	-- 0.39.2 : the game lets a character wear one of The Watchers' signets (equip limit "Watcher's Ring") ; no doll and no
	-- best two rings of the data put two on, for any spec, race or phase
	local function Signet(id) return id and id >= 275968 and id <= 275984 and id ~= 275978 end
	local twoSignets = {}
	for specKey, phases in pairs(data.PICKS) do
		for phase, picked in pairs(phases) do
			for _, row in ipairs(picked.sets or {}) do
				local n = 0
				for _, id in pairs(row) do if Signet(id) then n = n + 1 end end
				if n > 1 then twoSignets[#twoSignets + 1] = specKey .. " " .. phase end
			end
		end
		local rings = data.LISTS[specKey] and data.LISTS[specKey].FINGER
		for _, list in ipairs({ rings and rings.raid or {}, rings and rings.ranked or {} }) do
			if Signet(list[1]) and Signet(list[3]) then twoSignets[#twoSignets + 1] = specKey .. " best two rings" end
		end
	end
	check(#twoSignets == 0 and Signet(275984) and not Signet(19325), "0.39.2: never two of The Watchers' signets worn together", table.concat(twoSignets, ", "))
	local ranked = Pairs(data.LISTS[key].HEAD.raid)
	check(G.Score(key, "HEAD", ranked[1][1]) == 100 and G.Score(key, "HEAD", ranked[2][1]) == ranked[2][2], "scores against the best with the raids", ranked[2][2])
	-- another race : its own picks
	G.SetRace(1)
	set = raid.sets[raid.races[1].one]
	picks = G.Picks(key, "score", false)
	check(G.Race(key) == 1 and picks[1].id == set[1] and picks[1].race == 1, "another race chosen: the picks for a Human")
	G.SetRace(nil)
	check(G.Race(key) == 3, "and back to the player's own")
	G.SetRace(2)
	check(G.Race(key) == 3, "a race of the other side is not one to choose")

	-- the page
	A:slash("/dw guide")
	check(A:sees("Raid BiS: Fury Warrior") and A:button("Raid BiS  v") ~= nil, "/dw guide: Raid BiS, Dawnwatch's score")
	check(A:sees("Raid BiS: loot The Barrow Deeps, Hyjal Summit and Onyxia's Lair are known to drop (AtlasLoot's lists and the loot tables) and tier 1"), "it says what the raid lists stand on")
	check(A:sees("Raid BiS, for a Dwarf. You have"), "and for which race")
	check(A:button("Race: Dwarf  v") ~= nil and A:button("Main + off hand") ~= nil, "the race beside the weapons")
	-- a pick below an item of its slot that scores more (and that no other slot holds) : its hit goes past the aim
	local shown, passed = {}, nil
	for slot, pick in pairs(G.Picks(key, "score", false)) do shown[slot] = pick.id end
	for slot, id in pairs(shown) do
		local dataSlot = G.DataSlot(slot, false)
		local score = G.Score(key, dataSlot, id)
		for _, row in ipairs(G.Ranked(key, dataSlot)) do
			local used = false
			for _, other in pairs(shown) do if other == row.id then used = true end end
			if not used then
				if score and (G.Score(key, dataSlot, row.id) or 0) > score and not passed then passed = id end
				break
			end
		end
	end
	check(passed ~= nil, "(a Dwarf's raid picks pass over a higher score for hit's sake somewhere)")
	local under = passed and UnderOf(sim, A, passed)
	if passed and not under then
		Wheel(sim, A, -20)
		under = UnderOf(sim, A, passed)
		Wheel(sim, A, 20)
	end
	check(under and under:find("hit at the aim", 1, true) ~= nil, "such a pick is marked: hit at the aim", tostring(under))
	A:click("Race: Dwarf  v")
	check(A:button("Race: Human") ~= nil and A:button("Race: Gnome") ~= nil and A:button("Race: Orc") == nil, "the races of the player's side that may be a warrior")
	A:click("Race: Human")
	check(G.Race(key) == 1 and A:sees("Raid BiS, for a Human."), "a race chosen: the picks for it")
	ClickSlot(sim, A, 1)
	check(A:sees("Raid BiS by Dawnwatch's score, for a Human") and A:sees("The next 5 by score") and not A:sees("PvP rewards"), "a slot's list with the raids")
	A:click("All Slots")
	A:click("Raid BiS  v")
	A:click("Pre-raid")
	check(G.Phase() == "pre" and A:sees("Method.gg's picks: Fury Warrior") and A:sees("Pre-raid: gear from outside the raids") and A:button("Race: Human  v") == nil,
		"Pre-raid: the guide chosen before the raids again (Method.gg's), no race to choose")
	A:reload()
	check(A.ns.Guide.Phase() == "pre" and A.ns.Guide.Race(key) == 1, "the phase and the race are kept")
	A:slash("/dw guide raid")
	check(A.ns.Guide.Phase() == "raid" and A:sees("Raid BiS: Fury Warrior"), "/dw guide raid: Raid BiS")
	A:slash("/dw guide pre")
	check(A.ns.Guide.Phase() == "pre", "/dw guide pre: Pre-raid")

	-- the sets : tier 1, bought with the raids' tokens
	local tier = A.ns.Guide.Sets("tier1", "WARRIOR")
	local pieces, tokens = 0, true
	for _, set_ in ipairs(tier) do
		for _, id in ipairs(set_.items) do
			pieces = pieces + 1
			if not tostring(A.ns.Guide.Item(id) and A.ns.Guide.Item(id).source):find("^Tier 1: Corrupted ") then tokens = false end
		end
	end
	check(#tier >= 1 and pieces == 6 * #tier and tokens, "tier 1 for warriors: 6 pieces a set, each bought with a token", #tier .. " " .. pieces)
	A:slash("/dw guide sets")
	check(A:button("Tier 1 (raid tokens)  v") ~= nil and A:sees(tier[1].name), "Sets opens on tier 1", tier[1].name)
	Wheel(sim, A, -60)
	check(A:sees("Each piece is bought with a token that drops in the raids"), "a tier 1 set says where its pieces come from (below its bonuses)")
	check(#A.errors == 0, A.name .. " raised no error")
end)

scenario("guide, raids: Wowhead's raid sets are guides to choose with the raids (0.39.2) ; each phase keeps its own choice", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	A.me.race = "Dwarf"
	sim.advance(45)
	NameItems(sim, A)
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	local G, data = A.ns.Guide, GuideData(A)
	local key = "fury-warrior"
	local guides = G.GuidesOf(key)
	check(G.Phase() == "raid" and #guides == 2 and guides[1].key == "score" and guides[2].key == "wowhead"
		and guides[2].name == "Wowhead: Phase 1 Raid BiS" and guides[2].set == "Phase 1 Raid BiS" and guides[2].credit == "Wowhead, Babyhoof, 16 Dec 2026",
		"with the raids: Dawnwatch's score, then Wowhead's raid set", guides[2] and guides[2].name)
	check(select(2, G.Chosen()) == "score", "Dawnwatch's score shows until another is chosen")
	-- the set on the doll : its items, each "BiS"
	local head = data.LISTS[key].HEAD.rwh
	local picks = G.Picks(key, "wowhead", false)
	check(head and picks[1] and picks[1].id == head[1] and picks[1].rank == "BiS" and not picks[1].fallback, "Wowhead's set on the doll: its head, BiS", picks[1] and picks[1].id)
	check(picks[16] and picks[17] and not picks[16].fallback and not picks[17].fallback, "its main hand and off hand (a Fury set dual wields)")
	check(G.Weapons(key, "wowhead") == "1h", "so the doll shows one-handers")
	-- one of its rings is not in the client's data yet : still the set's, placed by its slot
	local rings = data.LISTS[key].FINGER.rwh
	check(rings and rings[1] == 280212 and G.Item(280212) and G.Item(280212).level == nil and G.Item(280212).slot == "FINGER",
		"a ring not in the client's data yet: in the set, by its slot", rings and rings[1])
	-- a slot's list : the set's pick, then the next by Dawnwatch's score, no PvP
	local sections = G.Sections(key, "wowhead", 1, false)
	check(sections[1].title == "Wowhead's Phase 1 Raid BiS" and sections[1].rows[1].id == head[1] and sections[1].rows[1].score ~= nil,
		"a slot's list: Wowhead's set first, with its score", sections[1].title)
	check(#sections == 2 and sections[2].title:find("by Dawnwatch's score", 1, true) ~= nil and sections[2].rows[1].id ~= head[1],
		"then the next by Dawnwatch's score (not the set's own again), no PvP rewards", sections[2] and sections[2].title)
	-- each phase keeps its own choice
	G.Choose(nil, "wowhead")
	check(select(2, G.Chosen()) == "wowhead", "Wowhead's set chosen with the raids")
	G.SetPhase("pre")
	check(select(2, G.Chosen()) == "method", "before the raids: still the first guide there (Method.gg)", select(2, G.Chosen()))
	G.Choose(nil, "score")
	G.SetPhase("raid")
	check(select(2, G.Chosen()) == "wowhead", "with the raids again: Wowhead's set, as chosen there")
	G.SetPhase("pre")
	check(select(2, G.Chosen()) == "score", "and before them Dawnwatch's score, as chosen there")
	G.SetPhase("raid")
	-- three sets : three choices, each with its own items ; a set that names nothing for a slot leaves it to the score
	local prot = G.GuidesOf("protection-warrior")
	check(#prot == 4 and prot[2].name == "Wowhead: Balanced" and prot[3].key == "wowhead:Offensive" and prot[4].name == "Wowhead: Defensive",
		"Protection Warrior: three sets, three choices", #prot)
	local balanced, offensive = G.Picks("protection-warrior", "wowhead", false), G.Picks("protection-warrior", "wowhead:Offensive", false)
	check(balanced[1] and offensive[1] and balanced[1].id ~= offensive[1].id, "each set its own items (their heads differ)")
	-- a spec whose Wowhead guide had no raid set yet : Dawnwatch's score alone
	check(#G.GuidesOf("combat-rogue") == 1 and G.GuidesOf("combat-rogue")[1].key == "score", "no raid set (the rogues' guides were still pre-raid): the score alone")
	-- a set's item no boss is confirmed to drop : it beats the raid lists, so it scores over 100
	local over = G.Score("affliction-warlock", "FINGER", 278981)
	check(over and over > 100, "a set's item no boss is confirmed to drop scores over 100", over)
	-- the page
	G.Choose(key, "wowhead")
	A:slash("/dw guide")
	check(A:sees("Wowhead's Phase 1 Raid BiS: Fury Warrior"), "/dw guide: Wowhead's set, by name")
	check(A:sees("Raid BiS: Wowhead's Phase 1 Raid BiS (Wowhead, Babyhoof, 16 Dec 2026, read on 16 December 2026)"), "whose it is, and when it was read")
	G.Choose(nil, "score")
	sim.advance(1)
	check(A:sees("by Dawnwatch's score. Wowhead's raid set is under Guide."), "on Dawnwatch's score: Wowhead's set is a choice away")
end)

scenario("guide, sides: the Princess's rings (0.39.2): Thrall's Resolve and the Eye of Orgrimmar the Horde's, Magni's Will and the Songstone of Ironforge the Alliance's", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	sim.advance(45)
	local G = A.ns.Guide
	G.Spec("fury-warrior") -- (loads the data)
	check(G.Item(12544).side == 2 and G.Item(12545).side == 2, "Thrall's Resolve and the Eye of Orgrimmar: Horde (handed in to Thrall)")
	check(G.Item(12543).side == 1 and G.Item(12548).side == 1, "the Songstone of Ironforge and Magni's Will: Alliance (handed in to King Magni)")
	check(not G.ForSide(12544, 1) and G.ForSide(12544, 2), "so an Alliance player is not offered Thrall's Resolve")
end)

scenario("guide, sides: only the player's side's items ; a guide's pick for the other side shows as this side's version", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	local H = sim.client("Grosh Emberhide", { guild = GUILD, class = "WARRIOR", level = 60 })
	A.me.race, H.me.race, H.me.faction = "Human", "Troll", "Horde"
	sim.advance(45)
	NameItems(sim, A)
	local data = GuideData(A)
	for _, client in ipairs({ A, H }) do client.ns.Guide.SetPhase("pre") end
	check(A.ns.Guide.Side() == 1 and H.ns.Guide.Side() == 2, "the sides, as the game says them")
	check(H.ns.Guide.MyRace() == 8 and H.ns.Guide.Race("fury-warrior") == 8, "a Horde player's picks are for their own race (a Troll, not the first by name)")
	-- a guide's pick only one side may have, that has a version for the other
	local spec, slot, pick, twin
	for key, slots in pairs(data.LISTS) do
		for name, entry in pairs(slots) do
			for _, id in ipairs(entry.best or {}) do
				local item = data.ITEMS[id]
				if not pick and item and (item[7] or 0) > 0 and (item[8] or 0) > 0 then spec, slot, pick, twin = key, name, id, item[8] end
			end
		end
	end
	check(pick ~= nil, "(the data has a pick of one side with a version for the other)")
	local own = data.ITEMS[pick][7] == 1 and A or H
	local other = own == A and H or A
	check(own.ns.Guide.Recommended(spec, "method", slot)[1].id == pick, "its own side sees the guide's pick")
	check(other.ns.Guide.Recommended(spec, "method", slot)[1].id == twin, "the other side sees its own version of it", other.ns.Guide.Recommended(spec, "method", slot)[1].id)
	-- the next best by score : none of the other side's
	local function Clean(client, side)
		for key, slots in pairs(data.LISTS) do
			for name in pairs(slots) do
				for _, section in ipairs(client.ns.Guide.Sections(key, "score", client.ns.Guide.SLOT_TO_DOLL[name] or 1, name == "TWOHAND")) do
					for _, row in ipairs(section.rows) do
						local item = data.ITEMS[row.id]
						if item and (item[7] or 0) > 0 and item[7] ~= side then return false, row.id end
					end
				end
			end
		end
		return true
	end
	local clean, found = Clean(A, 1)
	check(clean, "the Alliance sees no Horde-only item in any list", tostring(found))
	clean, found = Clean(H, 2)
	check(clean, "and the Horde no Alliance-only one", tostring(found))
	local hordeOnly, allianceOnly = 0, 0
	for _, entry in pairs(data.ITEMS) do
		if entry[7] == 2 then hordeOnly = hordeOnly + 1 elseif entry[7] == 1 then allianceOnly = allianceOnly + 1 end
	end
	check(hordeOnly > 50 and allianceOnly > 50, "(the data marks items of each side)", hordeOnly .. " " .. allianceOnly)
	-- 100 is the best this side may have
	local best = true
	for key, slots in pairs(data.LISTS) do
		for name, entry in pairs(slots) do
			local first, raw
			for _, pair in ipairs(Pairs(entry.ranked)) do
				local item = data.ITEMS[pair[1]]
				if not first and not (item and (item[7] or 0) > 0 and item[7] ~= 2) then first, raw = pair[1], pair[2] end
			end
			-- (a slot where nothing scores, a relic for a spec whose weights it has none of, stays at 0)
			if first and raw > 0 and H.ns.Guide.Score(key, name, first) ~= 100 then best = false end
		end
	end
	check(best, "the Horde's best by score in each slot scores 100")
	-- the sets : no PvP set only the other side may have
	local named = {}
	for _, set in ipairs(A.ns.Guide.Sets("pvp", nil)) do named[set.name] = true end
	for _, set in ipairs(H.ns.Guide.Sets("pvp", nil)) do named[set.name] = (named[set.name] and "both") or "horde" end
	local apart = 0
	for _, set in ipairs(data.SETS) do
		if set.kind == "pvp" then
			local sides = {}
			for _, id in ipairs(set.items) do sides[data.ITEMS[id] and data.ITEMS[id][7] or 0] = true end
			if sides[2] and not sides[1] and not sides[0] then
				if named[set.name] == "horde" then apart = apart + 1 end
			end
		end
	end
	check(apart >= 1, "a PvP set only the Horde may have: shown to the Horde, not the Alliance", apart)
	-- Find by name : not the other side's
	local hordeHead
	for id, entry in pairs(data.ITEMS) do
		if entry[1] == "HEAD" and entry[7] == 2 and (entry[6] or 0) % 2 == 1 and (not hordeHead or id < hordeHead) then hordeHead = id end
	end
	if hordeHead then
		sim.items[hordeHead] = "Helm of the Warsong Vale"
		local foundA = A.ns.Guide.Find("fury-warrior", 1, false, "warsong vale")
		local foundH = H.ns.Guide.Find("fury-warrior", 1, false, "warsong vale")
		check(#foundA == 0 and #foundH == 1, "Find by name: a Horde-only helm for the Horde only", #foundA .. " " .. #foundH)
	end
	for _, client in ipairs({ A, H }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("guide, links: a shift-click puts the game's own link in chat, opens a chat line when none is, waits for an item the client has not yet", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	sim.advance(45)
	NameItems(sim, A)
	A.talents = { { "Arms", 0 }, { "Fury", 31 }, { "Protection", 0 } }
	A:slash("/dw guide")
	local picks = A.ns.Guide.Picks("fury-warrior", "score", false)
	local head, neck, shoulder = picks[1].id, picks[2].id, picks[3].id
	A.chatBox.shown, A.chatBox.text = false, ""
	A.shift = true
	ClickSlot(sim, A, 1)
	A.shift = nil
	check(A.chatBox.shown and A.chatBox.text == "|cnIQ2:|Hitem:" .. head .. "::::::::60:::::::::|h[" .. sim.items[head] .. "]|h|r",
		"no chat line open: a shift-click on a slot opens one with the game's own link in it", A.chatBox.text)
	-- an item the client has not loaded : the game is asked, the link goes in when it comes
	A.chatBox.text = "need "
	A.unloaded = { [neck] = true }
	local asked = A.itemRequests or 0
	A.shift = true
	ClickSlot(sim, A, 2)
	A.shift = nil
	check(A.chatBox.text == "need " and (A.itemRequests or 0) > asked, "an item the client has not yet: nothing goes in, the game is asked for it", A.chatBox.text)
	A.unloaded = nil
	A:fire("GET_ITEM_INFO_RECEIVED", neck, true)
	check(A.chatBox.text == "need |cnIQ2:|Hitem:" .. neck .. "::::::::60:::::::::|h[" .. sim.items[neck] .. "]|h|r", "when it comes, it goes into the open chat line", A.chatBox.text)
	-- one the server does not know : said so, nothing goes in
	A.chatBox.text = ""
	A.unloaded = { [shoulder] = true }
	A.shift = true
	ClickSlot(sim, A, 3)
	A.shift = nil
	A:fire("GET_ITEM_INFO_RECEIVED", shoulder, false)
	check(A.chatBox.text == "" and A:said("the game does not know that item"), "an item the game does not know: said so")
	A.unloaded = nil
	-- late : after the wait, nothing goes in
	A.unloaded = { [shoulder] = true }
	A.shift = true
	ClickSlot(sim, A, 3)
	A.shift = nil
	sim.advance(A.ns.Kit.LINK_WAIT + 2)
	A.unloaded = nil
	A:fire("GET_ITEM_INFO_RECEIVED", shoulder, true)
	check(A.chatBox.text == "", "an item that comes too late is not put in (the player has moved on)", A.chatBox.text)
	-- the menu's Link It in Chat, and a row of a slot's list
	A.chatBox.text = "look "
	ClickSlot(sim, A, 1, "RightButton")
	A:click("menu: Link It in Chat")
	check(A.chatBox.text == "look |cnIQ2:|Hitem:" .. head .. "::::::::60:::::::::|h[" .. sim.items[head] .. "]|h|r", "Link It in Chat: the game's link", A.chatBox.text)
	ClickSlot(sim, A, 1)
	A.chatBox.text = ""
	A.shift = true
	local row = ClickRow(sim, A, function(item) return item.id ~= nil and item.id ~= head end)
	A.shift = nil
	check(row and A.chatBox.text:find("|Hitem:" .. row.id .. "::::::::60", 1, true) ~= nil, "a shift-click on a row of a slot's list", A.chatBox.text)
	-- a vault slot : the item string with its numbers stays
	check(A.ns.Kit.ChatLink("|cff1eff00|Hitem:" .. head .. ":1704:0:0|h[" .. sim.items[head] .. "]|h|r") == true
		and A.chatBox.text:find("|Hitem:" .. head .. ":1704:0:0|h", 1, true) ~= nil, "a link with an enchantment keeps its numbers", A.chatBox.text)
	check(#A.errors == 0, A.name .. " raised no error")
end)
