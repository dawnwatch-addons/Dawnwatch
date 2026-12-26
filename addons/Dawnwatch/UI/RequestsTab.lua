-- Dawnwatch: the Requests page (Crafting section). Open requests on the left ; on the right the selected one,
-- with who can make it and who said they will, and below it the box to ask for something.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local C = Kit.C

local page, list, title, meta, words, takes, makers, taken, primary, second, whisper
local item, amount, target, mats, note, ask
local wantedRecipe = 0    -- the recipe number behind the text in the item box, when it came from Artisans

local function Row(row)
	row.what = Kit.Text(row, 12, "text")
	row.what:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.what:SetWidth(250)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.age:SetWidth(80)
	row.who = Kit.Text(row, 10, "dim")
	row.who:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.who:SetWidth(200)
	row.state = Kit.Text(row, 10, "gold", "RIGHT")
	row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -21)
	row.state:SetWidth(132)
end

local function StateOf(request)
	if request.status == "D" then return "done", "off" end
	if request.status == "X" then return "cancelled", "off" end
	if not ns.Requests.IsOpen(request) then return "lapsed", "off" end
	local takers = ns.Requests.Takers(request)
	if #takers > 0 then return "taken by " .. U.FirstName(takers[1]), "good" end
	if request.target == ns.Me() then return "asked of you", "goldHi" end
	if not ns.Requests.IsMine(request) and ns.Requests.CanMake(request) then return "you can make this", "goldHi" end
	return "open", "gold"
end

local function Fill(row, entry)
	local request, now = entry.request, ns.Now()
	row.what:SetText(ns.Requests.Title(request))
	row.age:SetText(U.Ago(now - request.created))
	row.who:SetText(request.owner .. (request.target ~= "" and ("  for " .. request.target) or ""))
	local text, colour = StateOf(request)
	row.state:SetText(text)
	Kit.Colour(row.state, colour)
	Kit.Colour(row.what, ns.Requests.IsOpen(request) and "text" or "off")
end

local function Selected()
	local picked = list:Selected()
	return picked and ns.Requests.Get(picked.key) or nil
end

