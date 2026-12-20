-- Dawnwatch: the My Gear page (Character section, 0.41.0 ; Features\Upgrades.lua has what it shows). The user,
-- 2026-12-19 : "instead of 'bis and pre-bis' being the first thing that comes up, i want current gear to be the first
-- thing that comes up, and then i want there to be a potential/easy upgrades section". The first page of Character.
--   Left : what the player wears, slot by slot in the character pane's order, each with Dawnwatch's score for their
--     spec at their level (100 : the best they may wear now there) ; a red mark for a weak spot, a gold one when an
--     easy upgrade is known for the slot.
--   Right : the easy upgrades by where to get them, the easiest first : already yours, your quest log, dungeons near
--     your level, a guildmate crafts it, cheap on the auction house. A click on a slot : that slot's item and its
--     upgrades. Ctrl-click (or the menu) tries an item on in the game's dressing room.
-- (The draft had a paper doll with the 3D model : with the upgrades beside it the page has not the room ; the Gear
-- page shows the player in 3D.)
-- Above : the spec the upgrades are for (from the talents ; before them the class's usual levelling spec ; any of the
-- class's to choose) and whether items for the next two levels show.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local Try = Compat.Try
local C = Kit.C
local Upgrades = ns.Upgrades

local GREEN, GOLD, DIM, RED = "|cff1eff00", "|cffffd100", "|cff8a8078", "|cffc0504d"
local WORN_WIDTH, BODY, WORN_ROW = 276, 54, 21
local OVERVIEW = 4      -- upgrades of each source on the page before a slot is picked
local WHY = { chosen = "your choice", talents = "from your talents", start = "the class's usual levelling spec; you have no talents yet" }

local page, wornList, right, title, sub, back, list, specChoice, ahead, info
local picked            -- the slot shown alone ; nil : every upgrade
local fetched           -- when the guild's out-of-date recipe lists were last asked for
local Draw

------------------------------------------------------------------------------------------------------------
-- Words

local function SpecWords(key)
	local spec = key and ns.Guide.Spec(key)
	if not spec then return "?" end
	return spec.name .. " " .. (U.ClassName(spec.class) or "")
end

local function Link(id, link)
	return link or Kit.ItemLink(id, Compat.ItemName(id))
end

-- Where an upgrade comes from, in a few words : "in your bags", "The Defias Brotherhood (quest)", "The Deadmines:
-- Edwin VanCleef", "Mira Vale makes it", "about 1g 20s"
local function SourceWords(up)
	if up.source == "yours" then return GOLD .. "in your " .. tostring(up.held or "bags") .. "|r" end
	if up.source == "quest" then return GOLD .. "quest: " .. tostring(up.quest) .. "|r" .. (up.choice and (DIM .. " (one of its choices)|r") or "") end
	if up.source == "dungeon" then return (up.here and (GREEN .. "here: |r") or "") .. DIM .. tostring(up.where) .. "|r" end
	if up.source == "crafted" then
		local names = {}
		for _, crafter in ipairs(up.makers and ns.Artisans.Crafters(up.makers) or {}) do names[#names + 1] = crafter.me and "you" or crafter.name end
		if #names == 1 then return names[1] == "you" and "you make it" or (names[1] .. " makes it") end
		return #names .. " guildmates make it"
	end
	if up.source == "auction" then return "auction house, " .. (up.price and ns.Prices.Money(up.price.p) or "?") end
	return ""
end

local function SourceLong(up)
	if up.source == "yours" then return "It is in your " .. tostring(up.held or "bags") .. (up.held == "bank" and " (as you last saw it)." or ".") end
	if up.source == "quest" then
		return "A reward of \"" .. tostring(up.quest) .. "\", in your quest log." .. (up.choice and " It is one of the quest's choices: you get one." or "")
	end
	if up.source == "dungeon" then return "Drops in " .. tostring(up.where) .. " (AtlasLoot's lists)." .. (up.here and " You are in that dungeon now." or "") end
	if up.source == "crafted" then
		local names = {}
		for _, crafter in ipairs(up.makers and ns.Artisans.Crafters(up.makers) or {}) do names[#names + 1] = crafter.me and "you" or crafter.name end
		return "Made by " .. table.concat(names, ", ", 1, math.min(#names, 5)) .. (#names > 5 and ", ..." or "") .. " (right-click to ask)."
	end
	if up.source == "auction" then
		return "It binds when equipped, so it sells at the auction house: " .. (up.price and ns.Prices.Text(up.price) or "no price known")
			.. ". Shown only under " .. ns.Prices.Money(Upgrades.PriceCap(ns.Compat.Level() or 1)) .. " at your level, and for a big gain."
	end
	return ""
end

------------------------------------------------------------------------------------------------------------
-- The rows : a heading across the list, a worn item, an upgrade, or words

local function Row(row)
	row.bar = Kit.Bar(row)
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
	row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 2)
	row.bar:Hide()
	row.barTitle = Kit.Title(Kit.Text(row.bar, 13, "goldHi"), 13)
	row.barTitle:SetPoint("LEFT", row.bar, "LEFT", 10, 0)
	row.barSub = Kit.Text(row.bar, 11, "goldHi", "RIGHT")
	row.barSub:SetPoint("RIGHT", row.bar, "RIGHT", -10, 0)
	row.barSub:SetWidth(240)
	row.label = Kit.Text(row, 11, "dim", "RIGHT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetWidth(56)
	row.icon = Kit.Icon(row, 26)
	row.icon:SetPoint("LEFT", row, "LEFT", 60, 0)
	row.thing = Kit.Text(row, 12, "text") -- (not row.item : the list keeps the line's data there)
	row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", 92, -3)
	row.thing:SetPoint("RIGHT", row, "RIGHT", -126, 0)
	row.under = Kit.Text(row, 11, "dim")
	row.under:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 92, 3)
	row.under:SetPoint("RIGHT", row, "RIGHT", -126, 0)
	row.level = Kit.Text(row, 11, "dim", "RIGHT")
	row.level:SetPoint("RIGHT", row, "RIGHT", -92, 0)
	row.level:SetWidth(30)
	row.track = row:CreateTexture(nil, "ARTWORK")
	row.track:SetSize(50, 6)
	row.track:SetPoint("RIGHT", row, "RIGHT", -36, 0)
	Kit.Paint(row.track, { 0, 0, 0, 0.28 })
	row.fill = row:CreateTexture(nil, "OVERLAY")
	row.fill:SetHeight(6)
	row.fill:SetPoint("LEFT", row.track, "LEFT", 0, 0)
	row.score = Kit.Text(row, 11, "text", "RIGHT")
	row.score:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.score:SetWidth(30)
	row.words = Kit.Text(row, 11, "text")
	row.words:SetPoint("LEFT", row, "LEFT", 10, 0)
	row.words:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.words:SetWordWrap(true)
end

local ITEM_PARTS = { "label", "icon", "thing", "under", "level", "track", "fill", "score" }

local function Score(row, score)
	if score then
		row.score:SetText(tostring(score))
		row.fill:SetWidth(math.max(1, 50 * math.min(score, 100) / 100))
		Kit.Paint(row.fill, score >= 90 and { 0.12, 0.75, 0.12, 1 } or (score >= 70 and { 0.85, 0.66, 0.10, 1 } or { 0.70, 0.25, 0.20, 1 }))
		row.fill:Show()
		row.track:Show()
	else
		row.score:SetText("")
		row.fill:Hide()
		row.track:Hide()
	end
end

local function Fill(row, item)
	local heading, words = item.heading ~= nil, item.words ~= nil
	row.bar:SetShown(heading)
	row.words:SetShown(words)
	for _, part in ipairs(ITEM_PARTS) do row[part]:SetShown(not heading and not words) end
	if heading then
		row.barTitle:SetText(item.heading)
		row.barSub:SetText(item.sub or "")
		Kit.LinkTip(row, nil, nil)
		return
	end
	if words then
		row.words:SetText(item.words)
		Kit.LinkTip(row, nil, nil)
		return
	end
	row.label:SetText(item.label or "")
	local id = item.id
	if not id then
		row.icon:Hide()
		row.thing:SetText(DIM .. (item.empty or "nothing") .. "|r")
		row.under:SetText(item.weak and (RED .. item.weak .. "|r") or "")
		row.level:SetText("")
		Score(row, nil)
		Kit.LinkTip(row, nil, nil)
		Kit.Tip(row, item.label or "", item.weak and ("A weak spot: " .. item.weak .. ".") or "Nothing here.")
		return
	end
	row.icon:SetItem(id)
	row.thing:SetText(Link(id, item.link))
	row.under:SetText(table.concat(item.under or {}, DIM .. "  -  |r"))
	row.level:SetText(item.level and tostring(item.level) or "")
	Score(row, item.score)
	local lines = {}
	for _, line in ipairs(item.lines or {}) do lines[#lines + 1] = line end
	lines[#lines + 1] = item.click or "Shift-click: link it in chat. Right-click: more."
	local target = item.link and item.link:match("|H(item:[%-%d:]+)|h") or ("item:" .. id)
	Kit.LinkTip(row, target, lines)
end

------------------------------------------------------------------------------------------------------------
-- The list's rows

local function ScoreLine(score, key, level)
	return "Dawnwatch's score: " .. tostring(score) .. " (100 is the best a " .. SpecWords(key) .. " may wear here at level " .. level
		.. ", from the items Dawnwatch knows)."
end

local function WornRow(out, slotRow, alone)
	local worn = slotRow.worn
	if slotRow.blocked then
		return { key = "w" .. slotRow.slot, slot = slotRow.slot, label = slotRow.label, empty = "the two-hander takes both hands", still = true }
	end
	if not worn then
		return { key = "w" .. slotRow.slot, slot = slotRow.slot, label = slotRow.label, empty = "nothing", weak = slotRow.weak }
	end
	local under, lines = {}, {}
	if slotRow.weak then under[#under + 1] = RED .. slotRow.weak .. "|r" end
	local enchant = (worn.enchant or 0) > 0 and ns.Gear.EnchantName(worn.enchant)
	if enchant then under[#under + 1] = GREEN .. enchant .. "|r" end
	if #slotRow.ups > 0 and not alone then
		under[#under + 1] = GOLD .. (#slotRow.ups == 1 and "1 easy upgrade" or (#slotRow.ups .. " easy upgrades")) .. "|r"
	end
	if worn.score then lines[#lines + 1] = ScoreLine(worn.score, out.key, out.level) else lines[#lines + 1] = "No score: Dawnwatch knows none of its stats." end
	if slotRow.weak then lines[#lines + 1] = RED .. "A weak spot: " .. slotRow.weak .. ".|r" end
	return { key = "w" .. slotRow.slot, slot = slotRow.slot, label = slotRow.label, id = worn.id, link = worn.link, level = worn.level,
		score = worn.score, under = under, lines = lines, worn = true,
		click = "Shift-click: link it in chat. Right-click: more." }
end

local function UpRow(out, up, withSlot)
	local under = { GREEN .. (up.fills and "empty slot" or ("+" .. up.gain)) .. "|r", SourceWords(up) }
	if up.at then under[#under + 1] = GOLD .. "at " .. up.at .. "|r" end
	local lines = {}
	lines[#lines + 1] = GREEN .. (up.fills and "Nothing is in this slot yet." or ("+" .. up.gain .. " over what you wear in this slot.")) .. "|r"
	if up.score then lines[#lines + 1] = ScoreLine(up.score, out.key, out.level) end
	lines[#lines + 1] = SourceLong(up)
	if up.at then lines[#lines + 1] = GOLD .. "You may wear it from level " .. up.at .. ".|r" end
	local entry = Upgrades.Item(up.id)
	if entry and entry.stats and entry.stats:find("fx1", 1, true) then lines[#lines + 1] = DIM .. "It has an effect the score leaves out (a use, or a chance on hit).|r" end
	return { key = "u" .. up.slot .. ":" .. up.id, slot = up.slot, label = withSlot and Upgrades.SlotWord(up.slot) or nil, id = up.id, link = up.link,
		level = up.level, score = up.score, under = under, lines = lines, up = up,
		click = "Ctrl-click: try it on. Shift-click: link it in chat. Right-click: more." }
end

local function Rows(out)
	local rows = {}
	if not Upgrades.Loaded() then
		rows[1] = { words = "Dawnwatch's levelling data is not there: the Dawnwatch_Data addon is missing or turned off (AddOns at the character screen).", still = true }
		return rows
	end
	if picked then
		local slotRow = out.slots[picked]
		rows[#rows + 1] = { heading = Upgrades.SlotWord(picked) .. ": what you wear", still = true }
		rows[#rows + 1] = WornRow(out, slotRow, true)
		rows[#rows + 1] = { heading = "Easy upgrades", sub = #slotRow.ups == 0 and "none known" or (#slotRow.ups .. " known"), still = true }
		if #slotRow.ups == 0 then
			rows[#rows + 1] = { words = DIM .. "Nothing easy beats it for now, as far as Dawnwatch knows. Quest rewards show once the quest is in your log.|r", still = true }
		end
		for _, up in ipairs(slotRow.ups) do rows[#rows + 1] = UpRow(out, up, false) end
		return rows
	end
	local any = false
	for _, source in ipairs(Upgrades.SOURCES) do
		local ups = out.sources[source[1]]
		if #ups > 0 then
			any = true
			rows[#rows + 1] = { heading = source[2], sub = #ups == 1 and "1 upgrade" or (#ups .. " upgrades"), still = true }
			-- the best few of each source, so that every source shows ; the rest under their slots
			for index = 1, math.min(#ups, OVERVIEW) do rows[#rows + 1] = UpRow(out, ups[index], true) end
			if #ups > OVERVIEW then
				rows[#rows + 1] = { words = DIM .. (#ups - OVERVIEW) .. " more: click a slot on the left for all of its upgrades.|r", still = true }
			end
		end
	end
	if not any then
		rows[#rows + 1] = { heading = "Easy upgrades", sub = "none known", still = true }
		rows[#rows + 1] = { words = DIM .. "Nothing easy beats what you wear for now, as far as Dawnwatch knows. Quest rewards show once the quest is in your log; "
			.. "the auction house's once a guildmate's Auctionator has seen a price.|r", still = true }
	end
	return rows
end

------------------------------------------------------------------------------------------------------------
-- The worn list on the left : a slot a line

local function WornLine(row)
	row.label = Kit.Text(row, 10, "dim", "RIGHT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetWidth(50)
	row.icon = Kit.Icon(row, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 54, 0)
	row.thing = Kit.Text(row, 11, "text")
	row.thing:SetPoint("LEFT", row, "LEFT", 76, 0)
	row.thing:SetPoint("RIGHT", row, "RIGHT", -44, 0)
	row.thing:SetWordWrap(false)
	row.mark = Kit.Text(row, 12, "text", "CENTER")
	row.mark:SetPoint("RIGHT", row, "RIGHT", -30, 0)
	row.mark:SetWidth(12)
	row.score = Kit.Text(row, 11, "text", "RIGHT")
	row.score:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	row.score:SetWidth(28)
end

local function WornFill(row, item)
	local slotRow = item.slotRow
	local worn = slotRow.worn
	row.label:SetText(slotRow.label)
	if worn then
		row.icon:Show()
		row.icon:SetItem(worn.id)
		row.thing:SetText(Link(worn.id, worn.link))
	else
		row.icon:Hide()
		row.thing:SetText(DIM .. (slotRow.blocked and "(the two-hander)" or "nothing") .. "|r")
	end
	row.mark:SetText(slotRow.weak and (RED .. "!|r") or (#slotRow.ups > 0 and (GOLD .. "+|r") or ""))
	local score = worn and worn.score
	row.score:SetText(score and ((score >= 90 and GREEN or (score >= 70 and GOLD or RED)) .. score .. "|r") or "")
	local lines = {}
	if score then lines[#lines + 1] = "Dawnwatch's score: " .. score .. " for your spec at your level (100: the best you may wear here now)." end
	if worn and worn.level then lines[#lines + 1] = "Item level " .. worn.level .. "." end
	local enchant = worn and (worn.enchant or 0) > 0 and ns.Gear.EnchantName(worn.enchant)
	if enchant then lines[#lines + 1] = GREEN .. "Enchant: " .. enchant .. "|r" end
	if slotRow.weak then lines[#lines + 1] = RED .. "A weak spot: " .. slotRow.weak .. ".|r" end
	if #slotRow.ups > 0 then lines[#lines + 1] = GOLD .. (#slotRow.ups == 1 and "1 easy upgrade" or (#slotRow.ups .. " easy upgrades")) .. ".|r" end
	lines[#lines + 1] = "Click: this slot's upgrades. Shift-click: link it. Right-click: more."
	if worn then
		Kit.LinkTip(row, worn.link and worn.link:match("|H(item:[%-%d:]+)|h") or ("item:" .. worn.id), lines)
	else
		Kit.LinkTip(row, nil, nil)
		Kit.Tip(row, slotRow.label, table.concat(lines, "\n"))
	end
end

------------------------------------------------------------------------------------------------------------
-- Drawing

function Draw()
	if not page then return end
	if ns.Artisans and page:IsVisible() and ns.Uptime() - (fetched or -999) > 30 then
		fetched = ns.Uptime()
		ns.Artisans.RequestStale() -- who makes an item : out-of-date lists are asked for when someone looks
	end
	local out = Upgrades.Compute()
	-- the spec
	local options = {}
	for _, spec in ipairs(ns.Guide.SpecsOf(out.class or "")) do options[#options + 1] = { spec.key, spec.name } end
	if #options == 0 then options[1] = { "", "?" } end
	specChoice:SetOptions(options)
	specChoice:Set(out.key or "")
	ahead:Set(Upgrades.Ahead())
	local weak = out.weak > 0 and (RED .. out.weak .. (out.weak == 1 and " weak spot" or " weak spots") .. "|r") or (GREEN .. "no weak spots|r")
	info:SetText("Level " .. out.level .. ", " .. SpecWords(out.key) .. " (" .. (WHY[out.why] or "?") .. ")" .. "  -  " .. weak
		.. "  -  " .. (out.upgrades > 0 and (GOLD .. "easy upgrades for " .. out.upgrades .. (out.upgrades == 1 and " slot" or " slots") .. "|r") or "no easy upgrades known")
		.. (out.average and ("  -  average item level " .. out.average) or ""))
	local worn = {}
	for _, doll_ in ipairs(Upgrades.DOLL) do
		local slotRow = out.slots[doll_[1]]
		if slotRow then worn[#worn + 1] = { key = doll_[1], slotRow = slotRow } end
	end
	wornList:SetItems(worn, Upgrades.Loaded() and "" or "No levelling data.")
	wornList:Select(picked)
	if picked then
		title:SetText(Upgrades.SlotWord(picked))
		sub:SetText("What you wear there, and what easily beats it, the easiest first.")
	else
		title:SetText("Easy upgrades")
		sub:SetText("For your spec at your level, the easiest first. Click a slot on the left for its own.")
	end
	back:SetShown(picked ~= nil)
	list:SetItems(Rows(out), "")
end

------------------------------------------------------------------------------------------------------------
-- Clicks and menus

local function TryOn(item)
	local link = item.link or Compat.ItemLink(item.id)
	if type(DressUpItemLink) ~= "function" or not link then return ns.Print("The game has no dressing room to try it on here.") end
	Try(DressUpItemLink, link)
end

local function Ctrl() return type(IsControlKeyDown) == "function" and IsControlKeyDown() and true or false end

local function OnItem(item)
	if item.heading or item.words then return end
	if item.id and Kit.ChatLinkClick() then return Kit.ChatLink(Link(item.id, item.link)) end
	if item.id and Ctrl() then return TryOn(item) end
end

local function ItemMenu(item, entries)
	if not item.id then return end
	local up = item.up
	entries[#entries + 1] = { text = "Try It On", func = function() TryOn(item) end }
	if up and up.source == "crafted" and up.makers then
		entries[#entries + 1] = { text = "Ask a Crafter to Make It", func = function()
			ns.Fire("OPEN_REQUEST", { item = up.makers.name, recipe = (up.makers.custom or not up.makers.id) and 0 or up.makers.id, target = "" })
		end }
	end
	entries[#entries + 1] = { text = "Link It in Chat", func = function() Kit.ChatLink(Link(item.id, item.link)) end }
end

------------------------------------------------------------------------------------------------------------
-- Building

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("My Gear")
	specChoice = Kit.Choice(frame, 150, { { "", "" } }, function(key) Upgrades.Choose(key) end)
	specChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 100, 0)
	Kit.Tip(specChoice, "Spec", "The spec the scores and upgrades are for: from your talents, and before you have any, the class's usual "
		.. "levelling spec. Choose another and it is kept for this character.")
	ahead = Kit.Check(frame, "Next " .. Upgrades.AHEAD .. " levels too", function(on) Upgrades.SetAhead(on) end)
	ahead:SetPoint("TOPLEFT", frame, "TOPLEFT", 262, -1)
	Kit.Tip(ahead, "The next levels", "Also show upgrades you may wear within " .. Upgrades.AHEAD .. " levels, marked \"at 24\".")
	local guide = Kit.Button(frame, "Gear Guide", 96, 22, "plain")
	ns.Hub.Right(guide, frame, width - 96, 0, 96)
	guide:SetScript("OnClick", function() ns.Hub.Open("guide") end)
	Kit.Tip(guide, "Gear Guide", "Best in slot for level 60: the raids' and the pre-raid lists, sets and your own loadouts.")
	info = Kit.Text(frame, 11, "dim")
	info:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -31)
	info:SetWidth(width - 4)
	info:SetWordWrap(true)

	-- what the player wears, a slot a line
	wornList = Kit.List(frame, WORN_WIDTH, height - BODY, WORN_ROW, WornLine, WornFill)
	wornList:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -BODY)
	wornList.onSelect = function(item)
		if item.slotRow.worn and Kit.ChatLinkClick() then return Kit.ChatLink(Link(item.slotRow.worn.id, item.slotRow.worn.link)) end
		picked = picked ~= item.key and item.key or nil
		Draw()
	end
	wornList.selectWord = function() return "Show the Slot's Upgrades" end
	wornList.onMenu = function(item, entries)
		local worn = item.slotRow.worn
		if worn then
			entries[#entries + 1] = { text = "Link It in Chat", func = function() Kit.ChatLink(Link(worn.id, worn.link)) end }
		end
	end
	ns.Hub.Grow(wornList, frame, 0, BODY, WORN_WIDTH, height - BODY, false, true)

	-- beside it : the upgrades, or one slot's
	local left = WORN_WIDTH + 8
	right = Kit.Panel(frame, C.panel)
	right:SetSize(width - left, height - BODY)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -BODY)
	title = Kit.Title(Kit.Text(right, 16, "goldHi"), 16)
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -8)
	title:SetPoint("RIGHT", right, "RIGHT", -100, 0)
	sub = Kit.Text(right, 11, "dim")
	sub:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	sub:SetPoint("RIGHT", right, "RIGHT", -10, 0)
	back = Kit.Button(right, "All Slots", 86, 22, "plain")
	back:SetPoint("TOPRIGHT", right, "TOPRIGHT", -8, -6)
	back:SetScript("OnClick", function()
		picked = nil
		Draw()
	end)
	Kit.Tip(back, "All Slots", "Back to every upgrade.")
	list = Kit.List(right, width - left - 16, height - BODY - 52, 34, Row, Fill)
	list:SetPoint("TOPLEFT", right, "TOPLEFT", 8, -46)
	list.onSelect = OnItem
	list.selectWord = function() return "Try It On" end
	list.onMenu = function(item, entries) ItemMenu(item, entries) end
	ns.Hub.Grow(right, frame, left, BODY, width - left, height - BODY, true, true)
	Kit.Stretch(list, right, 8, 46, 8, 6)
end

ns.Hub.AddTab({ key = "mygear", title = "My Gear", section = "character", order = 0, build = Build, refresh = function() if page then Draw() end end,
	about = "What you wear, scored for your level and spec, its weak spots, and easy upgrades: your bags, your quest log, dungeons near your level, guild crafters, cheap auctions." })

local function Again() ns.Hub.Refresh("mygear") end
ns.Listen("UPGRADES_CHANGED", Again)
ns.Listen("GUIDE_CHANGED", Again)
ns.Listen("ARTISANS_CHANGED", Again)
ns.Listen("OPEN_MYGEAR", function()
	picked = nil
	ns.Hub.Open("mygear")
end)
