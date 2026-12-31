-- Dawnwatch: the Wishlist, My Loot and Guild Loot pages (0.18.0 ; Gargul's awards since 0.31.0 ; My Loot and the guild's
-- finds without Gargul since 0.37.0). Wishlist : the items this character wants most, in order, told to the guild. My
-- Loot : what this character got and rolled for in dungeons and raids (Features\Drops.lua). Guild Loot (Loot History
-- until 0.37.0) : what guildmates got there and what Gargul awarded (Features\LootLog.lua), by run or by member and item.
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
	local found = ns.Drops and ns.Drops.Guild(ns.Now() - ns.Drops.DAYS * 86400) or ns.LootLog.List(ns.Now() - ns.LootLog.DAYS * 86400)
	for _, entry in ipairs(found) do
		local id = entry.item
		if id > 0 and not have[id] then
			have[id] = true
			seen[#seen + 1] = { key = id, id = id, extra = ns.Wishlist.Has(id) and "on your list" or "" }
		end
	end
	seenList:SetItems(seen, "Rare and better items guildmates get in dungeons and raids show up here.")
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
	local seenHead = Kit.Heading(frame, "Found by the guild lately")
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
ns.Listen("FINDS_CHANGED", function() ns.Hub.Refresh("wishlist") end)

------------------------------------------------------------------------------------------------------------
-- A run's row (My Loot and Guild Loot)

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

------------------------------------------------------------------------------------------------------------
-- My Loot (0.37.0) : what this character got in dungeons and raids, and every roll it made (Features\Drops.lua)

local function Count(number, word)
	return number .. " " .. word .. (number == 1 and "" or "s")
end

-- An item's name in its quality's colour, from its link.
local function ItemTitle(id, link)
	local _, name = U.ItemLink(link or "")
	name = name or Compat.ItemName(id) or ("item " .. tostring(id))
	local colour = type(link) == "string" and link:match("^(|c%x%x%x%x%x%x%x%x)")
	return colour and (colour .. name .. "|r") or name
end

local minePage, mineView, mineQuality, mineSearch, mineRuns, mineList, mineStatus

local function MineRow(row)
	row.icon = Kit.Icon(row, 18)
	row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -4)
	row.thing = Kit.Text(row, 12, "text") -- (never row.item : the list keeps the row's own item there)
	row.thing:SetPoint("TOPLEFT", row, "TOPLEFT", 28, -4)
	row.thing:SetWidth(176)
	row.how = Kit.Text(row, 11, "text")
	row.how:SetPoint("TOPLEFT", row, "TOPLEFT", 208, -5)
	row.how:SetPoint("TOPRIGHT", row, "TOPRIGHT", -58, -5)
	row.when = Kit.Text(row, 10, "dim", "RIGHT")
	row.when:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.when:SetWidth(50)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 28, -20)
	row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -20)
end

