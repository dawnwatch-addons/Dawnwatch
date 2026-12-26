local _, ns = ...
local Kit, U, C = ns.Kit, ns.Util, ns.Compat
local page, list, header, help, source, search, refresh
local result
local ACTION = { deposit = "Deposit", withdraw = "Withdrawal", move = "Move", repair = "Repair", buytab = "Tab purchase", withdrawfortab = "Tab purchase" }

local function Coins(copper)
	if not copper then return "Unavailable" end
	return string.format("%dg %02ds %02dc", math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function Row(row)
	row.desc = Kit.Text(row, 12, "text")
	row.desc:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.desc:SetWidth(535)
	row.meta = Kit.Text(row, 11, "dim", "RIGHT")
	row.meta:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.meta:SetWidth(192)
end

local function Fill(row, data)
	row.desc:SetText(data.desc)
	row.meta:SetText(data.meta)
	if data.item then
		Kit.LinkTip(row, "item:" .. data.item, { data.desc })
	else
		Kit.Tip(row, data.desc, data.meta)
	end
end

local function Draw()
	if not page then return end
	local balance, balanceAt, logs, status, opened, busy = ns.VaultLedger.Snapshot()
	local timestamp = balanceAt and C.DateText("%b %d %H:%M", balanceAt)
	header:SetText("Guild balance: " .. Coins(balance) .. (timestamp and ("    |    Last read " .. timestamp) or ""))
	help:SetText(status or (opened and "Visit the native guild bank or refresh to read what your rank can see."
		or "Saved on this character only. Open a guild bank to refresh this copy."))
	refresh:SetOn(opened and not busy and ns.VaultLedger.Visible())
	local options, streams, rows = { { "all", "All transactions" } }, {}, {}
	for key, entries in pairs(logs) do
		if type(entries) == "table" and type(entries.rows) == "table" and (type(key) == "number" or key == "money") then
			streams[#streams + 1] = { key = key, entries = entries }
		end
	end
	table.sort(streams, function(a, b)
		if a.key == "money" then return false end
		if b.key == "money" then return true end
		return a.key < b.key
	end)
	local filter, found = source:Get(), source:Get() == "all"
	local wanted = search:GetText()
	for _, stream in ipairs(streams) do
		local label = type(stream.entries.name) == "string" and stream.entries.name or (stream.key == "money" and "Gold" or ("Tab " .. stream.key))
		options[#options + 1] = { stream.key, label }
		if filter == stream.key then found = true end
		for index, data in ipairs(stream.entries.rows) do
			if type(data) == "table" and type(data.at) == "number" and type(data.kind) == "string"
				and type(data.actor) == "string" and type(data.amount) == "number" then
				local action = ACTION[data.kind:lower()] or data.kind
				local item
				local desc
				if stream.key == "money" then
					desc = data.actor .. "  ·  " .. action .. "  ·  " .. Coins(data.amount)
				else
					item = type(data.item) == "number" and data.item or nil
					local name = type(data.itemName) == "string" and data.itemName ~= "" and data.itemName
						or (item and C.ItemName(item)) or "Unknown item"
					desc = data.actor .. "  ·  " .. action .. "  ·  " .. data.amount .. " × " .. name
					if data.kind:lower() == "move" and type(data.from) == "number" and type(data.to) == "number" then
						desc = desc .. " (tab " .. data.from .. " to " .. data.to .. ")"
					end
				end
				if wanted == "" or U.Contains(desc, wanted) or U.Contains(label, wanted) then
					rows[#rows + 1] = { key = tostring(stream.key) .. ":" .. index, at = data.at, source = stream.key,
						desc = desc, item = item, meta = label .. "  ·  ~" .. (C.DateText("%b %d %H:%M", data.at) or "unknown time") }
				end
			end
		end
	end
	source:SetOptions(options)
	if not found then source:Set("all") filter = "all" end
	if filter ~= "all" then
		local subset = {}
		for _, row in ipairs(rows) do if row.source == filter then subset[#subset + 1] = row end end
		rows = subset
	end
	table.sort(rows, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	list:SetItems(rows, not ns.VaultLedger.Visible() and "Officers and bankers only." or
		(#streams == 0 and "No saved transactions. Open a guild bank to read its logs." or "No transactions match."))
	result:SetText(#rows .. " shown. Times are approximate; logs start with what the bank returned.")
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	header = Kit.Heading(frame, "Guild balance")
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -4)
	header:SetWidth(width - 153)
	refresh = Kit.Button(frame, "Refresh at vault", 132, 22, "plain")
	refresh:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	refresh:SetScript("OnClick", function() local ok, why = ns.VaultLedger.Refresh() if not ok then ns.Print(why) end end)
	help = Kit.Text(frame, 11, "dim")
	help:SetWidth(width)
	help:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -30)
	source = Kit.Choice(frame, 155, { { "all", "All transactions" } }, function() list.offset = 0 Draw() end)
	source:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -51)
	search = Kit.Edit(frame, 245, 22, "vault-ledger-search", "Search member, action, item or tab", 55)
	search:SetPoint("LEFT", source, "RIGHT", 9, 0)
	search.dwOnChange = function() list.offset = 0 Draw() end
	result = Kit.Text(frame, 11, "dim")
	result:SetWidth(width)
	result:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -80)
	list = Kit.List(frame, width, height - 102, 24, Row, Fill)
	list:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -102)
end

ns.Hub.AddTab({ key = "bankledger", title = "Vault Ledger", section = "crafting", order = 8, build = Build, refresh = Draw,
	about = "Private gold balance and bank transaction history observed at a vault.",
	visible = ns.VaultLedger.Visible })
ns.Listen("VAULT_LEDGER_CHANGED", function() ns.Hub.Refresh("bankledger") end)
