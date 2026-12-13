-- Scenarios for 0.24.0 : a call that comes while the player is busy is kept quiet and waits on the bell by the minimap ;
-- the bell's clicks ; the reminders of requests in a capital with a bank, and of bank requests for officers. The
-- capitals' map numbers are in mock_notices.lua. Joined to scenarios.lua by run.py.

local WARNING = 8959 -- the call's warning sound (RAID_WARNING)

local function Warned(client, from)
	for index = from + 1, #client.sounds do
		if client.sounds[index] == WARNING then return true end
	end
	return false
end

local function BellText(client)
	local bell = client.ns.Bell.Frame()
	return bell and bell.count:GetText() or nil
end

-- A crafter's book (as scenarios_ledger.lua's own) : Mithril Spurs and Heavy Mithril Gauntlet.
local function Smithy(sim, client)
	sim.items[3860], sim.items[4306] = "Mithril Bar", "Silk Cloth"
	client.book = { open = true, id = 164, name = "Blacksmithing", skill = 212, max = 225, recipes = {
		[9950] = { name = "Mithril Spurs", mats = { { 3860, 4 } } },
		[9954] = { name = "Heavy Mithril Gauntlet", mats = { { 3860, 8 }, { 4306, 4 } } },
	} }
	client:fire("TRADE_SKILL_SHOW")
end

-- A call from that client, past the caller's cooldown between two calls ; its id once it has reached the guild.
local function Call(sim, client)
	sim.advance(client.ns.Config.RALLY_COOLDOWN + 1)
	local id = client.ns.Rally.Call(Draft(client))
	assert(id, "the call was not made")
	sim.advance(1.5)
	return id
end

local function Arrive(sim, client, map)
	client:moveTo(map, 0.5, 0.5)
	client:fire("ZONE_CHANGED_NEW_AREA")
	sim.advance(1.5)
end

