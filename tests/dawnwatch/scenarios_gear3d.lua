-- Scenarios for 0.25.0 (the user, 2026-12-03 : "Let's also add 3d view to the gear screen, enchants, ..."; the plan :
-- docs\dawnwatch-0.24-plan.md, part C). The Gear page shows each item's enchant by name and marks a missing one from
-- the highest level on ; beside the list, the one picked in a 3D model. Joined to scenarios.lua by run.py. Every name
-- is invented ; the enchant names are this build's own (Data\Enchants.lua).

local function Items(sim)
	sim.items[16866], sim.items[18814], sim.items[16865], sim.items[18823] = "Helm of Might", "Choker of the Fire Lord", "Breastplate of Might", "Aged Core Leather Gloves"
	sim.items[17076], sim.items[17106], sim.items[18803], sim.items[18523] = "Bonereaver's Edge", "Malistar's Defender", "Finkle's Lava Dredger", "Brightly Glowing Stone"
	sim.items[18713], sim.items[13938] = "Rhok'delar, Longbow of the Ancient Keepers", "Bonecreeper Stylus"
	sim.itemKinds = {
		[17106] = { "INVTYPE_SHIELD", 4, 6 },
		[18523] = { "INVTYPE_HOLDABLE", 4, 0 },
		[18713] = { "INVTYPE_RANGED", 2, 2 },
		[13938] = { "INVTYPE_RANGEDRIGHT", 2, 19 },
	}
end

local function Members(sim)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "PALADIN", level = 60 })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR", level = 60 })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST", level = 40 })
	sim.advance(45)
	return A, B, C
end

local function Model(client)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "DressUpModel" then return widget end
	end
end

