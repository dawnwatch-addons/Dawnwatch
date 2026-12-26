-- Dawnwatch: the Plan page (Crafting). Left : the recipes planned ; or, while something is typed in the box
-- above them, the recipes that match, each with an Add button. Right : what the plan takes, what is there
-- already, and what is still to get. Nothing on this page is sent to anyone but by its two buttons that say
-- so : Ask Bank (a bank request) and Say in Guild Chat (one line).
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local page, search, list, status, clear, needsList, summary, breakdown, tracker, wantName, wantCount, say, shop, note
local linked              -- { id, name } : the item last shift-clicked into the "add a material" box

-- Auctionator's shopping list : the whole plan's shortfall (no item), or one material put on it.
local function Shop(item, name)
	local lines, put = ns.Plan.Shop(item)
	if not lines then return ns.Print(put) end
	if item then
		ns.Print("Put " .. (name or "it") .. " on Auctionator's shopping list \"" .. Config.SHOPPING_LIST .. "\" (" .. lines .. (lines == 1 and " item" or " items") .. " on it). At the auction house: Auctionator, Shopping.")
	else
		ns.Print("Auctionator's shopping list \"" .. Config.SHOPPING_LIST .. "\" now holds what your plan is short of: " .. lines .. (lines == 1 and " item" or " items") .. ". At the auction house: Auctionator, Shopping.")
	end
end

-- Who makes a planned recipe, in a few words.
local function Makers(recipe)
	local entry = ns.Artisans.ByRecipe(recipe)
	if not entry then return "not learned in the guild" end -- (0.30.0) planned from Show unlearned, or its crafter left
	local crafters = ns.Artisans.Crafters(entry)
	for _, crafter in ipairs(crafters) do
		if crafter.me then return "you make it" end
	end
	local first = crafters[1]
	if not first then return "nobody known makes it" end
	if first.online then return "by " .. first.name end
	return #crafters == 1 and ("by " .. first.name .. ", offline") or (#crafters .. " crafters, none online")
end

-- A recipe's name as a link : of what it makes when that is known, else of the recipe itself.
local function RecipeLink(id, name)
	local made = ns.Artisans.OutputOf(id)
	if made then return Kit.ItemLink(made, name) end
	return Kit.SpellLink(id, name)
end

local function CraftRow(row)
	Kit.Links(row)
	-- what the recipe makes (0.18.5)
	row.icon = Kit.Icon(row, 26)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -3)
	row.name:SetWidth(188)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -19)
	row.sub:SetWidth(188)
	row.remove = Kit.Button(row, "x", 20, 22, "plain")
	row.remove:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.remove:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		if item and item.craft then ns.Plan.SetCount(item.craft.id, 0) end
	end)
	Kit.Tip(row.remove, "Take off the plan", "Takes this recipe off your plan.")
	row.more = Kit.Button(row, "+", 22, 22, "plain")
	row.more:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
	row.more:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		if item and item.craft then ns.Plan.SetCount(item.craft.id, item.craft.count + 1) end
	end)
	row.count = Kit.Text(row, 13, "goldHi", "CENTER")
	row.count:SetPoint("RIGHT", row.more, "LEFT", -2, 0)
	row.count:SetWidth(34)
	row.fewer = Kit.Button(row, "-", 22, 22, "plain")
	row.fewer:SetPoint("RIGHT", row.count, "LEFT", -2, 0)
	row.fewer:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		if item and item.craft and item.craft.count > 1 then ns.Plan.SetCount(item.craft.id, item.craft.count - 1) end
	end)
	row.add = Kit.Button(row, "Add", 60, 22, "gold")
	row.add:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.add:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		if not (item and item.entry) then return end
		local ok, why = ns.Plan.Add(item.entry, 1)
		if not ok then ns.Print(why) end
	end)
	Kit.Tip(row.add, "Add to your plan", "One more of this recipe on your plan. What it takes is added to the list on the right.")
end