scenario("quiet calls: at the auction house a call waits on the bell, and its banner shows when the player is done", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.4523, 0.6101)
	B:moveTo(1431, 0.3, 0.3)
	local Notices = B.ns.Notices
	check(Notices.Busy() == nil and not B.ns.Bell.Shown(), "as installed, nothing keeps the player busy and no bell shows")
	B:fire("AUCTION_HOUSE_SHOW")
	check(Notices.Busy() == "auction", "the auction house open : busy", tostring(Notices.Busy()))
	local sounds = #B.sounds
	local id = Call(sim, A)
	check(B.ns.Alert.Shown() == nil, "no banner over the auction house")
	check(not Warned(B, sounds), "and no warning sound")
	check(#B.sounds == sounds + 1, "a soft click instead", #B.sounds - sounds)
	check(B:said("calls for backup at Stranglethorn Vale"), "the chat line comes as always")
	check(B.ns.Bell.Shown() and BellText(B) == "1" and Notices.Get("call:" .. id) ~= nil, "the bell shows, with a count of one")
	local _, lines = B:pointAt(B.ns.Bell.Frame())
	local said = table.concat(lines or {}, " | ")
	check(said:find("Song Sky calls for backup", 1, true) and said:find("just now", 1, true) and said:find("Click: open the newest", 1, true), "pointed at, the bell lists what waits and what its clicks do", said)
	check(B.ns.Alert.Held(id), "the call waits for the auction house to close")

	B:fire("AUCTION_HOUSE_CLOSED")
	check(Notices.Busy() == nil, "closed : not busy")
	check(B.ns.Alert.Shown() == id, "the call's banner shows then")
	check(not Warned(B, sounds), "without the warning : the call is not new")
	check(not B.ns.Bell.Shown() and Notices.Count() == 0, "and the call leaves the bell")
	check(not B.ns.Alert.Held(id), "it is shown once")
	B:fire("AUCTION_HOUSE_SHOW")
	B:fire("AUCTION_HOUSE_CLOSED")
	check(Notices.Count() == 0, "nothing comes back on the next visit")

	-- dismissed while busy : it does not come back when the player is done
	A.ns.Rally.Secure(id)
	sim.advance(1)
	B:fire("AUCTION_HOUSE_SHOW")
	local again = Call(sim, A)
	check(B.ns.Bell.Shown() and B.ns.Alert.Held(again), "another call at the auction house")
	B.ns.Bell.Frame():Click("RightButton")
	check(not B.ns.Alert.Held(again) and not B.ns.Bell.Shown(), "right click dismisses it")
	B:fire("AUCTION_HOUSE_CLOSED")
	check(B.ns.Alert.Shown() ~= again, "and it does not show when the auction house closes")
	-- secured while busy : it leaves the bell, and does not show either
	A.ns.Rally.Secure(again)
	sim.advance(1)
	B:fire("AUCTION_HOUSE_SHOW")
	local gone = Call(sim, A)
	check(B.ns.Alert.Held(gone) and B.ns.Bell.Shown(), "one more at the auction house")
	A.ns.Rally.Secure(gone)
	sim.advance(2)
	check(not B.ns.Alert.Held(gone) and not B.ns.Bell.Shown(), "secured meanwhile : off the bell, not waited for")
	B:fire("AUCTION_HOUSE_CLOSED")
	check(B.ns.Alert.Shown() ~= gone, "no banner for a call that closed")

	-- each window that keeps the player busy, and the one that is never said to close
	local WINDOWS = { { "MAIL_SHOW", "MAIL_CLOSED", "mail" }, { "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "bank" },
		{ "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "bank" }, { "TRADE_SHOW", "TRADE_CLOSED", "trade" },
		{ "MERCHANT_SHOW", "MERCHANT_CLOSED", "trade" } }
	local each = true
	for _, window in ipairs(WINDOWS) do
		B:fire(window[1])
		if Notices.Busy() ~= window[3] then each = false end
		B:fire(window[2])
		if Notices.Busy() ~= nil then each = false end
	end
	check(each, "the mailbox, the bank, the guild vault, a trade and a vendor each keep the player busy while open")
	-- the same windows as the interaction manager opens them (this build's own mailbox and auction house do)
	local TYPES = { [1] = "trade", [5] = "trade", [8] = "bank", [10] = "bank", [17] = "mail", [21] = "auction", [67] = "bank", [68] = "bank" }
	each = true
	for kind, busy in pairs(TYPES) do
		B:fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", kind)
		if Notices.Busy() ~= busy then each = false end
		B:fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", kind)
		if Notices.Busy() ~= nil then each = false end
	end
	check(each, "opened by the interaction manager, each keeps the player busy too, by its type")
	B:fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 3)
	check(Notices.Busy() == nil, "another kind of window (a gossip) does not")
	B:fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 3)
	B:fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17)
	local mailed = Call(sim, A)
	check(B.ns.Alert.Shown() ~= mailed and B.ns.Bell.Shown(), "a call at a mailbox opened that way waits on the bell")
	B:fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
	check(B.ns.Alert.Shown() == mailed and not B.ns.Bell.Shown(), "and shows when the mailbox closes")
	A.ns.Rally.Secure(mailed)
	sim.advance(1)
	B:fire("MAIL_SHOW")
	sim.advance(B.ns.Config.BUSY_STALE + 1)
	check(Notices.Busy() == nil, "a window the game never said closed counts as closed after a while")
	B:fire("MERCHANT_SHOW")
	B:fire("PLAYER_ENTERING_WORLD")
	check(Notices.Busy() == nil, "a loading screen closes every window")
end)

