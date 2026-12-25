-- Scenarios for 0.45.0 (the user, 2026-12-24 : "there's a problem with the uniform 3d preview. it's not working. We
-- should also add a section for bis consumables for class, each consumable slot, and when clicked it should show the next
-- best consumable for that slot for their class/spec/race combo"). The Consumables page reads the real data
-- (Dawnwatch_Data\Consumables.lua) ; the checks look its lists up rather than naming items, so that they hold when the
-- tool runs again. Joined to scenarios.lua by run.py. Every name is invented.

local function ConsumableNames(sim, client)
	for id in pairs(client.ns.Compat.BigData("CONSUMABLES").ITEMS) do sim.items[id] = sim.items[id] or ("Brew " .. id) end
end

-- the rows on the screen of the page's two lists : the kinds (left), the items of the one picked (right)
local function ConsumableRows(sim, client)
	local kinds, items = {}, {}
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and type(item) == "table" and item.id and rawget(widget, "gives") and sim.visible(widget) then
			if rawget(widget, "kind") then kinds[#kinds + 1] = widget else items[#items + 1] = widget end
		end
	end
	return kinds, items
end

local function KindRow(sim, client, key)
	for _, row in ipairs((ConsumableRows(sim, client))) do if row.item.key == key then return row end end
end

scenario("0.45.0: Consumables shows the best of every kind, and a click the next best", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	sim.advance(45)
	ConsumableNames(sim, A)
	local ns = A.ns
	ns.Guide.Choose("fury-warrior")
	A:slash("/dw consumes")
	check(ns.Hub.Current() == "consumables", "/dw consumes opens the page")
	local kinds, crit = ns.Consumables.For("fury-warrior", ns.Guide.Race("fury-warrior"))
	check(#kinds > 8 and crit == "AGI", "a fury warrior has its kinds, crit counted on the Agility elixir", #kinds .. " " .. tostring(crit))
	local left, right = ConsumableRows(sim, A)
	check(#left > 5 and left[1].item.id == kinds[1].rows[1].id, "each kind shows its best")
	check(#right > 1 and right[1].item.id == kinds[1].rows[1].id and right[2].item.id == kinds[1].rows[2].id, "beside it, the first kind's list in order")
	check(A:sees("Best") and A:sees("Next best"), "the best and the next best are told apart")

	local agility
	for _, kind in ipairs(kinds) do if kind.key == "AGI" then agility = kind end end
	local row = KindRow(sim, A, "AGI")
	row._scripts.OnClick(row, "LeftButton")
	sim.layout(A)
	_, right = ConsumableRows(sim, A)
	check(right[1].item.id == agility.rows[1].id and right[2].item.id == agility.rows[2].id, "a click on Agility lists its next best")
	check(A:sees("it is counted here"), "and says that crit is counted there")
	row = KindRow(sim, A, "STR")
	row._scripts.OnClick(row, "LeftButton")
	check(A:sees("Its crit is not counted"), "the Strength elixir says its crit is not")

	local ranked = true
	for _, kind in ipairs(kinds) do
		for index = 2, #kind.rows do
			local before, this = kind.rows[index - 1].score, kind.rows[index].score
			if this and (not before or before < this) then ranked = false end
		end
	end
	check(ranked, "every list runs from the best down, what has no score last")
	check(#A.errors == 0, "none of it raised an error", A.errors[1])
end)

scenario("0.45.0: Consumables follows the class, spec and race of the Gear Guide", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "WARRIOR", level = 60 })
	sim.advance(45)
	ConsumableNames(sim, A)
	local ns = A.ns
	ns.Guide.Choose("fire-mage")
	A:slash("/dw consumables")
	check(KindRow(sim, A, "SPELL") ~= nil and KindRow(sim, A, "AP") == nil, "a fire mage has a spell damage elixir and no attack power one")
	check(A:sees("Method.gg's guide names"), "and where the marks come from is said")
	local pages, specs = true, 0
	for _, class in ipairs(ns.Guide.CLASSES) do
		for _, spec in ipairs(ns.Guide.SpecsOf(class)) do
			specs = specs + 1
			for _, race in ipairs(ns.Guide.RacesFor(spec.key)) do
				local kinds = ns.Consumables.For(spec.key, race.id)
				if #kinds < 8 then pages = false end
				for _, kind in ipairs(kinds) do
					for _, entry in ipairs(kind.rows) do if not ns.Consumables.Item(entry.id) then pages = false end end
				end
			end
		end
	end
	check(pages and specs > 20, "every spec has its lists for every race, and every item in them is known", specs)

	-- a race with lists of its own is given them
	local data = ns.Compat.BigData("CONSUMABLES").SPECS["fury-warrior"]
	local own
	for race, lists in pairs(data.races) do if lists.FLASK then own = race end end
	local function Flask(race)
		local out = {}
		for _, entry in ipairs(ns.Consumables.For("fury-warrior", race)[1].rows) do out[#out + 1] = entry.id .. ":" .. tostring(entry.score) end
		return table.concat(out, ",")
	end
	check(own ~= nil and Flask(own) == data.races[own].FLASK and Flask(0) == data.slots.FLASK, "a race's racials change its scores")

	ns.Guide.Choose("discipline-priest")
	sim.advance(1)
	check(A:sees("Method.gg has no guide for this spec."), "the page follows the Gear Guide's spec, and says when nobody's guide backs it")
	check(ns.Consumables.Describe():find("discipline-priest", 1, true) ~= nil, "/dw status says what is shown")
	check(#A.errors == 0, "none of it raised an error", A.errors[1])
end)

scenario("0.45.0: a uniform is tried on the player's own character in 3D", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "PALADIN", level = 60 })
	sim.advance(45)
	A.pendingItems = { [12405] = true } -- the client has still to load the breastplate
	A:slash("/dw uniforms")
	local model
	for _, widget in ipairs(A.widgets) do if widget._kind == "DressUpModel" and sim.visible(widget) then model = widget end end
	check(model ~= nil and model._unit == "player" and model._undressed, "the page has the player's own character in 3D, their gear off")
	local function Worn(id)
		for _, tried in ipairs(model._tried) do if tried.link:find("item:" .. id .. ":", 1, true) or tried.link == "item:" .. id then return true end end
		return false
	end
	check(Worn(12610) and Worn(12409) and Worn(5976), "in the Crimson Templar's pieces and the guild's tabard")
	check(not Worn(12405), "(the breastplate is not loaded yet)")
	sim.advance(3)
	A.pendingItems = nil
	sim.advance(2)
	check(Worn(12405) and Worn(12610), "a piece that arrives late is put on when it is there")
	local units = model._units
	sim.advance(5)
	check(model._units == units, "and then the model is left alone")
	local choice = assert(A:button("Plate  v") or A:button("Plate"))
	choice:Click()
	A:click("Mail")
	check(Worn(7718) and Worn(10328) and not Worn(12405), "another uniform replaces it")
	A.pendingItems = { [7720] = true }
	choice:Click()
	A:click("Cloth")
	check(not Worn(7720) and Worn(7063), "(the chaplain's hat is late)")
	A:slash("/dw home")
	sim.advance(3)
	A.pendingItems = nil
	A:slash("/dw uniforms")
	check(Worn(7720), "a page left half dressed is dressed anew when it is back")
	check(#A.errors == 0, "none of it raised an error", A.errors[1])
end)
