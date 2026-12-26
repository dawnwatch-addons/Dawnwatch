-- Dawnwatch: the Bank section. Three pages :
--   Vault     (0.20.0) : the bank tab by tab, slot by slot, where the game's own bank window puts each slot ; point
--             at an item for its tooltip, click it to ask for it, shift-click to link it in chat.
--   Item List : what the guild bank holds as it was last read, in one list to search ; ask for an item from it.
--   Requests  : who asked for what, and what the officers and bankers said. They answer here ; askers confirm or
--             withdraw. KinFolk's bank requests show too, to read.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

------------------------------------------------------------------------------------------------------------
-- Vault (0.20.0, the user: "make it show the actual items in the bank in an interface, and give the ability to
-- request items just like kinfolk")

local vaultPage, tabRows, slotButtons, vaultSearch, tabTitle, sourceText, chosenIcon, chosenName, chosenHeld
local vaultAmount, vaultNote, vaultAsk, vaultSay, emptyText
local shownTab                 -- the tab shown
local chosenItem               -- the item chosen to ask for
local SLOT, GAP, PAIR = 34, 3, 6   -- a slot's side ; the space between slots ; and more between the game's columns
local GRID_X, GRID_Y, TABS_WIDE = 134, -28, 124

-- Where the game's bank window puts slot n of a tab : seven columns of fourteen slots, each column two slots wide
-- and seven down, slots 1 to 7 down its left and 8 to 14 down its right (Blizzard_GuildBankUI). x, y from the grid's
-- top left corner.
local function Place(slot)
	local column = math.ceil(slot / 14)
	local index = (slot - 1) % 14 + 1
	local x = (column - 1) * 2 + (index > 7 and 1 or 0)
	local y = (index - 1) % 7
	return x * (SLOT + GAP) + (column - 1) * PAIR, y * (SLOT + GAP)
end

local function VaultSay(text, colour)
	vaultSay:SetText(text or "")
	Kit.Colour(vaultSay, colour or "dim")
end

local DrawVault

local function Choose(item)
	chosenItem = item
	vaultAmount:SetText("1")
	VaultSay("")
	DrawVault()
end

local function SlotButton(parent, slot)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(SLOT, SLOT)
	local x, y = Place(slot)
	button:SetPoint("TOPLEFT", parent, "TOPLEFT", GRID_X + x, GRID_Y - y)
	button.dwGround, button.dwLook, button.dwSlot = "dark", "slot", slot
	Kit.Fill(button, C.inset)
	button.edges = Kit.Border(button, C.goldDim)
	button.icon = Kit.Icon(button, SLOT - 4)
	button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
	-- on the icon's own frame, so that it lies over the picture (a frame is drawn over its parent's own texts)
	button.icon.dwGround = "dark"
	button.count = Kit.Text(button.icon, 11, "text", "RIGHT", "OUTLINE")
	button.count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
	button.count:SetWidth(SLOT - 4)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", function(self, mouse)
		local held = self.held
		if not held then return end
		if mouse == "LeftButton" and Kit.ChatLinkClick() then
			return Kit.ChatLink(Kit.ItemLink(held.item, ns.Bank.ItemName(held.item), held.link and held.link:match("^item:(.+)$") or nil))
		end
		Choose(held.item)
	end)
	return button
end

