-- Dawnwatch: the Wishlist and Loot History pages (0.18.0 ; History from Gargul's awards since 0.31.0). Wishlist : the
-- items this character wants most, in order, told to the guild. Loot History : what each raid gave to whom
-- (Features\LootLog.lua), by raid or by raider and item.
local ADDON, ns = ...

local U, Kit, Compat, Store, RaidUI = ns.Util, ns.Kit, ns.Compat, ns.Store, ns.RaidUI
local C = Kit.C

------------------------------------------------------------------------------------------------------------
-- Wishlist

local wishPage, wishList, wishBox, wishStatus, seenList

local function ItemRow(row)
	row.icon = Kit.Icon(row, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 28, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -90, 0)
	row.extra = Kit.Text(row, 10, "dim", "RIGHT")
	row.extra:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.extra:SetWidth(84)
end

local function ItemFill(row, item)
	row.icon:SetItem(item.id)
	local name = Compat.ItemName(item.id) or ("item " .. item.id)
	row.name:SetText((item.place and (item.place .. ". ") or "") .. name)
	row.extra:SetText(item.extra or "")
	row.icon:SetLink(Kit.ItemLink(item.id, name))
end

local function DrawWish()
	if not wishPage then return end
	local items = {}
	for index, id in ipairs(ns.Wishlist.Mine()) do
		local others = 0
		for _, want in ipairs(ns.Wishlist.Wanting(id)) do
			if want.name ~= ns.Me() then others = others + 1 end
		end
		items[#items + 1] = { key = id, id = id, place = index, extra = others > 0 and ("also wanted by " .. others) or "" }
	end
	wishList:SetItems(items, "Nothing on your list yet. Shift-click an item into the box above, or type its whole name, or pick one from the right.")
	-- items the guild's raids gave out lately
	local seen, have = {}, {}
	for _, award in ipairs(ns.LootLog.List(ns.Now() - ns.LootLog.DAYS * 86400)) do
		local id = award.item
		if id > 0 and not have[id] then
			have[id] = true
			seen[#seen + 1] = { key = id, id = id, extra = ns.Wishlist.Has(id) and "on your list" or "" }
		end
	end
	seenList:SetItems(seen, "Items Gargul hands out in the guild's raids show up here.")
end

local function Add(text)
	local ok, why = ns.Wishlist.Add(text)
	wishStatus:SetText(ok and "Added. Guildmates with Dawnwatch see it." or why)
	Kit.Colour(wishStatus, ok and "good" or "bad")
	if ok then wishBox:SetText("") end
end

local function BuildWish(frame)
	wishPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local head = Kit.Heading(frame, "My wishlist: this character")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -4)
	wishBox = Kit.Edit(frame, 300, 22, "wish-item", "shift-click an item here, or type its name", 120)
	wishBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -22)
	wishBox.dwOnEnter = Add
	local add = Kit.Button(frame, "Add", 70, 22, "plain")
	add:SetPoint("LEFT", wishBox, "RIGHT", 6, 0)
	add:SetScript("OnClick", function() Add(wishBox:GetText()) end)
	wishList = Kit.List(frame, 430, height - 52 - 24, 26, ItemRow, ItemFill)
	ns.Hub.Grow(wishList, frame, 0, 52, 430, height - 52 - 24, false, true)
	wishList.menuTitle = function(item) return Compat.ItemName(item.id) or "item" end
	wishList.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Up", disabled = item.place == 1, func = function() ns.Wishlist.Move(item.id, -1) end }
		entries[#entries + 1] = { text = "Down", disabled = item.place == #ns.Wishlist.Mine(), func = function() ns.Wishlist.Move(item.id, 1) end }
		entries[#entries + 1] = { text = "Take Off the List", func = function() ns.Wishlist.Remove(item.id) end }
	end
	local seenHead = Kit.Heading(frame, "Given out in our raids lately")
	seenHead:SetPoint("TOPLEFT", frame, "TOPLEFT", 442, -4)
	seenList = Kit.List(frame, width - 440, height - 52 - 24, 26, ItemRow, ItemFill)
	ns.Hub.Grow(seenList, frame, 440, 22, width - 440, height - 22 - 24, true, true)
	seenList.onSelect = function(item)
		seenList.selected = nil
		Add(item.id)
	end
	seenList.selectWord = function() return "Add to My Wishlist" end
	wishStatus = Kit.Text(frame, 11, "dim")
	wishStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 4)
	wishStatus:SetWidth(width - 4)
	wishStatus:SetText("Up to " .. ns.Wishlist.MAX .. " items, most wanted first (right-click to move one). Guildmates with Dawnwatch see it, and who else wants the same item; nothing goes to chat.")
	-- an item shift-clicked while the box has the keyboard lands in it (the game's own link insert)
	if type(hooksecurefunc) == "function" then
		local function Linked(link)
			if wishBox and wishBox:HasFocus() and type(link) == "string" then wishBox:SetText(link) end
		end
		if ChatFrameUtil and ChatFrameUtil.InsertLink then
			pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", Linked)
		elseif type(ChatEdit_InsertLink) == "function" then
			pcall(hooksecurefunc, "ChatEdit_InsertLink", Linked)
		end
	end
end

ns.Hub.AddTab({ key = "wishlist", title = "Wishlist", section = "character", order = 4, build = BuildWish, refresh = DrawWish })
ns.Listen("WISHLIST_CHANGED", function() ns.Hub.Refresh("wishlist") end)
ns.Listen("LOOT_LOG_CHANGED", function() ns.Hub.Refresh("wishlist") end)

------------------------------------------------------------------------------------------------------------
-- Loot History

local historyPage, view, search, raids, awards, historyStatus

local function RaidRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -20)
	row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -20)
end

local function RaidFill(row, item)
	row.name:SetText(item.title)
	row.sub:SetText(item.sub)
end

local function AwardRow(row)
	row.icon = Kit.Icon(row, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.thing = Kit.Text(row, 12, "text") -- (never row.item : the list keeps the row's own item there)
	row.thing:SetPoint("LEFT", row, "LEFT", 28, 0)
	row.thing:SetWidth(210)
	row.who = Kit.Text(row, 12, "text")
	row.who:SetPoint("LEFT", row, "LEFT", 242, 0)
	row.who:SetWidth(140)
	row.how = Kit.Text(row, 10, "dim")
	row.how:SetPoint("LEFT", row, "LEFT", 386, 0)
	row.how:SetPoint("RIGHT", row, "RIGHT", -6, 0)
end

local function AwardFill(row, item)
	local award = item.award
	row.icon:SetItem(award.item)
	local name = Compat.ItemName(award.item) or ("item " .. award.item)
	row.thing:SetText(name)
	row.who:SetText(award.de and "|cffa89c8c(disenchanted)|r" or RaidUI.Name(award.to))
	local how = ns.LootLog.How(award)
	if award.de then how = "" end
	local when = item.when or (Compat.DateText("%H:%M", award.at) or "")
	row.how:SetText(how .. ((how ~= "" and when ~= "") and ",   " or "") .. when)
	row.icon:SetLink(Kit.ItemLink(award.item, name))
end

local function Note()
	if not Store.Setting("useGargul") then return "Recording Gargul's awards is switched off on this computer (Settings, General). You still see what guildmates recorded." end
	if not ns.LootLog.HasGargul() then return "Gargul is not installed here: you see what guildmates' Gargul recorded. The loot master needs Gargul (and Dawnwatch, or a raider with both)." end
	return "The last ninety days of Gargul's awards in raids led by a guildmate, recorded by the loot master's Dawnwatch (or a raider's)."
end

local function DrawHistory()
	if not historyPage then return end
	local byPlayer = view:Get() == "player"
	local since = ns.Now() - ns.LootLog.DAYS * 86400
	if byPlayer then
		raids:Hide()
		local text = U.Trim(search:GetText())
		local items = {}
		for _, award in ipairs(ns.LootLog.List(since)) do
			if text == "" or U.Contains(award.to, text) or U.Contains(Compat.ItemName(award.item) or "", text) or U.Contains(award.raid or "", text) then
				items[#items + 1] = { key = award.key, award = award, when = Compat.DateText("%d %b", award.at) }
			end
		end
		awards:SetItems(items, text == "" and "Nothing recorded in the last ninety days." or "Nothing given to or of that name.")
		search:Show()
		awards:ClearAllPoints()
		ns.Hub.Grow(awards, historyPage, 0, 30, ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT - 30 - 24, true, true)
	else
		raids:Show()
		search:Hide()
		local all = ns.LootLog.Raids(since)
		local byKey, items = {}, {}
		for _, raid in ipairs(all) do
			byKey[raid.key] = raid
			local count = #raid.awards
			items[#items + 1] = { key = raid.key, title = raid.raid or "A raid",
				sub = (Compat.DateText("%a %d %b", raid.at) or "") .. "   " .. count .. " item" .. (count == 1 and "" or "s") .. "   " .. raid.raiders .. " raider" .. (raid.raiders == 1 and "" or "s") }
		end
		raids:SetItems(items, "No loot recorded yet. What Gargul hands out in the guild's raids shows up here.")
		if not raids:Selected() and items[1] then raids:Select(items[1].key) end
		local chosen = raids:Selected()
		local rows = {}
		for _, award in ipairs(chosen and byKey[chosen.key] and byKey[chosen.key].awards or {}) do rows[#rows + 1] = { key = award.key, award = award } end
		awards:SetItems(rows, "")
		awards:ClearAllPoints()
		ns.Hub.Grow(awards, historyPage, 268, 30, ns.Hub.PAGE_WIDTH - 268, ns.Hub.PAGE_HEIGHT - 30 - 24, true, true)
	end
	if not historyStatus.dwSaid then historyStatus:SetText(Note()) end
end

local function BuildHistory(frame)
	historyPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	view = Kit.Choice(frame, 160, { { "raid", "By raid" }, { "player", "By raider or item" } }, function() DrawHistory() end)
	view:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	search = Kit.Edit(frame, 240, 22, "history-search", "a raider, an item or a raid", 40)
	search:SetPoint("LEFT", view, "RIGHT", 10, 0)
	search.dwOnChange = function() DrawHistory() end
	raids = Kit.List(frame, 260, height - 30 - 24, 38, RaidRow, RaidFill)
	ns.Hub.Grow(raids, frame, 0, 30, 260, height - 30 - 24, false, true)
	raids.onSelect = DrawHistory
	awards = Kit.List(frame, width - 268, height - 30 - 24, 24, AwardRow, AwardFill)
	ns.Hub.Grow(awards, frame, 268, 30, width - 268, height - 30 - 24, true, true)
	awards.menuTitle = function(item) return item.award.de and "Disenchanted" or item.award.to end
	awards.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Add to My Wishlist", func = function() ns.Wishlist.Add(item.award.item) end }
		if ns.Officers.Am() then
			entries[#entries + 1] = { text = "Take Out of the Record", func = function()
				local ok, why = ns.LootLog.Remove(item.award.key)
				historyStatus:SetText(ok and "Taken out for everyone." or why)
				historyStatus.dwSaid = true
				ns.After(8, function() historyStatus.dwSaid = nil end)
			end }
		end
	end
	historyStatus = Kit.Text(frame, 11, "dim")
	historyStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 4)
	historyStatus:SetWidth(width - 4)
	historyStatus:SetText(Note())
end

ns.Hub.AddTab({ key = "loothistory", title = "Loot History", was = "History", section = "raids", order = 6, build = BuildHistory, refresh = DrawHistory })
ns.Listen("LOOT_LOG_CHANGED", function() ns.Hub.Refresh("loothistory") end)
