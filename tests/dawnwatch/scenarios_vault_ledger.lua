scenario("vault ledger: authorized native reads, deduplication, per-character storage and no transactions", function(sim, check)
	local guild = "Harbor Keepers"
	local bankName = "Brin Marsh"
	local witnessName = "Kett Moss"
	local memberName = "Nell Oat"
	local deniedName = "Nim Ash"
	sim.vault = {
		{ name = "Crafting", slots = {} },
		{ name = "Restricted", officers = true, slots = {} },
	}
	local records = {
		[1] = {
			{ "deposit", "Dale Rush", "|Hitem:2840|h[Copper Bar]|h", 3, 1, 1, 0, 0, 0, 0 },
			{ "deposit", "Dale Rush", "|Hitem:2840|h[Copper Bar]|h", 3, 1, 1, 0, 0, 0, 0 },
		},
		[2] = { { "withdraw", "Iri Nook", "|Hitem:2589|h[Linen Cloth]|h", 1, 2, 2, 0, 0, 1, 0 } },
		[9] = { { "repair", "Kett Moss", 600, 0, 0, 0, 1 } },
	}
	local nativeQueries, illegalReads, mutations = {}, 0, 0
	sim.extend(function(client, env)
		env.MAX_GUILDBANK_TABS = 8
		env.GetGuildBankMoney = function() return client.bankOpen and 120034 or nil end
		env.QueryGuildBankLog = function(tab)
			table.insert(nativeQueries, { who = client.name, tab = tab })
			if client.bankOpen and not client.ledgerDeaf then
				client:fire("GUILDBANKLOG_UPDATE", tab)
			end
		end
		env.GetNumGuildBankTransactions = function(tab) return client.bankOpen and #records[tab] or nil end
		env.GetNumGuildBankMoneyTransactions = function() return client.bankOpen and #records[9] or nil end
		local function read(tab, index)
			if not client.bankOpen or not records[tab] or not records[tab][index] then illegalReads = illegalReads + 1 return end
			return unpack(records[tab][index])
		end
		env.GetGuildBankTransaction = read
		env.GetGuildBankMoneyTransaction = function(index) return read(9, index) end
		env.DepositGuildBankMoney = function() mutations = mutations + 1 end
		env.WithdrawGuildBankMoney = env.DepositGuildBankMoney
		env.PickupGuildBankItem = env.DepositGuildBankMoney
	end)
	sim.roster[bankName] = { rank = "Guild Master", rankIndex = 0 }
	sim.roster[witnessName] = { rank = "Officer", rankIndex = 1 }
	sim.roster[memberName] = { rank = "Member", rankIndex = 3 }
	sim.roster[deniedName] = { rank = "Banker", rankIndex = 3 }
	local A = sim.client(bankName, { guild = guild, rankIndex = 0 })
	local B = sim.client(witnessName, { guild = guild, rankIndex = 1 })
	local C = sim.client(memberName, { guild = guild, rankIndex = 3 })
	local D = sim.client(deniedName, { guild = guild, rankIndex = 3 })
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 1, 3, 3
	sim.advance(35)
	local L = A.ns.VaultLedger
	check(not L.Refresh() and #nativeQueries == 0, "the ledger never queries away from the vault")
	A:slash("/dw bankledger")
	check(A.ns.Hub.Current() == "bankledger" and A:sees("No saved transactions"), "slash opens a truthful empty ledger")
	A:openBank()
	sim.advance(5)
	local balance, stamp, logs = L.Snapshot()
	check(balance == 120034 and type(stamp) == "number", "balance is read in copper and dated")
	check(logs[1] and #logs[1].rows == 2 and logs[1].rows[1].item == 2840, "two separate identical rows are both retained")
	check(logs[2] and logs[2].rows[1].item == 2589 and logs.money.rows[1].amount == 600, "viewable item and gold logs are separate streams")
	check(A:sees("12g 00s 34c") and A:sees("Copper Bar") and A:sees("Repair"), "balance and transaction lines appear through actual UI")
	A:type("vault-ledger-search", "repAir")
	check(A:sees("1 shown") and not A:sees("Copper Bar"), "case-insensitive search filters bank history")
	A:type("vault-ledger-search", "")
	check(#nativeQueries == 3 and nativeQueries[1].tab == 1 and nativeQueries[2].tab == 2 and nativeQueries[3].tab == 9, "requests are sequential and gold uses the documented stream")
	A:click("Refresh at vault")
	sim.advance(4)
	_, _, logs = L.Snapshot()
	check(#logs[1].rows == 2 and #logs.money.rows == 1, "repeating the same readings does not duplicate history")
	records[1] = { { "withdraw", "Iri Nook", "|Hitem:2840|h[Copper Bar]|h", 1, 1, 1, 0, 0, 0, 0 } }
	A:click("Refresh at vault")
	sim.advance(4)
	_, _, logs = L.Snapshot()
	check(#logs[1].rows == 3, "entries remain after the server snapshot rolls forward")
	local tabInfo = A.env.GetGuildBankTabInfo
	A.env.GetGuildBankTabInfo = function(tab)
		if tab == 2 then return "Restricted", 134400, false end
		return tabInfo(tab)
	end
	A:fire("GUILDBANK_UPDATE_TABS")
	check(not select(3,L.Snapshot())[2], "a tab that stops being viewable is removed from the cache")
	A.env.GetGuildBankTabInfo = tabInfo
	A:closeBank()
	A:fire("GUILDBANKLOG_UPDATE", 1)
	check(select(1, L.Snapshot()) == 120034 and not L.Refresh(), "a closed bank keeps the cache but rejects fresh reads")
	check(select(1, B.ns.VaultLedger.Snapshot()) == nil and next(select(3, B.ns.VaultLedger.Snapshot())) == nil,
		"bank ledger never appears on a guildmate who did not visit")
	C:openBank()
	sim.advance(4)
	check(not C.ns.VaultLedger.Visible() and select(1,C.ns.VaultLedger.Snapshot()) == nil, "ordinary members cannot capture or view the ledger")
	local q = #nativeQueries
	D:openBank()
	sim.advance(5)
	local _, _, recordsD = D.ns.VaultLedger.Snapshot()
	check(#nativeQueries == q + 2 and recordsD[1] and not recordsD[2] and recordsD.money, "bankers query only item tabs the game allows")
	D:closeBank()
	A:reload()
	L = A.ns.VaultLedger
	A:slash("/dw bankledger")
	check(A:sees("12g 00s 34c") and A:sees("Copper Bar"), "private history is visible after relog without a vault visit")
	A.ledgerDeaf = true
	A:openBank()
	sim.advance(6)
	check(A:sees("did not answer") and #select(3,L.Snapshot())[1].rows == 3, "timeout keeps previous history instead of accepting a stale cache")
	A:closeBank()
	sim.roster[bankName] = { rank = "Member", rankIndex = 3 }
	A.rankIndex = 3
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(4)
	check(not L.Visible() and select(1,L.Snapshot()) == nil and next(select(3,L.Snapshot())) == nil, "loss of rank hides and clears the prior character cache")
	check(not A:sees("12g 00s 34c") and not A:sees("Copper Bar"), "rank loss also removes the open ledger UI")
	check(illegalReads == 0 and mutations == 0, "did not read outside reported count or deposit, withdraw, or move bait items")
end)
