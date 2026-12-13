-- Dawnwatch: the guild bank. What is in it, and asking for something out of it.
--
-- Stock. The game hands out the bank's slots only while the player stands at a vault with the bank open, and a
-- tab's slots only after that tab was asked for. So : when the bank opens, each tab the player may view is
-- asked for, one after another, and what arrives is read as "item, how many" per tab. A tab counts as read only
-- when the game answered for it during this visit ; one it did not answer for looks empty, and is left as it was.
--
-- Sharing it. Whoever reads a tab tells the guild (item numbers and counts, a few short messages a tab), after
-- the slots have been still a while. Every client keeps, per tab, the newest reading it heard, with who read it
-- and when. Someone opening the Bank page says how fresh their copy of each tab is ; a client holding a newer one
-- answers after a short random wait, unless somebody else already did. Names are not sent : each client asks
-- its own game for the name of an item number.
--
-- A reading is one guildmate's word, like everything on the guild channel : anyone in the guild may send one.
-- It decides nothing ; taking something out is still done at the vault, by someone the guild lets.
--
-- Requests. A ledger (Features\Ledger.lua) : a member asks for an item ; officers answer "I'll get it", "sent"
-- or "no" ; the asker marks it received or withdraws it.
--
-- 0.20.0 (the user: "make it show the actual items in the bank in an interface, and give the ability to request
-- items just like kinfolk, and also it should import the data from kinfolk such as requests") :
--   * Each tab is kept slot by slot as well (slots[slot] = { i = item, c = count }), and told so (`BV`) : the Vault
--     page shows it as the game's own bank window places it. The summary (`BS`) is still told, for a Dawnwatch
--     older than 0.20.0 ; a tab heard only as a summary is shown with its items packed, its order unknown.
--   * KinFolk's reading of the bank (Features\Bridges.lua) is used, on this computer only, where it is newer than
--     the guild's : tab by tab its layout, or, with nothing else known, its list. Its bank requests show beside
--     Dawnwatch's, to read (they are answered in KinFolk).
--   * As in KinFolk : a rank whose name says Banker answers requests as officers do ; a request from the vault asks
--     for no more than the bank holds, and a player has one open request an item.
local ADDON, ns = ...

local Config, U, P, Comms, Compat, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Bank = ns.Part("Bank")

local SLOTS, MAX_TABS = 98, 8
local QUERY_GAP = 0.3        -- between the game's answer for one tab and asking for the next
local QUERY_WAIT = 2.5       -- a tab not answered for within this is passed over
local SETTLE = 0.5           -- the slots are read this long after the game said they changed
local TELL_AFTER = 8         -- a changed tab is told to the guild after this long without another change
local FUTURE = 180           -- a reading dated further ahead than this is refused
local ANSWER_FLOOR = 60      -- the same tab is not sent again within this
local ASK_FLOOR = 120        -- the guild is not asked for fresher stock more often than this

local vault = { tabs = {} }  -- the guild's : tabs[n] = { name, rev, by, items = { [item number] = count } }
local open = false
local arrived = {}           -- [tab] = true : the game answered for it during this visit
local incoming = {}          -- sender .. ":" .. tab .. ":" .. rev -> { total, parts = {} }
local telling = {}           -- [tab] = true : waiting to be told
local sentAt = {}            -- [tab] = game time last sent
local answering = {}         -- [tab] = true : an answer to a query is planned
local lastAsk
Bank.lastRead = nil          -- { at, tabs = how many read, changed = how many differed, problem }
Bank.rejected = {}

local function Reject(reason)
	Bank.rejected[reason] = (Bank.rejected[reason] or 0) + 1
end

local Touch -- (below) : the tabs here changed

------------------------------------------------------------------------------------------------------------
-- The wire

P.Define("BS", {                                    -- one tab's stock, in parts
	{ "tab", P.Int(1, MAX_TABS), P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED },
	{ "part", P.Int(1, 20), P.REQUIRED }, { "total", P.Int(1, 20), P.REQUIRED },
	{ "name", P.Text(16) }, { "body", P.Body(220) },
})
P.Define("BQ", { { "have", P.Body(120) } })         -- how fresh the asker's copy of each tab is
P.Define("BV", {                                    -- one tab slot by slot, in parts (0.20.0)
	{ "tab", P.Int(1, MAX_TABS), P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED },
	{ "part", P.Int(1, 20), P.REQUIRED }, { "total", P.Int(1, 20), P.REQUIRED },
	{ "name", P.Text(16) }, { "body", P.Body(220) },
})

local function Hash(items)
	local numbers = {}
	for item, count in pairs(items) do numbers[#numbers + 1] = item * 1000 + count % 1000 end
	return U.Fingerprint(numbers)
end

-- A tab's layout as one text ("slot:item:count,...") ; nil when it is not known. A move in the vault changes it.
local function Layout(slots)
	if type(slots) ~= "table" then return nil end
	local parts = {}
	for slot = 1, SLOTS do
		local held = slots[slot]
		if held then parts[#parts + 1] = slot .. ":" .. held.i .. ":" .. held.c end
	end
	return table.concat(parts, ",")
end

-- "slot36:item36:count36" entries in as many bodies as it takes.
local function SlotBodies(slots, room)
	local bodies, current, size = {}, {}, 0
	for slot = 1, SLOTS do
		local held = slots[slot]
		if held then
			local entry = U.Base36(slot) .. ":" .. U.Base36(held.i) .. ":" .. U.Base36(held.c)
			if size + #entry + 1 > room and #current > 0 then
				bodies[#bodies + 1] = table.concat(current, ",")
				current, size = {}, 0
			end
			current[#current + 1] = entry
			size = size + #entry + 1
		end
	end
	bodies[#bodies + 1] = table.concat(current, ",")
	return bodies
end

local function ParseSlots(body, slots, items)
	for entry in body:gmatch("[^,]+") do
		local slot, item, count = entry:match("^(%w+):(%w+):(%w+)$")
		slot, item, count = slot and U.FromBase36(slot), item and U.FromBase36(item), count and U.FromBase36(count)
		if not slot or not item or not count or slot < 1 or slot > SLOTS or slots[slot] or item < 1 or count < 1 or count > 9999999 then return false end
		slots[slot] = { i = item, c = count }
		items[item] = (items[item] or 0) + count
	end
	return true
end

-- "item36:count36" entries in as many bodies as it takes.
local function Bodies(items, room)
	local ids = U.Keys(items)
	table.sort(ids)
	local bodies, current, size = {}, {}, 0
	for _, item in ipairs(ids) do
		local entry = U.Base36(item) .. ":" .. U.Base36(items[item])
		if size + #entry + 1 > room and #current > 0 then
			bodies[#bodies + 1] = table.concat(current, ",")
			current, size = {}, 0
		end
		current[#current + 1] = entry
		size = size + #entry + 1
	end
	bodies[#bodies + 1] = table.concat(current, ",")
	return bodies
end

local function Parse(body, into)
	for entry in body:gmatch("[^,]+") do
		local item, count = entry:match("^(%w+):(%w+)$")
		item, count = item and U.FromBase36(item), count and U.FromBase36(count)
		if not item or not count or item < 1 or count < 1 or count > 9999999 then return false end
		into[item] = count
	end
	return true
end

local function SendTab(tab, prio)
	local held = vault.tabs[tab]
	if not held then return false end
	-- slot by slot (0.20.0) ; then the summary, which a Dawnwatch before 0.20.0 reads
	if held.slots then
		local header = { tab = tab, rev = held.rev, part = 20, total = 20, name = held.name or "" }
		local bodies = SlotBodies(held.slots, math.min(220, P.Room("BV", header, "body")))
		if #bodies <= 20 then
			for part, body in ipairs(bodies) do
				Comms.Send("BV", { tab = tab, rev = held.rev, part = part, total = #bodies, name = held.name or "", body = body },
					{ prio = prio or 3, key = "BV:" .. tab .. ":" .. part })
			end
		end
	end
	local header = { tab = tab, rev = held.rev, part = 20, total = 20, name = held.name or "" }
	local bodies = Bodies(held.items, math.min(220, P.Room("BS", header, "body")))
	if #bodies > 20 then return false end
	for part, body in ipairs(bodies) do
		Comms.Send("BS", { tab = tab, rev = held.rev, part = part, total = #bodies, name = held.name or "", body = body },
			{ prio = prio or 3, key = "BS:" .. tab .. ":" .. part })
	end
	sentAt[tab] = ns.Uptime()
	return true
end

-- Someone tells a tab as fresh as this copy, or fresher : what was planned or queued here for it is not needed.
local function Heard(tab, rev)
	local held = vault.tabs[tab]
	if not held or held.rev <= rev then
		answering[tab] = nil
		Comms.Unsend("BS:" .. tab .. ":", true)
		Comms.Unsend("BV:" .. tab .. ":", true)
	end
end

-- The parts of one reading, gathered ; the whole list of bodies once every part is in, else nil.
local function Gather(key, data)
	local slot = incoming[key]
	if not slot or slot.total ~= data.total then
		slot = { total = data.total, parts = {}, at = ns.Uptime() }
		incoming[key] = slot
	end
	slot.parts[data.part] = data.body
	for part = 1, slot.total do
		if slot.parts[part] == nil then return nil end
	end
	incoming[key] = nil
	return slot.parts
end

Comms.On("BS", function(data, sender)
	if sender == ns.Me() then return end
	if data.rev > ns.Now() + FUTURE then return Reject("dated ahead") end
	Heard(data.tab, data.rev)
	local held = vault.tabs[data.tab]
	if held and held.rev == data.rev then return end -- the same reading's summary, after its slots
	if held and held.rev > data.rev then return Reject("not newer") end
	if data.part > data.total then return Reject("part out of range") end
	local parts = Gather(sender .. ":" .. data.tab .. ":" .. data.rev, data)
	if not parts then return end
	local items = {}
	for part = 1, #parts do
		if not Parse(parts[part], items) then return Reject("unreadable") end
	end
	if U.Count(items) > SLOTS then return Reject("more items than slots") end
	vault.tabs[data.tab] = { name = data.name, rev = data.rev, by = sender, items = items }
	telling[data.tab] = nil
	Touch()
	ns.Fire("BANK_CHANGED")
end)

-- A tab slot by slot (0.20.0). Taken over a summary of the same reading.
Comms.On("BV", function(data, sender)
	if sender == ns.Me() then return end
	if data.rev > ns.Now() + FUTURE then return Reject("dated ahead") end
	Heard(data.tab, data.rev)
	local held = vault.tabs[data.tab]
	if held and held.rev == data.rev and held.slots then return end
	if held and held.rev > data.rev then return Reject("not newer") end
	if data.part > data.total then return Reject("part out of range") end
	local parts = Gather("V:" .. sender .. ":" .. data.tab .. ":" .. data.rev, data)
	if not parts then return end
	local slots, items = {}, {}
	for part = 1, #parts do
		if not ParseSlots(parts[part], slots, items) then return Reject("unreadable") end
	end
	vault.tabs[data.tab] = { name = data.name, rev = data.rev, by = sender, items = items, slots = slots }
	telling[data.tab] = nil
	Touch()
	ns.Fire("BANK_CHANGED")
end)

-- How fresh this copy is, tab by tab (0 : not held).
local function Mine(tab)
	return vault.tabs[tab] and vault.tabs[tab].rev or 0
end

-- (0.24.1) An ask planned because a guildmate showed tabs newer than this copy : what they showed, and whether
-- another guildmate as far behind has asked meanwhile (the answer goes to the whole guild, so one ask is enough).
local behind -- { wanted = { [tab] = rev }, covered = false } or nil

local function Newer(theirs)
	for tab = 1, MAX_TABS do
		if (theirs[tab] or 0) > Mine(tab) then return true end
	end
	return false
end

-- Someone says how fresh their copy is : whoever holds a newer tab answers, unless another does first. And since
-- 0.24.1 the other way round : whoever sees the asker hold newer tabs than their own asks for them in turn.
Comms.On("BQ", function(data, sender)
	if sender == ns.Me() then return end
	local theirs, tab = {}, 0
	for rev in (data.have .. ","):gmatch("(%w*),") do
		tab = tab + 1
		theirs[tab] = U.FromBase36(rev) or 0
	end
	local now = ns.Uptime()
	for number, held in pairs(vault.tabs) do
		if held.rev > (theirs[number] or 0) and not answering[number] then
			-- (0.24.1) sent here less than a minute ago : the answer waits for the minute to pass, it is not dropped
			-- (an asker who logged in just after it went out would otherwise get nothing from the only holder online)
			local wait = ns.Random(1, 8)
			if sentAt[number] and now - sentAt[number] <= ANSWER_FLOOR then wait = wait + ANSWER_FLOOR - (now - sentAt[number]) end
			answering[number] = true
			ns.After(wait, function()
				if not answering[number] then return end
				answering[number] = nil
				SendTab(number, 3)
			end)
		end
	end
	if behind then
		-- someone no fresher than this copy, where it is behind, asked : their answer will do for this one too
		local covers = true
		for number, rev in pairs(behind.wanted) do
			if rev > Mine(number) and (theirs[number] or 0) > Mine(number) then covers = false end
		end
		if covers then behind.covered = true end
	elseif Newer(theirs) then
		local plan = { wanted = theirs, covered = false }
		behind = plan
		ns.After(ns.Random(Config.BANK_BEHIND_MIN, Config.BANK_BEHIND_MAX), function()
			if behind ~= plan then return end
			behind = nil
			if not plan.covered and Newer(plan.wanted) then Bank.AskFresh("behind") end
		end)
	end
end)

-- Ask the guild for stock fresher than this copy : when the player looks at the Bank pages ("page", at most every
-- two minutes) ; once after logging in ("hello") ; when a guildmate showed newer tabs ("behind").
function Bank.AskFresh(why)
	if not ns.Guild() then return false end
	local now = ns.Uptime()
	if lastAsk and now - lastAsk < (why == "behind" and Config.BANK_BEHIND_FLOOR or ASK_FLOOR) then return false end
	lastAsk = now
	local have = {}
	for tab = 1, MAX_TABS do have[tab] = vault.tabs[tab] and U.Base36(vault.tabs[tab].rev) or "" end
	Comms.Send("BQ", { have = table.concat(have, ",") }, { prio = 3, key = "BQ" })
	return true
end

------------------------------------------------------------------------------------------------------------
-- Reading the bank at the vault

local function ItemOf(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("|Hitem:(%d+)")), link:match("|h%[(.-)%]|h")
end

-- Read every tab asked for long enough ago. Returns a summary (also kept in Bank.lastRead).
function Bank.Read()
	local read = { at = ns.Now(), tabs = 0, changed = 0 }
	Bank.lastRead = read
	if not open then
		read.problem = "the guild bank is not open"
		return read
	end
	local count = tonumber(Plain(Try(GetNumGuildBankTabs))) or 0
	if count < 1 then
		read.problem = "the game showed no bank tabs"
		return read
	end
	local names = Store.db.itemNames
	for tab = 1, math.min(count, MAX_TABS) do
		local name, _, viewable = Try(GetGuildBankTabInfo, tab)
		name, viewable = Plain(name), Plain(viewable)
		if viewable and arrived[tab] then
			local items, slots, sound = {}, {}, true
			for slot = 1, SLOTS do
				local item, itemName = ItemOf(Plain(Try(GetGuildBankItemLink, tab, slot)))
				if item then
					local _, stack = Try(GetGuildBankItemInfo, tab, slot)
					stack = tonumber(Plain(stack))
					if stack == nil then
						sound = false -- a count the game hides : this tab is not a reading
						break
					end
					stack = math.max(1, math.floor(stack))
					items[item] = (items[item] or 0) + stack
					slots[slot] = { i = item, c = stack }
					if itemName and itemName ~= "" then names[item] = U.Clean(itemName, 48) end
				end
			end
			if sound then
				read.tabs = read.tabs + 1
				local held = vault.tabs[tab]
				local label = type(name) == "string" and U.Clean(name, 16) or ("Tab " .. tab)
				-- changed : other items or counts, or the same ones moved (the Vault page shows where they lie)
				if not held or Hash(held.items) ~= Hash(items) or U.Count(held.items) ~= U.Count(items) or Layout(held.slots) ~= Layout(slots) then
					vault.tabs[tab] = { name = label, rev = Store.NextRev("vault"), by = ns.Me(), items = items, slots = slots }
					read.changed = read.changed + 1
					telling[tab] = ns.Uptime()
				elseif held.name ~= label then
					held.name = label
				end
			end
		end
	end
	Touch()
	if read.changed > 0 then
		ns.Fire("BANK_CHANGED")
		ns.After(TELL_AFTER, function()
			local at = ns.Uptime()
			for tab, since in pairs(telling) do
				if at - since >= TELL_AFTER - 0.1 then
					telling[tab] = nil
					if vault.tabs[tab] and vault.tabs[tab].by == ns.Me() then SendTab(tab, 3) end
				end
			end
		end)
	end
	ns.Fire("BANK_READ", read)
	return read
end

local planned = false
local function ReadSoon()
	if planned then return end
	planned = true
	ns.After(SETTLE, function()
		planned = false
		Bank.Read()
	end)
end

-- The tabs are asked for one after another : the game answers a tab with "the slots changed", and that answer
-- is what makes the tab count as read. A tab the game does not answer for within QUERY_WAIT is passed over.
local queue, waitingFor, waitToken = {}, nil, nil

local function NextTab()
	waitingFor = nil
	if not open then return end
	local tab = table.remove(queue, 1)
	if not tab then return end
	local token = {}
	waitingFor, waitToken = tab, token
	Try(QueryGuildBankTab, tab)
	ns.After(QUERY_WAIT, function()
		if waitToken == token then NextTab() end
	end)
end

local function SlotsChanged()
	if not open then return end
	if waitingFor then
		arrived[waitingFor] = true
		waitingFor, waitToken = nil, nil
		ns.After(QUERY_GAP, NextTab)
	end
	ReadSoon()
end

local function Opened()
	open, arrived, queue = true, {}, {}
	local count = tonumber(Plain(Try(GetNumGuildBankTabs))) or 0
	for tab = 1, math.min(count, MAX_TABS) do
		local _, _, viewable = Try(GetGuildBankTabInfo, tab)
		if Plain(viewable) then queue[#queue + 1] = tab end
	end
	NextTab()
end

function Bank.AtVault() return open end

-- (0.24.1) How much of the bank this character holds : the tabs, and the newest reading's date (0 : none). /dw diag.
function Bank.Held()
	local tabs, newest = 0, 0
	for _, held in pairs(vault.tabs) do
		tabs = tabs + 1
		newest = math.max(newest, held.rev)
	end
	return tabs, newest
end

------------------------------------------------------------------------------------------------------------
-- Looking at the stock

local KIN_LIST = MAX_TABS + 1   -- where KinFolk's list stands, when nothing else is known of the bank
local shownCache, shownKin

function Touch() shownCache = nil end

local function Kin()
	if not (ns.Bridges and ns.Bridges.KinFolkBank) then return nil end
	local ok, bank = pcall(ns.Bridges.KinFolkBank)
	return ok and type(bank) == "table" and bank or nil
end

-- The tabs as best known here : the guild's reading (vault.tabs), or KinFolk's where it is newer ; with nothing
-- else, KinFolk's list as one more tab. [tab] = { name, rev, by, items, slots (or nil), kinfolk = true or nil }.
-- Worked out again only after the bank changed here (Touch) or KinFolk's reading was read again.
local function Shown()
	local kin = Kin()
	if shownCache and shownKin == kin then return shownCache end
	shownKin = kin
	local out = {}
	shownCache = out
	for tab = 1, MAX_TABS do out[tab] = vault.tabs[tab] end
	local layout = kin and kin.layout
	if layout then
		for tab, theirs in pairs(layout.tabs) do
			local ours = out[tab]
			if not ours or ours.rev < layout.at then
				local slots = {}
				for slot, held in pairs(theirs.slots) do slots[slot] = { i = held.item, c = held.count, link = held.link } end
				out[tab] = { name = theirs.name ~= "" and theirs.name or (ours and ours.name) or "", rev = layout.at, by = layout.by, items = theirs.items, slots = slots, kinfolk = true }
			end
		end
	end
	if not next(out) and kin and kin.stock then
		out[KIN_LIST] = { name = "KinFolk's list", rev = kin.stock.at, by = kin.stock.by, items = kin.stock.items, kinfolk = true, list = true }
	end
	return out
end

function Bank.ItemName(item)
	local names = Store.db and Store.db.itemNames
	local known = Compat.ItemName(item) or (names and names[item])
	if known then return known end
	local kin = Kin()
	return (kin and kin.stock and kin.stock.names[item]) or ("item " .. item)
end

-- The tab numbers known, in order.
function Bank.TabNumbers()
	local out = {}
	local shown = Shown()
	for tab = 1, KIN_LIST do
		if shown[tab] then out[#out + 1] = tab end
	end
	return out
end

-- One tab to show : { tab, name, by, rev, kinfolk, list, ordered, used, slots = { [slot] = { item, count, link } } }.
-- ordered : the slots are where the vault has them ; else (a summary only) the items are packed in by name.
function Bank.View(tab)
	local held = Shown()[tab]
	if not held then return nil end
	local view = { tab = tab, name = held.name ~= "" and held.name or ("Tab " .. tab), by = held.by, rev = held.rev, kinfolk = held.kinfolk, list = held.list, slots = {}, used = 0 }
	if held.slots then
		view.ordered = true
		for slot, one in pairs(held.slots) do
			view.slots[slot] = { item = one.i, count = one.c, link = one.link }
			view.used = view.used + 1
		end
	else
		local ids = U.Keys(held.items)
		local names = {}
		for _, item in ipairs(ids) do names[item] = Bank.ItemName(item) end
		table.sort(ids, function(a, b)
			if names[a] ~= names[b] then return names[a] < names[b] end
			return a < b
		end)
		for index, item in ipairs(ids) do
			if index > SLOTS then break end
			view.slots[index] = { item = item, count = held.items[item] }
			view.used = index
		end
	end
	return view
end

-- Every item, summed over the tabs : { { id, name, count, tabs = "Tab 1, Tab 3" }, ... } by name. text narrows it.
function Bank.Stock(text)
	text = U.Trim(text or "")
	local byItem, out = {}, {}
	local shown = Shown()
	for tab = 1, KIN_LIST do
		local held = shown[tab]
		if held then
			for item, count in pairs(held.items) do
				local entry = byItem[item]
				if not entry then
					entry = { id = item, name = Bank.ItemName(item), count = 0, where = {} }
					byItem[item] = entry
					if text == "" or U.Contains(entry.name, text) then out[#out + 1] = entry end
				end
				entry.count = entry.count + count
				entry.where[#entry.where + 1] = held.name ~= "" and held.name or ("Tab " .. tab)
			end
		end
	end
	for _, entry in ipairs(out) do entry.tabs = table.concat(entry.where, ", ") end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return out
end

function Bank.CountOf(item)
	local count = 0
	for _, held in pairs(Shown()) do count = count + (held.items[item] or 0) end
	return count
end

-- The tabs held : { { tab, name, by, rev, kinds, kinfolk }, ... } ; and the oldest and newest reading among them.
function Bank.Tabs()
	local out, oldest, newest = {}, nil, nil
	local shown = Shown()
	for tab = 1, KIN_LIST do
		local held = shown[tab]
		if held then
			out[#out + 1] = { tab = tab, name = held.name, by = held.by, rev = held.rev, kinds = U.Count(held.items), kinfolk = held.kinfolk }
			oldest = oldest and math.min(oldest, held.rev) or held.rev
			newest = newest and math.max(newest, held.rev) or held.rev
		end
	end
	return out, oldest, newest
end

------------------------------------------------------------------------------------------------------------
-- Requests

Bank.VERDICTS = { A = "will get it", S = "sent it", N = "said no" }

-- Who answers bank requests : officers, and (0.20.0, as KinFolk counts its bankers) a rank whose name says Banker.
function Bank.MayAnswer(name)
	if not name or name == "" then return false end
	if ns.Officers.IsOfficer(name) then return true end
	local member = ns.Roster.Get(name)
	local rank = member and member.rank
	return type(rank) == "string" and rank:lower():find("banker", 1, true) ~= nil
end

function Bank.AmBanker()
	return Bank.MayAnswer(ns.Me())
end

local book = ns.Ledger.New({
	name = "bankrequests", kind = "BW", scope = "K",
	fields = {
		{ "item", P.Text(48), P.REQUIRED },
		{ "amount", P.Int(1, 9999, 1) },
		{ "itemId", P.Int(0, 99999999, 0) },   -- the item's number when it was picked from the stock, else 0
		{ "note", P.Text(60) },
	},
	closed = { "D", "X" },                     -- received, withdrawn
	life = 7 * 24 * 3600, keep = 24 * 3600, maxOwn = 5,
	answer = {
		kind = "BA",
		fields = { { "verdict", P.Enum(nil, "A", "S", "N"), P.REQUIRED }, { "word", P.Text(40) } },
		accept = function(sender) return Bank.MayAnswer(sender), "not an officer" end,
	},
})
Bank.book = book

function Bank.Get(id) return book:Get(id) end
function Bank.IsMine(request) return book:IsMine(request) end
function Bank.IsOpen(request) return book:IsOpen(request) end
function Bank.Requests(withClosed) return book:List(nil, withClosed) end

function Bank.Title(request)
	return (request.amount > 1 and (request.amount .. " ") or "") .. request.item
end

-- What the officers and bankers said, newest first : { { who, verdict, word, rev }, ... }. Only their words count.
function Bank.Replies(request)
	local out = {}
	for _, answer in ipairs(book:Answers(request)) do
		if Bank.MayAnswer(answer.who) and Bank.VERDICTS[answer.verdict] then out[#out + 1] = answer end
	end
	table.sort(out, function(a, b)
		if a.rev ~= b.rev then return a.rev > b.rev end
		return a.who < b.who
	end)
	return out
end

-- "open", "taken", "sent", "refused" (the newest officer's word), or "received" / "withdrawn" / "lapsed".
function Bank.StateOf(request)
	if request.status == "D" then return "received" end
	if request.status == "X" then return "withdrawn" end
	if not book:IsOpen(request) then return "lapsed" end
	local last = Bank.Replies(request)[1]
	if not last then return "open" end
	return ({ A = "taken", S = "sent", N = "refused" })[last.verdict], last
end

-- Ask. wish = { item, amount, itemId, note }. Returns the request's id, or nil and why. As in KinFolk (0.20.0) : an
-- item the bank is known to hold is asked for no more than it holds, and a player has one open request an item.
function Bank.Ask(wish)
	local item = U.Clean(wish.item or "", 48)
	if item == "" then return nil, "Say what you would like from the bank." end
	local itemId = math.max(0, math.floor(tonumber(wish.itemId) or 0))
	local amount = U.Clamp(math.floor(tonumber(wish.amount) or 1), 1, 9999)
	local held = itemId > 0 and Bank.CountOf(itemId) or 0
	if held > 0 and amount > held then return nil, "The bank holds " .. held .. " " .. item .. ": ask for that many at most." end
	for _, request in ipairs(book:List()) do
		if book:IsMine(request) and book:IsOpen(request) and ((itemId > 0 and request.itemId == itemId) or U.Fold(request.item) == U.Fold(item)) then
			return nil, "You already asked for " .. request.item .. ". Withdraw that request to ask again."
		end
	end
	return book:Create({ item = item, amount = amount, itemId = itemId, note = U.Clean(wish.note or "", 60) })
end

-- An officer's or banker's word on a request : "A" I'll get it, "S" sent, "N" no.
function Bank.Reply(id, verdict, word)
	if not Bank.AmBanker() then return false, "Only officers and bankers answer bank requests." end
	if not Bank.VERDICTS[verdict] then return false, "That is not an answer." end
	return book:Answer(id, { verdict = verdict, word = U.Clean(word or "", 40) })
end

function Bank.Received(id) return book:Close(id, "D") end
function Bank.Withdraw(id) return book:Close(id, "X") end

-- KinFolk's bank requests (0.20.0), as KinFolk on this computer last heard them : the open ones, and those closed
-- within a day. { { id, by, item, itemId, amount, reason, state, at, decided, decider, note }, ... } ; state is
-- KinFolk's own (waiting, approved, declined, given, cancelled). To read : they are answered in KinFolk.
Bank.KIN_STATES = { waiting = "waiting in KinFolk", approved = "approved in KinFolk", declined = "declined in KinFolk",
	given = "given, in KinFolk", cancelled = "cancelled in KinFolk" }

function Bank.KinRequests()
	local kin, out, now = Kin(), {}, ns.Now()
	for _, request in ipairs(kin and kin.requests or {}) do
		local open = request.state == "waiting" or request.state == "approved"
		if open or now - (request.decided or request.at) < 86400 then out[#out + 1] = request end
	end
	return out
end

function Bank.KinRequest(id)
	for _, request in ipairs(Bank.KinRequests()) do
		if request.id == id then return request end
	end
	return nil
end

-- What waits for the player : for an officer or banker, open requests nobody has answered (KinFolk's waiting ones
-- too) ; for anyone, their own requests marked sent and not yet confirmed.
function Bank.Waiting()
	local count, banker = 0, Bank.AmBanker()
	for _, request in ipairs(book:List()) do
		local state = Bank.StateOf(request)
		if book:IsMine(request) then
			if state == "sent" then count = count + 1 end
		elseif banker and state == "open" then
			count = count + 1
		end
	end
	if banker then
		for _, request in ipairs(Bank.KinRequests()) do
			if request.state == "waiting" and request.by ~= ns.Me() then count = count + 1 end
		end
	end
	return count
end

-- (0.24.0) For an officer or banker : the guild's bank requests nobody has answered yet, KinFolk's waiting ones too.
-- 0 for everyone else. The bell's reminder at the guild vault and in a capital.
function Bank.ToAnswer()
	if not Bank.AmBanker() then return 0 end
	local count = 0
	for _, request in ipairs(book:List()) do
		if not book:IsMine(request) and Bank.StateOf(request) == "open" then count = count + 1 end
	end
	for _, request in ipairs(Bank.KinRequests()) do
		if request.state == "waiting" and request.by ~= ns.Me() then count = count + 1 end
	end
	return count
end

------------------------------------------------------------------------------------------------------------

function Bank.Init()
	if type(Store.db.itemNames) ~= "table" then Store.db.itemNames = {} end
	ns.OnEvent("GUILDBANKFRAME_OPENED", Opened)
	ns.OnEvent("GUILDBANKFRAME_CLOSED", function() open, waitingFor, waitToken = false, nil, nil end)
	ns.OnEvent("GUILDBANKBAGSLOTS_CHANGED", SlotsChanged)
	ns.Listen("BANKREQUESTS_NEW", function(id)
		local request = book:Get(id)
		if not request or book:IsMine(request) or not Store.Setting("bankNotice") or not Bank.AmBanker() then return end
		ns.Notify("asks", request.owner .. " asks the bank for " .. Bank.Title(request) .. ".  /dw bankrequests")
	end)
	ns.Listen("BANKREQUESTS_ANSWERED", function(id, who)
		local request = book:Get(id)
		local answer = request and request.answers[who]
		if not answer or not Bank.VERDICTS[answer.verdict] or not Bank.MayAnswer(who) then return end
		ns.Notify("asks", who .. " " .. Bank.VERDICTS[answer.verdict] .. ": your bank request for " .. Bank.Title(request)
			.. (answer.word ~= "" and (" (\"" .. answer.word .. "\")") or "") .. ".")
	end)
end

local function Bind()
	local guild = Store.Guild()
	vault = guild and Store.GuildPart("vault") or { tabs = {} }
	if type(vault.tabs) ~= "table" then vault.tabs = {} end
	-- what is loaded from disk is checked, and what is not sound is dropped
	for tab, held in pairs(vault.tabs) do
		local sound = type(tab) == "number" and tab >= 1 and tab <= MAX_TABS and type(held) == "table" and type(held.rev) == "number"
			and type(held.by) == "string" and type(held.items) == "table"
		if sound then
			for item, count in pairs(held.items) do
				if type(item) ~= "number" or type(count) ~= "number" or count < 1 then sound = false end
			end
		end
		if not sound then
			vault.tabs[tab] = nil
		else
			if type(held.name) ~= "string" then held.name = "" end
			-- the layout (0.20.0) : dropped when any of it is not sound ; the summary stays
			if held.slots ~= nil then
				local good = type(held.slots) == "table"
				for slot, one in pairs(good and held.slots or {}) do
					if type(slot) ~= "number" or slot < 1 or slot > SLOTS or type(one) ~= "table" or type(one.i) ~= "number" or type(one.c) ~= "number" or one.c < 1 then good = false end
				end
				if not good then held.slots = nil end
			end
		end
	end
	incoming, telling, answering, sentAt, lastAsk, behind = {}, {}, {}, {}, nil, nil
	Touch()
end

function Bank.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", function()
		Bind()
		ns.Fire("BANK_CHANGED")
	end)
	-- (0.24.1) once after logging in : the guild is asked for tabs fresher than this copy, so the bank reaches
	-- everyone and not only those who open the Vault page while a reader is online. The ask also shows how fresh
	-- this copy is : guildmates behind it ask in turn (the BQ handler above).
	ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX) + Config.BANK_HELLO, function() Bank.AskFresh("hello") end)
	-- KinFolk's reading of the bank, or its requests, changed (or it was switched on or off)
	ns.Listen("BRIDGES_CHANGED", function(which)
		if which ~= "KinFolkBank" and which ~= "KinFolk" then return end
		Touch()
		ns.Fire("BANK_CHANGED")
	end)
	ns.Every(60, function()
		local now = ns.Uptime()
		for key, slot in pairs(incoming) do
			if now - slot.at > 120 then incoming[key] = nil end
		end
	end)
end
