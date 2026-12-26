-- Dawnwatch: the Gear page (Raids section). Who wears what : guildmates whose Dawnwatch tells their gear, with their
-- average item level ; the one picked, slot by slot, each item a link with the game's own tooltip and, under it, its
-- enchant (0.25.0 ; "no enchant" marked from the highest level on, where it matters), and beside the list the one
-- picked in 3D (UI\GearModel.lua). The search finds who wears an item (Features\Gear.lua).
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local members, slots, search, title, sub, picked, model

local MODEL_WIDTH = 210
local ENCHANT_GREEN = "|cff1eff00" -- the game's own colour for an enchant in a tooltip
local MISSING_RED = "|cffc0504d"
local DIM = "|cff8a8078"

local function MemberRow(row)
	row.class = Kit.Icon(row, 16)
	row.class:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 26, 0)
	row.name:SetWidth(150)
	row.avg = Kit.Text(row, 12, "goldHi", "RIGHT")
	row.avg:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.avg:SetWidth(58)
end

local function MemberFill(row, item)
	local who = item.who
	row.class:SetShown(who.class ~= nil and row.class:SetClass(who.class))
	row.name:SetText(U.ClassText(who.class, who.name) .. (who.level and who.level > 0 and ("  " .. DIM .. who.level .. "|r") or ""))
	row.avg:SetText(who.avg and ("ilvl " .. who.avg) or "")
end

local function SlotRow(row)
	Kit.Links(row)
	row.slot = Kit.Text(row, 11, "dim", "RIGHT")
	row.slot:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.slot:SetWidth(58)
	-- (0.27.0) under the slot's word, for the player's own : how the item stands against the Gear Guide's choice
	row.versus = Kit.Text(row, 10, "dim", "RIGHT")
	row.versus:SetPoint("LEFT", row, "LEFT", 0, -7)
	row.versus:SetWidth(58)
	row.icon = Kit.Icon(row, 24)
	row.icon:SetPoint("LEFT", row, "LEFT", 64, 0)
	row.thing = Kit.Text(row, 12, "text") -- (not row.item : the list keeps the line's data there)
	row.enchant = Kit.Text(row, 11, "dim")
	row.enchant:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 94, 3)
	row.enchant:SetPoint("RIGHT", row, "RIGHT", -36, 0)
	row.level = Kit.Text(row, 11, "dim", "RIGHT")
	row.level:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.level:SetWidth(30)
end

-- The line under an item : its enchant by name ; "no enchant" (from the highest level on) where the slot takes one.
local function EnchantText(entry)
	local item = entry.item
	local number = item.enchant or 0
	if number > 0 then
		local name = ns.Gear.EnchantName(number)
		return name and (ENCHANT_GREEN .. name .. "|r") or (ENCHANT_GREEN .. "an enchant|r " .. DIM .. "(number " .. number .. ", not in Dawnwatch's list)|r")
	end
	if entry.marks and ns.Gear.TakesEnchant(entry.key, item) then return MISSING_RED .. "no enchant|r" end
	return ""
end

-- The item's name : in the middle of the line alone, or on its upper half with the enchant under it.
local function PlaceName(row, alone)
	row.thing:ClearAllPoints()
	if alone then
		row.thing:SetPoint("LEFT", row, "LEFT", 94, 0)
	else
		row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", 94, -3)
	end
	row.thing:SetPoint("RIGHT", row, "RIGHT", -36, 0)
end

-- The mark under the slot's word : "BiS" (the guide's pick), the guide's word for it, or Dawnwatch's score.
local function VersusText(versus)
	if not versus then return "" end
	if versus.state == "pick" then return ENCHANT_GREEN .. "BiS|r" end
	if versus.state == "listed" then
		local word = versus.rank == "alternative" and "alt." or tostring(versus.rank or "listed")
		return "|cffffd100" .. word .. "|r"
	end
	local colour = versus.state == "above" and ENCHANT_GREEN or ((versus.score or 0) >= 80 and "|cffffd100" or MISSING_RED)
	return colour .. "score " .. tostring(versus.score) .. "|r"
end

local function SlotFill(row, entry)
	row.slot:SetText(entry.label)
	local versus = VersusText(entry.versus)
	row.slot:ClearAllPoints()
	row.slot:SetPoint("LEFT", row, "LEFT", 0, versus ~= "" and 6 or 0)
	row.versus:SetText(versus)
	local item = entry.item
	if not item then
		row.icon:Hide()
		PlaceName(row, true)
		row.thing:SetText(DIM .. "nothing|r")
		row.enchant:SetText("")
		row.level:SetText("")
		return
	end
	row.icon:Show()
	row.icon:SetItem(item.id)
	local link = Kit.ItemLink(item.id, Compat.ItemName(item.id), ns.Gear.ItemString(item))
	row.icon:SetLink("item:" .. ns.Gear.ItemString(item), link)
	local under = EnchantText(entry)
	PlaceName(row, under == "")
	row.thing:SetText(link)
	row.enchant:SetText(under)
	local level = ns.Gear.ItemLevel(item)
	row.level:SetText(level and tostring(level) or "")
end

-- The level of the one picked : the player's own, or the roster's.
local function LevelOf(name)
	if name == ns.Me() then return Compat.Level() end
	local member = ns.Roster.Get(name)
	return member and member.level or nil
