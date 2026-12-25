-- Dawnwatch: the Consumables page (0.45.0 ; the user, 2026-12-24 : "add a section for bis consumables for class, each
-- consumable slot, and when clicked it should show the next best consumable for that slot for their class/spec/race
-- combo"). Left : every kind of consumable with the best of it ; right : the one clicked, its best and the next best.
-- Class, spec and race are the Gear Guide's choices. Features\Consumables.lua has what it shows.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C
local Guide, Consumables = ns.Guide, ns.Consumables

local GREEN, GOLD, DIM = "|cff1eff00", "|cffffd100", "|cff8a8078"
local TOP, LEFT_WIDTH, GAP = 62, 384, 8
local MARKS = { pick = "Method.gg's first choice", named = "in Method.gg's guide" }
local ELIXIR = { STR = true, AGI = true, INT = true, SPI = true }

local page, classChoice, specChoice, raceChoice, info, slots, title, about, list
local picked -- the kind whose list is shown

local function Link(id) return Kit.ItemLink(id, Compat.ItemName(id)) end

-- "12 with you", "5 in your bank", or nil
local function Held(id)
	local bags, all = Compat.ItemCount(id)
	if type(bags) == "number" and bags > 0 then return GREEN .. bags .. " with you|r" end
	if type(all) == "number" and all > 0 then return GOLD .. all .. " in your bank|r" end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- The lists

local function Place(row, left, right)
	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", row, "LEFT", left, 0)
	for _, part in ipairs({ "thing", "gives", "from" }) do
		if row[part] then row[part]:SetPoint("RIGHT", row, "RIGHT", right, 0) end
	end
end

local function Tooltip(row, item)
	local lines = {}
	local data = Consumables.Item(item.id)
	if item.mark then lines[#lines + 1] = MARKS[item.mark] .. " for this spec." end
	if item.score then
		lines[#lines + 1] = "Dawnwatch's score: " .. item.score .. " (100 is the best of its kind for this spec and race)."
	end
	if data then
		lines[#lines + 1] = "From: " .. data.source .. "."
		if data.unsure then lines[#lines + 1] = "It is in the game's files, but nothing confirms yet that WoW Forever has it: listed last for that." end
	end
	lines[#lines + 1] = item.click
	Kit.LinkTip(row, "item:" .. item.id, lines)
end

local function Bar(row)
	row.bar = Kit.Bar(row)
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -3)
	row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 3)
	row.barTitle = Kit.Title(Kit.Text(row.bar, 13, "goldHi"), 13)
	row.barTitle:SetPoint("LEFT", row.bar, "LEFT", 10, 0)
end

-- Heading or item ; true for a heading.
local function Heading(row, item, parts)
	local heading = item.heading ~= nil
	row.bar:SetShown(heading)
	for _, part in ipairs(parts) do row[part]:SetShown(not heading) end
	if heading then
		row.barTitle:SetText(item.heading)
		Kit.LinkTip(row, nil, nil)
	end
	return heading
end

local function SlotRow(row)
	Bar(row)
	row.kind = Kit.Text(row, 11, "gold", "RIGHT")
	row.kind:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.kind:SetWidth(86)
	row.icon = Kit.Icon(row, 26)
	row.thing = Kit.Text(row, 12, "text")
	row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", 124, -3)
	row.gives = Kit.Text(row, 11, "dim")
	row.gives:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 124, 3)
	Place(row, 92, -6)
end

local function SlotFill(row, item)
	if Heading(row, item, { "kind", "icon", "thing", "gives" }) then return end
	row.kind:SetText(item.label)
	row.icon:SetItem(item.id)
	row.thing:SetText(Link(item.id))
	local data = Consumables.Item(item.id)
	local held = Held(item.id)
	row.gives:SetText((held and (held .. DIM .. "  -  |r") or "") .. (data and data.gives or ""))
	Tooltip(row, item)
end

local function ItemRow(row)
	Bar(row)
	row.icon = Kit.Icon(row, 32)
	row.thing = Kit.Text(row, 12, "text")
	row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -3)
	row.gives = Kit.Text(row, 11, "text")
	row.gives:SetPoint("LEFT", row, "LEFT", 42, 0)
	row.from = Kit.Text(row, 11, "dim")
	row.from:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 42, 3)
	row.score = Kit.Text(row, 13, "gold", "RIGHT")
	row.score:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -3)
	row.score:SetWidth(34)
	Place(row, 4, -44)
