-- Dawnwatch: the Paths & Promotions page (0.32.0), Members section. The guild's ranks from the lowest up, what each
-- means and how many hold it ; the player's own path : the next rank, what it asks and what is met ; and a request to
-- the officers for a review (Features\Paths.lua). It changes no rank : officers promote in the game.
--
-- 0.40.0 (the user : "when i click on a rank, it should show all the info for that rank", and no asking past the
-- rank above your own) : a click on a rank shows all of it on the right, what it means, who holds it, how it is
-- reached and where it leads, and where it stands for the player : their own (their path, what is met), a next rank
-- (what it asks of them, met or not), further along (the way there), below, or off their path. The request names
-- the rank asked for, and only a next rank can be asked for ; where a rank leads to two, the player picks one.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local page, list, right, title, tag, record, state, note, ask, withdraw, askIcon, hint

local STATE = { open = { "with the officers", "gold" }, promoted = { "promoted", "good" }, denied = { "not this time", "bad" },
	withdrawn = { "withdrawn", "off" }, expired = { "lapsed after two weeks", "off" } }

local MOST_NAMES = 24

-- The ranks, lowest first, with how many hold each and where each stands for the player.
local function Items()
	local ranks = ns.Paths.Ranks()
	local counts = {}
	for _, member in ipairs(ns.Roster.List()) do
		local position = ns.Paths.PositionOf(member.rank, ranks) or member.rankIndex
		if position then counts[position] = (counts[position] or 0) + 1 end
	end
	local progress = ns.Guild() and ns.Paths.Progress(ns.Me()) or nil
	local ready = {}
	for _, step in ipairs(progress and progress.steps or {}) do ready[step.position] = step.ready end
	local items = {}
	for position = (ranks.n or 0) - 1, 0, -1 do
		if ranks[position] then
			local name = ranks[position]
			items[#items + 1] = { key = position, name = name, count = counts[position] or 0,
				mine = progress ~= nil and position == progress.position, next = ready[position] ~= nil, ready = ready[position] == true,
				meaning = ns.Paths.Meaning(name) or "", steps = ns.Paths.StepsFrom(name, ranks) }
		end
	end
	return items
end

local function Asks(needs)
	local words = {}
	for index = 1, #needs do words[#words + 1] = ns.Paths.CRITERIA[needs:sub(index, index)].short end
	return #words > 0 and table.concat(words, ", ") or "the officers' choice"
end