function DrawVault()
	if not vaultPage then return end
	local numbers = ns.Bank.TabNumbers()
	local known = false
	for _, tab in ipairs(numbers) do
		if tab == shownTab then known = true end
	end
	if not known then shownTab = numbers[1] end
	local search = U.Trim(vaultSearch:GetText() or "")

	-- the tabs, each with how many of its items match the search
	for index, row in ipairs(tabRows) do
		local tab = numbers[index]
		local view = tab and ns.Bank.View(tab)
		if view then
			local matches = 0
			if search ~= "" then
				for _, held in pairs(view.slots) do
					if U.Contains(ns.Bank.ItemName(held.item), search) then matches = matches + 1 end
				end
			end
			row.dwTab = tab
			row:SetLabel(view.name .. (matches > 0 and ("  (" .. matches .. ")") or ""))
			row:SetStyle(tab == shownTab and "crimson" or "plain")
			row:Show()
		else
			row.dwTab = nil
			row:Hide()
		end
	end

	local view = shownTab and ns.Bank.View(shownTab)
	emptyText:SetShown(view == nil)
	if not ns.Guild() then
		emptyText:SetText("You are not in a guild.")
	else
		emptyText:SetText("Nobody has read the guild bank with Dawnwatch yet.\n\nIt is read whenever someone with Dawnwatch opens the bank at a vault, and told to the guild from there. With KinFolk installed, its reading of the bank shows here too.")
	end
	for slot = 1, 98 do
		local button = slotButtons[slot]
		local held = view and view.slots[slot]
		button:SetShown(view ~= nil)
		button.held = held
		local colour = C.goldDim
		if held then
			local name = ns.Bank.ItemName(held.item)
			button.icon:Show()
			button.icon:SetItem(held.item)
			button.count:SetText(held.count > 1 and tostring(held.count) or "")
			button:SetAlpha((search == "" or U.Contains(name, search)) and 1 or 0.25)
			local total = ns.Bank.CountOf(held.item)
			Kit.LinkTip(button, held.link or ("item:" .. held.item), {
				total .. " in the bank" .. (total ~= held.count and (", " .. held.count .. " here") or ""),
				"Click: ask for it. Shift-click: link it in chat.",
			})
			if held.item == chosenItem then colour = C.goldHi end
		else
			button.icon:Hide()
			button.count:SetText("")
			button:SetAlpha(1)
			Kit.LinkTip(button, nil, nil)
		end
		for _, edge in ipairs(button.edges) do Kit.Paint(edge, colour) end
	end

	-- what the tab is, and whose reading it is
	if view then
		tabTitle:SetText(view.name .. ": " .. view.used .. " of 98 slots" .. (view.ordered and "" or ", packed by name"))
		local lines = {}
		if view.list then
			lines[#lines + 1] = "KinFolk's list of what the bank holds, from " .. U.FirstName(view.by) .. " " .. U.Since(ns.Now() - view.rev) .. ". Where each item lies is not known."
		else
			lines[#lines + 1] = (view.kinfolk and "From KinFolk: read by " or "Read by ") .. U.FirstName(view.by) .. " " .. U.Since(ns.Now() - view.rev) .. "."
			if not view.ordered then lines[#lines + 1] = "Read by an older Dawnwatch: the order in the vault is not known." end
		end
		if ns.Bank.AtVault() then lines[#lines + 1] = "The bank is open: reading it now." end
		sourceText:SetText(table.concat(lines, "\n\n"))
	else
		tabTitle:SetText("")
		sourceText:SetText("")
	end

	-- the item chosen
	if chosenItem and ns.Bank.CountOf(chosenItem) == 0 then chosenItem = nil end
	if chosenItem then
		local total = ns.Bank.CountOf(chosenItem)
		chosenIcon:Show()
		chosenIcon:SetItem(chosenItem)
		chosenIcon:SetLink("item:" .. chosenItem, Kit.ItemLink(chosenItem, ns.Bank.ItemName(chosenItem)))
		chosenName:SetText(ns.Bank.ItemName(chosenItem))
		local where = {}
		for _, entry in ipairs(ns.Bank.Stock()) do
			if entry.id == chosenItem then where[#where + 1] = entry.tabs end
		end
		chosenHeld:SetText(total .. " in the bank" .. (#where > 0 and (" (" .. table.concat(where, ", ") .. ")") or "") .. ". Ask for 1 to " .. total .. ".")
	else
		chosenIcon:Hide()
		chosenName:SetText(view and "Click an item to ask for it" or "")
		chosenHeld:SetText(view and "Point at one for its tooltip; shift-click links it in chat." or "")
	end
	vaultAmount:SetShown(chosenItem ~= nil)
	vaultNote:SetShown(chosenItem ~= nil)
	vaultAsk:SetShown(chosenItem ~= nil)
	vaultAsk:SetOn(chosenItem ~= nil and ns.Guild() ~= nil)
end

local function AskFromVault()
	if not chosenItem then return end
	local id, why = ns.Bank.Ask({ item = ns.Bank.ItemName(chosenItem), itemId = chosenItem, amount = vaultAmount:GetText(), note = vaultNote:GetText() })
	if not id then return VaultSay(why, "bad") end
	vaultAmount:SetText("1")
	vaultNote:SetText("")
	VaultSay("Asked the bank for " .. ns.Bank.Title(ns.Bank.Get(id)) .. ". The officers and bankers are told; their answer comes on Bank Requests.", "good")
	DrawVault()
end

local function BuildVault(frame)
	vaultPage = frame
	local width = ns.Hub.PAGE_WIDTH
	local head = Kit.Heading(frame, "Tabs")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	tabRows = {}
	for index = 1, 9 do
		local row = Kit.Slot(frame, "", TABS_WIDE, 24)
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -20 - (index - 1) * 26)
		row:SetScript("OnClick", function(self)
			if not self.dwTab then return end
			shownTab = self.dwTab
			DrawVault()
		end)
		row:Hide()
		tabRows[index] = row
	end
	sourceText = Kit.Text(frame, 11, "dim")
	sourceText:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -262)
	sourceText:SetWidth(TABS_WIDE)
	sourceText:SetHeight(150)
	sourceText:SetWordWrap(true)
	sourceText:SetJustifyV("TOP")

	vaultSearch = Kit.Edit(frame, 200, 22, "vault-search", "search the bank", 40)
	vaultSearch:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X, 0)
	vaultSearch.dwOnChange = function() DrawVault() end
	tabTitle = Kit.Text(frame, 12, "gold")
	tabTitle:SetPoint("LEFT", vaultSearch, "RIGHT", 12, 0)
	tabTitle:SetWidth(width - GRID_X - 214)
	slotButtons = {}
	for slot = 1, 98 do slotButtons[slot] = SlotButton(frame, slot) end
	emptyText = Kit.Text(frame, 12, "dim")
	emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X, GRID_Y - 10)
	emptyText:SetWidth(width - GRID_X - 20)
	emptyText:SetWordWrap(true)

	-- the item chosen, and asking for it
	local below = GRID_Y - (6 * (SLOT + GAP) + SLOT) - 12
	chosenIcon = Kit.Icon(frame, 40)
	chosenIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X, below)
	chosenName = Kit.Text(frame, 14, "gold")
	chosenName:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X + 48, below - 2)
	chosenName:SetWidth(width - GRID_X - 48)
	chosenHeld = Kit.Text(frame, 11, "dim")
	chosenHeld:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X + 48, below - 22)
	chosenHeld:SetWidth(width - GRID_X - 48)
	vaultAmount = Kit.Edit(frame, 60, 22, "vault-amount", "how many", 4)
	vaultAmount:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X, below - 50)
	vaultAmount:SetText("1")
	vaultNote = Kit.Edit(frame, 300, 22, "vault-note", "what for (optional)", 60)
	vaultNote:SetPoint("LEFT", vaultAmount, "RIGHT", 6, 0)
	vaultNote.dwOnEnter = AskFromVault
	vaultAsk = Kit.Button(frame, "Ask the Bank", 130, 24, "gold")
	vaultAsk:SetPoint("LEFT", vaultNote, "RIGHT", 8, 0)
	vaultAsk:SetScript("OnClick", AskFromVault)
	Kit.Tip(vaultAsk, "Ask the bank", "A request to the officers and bankers for this item. Not more than the bank holds; one open request an item.")
	vaultSay = Kit.Text(frame, 11, "dim")
	vaultSay:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_X, below - 80)
	vaultSay:SetWidth(width - GRID_X)
	vaultSay:SetHeight(28)
	vaultSay:SetWordWrap(true)
	vaultSay:SetJustifyV("TOP")
	local hint = Kit.Text(frame, 10, "dim")
	hint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", GRID_X, 2)
	hint:SetWidth(width - GRID_X)
	hint:SetText("Officers and bankers answer on Requests. Nothing leaves the bank by itself: they take it out at the vault.")