local function RecipeIcon(icon, id, name)
	local made = ns.Artisans.OutputOf(id)
	if made then
		icon:SetItem(made)
		icon:SetLink("item:" .. made, Kit.ItemLink(made, name))
	else
		icon:SetSpell(id)
		icon:SetLink(nil)
	end
end

local function CraftFill(row, item)
	local planned = item.craft ~= nil
	RecipeIcon(row.icon, planned and item.craft.id or item.entry.id, planned and item.craft.name or item.entry.name)
	for _, part in ipairs({ row.remove, row.more, row.count, row.fewer }) do part:SetShown(planned) end
	row.add:SetShown(not planned)
	if planned then
		row.name:SetText(RecipeLink(item.craft.id, item.craft.name))
		row.sub:SetText((item.craft.prof ~= "" and (item.craft.prof .. "  -  ") or "") .. Makers(item.craft.id))
		row.count:SetText(tostring(item.craft.count))
	else
		local entry = item.entry
		local have = ns.Plan.CountOf(entry.id)
		row.name:SetText(RecipeLink(entry.id, entry.name))
		row.sub:SetText(entry.prof .. (have > 0 and ("  -  on your plan, x" .. have) or "")
			.. (ns.Artisans.RecipeMats(entry.id) and "" or "  -  materials not known yet"))
	end
end

local function NeedRow(row)
	Kit.Links(row)
	row.count = Kit.Text(row, 13, "goldHi", "RIGHT")
	row.count:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -3)
	row.count:SetWidth(78)
	-- the material's icon (0.18.5)
	row.icon = Kit.Icon(row, 16)
	row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 88, -2)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 108, -3)
	row.name:SetWidth(186)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 88, -20)
	row.sub:SetWidth(312)
	row.remove = Kit.Button(row, "x", 20, 17, "plain")
	row.remove:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -2)
	row.remove:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		if item and item.mat then ns.Plan.Want(item.mat.item, 0) end
	end)
	Kit.Tip(row.remove, "Take off the list", "You added this material by hand. This takes it off again; what your recipes need of it stays.")
	row.bank = Kit.Button(row, "Ask Bank", 76, 17, "plain")
	row.bank:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
	row.bank:SetScript("OnClick", function(self)
		local item = self:GetParent().item
		local mat = item and item.mat
		if not mat then return end
		for _, request in ipairs(ns.Bank.Requests()) do
			if ns.Bank.IsMine(request) and tonumber(request.itemId) == mat.item then
				return ns.Print("You have asked the bank for " .. mat.name .. " already. Crafting & Bank, Bank Requests shows the answer.")
			end
		end
		local amount = math.min(mat.missing, mat.bank)
		local id, why = ns.Bank.Ask({ item = mat.name, amount = amount, itemId = mat.item, note = mat.forText ~= "" and ("for " .. mat.forText) or "" })
		ns.Print(id and ("Asked the bank for " .. amount .. " " .. mat.name .. ". Crafting & Bank, Bank Requests shows the answer.") or why)
	end)
	Kit.Tip(row.bank, "Ask the bank", "The guild bank held some of this when it was last read. This posts a bank request for what you are short of; an officer answers it.")
end