-- "Ash Vale, Brann Oakheart and 3 more"
local function Names(members, most)
	local out = {}
	for index, member in ipairs(members) do
		if index > most then break end
		out[#out + 1] = member.name
	end
	local text = table.concat(out, ", ")
	if #members > most then text = text .. " and " .. (#members - most) .. " more" end
	return text
end

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.name:SetWidth(220)
	row.name:SetWordWrap(false)
	row.count = Kit.Text(row, 10, "dim", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.count:SetWidth(90)
	row.meaning = Kit.Text(row, 10, "dim")
	row.meaning:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.meaning:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.meaning:SetWordWrap(false)
	Kit.Tip(row, "Rank", function(self)
		local item = self.item
		if not item then return "" end
		local lines = { { item.name, "goldHi" } }
		if item.meaning ~= "" then lines[#lines + 1] = item.meaning end
		for _, step in ipairs(item.steps) do lines[#lines + 1] = { "Leads to " .. step.to .. ": " .. Asks(step.needs) .. ".", "gold" } end
		if #item.steps == 0 then lines[#lines + 1] = { "No step after it on the guild's paths.", "dim" } end
		lines[#lines + 1] = { "Click for everything about it.", "dim" }
		return lines
	end)
end

local function Fill(row, item)
	local mark = item.mine and "  (you)" or (item.next and (item.ready and "  (next: ready)" or "  (next)") or "")
	row.name:SetText(item.name .. mark)
	Kit.Colour(row.name, item.mine and "goldHi" or (item.ready and "good" or (item.next and "gold" or "text")))
	row.count:SetText(item.count == 1 and "1 member" or (item.count .. " members"))
	row.meaning:SetText(item.meaning ~= "" and item.meaning or (#item.steps > 0 and ("Leads to " .. item.steps[1].to .. ".") or ""))
end

-- Where the rank stands for the player, in a line, and its colour.
local function Tag(item, relation, route, progress)
	if not ns.Guild() then return "You are not in a guild.", "dim" end
	if not progress then return "Your place in the roster has not loaded yet.", "dim" end
	if relation == "mine" then return "You are " .. item.name .. ".", "goldHi" end
	if relation == "next" then
		local count = #progress.steps
		local words = count > 1 and ("One of your " .. count .. " next ranks: you choose which to ask for.") or "Your next rank."
		if item.ready then return words .. " You meet everything it asks.", "good" end
		return words, "gold"
	end
	if relation == "later" then return (#route == 2 and "Two ranks" or (#route .. " ranks")) .. " up your path: " .. route[1] .. " comes first.", "text" end
	if relation == "below" then return "Below your rank.", "dim" end
	if relation == "appointed" then return "Appointed by the guild's leaders: no step on the paths leads here.", "dim" end
	return "Not on your path: " .. progress.rank .. " does not lead here.", "dim"
end

-- Everything about the rank clicked, as the record's lines.
local function Detail(item, relation, route, progress)
	local items, Head, Line = Kit.RecordWriter(record)
	if item.meaning ~= "" then
		Line(item.meaning, "text")
	else
		Line("No words for this rank yet: officers write them on Paths Setup.", "dim")
	end
	if relation == "mine" and (progress.starterPatrols or 0) > 0 then Line("Approved starter patrols: " .. progress.starterPatrols, "text") end

	-- who holds it
	local holders = ns.Paths.Holders(item.name)
	Head("HELD BY " .. #holders)
	if #holders == 0 then
		Line("Nobody holds it now.", "dim")
	else
		Line(Names(holders, MOST_NAMES) .. ".", "text")
		local online = 0
		for _, member in ipairs(holders) do
			if member.online then online = online + 1 end
		end
		if online > 0 then Line(online .. " online now.", "good") end
	end

	-- the player's own rank : their path out of it, what each next rank asks and what is met
	if relation == "mine" then
		for _, step in ipairs(progress.steps) do
			Head(string.upper("To " .. step.to) .. (step.ready and "   - everything met" or (step.needs == "" and "   - the officers' choice" or "")), step.ready and "good" or "gold")
			for _, check in ipairs(step.checks) do Line(ns.Paths.CRITERIA[check.letter].name .. ": " .. check.text, "text", check.state) end
		end
		if #progress.steps == 0 then
			Line("Your rank has no step after it on the guild's paths: what comes next is the leaders' choice.", "dim")
		elseif #progress.steps > 1 then
			local names = {}
			for _, step in ipairs(progress.steps) do names[#names + 1] = step.to end
			Line(item.name .. " leads to " .. ns.Paths.Either(names) .. ": click the one you want, then ask for it.", "gold")
		end
		return items
	end

	-- a next rank : what it asks of the player, met or not
	if relation == "next" then
		for _, step in ipairs(progress.steps) do
			if step.position == item.key then
				Head("WHAT IT ASKS OF YOU" .. (step.ready and "   - everything met" or ""), step.ready and "good" or "gold")
				for _, check in ipairs(step.checks) do Line(ns.Paths.CRITERIA[check.letter].name .. ": " .. check.text, "text", check.state) end
				if step.needs == "" then Line("Nothing set: it is the officers' choice.", "dim") end
			end
		end
	elseif relation == "later" then
		Head("YOUR WAY THERE")
		Line(progress.rank .. " > " .. table.concat(route, " > "), "text")
		Line("You can ask only for the next rank on your path: " .. route[1] .. " first.", "dim")
	end

	-- how it is reached, for anyone
	if relation ~= "next" then
		Head("HOW TO GET THERE")
		local into = ns.Paths.StepsInto(item.name)
		for _, step in ipairs(into) do Line("From " .. step.from .. ": " .. Asks(step.needs) .. ".", "text") end
		if #into == 0 then Line("No step on the guild's paths leads here: the guild's leaders appoint it.", "dim") end
	end

	-- where it leads
	Head("WHERE IT LEADS")
	for _, step in ipairs(item.steps) do Line("To " .. step.to .. ": " .. Asks(step.needs) .. ".", "text") end
	if #item.steps == 0 then Line("No step after it on the guild's paths: what comes next is the leaders' choice.", "dim") end

	-- officers : who asked for it, and who meets everything it asks
	if ns.Officers.Am() then
		local asked, ready = {}, {}
		for _, request in ipairs(ns.Paths.requests:List()) do
			local to = ns.Paths.StateOf(request) == "open" and ns.Roster.Get(request.owner) and ns.Paths.Asked(request)
			if to and U.Fold(to) == U.Fold(item.name) then asked[#asked + 1] = { name = request.owner } end
		end
		for _, step in ipairs(ns.Paths.StepsInto(item.name)) do
			for _, member in ipairs(ns.Paths.Holders(step.from)) do
				local theirs = ns.Paths.Progress(member.name)
				for _, path in ipairs(theirs and theirs.steps or {}) do
					if path.position == item.key and path.ready then ready[#ready + 1] = member end
				end
			end
		end
		if #asked > 0 or #ready > 0 then
			Head("FOR OFFICERS")
			if #asked > 0 then Line("Asked for it: " .. Names(asked, MOST_NAMES) .. ".", "gold") end
			if #ready > 0 then Line("Meet everything it asks: " .. Names(ready, MOST_NAMES) .. ".", "good") end
			Line("Promote them on the Promotions page (Officers).", "dim")
		end
	end
	return items
end

local function Draw()
	if not list then return end
	local items = Items()
	list:SetItems(items, ns.Guild() and "The guild's ranks show once its roster has loaded." or "You are not in a guild.")
	-- the rank shown : the one clicked, else the player's own
	local item = list:Selected()
	if not item then
		for _, one in ipairs(items) do
			if one.mine then item = one end
		end
		if item then list:Select(item.key) end
	end

	local progress = ns.Guild() and ns.Paths.Progress(ns.Me()) or nil
	local relation, route
	if item then relation, route = ns.Paths.Relation(item.name) end
	if not item then
		title:SetText("Your path")
		tag:SetText(ns.Guild() and "Your place in the roster has not loaded yet." or "You are not in a guild.")
		Kit.Colour(tag, "dim")
		record:SetItems({}, "")
	else
		title:SetText(item.name)
		local words, colour = Tag(item, relation, route, progress)
		tag:SetText(words)
		Kit.Colour(tag, colour)
		if record.dwFor ~= item.key then record.offset, record.dwFor = 0, item.key end
		record:SetItems(progress and Detail(item, relation, route, progress) or {}, "")
	end

	-- the request : for the rank shown when it is a next one ; for the player's own when it leads to one only
	local askFor
	if relation == "next" then
		askFor = item.name
	elseif relation == "mine" and progress and #progress.steps == 1 then
		askFor = progress.steps[1].to
	end
	local can, why
	if askFor or (item and relation ~= "mine") then
		can, why = ns.Paths.CanAsk(askFor or item.name)
	else
		-- the player's own rank leading to two or more (or to none), or nothing to show : why not, never a yes
		can, why = ns.Paths.CanAsk(nil)
		if can then can, why = false, "Click the rank you want to ask for." end
	end
	ask.dwTo = askFor
	ask:SetLabel(askFor and ("Ask for " .. askFor) or ((item and relation ~= "mine") and ("Ask for " .. item.name) or "Ask for a Promotion"))
	local mine = ns.Paths.MyRequest()
	local key, verdict
	if mine then key, verdict = ns.Paths.StateOf(mine) end
	local wanted = mine and (ns.Paths.Asked(mine) or "a review")
	if mine and key == "open" then
		state:SetText("Your request for " .. wanted .. " is " .. STATE[key][1] .. ", sent " .. U.Ago(ns.Now() - mine.created) .. " ago."
			.. (mine.note ~= "" and (" You wrote: \"" .. mine.note .. "\"") or ""))
	elseif mine and key ~= "withdrawn" and ns.Now() - mine.created < 30 * 86400 then
		local by = verdict and (" (" .. verdict.who .. (verdict.word ~= "" and (": \"" .. verdict.word .. "\"") or "") .. ")") or ""
		state:SetText("Your last request, for " .. wanted .. ": " .. STATE[key][1] .. by .. "." .. (can and "" or (" " .. (why or ""))))
	else
		state:SetText(can and ("When you are ready for " .. askFor .. ", tell the officers: they look at your path and answer here.") or (why or ""))
	end
	Kit.Colour(state, mine and key and STATE[key] and STATE[key][2] or (can and "text" or "dim"))
	local open = mine and key == "open"
	ask:SetShown(not open)
	ask:SetOn(can and true or false)
	ask.dwWhy = not can and why or nil
	askIcon:SetShown(not open)
	note:SetShown(not open and can and true or false)
	withdraw:SetShown(open and true or false)
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 330, height, 40, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = function() Draw() end

	right = Kit.Panel(page, C.panel)
	right:SetSize(width - 338, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 338, 0)
	ns.Hub.Grow(list, page, 0, 0, 330, height, false, true)
	ns.Hub.Grow(right, page, 338, 0, width - 338, height, true, true)
	local inner = width - 338 - 20
	local icon = Kit.Icon(right, 28)
	icon:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -10)
	icon:SetIcon(Kit.GAME_ICON.paths)
	title = Kit.Text(right, 16, "goldHi")
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	title:SetPoint("RIGHT", right, "RIGHT", -46, 0)
	title:SetWordWrap(false)
	tag = Kit.Text(right, 12, "text")
	tag:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -32)
	tag:SetPoint("RIGHT", right, "RIGHT", -46, 0)
	tag:SetWordWrap(false)

	-- everything about the rank clicked, between the top lines and the request
	record = Kit.Record(right, inner, height - 54 - 156)
	Kit.Stretch(record, right, 8, 54, 8, 156)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 150)
	rule:SetPoint("RIGHT", right, "RIGHT", -10, 0)
	rule:SetHeight(1)
	Kit.Paint(rule, C.goldDim)
	local head = Kit.Heading(right, "Ask the officers")
	head:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 132)
	state = Kit.Text(right, 12, "text")
	state:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 92)
	state:SetWidth(inner)
	state:SetHeight(36)
	state:SetWordWrap(true)
	state:SetJustifyV("TOP")
	note = Kit.Edit(right, inner, 22, "paths-note", "a word for the officers (optional)", 80)
	note:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 64)
	askIcon = Kit.Icon(right, 26)
	askIcon:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 32)
	askIcon:SetIcon(Kit.GAME_ICON.notify)
	ask = Kit.Button(right, "Ask for a Promotion", 210, 26, "gold")
	ask:SetPoint("LEFT", askIcon, "RIGHT", 6, 0)
	ask:SetScript("OnClick", function()
		local id, why = ns.Paths.Ask(note:GetText(), ask.dwTo)
		if not id then return ns.Print(why) end
		note:SetText("")
		ns.Print("Sent: the officers see your request for " .. (ask.dwTo or "a promotion") .. " on their Promotions page.")
		Draw()
	end)
	Kit.Tip(ask, "Ask the officers", function()
		return (ask.dwWhy and (ask.dwWhy .. " ") or "") .. "Asks the guild's officers to look at your path to that rank: only your next rank can be asked for. "
			.. "One request at a time; it stays two weeks. It changes no rank: an officer promotes you in the game."
	end)
	withdraw = Kit.Button(right, "Withdraw Request", 140, 26, "plain")
	withdraw:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 32)
	withdraw:SetScript("OnClick", function()
		local ok, why = ns.Paths.Withdraw()
		if not ok then ns.Print(why) end
	end)
	hint = Kit.Text(right, 10, "dim")
	hint:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	hint:SetWidth(inner)
	hint:SetText("Click a rank for everything about it. Officers set the paths on Paths Setup.")
end

ns.Hub.AddTab({ key = "paths", title = "Paths & Promotions", section = "guild", order = 10, build = Build, refresh = Draw,
	about = "The guild's ranks: click one for what it means, who holds it, how to reach it and where it leads; how far along you are; asking the officers for your next rank.",
	tick = function() if list and (ns.Uptime() % 30) < 1 then Draw() end end })
ns.Listen("PATHS_CHANGED", function() ns.Hub.Refresh("paths") end)
ns.Listen("PATROLS_CHANGED", function() ns.Hub.Refresh("paths"); ns.Hub.Refresh("promotions") end)
for _, signal in ipairs({ "OFFICERS_CHANGED", "PROFILE_HEARD", "PROFILE_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("paths") end)
end