end

local function ItemFill(row, item)
	if Heading(row, item, { "icon", "thing", "gives", "from", "score" }) then return end
	local data = Consumables.Item(item.id)
	row.icon:SetItem(item.id)
	row.thing:SetText(Link(item.id))
	row.gives:SetText(data and data.gives or "")
	local words = {}
	local held = Held(item.id)
	if held then words[#words + 1] = held end
	if item.mark then words[#words + 1] = GOLD .. MARKS[item.mark] .. "|r" end
	if data and data.unsure then words[#words + 1] = "not confirmed in the game" end
	if data then words[#words + 1] = data.source end
	row.from:SetText(table.concat(words, DIM .. "  -  |r"))
	row.score:SetText(item.score and tostring(item.score) or "")
	Tooltip(row, item)
end

local function Menu(item, entries)
	if not item.id then return end
	Guide.CraftMenu(item.id, entries)
	entries[#entries + 1] = { text = "Link It in Chat", func = function() Kit.ChatLink(Link(item.id)) end }
end

------------------------------------------------------------------------------------------------------------
-- Drawing

-- What to know of a kind before its list ; the elixirs' is about critical strike.
local function About(kind, crit, kinds)
	local words = kind.about
	if ELIXIR[kind.key] and crit and crit ~= "" then
		if kind.key == crit then
			words = words .. " Crit from two elixirs does not add up: it is counted here."
		else
			local name = "another"
			for _, other in ipairs(kinds) do if other.key == crit then name = "the " .. other.label end end
			words = words .. " Its crit is not counted: " .. name .. " elixir brings it already."
		end
	end
	if kind.key == "WEAPON" and Guide.ClassOf((Guide.Chosen())) == "ROGUE" then
		words = "A poison on each weapon: Method.gg has Instant Poison on one and Deadly Poison on the other."
	end
	if not kind.rows[1].score then words = words .. " In order of worth, without a score." end
	return words
end

local function Choices(key, race)
	local class, classes, specs, races = Guide.ClassOf(key), {}, {}, {}
	for _, token in ipairs(Guide.CLASSES) do
		if #Guide.SpecsOf(token) > 0 then classes[#classes + 1] = { token, U.ClassName(token) } end
	end
	for _, spec in ipairs(Guide.SpecsOf(class)) do specs[#specs + 1] = { spec.key, spec.name } end
	for _, entry in ipairs(Guide.RacesFor(key)) do races[#races + 1] = { entry.id, entry.name } end
	classChoice:SetOptions(classes)
	classChoice:Set(class)
	specChoice:SetOptions(specs)
	specChoice:Set(key)
	raceChoice:SetShown(#races > 0)
	raceChoice:SetOptions(races)
	raceChoice:Set(race)
	local _, line = Guide.Racials(race)
	Kit.Tip(raceChoice, "Race", "The racials that change what a stat is worth are counted. They move scores a little; the order seldom changes."
		.. (line and ("\n\n" .. line) or "") .. "\n\nYours to start; only your side's races are offered.")
	local date = Consumables.MethodDate(key)
	info:SetText("Best by what each gives this spec and race, from the game's own numbers at level 60. "
		.. (date and ("Marked: what Method.gg's guide names (updated " .. date .. ").") or "Method.gg has no guide for this spec."))
end

local function Draw()
	if not page then return end
	local ready = Consumables.Loaded()
	for _, part in ipairs({ classChoice, specChoice, raceChoice, slots, title, about, list }) do part:SetShown(ready) end
	if not ready then
		info:SetText("The consumables' data is missing: the Dawnwatch Data addon is not installed, turned off in the AddOns list, or older than Dawnwatch.")
		return
	end
	local key = Guide.Chosen()
	local race = Guide.Race(key)
	Choices(key, race)
	local kinds, crit = Consumables.For(key, race)
	local shown, rows, group = nil, {}, nil
	for _, kind in ipairs(kinds) do
		if kind.key == picked then shown = kind end
	end
	shown = shown or kinds[1]
	if not shown then return end
	picked = shown.key
	for _, kind in ipairs(kinds) do
		if kind.group ~= group then
			group = kind.group
			rows[#rows + 1] = { heading = group, still = true }
		end
		local best = kind.rows[1]
		rows[#rows + 1] = { key = kind.key, label = kind.label, id = best.id, score = best.score, mark = Consumables.Mark(key, best.id),
			click = "Click: the next best. Shift-click: link it in chat. Right-click: more." }
	end
	slots.selected = picked
	slots:SetItems(rows)
	title:SetText(shown.label)
	about:SetText(About(shown, crit, kinds))
	local items = {}
	for index, row in ipairs(shown.rows) do
		if index == 1 then items[1] = { heading = "Best", still = true } end
		if index == 2 then items[#items + 1] = { heading = "Next best", still = true } end
		items[#items + 1] = { key = "i" .. row.id, id = row.id, score = row.score, mark = Consumables.Mark(key, row.id),
			click = "Shift-click: link it in chat. Right-click: more." }
	end
	list.selected = nil
	list:SetItems(items)
end

------------------------------------------------------------------------------------------------------------
-- Building

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Consumables")
	classChoice = Kit.Choice(frame, 110, { { "", "" } }, function(class)
		local specs = Guide.SpecsOf(class)
		if specs[1] then Guide.Choose(specs[1].key) end
	end)
	classChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, 0)
	Kit.Tip(classChoice, "Class", "Whose consumables to show: yours to start. The Gear Guide shows the same class.")
	specChoice = Kit.Choice(frame, 140, { { "", "" } }, function(key) Guide.Choose(key) end)
	specChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 264, 0)
	Kit.Tip(specChoice, "Spec", "Yours to start, from your talents; your choice is kept, here and in the Gear Guide.")
	raceChoice = Kit.Choice(frame, 130, { { 0, "" } }, function(race) Guide.SetRace(race) end)
	raceChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 408, 0)
	info = Kit.Text(frame, 11, "dim")
	info:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -30)
	info:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
	info:SetWordWrap(true)

	slots = Kit.List(frame, LEFT_WIDTH, height - TOP, 34, SlotRow, SlotFill)
	ns.Hub.Grow(slots, frame, 0, TOP, LEFT_WIDTH, height - TOP, false, true)
	slots.onSelect = function(item)
		if not item.id then return end
		if Kit.ChatLinkClick() then
			slots:Select(picked)
			return Kit.ChatLink(Link(item.id))
		end
		picked = item.key
		list.offset = 0
		Draw()
	end
	slots.selectWord = function() return "Show the Next Best" end
	slots.onMenu = Menu

	local left = LEFT_WIDTH + GAP
	title = Kit.Title(Kit.Text(frame, 16, "goldHi"), 16)
	title:SetPoint("TOPLEFT", frame, "TOPLEFT", left + 4, -TOP - 2)
	about = Kit.Text(frame, 11, "dim")
	about:SetPoint("TOPLEFT", frame, "TOPLEFT", left + 4, -TOP - 24)
	about:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
	about:SetWordWrap(true)
	list = Kit.List(frame, width - left, height - TOP - 66, 46, ItemRow, ItemFill)
	ns.Hub.Grow(list, frame, left, TOP + 66, width - left, height - TOP - 66, true, true)
	list.onSelect = function(item)
		list:Select(nil)
		if item.id and Kit.ChatLinkClick() then Kit.ChatLink(Link(item.id)) end
	end
	list.onMenu = Menu
end

ns.Hub.AddTab({ key = "consumables", title = "Consumables", section = "character", order = 1.5, build = Build, refresh = Draw,
	about = "The best flask, elixirs, food, weapon oil or stone and potions for your class, spec and race; click one for the next best." })

local function Again()
	if page and page:IsVisible() then ns.Hub.Refresh("consumables") end
end
ns.Listen("GUIDE_CHANGED", Again)
ns.Listen("GEAR_CHANGED", Again) -- (names of items that arrive late come with it : Features\Gear.lua)
ns.OnEvent("BAG_UPDATE_DELAYED", Again)
