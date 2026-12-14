-- Scenarios for 0.37.0's loot without Gargul : the game's loot lines in dungeons and raids, the character's own loot
-- and rolls (My Loot), the guild's finds (Guild Loot, with Gargul's awards). The user, 2026-12-13 : "it needs to show
-- loot history, even if gargul isnt installed, it should show loot/roll history for personal (your dungeon,raids) and
-- then guild-wide (different tabs)". The game's lines are mock_loot.lua's. Joined to scenarios.lua by run.py.
do

local CAPE, BOOTS, BLADE, BRACERS, RAGS, CROWN = { 10399, "Blackened Defias Armor", 3 }, { 10400, "Blackened Defias Boots", 2 },
	{ 5191, "Cruel Barb", 3 }, { 6087, "Chausses of Westfall", 2 }, { 2589, "Linen Cloth", 1 }, { 16795, "Arcanist Crown", 4 }

local function SentKind(client, kind)
	local count = 0
	for _, message in ipairs(client.sent) do
		if message.text:find("^%d+%^" .. kind .. "%^") then count = count + 1 end
	end
	return count
end

local function Inside(clients, place)
	for _, client in ipairs(clients) do client.dungeon = place end
end

scenario("my loot: a dungeon's rolls and loot without Gargul ; Need, Greed and passes, who won with everyone's rolls, the boss ; nothing outside", function(sim, check)
	sim.noGargul = true
	local A, B, C, D = Guild(sim, 4)
	local group = { A, B, C }
	sim.lootGot(group, "Song Sky", BRACERS)
	sim.advance(1)
	check(#A.ns.Drops.Mine() == 0, "outside a dungeon or a raid nothing is kept")
	Inside(group, "The Deadmines")
	sim.bossDies(group, "Edwin VanCleef")
	sim.lootRoll(group, CAPE, { { "Song Sky", "n", 34 }, { "Brann Oakheart", "n", 97 }, { "Mira Vale", "g", 50 } }, "Brann Oakheart")
	sim.advance(2)
	sim.lootRoll(group, BOOTS, { { "Song Sky", "g", 61 }, { "Brann Oakheart", "p" }, { "Mira Vale", "g", 12 } }, "Song Sky")
	sim.advance(2)
	sim.lootRoll(group, BLADE, { { "Song Sky", "p" }, { "Brann Oakheart", "p" }, { "Mira Vale", "p" } }, nil)
	sim.advance(2)
	sim.lootGot(group, "Song Sky", BRACERS)
	sim.lootGot(group, "Song Sky", RAGS, 3)
	sim.advance(2)
	local mine = A.ns.Drops.Mine()
	local Drops = A.ns.Drops
	check(#mine == 4, "four of Song's : a roll lost, a roll won, a pass, an item looted (the linen cloth is not uncommon)", #mine)
	check(Drops.MineText(mine[4]) == "rolled Need 34; won by Brann Oakheart (Need 97)", "the roll lost, and who won with what", Drops.MineText(mine[4]))
	check(Drops.RollsText(mine[4]) == "Brann Need 97, you Need 34, Mira Greed 50", "everyone's rolls, Need first", Drops.RollsText(mine[4]))
	check(Drops.MineText(mine[3]) == "won on Greed 61" and Drops.MineText(mine[2]) == "passed; everyone passed" and Drops.MineText(mine[1]) == "looted",
		"won on Greed, everyone passed, looted", Drops.MineText(mine[3]) .. " / " .. Drops.MineText(mine[2]) .. " / " .. Drops.MineText(mine[1]))
	check(mine[4].b == "Edwin VanCleef" and mine[1].b == "Edwin VanCleef" and mine[4].p == "The Deadmines" and not mine[4].t, "the boss and the dungeon")
	check(mine[3].l == sim.lootLink(BOOTS) and mine[3].q == 2, "the item's own link and quality")
	local brann = B.ns.Drops.Mine()
	check(#brann == 3 and B.ns.Drops.MineText(brann[3]) == "won on Need 97", "Brann's : the cape once (won, then received), the boots and the blade passed",
		#brann .. " " .. (brann[3] and B.ns.Drops.MineText(brann[3]) or ""))
	check(B.ns.Drops.MineText(brann[2]) == "passed; won by Song Sky (Greed 61)", "a pass on what someone else won", B.ns.Drops.MineText(brann[2]))
	local counts = Drops.MyCounts(30)
	check(counts.items == 2 and counts.rolls == 2 and counts.won == 1 and counts.best == 61, "Song's counts : two items, two rolls, one won, best 61",
		counts.items .. " " .. counts.rolls .. " " .. counts.won .. " " .. tostring(counts.best))
	-- the boss ten minutes on is no longer the loot's
	sim.advance(700)
	sim.lootGot(group, "Song Sky", BRACERS)
	check(A.ns.Drops.Mine()[1].b == nil, "loot long after the boss is nobody's")

	-- the guild : Brann's rare cape, sent by his own Dawnwatch ; Song's uncommon boots are not sent
	sim.advance(90)
	local finds = D.ns.Drops.Guild()
	check(#finds == 1 and finds[1].to == "Brann Oakheart" and finds[1].item == CAPE[1], "a guildmate who was not there has Brann's cape", #finds)
	check(finds[1].how == "n" and finds[1].roll == 97 and finds[1].place == "The Deadmines" and finds[1].boss == "Edwin VanCleef" and not finds[1].raid,
		"how, where and the boss")
	check(D.ns.Drops.HowText(finds[1]) == "Need 97", "said as Need 97")
	check(SentKind(B, "GD") >= 1 and SentKind(A, "GD") == 0 and SentKind(C, "GD") == 0, "only Brann's Dawnwatch wrote it down : he runs Dawnwatch")
	check(A.ns.Drops.waits == nil and C.ns.Drops.waits == nil, "nor did the others wait to")

	-- My Loot
	A:slash("/dw myloot")
	sim.advance(1)
	check(A.ns.Hub.Current() == "myloot" and A:sees("The Deadmines") and A:sees("Blackened Defias Armor"), "/dw myloot : the run and its items")
	check(A:sees("rolled Need 34; won by Brann Oakheart (Need 97)") and A:sees("Edwin VanCleef.   Rolls: Brann Need 97, you Need 34, Mira Greed 50"),
		"each item says how, the boss and everyone's rolls")
	check(A:sees("Last 30 days: 3 items; 2 rolls, 1 won, best 61."), "the counts at the foot")
	A:click("By run  v")
	A:click("Every roll")
	sim.advance(1)
	check(A:sees("won on Greed 61") and not A:sees("looted"), "every roll : the rolls, no looted item")
	A:click("Every roll  v")
	A:click("Everything")
	A:click("Uncommon and better  v")
	A:click("Rare and better")
	sim.advance(1)
	check(A:sees("Blackened Defias Armor") and not A:sees("Blackened Defias Boots"), "rare and better : the uncommon boots go")
	A:click("Rare and better  v")
	A:click("Uncommon and better")
	A:type("myloot-search", "chausses")
	sim.advance(1)
	check(A:sees("Chausses of Westfall") and not A:sees("Cruel Barb"), "found by name")
	A:slash("/dw rolls")
	check(A.ns.Hub.Current() == "myloot", "/dw rolls opens it too")

	-- Guild Loot, without Gargul
	D:slash("/dw loot")
	sim.advance(1)
	check(D.ns.Hub.Current() == "loothistory" and D:sees("The Deadmines") and D:sees("1 item   1 member") and D:sees("Blackened Defias Armor"),
		"/dw loot : Guild Loot, by run")
	check(D:sees("Need 97, Edwin VanCleef"), "how and the boss")
	check(D:sees("rare and better items guildmates got in dungeons and raids"), "and where it comes from")
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("guild loot: a guildmate without Dawnwatch written down by one who saw it, once ; Gargul's award and the find are one ; raids and dungeons ; taken out ; sharing off", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	A.rankIndex = 0
	sim.extras[#sim.extras + 1] = { name = "Kara Vane", guild = GUILD, level = 60, class = "PALADIN" }
	for _, client in ipairs(sim.clients) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	local group = { A, B, C }
	Inside(group, "Shadowfang Keep")
	sim.lootRoll(group, BLADE, { { "Kara Vane", "n", 88 }, { "Song Sky", "g", 3 } }, "Kara Vane")
	sim.advance(5)
	check(#D.ns.Drops.Guild() == 0, "nobody writes Kara's down at once : her own Dawnwatch might")
	sim.advance(120)
	local finds = D.ns.Drops.Guild()
	check(#finds == 1 and finds[1].to == "Kara Vane" and finds[1].roll == 88, "after a short wait one who saw it writes it down", #finds)
	check(SentKind(A, "GD") + SentKind(B, "GD") + SentKind(C, "GD") <= 2, "one sends it, the others see it arrive")
	-- two who saw the same a few minutes apart (each with a key of its own) : the second finds it written down
	local GRIPS = { 6906, "Algae Fists", 3 }
	sim.lootGot({ A }, "Kara Vane", GRIPS)
	sim.advance(400)
	local before = SentKind(B, "GD")
	sim.lootGot({ B }, "Kara Vane", GRIPS)
	sim.advance(120)
	check(SentKind(B, "GD") == before, "Brann saw Kara's grips written down already and left them")
	-- the same find again under another key (two who wrote at once) : listed once
	local P, Util = D.ns.Protocol, D.ns.Util
	local now = math.floor(sim.server)
	local id = "D" .. D.ns.Compat.DateText("!%Y%m%d%H", now) .. "q"
	D:hear("Brann Oakheart", P.Encode("GD", { id = id, rev = now, status = "O", part = 1, total = 1,
		body = "b=" .. Util.Base36(now - 300) .. ";z=Shadowfang Keep;a=zzabcdef1:" .. Util.Base36(GRIPS[1]) .. ":Kara Vane:0:l::1:0::1" }))
	sim.advance(3)
	local grips = 0
	for _, find in ipairs(D.ns.Drops.Guild()) do
		if find.item == GRIPS[1] then grips = grips + 1 end
	end
	check(D.ns.Drops.book:Get(id) ~= nil and grips == 1, "Kara's grips once, though two sheets hold them", grips)
	-- someone not in the guild
	sim.lootRoll(group, CAPE, { { "Stranger Danger", "n", 99 } }, "Stranger Danger")
	sim.advance(120)
	check(#D.ns.Drops.Guild() == 2, "what someone outside the guild gets is not the guild's")

	-- a raid : Gargul's award and the line that gave it are one
	Inside(group, nil)
	for _, client in ipairs(group) do
		client.raidZone = "Molten Core"
		client.env.C_PartyInfo.GetLootMethod = function() return 2, 1, 1 end
	end
	sim.items[CROWN[1]] = CROWN[2]
	sim.bossDies(group, "Ragnaros")
	sim.gargulAward(A, { item = CROWN[1], to = "Mira Vale", os = true }, group)
	sim.lootGot(group, "Mira Vale", CROWN)
	sim.advance(120)
	local all = D.ns.Drops.Guild()
	check(#all == 3, "the crown once : Gargul's award and Mira's own find of it are one", #all)
	local crown = all[1]
	check(crown.award and crown.find and crown.to == "Mira Vale" and crown.place == "Molten Core" and crown.boss == "Ragnaros" and crown.raid,
		"with the raid and the boss")
	check(D.ns.Drops.HowText(crown) == "Gargul, off spec", "said as Gargul's", D.ns.Drops.HowText(crown))
	check(crown.find.how == "m", "from the loot master, by her own Dawnwatch")
	-- the page : raids, dungeons
	D:slash("/dw loot")
	sim.advance(1)
	D:click("Raids and dungeons  v")
	D:click("Raids")
	sim.advance(1)
	check(D:sees("Molten Core  (raid)") and not D:sees("Shadowfang Keep"), "raids only")
	D:click("Raids  v")
	D:click("Dungeons")
	sim.advance(1)
	check(D:sees("Shadowfang Keep") and not D:sees("Molten Core"), "dungeons only")
	D:click("Dungeons  v")
	D:click("Raids and dungeons")
	D:click("By run  v")
	D:click("By member or item")
	D:type("history-search", "ragnaros")
	sim.advance(1)
	check(D:sees("Arcanist Crown") and not D:sees("Cruel Barb"), "by member or item : found by the boss")
	-- an officer takes the crown out
	check(not D.ns.Drops.Remove(crown.find.key), "a member cannot take one out")
	check(A.ns.Drops.Remove(crown.find.key) and A.ns.LootLog.Remove(crown.award.key), "an officer can")
	sim.advance(60)
	check(#D.ns.Drops.Guild() == 2 and D.ns.Drops.Guild()[1].to == "Kara Vane", "taken out for everyone")

	-- sharing off : Brann's find is not sent, and nobody else sends it (he runs Dawnwatch)
	B.ns.Store.Set("shareLoot", false)
	Inside(group, "Razorfen Kraul")
	for _, client in ipairs(group) do client.raidZone = nil end
	sim.lootGot(group, "Brann Oakheart", { 6690, "Ferine Leggings", 3 })
	sim.advance(120)
	check(#D.ns.Drops.Guild() == 2 and #B.ns.Drops.Mine() == 1, "not shared ; still kept as Brann's own", #D.ns.Drops.Guild())
	B:slash("/dw loot")
	check(B:sees("Sharing your own finds is switched off"), "his Guild Loot page says so")
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("loot lines: the client's own wording, the roll told only in the won line, the game's loot history adds the boss and is not counted twice ; a sheet that is not sound is refused", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	local group = { A, B, C }
	Inside(group, "Scholomance")
	-- the wordings, read as patterns
	local Drops = A.ns.Drops
	local pattern, order = Drops.Compile("%1$s won: %3$s |cff818181(Need - %2$d)|r")
	check(pattern == "^(.-) won: (.-) |cff818181%(Need %- (%d+)%)|r$" and order[1] == 1 and order[2] == 3 and order[3] == 2, "a wording with its arguments reordered", pattern)
	local line = Drops.Read("Need Roll - 77 for " .. sim.lootLink(BLADE) .. " by Mira Vale")
	check(line and line.kind == "rolled" and line.roll == 77 and line.who == "Mira Vale" and line.choice == "n", "a roll read")
	check(Drops.Read("You receive loot: " .. sim.lootLink(RAGS) .. "x3.").count == 3, "several at once")
	check(Drops.Read("Brann Oakheart says hello") == nil, "a line that is none of the game's")
	local before = #A.ns.Drops.Mine()
	A:fire("CHAT_MSG_LOOT", "Brann Oakheart won: nothing at all", "", "", "", "", "", 0, 0, "", 0, 0, "", 0)
	check(#A.ns.Drops.Mine() == before, "a won line without an item keeps nothing")
	-- another language : the client's own wording is read (Mira's)
	C.env.LOOT_ITEM_SELF = "Ihr erhaltet Beute: %s."
	C.env.LOOT_ITEM = "%s erhält Beute: %s."
	sim.lootGot({ C }, "Mira Vale", BRACERS)
	sim.lootGot({ C }, "Song Sky", BRACERS)
	sim.advance(1)
	check(#C.ns.Drops.Mine() == 1 and C.ns.Drops.Mine()[1].h == "l", "Mira's client in another language reads her own loot, not Song's")
	-- the game's option : no line for each roll, the roll in the "won" line
	for _, client in ipairs(group) do client.lootSpam = false end
	sim.lootRoll(group, CAPE, { { "Song Sky", "n", 12 }, { "Brann Oakheart", "n", 64 } }, "Brann Oakheart")
	sim.lootRoll(group, BOOTS, { { "Song Sky", "g", 88 }, { "Brann Oakheart", "p" } }, "Song Sky")
	sim.advance(1)
	local mine = A.ns.Drops.Mine()
	check(Drops.MineText(mine[2]) == "rolled Need; won by Brann Oakheart (Need 64)" and Drops.MineText(mine[1]) == "won on Greed 88",
		"the winner's roll from the won line ; one's own unknown when lost", Drops.MineText(mine[2]) .. " / " .. Drops.MineText(mine[1]))
	-- the game's loot history : the boss's name and the winner, the chat's won line after it the same end
	local ended = B.ns.Drops.heard.ended
	B:historyWinner(901, 3, { BLADE[1], BLADE[2] }, "Mira Vale", 77)
	sim.lootRoll({ B, C }, BLADE, { { "Mira Vale", "n", 77 } }, "Mira Vale")
	sim.advance(90)
	check(B.ns.Drops.heard.ended == ended + 1 and B.ns.Drops.heard.history == 1, "the game's history and the won line : one end", B.ns.Drops.heard.ended - ended)
	local blades = 0
	for _, find in ipairs(D.ns.Drops.Guild()) do
		if find.item == BLADE[1] then blades = blades + 1 end
	end
	check(blades == 1, "and one find of Mira's blade", blades)
	-- a sheet that is not sound
	local P = A.ns.Protocol
	D:hear("Brann Oakheart", P.Encode("GD", { id = "D2026121320", rev = 5, status = "O", part = 1, total = 1, body = "b=0;a=nonsense" }))
	sim.advance(3)
	check(D.ns.Drops.book:Get("D2026121320") == nil, "a find that does not read is not kept")
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

end
