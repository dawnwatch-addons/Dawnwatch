-- Scenarios for 0.20.0 (the user, 2026-11-24 : "lets work on the guild bank screen, let's make it show the actual
-- items in the bank in an interface, and give the ability to rqeuest items just like kinfolk, and also it should
-- import the data from kinfolk such as requests"). Joined to scenarios.lua by run.py. Every name is invented.
-- The vault is mock_bank.lua's, ranks mock_officers.lua's, KinFolk's saved data mock_zbridges.lua's.

local function Items(sim)
	sim.items[858], sim.items[2840], sim.items[12360], sim.items[13444] = "Lesser Healing Potion", "Copper Bar", "Arcanite Bar", "Major Mana Potion"
end

local function Vault(sim)
	Items(sim)
	sim.vault = {
		{ name = "Supplies", slots = { [1] = { 858, "Lesser Healing Potion", 5 }, [2] = { 858, "Lesser Healing Potion", 5 }, [8] = { 2840, "Copper Bar", 20 },
			[15] = { 12360, "Arcanite Bar", 2 } } },
		{ name = "Potions", slots = { [98] = { 13444, "Major Mana Potion", 3 } } },
	}
end

-- Corin Vale the Guild Master, Brann Oakheart an officer, Mira Vale a member, Tolen Ash of a rank named Banker.
local function Guildmates(sim)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "PALADIN" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 1, 3, 2
	D.rankName = "Guild Banker"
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

-- The Vault page's button for slot n.
local function SlotOf(sim, client, slot)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and rawget(widget, "dwSlot") == slot and sim.visible(widget) then return widget end
	end
end

-- The Requests page's row whose request (or KinFolk request) passes `match`.
local function RequestRow(sim, client, match)
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and (item.request or item.kin) and match(item) then return widget end
	end
end

scenario("bank, vault: each tab slot by slot where the game's bank window puts it, and asked for from there", function(sim, check)
	local A, B, C, D = Guildmates(sim)
	Vault(sim)
	C:slash("/dw bank")
	check(C.ns.Hub.Current() == "bank" and C:sees("Nobody has read the guild bank with Dawnwatch yet.") and SlotOf(sim, C, 1) == nil,
		"/dw bank opens the vault ; before anyone has read the bank it says how it gets read, and shows no slots")

	-- an officer reads the bank : slot by slot, told to the guild slot by slot and as a summary
	local before = #B.sent
	B:openBank()
	sim.advance(20)
	B:closeBank()
	local view = B.ns.Bank.View(1)
	check(view and view.ordered and view.used == 4 and view.slots[8].item == 2840 and view.slots[8].count == 20 and view.slots[15].item == 12360 and view.slots[3] == nil,
		"the reader keeps each slot as it is in the vault")
	check(Sent(B, before, "BV") == 2 and Sent(B, before, "BS") == 2, "each tab is told slot by slot, and as a summary for an older Dawnwatch", Sent(B, before, "BV") .. "/" .. Sent(B, before, "BS"))
	view = C.ns.Bank.View(1)
	check(view and view.ordered and view.slots[1].count == 5 and view.slots[2].count == 5 and view.slots[8].item == 2840 and view.by == "Brann Oakheart",
		"a guildmate far from the vault holds the same slots")

	-- the page : the game's arrangement, the tabs, a tooltip
	C.ns.Hub.Refresh()
	local first, eighth, fifteenth = SlotOf(sim, C, 1), SlotOf(sim, C, 8), SlotOf(sim, C, 15)
	check(first and first.held and first.held.item == 858 and first.count._text == "5" and eighth.held.item == 2840 and fifteenth.held.item == 12360 and SlotOf(sim, C, 3).held == nil,
		"each slot shows its item and count ; an empty one shows nothing")
	check(first._points.TOPLEFT[2] == 134 and first._points.TOPLEFT[3] == -28 and SlotOf(sim, C, 7)._points.TOPLEFT[3] == -28 - 6 * 37
		and eighth._points.TOPLEFT[2] == 134 + 37 and eighth._points.TOPLEFT[3] == -28 and fifteenth._points.TOPLEFT[2] == 134 + 2 * 37 + 6,
		"slots 1 to 7 go down the first column, 8 starts its second, 15 the next column, as in the game's bank window")
	check(C:sees("Supplies: 4 of 98 slots") and C:button("Supplies") ~= nil and C:button("Potions") ~= nil and C:sees("Read by Brann "), "the tab, its slots used, the tabs to choose, and whose reading it is")
	-- pointed at anywhere on it, not only at its rim (0.20.1, the user: "they dont show up unless you mousover on a
	-- precise section of the item") : the slot takes the mouse, not the icon lying over it
	local middle, middleLines = C:pointAt(eighth)
	local corner, cornerLines = C:pointAt(eighth, 12, -12)
	check(middle == eighth and corner == eighth and middleLines and middleLines[1] == "item:2840" and middleLines[2] == "20 in the bank"
		and cornerLines and cornerLines[1] == "item:2840",
		"pointed at anywhere on it, a slot shows the game's tooltip for its item and how many the bank holds",
		middle and (rawget(middle, "dwLook") or middle._kind) or "nothing")
	C:click("Potions")
	check(SlotOf(sim, C, 98).held and SlotOf(sim, C, 98).held.item == 13444 and SlotOf(sim, C, 98)._points.TOPLEFT[2] == 134 + 13 * 37 + 6 * 6
		and SlotOf(sim, C, 98)._points.TOPLEFT[3] == -28 - 6 * 37 and C:sees("Potions: 1 of 98 slots"), "another tab, its last slot in the far corner")
	C:click("Supplies")
	-- the search
	C:type("vault-search", "copper")
	check(SlotOf(sim, C, 8)._alpha == 1 and SlotOf(sim, C, 1)._alpha < 1 and C:button("Supplies  (1)") ~= nil, "the search lights what matches, dims the rest, and counts the matches in each tab")
	C:type("vault-search", "")
	-- shift-click links it in chat
	C.shift = true
	C.chatBox.text = ""
	SlotOf(sim, C, 8):Click("LeftButton")
	C.shift = false
	check(C.chatBox.text:find("|Hitem:2840", 1, true) ~= nil and C:sees("Click an item to ask for it"), "a shift-click puts the item's link in the chat line, and chooses nothing", C.chatBox.text)

	-- asked for from the vault, as in KinFolk : no more than the bank holds, one open request an item
	SlotOf(sim, C, 1):Click("LeftButton")
	check(C:sees("Lesser Healing Potion") and C:sees("10 in the bank (Supplies). Ask for 1 to 10."), "a click chooses the item : what the bank holds of it")
	C:type("vault-amount", "11")
	C:click("Ask the Bank")
	sim.advance(3)
	check(#B.ns.Bank.Requests() == 0 and C:sees("The bank holds 10 Lesser Healing Potion"), "more than the bank holds is not asked for")
	C:type("vault-amount", "3")
	C:type("vault-note", "for the raid")
	C:click("Ask the Bank")
	sim.advance(3)
	local request = B.ns.Bank.Requests()[1]
	check(request and request.item == "Lesser Healing Potion" and request.itemId == 858 and request.amount == 3 and request.note == "for the raid" and request.owner == "Mira Vale",
		"the request carries the item, how many and what for")
	check(C:sees("Asked the bank for 3 Lesser Healing Potion"), "the page says it was asked")
	SlotOf(sim, C, 2):Click("LeftButton")
	C:click("Ask the Bank")
	sim.advance(3)
	check(#B.ns.Bank.Requests() == 1 and C:sees("You already asked for Lesser Healing Potion"), "one open request an item")

	-- a rank named Banker answers, as officers do
	check(D:said("Mira Vale asks the bank for 3 Lesser Healing Potion") and not A.ns.Bank.MayAnswer("Mira Vale") and D.ns.Bank.AmBanker() and D.ns.Bank.Waiting() == 1,
		"a guildmate of a rank named Banker is told, and it waits for them")
	D:slash("/dw bankrequests")
	check(D:button("I'll Get It") ~= nil and D:button("Sent") ~= nil, "and they have the answers to give")
	D:click("I'll Get It")
	sim.advance(2)
	check(C:said("Tolen Ash will get it: your bank request for 3 Lesser Healing Potion.") and C.ns.Bank.StateOf(C.ns.Bank.Get(request.id)) == "taken", "a banker's answer stands")
	local ok, why = C.ns.Bank.Reply(request.id, "S", "")
	check(not ok and why:find("officers and bankers", 1, true), "a member answers nothing", why)

	-- an older Dawnwatch's summary : the items packed by name, the order not known ; the slots, when they come, win
	local E = sim.client("Edda Stone", { guild = GUILD })
	E.rankIndex = 3
	E.lockdown = true -- (0.24.1) its own messages held : it asks nobody after logging in, and hears only what it is handed
	sim.advance(45)
	local summary, slots = {}, {}
	for index = before + 1, #B.sent do
		local text = B.sent[index].text
		if text:find("^1%^BS%^") then summary[#summary + 1] = text end
		if text:find("^1%^BV%^") then slots[#slots + 1] = text end
	end
	for _, text in ipairs(summary) do E:hear("Brann Oakheart", text) end
	view = E.ns.Bank.View(1)
	check(view and not view.ordered and view.slots[1].item == 12360 and view.slots[2].item == 2840 and view.slots[3].item == 858 and view.slots[3].count == 10,
		"a tab heard only as a summary is packed by name, its stacks summed")
	E:slash("/dw bank")
	check(E:sees("packed by name") and E:sees("Read by an older Dawnwatch: the order in the vault is not known."), "and the page says the order is not known")
	for _, text in ipairs(slots) do E:hear("Brann Oakheart", text) end
	check(E.ns.Bank.View(1).ordered and E.ns.Bank.View(1).slots[8].item == 2840, "the same reading slot by slot then takes its place")

	-- the same items moved at the vault : a change, told again
	sim.vault[1].slots[3], sim.vault[1].slots[1] = sim.vault[1].slots[1], nil
	before = #B.sent
	B:openBank()
	sim.advance(20)
	B:closeBank()
	check(B.ns.Bank.lastRead.changed == 1 and Sent(B, before, "BV") == 1 and C.ns.Bank.View(1).slots[3] and C.ns.Bank.View(1).slots[1] == nil,
		"an item moved to another slot counts as a change, and the guild sees it there")

	-- what the channel may carry
	local P = A.ns.Protocol
	local now = math.floor(sim.server)
	C:hear("Edda Stone", P.Encode("BV", { tab = 1, rev = now + 60, part = 1, total = 1, name = "Supplies", body = "1:nu:1,1:nu:1" }))
	check(C.ns.Bank.View(1).slots[3] ~= nil and C.ns.Bank.rejected["unreadable"] == 1, "a layout naming one slot twice is refused")
	C:hear("Edda Stone", P.Encode("BV", { tab = 1, rev = now + 61, part = 1, total = 1, name = "Supplies", body = "2r:nu:1" }))
	check(C.ns.Bank.rejected["unreadable"] == 2, "and one past slot 98")
	C:reload()
	sim.advance(2)
	check(C.ns.Bank.View(1).ordered and C.ns.Bank.View(1).slots[3].item == 858, "the slots are kept across a reload")
	for _, client in ipairs({ A, B, C, D, E }) do check(#client.errors == 0, client.name .. " raised no error", client.errors[1]) end
end)

scenario("bank, KinFolk: its vault, its list and its requests show beside Dawnwatch's, read on this computer only", function(sim, check)
	Items(sim)
	local now = math.floor(sim.server)
	local kin = {
		community = true,
		crafters = { ["edda stone"] = { name = "Edda Stone", professions = { Blacksmithing = { skill = 210, recipes = { "Copper Chain Belt" } } } } },
		bankLayout = { at = now - 600, by = "Brann Oakheart", tabs = { [1] = { tab = 1, name = "Supplies", used = 2, slots = {
			[1] = { l = "|cffffffff|Hitem:858::::::::60:::::|h[Lesser Healing Potion]|h|r", c = 7 }, [9] = { l = "item:2840", c = 4 } } },
			[2] = { tab = 2, name = "Junk", used = 1, slots = { [120] = { l = "item:2840", c = 1 } } } } },
		bankStock = { at = now - 600, by = "Brann Oakheart", items = { ["Lesser Healing Potion"] = { id = 858, c = 7 }, ["Copper Bar"] = { id = 2840, c = 4 } } },
		bankRequests = {
			["tolen ash:1:1"] = { id = "tolen ash:1:1", by = "Tolen Ash", item = "Copper Bar", itemID = 2840, amount = 2, reason = "for my belt", state = "waiting", at = now - 300, rev = 1, history = {} },
			["edda stone:2:2"] = { id = "edda stone:2:2", by = "Edda Stone", item = "Lesser Healing Potion", itemID = 858, amount = 1, reason = "levelling", state = "approved", at = now - 900,
				decider = "Brann Oakheart", decidedAt = now - 800, rev = 2, history = {} },
			["edda stone:3:3"] = { id = "edda stone:3:3", by = "Edda Stone", item = "Copper Bar", itemID = 2840, amount = 9, reason = "old", state = "declined", at = now - 9 * 86400,
				decider = "Brann Oakheart", decidedAt = now - 8 * 86400, note = "none left", rev = 2, history = {} },
			["broken"] = { by = "Edda Stone", item = 5, amount = "lots", state = "waiting" },
		},
	}
	sim.addons["Corin Vale"] = { kinfolk = kin }
	local A, B, C, D = Guildmates(sim)
	sim.vault = { { name = "Supplies", slots = { [1] = { 858, "Lesser Healing Potion", 5 }, [8] = { 2840, "Copper Bar", 20 } } } }

	-- KinFolk 0.18.30 keeps what guildmates told it under `community` : the recipes are found there
	check(#A.ns.Bridges.KinFolkCrafters() == 1 and A.ns.Bridges.KinFolkCrafters()[1].name == "Edda Stone", "KinFolk's crafters are read from where 0.18.30 keeps them")

	-- before any Dawnwatch reading : KinFolk's vault, slot by slot
	local view = A.ns.Bank.View(1)
	check(view and view.kinfolk and view.ordered and view.slots[1].item == 858 and view.slots[1].count == 7 and view.slots[9].item == 2840 and view.slots[9].link == "item:2840"
		and view.slots[1].link == "item:858::::::::60:::::", "with nothing read by Dawnwatch, KinFolk's reading of the vault is shown, slot by slot with its links")
	check(A.ns.Bank.CountOf(858) == 7 and #A.ns.Bank.Stock() == 2, "and counted, on the item list and the plan too")
	check(A.ns.Bank.View(2) == nil and A.ns.Bank.CountOf(2840) == 4, "a KinFolk tab with a slot past the vault's 98 is passed over")
	A:slash("/dw bank")
	check(A:sees("From KinFolk: read by Brann ") and SlotOf(sim, A, 9).held.item == 2840, "the vault page says it is KinFolk's reading")
	check(C.ns.Bank.View(1) == nil, "a guildmate without KinFolk has none of it : nothing read from KinFolk is sent")

	-- a newer reading by Dawnwatch takes its place ; a newer one by KinFolk takes it back
	B:openBank()
	sim.advance(20)
	B:closeBank()
	view = A.ns.Bank.View(1)
	check(view and not view.kinfolk and view.slots[8].item == 2840 and view.slots[9] == nil and A.ns.Bank.CountOf(858) == 5, "Dawnwatch's newer reading takes the place of KinFolk's older one")
	kin.bankLayout.at = math.floor(sim.server) + 120
	sim.advance(31)
	view = A.ns.Bank.View(1)
	check(view and view.kinfolk and view.slots[9].item == 2840, "and KinFolk's, when newer, takes it back")
	kin.bankLayout = nil

	-- only KinFolk's list, nothing else : its items packed in as one more tab
	local F = sim.client("Finn Alder", { guild = GUILD })
	F.rankIndex = 3
	F.lockdown = true -- (0.24.1) it asks the guild for nothing : only KinFolk's list is known to it
	sim.addons["Finn Alder"] = { kinfolk = { community = true, bankStock = kin.bankStock } }
	F:reload()
	sim.advance(45)
	local tabs = F.ns.Bank.TabNumbers()
	view = tabs[1] and F.ns.Bank.View(tabs[1])
	check(#tabs == 1 and view.list and not view.ordered and view.slots[1].item == 2840 and view.slots[2].count == 7, "with only KinFolk's list known, its items are packed in by name as one tab")
	F:slash("/dw bank")
	check(F:sees("KinFolk's list of what the bank holds") and F:sees("Where each item lies is not known."), "the page says so")

	-- KinFolk's requests, to read
	A:slash("/dw bankrequests")
	check(A:sees("2 Copper Bar") and A:sees("waiting in KinFolk") and A:sees("approved in KinFolk") and not A:sees("9 Copper Bar"),
		"KinFolk's open requests are listed ; one closed long ago is not ; one it holds in another shape is passed over")
	RequestRow(sim, A, function(item) return item.kin and item.kin.item == "Copper Bar" end):Click()
	check(A:sees("Asked by Tolen Ash in KinFolk") and A:sees("\"for my belt\"") and A:sees("it is answered in KinFolk") and A:button("I'll Get It") == nil and A:button("Whisper") ~= nil,
		"chosen : who asked, why, that it is answered in KinFolk ; no answer buttons, a whisper")
	check(A.ns.Bank.Waiting() == 1 and B.ns.Bank.Waiting() == 0, "KinFolk's waiting request counts for an officer who has KinFolk")
	A:click("Whisper")
	sim.advance(0.5)
	check(A.chatBox.target == "Tolen Ash" and A.chatBox.text == "About your bank request for 2 Copper Bar: ", "Whisper drafts a whisper to its asker", A.chatBox.text)
	RequestRow(sim, A, function(item) return item.kin and item.kin.state == "approved" end):Click()
	check(A:sees("Brann Oakheart: approved"), "who decided it")

	-- switched off : none of it
	A.ns.Store.Set("useKinFolk", false)
	sim.advance(1)
	check(#A.ns.Bank.KinRequests() == 0 and #A.ns.Bridges.KinFolkCrafters() == 0, "with KinFolk switched off in Settings, nothing of it is read")
	A.ns.Store.Set("useKinFolk", true)
	A:slash("/dw diag")
	check(A:said("its bank unread, 3 bank requests") or A:said("its bank 1 tabs slot by slot"), "the self-check says what was read of KinFolk's bank")
	check(kin.bankRequests["tolen ash:1:1"].state == "waiting" and kin.bankRequests["broken"].amount == "lots", "KinFolk's data is left exactly as it was")
	for _, client in ipairs({ A, B, C, D, F }) do check(#client.errors == 0, client.name .. " raised no error", client.errors[1]) end
end)