scenario("quiet calls: in a dungeon or battleground the bell keeps the call ; its clicks ; a call that closes leaves the bell", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A:moveTo(1434, 0.4523, 0.6101)
	C:moveTo(1434, 0.40, 0.55)
	B.instance = true
	check(B.ns.Notices.Busy() == "instance", "inside a dungeon : busy")
	local sounds = #B.sounds
	local id = Call(sim, A)
	check(B.ns.Alert.Shown() == nil and not Warned(B, sounds) and B.ns.Bell.Shown(), "no banner, no warning ; the bell has it")
	check(not B.ns.Alert.Held(id), "a dungeon does not pass in minutes : the call is not kept for later")
	B.instance = false
	B:fire("PLAYER_ENTERING_WORLD")
	sim.advance(3)
	check(B.ns.Alert.Shown() == nil and B.ns.Bell.Shown(), "out of the dungeon, the bell still keeps it and no banner springs up")

	-- a click opens it
	B.ns.Bell.Frame():Click("LeftButton")
	check(B.ns.Alert.Shown() == id, "click : the call's banner")
	check(B.ns.Hub.Current() == "muster", "and the Muster board", tostring(B.ns.Hub.Current()))
	check(not B.ns.Bell.Shown(), "the bell goes with nothing left")
	B.ns.Hub.Close()

	-- in a battleground ; right click dismisses
	B.battleground = true
	check(B.ns.Notices.Busy() == "battleground", "inside a battleground : busy", tostring(B.ns.Notices.Busy()))
	local second = Call(sim, C)
	check(B.ns.Bell.Shown() and B.ns.Notices.Get("call:" .. second) ~= nil and B.ns.Alert.Shown() ~= second, "a call in a battleground waits on the bell")
	B.ns.Bell.Frame():Click("RightButton")
	check(not B.ns.Bell.Shown() and B.ns.Notices.Count() == 0, "right click dismisses it")
	B.battleground = false
	B:fire("PLAYER_ENTERING_WORLD")
	sim.advance(3)
	check(B.ns.Alert.Shown() ~= second, "and it does not come back")

	-- a call that closes while it waits
	B.instance = true
	sim.advance(10)
	A.ns.Rally.Secure(id)
	sim.advance(1)
	C.ns.Rally.Secure(second)
	sim.advance(1)
	local third = Call(sim, C)
	check(third ~= second and B.ns.Notices.Get("call:" .. third) ~= nil and B.ns.Notices.Count() == 1, "a new call on the bell", B.ns.Notices.Count())
	C.ns.Rally.Secure(third)
	sim.advance(2)
	check(B.ns.Notices.Count() == 0 and not B.ns.Bell.Shown(), "secured, it leaves the bell")
	local fourth = Call(sim, A)
	check(B.ns.Notices.Get("call:" .. fourth) ~= nil, "another")
	sim.advance(B.ns.Config.RALLY_LIFETIME + 60)
	check(B.ns.Notices.Get("call:" .. fourth) == nil, "expired, it leaves the bell too")
	B.instance = false
end)