end

------------------------------------------------------------------------------------------------------------
-- Stock

local stockPage, search, stock, info, picked, held, amount, note, ask, tabsText

local function StockRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.name:SetWidth(250)
	row.count = Kit.Text(row, 12, "goldHi", "RIGHT")
	row.count:SetPoint("LEFT", row, "LEFT", 260, 0)
	row.count:SetWidth(50)
	row.tabs = Kit.Text(row, 10, "dim", "RIGHT")
	row.tabs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.tabs:SetWidth(130)
end

local function StockFill(row, item)
	row.name:SetText(item.entry.name)
	row.count:SetText(item.entry.count)
	row.tabs:SetText(item.entry.tabs)
end

local function DrawStock()
	local items = {}
	for _, entry in ipairs(ns.Bank.Stock(search:GetText())) do items[#items + 1] = { key = entry.id, entry = entry } end
	local tabs, oldest, newest = ns.Bank.Tabs()
	local empty
	if not ns.Guild() then
		empty = "You are not in a guild."
	elseif #tabs == 0 then
		empty = "Nobody has read the guild bank with Dawnwatch yet.\n\nIt is read whenever someone with Dawnwatch opens the bank at a vault, and told to the guild from there."
	else
		empty = "Nothing in the bank matches that."
	end
	stock:SetItems(items, empty)
	if not stock:Selected() and items[1] then stock:Select(items[1].key) end

	if #tabs == 0 then
		info:SetText("")
		tabsText:SetText("")
	else
		local now, lines = ns.Now(), {}
		for _, tab in ipairs(tabs) do
			lines[#lines + 1] = (tab.name ~= "" and tab.name or ("Tab " .. tab.tab)) .. ": " .. tab.kinds .. (tab.kinds == 1 and " item" or " items")
				.. ", read by " .. U.FirstName(tab.by) .. " " .. U.Since(now - tab.rev) .. (tab.kinfolk and " (KinFolk)" or "")
		end
		tabsText:SetText(table.concat(lines, "\n"))
		info:SetText(#items .. (#items == 1 and " item" or " items") .. (ns.Bank.AtVault() and "   The bank is open: reading it now." or ""))
	end

	local chosen = stock:Selected()
	if chosen then
		picked:SetText(chosen.entry.name)
		held:SetText(chosen.entry.count .. " in the bank (" .. chosen.entry.tabs .. ")")
	else
		picked:SetText("Pick an item")
		held:SetText("")
	end
	ask:SetOn(chosen ~= nil and ns.Guild() ~= nil)
end

local function AskFromStock()
	local chosen = stock:Selected()
	if not chosen then return end
	local id, why = ns.Bank.Ask({ item = chosen.entry.name, itemId = chosen.entry.id, amount = amount:GetText(), note = note:GetText() })
	if not id then return ns.Print(why) end
	amount:SetText("1")
	note:SetText("")
	ns.Print("Asked the bank for " .. ns.Bank.Title(ns.Bank.Get(id)) .. ". The officers and bankers are told.  /dw bankrequests")
	DrawStock()
end

local function BuildStock(frame)
	stockPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	search = Kit.Edit(stockPage, 240, 22, "bank-search", "search the bank", 40)
	search:SetPoint("TOPLEFT", stockPage, "TOPLEFT", 0, 0)
	search.dwOnChange = function()
		stock.selected, stock.offset = nil, 0
		DrawStock()
	end
	info = Kit.Text(stockPage, 11, "dim")
	info:SetPoint("LEFT", search, "RIGHT", 10, 0)
	info:SetWidth(220)
	stock = Kit.List(stockPage, 480, height - 28, 22, StockRow, StockFill)
	stock:SetPoint("TOPLEFT", stockPage, "TOPLEFT", 0, -28)
	stock.onSelect = DrawStock

	local right = Kit.Panel(stockPage, C.panel)
	right:SetSize(width - 488, height)
	right:SetPoint("TOPLEFT", stockPage, "TOPLEFT", 488, 0)
	ns.Hub.Grow(stock, stockPage, 0, 28, 480, height - 28, false, true)
	ns.Hub.Grow(right, stockPage, 488, 0, width - 488, height, true, true)
	local inner = width - 488 - 20
	picked = Kit.Text(right, 15, "goldHi")
	picked:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	picked:SetWidth(inner)
	held = Kit.Text(right, 11, "dim")
	held:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -32)
	held:SetWidth(inner)
	local head = Kit.Heading(right, "Ask for it")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -60)
	amount = Kit.Edit(right, 70, 22, "bank-amount", "how many", 4)
	amount:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -78)
	amount:SetText("1")
	note = Kit.Edit(right, inner - 76, 22, "bank-note", "what for (optional)", 60)
	note:SetPoint("LEFT", amount, "RIGHT", 6, 0)
	note.dwOnEnter = AskFromStock
	ask = Kit.Button(right, "Ask the Bank", 140, 26, "gold")
	ask:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -108)
	ask:SetScript("OnClick", AskFromStock)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -144)
	hint:SetWidth(inner)
	hint:SetHeight(44)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("The officers and bankers see your request and answer it. Nothing leaves the bank by itself: they take it out at the vault and send it to you.")

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -196)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local read = Kit.Heading(right, "As it was last read")
	read:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -208)
	tabsText = Kit.Text(right, 11, "text")
	tabsText:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -226)
	tabsText:SetWidth(inner)
	tabsText:SetHeight(140)
	tabsText:SetWordWrap(true)
	tabsText:SetJustifyV("TOP")
	local how = Kit.Text(right, 10, "dim")
	how:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	how:SetWidth(inner)
	how:SetHeight(40)
	how:SetWordWrap(true)
	how:SetJustifyV("BOTTOM")
	how:SetText("Read whenever a guildmate with Dawnwatch opens the bank at a vault (or, with KinFolk, as KinFolk last heard it). It is that guildmate's reading, not the game's word.")
