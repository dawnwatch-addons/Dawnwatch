-- Dawnwatch: the Gear Guide page (Raids section, 0.27.0 ; Features\Guide.lua has what it shows). Three views :
--   Best in Slot : a paper doll of the chosen guide's picks, the player's character wearing them in 3D between its
--     slots ; beside it every slot's pick with where it comes from, or one slot's list : the guide's own (Method.gg :
--     its pick and alternatives ; Wowhead : its ranks), the next 10 by Dawnwatch's score, PvP rewards.
--   Sets : dungeon set 2 (tier 0.5), dungeon set 1 (tier 0), PvP, crafted and other sets, for the chosen class or
--     every class : pieces (a version for each role where WoW Forever has them), bonuses, the set on a 3D model.
--   My Loadouts : the player's own, on the same doll ; a click on an item in a slot's list puts it there. New (from
--     the picks, from what you wear, empty, or from a set), renamed, copied out as a line of text and pasted in.
-- Each item : the game's tooltip, a shift-click links it in chat, a right click offers the rest (try it on, put it in
-- a loadout, ask a crafter, its materials on the plan). Marks : worn, in your bags or bank, a guildmate makes it,
-- guildmates wear it.
-- 0.33.0 : a choice of phase under the class (Raid BiS : WoW Forever's raids' confirmed loot and tier 1, by Dawnwatch's
-- score ; Pre-raid : as before), a choice of race beside the weapons (Dawnwatch's picks count its racials) ; only the
-- player's side's items ; tier 1 among the sets. 0.39.2 : with the raids, Wowhead's raid sets are guides to choose too.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C
local Guide = ns.Guide

local GREEN, GOLD, DIM, RED = "|cff1eff00", "|cffffd100", "|cff8a8078", "|cffc0504d"
local DOLL_WIDTH, BODY = 272, 54
local PIECES_WIDTH = 370       -- a set's pieces ; its model beside them
local SLOT_SIZE, SLOT_GAP = 36, 41
local SLOT_NAMES = { [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [15] = "BackSlot", [5] = "ChestSlot", [9] = "WristSlot",
	[10] = "HandsSlot", [6] = "WaistSlot", [7] = "LegsSlot", [8] = "FeetSlot", [11] = "Finger0Slot", [12] = "Finger1Slot",
	[13] = "Trinket0Slot", [14] = "Trinket1Slot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot", [18] = "RangedSlot" }
local LEFT_COLUMN, RIGHT_COLUMN, WEAPONS = { 1, 2, 3, 15, 5, 9, 10 }, { 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local RANK_WORDS = { pick = "pick", alternative = "alternative", BiS = "BiS", Great = "Great", Good = "Good", Option = "Option", PvP = "PvP reward" }

local page, classChoice, specChoice, guideChoice, info, phaseChoice, raceChoice
local views = {}
local doll, model, weapons, right, title, sub, back, emptySlot, list, find
local slotButtons = {}
local setsFrame, kindChoice, everyClass, setList, setTitle, setSub, pieces, setModel, makeFromSet
local bar, loadoutChoice, nameBox, newButton, copyButton, pasteButton, deleteButton, paste, pasteAdd, pasteDone
local view = "bis"
local picked             -- the slot of the doll whose list is shown ; nil : every slot
local trying = {}        -- [slot] = item tried on the doll's model in Best in Slot (a click in a slot's list)
local pickedSet          -- the set shown
local current            -- the loadout shown
local pasting            -- "in" or "out" while the box over the list shows
local deleteAsked        -- when Delete was clicked once (a second click within 5 seconds deletes)
local fetched            -- when the guild's out-of-date recipe lists were last asked for
local finding            -- what the slot's search box holds ; findWhere : the slot and view it was typed for
local findWhere
local Draw

------------------------------------------------------------------------------------------------------------
-- Words

local function SpecWords(key)
	local spec = Guide.Spec(key)
	if not spec then return "?" end
	return spec.name .. " " .. (U.ClassName(spec.class) or "")
end

-- What a guide's picks are called : "Raid BiS" / "Best by score" (Dawnwatch's), "Wowhead's True BiS" (a raid set,
-- 0.39.2), "Method.gg's picks".
local function PicksTitle(guideKey, guide)
	if guideKey == "score" then return Guide.Phase() == "raid" and "Raid BiS" or "Best by score" end
	if guide and guide.set then return "Wowhead's " .. guide.set end
	return (guide and guide.name or "") .. "'s picks"
end

local function ItemName(id)
	return Compat.ItemName(id)
end

local function Link(id)
	return Kit.ItemLink(id, ItemName(id))
end

-- (0.33.0) Did Dawnwatch's pick for a race pass over an item of the slot that scores more, and that no other slot
-- holds ? Then that item's extra hit goes past the spec's aim, which the rest of the picks reach already.
local function PassedOver(key, data, id, items)
	local score = data and Guide.Score(key, data, id)
	if not score then return false end
	local used = {}
	for _, item in pairs(items or {}) do used[item] = true end
	for _, row in ipairs(Guide.Ranked(key, data)) do
		if not used[row.id] then return (Guide.Score(key, data, row.id) or 0) > score end
	end
	return false
end
local PASSED_OVER = "Items here that score more carry hit the rest of the picks already bring to the spec's aim; past it, hit counts for nothing."

-- What the player has of it, who in the guild makes it, who wears it : short words for the line, and longer ones
-- for the tooltip.
local function Marks(id, worn)
	local short, long = {}, {}
	local where = Guide.Holding(id, worn)
	if where == "worn" then
		short[#short + 1] = GREEN .. "you wear it|r"
		long[#long + 1] = GREEN .. "You wear it.|r"
	elseif where == "bags" then
		short[#short + 1] = GOLD .. "in your bags|r"
		long[#long + 1] = GOLD .. "It is in your bags.|r"
	elseif where == "bank" then
		short[#short + 1] = GOLD .. "in your bank|r"
		long[#long + 1] = GOLD .. "It is in your bank.|r"
	end
	local entry = Guide.Makers(id)
	if entry then
		local names = {}
		for _, crafter in ipairs(ns.Artisans.Crafters(entry)) do names[#names + 1] = crafter.me and "you" or crafter.name end
		if #names == 1 then
			short[#short + 1] = (names[1] == "you" and "you make it" or (names[1] .. " makes it"))
		elseif #names > 1 then
			short[#short + 1] = #names .. " guildmates make it"
		end
		if #names > 0 then long[#long + 1] = "Made by " .. table.concat(names, ", ", 1, math.min(#names, 5)) .. (#names > 5 and ", ..." or "") .. " (right-click to ask)." end
	end
	local wearers = Guide.Wearers(id)
	if wearers and #wearers > 0 then
		short[#short + 1] = #wearers == 1 and ("worn by " .. wearers[1]) or ("worn by " .. #wearers .. " guildmates")
		long[#long + 1] = "Worn by " .. table.concat(wearers, ", ", 1, math.min(#wearers, 5)) .. (#wearers > 5 and ", ..." or "") .. "."
	end
	return short, long
end

------------------------------------------------------------------------------------------------------------
-- The rows of the lists : a heading across the list, an item, or words

local function Row(row)
	row.bar = Kit.Bar(row)
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
	row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 2)
	row.bar:Hide()
	row.barTitle = Kit.Title(Kit.Text(row.bar, 13, "goldHi"), 13)
	row.barTitle:SetPoint("LEFT", row.bar, "LEFT", 10, 0)
	row.barSub = Kit.Text(row.bar, 11, "goldHi", "RIGHT")
	row.barSub:SetPoint("RIGHT", row.bar, "RIGHT", -10, 0)
	row.barSub:SetWidth(200)
	row.label = Kit.Text(row, 11, "dim", "RIGHT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetWidth(56)
	row.icon = Kit.Icon(row, 26)
	row.thing = Kit.Text(row, 12, "text") -- (not row.item : the list keeps the line's data there)
	row.under = Kit.Text(row, 11, "dim")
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

local function Show(row, part, shown)
	row[part]:SetShown(shown and true or false)
end

local function Fill(row, item)
	local heading, words = item.heading ~= nil, item.words ~= nil
	row.bar:SetShown(heading)
	row.words:SetShown(words)
	for _, part in ipairs(ITEM_PARTS) do Show(row, part, not heading and not words) end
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
	local left = item.label and 60 or 4
	row.label:SetText(item.label or "")
	row.label:SetShown(item.label ~= nil)
	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", row, "LEFT", left, 0)
	row.thing:ClearAllPoints()
	row.under:ClearAllPoints()
	local id = item.id
	if not id then
		row.icon:Hide()
		row.thing:SetPoint("LEFT", row, "LEFT", left + 32, 0)
		row.thing:SetPoint("RIGHT", row, "RIGHT", -126, 0)
		row.level:ClearAllPoints()
		row.level:SetPoint("RIGHT", row, "RIGHT", -92, 0)
		row.thing:SetText(DIM .. (item.empty or "nothing") .. "|r")
		row.under:SetText("")
		row.level:SetText("")
		row.track:Hide()
		row.fill:Hide()
		row.score:SetText("")
		Kit.LinkTip(row, nil, nil)
		return
	end
	row.icon:SetItem(id)
	local edge = item.noScore and -40 or -126
	row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", left + 32, -3)
	row.thing:SetPoint("RIGHT", row, "RIGHT", edge, 0)
	row.under:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", left + 32, 3)
	row.under:SetPoint("RIGHT", row, "RIGHT", edge, 0)
	row.level:ClearAllPoints()
	row.level:SetPoint("RIGHT", row, "RIGHT", item.noScore and -6 or -92, 0)
	local data = Guide.Item(id)
	local name = Link(id)
	row.thing:SetText(name .. (item.tried and (" " .. GOLD .. "(on the model)|r") or ""))
	local short, long = Marks(id, item.worn)
	local under = {}
	if item.rank and RANK_WORDS[item.rank] then under[#under + 1] = GOLD .. RANK_WORDS[item.rank] .. "|r" end
	if item.version then under[#under + 1] = GOLD .. item.version .. "|r" end
	if item.hint then under[#under + 1] = GOLD .. item.hint .. "|r" end
	if item.note then under[#under + 1] = "\"" .. item.note .. "\"" end
	for _, mark in ipairs(short) do under[#under + 1] = mark end
	if data and data.source then under[#under + 1] = DIM .. data.source .. "|r" end
	row.under:SetText(table.concat(under, DIM .. "  -  |r"))
	local level = data and data.level or ns.Gear.ItemLevel({ id = id })
	row.level:SetText(level and tostring(level) or "")
	local score = item.score
	if item.noScore then
		row.score:SetText("")
		row.fill:Hide()
		row.track:Hide()
	elseif score == 0 then
		-- nothing the score counts : its worth is in its effect (a trinket's use, a chance on hit)
		row.score:SetText(DIM .. "eff.|r")
		row.fill:Hide()
		row.track:Show()
	elseif score then
		row.score:SetText(tostring(score))
		row.fill:SetWidth(math.max(1, 50 * math.min(score, 100) / 100))
		Kit.Paint(row.fill, score >= 95 and { 0.12, 0.75, 0.12, 1 } or (score >= 80 and { 0.85, 0.66, 0.10, 1 } or { 0.70, 0.25, 0.20, 1 }))
		row.fill:Show()
		row.track:Show()
	else
		row.score:SetText(data and data.random and (DIM .. "var.|r") or "")
		row.fill:Hide()
		row.track:Hide()
	end
	-- the game's tooltip, Dawnwatch's lines under it
	local lines = {}
	if item.why then lines[#lines + 1] = item.why end
	if item.note then lines[#lines + 1] = "The guide says: \"" .. item.note .. "\"" end
	if score == 0 then
		lines[#lines + 1] = "Its worth is in its effect (a use, or a chance on hit), which Dawnwatch's score leaves out: the guide's order counts here."
	elseif score then
		lines[#lines + 1] = "Dawnwatch's score: " .. score .. " (100 is the best " .. SpecWords(item.spec) .. " of your side can wear here "
			.. (Guide.Phase() == "raid" and "with the raids" or "before the raids") .. ")."
		if score > 100 then
			-- (0.39.2) a raid set's item no boss is confirmed to drop yet : the raid lists leave it out
			lines[#lines + 1] = "Over 100: it beats everything in Dawnwatch's raid lists, which leave it out as no boss is confirmed to drop it (or its tier token) yet."
		end
		if item.rank and item.rank ~= "by score" and item.rank ~= "PvP" and score < 90 then
			lines[#lines + 1] = "Scores leave out set bonuses, procs and use effects; where they matter, the guide's order wins."
		end
	end
	if data and data.random then lines[#lines + 1] = "Its stats come from the suffix each copy drops with, so it has no score." end
	if data and data.source then lines[#lines + 1] = "Where from: " .. data.source end
	for _, line in ipairs(long) do lines[#lines + 1] = line end
	lines[#lines + 1] = item.click or "Shift-click: link it in chat. Right-click: more."
	Kit.LinkTip(row, "item:" .. id, lines)
end

------------------------------------------------------------------------------------------------------------
-- What the doll shows

-- The doll's items : { [slot] = item } and the guide's picks ({ [slot] = { id, rank, note } }) in Best in Slot.
local function Shown()
	local key, guideKey = Guide.Chosen()
	if view == "loadouts" then
		local loadout = current and Guide.Loadout(current)
		return loadout and loadout.slots or {}, nil, loadout
	end
	local picks = Guide.Picks(key, guideKey, Guide.Weapons(key, guideKey) == "2h")
	local items = {}
	for slot, pick in pairs(picks) do items[slot] = pick.id end
	return items, picks, nil
end

local function TwoHand(items)
	local main = items[16] and Guide.Item(items[16])
	return main ~= nil and main.slot == "TWOHAND"
end

local function SlotWord(slot)
	for _, doll_ in ipairs(Guide.DOLL) do
		if doll_[1] == slot then return doll_[2] end
	end
	return "?"
end

local function DrawDoll(items, picks, worn, loadout)
	local key, guideKey = Guide.Chosen()
	local twoHand = TwoHand(items)
	local guide = Guide.GuideOf(key, guideKey)
	for slot, button in pairs(slotButtons) do
		local id = items[slot]
		if view == "bis" and trying[slot] then id = trying[slot] end
		button.glow:SetShown(picked == slot)
		local lines = {}
		if id then
			button.icon:Show()
			button.icon:SetItem(id)
			button.icon:SetAlpha(1)
			button.word:Hide()
			local where = Guide.Holding(id, worn)
			Kit.Paint(button.icon.dwEdge, where == "worn" and { 0.12, 0.75, 0.12, 1 } or (where and { 0.85, 0.66, 0.10, 1 } or { 0.06, 0.03, 0.02, 0.95 }))
			local pick = picks and picks[slot]
			if view == "bis" and trying[slot] then
				lines[#lines + 1] = "On the model only: a click in the slot's list tried it on. Click the slot to see its list again."
			elseif pick and pick.race then
				lines[#lines + 1] = Guide.PhaseName() .. ", Dawnwatch's score, for " .. tostring(Guide.ARaceName(pick.race))
			elseif pick then
				lines[#lines + 1] = (guide and guide.name or "") .. ": " .. (RANK_WORDS[pick.rank] or pick.rank or "")
			end
			if where == "worn" then lines[#lines + 1] = GREEN .. "You wear it.|r" elseif where then lines[#lines + 1] = GOLD .. "It is in your " .. where .. ".|r" end
			lines[#lines + 1] = "Click: the slot's list. Shift-click: link it. Right-click: more."
			Kit.LinkTip(button, "item:" .. id, lines)
		else
			button.icon:Hide()
			button.word:Show()
			button.word:SetText(slot == 17 and twoHand and "2H" or "")
			local word = SlotWord(slot)
			if slot == 17 and twoHand then
				Kit.LinkTip(button, nil, nil)
				Kit.Tip(button, "Off Hand", "The two-hander in the main hand takes both hands.")
			else
				Kit.LinkTip(button, nil, nil)
				Kit.Tip(button, word, view == "loadouts" and "Nothing here yet. Click: the slot's list, to choose one." or "The guide names nothing here. Click: the slot's list.")
			end
		end
	end
	-- the model : the player's own character in the doll's items
	local worn_ = {}
	for slot, id in pairs(items) do worn_[slot] = id end
	if view == "bis" then
		for slot, id in pairs(trying) do worn_[slot] = id end
	end
	local caption
	if view == "loadouts" then
		caption = loadout and (loadout.name .. ", on you") or "No loadout yet"
	else
		caption = PicksTitle(guideKey, guide) .. ", on you"
	end
	if next(worn_) then model:Wear((view == "loadouts" and ("loadout" .. tostring(current)) or ("bis" .. key .. guideKey)), worn_, caption) else model:Clear() end
	-- the weapons : a choice when the spec has lists for a two-hander and for a main hand and off hand ; the race
	-- Dawnwatch's picks are made for (0.33.0), side by side when both show
	local choice = view == "bis" and Guide.WeaponChoice(key)
	local races = view == "bis" and guideKey == "score" and Guide.RacesFor(key) or {}
	weapons:SetShown(choice and true or false)
	raceChoice:SetShown(#races > 0)
	if choice then weapons:SetLabel(Guide.Weapons(key, guideKey) == "2h" and "Two-hander" or "Main + off hand") end
	if #races > 0 then
		local options = {}
		for _, race in ipairs(races) do options[#options + 1] = { race.id, "Race: " .. race.name } end
		local race = Guide.Race(key)
		raceChoice:SetOptions(options)
		raceChoice:Set(race)
		local racials, line = Guide.Racials(race)
		local words = { "Dawnwatch's picks are made for this race: the racials that change which gear is best are counted.",
			"", tostring(line) }
		for _, racial in ipairs(racials) do words[#words + 1] = DIM .. racial[1] .. ": " .. racial[2] .. "|r" end
		words[#words + 1] = ""
		words[#words + 1] = "Yours to start; only your side's races are offered."
		Kit.Tip(raceChoice, "Race", table.concat(words, "\n"))
	end
	local y = -8 - 8 * SLOT_GAP - 4
	weapons:ClearAllPoints()
	raceChoice:ClearAllPoints()
	if choice and #races > 0 then
		weapons:SetPoint("TOPLEFT", doll, "TOPLEFT", 6, y)
		raceChoice:SetPoint("TOPRIGHT", doll, "TOPRIGHT", -6, y)
	else
		weapons:SetPoint("TOP", doll, "TOP", 0, y)
		raceChoice:SetPoint("TOP", doll, "TOP", 0, y)
	end
end

------------------------------------------------------------------------------------------------------------
-- The list beside the doll : every slot, or one slot's

local function Overview(items, picks, worn, loadout)
	local key, guideKey = Guide.Chosen()
	local guide = Guide.GuideOf(key, guideKey)
	local rows = {}
	local twoHand = TwoHand(items)
	for _, slot in ipairs(Guide.DOLL) do
		local s = slot[1]
		local id = items[s]
		local data = Guide.DataSlot(s, twoHand)
		if s == 17 and twoHand then
			rows[#rows + 1] = { key = "s" .. s, slot = s, label = slot[2], empty = "the two-hander takes both hands", still = true }
		else
			local pick = picks and picks[s]
			rows[#rows + 1] = { key = "s" .. s, slot = s, label = slot[2], id = id, rank = pick and pick.rank, note = pick and pick.note,
				hint = pick and pick.race and PassedOver(key, data, id, items) and "hit at the aim" or nil,
				score = id and data and Guide.Score(key, data, id) or nil, spec = key, worn = worn,
				empty = view == "loadouts" and "nothing yet: click to choose" or "the guide names nothing",
				why = pick and (pick.fallback and ((guide and guide.name or "The guide") .. " names nothing here: Dawnwatch's best by score.")
					or (pick.race and ("Dawnwatch's pick for " .. tostring(Guide.ARaceName(pick.race)) .. ": its racials counted, hit only up to the spec's aim."
						.. (PassedOver(key, data, id, items) and (" " .. PASSED_OVER) or "")))
					or ((guide and guide.name or "") .. "'s " .. (RANK_WORDS[pick.rank] or "pick") .. " for the slot.")) or nil,
				click = "Click: the slot's list. Shift-click: link it in chat. Right-click: more." }
		end
	end
	local totals = Guide.Totals(items, worn)
	if #totals.missing > 0 and totals.filled > 0 then
		rows[#rows + 1] = { heading = "Still to get", sub = #totals.missing .. " of " .. totals.filled, still = true }
		for _, missing in ipairs(totals.missing) do
			local data = Guide.Item(missing.id)
			rows[#rows + 1] = { key = "m" .. missing.slot, slot = missing.slot, id = missing.id, label = SlotWord(missing.slot), spec = key, worn = worn,
				score = data and Guide.DataSlot(missing.slot, twoHand) and Guide.Score(key, Guide.DataSlot(missing.slot, twoHand), missing.id) or nil,
				click = "Click: the slot's list. Shift-click: link it in chat. Right-click: more." }
		end
	end
	if #totals.sets > 0 then
		rows[#rows + 1] = { heading = "Set bonuses", sub = #totals.sets == 1 and "1 set" or (#totals.sets .. " sets"), still = true }
		for _, entry in ipairs(totals.sets) do
			local lines = {}
			for _, bonus in ipairs(entry.bonuses) do
				lines[#lines + 1] = (bonus.on and GREEN or DIM) .. "(" .. bonus.count .. ") " .. bonus.text .. "|r"
			end
			rows[#rows + 1] = { words = GOLD .. entry.set.name .. "|r " .. DIM .. "(" .. entry.count .. " pieces)|r  " .. table.concat(lines, "  "), still = true }
		end
	end
	if #totals.stats > 0 then
		rows[#rows + 1] = { heading = "Their stats, added up", sub = "as the game describes the items", still = true }
		local line = {}
		for index, stat in ipairs(totals.stats) do
			line[#line + 1] = stat.label .. " " .. GOLD .. stat.value .. "|r"
			if #line == 3 or index == #totals.stats then
				rows[#rows + 1] = { words = table.concat(line, DIM .. "    |r"), still = true }
				line = {}
			end
		end
	end
	return rows, totals
end

local function SlotRows(items, picks, worn, loadout)
	local key, guideKey = Guide.Chosen()
	local guide = Guide.GuideOf(key, guideKey)
	local twoHand = view == "loadouts" and TwoHand(items) or Guide.Weapons(key, guideKey) == "2h"
	local sections, data = Guide.Sections(key, guideKey, picked, twoHand)
	local rows = {}
	local click = view == "loadouts" and "Click: put it in this loadout. Shift-click: link it in chat. Right-click: more."
		or "Click: try it on the model. Shift-click: link it in chat. Right-click: more."
	-- the loadout's own item first, when the lists do not hold it
	local own = view == "loadouts" and items[picked] or nil
	if own then
		local listed = false
		for _, section in ipairs(sections) do
			for _, row in ipairs(section.rows) do if row.id == own then listed = true end end
		end
		rows[#rows + 1] = { heading = "In this loadout", still = true }
		rows[#rows + 1] = { key = "own", id = own, spec = key, worn = worn, score = data and Guide.Score(key, data, own) or nil,
			why = listed and "It is in the lists below too." or "Not in the guide's lists for the slot.", click = click }
	end
	for index, section in ipairs(sections) do
		rows[#rows + 1] = { heading = section.title, sub = #section.rows .. (#section.rows == 1 and " item" or " items"), still = true }
		for _, row in ipairs(section.rows) do
			local why, hint
			if section.kind == "pick" and guideKey == "score" then
				why = section.title .. ": its racials counted, hit only up to the spec's aim."
				if view == "bis" and PassedOver(key, data, row.id, items) then
					why, hint = why .. " " .. PASSED_OVER, "hit at the aim"
				end
			elseif section.kind == "pick" or section.kind == "alternative" then
				why = (guide and guide.name or "") .. ": " .. (RANK_WORDS[row.rank] or row.rank or "")
			elseif section.kind == "next" then
				why = "Not in " .. (guide and guide.name or "the guide") .. "'s list; next by Dawnwatch's score."
			elseif section.kind == "pvp" then
				why = "A PvP reward."
			else
				why = section.title
			end
			rows[#rows + 1] = { key = index .. "|" .. row.id, id = row.id, rank = row.rank, note = row.note, score = row.score, spec = key, hint = hint,
				worn = worn, why = why, click = click, tried = view == "bis" and trying[picked] == row.id }
		end
	end
	if #sections == 0 then
		rows[#rows + 1] = { words = DIM .. (data and "The guide's data has nothing for this slot." or "With a two-hander the off hand stays empty.") .. "|r", still = true }
	end
	return rows, data
end

-- A slot's items found by name (any the class can wear, listed or not)
local function FoundRows(items, worn)
	local key, guideKey = Guide.Chosen()
	local twoHand = view == "loadouts" and TwoHand(items) or Guide.Weapons(key, guideKey) == "2h"
	local found, total, waiting = Guide.Find(key, picked, twoHand, finding, Guide.FIND_MAX)
	local click = view == "loadouts" and "Click: put it in this loadout. Shift-click: link it in chat. Right-click: more."
		or "Click: try it on the model. Shift-click: link it in chat. Right-click: more."
	local rows = {}
	rows[#rows + 1] = { heading = "Found by name: \"" .. U.Trim(finding) .. "\"", sub = total > #found and ("the first " .. #found .. " of " .. total) or (total .. (total == 1 and " item" or " items")), still = true }
	for _, row in ipairs(found) do
		rows[#rows + 1] = { key = "f" .. row.id, id = row.id, score = row.score, spec = key, worn = worn, click = click,
			why = row.score and "Found by name." or ("Found by name. No score: Dawnwatch keeps one for each slot's " .. Guide.Kept() .. " best only."),
			tried = view == "bis" and trying[picked] == row.id }
	end
	if waiting > 0 then
		rows[#rows + 1] = { words = DIM .. waiting .. " of the slot's items have no name from the game yet; they are asked for and show here as they come.|r", still = true }
	elseif total == 0 then
		rows[#rows + 1] = { words = DIM .. "Nothing for this slot that " .. SpecWords(key) .. " can wear has that in its name.|r", still = true }
	end
	return rows
end

local function DrawRight(items, picks, worn, loadout)
	local key, guideKey = Guide.Chosen()
	local guide = Guide.GuideOf(key, guideKey)
	back:SetShown(picked ~= nil)
	emptySlot:SetShown(view == "loadouts" and picked ~= nil and loadout ~= nil and items[picked] ~= nil)
	-- the search box : a slot's list only, emptied when another slot, view or loadout shows
	local where = tostring(picked) .. view .. tostring(current)
	if where ~= findWhere then
		findWhere, finding = where, nil
		find:SetText("")
	end
	local searching = picked ~= nil and not pasting and not (view == "loadouts" and not loadout)
	find:SetShown(searching)
	sub:ClearAllPoints()
	sub:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	sub:SetPoint("RIGHT", right, "RIGHT", searching and -176 or -10, 0)
	if pasting then
		list:Hide()
		return
	end
	list:Show()
	if view == "loadouts" and not loadout then
		title:SetText("My Loadouts")
		sub:SetText("Gear of your own choosing, kept for this character.")
		list:SetItems({}, "No loadouts yet.\n\nNew makes one: from " .. (guide and guide.name or "the guide") .. "'s picks, from what you wear, or empty. "
			.. "Sets makes one from a set's pieces, and Paste In adds one a guildmate copied out.")
		return
	end
	if not picked then
		local rows, totals = Overview(items, picks, worn, loadout)
		if view == "loadouts" then
			title:SetText(loadout.name)
			sub:SetText(SpecWords(loadout.spec) .. ". " .. totals.filled .. " of " .. totals.of .. " slots, you have " .. totals.held
				.. (totals.level and (", average item level " .. totals.level) or "") .. ". Click a line or a slot to choose its item.")
		else
			title:SetText(PicksTitle(guideKey, guide) .. ": " .. SpecWords(key))
			local race = guideKey == "score" and Guide.Race(key)
			sub:SetText(Guide.PhaseName() .. (race and Guide.ARaceName(race) and (", for " .. Guide.ARaceName(race)) or "") .. ". You have " .. totals.held
				.. " of " .. totals.filled .. (totals.level and (", average item level " .. totals.level) or "") .. ". Click a line or a slot for the slot's list.")
		end
		list:SetItems(rows, "")
		list:Select(nil)
		return
	end
	local searched = finding and #U.Trim(finding) >= 2
	local rows = searched and FoundRows(items, worn) or SlotRows(items, picks, worn, loadout)
	title:SetText(SlotWord(picked) .. (view == "loadouts" and (": " .. loadout.name) or (": " .. SpecWords(key))))
	if searched then
		sub:SetText("Any item " .. SpecWords(key) .. " can wear here, best first.")
	else
		local raid = Guide.Phase() == "raid"
		sub:SetText((guideKey == "score" and (raid and "Raid BiS" or "The best") or (guide and guide.set and ("Wowhead's " .. guide.set))
			or ((guide and guide.name or "") .. "'s list")) .. ", the next "
			.. Guide.NextCount() .. " by score" .. (raid and "" or ", PvP rewards") .. (view == "loadouts" and ". Click to put in." or ". Click to try on."))
	end
	list:SetItems(rows, "")
end

------------------------------------------------------------------------------------------------------------
-- Sets

local function SetRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
	row.name:SetPoint("RIGHT", row, "RIGHT", -44, 0)
	row.info = Kit.Text(row, 11, "dim")
	row.info:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 3)
	row.info:SetPoint("RIGHT", row, "RIGHT", -44, 0)
	row.have = Kit.Text(row, 11, "text", "RIGHT")
	row.have:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.have:SetWidth(40)
end

local function SetFill(row, item)
	local set = item.set
	local classes = Guide.SetClasses(set)
	local single
	for _, class in ipairs(Guide.CLASSES) do
		if U.ClassName(class) == classes then single = class end
	end
	row.name:SetText(single and U.ClassText(single, set.name) or set.name)
	local slots = #Guide.Pieces(set)
	local versions = #set.items > slots
	local words = versions and "a version per role"
		or (set.kind == "dungeon2" and item.twin and "Classic's numbers" or (#set.items .. " pieces"))
	row.info:SetText(words .. "  -  " .. classes)
	row.have:SetText(item.held > 0 and ((item.held >= slots and GREEN or GOLD) .. item.held .. "/" .. slots .. "|r") or (DIM .. "0/" .. slots .. "|r"))
end

local function DrawSets(worn)
	local key, guideKey = Guide.Chosen()
	local class = not everyClass:Get() and Guide.ClassOf(key) or nil
	local sets = Guide.Sets(kindChoice:Get(), class)
	local rows = {}
	for _, set in ipairs(sets) do
		local _, held = Guide.SetHeld(set, worn)
		local levels, count = 0, 0
		for _, id in ipairs(set.items) do
			local item = Guide.Item(id)
			if item and item.level then levels, count = levels + item.level, count + 1 end
		end
		rows[#rows + 1] = { key = set.id, set = set, held = held, level = count > 0 and levels / count or 0, versions = #set.items > #Guide.Pieces(set) }
	end
	-- two sets of one name (tier 0.5 : WoW Forever's, and the pieces Classic numbered) are told apart
	local names = {}
	for _, row in ipairs(rows) do names[row.set.name] = (names[row.set.name] or 0) + 1 end
	for _, row in ipairs(rows) do row.twin = names[row.set.name] > 1 end
	table.sort(rows, function(a, b)
		if a.versions ~= b.versions then return a.versions end
		if math.floor(a.level) ~= math.floor(b.level) then return a.level > b.level end
		if a.set.name ~= b.set.name then return a.set.name < b.set.name end
		return a.set.id > b.set.id
	end)
	setList:SetItems(rows, "No sets of this kind for " .. (class and (U.ClassName(class) .. "s") or "anyone") .. ".")
	local set = pickedSet and Guide.SetById(pickedSet)
	if set and not (Guide.ForClass(set, class) and set.kind == kindChoice:Get()) then set = nil end
	if not set and rows[1] then set = rows[1].set end
	pickedSet = set and set.id or nil
	setList:Select(pickedSet)
	if not set then
		setTitle:SetText("")
		setSub:SetText("")
		pieces:SetItems({}, "")
		setModel:Clear()
		makeFromSet:Disable()
		return
	end
	makeFromSet:Enable()
	setTitle:SetText(set.name)
	local slots = Guide.Pieces(set)
	local versions = #set.items > #slots
	local twin = false
	for _, row in ipairs(rows) do if row.set == set then twin = row.twin end end
	setSub:SetText(Guide.SetClasses(set) .. ". " .. (versions and "A version for each role in a slot, all counting towards the one set."
		or (twin and "The pieces Classic numbered; WoW Forever's own versions are the other set of this name." or (#set.items .. " pieces."))))
	local rows_, dress = {}, {}
	local wearing = Guide.SetHeld(set, worn)
	setSub:SetText(setSub:GetText() .. " You wear " .. wearing .. " of " .. #slots .. "; the bonuses are below the pieces.")
	rows_[#rows_ + 1] = { heading = "Pieces", sub = #slots .. " slots", still = true }
	for _, piece in ipairs(slots) do
		local chosen = Guide.Version(key, piece.items)
		if piece.slot > 0 then dress[piece.slot] = chosen end
		for index, id in ipairs(piece.items) do
			local item = Guide.Item(id)
			local data = item and (item.slot == "ONEHAND" and "MAINHAND" or item.slot)
			rows_[#rows_ + 1] = { key = "p" .. id, id = id, label = index == 1 and (piece.slot > 0 and SlotWord(piece.slot) or "") or "", spec = key, worn = worn,
				score = data and Guide.Score(key, data, id) or nil, noScore = true,
				version = versions and #piece.items > 1 and id == chosen and ("best for " .. SpecWords(key)) or nil,
				why = set.name, click = "Shift-click: link it in chat. Right-click: more." }
		end
	end
	rows_[#rows_ + 1] = { heading = "Set bonuses", sub = "you wear " .. wearing, still = true }
	for _, bonus in ipairs(set.bonuses or {}) do
		rows_[#rows_ + 1] = { words = (wearing >= bonus[1] and GREEN or "") .. "(" .. bonus[1] .. ") " .. bonus[2] .. (wearing >= bonus[1] and "|r" or ""), still = true }
	end
	if set.kind == "dungeon2" then
		rows_[#rows_ + 1] = { words = DIM .. "Where each piece comes from is under its name, as AtlasLoot and the guides give it." .. "|r", still = true }
	elseif set.kind == "tier1" then
		rows_[#rows_ + 1] = { words = DIM .. "Each piece is bought with a token that drops in the raids: the token, and the boss known to drop it, are under "
			.. "the piece's name." .. "|r", still = true }
	end
	pieces:SetItems(rows_, "")
	setModel:Wear("set" .. set.id .. key, dress, set.name .. ", on you")
end

------------------------------------------------------------------------------------------------------------
-- Loadouts

local function LoadoutOptions()
	local options = {}
	for _, loadout in ipairs(Guide.Loadouts()) do
		local spec = Guide.Spec(loadout.spec)
		local said = spec and U.Contains(loadout.name, spec.name)
		options[#options + 1] = { loadout.id, loadout.name .. (said and "" or ("  (" .. SpecWords(loadout.spec) .. ")")) }
	end
	if #options == 0 then options[1] = { 0, "No loadouts yet" } end
	return options
end

local function DrawBar()
	local loadouts = Guide.Loadouts()
	if current and not Guide.Loadout(current) then current = nil end
	if not current and loadouts[1] then current = loadouts[#loadouts].id end
	loadoutChoice:SetOptions(LoadoutOptions())
	loadoutChoice:Set(current or 0)
	local loadout = current and Guide.Loadout(current)
	if not nameBox:HasFocus() then nameBox:SetText(loadout and loadout.name or "") end
	nameBox:SetShown(loadout ~= nil)
	copyButton:SetOn(loadout ~= nil)
	deleteButton:SetOn(loadout ~= nil)
	if not (deleteAsked and ns.Uptime() - deleteAsked < 5) then
		deleteAsked = nil
		deleteButton:SetLabel("Delete")
	end
	paste:SetShown(pasting ~= nil)
	pasteAdd:SetShown(pasting == "in")
	pasteDone:SetShown(pasting ~= nil)
	pasteDone:SetLabel(pasting == "in" and "Cancel" or "Done")
end

local function NewLoadout(how, set)
	local key, guideKey = Guide.Chosen()
	local twoHand = Guide.Weapons(key, guideKey) == "2h"
	local guide = Guide.GuideOf(key, guideKey)
	local name = set and set.name or (how == "worn" and "What I wear" or SpecWords(key))
	local id, why = Guide.NewLoadout(name, key, Guide.StartWith(how, key, guideKey, twoHand, set))
	if not id then return ns.Print(why) end
	current, picked, pasting = id, nil, nil
	view = "loadouts"
	Guide.SetView(view)
	local loadout = Guide.Loadout(id)
	ns.Print("Loadout \"" .. loadout.name .. "\" made" .. (how == "picks" and (" from " .. (guide and guide.name or "the guide") .. "'s picks")
		or how == "worn" and " from what you wear" or how == "set" and (": the set's pieces, the other slots from " .. (guide and guide.name or "the guide") .. "'s picks") or ", empty")
		.. ". Click a slot to choose its item.")
	Draw()
end

local function NewMenu()
	local key, guideKey = Guide.Chosen()
	local guide = Guide.GuideOf(key, guideKey)
	Kit.Menu("New loadout", {
		{ text = "From " .. (guide and guide.name or "the guide") .. "'s picks", func = function() NewLoadout("picks") end },
		{ text = "From what you wear", func = function() NewLoadout("worn") end },
		{ text = "Empty", func = function() NewLoadout("empty") end },
		{ text = "From a set (Sets)", func = function()
			view = "sets"
			Guide.SetView(view)
			Draw()
		end },
	})
end

------------------------------------------------------------------------------------------------------------
-- What a click on an item does, and its menu

local function Put(slot, id)
	local loadout = current and Guide.Loadout(current)
	if not loadout then return ns.Print("Make a loadout first: My Loadouts, New.") end
	local ok, why = Guide.Put(current, slot, id)
	if not ok then return ns.Print(why) end
	ns.Print(SlotWord(slot) .. ": " .. Link(id) .. " is in \"" .. loadout.name .. "\".")
end

local function OnItem(item)
	if item.heading or item.words then return end
	if item.id and Kit.ChatLinkClick() then return Kit.ChatLink(Link(item.id)) end
	if not picked then
		if item.slot then
			picked = item.slot
			Draw()
		end
		return
	end
	if not item.id then return end
	if view == "loadouts" then
		Put(picked, item.id)
	else
		trying[picked] = trying[picked] ~= item.id and item.id or nil
		Draw()
	end
end

-- The entries every item offers : put it in a loadout, ask a crafter, its materials on the plan, who wears it.
local function ItemMenu(id, slot, entries)
	if not id then return end
	local loadouts = Guide.Loadouts()
	local into = slot or Guide.SLOT_TO_DOLL[(Guide.Item(id) or {}).slot or ""]
	if into then
		if view == "loadouts" and current then
			if view == "loadouts" and picked then
				-- the click's own line says it
			else
				entries[#entries + 1] = { text = "Put in \"" .. (Guide.Loadout(current) or {}).name .. "\"", func = function() Put(into, id) end }
			end
		else
			for index = 1, math.min(#loadouts, 6) do
				local loadout = loadouts[index]
				entries[#entries + 1] = { text = "Put in \"" .. loadout.name .. "\"", func = function()
					current = loadout.id
					Put(into, id)
				end }
			end
		end
	end
	local entry = Guide.Makers(id)
	if entry then
		entries[#entries + 1] = { text = "Ask a Crafter to Make It", func = function()
			ns.Fire("OPEN_REQUEST", { item = entry.name, recipe = (entry.custom or not entry.id) and 0 or entry.id, target = "" })
		end }
		if ns.Plan then
			entries[#entries + 1] = { text = "Put Its Materials on My Plan", func = function()
				local ok, count = ns.Plan.Add(entry, 1)
				ns.Print(ok and ("On your plan: " .. entry.name .. ".") or tostring(count or "It could not go on your plan."))
			end }
		end
	end
	local wearers = Guide.Wearers(id)
	if wearers and wearers[1] then
		entries[#entries + 1] = { text = "See " .. wearers[1] .. "'s Gear", func = function() ns.Fire("OPEN_GEAR", wearers[1]) end }
	end
	entries[#entries + 1] = { text = "Link It in Chat", func = function() Kit.ChatLink(Link(id)) end }
end

------------------------------------------------------------------------------------------------------------
-- Drawing

local function Choices()
	local key, guideKey = Guide.Chosen()
	local class = Guide.ClassOf(key)
	local classes = {}
	for _, token in ipairs(Guide.CLASSES) do
		if #Guide.SpecsOf(token) > 0 then classes[#classes + 1] = { token, U.ClassName(token) } end
	end
	classChoice:SetOptions(classes)
	classChoice:Set(class)
	local specs = {}
	for _, spec in ipairs(Guide.SpecsOf(class)) do specs[#specs + 1] = { spec.key, spec.name } end
	specChoice:SetOptions(specs)
	specChoice:Set(key)
	local guides = {}
	for _, guide in ipairs(Guide.GuidesOf(key)) do guides[#guides + 1] = { guide.key, guide.name } end
	guideChoice:SetOptions(guides)
	guideChoice:Set(guideKey)
	for name, button in pairs(views) do button:SetStyle(name == view and "crimson" or "plain") end
	local guide = Guide.GuideOf(key, guideKey)
	-- the phase (0.33.0) and what it stands on
	local phases = Guide.HasRaid()
	phaseChoice:SetShown(phases and view == "bis")
	phaseChoice:Set(Guide.Phase())
	info:ClearAllPoints()
	if phases then
		info:SetPoint("TOPLEFT", page, "TOPLEFT", 128, -28)
		info:SetWidth(ns.Hub.PAGE_WIDTH - 130)
	else
		info:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -31)
		info:SetWidth(ns.Hub.PAGE_WIDTH - 4)
	end
	local raids, unknown = Guide.Raids()
	if Guide.Phase() == "raid" then
		local spec, sets = Guide.Spec(key), 0
		for _, other in ipairs(Guide.GuidesOf(key)) do if other.set then sets = sets + 1 end end
		if guide and guide.set then
			info:SetText(DIM .. "Raid BiS: Wowhead's " .. guide.set .. " (" .. guide.credit .. ", read on 16 December 2026). The next by "
				.. "Dawnwatch's score, with the loot " .. raids .. " are known to drop.|r")
		else
			info:SetText(DIM .. "Raid BiS: loot " .. raids .. " are known to drop (AtlasLoot's lists and the loot tables) and tier 1, "
				.. "by Dawnwatch's score." .. (sets > 0 and (" Wowhead's raid " .. (sets > 1 and "sets are" or "set is") .. " under Guide.")
				or (spec and spec.wowhead and " Wowhead's guide had no raid set yet on 16 December." or "")) .. "|r")
		end
	else
		info:SetText(DIM .. (phases and "Pre-raid: gear from outside the raids, for gearing up.  " or "") .. (guide and (guide.credit .. ".") or "") .. "|r")
	end
	Kit.Tip(phaseChoice, "Phase", "Raid BiS: the best with the loot WoW Forever's raids (" .. raids .. ") are known to drop, as AtlasLoot "
		.. "and the loot tables of wowtbc.gg and Method.gg list it, and tier 1 from their tokens; by Dawnwatch's score, or the raid sets "
		.. "of Wowhead's guides (22 of its 28 had one on 16 December 2026). Item levels and stats after the raid rework of 14 December 2026.\n\nPre-raid: gear from outside "
		.. "the raids, by Method.gg's or Wowhead's guide or Dawnwatch's score, with PvP rewards."
		.. (#unknown > 0 and ("\n\nNo loot known yet from " .. table.concat(unknown, ", ") .. ": theirs comes in when it is.") or ""))
end

Draw = function()
	if not page then return end
	if not Guide.Loaded() then
		info:SetText("The Gear Guide's data is missing: the Dawnwatch Data addon is not installed or is turned off in the AddOns list.")
		return
	end
	view = Guide.View()
	if ns.Artisans and page:IsVisible() and ns.Uptime() - (fetched or -999) > 30 then
		fetched = ns.Uptime()
		ns.Artisans.RequestStale() -- who makes an item : out-of-date lists are asked for when someone looks
	end
	Choices()
	local worn = Guide.Worn()
	local sets = view == "sets"
	setsFrame:SetShown(sets)
	doll:SetShown(not sets)
	right:SetShown(not sets)
	info:SetShown(view == "bis")
	kindChoice:SetShown(sets)
	everyClass:SetShown(sets)
	bar:SetShown(view == "loadouts")
	if sets then
		paste:Hide()
		return DrawSets(worn)
	end
	if view == "loadouts" then DrawBar() else paste:Hide() end
	local items, picks, loadout = Shown()
	if view == "loadouts" and loadout and loadout.spec ~= (Guide.Chosen()) then
		Guide.Choose(loadout.spec)
		return Draw()
	end
	DrawDoll(items, picks, worn, loadout)
	DrawRight(items, picks, worn, loadout)
end

------------------------------------------------------------------------------------------------------------
-- Building

local function SlotButton(parent, slot)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(SLOT_SIZE, SLOT_SIZE)
	button.glow = button:CreateTexture(nil, "BACKGROUND")
	button.glow:SetPoint("TOPLEFT", button, "TOPLEFT", -3, 3)
	button.glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 3, -3)
	Kit.Paint(button.glow, C.goldHi)
	button.glow:Hide()
	button.ground = Kit.Fill(button, { 0.06, 0.03, 0.02, 0.55 }, "BORDER")
	-- the game's own empty-slot picture, where the client gives it
	local ok, id, file = pcall(GetInventorySlotInfo, SLOT_NAMES[slot])
	if ok and file then
		button.empty = button:CreateTexture(nil, "ARTWORK")
		button.empty:SetAllPoints(button)
		if not Kit.Image(button.empty, file) then button.empty:Hide() end
	end
	button.icon = Kit.Icon(button, SLOT_SIZE)
	button.icon:SetAllPoints(button)
	button.word = Kit.Text(button, 10, "dim", "CENTER")
	button.word:SetPoint("CENTER", button, "CENTER", 0, 0)
	button.slot = slot
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", function(self, mouse)
		local items = Shown()
		local id = (view == "bis" and trying[slot]) or items[slot]
		if mouse == "LeftButton" and id and Kit.ChatLinkClick() then return Kit.ChatLink(Link(id)) end
		if mouse == "RightButton" then
			local entries = {}
			entries[#entries + 1] = { text = "Show the Slot's List", func = function()
				picked = slot
				Draw()
			end }
			if view == "bis" and trying[slot] then
				entries[#entries + 1] = { text = "Take It off the Model", func = function()
					trying[slot] = nil
					Draw()
				end }
			end
			if view == "loadouts" and current and items[slot] then
				entries[#entries + 1] = { text = "Empty the Slot", func = function() Guide.Put(current, slot, nil) end }
			end
			ItemMenu(id, slot, entries)
			return Kit.Menu(SlotWord(slot), entries)
		end
		picked = picked ~= slot and slot or nil
		Draw()
	end)
	slotButtons[slot] = button
	return button
end

-- the heading, the choices of class, spec and guide, the three views
local function BuildTop(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Gear Guide")
	classChoice = Kit.Choice(frame, 100, { { "WARRIOR", "Warrior" } }, function(class)
		local specs = Guide.SpecsOf(class)
		if specs[1] then
			picked, trying = nil, {}
			Guide.Choose(specs[1].key)
		end
	end)
	classChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 126, 0)
	Kit.Tip(classChoice, "Class", "Whose guide to show: yours to start.")
	specChoice = Kit.Choice(frame, 126, { { "", "" } }, function(key)
		picked, trying = nil, {}
		Guide.Choose(key)
	end)
	specChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 230, 0)
	Kit.Tip(specChoice, "Spec", "The spec the lists are for. Yours to start, from your talents; your choice is kept.")
	guideChoice = Kit.Choice(frame, 172, { { "", "" } }, function(key)
		trying = {}
		Guide.Choose(nil, key)
	end)
	guideChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 360, 0)
	Kit.Tip(guideChoice, "Guide", "Whose picks: Method.gg's or Wowhead's WoW Forever guides, read on 3 December 2026, or Dawnwatch's own order by score. "
		.. "With the raids: Dawnwatch's score, or Wowhead's raid sets, read on 16 December 2026 (Method.gg had not written most of its raid lists yet).")
	phaseChoice = Kit.Choice(frame, 120, Guide.PHASES, function(phase)
		picked, trying = nil, {}
		Guide.SetPhase(phase)
	end)
	phaseChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -26)
	local labels = { { "bis", "Best in Slot", 92 }, { "sets", "Sets", 52 }, { "loadouts", "My Loadouts", 102 } }
	local x = width
	for index = #labels, 1, -1 do
		local spec = labels[index]
		local button = Kit.Button(frame, spec[2], spec[3], 22, "plain")
		x = x - spec[3]
		ns.Hub.Right(button, frame, x, 0, spec[3])
		x = x - 4
		button:SetScript("OnClick", function()
			view = spec[1]
			Guide.SetView(view)
			picked, pasting = nil, nil
			Draw()
		end)
		views[spec[1]] = button
	end
	Kit.Tip(views.bis, "Best in Slot", "The guide's picks on a paper doll, with each slot's list: the picks, the next best, PvP rewards.")
	Kit.Tip(views.sets, "Sets", "Tier 1 from the raids' tokens, tier 0.5 and tier 0 dungeon sets, PvP, crafted and other sets: pieces, where from, bonuses.")
	Kit.Tip(views.loadouts, "My Loadouts", "Gear of your own choosing, slot by slot, kept for this character; copy one out for a guildmate.")
	info = Kit.Text(frame, 11, "dim")
	info:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -31)
	info:SetWidth(width - 4)
	info:SetWordWrap(true) -- (0.33.0 : two lines beside the phase)
end

-- the paper doll, its model between its slots
local function BuildDoll(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	doll = Kit.Panel(frame, C.panel)
	doll:SetSize(DOLL_WIDTH, height - BODY)
	doll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -BODY)
	for index, slot in ipairs(LEFT_COLUMN) do SlotButton(doll, slot):SetPoint("TOPLEFT", doll, "TOPLEFT", 8, -8 - (index - 1) * SLOT_GAP) end
	for index, slot in ipairs(RIGHT_COLUMN) do SlotButton(doll, slot):SetPoint("TOPLEFT", doll, "TOPLEFT", DOLL_WIDTH - 8 - SLOT_SIZE, -8 - (index - 1) * SLOT_GAP) end
	for index, slot in ipairs(WEAPONS) do SlotButton(doll, slot):SetPoint("TOPLEFT", doll, "TOPLEFT", 76 + (index - 1) * 42, -8 - 7 * SLOT_GAP - 4) end
	model = ns.GearModel.Make(doll, DOLL_WIDTH - 2 * (8 + SLOT_SIZE + 6), 7 * SLOT_GAP - 4)
	model.frame:SetPoint("TOPLEFT", doll, "TOPLEFT", 8 + SLOT_SIZE + 6, -6)
	weapons = Kit.Button(doll, "", 126, 22, "plain")
	weapons:SetPoint("TOP", doll, "TOP", 0, -8 - 8 * SLOT_GAP - 4)
	weapons:SetScript("OnClick", function()
		local key, guideKey = Guide.Chosen()
		trying[16], trying[17] = nil, nil
		Guide.SetWeapons(key, Guide.Weapons(key, guideKey) == "2h" and "1h" or "2h")
	end)
	Kit.Tip(weapons, "Weapons", "This spec's lists have a two-hander, and a main hand and off hand: click to show the other.")
	raceChoice = Kit.Choice(doll, 132, { { 0, "Race" } }, function(race)
		trying = {}
		Guide.SetRace(race)
	end)
	raceChoice:SetPoint("TOP", doll, "TOP", 0, -8 - 8 * SLOT_GAP - 4)
	raceChoice:Hide()
	ns.Hub.Grow(doll, frame, 0, BODY, DOLL_WIDTH, height - BODY, false, true)
end

-- beside the doll : every slot, or one slot's list ; the box for copying out and pasting in
local function BuildRight(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local left = DOLL_WIDTH + 8
	right = Kit.Panel(frame, C.panel)
	right:SetSize(width - left, height - BODY)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -BODY)
	title = Kit.Title(Kit.Text(right, 16, "goldHi"), 16)
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -8)
	title:SetPoint("RIGHT", right, "RIGHT", -200, 0)
	sub = Kit.Text(right, 11, "dim")
	sub:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	sub:SetPoint("RIGHT", right, "RIGHT", -10, 0)
	back = Kit.Button(right, "All Slots", 86, 22, "plain")
	back:SetPoint("TOPRIGHT", right, "TOPRIGHT", -8, -6)
	back:SetScript("OnClick", function()
		picked = nil
		Draw()
	end)
	Kit.Tip(back, "All Slots", "Back to every slot's item.")
	emptySlot = Kit.Button(right, "Empty Slot", 92, 22, "plain")
	emptySlot:SetPoint("RIGHT", back, "LEFT", -4, 0)
	emptySlot:SetScript("OnClick", function() if current and picked then Guide.Put(current, picked, nil) end end)
	Kit.Tip(emptySlot, "Empty Slot", "Take the item out of this slot of the loadout.")
	find = Kit.Edit(right, 160, 20, "guide-find", "Find by name", 40)
	find:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -26)
	find.dwOnChange = function(text)
		if (text or "") == (finding or "") then return end
		finding = text
		Draw()
	end
	Kit.Tip(find, "Find by name", "Any item this spec's class can wear in the slot, listed or not: type two letters or more. Empty it for the slot's lists.")
	find:Hide()
	list = Kit.List(right, width - left - 16, height - BODY - 52, 34, Row, Fill)
	list:SetPoint("TOPLEFT", right, "TOPLEFT", 8, -46)
	list.onSelect = OnItem
	list.selectWord = function(item)
		if not picked then return "Show the Slot's List" end
		return view == "loadouts" and "Put in This Loadout" or "Try It On"
	end
	list.onMenu = function(item, entries) ItemMenu(item.id, picked or item.slot, entries) end
	paste = Kit.Paste(right, width - left - 16, height - BODY - 84, "loadout-paste", "Paste a loadout's line here (Ctrl+V), then click Add.")
	paste:SetPoint("TOPLEFT", right, "TOPLEFT", 8, -46)
	paste:Hide()
	pasteAdd = Kit.Button(right, "Add", 80, 22, "gold")
	pasteAdd:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 8, 6)
	pasteAdd:SetScript("OnClick", function()
		local id, why = Guide.Import(paste:GetText())
		if not id then return ns.Print(why) end
		current, pasting, picked = id, nil, nil
		ns.Print("Loadout \"" .. Guide.Loadout(id).name .. "\" added.")
		Draw()
	end)
	pasteDone = Kit.Button(right, "Done", 80, 22, "plain")
	pasteDone:SetPoint("LEFT", pasteAdd, "RIGHT", 6, 0)
	pasteDone:SetScript("OnClick", function()
		pasting = nil
		Draw()
	end)
	pasteAdd:Hide()
	pasteDone:Hide()
	ns.Hub.Grow(right, frame, left, BODY, width - left, height - BODY, true, true)
	Kit.Stretch(list, right, 8, 46, 8, 6)
	Kit.Stretch(paste, right, 8, 46, 8, 34)
end

-- the loadouts' bar
local function BuildBar(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	bar = CreateFrame("Frame", nil, frame)
	bar:SetSize(width, 24)
	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -26)
	loadoutChoice = Kit.Choice(bar, 230, { { 0, "No loadouts yet" } }, function(id)
		if id == 0 then return end
		current, picked, pasting = id, nil, nil
		Draw()
	end)
	loadoutChoice:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	Kit.Tip(loadoutChoice, "Loadout", "Which of your loadouts to show.")
	nameBox = Kit.Edit(bar, 150, 22, "loadout-name", "its name", Guide.NAME_LETTERS)
	nameBox:SetPoint("TOPLEFT", bar, "TOPLEFT", 236, 0)
	nameBox.dwOnEnter = function(text)
		if current and Guide.Rename(current, text) then ns.Print("Renamed: " .. Guide.Loadout(current).name .. ".") end
		nameBox:ClearFocus()
	end
	Kit.Tip(nameBox, "Name", "Type a new name and press Enter.")
	newButton = Kit.Button(bar, "New", 62, 22, "gold")
	newButton:SetPoint("TOPLEFT", bar, "TOPLEFT", 392, 0)
	newButton:SetScript("OnClick", NewMenu)
	Kit.Tip(newButton, "New Loadout", "From the guide's picks, from what you wear, empty, or from a set.")
	copyButton = Kit.Button(bar, "Copy Out", 84, 22, "plain")
	copyButton:SetPoint("LEFT", newButton, "RIGHT", 4, 0)
	copyButton:SetScript("OnClick", function()
		local text = current and Guide.Export(current)
		if not text then return end
		pasting = "out"
		Draw()
		paste:SetText(text)
		paste:Select()
		ns.Print("The loadout's line is selected: press Ctrl+C, then paste it where you like. A guildmate adds it with Paste In.")
	end)
	Kit.Tip(copyButton, "Copy Out", "The loadout as one line of text, to keep or to give a guildmate.")
	pasteButton = Kit.Button(bar, "Paste In", 78, 22, "plain")
	pasteButton:SetPoint("LEFT", copyButton, "RIGHT", 4, 0)
	pasteButton:SetScript("OnClick", function()
		pasting = "in"
		Draw()
		paste:SetText("")
		paste:Select()
	end)
	Kit.Tip(pasteButton, "Paste In", "Add a loadout from a line copied out of Dawnwatch.")
	deleteButton = Kit.Button(bar, "Delete", 74, 22, "danger")
	deleteButton:SetPoint("LEFT", pasteButton, "RIGHT", 4, 0)
	deleteButton:SetScript("OnClick", function()
		if not current then return end
		if deleteAsked and ns.Uptime() - deleteAsked < 5 then
			local name = (Guide.Loadout(current) or {}).name
			deleteAsked = nil
			Guide.Delete(current)
			current, picked = nil, nil
			ns.Print("Loadout \"" .. tostring(name) .. "\" deleted.")
			return
		end
		deleteAsked = ns.Uptime()
		deleteButton:SetLabel("Sure?")
		ns.After(5, function() if page and page:IsVisible() then Draw() end end)
	end)
	Kit.Tip(deleteButton, "Delete", "Click twice to delete this loadout. It cannot be undone (unless you copied it out).")
end

-- the sets : their kind, every class or the chosen one, the list, a set's pieces and bonuses, its model
local function BuildSets(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	kindChoice = Kit.Choice(frame, 210, (function()
		local options = {}
		for _, kind in ipairs(Guide.SET_KINDS) do options[#options + 1] = { kind[1], kind[2] } end
		return options
	end)(), function()
		pickedSet = nil
		Draw()
	end)
	kindChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -26)
	Kit.Tip(kindChoice, "Kind of set", "Tier 1 is bought with tokens that drop in the raids. Dungeon set 2 is tier 0.5, dungeon set 1 is tier 0.")
	everyClass = Kit.Check(frame, "Every class", function() Draw() end)
	everyClass:SetPoint("TOPLEFT", frame, "TOPLEFT", 218, -27)
	Kit.Tip(everyClass, "Every class", "Show every class's sets, not only the chosen class's.")
	setsFrame = CreateFrame("Frame", nil, frame)
	setsFrame:SetSize(width, height - BODY)
	setsFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -BODY)
	setList = Kit.List(setsFrame, 250, height - BODY, 34, SetRow, SetFill)
	setList:SetPoint("TOPLEFT", setsFrame, "TOPLEFT", 0, 0)
	setList.onSelect = function(item)
		pickedSet = item.key
		Draw()
	end
	setList.selectWord = function() return "Show the Set" end
	local detail = Kit.Panel(setsFrame, C.panel)
	detail:SetSize(width - 258, height - BODY)
	detail:SetPoint("TOPLEFT", setsFrame, "TOPLEFT", 258, 0)
	setTitle = Kit.Title(Kit.Text(detail, 16, "goldHi"), 16)
	setTitle:SetPoint("TOPLEFT", detail, "TOPLEFT", 10, -8)
	setTitle:SetWidth(PIECES_WIDTH - 6)
	setSub = Kit.Text(detail, 11, "dim")
	setSub:SetPoint("TOPLEFT", detail, "TOPLEFT", 10, -28)
	setSub:SetWidth(PIECES_WIDTH - 6)
	setSub:SetWordWrap(true)
	pieces = Kit.List(detail, PIECES_WIDTH, height - BODY - 60 - 36, 34, Row, Fill)
	pieces:SetPoint("TOPLEFT", detail, "TOPLEFT", 8, -60)
	pieces.onSelect = function(item) if item.id and Kit.ChatLinkClick() then Kit.ChatLink(Link(item.id)) end end
	pieces.selectWord = function() return "Pick" end
	pieces.onMenu = function(item, entries) ItemMenu(item.id, nil, entries) end
	makeFromSet = Kit.Button(detail, "Make a Loadout", 130, 24, "gold")
	makeFromSet:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 8, 6)
	makeFromSet:SetScript("OnClick", function()
		local set = pickedSet and Guide.SetById(pickedSet)
		if set then NewLoadout("set", set) end
	end)
	Kit.Tip(makeFromSet, "Make a Loadout", "A loadout of your own with this set's pieces (the version for your spec), the other slots from the guide's picks.")
	setModel = ns.GearModel.Make(detail, width - 258 - PIECES_WIDTH - 24, height - BODY - 16)
	setModel.frame:SetPoint("TOPRIGHT", detail, "TOPRIGHT", -8, -8)
	setModel.frame:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -8, 8)

	-- a bigger window : the lists grow
	ns.Hub.Grow(setsFrame, frame, 0, BODY, width, height - BODY, true, true)
	Kit.Stretch(setList, setsFrame, 0, 0, nil, 0)
	Kit.Stretch(detail, setsFrame, 258, 0, 0, 0)
	Kit.Stretch(pieces, detail, 8, 60, width - 258 - PIECES_WIDTH - 8, 36)
end

local function Build(frame)
	page = frame
	BuildTop(frame)
	BuildDoll(frame)
	BuildRight(frame)
	BuildBar(frame)
	BuildSets(frame)
end

ns.Hub.AddTab({ key = "guide", title = "Gear Guide", section = "character", order = 1, build = Build, refresh = function() if page then Draw() end end,
	about = "Raid best in slot from WoW Forever's raids and pre-raid from Method.gg's and Wowhead's guides, for your race and side; the next "
		.. "best by score, tier 1, tier 0.5 and PvP sets, and loadouts of your own." })

local function Again() ns.Hub.Refresh("guide") end
ns.Listen("GUIDE_CHANGED", Again)
ns.Listen("LOADOUTS_CHANGED", Again)
ns.Listen("GEAR_CHANGED", Again)
ns.Listen("ARTISANS_CHANGED", Again)
-- open the guide on a loadout, a set or a slot (/dw guide, the Gear page)
ns.Listen("OPEN_GUIDE", function(where)
	if type(where) == "string" and (where == "bis" or where == "sets" or where == "loadouts") then
		Guide.SetView(where)
		picked, pasting = nil, nil
	end
	ns.Hub.Open("guide")
end)