scenario("quiet calls: each switch on the Notices page ; in combat only when asked ; with the bell off", function(sim, check)
	local A, B, C = Guild(sim, 3)
	C:moveTo(1434, 0.40, 0.55)
	A:moveTo(1434, 0.4523, 0.6101)
	B:slash("/dw notices")
	check(B:sees("KEEP CALLS QUIET WHEN") and B:sees("THE BELL") and B:sees("REMIND ME"), "Settings, Notices : three parts")
	check(B:sees("In a dungeon or raid") and B:sees("In a battleground or arena") and B:sees("At the auction house") and B:sees("In combat"), "a switch for each busy moment")
	check(B.ns.Hub.Current() == "notices", "/dw notices opens it")
	B.ns.Hub.Close()

	-- in combat : the banner, as before, until asked otherwise
	B.combat = true
	local sounds = #B.sounds
	local id = Call(sim, A)
	check(B.ns.Alert.Shown() == id and Warned(B, sounds), "as installed, a call in a fight still shows and sounds")
	B.combat = false
	B.ns.Alert.Shown()
	A.ns.Rally.Secure(id)
	sim.advance(2)
	B:slash("/dw notices")
	B:click("In combat")
	check(B.ns.Store.Setting("quietCombat") == true, "the switch turns it on")
	B.ns.Hub.Close()
	B.combat = true
	sounds = #B.sounds
	local second = Call(sim, A)
	check(B.ns.Alert.Shown() ~= second and not Warned(B, sounds) and B.ns.Bell.Shown(), "now a call in a fight waits on the bell")
	B.combat = false
	B:fire("PLAYER_REGEN_ENABLED")
	check(B.ns.Alert.Shown() == second, "and the fight over, its banner shows")
	A.ns.Rally.Secure(second)
	sim.advance(2)

	-- a switch off : the mailbox does not keep the player busy
	B:slash("/dw notices")
	B:click("At the mailbox")
	B.ns.Hub.Close()
	B:fire("MAIL_SHOW")
	check(B.ns.Notices.Busy() == nil, "with its switch off, the mailbox open is not busy")
	sounds = #B.sounds
	local third = Call(sim, A)
	check(B.ns.Alert.Shown() == third and Warned(B, sounds), "and a call shows and sounds")
	B:fire("MAIL_CLOSED")
	A.ns.Rally.Secure(third)
	sim.advance(2)

	-- the switch hides the bell at once, and brings it back
	B.ns.Bell.Test()
	check(B.ns.Bell.Shown(), "a test notice on the bell")
	B.ns.Store.Set("bell", false)
	check(not B.ns.Bell.Shown(), "switched off, the bell hides at once")
	B.ns.Store.Set("bell", true)
	check(B.ns.Bell.Shown(), "switched on again, it shows what waits")
	B.ns.Notices.DismissAll()

	-- the bell off : nothing on screen while busy, the banner afterwards
	B.ns.Store.Set("bell", false)
	B:fire("AUCTION_HOUSE_SHOW")
	sounds = #B.sounds
	local fourth = Call(sim, A)
	check(B.ns.Alert.Shown() ~= fourth and not B.ns.Bell.Shown() and #B.sounds == sounds, "with the bell off : no banner, no bell, no sound")
	B:fire("AUCTION_HOUSE_CLOSED")
	check(B.ns.Alert.Shown() == fourth, "the banner when the auction house closes")
	A.ns.Rally.Secure(fourth)
	sim.advance(2)

	-- not later either
	B.ns.Store.Set("bell", true)
	B.ns.Store.Set("quietLater", false)
	B:fire("AUCTION_HOUSE_SHOW")
	local fifth = Call(sim, A)
	check(B.ns.Bell.Shown() and not B.ns.Alert.Held(fifth), "with \"When I am done\" off, the call only waits on the bell")
	B:fire("AUCTION_HOUSE_CLOSED")
	check(B.ns.Alert.Shown() ~= fifth and B.ns.Bell.Shown(), "no banner after ; the bell still has it")
	B.ns.Store.Set("bellSound", false)
	sounds = #B.sounds
	B:fire("AUCTION_HOUSE_SHOW")
	Call(sim, C)
	check(#B.sounds == sounds and BellText(B) == "2", "the click can be switched off ; a second caller : the count says two", BellText(B))
	B:fire("AUCTION_HOUSE_CLOSED")

	-- dismiss all, and the bell's place
	B.shift = true
	B.ns.Bell.Frame():Click("RightButton")
	B.shift = false
	check(B.ns.Notices.Count() == 0 and not B.ns.Bell.Shown(), "Shift + right click dismisses everything")
	B.ns.Bell.Test()
	check(B.ns.Bell.Shown(), "a test notice shows the bell")
	B:drag(B.ns.Bell.Frame())
	check(B.ns.Store.db.hub.bellX == nil, "a drag without Shift does not move it")
	B.shift = true
	B:drag(B.ns.Bell.Frame())
	B.shift = false
	check(B.ns.Store.db.hub.bellX ~= nil and B.ns.Store.db.hub.bellY ~= nil, "Shift + drag moves it, and the place is kept")
	B:reload()
	sim.advance(5)
	check(B.ns.Store.db.hub.bellX ~= nil and not B.ns.Bell.Shown(), "a reload keeps the place ; what waited was for the session")
	B:slash("/dw notices")
	B:click("Put it back")
	check(B.ns.Store.db.hub.bellX == nil and B:said("The bell is back beside the Dawnwatch minimap button."), "Put it back")
	B:click("Show me the bell")
	check(B.ns.Bell.Shown() and B:said("A test notice is on the bell"), "Show me the bell")
	B.ns.Bell.Frame():Click("LeftButton")
	check(B:said("That was a test notice."), "the test notice opens to a line")
	B:slash("/dw diag")
	check(B:said("Notices: busy: no; in a capital: no; the bell: nothing waits"), "/dw diag says how it stands")
end)

scenario("reminders: requests the crafter can make, on arriving in a capital with a bank or at the bank", function(sim, check)
	local A, B, C = Guild(sim)
	Smithy(sim, B)
	sim.advance(45)
	local id = A.ns.Requests.Ask({ item = "Mithril Spurs", amount = 2, recipe = 9950, mats = "B" })
	sim.advance(2)
	check(#B.ns.Requests.ToMake() == 1 and #C.ns.Requests.ToMake() == 0 and #A.ns.Requests.ToMake() == 0, "the crafter can make it ; nobody else, nor the asker")
	check(not B.ns.Bell.Shown(), "out in the world, no reminder")

	Arrive(sim, B, 1453)
	check(B.ns.Notices.Capital() == 1453, "Stormwind City is a capital with a bank")
	check(B.ns.Bell.Shown() and B.ns.Notices.Get("requests").text == "1 request you can make", "arriving there, the bell says so", B.ns.Notices.Get("requests") and B.ns.Notices.Get("requests").text)
	Arrive(sim, C, 1453)
	check(not C.ns.Bell.Shown(), "a guildmate who cannot make it gets nothing")
	B.ns.Bell.Frame():Click("LeftButton")
	check(B.ns.Hub.Current() == "requests" and not B.ns.Bell.Shown(), "click : the Requests page")
	B.ns.Hub.Close()

	-- once per arrival, and not again within half an hour unless something is new
	Arrive(sim, B, 1434)
	check(B.ns.Notices.Capital() == nil, "Stranglethorn Vale is no capital")
	Arrive(sim, B, 1455)
	check(not B.ns.Bell.Shown(), "back in a capital within half an hour, with nothing new : no reminder")
	local second = A.ns.Requests.Ask({ item = "Heavy Mithril Gauntlet", amount = 1, recipe = 9954, mats = "C" })
	sim.advance(2)
	check(B.ns.Bell.Shown() and B.ns.Notices.Get("requests").text == "2 requests you can make", "a new request while in the capital : the bell again")
	B.ns.Requests.Take(id, true)
	sim.advance(2)
	check(B.ns.Notices.Get("requests").text == "2 requests you can make", "one the crafter took still counts")
	A.ns.Requests.Done(second)
	sim.advance(2)
	check(B.ns.Notices.Get("requests").text == "1 request you can make", "one done : the count follows")
	B.ns.Bell.Frame():Click("RightButton")
	check(not B.ns.Bell.Shown(), "right click dismisses it")

	sim.advance(B.ns.Config.REMIND_GAP + 1)
	Arrive(sim, B, 1434)
	Arrive(sim, B, 1454)
	check(B.ns.Bell.Shown(), "after half an hour, arriving again reminds again")
	B.ns.Bell.Frame():Click("RightButton")
	sim.advance(B.ns.Config.REMIND_GAP + 1)
	Arrive(sim, B, 1434)
	B:fire("BANKFRAME_OPENED")
	check(B.ns.Bell.Shown(), "opening the bank anywhere reminds too")
	B:fire("BANKFRAME_CLOSED")
	B.ns.Bell.Frame():Click("RightButton")

	-- the switches
	sim.advance(B.ns.Config.REMIND_GAP + 1)
	B.ns.Store.Set("remindCity", false)
	B.ns.Store.Set("remindBank", false)
	Arrive(sim, B, 1453)
	B:fire("BANKFRAME_OPENED")
	B:fire("BANKFRAME_CLOSED")
	check(not B.ns.Bell.Shown(), "both switched off : nothing")
	B.ns.Store.Set("remindCity", true)
	B.ns.Store.Set("bell", false)
	Arrive(sim, B, 1434)
	Arrive(sim, B, 1453)
	check(not B.ns.Bell.Shown() and B:said("1 request you can make.  /dw requests"), "with the bell off, a chat line instead")
	B.ns.Store.Set("bell", true)
	sim.advance(B.ns.Config.REMIND_GAP + 1)
	B.instance = true
	Arrive(sim, B, 1453)
	check(B.ns.Notices.Capital() == nil and not B.ns.Bell.Shown(), "inside an instance there is no capital")
	B.instance = false
	-- every capital
	local all = true
	for _, map in ipairs({ 1453, 1454, 1455, 1456, 1457, 1458 }) do
		B:moveTo(map, 0.5, 0.5)
		if B.ns.Notices.Capital() ~= map then all = false end
	end
	check(all, "Stormwind City, Orgrimmar, Ironforge, Thunder Bluff, Darnassus and Undercity, by their map numbers")
end)

scenario("reminders: bank requests waiting, for officers and bankers, at the guild vault or in a capital", function(sim, check)
	local A = sim.client("Corin Vale", { guild = GUILD, class = "PALADIN" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 1, 3, 3
	for _, client in ipairs({ A, B, C, D }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	local id = C.ns.Bank.Ask({ item = "Lesser Healing Potion", amount = 3, note = "for the raid" })
	sim.advance(3)
	check(type(id) == "string" and B.ns.Bank.ToAnswer() == 1 and C.ns.Bank.ToAnswer() == 0, "it waits for the officer, not the member who asked", tostring(id))
	Arrive(sim, B, 1455)
	check(B.ns.Bell.Shown() and B.ns.Notices.Get("bankrequests").text == "1 bank request waits for an answer", "an officer arriving in a capital : the bell says so")
	Arrive(sim, C, 1455)
	Arrive(sim, D, 1455)
	check(D.ns.Bank.ToAnswer() == 0 and not C.ns.Bell.Shown() and not D.ns.Bell.Shown(), "members get nothing, the one who asked nor another")
	B.ns.Bell.Frame():Click("LeftButton")
	check(B.ns.Hub.Current() == "bankrequests", "click : the bank's Requests page", tostring(B.ns.Hub.Current()))
	B.ns.Hub.Close()
	sim.advance(B.ns.Config.REMIND_GAP + 1)
	Arrive(sim, A, 1434)
	A:fire("GUILDBANKFRAME_OPENED")
	check(A.ns.Bell.Shown() and A.ns.Notices.Busy() == "bank", "the Guild Master at the guild vault : reminded, and busy there")
	B.ns.Bank.Reply(id, "S", "in the mail")
	sim.advance(3)
	check(not A.ns.Bell.Shown(), "answered by another officer : it leaves the bell")
	A:fire("GUILDBANKFRAME_CLOSED")
	B.ns.Store.Set("remindVault", false)
	C.ns.Bank.Ask({ item = "Major Mana Potion", amount = 1 })
	sim.advance(B.ns.Config.REMIND_GAP + 3)
	Arrive(sim, B, 1434)
	Arrive(sim, B, 1453)
	check(not B.ns.Bell.Shown(), "switched off : no reminder")
end)
