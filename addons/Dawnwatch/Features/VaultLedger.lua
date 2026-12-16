-- Dawnwatch's private ledger. Only the game's native guild-bank reads are used.
-- This is kept per character and guild; none of it goes into the shared vault.
local _, ns = ...
local Ledger = ns.Part("VaultLedger")
local C, U, Store = ns.Compat, ns.Util, ns.Store
local Try, Plain = C.Try, C.Plain
local LIMIT, COUNT_LIMIT, TIMEOUT = 120, 100, 3
local MONEY = "money"
local opened, session, pending, queue = false, 0, nil, nil
local status, unread

local function Number(value)
	value = Plain(value)
	if type(value) == "number" and value == value and value >= 0 and value < 1e15 then return math.floor(value) end
end

local function Text(value, length)
	value = Plain(value)
	return type(value) == "string" and U.Clean(value, length) or ""
end

local function Access()
	local guild = ns.Guild()
	local member = ns.Me() and ns.Roster.Get(ns.Me())
	if not (guild and member and type(member.rankIndex) == "number" and member.rankIndex < 99) then return end
	return guild, tostring(member.rankIndex) .. ":" .. member.rank, ns.Bank.AmBanker()
end

local function Book(write)
	local guild, rank, allowed = Access()
	if not guild or not Store.Char() then return end
	local saved = Store.Char().vaultLedger
	if not allowed then
		if type(saved) == "table" then saved[guild] = nil end
		return
	end
	if type(saved) ~= "table" then
		if not write then return end
		saved = Store.CharPart("vaultLedger")
	end
	local book = saved[guild]
	if type(book) == "table" and book.rank == rank and type(book.logs) == "table" then return book end
	if book ~= nil then saved[guild] = nil end
	if write then
		book = { rank = rank, logs = {} }
		saved[guild] = book
		return book
	end
end

local function Changed()
	ns.Fire("VAULT_LEDGER_CHANGED")
end

local function Viewable(tab)
	local name, _, canView = Try(GetGuildBankTabInfo, tab)
	return Plain(canView) == true, Text(name, 30)
end

local function AnyTabViewable()
	local count = Number(Try(GetNumGuildBankTabs)) or 0
	for tab = 1, math.min(count, 32) do
		if Viewable(tab) then return true end
	end
	return false
end

local function MoneyIndex()
	local max = Number(MAX_GUILDBANK_TABS)
	return max and max >= 1 and max <= 32 and max + 1 or nil
end

local function Age(year, month, day, hour)
	local age = (Number(year) or 0) * 365 + (Number(month) or 0) * 30 + (Number(day) or 0)
	return (age * 24 + (Number(hour) or 0)) * 3600
end

local function Signature(row)
	return table.concat({ row.kind, row.actor, row.item or "", row.amount, row.from or "", row.to or "" }, "\31")
end

