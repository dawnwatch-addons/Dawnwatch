-- Scenarios for 0.24.1 (the user, 2026-12-03 : "guild bank is only showing for characters that opened the gbank
-- themselvves, its not being shard across the whole guild"). Before, a reading went out only at the vault and only
-- for tabs that changed, and anyone else got a copy only by opening the Vault page while someone holding one was
-- online. Now every client asks once after logging in, and a client that hears someone holding newer tabs asks for
-- them. Joined to scenarios.lua by run.py. Every name is invented ; the vault is mock_bank.lua's.

local function Stock(sim)
	sim.items[858], sim.items[2840], sim.items[12360] = "Lesser Healing Potion", "Copper Bar", "Arcanite Bar"
	sim.vault = {
		{ name = "Supplies", slots = { [1] = { 858, "Lesser Healing Potion", 5 }, [8] = { 2840, "Copper Bar", 20 }, [15] = { 12360, "Arcanite Bar", 2 } } },
		{ name = "Raid", slots = { [3] = { 858, "Lesser Healing Potion", 12 } } },
	}
end

local function Tabs(client)
	local count = 0
	for tab = 1, 8 do
		if client.ns.Bank.View(tab) and client.ns.Bank.View(tab).used > 0 then count = count + 1 end
	end
	return count
end

local function Officers(sim)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "PALADIN" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	A.rankIndex, B.rankIndex, C.rankIndex = 0, 1, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	return A, B, C
end

scenario("bank, shared: a guildmate who logs in after the bank was read gets it without opening anything", function(sim, check)
	local A, B, C = Officers(sim)
	Stock(sim)
	C:logout()
	B:openBank()
	sim.advance(30)
	B:closeBank()
	sim.advance(90)
	check(Tabs(B) == 2 and Tabs(A) == 2, "the officer who read it and a guildmate online then both hold both tabs", Tabs(B) .. "/" .. Tabs(A))
	check(Tabs(C) == 0, "a guildmate offline then has nothing yet")
	C:login()
	sim.advance(90)
	check(Tabs(C) == 2, "logging in, they ask the guild once and get both tabs, without opening the Vault page", Tabs(C))
	C:slash("/dw diag")
	check(C:said("Guild bank held here: 2 tabs, the newest read "), "/dw diag says how much of the bank this character holds")

	-- nobody holding a copy is online when they look ; one comes online later
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	A:logout()
	B:logout()
	C:logout()
	sim.advance(60)
	D:slash("/dw bank")
	sim.advance(30)
	check(Tabs(D) == 0 and D:sees("Nobody has read the guild bank with Dawnwatch yet."), "a newcomer looks while nobody holding the bank is online : nothing to show yet")
	D:slash("/dw diag")
	check(D:said("Guild bank held here: nothing yet"), "and /dw diag says nothing is held yet")
	D.ns.Hub.Close()
	B:login()
	sim.advance(90)
	check(Tabs(D) == 2, "an officer holding it logs in : the newcomer hears they hold newer tabs, asks, and gets them", Tabs(D))
	D:slash("/dw bank")
	check(D:sees("Supplies") and D:sees("Raid"), "and the Vault page shows them")
end)

scenario("bank, shared: asking just after the bank went out, with only its reader online, still gets it", function(sim, check)
	local A, B, C = Officers(sim)
	Stock(sim)
	A:logout()
	C:logout()
	sim.advance(10)
	B:openBank()
	sim.advance(15)
	B:closeBank()
	check(Tabs(B) == 2, "the reader holds both tabs and has told them (to nobody online)")
	C:login()
	sim.advance(40)
	check(Tabs(C) == 0, "a guildmate who asked less than a minute after they went out waits")
	sim.advance(60)
	check(Tabs(C) == 2, "but gets both once the minute has passed, not nothing", Tabs(C))
end)

-- How many messages of that pattern the clients sent since the marks (Marks(clients) taken before).
local function Marks(clients)
	local out = {}
	for index, client in ipairs(clients) do out[index] = #client.sent end
	return out
end
local function Count(clients, marks, pattern)
	local count = 0
	for index, client in ipairs(clients) do
		for n = marks[index] + 1, #client.sent do
			if client.sent[n].text:find(pattern) then count = count + 1 end
		end
	end
	return count
end

scenario("bank, shared: nothing sent to whoever is up to date ; one ask is enough for everyone behind", function(sim, check)
	local A, B, C = Officers(sim)
	Stock(sim)
	B:openBank()
	sim.advance(30)
	B:closeBank()
	sim.advance(90)
	check(Tabs(A) == 2 and Tabs(C) == 2, "everyone online holds the reading")

	-- an up-to-date guildmate logs in again : they ask once, and nothing is sent back
	C:logout()
	sim.advance(10)
	C:login()
	local marks = Marks({ A, B, C }) -- (a login starts the client's list of sent messages afresh)
	sim.advance(90)
	check(Tabs(C) == 2 and Count({ C }, { marks[3] }, "^1%^BQ%^") == 1, "logging in again, they ask once and still hold it")
	check(Count({ A, B }, { marks[1], marks[2] }, "^1%^B[VS]%^") == 0, "holding the newest already, nothing is sent back to them")

	-- two guildmates behind, an officer holding newer tabs logs in : one of them asks, the answer serves both
	A:logout()
	C:logout()
	B:logout()
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	local E = sim.client("Ayla Brightwood", { guild = GUILD, class = "ROGUE" })
	sim.advance(90)
	check(Tabs(D) == 0 and Tabs(E) == 0, "two newcomers, nobody holding the bank online")
	-- their waits pinned : the second comes after the first ask and before its answer (at least 1 s), whatever the
	-- random numbers (0.34.0 : more draws elsewhere moved them apart, and the answer came before the second wait ended)
	D.ns.Config.BANK_BEHIND_MIN, D.ns.Config.BANK_BEHIND_MAX = 2, 2
	E.ns.Config.BANK_BEHIND_MIN, E.ns.Config.BANK_BEHIND_MAX = 2.6, 2.6
	marks = Marks({ D, E })
	B:login()
	local before = #B.sent
	sim.advance(120)
	check(Tabs(D) == 2 and Tabs(E) == 2, "the officer logs in : both newcomers get both tabs", Tabs(D) .. "/" .. Tabs(E))
	check(Count({ D, E }, marks, "^1%^BQ%^") == 1, "one of them asked ; the other saw that ask cover them", Count({ D, E }, marks, "^1%^BQ%^"))
	check(Count({ B }, { before }, "^1%^BV%^1%^") == 1, "the officer sent tab 1 once, for both", Count({ B }, { before }, "^1%^BV%^1%^"))
end)