local function NeedFill(row, item)
	local mat = item.mat
	row.count:SetText(mat.have .. " / " .. mat.need)
	Kit.Colour(row.count, mat.missing > 0 and "warn" or (mat.made and "gold" or "good"))
	row.name:SetText(Kit.ItemLink(mat.item, mat.name))
	row.icon:SetItem(mat.item)
	row.icon:SetLink("item:" .. mat.item, Kit.ItemLink(mat.item, mat.name))
	local words = {}
	if mat.missing > 0 then words[#words + 1] = mat.missing .. " to get" .. (mat.price and (" (" .. ns.Prices.Money(mat.missing * mat.price.p) .. ")") or "") end
	if mat.mine > 0 then words[#words + 1] = "in your bank " .. mat.mine end
	if mat.others > 0 and mat.missing > 0 then words[#words + 1] = "your other characters " .. mat.others end
	if mat.made then words[#words + 1] = "you make it: " .. mat.made .. " x " .. mat.maker end
	if mat.bank > 0 then words[#words + 1] = "guild bank " .. mat.bank end
	if mat.found and mat.missing > 0 then words[#words + 1] = "found before in " .. mat.found end
	if mat.forText ~= "" and #words < 3 then words[#words + 1] = "for " .. mat.forText end
	if mat.wanted and mat.forText == "" then words[#words + 1] = "added by you" end
	row.sub:SetText(table.concat(words, "  -  "))
	row.bank:SetShown(mat.missing > 0 and mat.bank > 0 and ns.Guild() ~= nil)
	-- the item's own tooltip, with what Dawnwatch knows under it
	Kit.LinkTip(row, "item:" .. mat.item, {
		mat.price and ("Auction house: " .. ns.Prices.Text(mat.price) .. ".") or "No auction price known here yet.",
		"Bags " .. mat.bags .. ", bank " .. mat.mine .. (mat.others > 0 and (", your other characters " .. mat.others) or "") .. (mat.bank > 0 and (", guild bank " .. mat.bank) or "") .. ".",
	})
	row.remove:SetShown(mat.wanted)
end

local function Draw()
	local text = U.Trim(search:GetText())
	local items = {}
	if text ~= "" then
		for _, entry in ipairs(ns.Artisans.Search(text)) do
			if #items >= 200 then break end
			if not entry.custom and type(entry.id) == "number" then items[#items + 1] = { key = entry.key, entry = entry } end
		end
		list:SetItems(items, "No recipe of that name is known in the guild.\n\nRecipes come from profession books: your own, once opened, and guildmates'.")
		status:SetText(#items .. (#items == 1 and " recipe matches." or " recipes match.") .. " Empty the box to see your plan.")
	else
		for _, craft in ipairs(ns.Plan.Crafts()) do items[#items + 1] = { key = "p" .. craft.id, craft = craft } end
		list:SetItems(items, "Nothing planned yet.\n\nType part of a recipe's name above and press Add, or press Add to Plan on the Artisans page.")
		status:SetText(#items == 0 and "" or (#items .. (#items == 1 and " recipe planned." or " recipes planned.")))
	end
	clear:SetShown(text == "" and ns.Plan.Any())

	local now = ns.Plan.Needs()
	local rows, ids = {}, {}
	for _, row in ipairs(now.list) do
		rows[#rows + 1] = { key = row.item, mat = row }
		ids[#ids + 1] = row.item
	end
	if ns.Prices then ns.Prices.Want(ids) end -- not loaded when the game was not restarted after the update
	needsList:SetItems(rows, ns.Plan.Any() and "What these recipes take is not known here yet." or "What your plan takes shows here:\nwhat you have, what the guild bank holds, and what is still to get.")
	if #now.list == 0 then
		summary:SetText("")
	elseif now.missing == 0 then
		summary:SetText("Everything is there.")
		Kit.Colour(summary, "good")
	else
		local cost, unpriced = ns.Plan.Cost()
		summary:SetText(now.missing .. " of " .. #now.list .. " still short" .. (cost > 0 and (", about " .. ns.Prices.Money(cost) .. " to buy" .. (unpriced > 0 and " (not all priced)" or "")) or ""))
		Kit.Colour(summary, "warn")
	end
	breakdown:Set(ns.Plan.Breakdown())
	tracker:Set(Store.Setting("farmTracker"))
	say:SetOn(now.missing > 0 and ns.Guild() ~= nil)
	shop:SetShown(ns.Bridges.CanShop())
	shop:SetOn(now.missing > 0)
	note:SetText("Counted: bags and bank" .. (ns.Bridges.HasBagnon() and " (Bagnon)" or "") .. "." .. (ns.Bridges.HasAuctionator() and " Prices: Auctionator." or ""))
end

-- The item a typed name, a pasted link or a shift-clicked item stands for : its number and name, or nil.
local function Resolve(text)
	local id, name = U.ItemLink(text)
	if id then return id, name or ("item " .. id) end
	if linked and U.Fold(linked.name) == U.Fold(text) then return linked.id, linked.name end
	id, name = ns.Artisans.FindItem(text)
	if id then return id, name end
	local stock, only = ns.Bank.Stock(text), nil
	for _, held in ipairs(stock) do
		if U.Fold(held.name) == U.Fold(text) then return held.id, held.name end
		only = held
	end
	if #stock == 1 then return only.id, only.name end
	id = Compat.ItemId(text)
	if id then return id, Compat.ItemName(id) or text end
	return nil
end

local function AddWant()
	local text = U.Trim(wantName:GetText())
	if text == "" then return end
	local id, name = Resolve(text)
	if not id then
		return ns.Print("Dawnwatch does not know an item called \"" .. U.Clean(text, 40) .. "\". Click into the box and shift-click the item, or plan a recipe that uses it.")
	end
	local count = math.max(1, math.floor(tonumber(wantCount:GetText()) or 1))
	local ok, why = ns.Plan.Want(id, count)
	if not ok then return ns.Print(why) end
	linked = nil
	wantName:SetText("")
	wantCount:SetText("")
end

-- An item shift-clicked while the "add a material" box has the keyboard goes into that box.
local function Linked(link)
	if Compat.IsSecret(link) or not (wantName and wantName:HasFocus()) then return end
	local id, name = U.ItemLink(link)
	if not id then return end
	linked = { id = id, name = name or ("item " .. id) }
	wantName:SetText(linked.name)
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	search = Kit.Edit(page, 350, 26, "plan-search", "add a recipe: type part of its name", 40)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	search.dwOnChange = function()
		list.selected, list.offset = nil, 0
		Draw()
	end
	list = Kit.List(page, 350, height - 34 - 50, 34, CraftRow, CraftFill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -34)
	status = Kit.Text(page, 11, "dim")
	status:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 2, -6)
	status:SetWidth(346)
	clear = Kit.Button(page, "Clear Plan", 100, 22, "plain")
	clear:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
	clear:SetScript("OnClick", function()
		if clear.armed then
			clear.armed = nil
			clear:SetLabel("Clear Plan")
			return ns.Plan.Clear()
		end
		-- two clicks : a plan is some work to put together
		clear.armed = true
		clear:SetLabel("Really Clear?")
		ns.After(5, function()
			clear.armed = nil
			clear:SetLabel("Clear Plan")
		end)
	end)
	Kit.Tip(clear, "Clear the plan", "Takes every recipe and every material added by hand off your plan. Click twice. Where materials were found before is kept.")

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - 358, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 358, 0)
	local inner = width - 358 - 20
	local head = Kit.Heading(right, "What it takes")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	summary = Kit.Text(right, 12, "dim", "RIGHT")
	summary:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -9)
	summary:SetWidth(inner - 120) -- all of the line beside the heading : "(some unpriced)" was cut off until 0.17.0
	needsList = Kit.List(right, inner, height - 30 - 98, 34, NeedRow, NeedFill)
	needsList:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -30)
	-- a bigger window : more recipes and more materials ; what lies under the lists keeps to the bottom
	ns.Hub.Grow(list, page, 0, 34, 350, height - 34 - 50, false, true)
	ns.Hub.Grow(right, page, 358, 0, width - 358, height, true, true)
	Kit.Stretch(needsList, right, 10, 30, 10, 98)

	local y = -(height - 98) - 8
	breakdown = Kit.Check(right, "Break down what I can make", function(value) ns.Plan.SetBreakdown(value) end)
	breakdown:SetPoint("TOPLEFT", right, "BOTTOMLEFT", 10, height + y)
	Kit.Tip(breakdown, "Break down what I can make", "A material one of your own recipes makes, and that you have too few of, is replaced by what it takes: bolts by cloth, bars by ore. Off: every material is listed as the recipe names it.")
	tracker = Kit.Check(right, "Farm list on screen", function(value) Store.Set("farmTracker", value) end)
	tracker:SetPoint("TOPLEFT", right, "BOTTOMLEFT", 232, height + y)
	Kit.Tip(tracker, "Farm list on screen", "A small list of what is still to get, with your count beside each, that follows your bags by itself. It goes away when everything is there. Drag it where you like.  /dw farm")
	y = y - 28
	wantName = Kit.Edit(right, 170, 22, "want-item", "add a material: its name", 120)
	wantName:SetPoint("TOPLEFT", right, "BOTTOMLEFT", 10, height + y)
	wantName.dwOnEnter = AddWant
	Kit.Tip(wantName, "Add a material", "Something to gather that no recipe on your plan asks for. Type its name (a material of any recipe the guild knows, or something the guild bank holds), or click here and shift-click the item in your bags.")
	wantCount = Kit.Edit(right, 66, 22, "want-count", "how many", 4)
	wantCount:SetPoint("LEFT", wantName, "RIGHT", 6, 0)
	wantCount.dwOnEnter = AddWant
	local add = Kit.Button(right, "Add Material", 104, 22, "plain")
	add:SetPoint("LEFT", wantCount, "RIGHT", 6, 0)
	add:SetScript("OnClick", AddWant)
	note = Kit.Text(right, 11, "dim")
	note:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 6)
	note:SetWidth(inner - 140 - 6 - 130 - 8)
	note:SetHeight(30)
	note:SetWordWrap(true)
	note:SetJustifyV("BOTTOM")
	say = Kit.Button(right, "Say in Guild Chat", 140, 24, "plain")
	say:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -10, 8)
	shop = Kit.Button(right, "Auctionator List", 130, 24, "plain")
	shop:SetPoint("RIGHT", say, "LEFT", -6, 0)
	shop:SetScript("OnClick", function() Shop(nil) end)
	Kit.Tip(shop, "Auctionator shopping list", "Makes Auctionator's shopping list \"" .. Config.SHOPPING_LIST .. "\" out of what your plan is still short of, with how many of each. Click again after the plan changes: the list is made anew. At the auction house it is under Auctionator, Shopping. Right-click a material to put only that one on the list.")
	needsList.onMenu = function(item, entries)
		local mat = item.mat
		if mat and ns.Bridges.CanShop() then
			entries[#entries + 1] = { text = "Add to Auctionator's Shopping List", func = function() Shop(mat.item, mat.name) end }
		end
	end
	needsList.menuTitle = function(item) return item.mat and item.mat.name or nil end
	say:SetScript("OnClick", function()
		local text = ns.Plan.ChatText()
		if not text then return ns.Print("Nothing is missing.") end
		local how, _, sentence = ns.Chat.Send(text)
		if how == "sent" then ns.Print("Said in guild chat: " .. text) elseif sentence then ns.Print(sentence) end
	end)
	Kit.Tip(say, "Say in guild chat", "One line in guild chat with what you are still short of, for anyone who can spare it. Nothing is said without this click.")

	if type(hooksecurefunc) == "function" then
		if ChatFrameUtil and ChatFrameUtil.InsertLink then
			pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", Linked)
		elseif type(ChatEdit_InsertLink) == "function" then
			pcall(hooksecurefunc, "ChatEdit_InsertLink", Linked)
		end
	end
end

ns.Hub.AddTab({ key = "plan", title = "Plan", section = "crafting", order = 2, build = Build, refresh = Draw, badge = function()
	local missing = ns.Plan.Needs().missing
	return missing > 0 and tostring(missing) or nil
end })
ns.Listen("PLAN_CHANGED", function() ns.Hub.Refresh("plan") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("plan") end)
ns.Listen("PRICES_CHANGED", function() ns.Hub.Refresh("plan") end)
ns.Listen("BRIDGES_CHANGED", function() ns.Hub.Refresh("plan") end)
ns.Listen("SETTING_CHANGED", function(key)
	if key == "farmTracker" then ns.Hub.Refresh("plan") end
end)
-- Open the page with a recipe's name in the box (from elsewhere).
ns.Listen("OPEN_PLAN", function() ns.Hub.Open("plan") end)