end

------------------------------------------------------------------------------------------------------------
-- Requests

local page, list, title, meta, words, said, state, getIt, sent, refuse, word, received, withdraw, whisper
local item, count, reason, post

local STATE = { open = { "waiting for an officer", "gold" }, taken = { "an officer will get it", "goldHi" }, sent = { "sent", "good" },
	refused = { "refused", "bad" }, received = { "received", "off" }, withdrawn = { "withdrawn", "off" }, lapsed = { "lapsed", "off" } }
-- KinFolk's requests (0.20.0) : its own states, read only
local KIN_COLOUR = { waiting = "gold", approved = "goldHi", given = "good", declined = "bad", cancelled = "off" }

local function KinTitle(request)
	return (request.amount > 1 and (request.amount .. " ") or "") .. request.item
end

local function Row(row)
	row.what = Kit.Text(row, 12, "text")
	row.what:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.what:SetWidth(250)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.age:SetWidth(80)
	row.who = Kit.Text(row, 10, "dim")
	row.who:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.who:SetWidth(180)
	row.state = Kit.Text(row, 10, "gold", "RIGHT")
	row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -21)
	row.state:SetWidth(150)
end

local function Fill(row, entry)
	local kin = entry.kin
	if kin then
		row.what:SetText(KinTitle(kin))
		row.age:SetText(U.Ago(ns.Now() - kin.at))
		row.who:SetText(kin.by)
		row.state:SetText(ns.Bank.KIN_STATES[kin.state])
		Kit.Colour(row.state, KIN_COLOUR[kin.state] or "dim")
		Kit.Colour(row.what, (kin.state == "waiting" or kin.state == "approved") and "text" or "off")
		return
	end
	local request = entry.request
	local key = ns.Bank.StateOf(request)
	row.what:SetText(ns.Bank.Title(request))
	row.age:SetText(U.Ago(ns.Now() - request.created))
	row.who:SetText(request.owner)
	row.state:SetText(STATE[key][1])
	Kit.Colour(row.state, STATE[key][2])
	Kit.Colour(row.what, ns.Bank.IsOpen(request) and "text" or "off")