-- Blizzard exposes relative age, not a unique transaction ID. Pair repeated
-- observations one-for-one, allowing for hour rounding, and keep duplicates
-- that actually occur as separate rows in the same server response.
local function Archive(stream, rows)
	local previous = stream.rows or {}
	local matched = {}
	for _, row in ipairs(rows) do
		local sig, best, distance = Signature(row), nil, 5401
		for index, old in ipairs(previous) do
			if not matched[index] and type(old) == "table" and type(old.at) == "number" and type(old.kind) == "string"
				and type(old.actor) == "string" and type(old.amount) == "number" and Signature(old) == sig then
				local gap = math.abs(old.at - row.at)
				if gap < distance then best, distance = index, gap end
			end
		end
		if best then
			matched[best] = true
			row.at = previous[best].at
		end
	end
	for index, old in ipairs(previous) do
		if not matched[index] and type(old) == "table" and type(old.at) == "number"
			and type(old.kind) == "string" and type(old.actor) == "string" and type(old.amount) == "number" then rows[#rows + 1] = old end
	end
	table.sort(rows, function(a, b) return a.at > b.at end)
	for index = #rows, LIMIT + 1, -1 do rows[index] = nil end
	stream.rows = rows
end

local function ReadRows(source)
	local money = source == MONEY
	local count = money and Number(Try(GetNumGuildBankMoneyTransactions)) or (not money and Number(Try(GetNumGuildBankTransactions, source)))
	if type(count) ~= "number" then return end
	local now, rows = ns.Now(), {}
	for index = 1, math.min(count, COUNT_LIMIT) do
		local kind, actor, amount, item, itemName, from, to, year, month, day, hour, link
		if money then
			kind, actor, amount, year, month, day, hour = Try(GetGuildBankMoneyTransaction, index)
		else
			kind, actor, link, amount, from, to, year, month, day, hour = Try(GetGuildBankTransaction, source, index)
			link = Plain(link)
			if type(link) == "string" then
				item = Number(tonumber(link:match("|Hitem:(%d+)")))
				itemName = Text(link:match("|h%[(.-)%]|h"), 80)
			end
		end
		kind, actor, amount = Text(kind, 24), Text(actor, 48), Number(amount)
		if kind ~= "" and actor ~= "" and amount and (money or item) then
			rows[#rows + 1] = { at = now - Age(year, month, day, hour), kind = kind, actor = actor,
				item = item, itemName = itemName, amount = amount, from = Number(from), to = Number(to) }
		end
	end
	-- A nonempty log which yielded no readable entries is not a fresh snapshot.
	if count > 0 and #rows == 0 then return end
	return rows
end

local function ReadBalance(book)
	if not opened or not book.canRead or not AnyTabViewable() then return end
	local balance = Number(Try(GetGuildBankMoney))
	if balance ~= nil then book.balance, book.balanceAt = balance, ns.Now() end
end

local Next
Next = function()
	if not opened or not queue then return end
	local target = table.remove(queue, 1)
	if not target then
		queue = nil
		status = unread and "Some logs were unreadable. Previous entries were kept." or "Refresh finished."
		Changed()
		return
	end
	local book = Book(false)
	if not book then queue, pending = nil, nil Changed() return end
	if target.source ~= MONEY and not Viewable(target.source) then
		book.logs[target.source] = nil
		ns.After(0.2, Next)
		return
	end
	pending = target
	-- Only the exact count for an answered stream is used to index transactions.
	Try(QueryGuildBankLog, target.tab)
	ns.After(TIMEOUT, function()
		if pending ~= target then return end
		pending, queue = nil, nil
		status = "The bank did not answer a log request. Existing records were kept."
		Changed()
	end)
end

local function Answer(tab)
	if not opened or not pending then return end
	local ref = Plain(tab)
	if type(ref) == "number" and ref ~= pending.tab then return end
	local target = pending
	local book = Book(false)
	if not book or book ~= target.book then pending, queue = nil, nil Changed() return end
	pending = nil
	if (target.source == MONEY and AnyTabViewable()) or (target.source ~= MONEY and Viewable(target.source)) then
		local rows = ReadRows(target.source)
		if rows then
			local stream = book.logs[target.source] or {}
			book.logs[target.source] = stream
			stream.name, stream.at = target.name, ns.Now()
			Archive(stream, rows)
		else
			unread = true
		end
	else
		book.logs[target.source] = nil
	end
	ReadBalance(book)
	Changed()
	local visit = session
	ns.After(0.25, function() if visit == session then Next() end end)
end

function Ledger.Refresh()
	if not opened then return false, "Open a guild bank before refreshing." end
	if pending or queue then return false, "Bank logs are already refreshing." end
	local book = Book(true)
	if not book then return false, "Only officers and bankers can save a ledger." end
	local tabs, work, access = Number(Try(GetNumGuildBankTabs)) or 0, {}, {}
	for tab = 1, math.min(tabs, 32) do
		local view, name = Viewable(tab)
		if view then
			access[tab] = true
			if type(GetNumGuildBankTransactions) == "function" and type(GetGuildBankTransaction) == "function" then
				work[#work + 1] = { tab = tab, source = tab, name = name ~= "" and name or ("Tab " .. tab), book = book }
			end
		elseif Plain(select(3, Try(GetGuildBankTabInfo, tab))) == false then
			book.logs[tab] = nil
		end
	end
	book.canRead = next(access) ~= nil
	if not book.canRead then
		book.balance, book.balanceAt, book.logs[MONEY] = nil, nil, nil
		status = "No bank tab is currently viewable."
		Changed()
		return false, status
	end
	ReadBalance(book)
	local money = MoneyIndex()
	if money and type(GetNumGuildBankMoneyTransactions) == "function" and type(GetGuildBankMoneyTransaction) == "function" then
		work[#work + 1] = { tab = money, source = MONEY, name = "Gold", book = book }
	end
	if type(QueryGuildBankLog) ~= "function" or #work == 0 then
		status = "This client did not expose bank transaction logs."
		Changed()
		return false, status
	end
	queue, unread = work, false
	status = "Reading the guild bank logs…"
	Changed()
	Next()
	return true
end

function Ledger.Snapshot()
	local book = Book(false)
	local logs = book and book.logs or {}
	local balance, balanceAt = book and book.balance, book and book.balanceAt
	if opened and book then
		local allowed = AnyTabViewable()
		if not allowed then balance, balanceAt = nil, nil end
		local filtered = {}
		for key, value in pairs(logs) do
			if (key == MONEY and allowed) or (type(key) == "number" and Viewable(key)) then filtered[key] = value end
		end
		logs = filtered
	end
	return balance, balanceAt, logs, status, opened, pending ~= nil or queue ~= nil
end

function Ledger.Visible()
	local _, _, allowed = Access()
	return allowed == true
end

local function Close()
	opened, pending, queue, status = false, nil, nil, nil
	session = session + 1
	Changed()
end

local function Open()
	if opened then return end
	opened, status = true, nil
	session = session + 1
	local visit = session
	ns.After(1, function() if visit == session and opened and Ledger.Visible() then Ledger.Refresh() end end)
	Changed()
end

function Ledger.Init()
	ns.OnEvent("GUILDBANKFRAME_OPENED", Open)
	ns.OnEvent("GUILDBANKFRAME_CLOSED", Close)
	ns.OnEvent("GUILDBANKLOG_UPDATE", Answer)
	ns.OnEvent("GUILDBANK_UPDATE_TABS", function()
		if not opened then return end
		local book = Book(false)
		if book then
			for tab in pairs(book.logs) do
				if type(tab) == "number" and Plain(select(3, Try(GetGuildBankTabInfo, tab))) == false then book.logs[tab] = nil end
			end
			if not AnyTabViewable() then book.balance, book.balanceAt, book.logs[MONEY] = nil, nil, nil end
		end
		Changed()
	end)
	ns.OnEvent("GUILDBANK_UPDATE_MONEY", function()
		local book = opened and Book(false)
		if book then ReadBalance(book) Changed() end
	end)
	local banker = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
	if banker then
		ns.OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if Plain(kind) == banker then Open() end end)
		ns.OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if Plain(kind) == banker then Close() end end)
	end
	ns.Listen("GUILD_CHANGED", Close)
	for _, signal in ipairs({ "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do
		ns.Listen(signal, function()
			local book = Book(false)
			if pending and (not book or book ~= pending.book) then pending, queue = nil, nil end
			Changed()
		end)
	end
end
