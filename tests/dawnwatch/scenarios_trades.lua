-- Scenarios for who loot was traded to (Features\Trades.lua). The user, 2026-12-29 : "dawnwatch should also track master
-- looted loot, and who it was traded to." The trade window is mock_ztrade.lua's. Joined to scenarios.lua by run.py.

local CROWN, BLADE, RAGS, GRIPS = { 16795, "Arcanist Crown", 4 }, { 5191, "Cruel Barb", 3 }, { 2589, "Linen Cloth", 1 }, { 6906, "Algae Fists", 3 }

local function SentKind(client, kind)
	local count = 0
	for _, message in ipairs(client.sent) do
		if message.text:find("^%d+%^" .. kind .. "%^") then count = count + 1 end
	end
	return count
end

local function Raid(clients)
	for _, client in ipairs(clients) do
		client.raidZone = "Molten Core"
		client.env.C_PartyInfo.GetLootMethod = function() return 2, 1, 1 end
	end
end

local function Hand(sim, a, b, items)
	sim.openTrade(a, b)
	sim.offer(a, items)
	sim.accept(a)
	sim.accept(b)
end

local function Clean(check, clients)
	for _, client in ipairs(clients) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end

scenario("trades: the loot master takes an epic and trades it on ; the guild sees who has it and who traded it, and on again ; Gargul's award of it is one with it ; an officer takes it out", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE", false)
	local raid = { A, B, C }
	Raid(raid)
	sim.bossDies(raid, "Ragnaros")
	sim.lootGot(raid, "Song Sky", CROWN)
	sim.advance(60)
	local before = D.ns.Drops.Guild()
	check(#before == 1 and before[1].to == "Song Sky" and D.ns.Drops.HowText(before[1]) == "from the loot master", "untraded : with the loot master", #before)
	-- Gargul awards it an hour later, then the trade
	sim.advance(3600)
	sim.gargulAward(A, { item = CROWN[1], to = "Brann Oakheart", os = true }, raid)
	sim.advance(300)
	Hand(sim, A, B, { CROWN, RAGS })
	sim.advance(30)
	local all = D.ns.Drops.Guild()
	check(#all == 1, "the find, the award and the trade are one", #all)
	local one = all[1]
	check(one.to == "Brann Oakheart" and one.boss == "Ragnaros" and one.place == "Molten Core" and one.raid and one.award, "Brann has it, from Ragnaros")
	check(D.ns.Drops.HowText(one) == "traded by Song, Gargul, off spec", "and Song traded it", D.ns.Drops.HowText(one))
	check(SentKind(A, "GT") == 1 and SentKind(B, "GT") == 0, "the giver's Dawnwatch sent it, once", SentKind(A, "GT") .. " " .. SentKind(B, "GT"))
	check(#D.ns.Trades.List() == 1, "the linen cloth, no loot of the raid, is not written down", #D.ns.Trades.List())
	-- each one's own
	local Drops = A.ns.Drops
	check(Drops.MineText(Drops.Mine()[1]) == "master loot; traded to Brann Oakheart", "Song's My Loot", Drops.MineText(Drops.Mine()[1]))
	check(Drops.MyCounts(30).items == 0, "and it is no longer counted as Song's", Drops.MyCounts(30).items)
	local brann = B.ns.Drops.Mine()
	check(#brann == 1 and B.ns.Drops.MineText(brann[1]) == "traded by Song Sky" and brann[1].b == "Ragnaros" and brann[1].p == "Molten Core", "Brann's My Loot, with the boss",
		brann[1] and B.ns.Drops.MineText(brann[1]))
	local counts = B.ns.Drops.MyCounts(30)
	check(counts.items == 1 and counts.epics == 1 and counts.rolls == 0, "an item, no roll", counts.items .. " " .. counts.rolls)
	B:slash("/dw myloot")
	sim.advance(1)
	check(B:sees("traded by Song Sky") and B:sees("1 item   0 rolls"), "shown on the page, not as a roll")
	-- the guild's page
	D:slash("/dw loot")
	sim.advance(1)
	check(D:sees("traded by Song, Gargul, off spec"), "Guild Loot says it")
	D:click("By run  v")
	D:click("By member or item")
	D:type("history-search", "song sky")
	sim.advance(1)
	check(D:sees("Arcanist Crown"), "found by who traded it")
	-- on to Mira
	Hand(sim, B, C, { CROWN })
	sim.advance(30)
	one = D.ns.Drops.Guild()[1]
	check(one.to == "Mira Vale" and D.ns.Drops.HowText(one):find("traded by Song, then Brann", 1, true) ~= nil, "traded on again", D.ns.Drops.HowText(one))
	-- a guildmate who was away asks for them at login ; versions that do not know GT are not sent it in GD
	check(SentKind(A, "GD") == 1, "the find itself was not sent again", SentKind(A, "GD"))
	-- taken out, by an officer only
	local key = one.trades[1].key
	check(not D.ns.Trades.Remove(key), "a member cannot take one out")
	A:slash("/dw loot")
	sim.advance(1)
	for _, trade in ipairs(one.trades) do check(A.ns.Trades.Remove(trade.key), "an officer can") end
	sim.advance(30)
	check(#D.ns.Trades.List() == 0, "gone for everyone", #D.ns.Trades.List())
	Clean(check, { A, B, C, D })
end)

scenario("trades: a trade that is not done, an offer changed before the accept, nothing but loot, a loot master without Dawnwatch, two of the same, sharing off", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	sim.extras[#sim.extras + 1] = { name = "Kara Vane", guild = GUILD, level = 60, class = "PALADIN" }
	for _, client in ipairs(sim.clients) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	local raid = { A, B, C }
	Raid(raid)
	sim.lootGot(raid, "Song Sky", BLADE)
	sim.advance(30)
	-- closed without a trade
	sim.openTrade(A, B)
	sim.offer(A, { BLADE })
	sim.accept(A)
	sim.closeTrade(A)
	sim.advance(5)
	A:fire("UI_INFO_MESSAGE", 230, "Trade complete.")
	sim.advance(30)
	check(#A.ns.Trades.List() == 0 and A.ns.Drops.Mine()[1].to == nil, "a window closed is no trade")
	-- offered, accepted, taken back out ; the trade done without it
	sim.openTrade(A, B)
	sim.offer(A, { BLADE })
	sim.accept(A)
	sim.offer(A, {})
	sim.accept(A)
	sim.accept(B)
	sim.advance(30)
	check(#A.ns.Trades.List() == 0, "what was taken back out was not traded", #A.ns.Trades.List())
	-- not loot : bought, crafted
	Hand(sim, B, A, { GRIPS })
	sim.advance(30)
	check(#D.ns.Trades.List() == 0 and #A.ns.Drops.Mine() == 1, "an item nobody looted here is nobody's business")
	-- a loot master who runs nothing : the receiver's writes it down
	local kara = { name = "Kara Vane" }
	sim.lootGot(raid, "Kara Vane", GRIPS)
	sim.advance(120)
	Hand(sim, kara, C, { GRIPS })
	sim.advance(30)
	local grips = D.ns.Drops.Guild()[1]
	check(grips.item == GRIPS[1] and grips.to == "Mira Vale" and D.ns.Drops.HowText(grips) == "traded by Kara, from the loot master", "Mira's Dawnwatch wrote Kara's trade down",
		tostring(grips.to) .. " " .. D.ns.Drops.HowText(grips))
	check(SentKind(C, "GT") == 1, "sent by Mira's")
	-- two of the same, taken together : one find, two trades, two rows in the same raid
	sim.lootGot(raid, "Song Sky", CROWN)
	sim.lootGot(raid, "Song Sky", CROWN)
	sim.advance(60)
	Hand(sim, A, B, { CROWN })
	Hand(sim, A, C, { CROWN })
	sim.advance(30)
	local got = {}
	for _, one in ipairs(D.ns.Drops.Guild()) do
		if one.item == CROWN[1] then got[#got + 1] = one.to .. "/" .. tostring(one.place) end
	end
	table.sort(got)
	check(table.concat(got, " ") == "Brann Oakheart/Molten Core Mira Vale/Molten Core", "each of the two with who got it", table.concat(got, " "))
	-- sharing off : on My Loot only
	A.ns.Store.Set("shareLoot", false)
	local before = #D.ns.Trades.List()
	Hand(sim, A, B, { BLADE })
	sim.advance(30)
	check(#D.ns.Trades.List() == before, "sharing off : not sent", #D.ns.Trades.List())
	local kept
	for _, entry in ipairs(A.ns.Drops.Mine()) do
		if entry.i == BLADE[1] then kept = entry.to end
	end
	check(kept == "Brann Oakheart", "still on Song's own page", kept)
	-- a sheet that is not sound
	D:hear("Brann Oakheart", D.ns.Protocol.Encode("GT", { id = "T2026122920", rev = 5, status = "O", part = 1, total = 1, body = "b=0;a=nonsense" }))
	sim.advance(3)
	check(D.ns.Trades.book:Get("T2026122920") == nil, "a trade that does not read is not kept")
	Clean(check, { A, B, C, D })
end)
