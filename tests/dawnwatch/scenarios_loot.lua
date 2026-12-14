-- Scenarios for 0.31.0's loot history : what Gargul hands out in the guild's raids, written down and shared (the user,
-- 2026-12-11 : "I still want a loot history to know which people recieved what armor when we do raids"). Gargul is the
-- stand-in of mock_gargul.lua. Joined to scenarios.lua by run.py.

local function Items(sim)
	sim.items[16800], sim.items[16812], sim.items[17069], sim.items[18823], sim.items[16795] =
		"Arcanist Boots", "Gloves of Prophecy", "Striker's Mark", "Aged Core Leather Gloves", "Arcanist Crown"
end

-- How many messages of that kind a client sent ("1^GA^...")
local function Sent(client, kind)
	local count = 0
	for _, message in ipairs(client.sent) do
		if message.text:find("^%d+%^" .. kind .. "%^") then count = count + 1 end
	end
	return count
end

local function Keys(list)
	local out = {}
	for _, award in ipairs(list) do out[#out + 1] = award.to .. ":" .. award.item end
	table.sort(out)
	return table.concat(out, " ")
end

scenario("loot history: the loot master's Gargul awards, the guild sees who got what, in which raid, off spec or disenchanted", function(sim, check)
	Items(sim)
	local A, B, C, D = Guild(sim, 4)
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE", false)
	for _, client in ipairs({ A, B, C }) do client.raidZone = "Molten Core" end
	sim.advance(20)
	local raid = { A, B, C }
	sim.gargulAward(A, { item = 16800, to = "Mira Vale" }, raid)
	sim.gargulAward(A, { item = 17069, to = "Brann Oakheart", os = true }, raid)
	sim.advance(3)
	sim.gargulAward(A, { item = 18823, de = true }, raid)
	check(#A.ns.LootLog.List() == 3, "the loot master's own Dawnwatch writes each award down at once", #A.ns.LootLog.List())
	check(#D.ns.LootLog.List() == 0, "and sends them together once the boss's drops are done, not one by one")
	sim.advance(20)
	check(#D.ns.LootLog.List() == 3, "a guildmate who was not in the raid has them", #D.ns.LootLog.List())
	check(Keys(B.ns.LootLog.List()) == ":18823 Brann Oakheart:17069 Mira Vale:16800", "who got what", Keys(B.ns.LootLog.List()))
	local striker = D.ns.LootLog.Of("Brann Oakheart")[1]
	check(striker and striker.item == 17069 and striker.os and striker.raid == "Molten Core", "off spec, and the raid's name")
	check(D.ns.LootLog.How(striker) == "off spec" and D.ns.LootLog.How(D.ns.LootLog.List()[1]) == "disenchanted", "how it was given")
	local raids = D.ns.LootLog.Raids()
	check(#raids == 1 and raids[1].raid == "Molten Core" and #raids[1].awards == 3 and raids[1].raiders == 2, "one raid, three items, two raiders")
	-- only the loot master wrote : the raiders' Gargul heard each award too
	sim.advance(120)
	check(#B.ns.LootLog.List() == 3 and #C.ns.LootLog.List() == 3, "the raiders hold each award once")
	check(Sent(B, "GA") == 0 and Sent(C, "GA") == 0, "and wrote none of them down themselves", Sent(B, "GA") .. " " .. Sent(C, "GA"))
	check(B.ns.LootLog.waits == nil and C.ns.LootLog.waits == nil, "nor waited to : the loot master runs Dawnwatch")
	-- the page
	D:slash("/dw loothistory")
	sim.advance(1)
	check(D:sees("Molten Core") and D:sees("3 items   2 members") and D:sees("Striker's Mark") and D:sees("(disenchanted)"), "the page lists the raid and its items")
	D:click("By run  v")
	D:click("By member or item")
	D:type("history-search", "Mira")
	sim.advance(1)
	check(D:sees("Arcanist Boots") and not D:sees("Striker's Mark"), "by raider : Mira's items only")
	D:slash("/dw wish")
	sim.advance(1)
	check(D.ns.Hub.Current() == "wishlist" and D:sees("Arcanist Boots") and D:sees("Striker's Mark"), "the Wishlist lists what the guild's raids gave out")
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("loot history: a loot master without Dawnwatch ; a raider writes it down, once ; a raid led from outside the guild is not the guild's", function(sim, check)
	Items(sim)
	local A, B, C, D = Guild(sim, 4)
	sim.extras[#sim.extras + 1] = { name = "Kara Vane", guild = GUILD, level = 60, class = "PALADIN" }
	for _, client in ipairs(sim.clients) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	local master = { name = "Kara Vane" }
	local raid = { A, B, C }
	sim.gargulAward(master, { item = 16812, to = "Song Sky" }, raid)
	sim.advance(5)
	check(#D.ns.LootLog.List() == 0, "nobody writes it down at once : the loot master's own Dawnwatch might")
	sim.advance(120)
	check(#D.ns.LootLog.List() == 1 and D.ns.LootLog.List()[1].to == "Song Sky", "after a short wait a raider's does", #D.ns.LootLog.List())
	check(Sent(A, "GA") + Sent(B, "GA") + Sent(C, "GA") <= 2, "one raider sends it, the others see it arrive", Sent(A, "GA") + Sent(B, "GA") + Sent(C, "GA"))
	-- a pick-up raid led by someone from another guild
	sim.gargulAward({ name = "Stranger Danger" }, { item = 16795, to = "Brann Oakheart" }, raid)
	sim.advance(150)
	check(#D.ns.LootLog.List() == 1 and #A.ns.LootLog.List() == 1, "what a loot master from outside the guild gives is not written down")
	-- Gargul naming players by first name : the roster knows whose
	A.gargulFirstNames = true
	A.raidZone = "Onyxia's Lair"
	sim.gargulAward(A, { item = 16800, to = "Mira Vale" }, raid)
	sim.advance(80)
	local last = D.ns.LootLog.List()[1]
	check(last and last.to == "Mira Vale" and last.raid == "Onyxia's Lair", "a first name and realm become the guildmate's whole name", last and last.to)
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("loot history: an award edited or taken back in Gargul ; an officer takes one out ; an old copy brings nothing back", function(sim, check)
	Items(sim)
	local A, B, C = Guild(sim, 3)
	A.rankIndex, B.rankIndex = 0, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(10)
	local raid = { A, B }
	local boots = sim.gargulAward(A, { item = 16800, to = "Brann Oakheart" }, raid)
	local gloves = sim.gargulAward(A, { item = 16812, to = "Mira Vale" }, raid)
	local crown = sim.gargulAward(A, { item = 16795, to = "Song Sky" }, raid)
	sim.advance(60)
	check(#C.ns.LootLog.List() == 3, "three awards reach the guild")
	-- C goes away with the three as they are
	C:logout()
	sim.gargulEdit(A, boots, { to = "Song Sky", os = true }, raid)
	sim.gargulUnaward(A, gloves, raid)
	sim.advance(60)
	check(B.ns.LootLog.Of("Song Sky")[1] and #B.ns.LootLog.Of("Brann Oakheart") == 0, "another winner : the edit reaches the guild")
	check(#B.ns.LootLog.List() == 2 and #B.ns.LootLog.Of("Mira Vale") == 0, "an award taken back is gone")
	-- an officer takes one out by hand ; a member cannot
	local ok = B.ns.LootLog.Remove(B.ns.LootLog.List()[1].key)
	check(not ok, "a member cannot take an award out")
	B:slash("/dw loothistory")
	A:slash("/dw loothistory")
	sim.advance(1)
	local key
	for _, award in ipairs(A.ns.LootLog.List()) do if award.item == 16795 then key = award.key end end
	check(A.ns.LootLog.Remove(key), "an officer can")
	sim.advance(60)
	check(#B.ns.LootLog.List() == 1 and B.ns.LootLog.List()[1].item == 16800, "it is out for everyone", #B.ns.LootLog.List())
	-- C comes back holding the old copies : they bring nothing back, and C learns what changed
	C:login()
	sim.advance(120)
	check(#C.ns.LootLog.List() == 1 and C.ns.LootLog.List()[1].to == "Song Sky", "the one who was away sees the changes", Keys(C.ns.LootLog.List()))
	check(#A.ns.LootLog.List() == 1 and #B.ns.LootLog.List() == 1, "and their old copies bring nothing back", #A.ns.LootLog.List() .. " " .. #B.ns.LootLog.List())
	for _, client in ipairs({ A, B, C }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("loot history: someone new learns it ; two writing at once both keep theirs ; a full hour goes on in a second sheet ; ninety days kept", function(sim, check)
	Items(sim)
	local A, B = Guild(sim, 2)
	sim.advance(10)
	-- two loot masters in two raids in the same hour, writing at the same moment
	A.raidZone, B.raidZone = "Molten Core", "Onyxia's Lair"
	sim.gargulAward(A, { item = 16800, to = "Brann Oakheart" }, { A })
	sim.gargulAward(B, { item = 16812, to = "Song Sky" }, { B })
	sim.advance(60)
	check(#A.ns.LootLog.List() == 2 and #B.ns.LootLog.List() == 2, "both keep both awards", #A.ns.LootLog.List() .. " " .. #B.ns.LootLog.List())
	check(#A.ns.LootLog.Raids() == 2, "two raids")
	-- a very long hour : more than one sheet takes
	for index = 1, 130 do sim.gargulAward(A, { item = 16800 + index, to = index % 2 == 0 and "Brann Oakheart" or "Song Sky" }, { A }) end
	sim.advance(200)
	check(#B.ns.LootLog.List() == 132, "all of a full hour arrives", #B.ns.LootLog.List())
	check(#B.ns.LootLog.book:List() >= 2, "in more than one sheet", #B.ns.LootLog.book:List())
	-- someone who joins the guild later
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(200)
	check(#C.ns.LootLog.List() == 132, "someone new learns the history", #C.ns.LootLog.List())
	-- ninety days later it is gone
	sim.jump(91 * 86400)
	sim.advance(120)
	check(#C.ns.LootLog.List() == 0 and #C.ns.LootLog.book:List() == 0, "after ninety days the history is let go", #C.ns.LootLog.List())
	for _, client in ipairs({ A, B, C }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)

scenario("loot history: from Gargul's own saved history ; Gargul switched off ; Gargul not installed", function(sim, check)
	Items(sim)
	local A, B = Guild(sim, 2)
	sim.advance(10)
	-- awards A's Gargul made before Dawnwatch listened, in its saved history, read 90 s after login
	local now = math.floor(sim.server)
	A.gargulDB.AwardHistory = {
		["11111111110000000001"] = { checksum = "11111111110000000001", itemID = 16800, awardedTo = "Brann Oakheart-AzerothForever", awardedBy = "Song Sky-AzerothForever", timestamp = now - 3 * 86400 },
		["22222222220000000002"] = { checksum = "22222222220000000002", itemID = 16812, awardedTo = "Song Sky-AzerothForever", awardedBy = "Song Sky-AzerothForever", timestamp = now - 100 * 86400 },
		["33333333330000000003"] = { checksum = "33333333330000000003", itemID = 16795, awardedTo = "Brann Oakheart-AzerothForever", awardedBy = "Stranger Danger-AzerothForever", timestamp = now - 86400 },
	}
	A:reload()
	sim.advance(200)
	check(#B.ns.LootLog.List() == 1 and B.ns.LootLog.List()[1].item == 16800, "the loot master's own awards of the last ninety days are taken in", #B.ns.LootLog.List())
	check(Sent(A, "GA") == 1, "one sheet sent : nothing of the older one, nor of a raid led from outside the guild", Sent(A, "GA"))
	-- switched off : nothing written down
	A.ns.Store.Set("useGargul", false)
	sim.gargulAward(A, { item = 16795, to = "Brann Oakheart" }, { A })
	sim.advance(120)
	check(#B.ns.LootLog.List() == 1, "with the switch off nothing is written down")
	A:slash("/dw loothistory")
	sim.advance(1)
	check(A:sees("switched off on this computer"), "the page says so")
	-- without Gargul : the history is still there to read
	sim.noGargul = true
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(200)
	C:slash("/dw loothistory")
	sim.advance(1)
	check(#C.ns.LootLog.List() == 1 and C:sees("rare and better items guildmates got in dungeons and raids"), "without Gargul : the guild's history, and where it comes from")
	C:slash("/dw diag")
	check(C:said("Gargul not installed"), "/dw diag says it too")
	sim.noGargul = nil
	for _, client in ipairs({ A, B, C }) do check(#client.errors == 0, client.name .. " raised no error", table.concat(client.errors, " | ")) end
end)
