-- Scenarios for 0.41.0, My Gear (the user, 2026-12-19 : "instead of 'bis and pre-bis' being the first thing that comes
-- up, i want current gear to be the first thing that comes up, and then i want there to be a potential/easy upgrades
-- section, that is dynamic and based on the players level/talents/situation"). My Gear reads Data\Levelling.lua, the
-- real data ; the checks look items up in it rather than naming them, so that they hold when the tool runs again.
-- Joined to scenarios.lua by run.py. Every name is invented.

local WARRIOR, ROGUE = 1, 8

local function LevelData(client) return client.ns.Compat.BigData("LEVELLING") end

-- the first item (by number) of the data that passes the test ; test(row, id)
local function Pick(client, test)
	local ids = {}
	for id in pairs(LevelData(client).ITEMS) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		if test(LevelData(client).ITEMS[id], id) then return id end
	end
	return nil
end

local function For(row, bit) return math.floor(row[6] / bit) % 2 == 1 and row[7] ~= 2 end

local function Worn(id) return id .. ":0:0:0:0:0:0" end

local function Find(list, id)
	for _, up in ipairs(list or {}) do
		if up.id == id then return up end
	end
	return nil
end

local function Folk(sim, level, class)
	local A = sim.client("Corin Vale", { guild = GUILD, class = class or "WARRIOR", level = level })
	local B = sim.client("Mira Vale", { guild = GUILD, class = "PALADIN", level = 60 })
	sim.advance(45)
	for id in pairs(LevelData(A).ITEMS) do sim.items[id] = sim.items[id] or ("Gear " .. id) end
	return A, B
end

scenario("my gear 0.41.0: what you wear scored for your level, weak spots, and easy upgrades from your bags, your quest log and dungeons", function(sim, check)
	local A = Folk(sim, 20)
	local data = LevelData(A)
	check(data and data.ITEMS and data.START.WARRIOR == "arms-warrior", "the levelling data is in Dawnwatch_Data, with each class's levelling spec")
	local chest = Pick(A, function(row) return row[1] == "CHEST" and row[2] <= 6 and For(row, WARRIOR) and row[5] ~= 4 end)
	local legs = Pick(A, function(row) return row[1] == "LEGS" and row[2] >= 16 and row[2] <= 20 and For(row, WARRIOR) and row[5] ~= 4 end)
	local feet = Pick(A, function(row) return row[1] == "FEET" and row[2] >= 17 and row[2] <= 20 and For(row, WARRIOR) and row[5] ~= 4 end)
	check(chest and legs and feet, "(items to work with)")
	A.equipped = { [5] = Worn(chest) }
	sim.ilvl = sim.ilvl or {}
	sim.ilvl[chest] = 8
	A.bagLinks = { [0] = { [3] = Worn(legs) } }
	A.bags[legs] = 1
	A.quests = { { id = 166, title = "The Defias Brotherhood", choices = { feet } } }
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	A:fire("QUEST_LOG_UPDATE")
	sim.advance(2)

	local out = A.ns.Upgrades.Compute()
	check(out.key == "arms-warrior" and out.why == "start", "no talents yet : the class's usual levelling spec", tostring(out.key) .. " " .. tostring(out.why))
	local worn = out.slots[5].worn
	check(worn and worn.id == chest and worn.score and worn.score < 100, "the chest worn, with a score for the spec at the level (100 : the best it may wear now)", worn and worn.score)
	check(tostring(out.slots[5].weak):find("item level 8", 1, true) ~= nil, "an item far below the level is a weak spot", out.slots[5].weak)
	local inBags = Find(out.sources.yours, legs)
	check(inBags and inBags.held == "bags" and inBags.slot == 7 and inBags.gain > 0, "already yours : the legs in the bags, for the empty legs slot")
	check(tostring(out.slots[7].weak):find("empty", 1, true) ~= nil, "an empty slot something easy fills is a weak spot", out.slots[7].weak)
	local reward = Find(out.sources.quest, feet)
	check(reward and reward.quest == "The Defias Brotherhood" and reward.slot == 8, "your quest log : the quest's reward, with the quest's name")
	local dungeons = out.sources.dungeon
	local fits, problem = #dungeons > 0, nil
	for _, up in ipairs(dungeons) do
		local row = data.ITEMS[up.id]
		if not For(row, WARRIOR) or row[2] < 10 or row[2] > 22 or row[5] == 4 or data.SOURCES[row[9]][1] ~= "dungeon" then
			fits, problem = false, up.id
		end
	end
	check(fits, "dungeons near the level : drops of required level 10 to 22 a warrior may wear, no plate before 40", problem)
	local ahead = false
	for _, list in pairs(out.sources) do
		for _, up in ipairs(list) do
			if up.req and up.req > 20 then ahead = ahead or (up.at == up.req) end
		end
	end
	check(ahead, "the next two levels' items show, marked with the level they need")
	A.ns.Upgrades.SetAhead(false)
	out = A.ns.Upgrades.Compute()
	local over = 0
	for _, list in pairs(out.sources) do
		for _, up in ipairs(list) do if up.req and up.req > 20 then over = over + 1 end end
	end
	check(over == 0, "without them : nothing above the level", over)
	A.ns.Upgrades.SetAhead(true)

	-- the page : the first of the Character section
	A.ns.Hub.Open("character", true)
	check(A.ns.Hub.Current() == "mygear", "the Character section opens on My Gear", A.ns.Hub.Current())
	sim.advance(1)
	check(A:sees("Easy upgrades") and A:sees("Head") and A:sees("Already yours") and A:sees("Your quest log")
		and A:sees("Dungeons near your level"), "the page : what you wear on the left, then the upgrades by where to get them")
	check(A:sees("Arms Warrior (the class's usual levelling spec; you have no talents yet)"), "it says which spec, and why")
	A:slash("/dw mygear")
	check(A.ns.Hub.Current() == "mygear", "/dw mygear opens it")
	local found = false
	for _, line in ipairs(A.ns.Diag.Lines()) do
		if tostring(line):find("My Gear: ", 1, true) and tostring(line):find("Arms Warrior (start) at level 20", 1, true) then found = true end
	end
	check(found, "/dw diag says what My Gear works with")
end)

scenario("my gear 0.41.0: the spec from talents or chosen ; off-hand weapons only with Dual Wield ; inside a dungeon its drops first", function(sim, check)
	local A = Folk(sim, 15)
	A.talents = { { "Arms", 0 }, { "Fury", 0 }, { "Protection", 5 } }
	A:fire("CHARACTER_POINTS_CHANGED")
	sim.advance(1)
	local out = A.ns.Upgrades.Compute()
	check(out.key == "protection-warrior" and out.why == "talents", "talents : their spec", tostring(out.key))
	A.ns.Upgrades.Choose("fury-warrior")
	out = A.ns.Upgrades.Compute()
	check(out.key == "fury-warrior" and out.why == "chosen", "a spec chosen : kept", tostring(out.key))
	-- a one-hander in the main hand : at 15 a warrior has no Dual Wield, so no weapon is offered for the off hand
	local sword = Pick(A, function(row) return row[1] == "ONEHAND" and row[2] <= 10 and For(row, WARRIOR) end)
	A.equipped = { [16] = Worn(sword) }
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(1)
	out = A.ns.Upgrades.Compute()
	local weaponInOff = false
	for _, up in ipairs(out.slots[17].ups) do
		if LevelData(A).ITEMS[up.id][5] >= 100 then weaponInOff = true end
	end
	check(not out.twoHand and not weaponInOff, "no weapon for the off hand before Dual Wield (20 for warriors)")
	-- inside The Deadmines : its drops first
	A.instance, A.dungeon = true, "The Deadmines"
	A:fire("ZONE_CHANGED_NEW_AREA")
	sim.advance(1)
	out = A.ns.Upgrades.Compute()
	local first = out.sources.dungeon[1]
	check(first and first.here and tostring(first.where):find("^The Deadmines") ~= nil, "inside a dungeon : its own drops first", first and first.where)

	-- a rogue of 12 has Dual Wield (from 10)
	local R = sim.client("Rook Vale", { guild = GUILD, class = "ROGUE", level = 12 })
	sim.advance(5)
	local dagger = Pick(R, function(row) return row[1] == "ONEHAND" and row[2] <= 5 and For(row, ROGUE) end)
	R.equipped = { [16] = Worn(dagger) }
	R:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(1)
	out = R.ns.Upgrades.Compute()
	local offered = false
	for _, up in ipairs(out.slots[17].ups) do
		if LevelData(R).ITEMS[up.id][5] >= 100 then offered = true end
	end
	check(out.key == "combat-rogue" and offered, "a rogue of 12 : weapons for the off hand too", tostring(out.key))
end)

scenario("my gear 0.41.0: the auction house only with a price under the cap and a big gain ; guildmates' crafts", function(sim, check)
	local A, B = Folk(sim, 30)
	local out = A.ns.Upgrades.Compute()
	check(#out.sources.auction == 0 and out.asked > 0, "no price known : nothing from the auction house, and the prices asked for", out.asked)
	local prices = {}
	A.ns.Bridges.AuctionPrice = function(id) return prices[id], 20000 end
	for id in pairs(LevelData(A).ITEMS) do prices[id] = 100 end
	A.ns.Upgrades.Dirty()
	out = A.ns.Upgrades.Compute()
	local list = out.sources.auction
	local fine, slots = #list > 0 and #list <= A.ns.Upgrades.AuctionMax(30), {}
	for _, up in ipairs(list) do
		local row = LevelData(A).ITEMS[up.id]
		if up.gain < 20 or row[8] ~= 2 or row[4] < 2 or row[4] > 3 or slots[up.slot] or not up.price then fine = false end
		slots[up.slot] = true
	end
	check(fine, "cheap : greens and blues that bind when equipped, a gain of 20 or more below level 40, one a slot, at most 5", #list)
	for id in pairs(prices) do prices[id] = A.ns.Upgrades.PriceCap(30) + 1 end
	A.ns.Upgrades.Dirty()
	check(#A.ns.Upgrades.Compute().sources.auction == 0, "over the cap for the level (30 : 4g 50s) : none")

	-- Mira makes a piece of armour a warrior of 30 may wear
	local craft = Pick(A, function(row) return LevelData(A).SOURCES[row[9]][1] == "crafted" and row[1] == "CHEST" and row[2] >= 25 and row[2] <= 30 and For(row, WARRIOR) and row[5] ~= 4 end)
	check(craft ~= nil, "(a crafted chest)")
	sim.items[craft] = "Ironforge Breastplate of Test"
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 200, max = 225, recipes = { [779101] = { name = "Ironforge Breastplate of Test", mats = { { 2840, 8 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(90)
	A:slash("/dw mygear")
	sim.advance(30) -- looking fetched the guild's recipe lists that were out of date
	out = A.ns.Upgrades.Compute()
	local made = Find(out.sources.crafted, craft)
	check(made and made.makers and made.slot == 5, "a guildmate crafts it : with who makes it")
	check(A:sees("A guildmate crafts it") and A:sees("Mira Vale makes it"), "the page says who makes it")
end)

scenario("my gear 0.41.0: mail waits for 40 ; dungeons no more than ten levels below", function(sim, check)
	local A = Guild(sim, 1)
	local HUNTER, MAIL = 4, 3
	-- a hunter at 20 : leather, not mail, until 40 (the data has mail a hunter may wear from low levels)
	local H = sim.client("Wren Ash", { guild = GUILD, class = "HUNTER", level = 20 })
	sim.advance(5)
	local data = LevelData(H)
	check(Pick(H, function(row) return row[5] == MAIL and For(row, HUNTER) and row[2] <= 20 end) ~= nil, "the data holds mail a hunter could wear before 40")
	local out = H.ns.Upgrades.Compute()
	local mail
	for _, list in pairs(out.sources) do
		for _, up in ipairs(list) do
			if data.ITEMS[up.id] and data.ITEMS[up.id][5] == MAIL then mail = up.id end
		end
	end
	check(mail == nil and #out.sources.dungeon > 0, "a hunter at 20 is offered no mail", mail)
	-- a warrior at 45 wearing nothing : no dungeon drop more than ten levels below
	A.level, A.me.level = 45, 45
	A.ns.Upgrades.Dirty()
	out = A.ns.Upgrades.Compute()
	local low
	for _, up in ipairs(out.sources.dungeon) do
		if data.ITEMS[up.id][2] < 35 then low = up.id end
	end
	check(low == nil and #out.sources.dungeon > 0, "a warrior at 45 : dungeon drops from level 35 up", low)
end)