local function Draw()
	local items = {}
	for _, request in ipairs(ns.Requests.List(true)) do items[#items + 1] = { key = request.id, request = request } end
	list:SetItems(items, ns.Guild() and "Nobody is asking for anything.\n\nNeed something made? Ask below, of one crafter or of the whole guild." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end

	local request = Selected()
	local shown = request ~= nil
	for _, widget in ipairs({ meta, words, takes, makers, taken }) do widget:SetShown(shown) end
	if not request then
		title:SetText("Pick a request")
		primary:Hide()
		second:Hide()
		whisper:Hide()
	else
		local mine, open = ns.Requests.IsMine(request), ns.Requests.IsOpen(request)
		title:SetText(ns.Requests.Title(request))
		meta:SetText("Asked by " .. request.owner .. " " .. U.Since(ns.Now() - request.created) .. ", of "
			.. (request.target == "" and "anyone who can make it" or (request.target == ns.Me() and "you" or request.target)) .. ".")
		local said = {}
		if ns.Requests.MATS[request.mats] ~= "" then said[#said + 1] = ns.Requests.MATS[request.mats] .. "." end
		if request.note ~= "" then said[#said + 1] = "\"" .. request.note .. "\"" end
		words:SetText(table.concat(said, "  "))
		local crafters, entry = ns.Requests.Makers(request)
		local needs = entry and ns.Artisans.MatsText(entry) or ""
		takes:SetText(needs ~= "" and ("One takes: " .. needs) or "")
		local names = {}
		for index, maker in ipairs(crafters) do
			if index > 6 then
				names[#names + 1] = "and " .. (#crafters - 6) .. " more"
				break
			end
			names[#names + 1] = maker.name .. (maker.online and "" or " (offline)")
		end
		makers:SetText(#names > 0 and ("Can make it: " .. table.concat(names, ", ")) or "No crafter with this recipe is known to Dawnwatch yet.")
		local takers = ns.Requests.Takers(request)
		local state = StateOf(request)
		taken:SetText(open and (#takers > 0 and ("Being made by " .. table.concat(takers, ", ") .. ".") or "Nobody has taken it yet.") or ("This request is " .. state .. "."))
		Kit.Colour(taken, #takers > 0 and open and "good" or "dim")

		primary:SetShown(open)
		second:SetShown(open and mine)
		whisper:SetShown(not mine)
		if mine then
			primary:SetLabel("Mark Done")
			primary:SetStyle("gold")
		else
			local taking = ns.Requests.AmTaking(request)
			primary:SetLabel(taking and "Drop It" or "I'll Make It")
			primary:SetStyle(taking and "plain" or "gold")
			whisper:SetOn(ns.Roster.IsOnline(request.owner))
		end
	end
	ask:SetOn(ns.Guild() ~= nil)
end

local function Ask()
	local typed = item:GetText()
	local id, why = ns.Requests.Ask({ item = typed, amount = amount:GetText(), recipe = wantedRecipe, mats = mats:Get(),
		target = target:GetText(), note = note:GetText() })
	if not id then return ns.Print(why) end
	item:SetText("")
	note:SetText("")
	target:SetText("")
	amount:SetText("1")
	wantedRecipe = 0
	list:Select(id)
	Draw()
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
	words = Line(12, "text", -50, 30)
	takes = Line(11, "dim", -82, 28)
	makers = Line(11, "dim", -112, 28)
	taken = Line(12, "good", -144)

	primary = Kit.Button(right, "I'll Make It", 130, 26, "gold")
	primary:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -166)
	primary:SetScript("OnClick", function()
		local request = Selected()
		if not request then return end
		local ok, why
		if ns.Requests.IsMine(request) then
			ok, why = ns.Requests.Done(request.id)
		else
			ok, why = ns.Requests.Take(request.id, not ns.Requests.AmTaking(request))
		end
		if not ok then ns.Print(why) end
	end)
	second = Kit.Button(right, "Cancel Request", 130, 26, "plain")
	second:SetPoint("LEFT", primary, "RIGHT", 6, 0)
	second:SetScript("OnClick", function()
		local request = Selected()
		if not request then return end
		local ok, why = ns.Requests.Cancel(request.id)
		if not ok then ns.Print(why) end
	end)
	whisper = Kit.Button(right, "Whisper", 100, 26, "plain")
	whisper:SetPoint("LEFT", primary, "RIGHT", 6, 0)
	whisper:SetScript("OnClick", function()
		local request = Selected()
		if request then ns.Roster.Whisper(request.owner, "About your request for " .. ns.Requests.Title(request) .. ": ") end
	end)
	Kit.Tip(whisper, "Draft a whisper", "Opens the chat box with a whisper to whoever asked. Nothing is sent until you press Enter.")

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -204)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Ask for something")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -216)
	item = Kit.Edit(right, inner - 66, 22, "request-item", "what you would like made", 48)
	item:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -234)
	item.dwOnChange = function(_, typed)
		if typed then wantedRecipe = 0 end -- typed over : no longer the recipe picked in Artisans
	end
	amount = Kit.Edit(right, 60, 22, "request-amount", "how many", 2)
	amount:SetPoint("LEFT", item, "RIGHT", 6, 0)
	amount:SetText("1")
	target = Kit.Edit(right, math.floor(inner / 2) - 3, 22, "request-target", "a crafter, or empty for anyone", 40)
	target:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -262)
	mats = Kit.Choice(right, math.floor(inner / 2) - 3, { { "-", "Materials: not said" }, { "B", "I bring the materials" }, { "S", "Please supply them" } })
	mats:SetPoint("LEFT", target, "RIGHT", 6, 0)
	note = Kit.Edit(right, inner, 22, "request-note", "a word about it (optional)", 60)
	note:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -290)
	note.dwOnEnter = Ask
	ask = Kit.Button(right, "Ask the Guild", 140, 28, "gold")
	ask:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -322)
	ask:SetScript("OnClick", Ask)
	local hint = Kit.Text(right, 11, "dim")
	hint:SetPoint("TOPLEFT", ask, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(inner)
	hint:SetHeight(40)
	hint:SetWordWrap(true)
	hint:SetJustifyV("TOP")
	hint:SetText("A request stays three days. Crafters who can make it are told; with a crafter's name it is asked of them alone. Artisans has a Request button that fills this in for you.")
end

ns.Hub.AddTab({ key = "requests", title = "Crafting Requests", was = "Requests", section = "crafting", order = 3, build = Build, refresh = Draw,
	tick = function() if list and (ns.Uptime() % 20) < 1 then Draw() end end,
	badge = function()
		local waiting = ns.Requests.Waiting()
		return waiting > 0 and waiting or nil
	end })
ns.Listen("REQUESTS_CHANGED", function(id, what)
	if what == "new" and list then
		local shown, fresh = Selected(), ns.Requests.Get(id)
		if fresh and ns.Requests.Concerns(fresh) and (not shown or not ns.Requests.IsOpen(shown)) then list.selected = id end
	end
	ns.Hub.Refresh("requests")
end)
for _, signal in ipairs({ "ARTISANS_CHANGED", "ROSTER_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("requests") end)
end

-- From Artisans : ask for this recipe, of this crafter or of anyone.
ns.Listen("OPEN_REQUEST", function(wish)
	ns.Hub.Open("requests")
	item:SetText(wish.item or "")
	target:SetText(wish.target or "")
	wantedRecipe = tonumber(wish.recipe) or 0
	item:SetFocus()
end)
