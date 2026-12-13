-- Scenarios for the guild bank : reading it at the vault, telling the guild, asking the officers for something.
-- Joined to scenarios.lua by run.py. The vault is mock_bank.lua's ; ranks are mock_officers.lua's.

local function Vault(sim)
	sim.items[858], sim.items[2840], sim.items[12360] = "Lesser Healing Potion", "Copper Bar", "Arcanite Bar"
	sim.vault = {
		{ name = "Supplies", slots = { [1] = { 858, "Lesser Healing Potion", 5 }, [2] = { 858, "Lesser Healing Potion", 5 }, [9] = { 2840, "Copper Bar", 20 } } },
		{ name = "Officers", officers = true, slots = { [3] = { 12360, "Arcanite Bar", 2 } } },
	}
end

local function Ranked(sim)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 1, 3, 3
	for _, client in ipairs({ A, B, C, D }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	return A, B, C, D
end

local function Sent(client, from, kind)
	local count = 0
	for index = from + 1, #client.sent do
		if client.sent[index].text:find("^1%^" .. kind .. "%^") then count = count + 1 end
	end
	return count
end

local function Row(sim, client, text)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and rawget(widget, "name") and widget.name._text == text then return widget end
	end
end

scenario("bank: the stock is read at the vault, tab by tab, and told to the guild", function(sim, check)
	local A, B, C, D = Ranked(sim)
	Vault(sim)
	C:slash("/dw bank")
	check(C:sees("Nobody has read the guild bank with Dawnwatch yet."), "before anyone has read the bank, the page says how it gets read")
	check(C:button("Bank") ~= nil and C.ns.Hub.Current() == "bank", "the Bank section stands in the sidebar ; /dw bank opens its vault")
	C:slash("/dw stock")
	check(C.ns.Hub.Current() == "bankstock" and C:sees("Nobody has read the guild bank with Dawnwatch yet."), "/dw stock opens the list, which says the same")

	-- an officer opens the bank
	local before = #B.sent
	B:openBank()
	sim.advance(5)
	local read = B.ns.Bank.lastRead
	check(read.tabs == 2 and read.changed == 2 and #B.bankAsked == 2, "opening the bank asks for each tab once and reads both", tostring(read.tabs) .. "/" .. tostring(read.changed) .. " " .. #B.bankAsked)
	local stock = B.ns.Bank.Stock()
	check(#stock == 3 and stock[1].name == "Arcanite Bar" and stock[1].count == 2 and stock[2].name == "Copper Bar" and stock[2].count == 20
		and stock[3].name == "Lesser Healing Potion" and stock[3].count == 10 and stock[3].tabs == "Supplies", "stacks of the same item are summed ; the list says which tab", #stock)
	check(Sent(B, before, "BS") == 0, "nothing is told while the slots may still be changing")
	sim.advance(15)
	check(Sent(B, before, "BS") == 2, "then each tab is told to the guild in one short message", Sent(B, before, "BS"))
	check(#C.ns.Bank.Stock() == 3 and C.ns.Bank.CountOf(858) == 10, "a guildmate far from any vault holds the same stock")
	local tabs = C.ns.Bank.Tabs()
	check(#tabs == 2 and tabs[1].name == "Supplies" and tabs[1].by == "Brann Oakheart" and tabs[2].name == "Officers", "with who read each tab")
	C.ns.Hub.Refresh()
	check(C:sees("Lesser Healing Potion") and C:sees("Supplies: 2 items, read by Brann ") and C:sees("10 in the bank (Supplies)") == false,
		"the page lists it ; the first item is selected")
	Row(sim, C, "Lesser Healing Potion"):Click()
	check(C:sees("10 in the bank (Supplies)"), "a selected item shows how many and where")
	C:type("bank-search", "copper")
	check(C:sees("Copper Bar") and not C:sees("Arcanite Bar") and C:sees("1 item"), "the search narrows the list")
	C:type("bank-search", "")

	-- a member who may not view the officers' tab reads the bank : that tab is left as it was
	before = #C.sent
	C:openBank()
	sim.advance(5)
	check(C.ns.Bank.lastRead.tabs == 1 and C.ns.Bank.lastRead.changed == 0 and #C.bankAsked == 1, "a member reads only the tabs they may view", C.ns.Bank.lastRead.tabs)
	check(C.ns.Bank.CountOf(12360) == 2, "the tab they cannot view is left as the officer read it")
	sim.advance(15)
	check(Sent(C, before, "BS") == 0, "an unchanged tab is not told again")
	-- the contents change while the bank is open
	sim.vault[1].slots[2] = nil
	sim.vault[1].slots[20] = { 2840, "Copper Bar", 5 }
	C:fire("GUILDBANKBAGSLOTS_CHANGED")
	sim.advance(15)
	check(C.ns.Bank.CountOf(858) == 5 and A.ns.Bank.CountOf(858) == 5 and A.ns.Bank.CountOf(2840) == 25 and B.ns.Bank.CountOf(858) == 5,
		"a change seen at the vault reaches everyone", A.ns.Bank.CountOf(858))
	check(A.ns.Bank.Tabs()[1].by == "Mira Vale" and A.ns.Bank.Tabs()[2].by == "Brann Oakheart", "each tab names its newest reader")
	C:closeBank()
	check(not C.ns.Bank.AtVault() and C.ns.Bank.Read().problem ~= nil, "with the bank closed nothing is read")

	-- the game does not answer for a tab : it is not taken for empty
	D.bankDeaf = { [1] = true }
	D.rankIndex = 1
	D:openBank()
	sim.advance(8)
	check(D.ns.Bank.lastRead.tabs == 1 and D.ns.Bank.CountOf(858) == 5, "a tab the game did not answer for is not taken for empty", D.ns.Bank.lastRead.tabs)
	-- counts the game hides
	D:closeBank()
	D.bankDeaf, D.bankHidden = nil, true
	D:openBank()
	sim.advance(8)
	check(D.ns.Bank.lastRead.tabs == 0 and D.ns.Bank.CountOf(2840) == 25 and #D.errors == 0, "counts the game hides are no reading, and raise nothing", D.ns.Bank.lastRead.tabs)
	D:closeBank()
	D.bankHidden, D.rankIndex = nil, 3

	-- what the guild channel may carry
	local P = A.ns.Protocol
	local now = math.floor(sim.server)
	A:hear("Tolen Ash", P.Encode("BS", { tab = 1, rev = now + 5000, part = 1, total = 1, name = "Supplies", body = "1:1" }))
	check(A.ns.Bank.CountOf(858) == 5 and A.ns.Bank.rejected["dated ahead"] == 1, "a reading dated ahead is refused")
	A:hear("Tolen Ash", P.Encode("BS", { tab = 1, rev = 5, part = 1, total = 1, name = "Supplies", body = "1:1" }))
	check(A.ns.Bank.CountOf(858) == 5 and A.ns.Bank.rejected["not newer"] == 1, "an older one too")
	A:hear("Tolen Ash", P.Encode("BS", { tab = 1, rev = now + 60, part = 1, total = 1, name = "Supplies", body = "junk" }))
	check(A.ns.Bank.CountOf(858) == 5 and A.ns.Bank.rejected["unreadable"] == 1, "and one that does not read as items and counts")
	A:hear("Tolen Ash", P.Encode("BS", { tab = 1, rev = now + 61, part = 1, total = 2, name = "Supplies", body = "1:1" }))
	check(A.ns.Bank.CountOf(858) == 5, "half a reading changes nothing")

	-- it survives a reload ; a newcomer gets it from one holder, not from all
	A:reload()
	sim.advance(2)
	check(A.ns.Bank.CountOf(858) == 5 and A.ns.Bank.CountOf(12360) == 2, "the stock is kept across a reload")
	local marks = {}
	for _, client in ipairs({ A, B, C, D }) do marks[client] = #client.sent end
	local E = sim.client("Edda Stone", { guild = GUILD })
	E.rankIndex = 3
	sim.advance(45)
	local answers = 0
	for client, mark in pairs(marks) do answers = answers + Sent(client, mark, "BS") end
	check(E.ns.Bank.CountOf(858) == 5 and E.ns.Bank.CountOf(12360) == 2, "a newcomer gets the stock after logging in, without looking (0.24.1 ; before, only by looking)")
	check(answers == 2, "each tab answered by one holder only, however many hold it", answers)
	E:slash("/dw bank")
	sim.advance(20)
	check(not E:sees("Nobody has read the guild bank with Dawnwatch yet.") and Sent(E, 0, "BQ") == 1, "the page shows it ; looking again so soon asks nobody", Sent(E, 0, "BQ"))
	-- (0.25.1 : checked here, about a minute after the ask at login ; at the scenario's end it was two minutes and a
	-- few seconds after it, by the random waits at login, and passed or failed by them)
	local asks = #E.sent
	E.ns.Hub.Refresh()
	E:slash("/dw home")
	E:slash("/dw bank")
	sim.advance(5)
	check(Sent(E, asks, "BQ") == 0, "and the guild is not asked again within two minutes")
	E.ns.Hub.Close()
	-- a holder whose answer still waits in its queue hears another holder's : its own is taken back
	-- (past the time a tab is not sent twice in : which holder answered above is the random wait's choice)
	sim.advance(61)
	B.lockdown = true
	B:hear("Edda Stone", P.Encode("BQ", { have = "" }))
	sim.advance(10)
	local waiting = B.ns.Comms.Waiting()
	local first = B.ns.Bank.Tabs()[1]
	B:hear("Song Sky", P.Encode("BS", { tab = 1, rev = first.rev, part = 1, total = 1, name = "Supplies", body = "1:1" }))
	-- (0.20.0 : a tab's answer is two messages, slot by slot and the summary : both are taken back)
	check(waiting >= 4 and B.ns.Comms.Waiting() == waiting - 2 and B.ns.Bank.CountOf(858) == 5, "an answer still queued is taken back when another holder answers first",
		waiting .. " -> " .. B.ns.Comms.Waiting())
	B:hear("Song Sky", P.Encode("BS", { tab = 2, rev = 5, part = 1, total = 1, name = "Officers", body = "1:1" }))
	check(B.ns.Comms.Waiting() == waiting - 2, "but not when the other's reading is older than this copy")
	B.lockdown = false
	sim.advance(5)
	for _, client in ipairs({ A, B, C, D, E }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("bank: a member asks, the officers answer, the asker confirms", function(sim, check)
	local A, B, C, D = Ranked(sim)
	Vault(sim)
	B:openBank()
	sim.advance(20)
	B:closeBank()

	-- asked from the stock list
	C:slash("/dw stock")
	Row(sim, C, "Lesser Healing Potion"):Click()
	C:type("bank-amount", "3")
	C:type("bank-note", "for the raid")
	C:click("Ask the Bank")
	sim.advance(3)
	local request = B.ns.Bank.Requests()[1]
	check(request ~= nil and request.item == "Lesser Healing Potion" and request.amount == 3 and request.itemId == 858 and request.owner == "Mira Vale" and request.note == "for the raid",
		"a request made from the stock list carries the item, how many and what for")
	check(B:said("Mira Vale asks the bank for 3 Lesser Healing Potion") and A:said("Mira Vale asks the bank for 3 Lesser Healing Potion") and not D:said("asks the bank"),
		"the officers are told in chat ; a member is not")
	check(B.ns.Bank.Waiting() == 1 and D.ns.Bank.Waiting() == 0 and C.ns.Bank.Waiting() == 0, "it waits for an officer, and for nobody else")
	B:slash("/dw bankrequests")
	check(B:sees("3 Lesser Healing Potion") and B:sees("In the bank now: 10.") and B:sees("No officer has answered yet.") and B:sees("\"for the raid\""), "an officer sees the request and what the bank holds")
	check(B:button("I'll Get It") ~= nil and B:button("Sent") ~= nil and B:button("Refuse") ~= nil and B:button("I Received It") == nil, "with the officer's answers to give")
	D:slash("/dw bankrequests")
	check(D:button("I'll Get It") == nil and D:button("I Received It") == nil and D:button("Whisper") ~= nil, "a member sees it without those buttons")
	C:slash("/dw bankrequests")
	check(C:button("I Received It") ~= nil and C:button("Withdraw Request") ~= nil and C:button("I'll Get It") == nil, "the asker may confirm or withdraw")

	-- nobody but an officer answers
	local ok, why = D.ns.Bank.Reply(request.id, "S", "")
	check(not ok and why:find("Only officers"), "a member cannot answer a bank request", why)
	local P = A.ns.Protocol
	local now = math.floor(sim.server)
	A:hear("Tolen Ash", P.Encode("BA", { id = request.id, rev = now + 5, verdict = "S", word = "trust me" }))
	check(A.ns.Bank.StateOf(A.ns.Bank.Get(request.id)) == "open" and A.ns.Bank.book.rejected["not an officer"] == 1, "nor forge an answer")

	-- the officer answers
	B:click("I'll Get It")
	sim.advance(2)
	check(C:said("Brann Oakheart will get it: your bank request for 3 Lesser Healing Potion.") and C.ns.Bank.StateOf(C.ns.Bank.Get(request.id)) == "taken", "the asker hears that an officer will get it")
	check(B.ns.Bank.Waiting() == 0 and A.ns.Bank.Waiting() == 0, "and it no longer waits for an officer")
	B:type("bank-word", "in the mail")
	B:click("Sent")
	sim.advance(2)
	check(C:said("Brann Oakheart sent it: your bank request for 3 Lesser Healing Potion (\"in the mail\").") and C.ns.Bank.StateOf(C.ns.Bank.Get(request.id)) == "sent", "then that it was sent, with the officer's word")
	check(C.ns.Bank.Waiting() == 1, "now it waits for the asker")
	C.ns.Hub.Refresh()
	check(C:sees("Brann Oakheart sent it: \"in the mail\"") and C:sees("This request is sent."), "the page shows what was said")
	C:click("I Received It")
	sim.advance(2)
	check(B.ns.Bank.Get(request.id).status == "D" and B.ns.Bank.StateOf(B.ns.Bank.Get(request.id)) == "received" and C.ns.Bank.Waiting() == 0, "the asker's confirmation closes it for everyone")
	ok = B.ns.Bank.Reply(request.id, "N", "")
	check(not ok, "a closed request takes no more answers")

	-- typed by hand, refused, withdrawn
	D:slash("/dw bankrequests")
	D:type("bankask-item", "Thorium Bar")
	D:type("bankask-amount", "40")
	D:type("bankask-note", "")
	D:click("Ask the Bank")
	sim.advance(3)
	local second = A.ns.Bank.Requests()[1]
	check(second.item == "Thorium Bar" and second.amount == 40 and second.itemId == 0, "something not in the stock list can be asked for by name")
	A:slash("/dw bankrequests")
	A:type("bank-word", "none left")
	A:click("Refuse")
	sim.advance(2)
	check(D:said("Song Sky said no: your bank request for 40 Thorium Bar (\"none left\").") and D.ns.Bank.StateOf(D.ns.Bank.Get(second.id)) == "refused", "an officer refuses with a word")
	B.ns.Bank.Reply(second.id, "A", "found some")
	sim.advance(2)
	check(D.ns.Bank.StateOf(D.ns.Bank.Get(second.id)) == "taken", "the newest officer's word is the one that stands")
	D:click("Withdraw Request")
	sim.advance(2)
	check(A.ns.Bank.Get(second.id).status == "X" and A.ns.Bank.StateOf(A.ns.Bank.Get(second.id)) == "withdrawn", "the asker withdraws it")
	check(D.ns.Bank.Ask({ item = "" }) == nil, "an empty request is not sent")

	-- an officer who is one no longer : their word no longer counts
	local third = C.ns.Bank.Ask({ item = "Copper Bar", itemId = 2840, amount = 5 })
	sim.advance(3)
	B.ns.Bank.Reply(third, "S", "")
	sim.advance(2)
	check(C.ns.Bank.StateOf(C.ns.Bank.Get(third)) == "sent", "an officer's answer stands")
	A.ns.Officers.Configure({ officerRank = 0 })
	sim.advance(3)
	check(C.ns.Bank.StateOf(C.ns.Bank.Get(third)) == "open" and #C.ns.Bank.Replies(C.ns.Bank.Get(third)) == 0, "until they are an officer no longer")
	B.ns.Hub.Refresh()
	B:slash("/dw bankrequests")
	check(B:button("I'll Get It") == nil, "and the officer's buttons leave their page")
	-- whisper, reload
	B:click("Whisper")
	sim.advance(0.5)
	check(B.chatBox.target == "Mira Vale" and B.chatBox.text == "About your bank request for 5 Copper Bar: ", "Whisper drafts a whisper to the asker", B.chatBox.text)
	C:reload()
	sim.advance(2)
	check(C.ns.Bank.Get(third) ~= nil and C.ns.Bank.Get(third).amount == 5, "requests are kept across a reload")
	for _, client in ipairs({ A, B, C, D }) do check(#client.errors == 0, client.name .. " raised no error") end
end)

scenario("bank: a full tab travels in several messages, and arrives whole or not at all", function(sim, check)
	local A, B, C = Ranked(sim)
	local slots = {}
	for slot = 1, 98 do
		sim.items[40000 + slot] = "Thing " .. slot
		slots[slot] = { 40000 + slot, "Thing " .. slot, slot }
	end
	sim.vault = { { name = "Everything", slots = slots } }
	local before = #B.sent
	B:openBank()
	sim.advance(30)
	local parts, longest = {}, 0
	for index = before + 1, #B.sent do
		local text = B.sent[index].text
		if text:find("^1%^BS%^") then
			parts[#parts + 1] = text
			longest = math.max(longest, #text)
		end
	end
	check(#parts >= 3 and longest <= 255, "98 different items take several messages, none longer than the game allows", #parts .. " parts, longest " .. longest)
	check(#C.ns.Bank.Stock() == 98 and C.ns.Bank.CountOf(40098) == 98 and C.ns.Bank.CountOf(40001) == 1, "and arrive whole", #C.ns.Bank.Stock())
	-- someone who hears all but one part holds nothing of it ; the last part completes it
	local E = sim.client("Edda Stone", { guild = GUILD })
	E.rankIndex = 3
	E.lockdown = true -- (0.24.1) its own messages held : it asks nobody after logging in, and hears only what it is handed
	sim.advance(45)
	for index = 1, #parts - 1 do E:hear("Brann Oakheart", parts[index]) end
	check(#E.ns.Bank.Stock() == 0, "all but one part is no reading")
	E:hear("Brann Oakheart", parts[#parts])
	check(#E.ns.Bank.Stock() == 98, "the last part completes it")
	-- parts of a reading that never completes are forgotten
	local F = sim.client("Finn Alder", { guild = GUILD })
	F.rankIndex = 3
	F.lockdown = true
	sim.advance(45)
	for index = 1, #parts - 1 do F:hear("Brann Oakheart", parts[index]) end
	sim.advance(200)
	F:hear("Brann Oakheart", parts[#parts])
	check(#F.ns.Bank.Stock() == 0, "parts left waiting more than two minutes are dropped, and a late last part completes nothing")
	-- a tab renamed at the vault keeps its reading
	local rev = B.ns.Bank.Tabs()[1].rev
	sim.vault[1].name = "All of it"
	B:fire("GUILDBANKBAGSLOTS_CHANGED")
	sim.advance(3)
	check(B.ns.Bank.Tabs()[1].name == "All of it" and B.ns.Bank.Tabs()[1].rev == rev, "a tab renamed at the vault takes the new name without counting as changed")
	-- no tabs at all
	B:closeBank()
	sim.vault = {}
	B:openBank()
	sim.advance(3)
	check(B.ns.Bank.Read().problem == "the game showed no bank tabs" and #B.ns.Bank.Stock() == 98, "a bank that shows no tabs is no reading")
	for _, client in ipairs({ A, B, C, E, F }) do check(#client.errors == 0, client.name .. " raised no error") end
end)