end

local function Selected()
	local chosen = list:Selected()
	return chosen and not chosen.kin and ns.Bank.Get(chosen.key) or nil
end

local function SelectedKin()
	local chosen = list:Selected()
	return chosen and chosen.kin and ns.Bank.KinRequest(chosen.kin.id) or nil
end

local function Draw()
	local items = {}
	for _, request in ipairs(ns.Bank.Requests(true)) do items[#items + 1] = { key = request.id, request = request } end
	-- KinFolk's, after Dawnwatch's : the open ones first
	local kins = ns.Bank.KinRequests()
	table.sort(kins, function(a, b)
		local openA, openB = a.state == "waiting" or a.state == "approved", b.state == "waiting" or b.state == "approved"
		if openA ~= openB then return openA end
		return a.at > b.at
	end)
	for _, request in ipairs(kins) do items[#items + 1] = { key = "kin:" .. request.id, kin = request } end
	list:SetItems(items, ns.Guild() and "Nobody is asking the bank for anything.\n\nAsk below, or click an item on the Vault page." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local request, kin = Selected(), SelectedKin()
	local banker = ns.Bank.AmBanker()
	for _, widget in ipairs({ meta, words, said, state }) do widget:SetShown(request ~= nil or kin ~= nil) end
	for _, widget in ipairs({ getIt, sent, refuse, word, received, withdraw, whisper }) do widget:Hide() end
	if kin then
		title:SetText(KinTitle(kin))
		meta:SetText("Asked by " .. kin.by .. " in KinFolk " .. U.Since(ns.Now() - kin.at) .. "."
			.. (kin.itemId > 0 and ("  In the bank now: " .. ns.Bank.CountOf(kin.itemId) .. ".") or ""))
		words:SetText(kin.reason ~= "" and ("\"" .. kin.reason .. "\"") or "")
		local lines = {}
		if kin.decider ~= "" and kin.state ~= "waiting" then
			lines[#lines + 1] = kin.decider .. ": " .. kin.state .. (kin.note ~= "" and (", \"" .. kin.note .. "\"") or "")
		end
		lines[#lines + 1] = "A KinFolk request: it is answered in KinFolk. Dawnwatch shows it here, as KinFolk on this computer last heard it."
		said:SetText(table.concat(lines, "\n"))
		state:SetText("This request is " .. ns.Bank.KIN_STATES[kin.state] .. ".")
		Kit.Colour(state, KIN_COLOUR[kin.state] or "dim")
		if kin.by ~= ns.Me() then
			whisper:Show()
			whisper:SetOn(ns.Roster.IsOnline(kin.by))
		end
	elseif not request then
		title:SetText("Pick a request")
	else
		local mine, open = ns.Bank.IsMine(request), ns.Bank.IsOpen(request)
		local key = ns.Bank.StateOf(request)
		title:SetText(ns.Bank.Title(request))
		meta:SetText("Asked by " .. request.owner .. " " .. U.Since(ns.Now() - request.created) .. "."
			.. (request.itemId > 0 and ("  In the bank now: " .. ns.Bank.CountOf(request.itemId) .. ".") or ""))
		words:SetText(request.note ~= "" and ("\"" .. request.note .. "\"") or "")
		local lines = {}
		for index, reply in ipairs(ns.Bank.Replies(request)) do
			if index > 4 then break end
			lines[#lines + 1] = reply.who .. " " .. ns.Bank.VERDICTS[reply.verdict] .. (reply.word ~= "" and (": \"" .. reply.word .. "\"") or "")
		end
		said:SetText(#lines > 0 and table.concat(lines, "\n") or "No officer has answered yet.")
		state:SetText("This request is " .. STATE[key][1] .. ".")
		Kit.Colour(state, STATE[key][2])
		if open and mine then
			received:Show()
			withdraw:Show()
		elseif open and banker then
			getIt:Show()
			sent:Show()
			refuse:Show()
			word:Show()
		end
		if not mine then
			whisper:Show()
			whisper:SetOn(ns.Roster.IsOnline(request.owner))
		end
	end
	post:SetOn(ns.Guild() ~= nil)
end

local function Post()
	local id, why = ns.Bank.Ask({ item = item:GetText(), amount = count:GetText(), note = reason:GetText() })
	if not id then return ns.Print(why) end
	item:SetText("")
	reason:SetText("")
	count:SetText("1")
	list:Select(id)
	Draw()
end

local function Reply(verdict)
	local request = Selected()
	if not request then return end
	local ok, why = ns.Bank.Reply(request.id, verdict, word:GetText())
	if not ok then return ns.Print(why) end
	word:SetText("")
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 360, height, 38, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = Draw

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - 368, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 368, 0)
	ns.Hub.Grow(list, page, 0, 0, 360, height, false, true)
	ns.Hub.Grow(right, page, 368, 0, width - 368, height, true, true)
	local inner = width - 368 - 20
	local function Line(size, colour, y, tall)
		local text = Kit.Text(right, size, colour)
		text:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
		text:SetWidth(inner)
		if tall then
			text:SetHeight(tall)
			text:SetWordWrap(true)
			text:SetJustifyV("TOP")
		end
		return text
	end
	title = Line(16, "goldHi", -10)
	meta = Line(11, "dim", -32)
	words = Line(12, "text", -50)
	said = Line(11, "text", -72, 58)
	state = Line(12, "gold", -134)

	-- an officer's answers
	word = Kit.Edit(right, inner, 22, "bank-word", "a word with your answer (optional)", 40)
	word:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -158)
	getIt = Kit.Button(right, "I'll Get It", 110, 26, "gold")
	getIt:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -186)
	getIt:SetScript("OnClick", function() Reply("A") end)
	sent = Kit.Button(right, "Sent", 90, 26, "plain")
	sent:SetPoint("LEFT", getIt, "RIGHT", 6, 0)
	sent:SetScript("OnClick", function() Reply("S") end)
	refuse = Kit.Button(right, "Refuse", 90, 26, "plain")
	refuse:SetPoint("LEFT", sent, "RIGHT", 6, 0)
	refuse:SetScript("OnClick", function() Reply("N") end)
	Kit.Tip(getIt, "I'll get it", "Tells the asker you will take it out of the bank for them.")
	Kit.Tip(sent, "Sent", "Tells the asker it is in the mail or was handed over. They mark it received.")
	-- the asker's own
	received = Kit.Button(right, "I Received It", 130, 26, "gold")
	received:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -186)
	received:SetScript("OnClick", function()
		local request = Selected()
		if not request then return end
		local ok, why = ns.Bank.Received(request.id)
		if not ok then ns.Print(why) end
	end)
	withdraw = Kit.Button(right, "Withdraw Request", 140, 26, "plain")
	withdraw:SetPoint("LEFT", received, "RIGHT", 6, 0)
	withdraw:SetScript("OnClick", function()
		local request = Selected()
		if not request then return end
		local ok, why = ns.Bank.Withdraw(request.id)
		if not ok then ns.Print(why) end
	end)
	whisper = Kit.Button(right, "Whisper", 90, 26, "plain")
	whisper:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -186)
	whisper:SetScript("OnClick", function()
		local request, kin = Selected(), SelectedKin()
		if request then ns.Roster.Whisper(request.owner, "About your bank request for " .. ns.Bank.Title(request) .. ": ") end
		if kin then ns.Roster.Whisper(kin.by, "About your bank request for " .. KinTitle(kin) .. ": ") end
	end)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -226)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Ask the bank for something")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -238)
	item = Kit.Edit(right, inner - 76, 22, "bankask-item", "what you would like", 48)
	item:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -256)
	count = Kit.Edit(right, 70, 22, "bankask-amount", "how many", 4)
	count:SetPoint("LEFT", item, "RIGHT", 6, 0)
	count:SetText("1")
	reason = Kit.Edit(right, inner, 22, "bankask-note", "what for (optional)", 60)
	reason:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -284)
	reason.dwOnEnter = Post
	post = Kit.Button(right, "Ask the Bank", 140, 28, "gold")
	post:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -316)
	post:SetScript("OnClick", Post)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", post, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(inner)
	hint:SetHeight(40)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("A request stays a week. Officers and bankers answer it; you mark it received. The Vault shows what the bank holds.")