end

local function Draw()
	if not members then return end
	local text = U.Trim(search:GetText())
	local items = {}
	for _, who in ipairs(ns.Gear.Members()) do
		if text == "" or U.Contains(who.name, text) or ns.Gear.Wears(who.name, text) then items[#items + 1] = { key = who.name, who = who } end
	end
	members:SetItems(items, text ~= "" and "Nobody wears anything of that name, as far as Dawnwatch knows."
		or "No gear known yet.\n\nEach guildmate's own Dawnwatch tells what they wear (Settings, What you share: My gear).")
	if not picked or not ns.Gear.Of(picked) then picked = items[1] and items[1].key or nil end
	members:Select(picked)
	local entry = picked and ns.Gear.Of(picked)
	local rows = {}
	if entry then
		local marks = (LevelOf(picked) or 0) >= Config.MAX_LEVEL
		-- (0.27.0) the player's own, at the highest level : each item against the Gear Guide's chosen guide
		local against = marks and picked == ns.Me() and ns.Guide and ns.Guide.Loaded()
		for _, slot in ipairs(ns.Gear.SLOTS) do
			local item = entry.slots[slot[1]]
			-- an empty shirt or tabard slot says nothing worth a line
			if item or (slot[1] ~= 4 and slot[1] ~= 19) then
				rows[#rows + 1] = { key = slot[1], label = slot[2], item = item, marks = marks, still = true,
					versus = against and item and ns.Guide.Versus(slot[1], item.id) or nil }
			end
		end
		local member = ns.Roster.Get(picked)
		title:SetText(member and U.ClassText(member.class, picked) or picked)
		local avg, count = ns.Gear.Level(picked)
		local done, of = ns.Gear.Enchanted(picked)
		local guideWords = ""
		if marks and picked == ns.Me() and ns.Guide and ns.Guide.Loaded() then
			local key, guideKey = ns.Guide.Chosen()
			local guide = key and ns.Guide.GuideOf(key, guideKey)
			local spec = key and ns.Guide.Spec(key)
			if guide and spec then guideWords = "Marks: against " .. guide.name .. ", " .. spec.name .. " " .. (U.ClassName(spec.class) or "") .. " (Gear Guide)." end
		end
		sub:SetText((avg and ("Average item level " .. avg .. " over " .. count .. " items. ") or "")
			.. (of and ("Enchanted " .. done .. " of " .. of .. ". ") or "") .. (guideWords ~= "" and guideWords or ("Told " .. U.Since(ns.Now() - (entry.at or 0)) .. ".")))
		model:Show(picked, entry)
	else
		title:SetText("")
		sub:SetText("")
		model:Clear()
		model.frame:Hide()
	end
	slots:SetItems(rows, "")
end

local function Build(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local listWidth = 236
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Guild Gear")
	search = Kit.Edit(frame, 260, 24, "gear-search", "who wears ... (an item or a name)", 40)
	search:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -2)
	search.dwOnChange = function() Draw() end
	local note = Kit.Text(frame, 11, "dim")
	note:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -24)
	note:SetWidth(width - 280)
	note:SetText("What guildmates wear, as each one's own Dawnwatch tells it. Missing enchants are marked from level " .. Config.MAX_LEVEL .. ".")
	members = Kit.List(frame, listWidth, height - 44, 24, MemberRow, MemberFill)
	members:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -44)
	members.onSelect = function(item)
		picked = item.key
		Draw()
	end
	members.selectWord = function() return "Show Their Gear" end
	local left = listWidth + 8
	local right = Kit.Panel(frame, C.panel)
	right:SetSize(width - left, height - 44)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -44)
	title = Kit.Title(Kit.Text(right, 16, "goldHi"), 16)
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -8)
	title:SetWidth(width - left - 20)
	sub = Kit.Text(right, 11, "dim")
	sub:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	sub:SetWidth(width - left - 20)
	slots = Kit.List(right, width - left - MODEL_WIDTH - 24, height - 44 - 52, 34, SlotRow, SlotFill)
	slots:SetPoint("TOPLEFT", right, "TOPLEFT", 8, -46)
	model = ns.GearModel.Make(right, MODEL_WIDTH, height - 44 - 52)
	model.frame:SetPoint("TOPRIGHT", right, "TOPRIGHT", -8, -46)
	model.frame:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -8, 6)
	-- a bigger window : more members, more of their slots ; the model as wide, taller
	ns.Hub.Grow(members, frame, 0, 44, listWidth, height - 44, false, true)
	ns.Hub.Grow(right, frame, left, 44, width - left, height - 44, true, true)
	Kit.Stretch(slots, right, 8, 46, MODEL_WIDTH + 16, 6)
end

ns.Hub.AddTab({ key = "gear", title = "Guild Gear", was = "Gear", wasIn = "0.47.0", section = "guild", order = 6, build = Build, refresh = Draw })
ns.Listen("GEAR_CHANGED", function() ns.Hub.Refresh("gear") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("gear") end)
ns.Listen("GUIDE_CHANGED", function() ns.Hub.Refresh("gear") end)
-- open the Gear page on someone (from their card on the roster)
ns.Listen("OPEN_GEAR", function(name)
	picked = name
	ns.Hub.Open("gear")
end)