-- How many lines on the client's screen say exactly this.
local function Lines(sim, client, text)
	local count = 0
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "FontString" and sim.visible(widget) and (widget._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == text then count = count + 1 end
	end
	return count
end

-- The line under the item in a slot's row (colours taken out), when that row is on the screen ; nil when it is not.
local function Under(sim, client, label)
	for _, widget in ipairs(client.widgets) do
		local entry = rawget(widget, "item")
		if rawget(widget, "enchant") and type(entry) == "table" and entry.label == label and sim.visible(widget) then
			return (widget.enchant._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		end
	end
end

-- Scroll the slot list (the list whose first line is the head) by `delta` turns of the wheel.
local function Scroll(sim, client, delta)
	for _, widget in ipairs(client.widgets) do
		local items = rawget(widget, "items")
		if type(items) == "table" and items[1] and items[1].label == "Head" and widget._scripts.OnMouseWheel then widget._scripts.OnMouseWheel(widget, delta) end
	end
	sim.layout(client)
end

local function Show(sim, client, name)
	client.ns.Fire("OPEN_GEAR", name)
	sim.layout(client)
end

scenario("gear, enchants: each item's enchant by name ; a missing one marked from level 60 where the slot takes one", function(sim, check)
	local A, B, C = Members(sim)
	Items(sim)
	-- head none, neck none (takes none), chest All Stats +4, hands none, main hand Crusader, a shield with none,
	-- a bow with this build's +3% Hit scope ; an enchant number this build does not know on the legs
	B.equipped = { [1] = "16866:0:0:0:0:0:0", [2] = "18814:0:0:0:0:0:0", [5] = "16865:1891:0:0:0:0:0", [10] = "18823:0:0:0:0:0:0",
		[16] = "17076:1900:0:0:0:0:0", [17] = "17106:0:0:0:0:0:0", [18] = "18713:2523:0:0:0:0:0", [7] = "18803:99999:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	-- a lower level : a held thing in the off hand and a wand
	C.equipped = { [1] = "16866:0:0:0:0:0:0", [5] = "16865:1891:0:0:0:0:0", [17] = "18523:0:0:0:0:0:0", [18] = "13938:0:0:0:0:0:0" }
	C:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)

	check(A.ns.Gear.EnchantName(1900) == "Crusader" and A.ns.Gear.EnchantName(1891) == "All Stats +4" and A.ns.Gear.EnchantName(2523) == "+3% Hit"
		and A.ns.Gear.EnchantName(99999) == nil and A.ns.Gear.EnchantName(0) == nil, "enchant names as this build's tooltips show them")
	check(A.ns.Gear.EnchantName(7883) == "Spell Damage +15 and +1% Critical Strike" and A.ns.Gear.EnchantName(15) == "Stamina +1 and Armor +8",
		"the game's placeholders in a name are filled in, from the enchant's own values or another spell's")
	local takes = function(slot, id) return A.ns.Gear.TakesEnchant(slot, { id = id, enchant = 0, suffix = 0 }) end
	check(takes(1, 16866) and takes(10, 18823) and takes(16, 17076) and not takes(2, 18814) and not takes(11, 17076) and not takes(13, 17076),
		"head, hands and the main hand take an enchant ; neck, rings and trinkets do not")
	check(takes(17, 17106) == true and takes(17, 18523) == false and takes(18, 18713) == true and takes(18, 13938) == false,
		"a shield takes one, a thing held in the off hand does not ; a bow takes a scope, a wand does not")
	check(takes(17, 16866) == nil, "an off-hand item the game has not described is neither", tostring(takes(17, 16866)))

	Show(sim, A, "Brann Oakheart")
	check(A.ns.Hub.Current() == "gear" and Under(sim, A, "Chest") == "All Stats +4" and Under(sim, A, "Head") == "no enchant" and Under(sim, A, "Hands") == "no enchant"
		and Under(sim, A, "Neck") == "", "under each item its enchant by name ; a level 60's empty head and hands marked, the neck not",
		tostring(Under(sim, A, "Chest")) .. "/" .. tostring(Under(sim, A, "Head")) .. "/" .. tostring(Under(sim, A, "Neck")))
	check(Under(sim, A, "Legs") == "an enchant (number 99999, not in Dawnwatch's list)", "an enchant this build's list does not know is still shown, by number", Under(sim, A, "Legs"))
	check(Under(sim, A, "Ranged") == nil, "(the weapons are further down the list)")
	Scroll(sim, A, -20)
	check(Under(sim, A, "Main Hand") == "Crusader" and Under(sim, A, "Off Hand") == "no enchant" and Under(sim, A, "Ranged") == "+3% Hit",
		"further down : the sword's Crusader, the shield marked, the bow's scope", tostring(Under(sim, A, "Main Hand")) .. "/" .. tostring(Under(sim, A, "Off Hand")))
	Scroll(sim, A, 20)
	check(A:sees("Enchanted 4 of 7."), "the count : enchanted of those that take one", (A.ns.Gear.Enchanted("Brann Oakheart")))
	check(A:sees("Missing enchants are marked from level 60."), "the page says from when missing enchants are marked")

	Show(sim, A, "Mira Vale")
	check(Under(sim, A, "Chest") == "All Stats +4" and Under(sim, A, "Head") == "" and Lines(sim, A, "no enchant") == 0, "a level 40 : the enchant shown, nothing marked missing")
	check(A:sees("Enchanted 1 of 2."), "the held thing and the wand do not count", (A.ns.Gear.Enchanted("Mira Vale")))
	check(not A:sees("Shirt") and not A:sees("Tabard"), "an empty shirt or tabard slot takes no line")
	A:slash("/dw diag")
	check(A:said("280 enchant names known; 3D model: can be drawn"), "/dw diag says how many enchant names it knows, and whether a model can be drawn")
	for _, client in ipairs({ A, B, C }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("gear, model: you as you are, a guildmate close by as they are, anyone else's gear on your character", function(sim, check)
	local A, B, C = Members(sim)
	Items(sim)
	B.equipped = { [1] = "16866:0:0:0:0:0:0", [5] = "16865:1891:0:0:0:0:0", [16] = "17076:1900:0:0:0:0:0", [17] = "17106:0:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	A.equipped = { [5] = "16865:0:0:0:0:0:0" }
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)

	-- someone far away : their gear tried on the player's own character
	Show(sim, A, "Brann Oakheart")
	local model = Model(A)
	check(model and sim.visible(model) and model._unit == "player" and model._undressed == true and #model._tried == 4,
		"a guildmate far away : the player's own character, undressed, each of their items tried on", model and (tostring(model._unit) .. " " .. #(model._tried or {})))
	local hands = {}
	for _, tried in ipairs(model._tried) do hands[tried.link:match("^item:(%d+)")] = tried end
	check(hands["17076"].hand == "MAINHANDSLOT" and hands["17076"].enchant == 1900 and hands["17106"].hand == "SECONDARYHANDSLOT" and hands["17106"].enchant == nil
		and hands["16865"].hand == nil and hands["16865"].link == "item:16865:1891:0:0:0:0:0", "weapons go in their hand, with their enchant's glow ; armour as worn")
	check(A:sees("Their gear, on your own character"), "and the page says whose body it is")
	local tip = A:hover(model)
	local said = {}
	for _, line in ipairs(tip or {}) do said[#said + 1] = type(line) == "table" and tostring(line[1] or line.text) or tostring(line) end
	check(table.concat(said, " "):find("only when they are in your group and close by", 1, true) ~= nil, "pointed at, it says why", table.concat(said, " | "))
	A.ns.Hub.Close()

	-- drawn again, the same : not dressed again ; new gear : dressed again
	local units = model._units
	Show(sim, A, "Brann Oakheart")
	A.ns.Hub.Refresh("gear")
	check(model._units == units, "the same guildmate in the same gear is not dressed again each time the page draws")
	B.equipped[10] = "18823:0:0:0:0:0:0"
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	check(model._units == units + 1 and #model._tried == 5, "their gear changes : dressed again", #model._tried)

	-- the player themselves
	Show(sim, A, "Corin Vale")
	check(model._unit == "player" and model._undressed == false and #model._tried == 0 and A:sees("You, as you are"), "yourself : your character as it is")

	-- a guildmate in the group : close by, as they are ; out of sight, their gear on yours
	sim.group = { members = { "Corin Vale", "Brann Oakheart" }, leader = "Corin Vale" }
	A.near = { ["Brann Oakheart"] = true }
	Show(sim, A, "Brann Oakheart")
	check(model._unit == "party1" and #model._tried == 0 and A:sees("As they are: in your group, close by"), "in the group and close by : the game draws them as they are", tostring(model._unit))
	A.near = {}
	A.ns.Hub.Refresh("gear")
	check(model._unit == "player" and #model._tried == 5, "gone out of sight : their gear on the player's character again")
	for _, client in ipairs({ A, B, C }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("gear, model: turned by dragging, closer with the wheel, Reset, weapons sheathed or drawn, a model not ready yet", function(sim, check)
	local A, B = Members(sim)
	Items(sim)
	B.equipped = { [16] = "17076:1900:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	A.modelNotReady = true
	Show(sim, A, "Brann Oakheart")
	local model = Model(A)
	check(model._unit == nil and A:sees("Your character is not ready to draw yet..."), "the player's character not ready to draw : it says so, and waits")
	A.modelNotReady = nil
	sim.advance(1.5)
	check(model._unit == "player" and #model._tried == 1 and A:sees("Their gear, on your own character"), "ready a moment later : dressed")
	check(model._rotation == A.ns.GearModel.ROTATION and model._zoom == 0 and model._sheathed == false, "it starts a little turned, from afar, weapons in hand")

	A.cursor = { 500, 400 }
	model._scripts.OnMouseDown(model, "LeftButton")
	A.cursor = { 600, 400 }
	model._scripts.OnUpdate(model, 0.05)
	check(math.abs(model._rotation - (A.ns.GearModel.ROTATION + 100 * A.ns.GearModel.DRAG)) < 1e-6, "dragging 100 pixels turns it by a radian", model._rotation)
	model._scripts.OnMouseUp(model, "LeftButton")
	A.cursor = { 900, 400 }
	model._scripts.OnUpdate(model, 0.05)
	check(math.abs(model._rotation - (A.ns.GearModel.ROTATION + 1)) < 1e-6, "let go, it stays")
	for _ = 1, 9 do model._scripts.OnMouseWheel(model, 1) end
	check(model._zoom == A.ns.GearModel.ZOOM_MAX, "the wheel brings it closer, no closer than the game's own models come", model._zoom)
	model._scripts.OnMouseWheel(model, -1)
	check(math.abs(model._zoom - (A.ns.GearModel.ZOOM_MAX - A.ns.GearModel.ZOOM_STEP)) < 1e-6, "and back")
	A:click("Reset")
	check(model._rotation == A.ns.GearModel.ROTATION and model._zoom == 0, "Reset : turned back, stepped back")
	A:click("Sheathe")
	check(model._sheathed == true and A:button("Draw") ~= nil, "Sheathe puts the weapons away ; the button then draws them")
	A:click("Draw")
	check(model._sheathed == false and A:button("Sheathe") ~= nil, "and Draw takes them in hand again")
	for _, client in ipairs({ A, B }) do check(#client.errors == 0, client.name .. " raised no error") end
end)