end

ns.Hub.AddTab({ key = "bank", title = "Vault", section = "crafting", order = 5, build = BuildVault, refresh = function()
	ns.Bank.AskFresh() -- only when someone looks is the guild asked for a fresher reading
	DrawVault()
end })
ns.Hub.AddTab({ key = "bankstock", title = "Item List", section = "crafting", order = 6, build = BuildStock, refresh = function()
	ns.Bank.AskFresh()
	DrawStock()
end })
ns.Hub.AddTab({ key = "bankrequests", title = "Bank Requests", was = "Requests", section = "crafting", order = 7, build = Build, refresh = Draw,
	tick = function() if list and (ns.Uptime() % 20) < 1 then Draw() end end,
	badge = function()
		local waiting = ns.Bank.Waiting()
		return waiting > 0 and waiting or nil
	end })
ns.Listen("BANKREQUESTS_CHANGED", function(id, what)
	if what == "new" and list then
		local shown, fresh = Selected(), ns.Bank.Get(id)
		if fresh and (not shown or not ns.Bank.IsOpen(shown)) then list.selected = id end
	end
	ns.Hub.Refresh("bankrequests")
end)
for _, signal in ipairs({ "BANK_CHANGED", "BANK_READ", "ARTISANS_CHANGED" }) do -- the last : item names arrived
	ns.Listen(signal, function()
		ns.Hub.Refresh("bank")
		ns.Hub.Refresh("bankstock")
		ns.Hub.Refresh("bankrequests")
	end)
end
for _, signal in ipairs({ "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("bankrequests") end)
end