local function MineFill(row, item)
	local entry = item.entry
	row.icon:SetItem(entry.i)
	row.icon:SetLink(entry.l)
	row.thing:SetText(ItemTitle(entry.i, entry.l) .. (entry.n and (" x" .. entry.n) or ""))
	row.how:SetText(ns.Drops.MineText(entry))
	Kit.Colour(row.how, entry.h and "good" or "dim")
	row.when:SetText(item.when or Compat.DateText("%H:%M", entry.a) or "")
	local sub = {}
	if item.where and entry.p then sub[#sub + 1] = entry.p end
	if entry.b then sub[#sub + 1] = entry.b end
	local rolls = ns.Drops.RollsText(entry)
	if rolls ~= "" then sub[#sub + 1] = "Rolls: " .. rolls end
	row.sub:SetText(table.concat(sub, ".   "))
end

local QUALITY_FLOOR = { all = 2, rare = 3, epic = 4 }

local function MineEntries()
	local floor = QUALITY_FLOOR[mineQuality:Get()] or 2
	local rolls = mineView:Get() == "rolls"
	local text = U.Trim(mineSearch:GetText())
	local out = {}
	for _, entry in ipairs(ns.Drops.Mine()) do
		local keep = (entry.q or 0) >= floor and (not rolls or ns.Drops.Rolled(entry))
		if keep and text ~= "" then
			local _, name = U.ItemLink(entry.l or "")
			keep = U.Contains(name or Compat.ItemName(entry.i) or "", text) or U.Contains(entry.p or "", text) or U.Contains(entry.b or "", text)
				or U.Contains(entry.w or "", text) or U.Contains(entry.to or "", text) or U.Contains(entry.f or "", text)
		end
		if keep then out[#out + 1] = entry end
	end
	return out
end

local function MineNote()
	local counts = ns.Drops.MyCounts(30)
	local said = "From the game's loot lines in dungeons and raids, on this character only."
	if counts.items + counts.rolls == 0 then return said .. " What you loot, win or roll for shows up here." end
	return "Last 30 days: " .. Count(counts.items, "item") .. (counts.epics > 0 and (" (" .. counts.epics .. " epic)") or "") .. "; "
		.. Count(counts.rolls, "roll") .. ", " .. counts.won .. " won" .. (counts.best and (", best " .. counts.best) or "") .. ". " .. said
end

local function DrawMine()
	if not minePage then return end
	local entries = MineEntries()
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	if mineView:Get() == "run" then
		mineRuns:Show()
		local runs = ns.Drops.Runs(entries, function(entry) return entry.p end)
		local items, byKey = {}, {}
		for _, run in ipairs(runs) do
			byKey[run.key] = run
			local got, rolled = 0, 0
			for _, entry in ipairs(run.items) do
				if entry.h then got = got + 1 end
				if ns.Drops.Rolled(entry) then rolled = rolled + 1 end
			end
			items[#items + 1] = { key = run.key, title = run.place .. (run.raid and "  (raid)" or ""),
				sub = (Compat.DateText("%a %d %b", run.at) or "") .. "   " .. Count(got, "item") .. "   " .. Count(rolled, "roll") }
		end
		mineRuns:SetItems(items, "Nothing yet. What you loot and roll for in dungeons and raids shows up here.")
		if not mineRuns:Selected() and items[1] then mineRuns:Select(items[1].key) end
		local chosen = mineRuns:Selected()
		local rows = {}
		for _, entry in ipairs(chosen and byKey[chosen.key] and byKey[chosen.key].items or {}) do rows[#rows + 1] = { key = tostring(entry), entry = entry } end
		mineList:SetItems(rows, "")
		mineList:ClearAllPoints()
		ns.Hub.Grow(mineList, minePage, 218, 30, width - 218, height - 30 - 24, true, true)
	else
		mineRuns:Hide()
		local rows = {}
		for _, entry in ipairs(entries) do rows[#rows + 1] = { key = tostring(entry), entry = entry, when = Compat.DateText("%d %b", entry.a), where = true } end
		mineList:SetItems(rows, U.Trim(mineSearch:GetText()) ~= "" and "Nothing of that name." or "Nothing yet.")
		mineList:ClearAllPoints()
		ns.Hub.Grow(mineList, minePage, 0, 30, width, height - 30 - 24, true, true)
	end
	mineStatus:SetText(MineNote())
end

local function BuildMine(frame)
	minePage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	mineView = Kit.Choice(frame, 150, { { "run", "By run" }, { "rolls", "Every roll" }, { "all", "Everything" } }, function() DrawMine() end)
	mineView:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	mineQuality = Kit.Choice(frame, 180, { { "all", "Uncommon and better" }, { "rare", "Rare and better" }, { "epic", "Epic" } }, function() DrawMine() end)
	mineQuality:SetPoint("LEFT", mineView, "RIGHT", 8, 0)
	mineSearch = Kit.Edit(frame, 240, 22, "myloot-search", "an item, a place, a boss or a name", 40)
	mineSearch:SetPoint("LEFT", mineQuality, "RIGHT", 8, 0)
	mineSearch.dwOnChange = function() DrawMine() end
	mineRuns = Kit.List(frame, 210, height - 30 - 24, 38, RaidRow, RaidFill)
	ns.Hub.Grow(mineRuns, frame, 0, 30, 210, height - 30 - 24, false, true)
	mineRuns.onSelect = DrawMine
	mineList = Kit.List(frame, width - 218, height - 30 - 24, 36, MineRow, MineFill)
	ns.Hub.Grow(mineList, frame, 218, 30, width - 218, height - 30 - 24, true, true)
	mineList.menuTitle = function(item) return select(2, U.ItemLink(item.entry.l or "")) or "item" end
	mineList.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Add to My Wishlist", func = function() ns.Wishlist.Add(item.entry.i) end }
	end
	mineStatus = Kit.Text(frame, 11, "dim")
	mineStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 4)
	mineStatus:SetWidth(width - 4)
end

ns.Hub.AddTab({ key = "myloot", title = "My Loot", section = "character", order = 5, build = BuildMine, refresh = DrawMine })
ns.Listen("FINDS_CHANGED", function() ns.Hub.Refresh("myloot") end)

------------------------------------------------------------------------------------------------------------
-- Guild Loot (Loot History until 0.37.0) : what guildmates got in dungeons and raids (Features\Drops.lua), and what
-- Gargul awarded in the guild's raids (Features\LootLog.lua), by run or by member and item

local historyPage, view, whereChoice, search, raids, awards, historyStatus

local function AwardRow(row)
	row.icon = Kit.Icon(row, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.thing = Kit.Text(row, 12, "text") -- (never row.item : the list keeps the row's own item there)
	row.thing:SetPoint("LEFT", row, "LEFT", 28, 0)
	row.thing:SetWidth(180)
	row.who = Kit.Text(row, 12, "text")
	row.who:SetPoint("LEFT", row, "LEFT", 212, 0)
	row.who:SetWidth(120)
	row.how = Kit.Text(row, 10, "dim")
	row.how:SetPoint("LEFT", row, "LEFT", 336, 0)
	row.how:SetPoint("RIGHT", row, "RIGHT", -6, 0)
end

local function AwardFill(row, item)
	local entry = item.entry
	row.icon:SetItem(entry.item)
	local name = Compat.ItemName(entry.item) or ("item " .. entry.item)
	row.thing:SetText(name)
	local de = entry.award and entry.award.de
	row.who:SetText(de and "|cffa89c8c(disenchanted)|r" or RaidUI.Name(entry.to))
	local parts = {}
	local how = not de and ns.Drops.HowText(entry) or ""
	if how ~= "" then parts[#parts + 1] = how end
	if item.where and entry.place then parts[#parts + 1] = entry.place end
	if entry.boss then parts[#parts + 1] = entry.boss end
	parts[#parts + 1] = item.when or (Compat.DateText("%H:%M", entry.at) or "")
	row.how:SetText(table.concat(parts, ", "))
	row.icon:SetLink(Kit.ItemLink(entry.item, name))
end

local function Note()
	if not Store.Setting("shareLoot") then return "Sharing your own finds is switched off (Settings, Sharing). You still see what guildmates' Dawnwatch sent." end
	if not Store.Setting("useGargul") then return "Recording Gargul's awards is switched off on this computer (Settings, Automatic). You still see what guildmates recorded." end
	return "The last ninety days: rare and better items guildmates got in dungeons and raids, who they were traded to, and what Gargul awarded."
end

-- Is one of those who traded it on of that name ?
local function TradedBy(entry, text)
	for _, trade in ipairs(entry.trades or {}) do
		if U.Contains(trade.from, text) then return true end
	end
	return false
end

local function GuildEntries(since)
	local where = whereChoice:Get()
	local out = {}
	for _, entry in ipairs(ns.Drops.Guild(since)) do
		if where == "all" or (where == "raids") == (entry.raid == true) then out[#out + 1] = entry end
	end
	return out
end

local function DrawHistory()
	if not historyPage then return end
	local byPlayer = view:Get() == "player"
	local since = ns.Now() - ns.Drops.DAYS * 86400
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local entries = GuildEntries(since)
	if byPlayer then
		raids:Hide()
		local text = U.Trim(search:GetText())
		local items = {}
		for _, entry in ipairs(entries) do
			if text == "" or U.Contains(entry.to, text) or U.Contains(Compat.ItemName(entry.item) or "", text) or U.Contains(entry.place or "", text)
				or U.Contains(entry.boss or "", text) or TradedBy(entry, text) then
				items[#items + 1] = { key = entry.key, entry = entry, when = Compat.DateText("%d %b", entry.at), where = true }
			end
		end
		awards:SetItems(items, text == "" and "Nothing recorded in the last ninety days." or "Nothing given to or of that name.")
		search:Show()
		awards:ClearAllPoints()
		ns.Hub.Grow(awards, historyPage, 0, 30, width, height - 30 - 24, true, true)
	else
		raids:Show()
		search:Hide()
		local runs = ns.Drops.Runs(entries, function(entry) return entry.place end)
		local byKey, items = {}, {}
		for _, run in ipairs(runs) do
			byKey[run.key] = run
			local title = run.place ~= "?" and run.place or (run.raid and "A raid" or "Somewhere")
			items[#items + 1] = { key = run.key, title = title .. (run.raid and run.place ~= "?" and "  (raid)" or ""),
				sub = (Compat.DateText("%a %d %b", run.at) or "") .. "   " .. Count(#run.items, "item") .. "   " .. Count(run.members, "member") }
		end
		raids:SetItems(items, "No loot recorded yet. What guildmates get in dungeons and raids shows up here.")
		if not raids:Selected() and items[1] then raids:Select(items[1].key) end
		local chosen = raids:Selected()
		local rows = {}
		for _, entry in ipairs(chosen and byKey[chosen.key] and byKey[chosen.key].items or {}) do rows[#rows + 1] = { key = entry.key, entry = entry } end
		awards:SetItems(rows, "")
		awards:ClearAllPoints()
		ns.Hub.Grow(awards, historyPage, 268, 30, width - 268, height - 30 - 24, true, true)
	end
	if not historyStatus.dwSaid then historyStatus:SetText(Note()) end
end

local function BuildHistory(frame)
	historyPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	view = Kit.Choice(frame, 170, { { "raid", "By run" }, { "player", "By member or item" } }, function() DrawHistory() end)
	view:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	whereChoice = Kit.Choice(frame, 170, { { "all", "Raids and dungeons" }, { "raids", "Raids" }, { "dungeons", "Dungeons" } }, function() DrawHistory() end)
	whereChoice:SetPoint("LEFT", view, "RIGHT", 8, 0)
	search = Kit.Edit(frame, 240, 22, "history-search", "a member, an item, a place or a boss", 40)
	search:SetPoint("LEFT", whereChoice, "RIGHT", 8, 0)
	search.dwOnChange = function() DrawHistory() end
	raids = Kit.List(frame, 260, height - 30 - 24, 38, RaidRow, RaidFill)
	ns.Hub.Grow(raids, frame, 0, 30, 260, height - 30 - 24, false, true)
	raids.onSelect = DrawHistory
	awards = Kit.List(frame, width - 268, height - 30 - 24, 24, AwardRow, AwardFill)
	ns.Hub.Grow(awards, frame, 268, 30, width - 268, height - 30 - 24, true, true)
	awards.menuTitle = function(item) return item.entry.award and item.entry.award.de and "Disenchanted" or item.entry.to end
	awards.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Add to My Wishlist", func = function() ns.Wishlist.Add(item.entry.item) end }
		if ns.Officers.Am() then
			entries[#entries + 1] = { text = "Take Out of the Record", func = function()
				local ok, why = false, "It is not in the loot history."
				if item.entry.award then ok, why = ns.LootLog.Remove(item.entry.award.key) end
				if item.entry.find then
					local found, problem = ns.Drops.Remove(item.entry.find.key)
					ok, why = ok or found, found and why or problem
				end
				for _, trade in ipairs(item.entry.trades or {}) do
					if ns.Trades.Remove(trade.key) then ok = true end
				end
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

ns.Hub.AddTab({ key = "loothistory", title = "Guild Loot", was = "Loot History", wasIn = "0.37.0", section = "raids", order = 4, build = BuildHistory, refresh = DrawHistory })
ns.Listen("LOOT_LOG_CHANGED", function() ns.Hub.Refresh("loothistory") end)
ns.Listen("FINDS_CHANGED", function() ns.Hub.Refresh("loothistory") end)
