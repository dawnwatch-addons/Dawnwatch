-- More scenarios for Dawnwatch : the windows, and everything round the rally. run.py joins this file to
-- scenarios.lua (after it, in the same chunk), so `scenario`, `Guild`, `Draft`, `Count` and `GUILD` are that file's.

------------------------------------------------------------------------------------------------------------
-- The windows

scenario("windows: a call made, answered and closed with the buttons a player has", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.4523, 0.6101, "Nesingwary's Expedition")
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde", aims = true })
	sim.advance(1)
	A.combat = true -- everything below happens in a fight : none of the windows is a protected frame
	A:slash("/dw rally")
	check(A:sees("Rally for backup") and A:sees("Stranglethorn Vale 45.2, 61.0 (Nesingwary's Expedition)"), "/dw rally opens a draft with the map and coordinates")
	check(A:button("Grukk (Rogue 42)") ~= nil, "the hostile player just seen is offered as the attacker")
	check(select(2, A.ns.RallyDraft.Enemy()) == "Grukk" and A:sees("1 seen"), "and, aiming at the player, is picked and counted already", tostring(select(2, A.ns.RallyDraft.Enemy())))
	A:type("note", "at the bridge")
	local before = #A.sent
	A:click("Send to Guild")
	sim.advance(2)
	check(#A.sent == before, "one click sends nothing")
	check(A:button("Confirm: Call the Guild") ~= nil and A:sees("Click again to call the guild."), "the button asks for a second, deliberate click")
	sim.advance(8)
	check(A:button("Send to Guild") ~= nil and #A.sent == before, "left alone, it disarms itself and nothing was sent")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(1.5)
	check(#A.sent == before + 1, "the second click sends one message", #A.sent - before)
	check(A:sees("OPEN") and A:sees("Enemy: |cfffff569Grukk|r (Rogue 42)"), "the caller lands on the Muster board with the call selected")

	-- the receiver
	check(B.ns.Alert.Shown() ~= nil, "the guildmate gets the banner")
	check(B:sees("Song Sky calls for backup!") and B:sees("Stranglethorn Vale 45.2, 61.0 (Nesingwary's Expedition)"), "it names the caller and the place")
	check(B:sees("Enemy: Grukk (Rogue 42)   \"at the bridge\""), "and the enemy's name and class")
	check(#B.sounds == 1 and B.sounds[1] == 8959, "with the warning sound", #B.sounds)
	check(B:said("calls for backup at Stranglethorn Vale 45.2, 61.0") and B:said("|Haddon:Dawnwatch:map:1|h"), "and a chat line with a link to click")
	B:moveTo(1431, 0.3, 0.3)
	B:click("Show on Map")
	check(B.worldMap:IsShown() and B.viewedMap == 1434 and B.ns.Pins.shown["rally:" .. B.ns.Alert.Shown()] ~= nil, "the banner's Show on Map opens the zone and pins the place")
	B.worldMap:Hide()
	B:link("addon:Dawnwatch:map:1")
	check(B.worldMap:IsShown() and B.viewedMap == 1434, "the chat link does the same")
	B:click("Ride to Aid")
	sim.advance(1.5)
	check(A:said("Brann Oakheart|r rides to your aid."), "the caller is told who is coming", A.chat[#A.chat])
	check(A:sees("Brann Oakheart"), "and sees the name under Riding to aid")
	check(B:button("Stand Down") ~= nil, "the responder's button now reads Stand Down")

	-- the same from the Muster board
	B:click("Dismiss")
	B:slash("/dw muster")
	check(B:sees("Song Sky") and B:sees("1 riding") and B:sees("Stranglethorn Vale"), "the Muster board shows caller, zone and status at a glance")
	B.worldMap:Hide()
	B:click("Show on Map")
	check(B.worldMap:IsShown() and B.viewedMap == 1434, "the board's Show on Map works too")
	B:click("Stand Down")
	sim.advance(1.5)
	check(A:said("stands down."), "the caller is told when the responder stands down")
	check(B:button("Ride to Aid") ~= nil, "and the button is Ride to Aid again")
	check(B:button("Area Secured") == nil, "a guildmate has no Area Secured button for someone else's call")
	A:click("Area Secured")
	sim.advance(1.5)
	check(B:sees("SECURED") and B:said("Song Sky marked the area secured."), "Area Secured closes it on the guildmate's board")
	check(#A.errors == 0 and #B.errors == 0, "all of it in combat without an error")
end)

scenario("windows: a death offers the draft, and the place stays where the player fell", function(sim, check)
	local A, B = Guild(sim, 2)
	A.ns.Store.Set("deathAsk", "always") -- being asked after a death is a choice ; it starts off
	A:moveTo(1434, 0.4523, 0.6101, "Nesingwary's Expedition")
	A:die()
	sim.advance(1) -- the offer waits for the game's recap of the death
	check(A.ns.RallyDraft.OfferShown() and A:sees("You fell at Stranglethorn Vale 45.2, 61.0. Call the guild for backup?"), "an open-world death brings the offer")
	A:release(0.90, 0.10) -- to the graveyard
	A:click("Rally for Backup")
	local site, dead = A.ns.RallyDraft.Site()
	check(dead and math.abs(site.x - 0.4523) < 1e-9 and math.abs(site.y - 0.6101) < 1e-9, "the draft holds the place of the death, not the graveyard")
	check(A:sees("Where you fell") and A:sees("Stranglethorn Vale 45.2, 61.0"), "and says so")
	check(A:sees("No hostile player seen"), "with no attacker known, the field is simply empty")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(1.5)
	local call = B.ns.Rally.List()[1]
	check(call ~= nil and math.abs(call.x - 0.4523) < 0.0001 and math.abs(call.y - 0.6101) < 0.0001, "the guild gets the place of the death", call and call.x)
	check(call.dead == true and call.enemy == "" and call.count == 0, "a dead caller can send with no attacker details")
	check(B:sees("Song Sky has fallen and calls for backup!") and B:sees("Enemy unknown"), "the banner says fallen, enemy unknown")

	-- a draft already open when the spirit is released keeps its place
	local C = sim.client("Mira Vale", { guild = GUILD, x = 0.2, y = 0.3 })
	sim.advance(30)
	C.ns.Store.Set("deathAsk", "always")
	C:die()
	sim.advance(1)
	C:click("Rally for Backup")
	C:release(0.95, 0.05)
	C:revive()
	C:moveTo(1434, 0.6, 0.6)
	sim.advance(3)
	site, dead = C.ns.RallyDraft.Site()
	check(dead and math.abs(site.x - 0.2) < 1e-9, "releasing, reviving and walking away do not move an open draft's place")
	C:click("Where I Stand")
	site, dead = C.ns.RallyDraft.Site()
	check(not dead and math.abs(site.x - 0.6) < 1e-9, "Where I Stand takes the present place on request")
	C:click("Where I Fell")
	site = C.ns.RallyDraft.Site()
	check(math.abs(site.x - 0.2) < 1e-9, "Where I Fell goes back to the death")
	-- the place of the death survives a reload
	C:reload()
	local kept = C.ns.Rally.DeathSite()
	check(kept ~= nil and math.abs(kept.x - 0.2) < 1e-9, "and it is still known after a reload")

	-- an alive caller, no attacker
	local D = sim.client("Tolen Ash", { guild = GUILD, x = 0.7, y = 0.7 })
	sim.advance(30)
	D:slash("/dw rally")
	D:click("Send to Guild")
	D:click("Confirm: Call the Guild")
	sim.advance(1.5)
	local found
	for _, item in ipairs(B.ns.Rally.List()) do if item.owner == "Tolen Ash" then found = item end end
	check(found ~= nil and found.dead == false and found.enemy == "" and math.abs(found.x - 0.7) < 0.0001, "a living caller can send with no attacker details too")

	-- inside an instance : no place, no offer, no call
	local E = sim.client("Edda Stone", { guild = GUILD })
	sim.advance(30)
	E.instance = true
	E.ns.Store.Set("deathAsk", "always")
	E:die()
	sim.advance(1)
	check(not E.ns.RallyDraft.OfferShown(), "a death inside an instance brings no offer")
	E:slash("/dw rally")
	check(E:sees("No map position here") and E:button("Send to Guild") ~= nil and not E:button("Send to Guild"):IsEnabled(), "and the draft there cannot send")
	-- as installed, nothing asks
	local F = sim.client("Finn Alder", { guild = GUILD })
	sim.advance(30)
	F:die()
	sim.advance(1)
	check(not F.ns.RallyDraft.OfferShown() and not F.ns.RallyDraft.IsOpen(), "as installed, a death asks nothing")
	check(F.ns.Rally.DeathSite() ~= nil, "but the place is still kept for a call made by hand")
end)

scenario("windows: every tab opens, in and out of a guild, and the window remembers where it was put", function(sim, check)
	local A, B = Guild(sim, 2)
	A.combat = true
	A:slash("/dw")
	check(A.ns.Hub.IsOpen() and A:sees("Dawnwatch") and A:sees("Crimson Dawn  -  Theramore Garrison"), "/dw opens the hub with the guild's name on it")
	check(A.env.DawnwatchHub.dwNative == true and A.ns.Hub.look == "the game's own frame" and next(A.ns.Kit.missing) == nil, "the window is made of the game's own frame, on dark stone (the default since 0.20.1), and no part of it was refused", A.ns.Hub.look)
	check(A.ns.Hub.Current() == "home", "on the Home page the first time", A.ns.Hub.Current())
	for _, tab in ipairs({ "Muster", "Watch", "Roster", "Artisans", "Board", "Camps", "Settings", "Home" }) do
		A:slash("/dw " .. tab:lower())
		check(A.ns.Hub.Current() == tab:lower(), "the " .. tab .. " page opens", A.ns.Hub.Current())
	end
	-- the sidebar : a section opens with its pages as tabs above the page
	A:click("Rally")
	check(A:button("Calls") ~= nil and A:button("Watch") ~= nil and A:button("Camps") ~= nil and A:button("Enemy Watch") ~= nil and A:button("Places") ~= nil,
		"the Rally section shows its pages as tabs: Calls (Muster before 0.28.0), Watch, Camps, Enemy Watch, Places")
	A:click("Calls")
	check(A.ns.Hub.Current() == "muster", "a tab opens its page")
	A:click("Watch")
	check(A.ns.Hub.Current() == "watch", "a tab opens its page")
	A:click("Crafting")
	check(A.ns.Hub.Current() == "artisans" and A:button("Watch") == nil, "another section shows its own pages only")
	A:click("Rally")
	check(A.ns.Hub.Current() == "watch", "a section remembers the page last looked at")
	check(A:button("Rally for Backup") ~= nil, "Rally for Backup is on screen whatever the page")
	local count = 0
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "dwLabel") and widget.dwLabel._text == "Rally for Backup" then count = count + 1 end
	end
	check(count == 2, "and twice on the Watch tab", count)
	local special = false
	for _, name in ipairs(A.env.UISpecialFrames) do if name == "DawnwatchHub" then special = true end end
	check(special, "Escape closes the hub")
	A:slash("/dw")
	check(not A.ns.Hub.IsOpen(), "/dw closes it again")
	A.ns.Store.db.hub.x, A.ns.Store.db.hub.y = -300, 120
	A.ns.Store.Set("scale", 1.15)
	A:reload()
	A:slash("/dw")
	local window = A.env.DawnwatchHub
	local point = window._points.CENTER
	check(point and math.abs(point[2] - (-300 / 1.15)) < 0.01 and math.abs(point[3] - (120 / 1.15)) < 0.01, "after a reload the hub stands where it was left", point and point[2])
	check(window:GetScale() == 1.15, "at the size chosen")
	check(A.ns.Hub.Current() == "watch", "on the tab last used")
	A:slash("/dw help")
	check(A:said("/dw rally - call the guild for backup"), "/dw help lists the commands")
	A:slash("/dw sound off")
	check(A.ns.Store.Setting("sound") == false and A:said("is now off"), "/dw sound off switches the sound off")
	A:slash("/dw test")
	check(A.ns.Alert.Shown() ~= nil and #A.sounds == 0 and A:said("Nothing was sent to the guild"), "/dw test shows the banner without the sound, and says nothing was sent")
	local leaked = false
	for _, item in ipairs(A.sent) do if item.text:find("Test Caller", 1, true) then leaked = true end end
	check(not leaked, "and nothing about it went out")
	A:slash("/dw diag")
	check(A:said("Client: 1.60.1 build 70959, interface 16001") and A:said("Combat log: never asked for"), "/dw diag reports the client and what was not asked of it")
	check(A.ns.Store.db.diag.lines ~= nil and #A.ns.Store.db.diag.lines > 15, "and keeps the report in the saved data")
	check(A:said("Guild rank: yours is position 3 (not an officer); officers are ") and A:said("Guild chat: say function yes, may speak yes, 0 lines kept")
		and A:said("Guild news: ") and A:said("Guild bank: functions "), "it reports rank, chat, news and the bank too")
	sim.advance(14)
	check(A:said("Reach check: answered by Brann Oakheart"), "the reach check is answered by the guildmate", A.chat[#A.chat])

	-- no guild
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X:slash("/dw")
	check(X:sees("You are not in a guild"), "without a guild the hub says so")
	for _, tab in ipairs({ "muster", "watch", "roster", "news", "nearby", "profile", "chat", "artisans", "requests", "coverage", "bank", "bankrequests",
		"events", "board", "polls", "camps", "settings", "home" }) do
		X:slash("/dw " .. tab)
	end
	for _, section in ipairs({ "Home", "Character", "Chat", "Members", "Board", "Rally", "Crafting", "Bank", "Raids & Events", "Settings" }) do X:click(section) end
	check(X:button("Leading") == nil, "Leading (officers and recruiting only, since 0.31.0) is not shown to someone who is not an officer")
	X:slash("/dw diag")
	X:slash("/dw rally")
	check(X:sees("You are not in a guild.") and not X:button("Send to Guild"):IsEnabled(), "and the draft cannot send")
	check(#X.sent == 0, "nothing was sent by the guildless character")
end)

------------------------------------------------------------------------------------------------------------
-- The watch list

scenario("watch: only what the client showed is recorded, and deaths are counted only on evidence", function(sim, check)
	local A = Guild(sim, 1)
	local Watch = A.ns.Watch
	A.ns.Store.Set("spyTell", false) -- this is about the list itself ; what is told of a sighting has scenarios of its own
	A:moveTo(1434, 0.33, 0.44)
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde" })
	A:unit("mouseover", { name = "Zul'rak", class = "SHAMAN", level = 38, hostile = true, faction = "Horde" })
	A:unit("nameplate4", { name = "Hidden One", hostile = true, faction = "Horde", hidden = true })
	A:unit("nameplate5", { name = "Duel Partner", class = "MAGE", hostile = true, faction = "Alliance" })
	A:unit("nameplate6", { name = "Kobold Miner", hostile = true, faction = "Horde", player = false })
	A:unit("focus", { name = "Friendly Priest", class = "PRIEST", hostile = false })
	sim.advance(1)
	local list = Watch.List()
	check(#list == 2, "two hostile players are on the list", #list)
	check(Watch.Get("Hidden One") == nil, "one whose name the game hides is not recorded at all")
	check(Watch.Get("Duel Partner") == nil and Watch.Get("Kobold Miner") == nil and Watch.Get("Friendly Priest") == nil, "nor a duel partner, a creature or a friend")
	local grukk = Watch.Get("Grukk")
	check(grukk.class == "ROGUE" and grukk.level == 42 and grukk.map == 1434 and math.abs(grukk.x - 0.33) < 1e-9, "with class, level and where the player stood")
	check(Watch.Opener(grukk) == "unknown", "who struck first is unknown until there is evidence")
	local told = false
	for _, item in ipairs(A.sent) do if item.text:find("Grukk", 1, true) then told = true end end
	check(not told, "with telling the guild who is seen switched off, nothing about them is sent to anyone")

	-- they strike first : the player is hurt before attacking, one hostile player, aiming at the player
	A.units = {}
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde", aims = true })
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("PLAYER_SWING", 2.0, 0)
	check(Watch.Opener(Watch.Get("Grukk")) == "them", "hurt first by the one enemy aiming at the player : they struck first", Watch.Opener(Watch.Get("Grukk")))
	-- death with no recap : likely, not counted
	A:die()
	sim.advance(1)
	check((Watch.Get("Grukk").deaths or 0) == 0 and Watch.LastDeath().likely == "Grukk", "a death with nothing but a likely killer is not counted")
	A:slash("/dw watch")
	check(A:sees("Likely Grukk, not counted: nothing proves it."), "the Watch tab says so")
	A:click("Count It Against Grukk")
	sim.advance(1)
	check(Watch.Get("Grukk").deaths == 1 and Watch.LastDeath().evidence == "named by you", "the player may count it on their own say-so")
	check(A:button("Count It Against Grukk") == nil, "once")
	A.dead, A.combat = false, false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(20)

	-- the player strikes first
	A.units = {}
	A:unit("target", { name = "Zul'rak", class = "SHAMAN", level = 38, hostile = true, faction = "Horde" })
	sim.harmful[133] = true
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 133)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 80, 1)
	check(Watch.Opener(Watch.Get("Zul'rak")) == "you", "a harmful spell on them before any damage : you struck first", Watch.Opener(Watch.Get("Zul'rak")))
	-- death with the game's recap naming the killer
	A.recap = { { sourceName = "Zul'rak", amount = 400 }, { sourceName = "Kobold Miner", amount = 20 } }
	A:die()
	sim.advance(1)
	check(Watch.Get("Zul'rak").deaths == 1 and Watch.LastDeath().evidence == "the death recap", "a killing blow named by the game's death recap is counted")
	-- a recap that names someone never seen as a hostile player counts nothing
	A.dead = false
	A.recap = { { sourceName = "Stonesplinter Trogg", amount = 90 } }
	A:die()
	sim.advance(1)
	check(Watch.LastDeath().counted ~= true, "a recap naming something never seen as a hostile player counts against nobody")
	-- two enemies : nobody can be said to have struck first
	A.dead, A.combat, A.recap = false, false, nil
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(20)
	A.units = {}
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:unit("target", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde", aims = true })
	A:unit("nameplate2", { name = "Zul'rak", class = "SHAMAN", level = 38, hostile = true, faction = "Horde", aims = true })
	check(Watch.Opener(Watch.Get("Grukk")) == "unknown", "with two enemies about, who struck first stays unknown")
	-- hidden values in the events are stepped over
	A:fire("UNIT_COMBAT", "player", sim.secret("string"), "", sim.secret("number"), 1)
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", sim.secret("number"))
	A:fire("NAME_PLATE_UNIT_ADDED", sim.secret("string"))
	check(#A.errors == 0, "hidden values in the events raise nothing")
	A:reload()
	check(A.ns.Watch.Get("Grukk") ~= nil and A.ns.Watch.Get("Grukk").deaths == 1, "the list is kept on the character across a reload")
end)

------------------------------------------------------------------------------------------------------------
-- Artisans

local function Smithing(sim)
	sim.items[2835], sim.items[2840], sim.items[2880], sim.items[3470], sim.items[2589] = "Rough Stone", "Copper Bar", "Weak Flux", "Rough Grinding Stone", "Linen Cloth"
	return { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = {
		[2660] = { name = "Rough Sharpening Stone", mats = { { 2835, 1 } } },
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } },
		[2663] = { name = "Copper Bracers", mats = { { 2840, 2 } } },
		[3319] = { name = "Copper Chain Boots", mats = { { 2840, 8 }, { 2880, 2 } } },
		[3320] = { name = "Rough Grinding Stone", mats = { { 2835, 2 } } },
		[9999] = { name = "Runed Copper Belt", learned = false, mats = { { 2840, 10 } } },
	} }
end

scenario("artisans: who makes it, what it takes, and a whisper to the crafter", function(sim, check)
	local A, B = Guild(sim, 2)
	local sentAtLogin = #A.sent
	A.book = Smithing(sim)
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	local scan = A.ns.Artisans.lastScan
	check(scan.found == 5 and scan.source == "all" and scan.total == 5, "opening the profession book reads the five learned recipes from the full list", scan.problem or scan.found)
	check(#A.ns.Artisans.Search("Runed") == 0, "a recipe not learned is not read")
	local big = 0
	for index = sentAtLogin + 1, #A.sent do if A.sent[index].text:find("^1%^AR%^") then big = big + 1 end end
	check(big == 0, "reading the book broadcasts no recipe list")
	sim.advance(40) -- the hello with the new fingerprint goes out
	local stale = B.ns.Artisans.StaleCount()
	check(stale == 1 and #B.ns.Artisans.Search("") == 0, "the guildmate knows a list is there, and does not have it yet", stale)

	-- only when the guildmate looks does the list travel
	B:slash("/dw artisans")
	sim.advance(12)
	check(#B.ns.Artisans.Search("") == 5, "opening Artisans fetches the crafter's list", #B.ns.Artisans.Search(""))
	B:type("recipe-search", "chain")
	check(B:sees("Copper Chain Pants") and B:sees("Copper Chain Boots") and not B:sees("Copper Bracers"), "searching a recipe's name finds it")
	B:type("recipe-search", "weak flux")
	local found = B.ns.Artisans.Search("weak flux")
	check(#found == 1 and found[1].name == "Copper Chain Boots" and found[1].byMat == "Weak Flux", "searching a material finds the recipes that use it")
	check(B:sees("Copper Chain Boots") and B:sees("uses Weak Flux"), "and the row says which material matched")
	check(B:sees("8") and B:sees("Copper Bar") and B:sees("2") and B:sees("Weak Flux"), "the materials are shown with their quantities beside the crafters")
	check(B:sees("Song Sky") and B:sees("skill 110"), "with the crafter, online, and their skill")
	B:click("Whisper")
	sim.advance(0.5)
	check(B.chatBox.shown and B.chatBox.kind == "WHISPER" and B.chatBox.target == "Song Sky", "Whisper opens the chat box aimed at the crafter", tostring(B.chatBox.target))
	check(B.chatBox.text == "Hi Song! Could you craft Copper Chain Boots for me? It takes 8 " .. select(2, B.env.C_Item.GetItemInfo(2840)) .. ", 2 " .. select(2, B.env.C_Item.GetItemInfo(2880)) .. ".", "with the request written out, the materials as the game's links (0.18.5)", B.chatBox.text)
	check(#B.chatBox.text <= 255, "that fits a chat line")

	-- a crafter who is offline is still listed, without a working button
	A:logout()
	sim.advance(2)
	B:type("recipe-search", "bracers")
	check(B:sees("0 of 1 online") and B:button("Whisper") ~= nil and not B:button("Whisper"):IsEnabled(), "an offline crafter is listed, and cannot be whispered")
	-- the catalog is kept across a reload
	B:reload()
	check(#B.ns.Artisans.Search("chain") == 2, "the guild's recipes are kept across a reload")

	-- a few new recipes travel as a small delta, not as the whole list again
	A:login()
	sim.advance(40)
	A.book.recipes[992664] = { name = "Runed Copper Bracers", mats = { { 2840, 10 }, { 3470, 3 } } }
	local mark = #A.sent
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(30)
	local deltas, lists = 0, 0
	for index = mark + 1, #A.sent do
		if A.sent[index].text:find("^1%^AN%^") then deltas = deltas + 1 end
		if A.sent[index].text:find("^1%^AR%^") then lists = lists + 1 end
	end
	check(deltas == 1 and lists == 0, "a newly learned recipe goes out as one small message", deltas .. " " .. lists)
	check(#B.ns.Artisans.Search("") == 6, "and the guildmate's copy has it", #B.ns.Artisans.Search(""))
	local news = B.ns.Artisans.Search("Runed Copper Bracers")
	check(#news == 1 and B.ns.Artisans.MatsText(news[1]) == "10 Copper Bar, 3 Rough Grinding Stone", "by name, with its materials", news[1] and B.ns.Artisans.MatsText(news[1]))
	check(select(1, B.ns.Artisans.StaleCount()) == 0, "with nothing left out of date")

	-- sharing switched off : nothing is told
	A.ns.Store.Set("shareRecipes", false)
	sim.advance(60)
	check(#B.ns.Artisans.Search("") == 0, "a crafter who stops sharing disappears from guildmates' search")
	check(#A.ns.Artisans.Search("chain") == 2, "and keeps their own recipes")
end)

scenario("artisans: a partial or broken read never erases what was read before", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, noAllRecipes = true })
	sim.advance(30)
	A.book = Smithing(sim)
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	local scan = A.ns.Artisans.lastScan
	check(scan.source == "filtered" and scan.total == 5 and scan.full == false, "a client with only the filtered list reads through it, and calls the read partial", scan.source)
	-- the book's own filter now hides all but one recipe
	A.book.filter = function(id) return id == 2660 end
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(2)
	scan = A.ns.Artisans.lastScan
	check(scan.found == 1 and scan.total == 5 and scan.added == 0, "a filtered read of one recipe leaves the five in place", tostring(scan.found) .. "/" .. tostring(scan.total))
	check(#A.ns.Artisans.Search("") == 5, "all five are still searchable")
	-- the list is empty for a moment (still loading)
	A.book.filter = function() return false end
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(2)
	check(A.ns.Artisans.lastScan.problem ~= nil and #A.ns.Artisans.Search("") == 5, "an empty read erases nothing", A.ns.Artisans.lastScan.problem)
	-- the book is someone else's (a link)
	A.book.filter, A.book.linked = nil, true
	A.book.recipes[7777] = { name = "Somebody Else's Recipe", mats = {} }
	A:fire("TRADE_SKILL_LIST_UPDATE")
	sim.advance(2)
	check(#A.ns.Artisans.Search("Somebody") == 0, "another player's linked book is not read as the player's own")
	A.book.linked, A.book.recipes[7777] = nil, nil
	-- right after switching books : the new profession's name over the old one's recipes
	A.book = { open = true, id = 171, name = "Alchemy", skill = 50, max = 75, recipes = {} }
	A.book.listOverride = {}
	for id, recipe in pairs(Smithing(sim).recipes) do A.book.listOverride[id] = { name = recipe.name, mats = recipe.mats, learned = recipe.learned, line = 164 } end
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	check(A.ns.Artisans.lastScan.problem ~= nil, "a list that belongs to another profession is not read", A.ns.Artisans.lastScan.problem)
	local alchemy = 0
	for _, entry in ipairs(A.ns.Artisans.Search("")) do if entry.prof == "Alchemy" then alchemy = alchemy + 1 end end
	check(alchemy == 0, "so no smithing recipe is filed under Alchemy")
	-- across a reload
	A:reload()
	check(#A.ns.Artisans.Search("") == 5, "the recipes are kept across a reload")
	local own = A.ns.Artisans.Own()
	check(#own == 1 and own[1].count == 5 and own[1].full == false, "still marked as a partial read")
	A:slash("/dw artisans")
	check(A:sees("YOUR PROFESSIONS") and A:sees("Blacksmithing") and A:sees("(partly read)"), "the page says the read was partial")

	-- a recipe written by hand
	A:click("Add Custom Recipe")
	A:type("custom-name", "Crimson Dawn Tabard Stitching")
	A:type("custom-prof", "Tailoring")
	A:type("custom-mats", "2 Bolt of Linen Cloth, 1 Red Dye")
	A:click("Add")
	check(#A.ns.Artisans.Search("tabard") == 1 and #A.ns.Artisans.Search("red dye") == 1, "a hand-written recipe is found by name and by material")
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	sim.advance(60)
	B:slash("/dw artisans")
	sim.advance(20)
	local custom = B.ns.Artisans.Search("tabard")
	check(#custom == 1 and custom[1].custom and custom[1].matsText == "2 Bolt of Linen Cloth, 1 Red Dye", "and reaches guildmates with its materials", #custom)
	check(#B.ns.Artisans.Search("") == 6, "beside the five read from the book", #B.ns.Artisans.Search(""))
	-- a corrupted answer is thrown away whole
	local P = B.ns.Protocol
	B:hear("Song Sky", P.Encode("H", { ver = "0.6.0", nonce = "zz", want = false, profs = "4k:32:6:deadbeef" }))
	B:hear("Song Sky", P.Encode("AR", { prof = 164, pname = "Blacksmithing", skill = 110, hash = "deadbeef", count = 6, part = 1, total = 1, mode = "f", body = "21w=Fake Recipe=" }))
	check(#B.ns.Artisans.Search("Fake") == 0, "a list whose numbers do not give the crafter's fingerprint is not taken")
end)

------------------------------------------------------------------------------------------------------------
-- Roster, profiles, locations

scenario("roster: profiles and locations are opt-in, locations are short-lived and for the living on the same map", function(sim, check)
	local A, B, C = Guild(sim)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
	local total, online = A.ns.Roster.Counts()
	check(total == 4 and online == 3, "the roster has the guild : four members, three online", total .. "/" .. online)
	local brann = A.ns.Roster.Get("Brann Oakheart")
	check(brann.class == "WARRIOR" and brann.level == 40 and brann.online, "with class, level and online state")
	check(A.ns.Roster.HasDawnwatch("Brann Oakheart") and not A.ns.Roster.HasDawnwatch("Old Garrick"), "and who runs Dawnwatch")
	A:slash("/dw roster")
	check(A:sees("3 online of 4") and A:sees("Brann Oakheart") and not A:sees("Old Garrick"), "the Roster tab lists the online members, offline hidden by default")

	-- nothing is shared by default
	local function Sent(client, pattern)
		local count = 0
		for _, item in ipairs(client.sent) do if item.text:find(pattern) then count = count + 1 end end
		return count
	end
	sim.advance(120)
	check(Sent(B, "^1%^L%^") == 0, "no location is sent unless the player turns sharing on")
	check(A.ns.Roster.ProfileText(A.ns.Roster.Profile("Brann Oakheart")) == "", "and no role or interest is told")

	-- B opts in to both : the profile on the My Profile page, the location on the Nearby page
	B:slash("/dw profile")
	B:click("PvP")
	B:click("Share my profile with the guild")
	B:slash("/dw nearby")
	B:click("Share my location with the guild")
	B:moveTo(1434, 0.50, 0.50)
	A:moveTo(1434, 0.52, 0.50)
	sim.advance(40)
	check(A.ns.Roster.ProfileText(A.ns.Roster.Profile("Brann Oakheart")) == "PvP", "an opted-in profile reaches the guild", A.ns.Roster.ProfileText(A.ns.Roster.Profile("Brann Oakheart")))
	local near = A.ns.Roster.Nearby()
	check(#near == 1 and near[1].name == "Brann Oakheart" and math.abs(near[1].yards - 127.6) < 1, "a guildmate sharing on the same zone map is nearby, with the distance in yards", near[1] and near[1].yards)
	C:moveTo(1431, 0.5, 0.5)
	check(#C.ns.Roster.Nearby() == 0, "a guildmate on another zone map does not see them")
	A.worldMap:Show()
	A.env.WorldMapFrame:SetMapID(1434)
	check(A.ns.Pins.shown["mate:Brann Oakheart"] ~= nil, "and has a pin on the viewer's map")

	-- a click drafts a whisper with a pin ; nothing is sent (the nearby list has a page of its own now)
	A:slash("/dw nearby")
	local nearRow
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "far") and rawget(widget, "item") then nearRow = widget end
	end
	check(nearRow ~= nil, "the nearby guildmate has a row to click")
	nearRow:Click()
	sim.advance(0.5)
	check(A.chatBox.shown and A.chatBox.target == "Brann Oakheart" and A.chatBox.kind == "WHISPER", "clicking the nearby guildmate opens a whisper draft to them")
	check(A.chatBox.text:find("I'm at |cffffff00|Hworldmap:1434:5200:5000|h", 1, true) ~= nil, "with a clickable pin of where the player is", A.chatBox.text)
	check(A.waypoint == nil, "the player's own waypoint is left as it was (none)")
	-- the player's own waypoint survives the making of a link
	A.env.C_Map.SetUserWaypoint(A.env.UiMapPoint.CreateFromCoordinates(1431, 0.1, 0.1))
	A.ns.Roster.PlaceText("here")
	check(A.waypoint.uiMapID == 1431 and A.waypoint.position.x == 0.1, "a waypoint the player had set is put back after the link is made")
	-- dead : the whisper can tell where the player fell
	A:die()
	A:release(0.9, 0.1)
	A.chatBox.shown, A.chatBox.text = false, ""
	A.ns.Hub.Refresh()
	A:click("Where I Fell")
	sim.advance(0.5)
	check(A.chatBox.text:find("I fell at |cffffff00|Hworldmap:1434:5200:5000|h", 1, true) ~= nil, "a released player can whisper where they fell", A.chatBox.text)
	-- a map that takes no waypoint : the place is told in words
	A.noWaypoints = true
	check(A.ns.Roster.PlaceText("fell") == "I fell at Stranglethorn Vale 52.0, 50.0", "where no pin link can be made, the zone and coordinates are written out", A.ns.Roster.PlaceText("fell"))
	A.dead, A.ghost = false, false
	A:moveTo(1434, 0.52, 0.50)

	-- stale locations disappear
	B:moveTo(1434, 0.51, 0.50)
	sim.advance(26)
	local lastWord
	for _, item in ipairs(B.sent) do if item.text:find("^1%^L%^") then lastWord = item.at end end
	B.swallowed = true -- B's messages stop arriving, without a word of goodbye
	sim.advance(100 - (sim.uptime - lastWord))
	check(#A.ns.Roster.Nearby() == 1, "100 seconds after the last word the location is still shown")
	sim.advance(30)
	check(#A.ns.Roster.Nearby() == 0 and A.ns.Pins.shown["mate:Brann Oakheart"] == nil, "after two minutes without a word it is gone, pin and all")
	B.swallowed = false
	sim.advance(70)
	check(#A.ns.Roster.Nearby() == 1, "(back when B's messages arrive again)")
	-- the dead do not share
	B:die()
	sim.advance(3)
	check(#A.ns.Roster.Nearby() == 0, "a player who dies stops being shown at once")
	sim.advance(90)
	check(#A.ns.Roster.Nearby() == 0, "and is not shown again while dead")
	B.dead = false
	sim.advance(70)
	check(#A.ns.Roster.Nearby() == 1, "and is shown again when alive")
	-- sharing switched off
	B:slash("/dw share off")
	sim.advance(3)
	check(#A.ns.Roster.Nearby() == 0, "turning sharing off removes the location from guildmates at once")
	local sent = Sent(B, "^1%^L%^")
	sim.advance(200)
	check(Sent(B, "^1%^L%^") == sent, "and nothing more is sent")
	-- inside an instance nothing is shared
	B:slash("/dw share on")
	B.instance = true
	sim.advance(70)
	check(#A.ns.Roster.Nearby() == 0, "inside an instance no location is shared")
end)

------------------------------------------------------------------------------------------------------------
-- Board

scenario("board: posts belong to their author", function(sim, check)
	local A, B = Guild(sim, 2)
	A:slash("/dw board")
	A:type("post-title", "Looking for a blacksmith")
	A:type("post-body", "Need 2 Copper Chain Boots, mats ready")
	A:click("Post to Guild")
	sim.advance(2)
	local posts = B.ns.Board.List()
	check(#posts == 1 and posts[1].title == "Looking for a blacksmith" and posts[1].owner == "Song Sky", "a post reaches the guild", #posts)
	local id = posts[1].id
	B:slash("/dw board")
	check(B:sees("Looking for a blacksmith") and B:sees("Need 2 Copper Chain Boots, mats ready"), "and shows on the guildmate's board")
	check(B:button("Edit") == nil and B:button("Close Post") == nil and B:button("Whisper Author") ~= nil, "a guildmate has no Edit or Close for it, only Whisper Author and Hide")
	local ok, why = B.ns.Board.Close(id)
	check(not ok and why:find("Only the author"), "closing someone else's post is refused", why)
	ok = B.ns.Board.Edit(id, "defaced", "x")
	check(not ok, "and so is editing it")
	local P = B.ns.Protocol
	A:hear("Brann Oakheart", P.Encode("B", { id = id, rev = sim.server + 100, status = "C", kind = "N", created = posts[1].created, title = "defaced", body = "" }))
	check(A.ns.Board.Get(id).title == "Looking for a blacksmith" and A.ns.Board.IsOpen(A.ns.Board.Get(id)), "a forged change from someone else is not taken")
	B:click("Whisper Author")
	sim.advance(0.5)
	check(B.chatBox.target == "Song Sky" and B.chatBox.text:find("About your post", 1, true), "Whisper Author drafts a whisper")

	-- the author edits, then closes
	A:click("Edit")
	A:type("post-title", "Found a blacksmith, thanks")
	A:click("Save Changes")
	sim.advance(2)
	check(B.ns.Board.Get(id).title == "Found a blacksmith, thanks", "the author's edit reaches the guild")
	-- a newcomer gets open posts from their author
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(60)
	check(#C.ns.Board.List() == 1, "a guildmate who logs in later gets the author's open posts", #C.ns.Board.List())
	A:click("Close Post")
	sim.advance(2)
	check(#B.ns.Board.List() == 0 and #B.ns.Board.List({ closed = true }) == 1, "a closed post leaves the board, and stays a while under closed posts")
	-- the limit
	for index = 1, 6 do
		A.ns.Board.Post("N", "note " .. index, "")
		sim.advance(2)
	end
	local seventh, limit = A.ns.Board.Post("N", "one too many", "")
	check(seventh == nil and limit:find("open posts"), "an author has at most six open posts", limit)
	-- hiding is local
	B.ns.Board.Hide(B.ns.Board.List()[1].id)
	check(#B.ns.Board.List() == 5 and #A.ns.Board.List() == 6, "hiding a post hides it on that screen only")
	-- a week later
	sim.jump(7 * 24 * 3600)
	sim.advance(400)
	check(#A.ns.Board.List() == 0, "posts are gone after a week")
end)

------------------------------------------------------------------------------------------------------------
-- Field camps

scenario("camps: reported by their owner, seen nearby on the same zone map, gone 30 minutes after the last update", function(sim, check)
	local A, B, C = Guild(sim)
	sim.spells[818] = "Basic Campfire"
	sim.spells[2550] = "Cooking"
	A.ns.Store.Set("campAuto", "ask") -- the report by hand ; a camp that reports itself has scenarios of its own
	A:moveTo(1434, 0.40, 0.40)
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 2550)
	sim.advance(1)
	check(not A.ns.CampReport.IsOpen(), "another cast opens nothing")
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 818)
	sim.advance(1)
	check(A.ns.CampReport.IsOpen() and A:sees("Crimson Field Camp") and A:sees("Stranglethorn Vale 40.0, 40.0"), "the campfire cast opens the camp report where the player stands")
	A:type("camp-ready", "fire, cooking pot")
	A:type("camp-building", "anvil")
	A:click("Report Camp")
	sim.advance(2)
	local camps = B.ns.Camps.List()
	check(#camps == 1 and camps[1].owner == "Song Sky" and camps[1].ready == "fire, cooking pot" and camps[1].building == "anvil" and camps[1].tier == 1, "the report reaches the guild", #camps)
	local id = camps[1].id

	-- who sees the pin : same zone map, within 1000 yards
	B:moveTo(1434, 0.45, 0.40) -- 319 yards east
	C:moveTo(1434, 0.80, 0.40) -- 2552 yards east
	check(B.ns.Camps.RangeGated(), "the range limit is in force once the distance check passes")
	check(#B.ns.Camps.Visible() == 1 and math.abs(B.ns.Camps.Visible()[1].yards - 319) < 1, "a guildmate 319 yards away sees the camp", B.ns.Camps.Visible()[1] and B.ns.Camps.Visible()[1].yards)
	check(#C.ns.Camps.Visible() == 0, "one 2552 yards away on the same map does not")
	C:moveTo(1431, 0.40, 0.40)
	check(#C.ns.Camps.Visible() == 0, "nor one on another zone map")
	B.worldMap:Show()
	B.env.WorldMapFrame:SetMapID(1434)
	local pin = B.ns.Pins.shown["camp:" .. id]
	check(pin ~= nil and math.abs(pin.x - 0.40) < 0.0001, "the pin stands at the camp's map position")
	-- when yards cannot be verified, the limit is not applied and that is said
	C:moveTo(1434, 0.80, 0.40)
	C.noWorld = true
	C.ns.Geo.CheckConversion()
	check(not C.ns.Camps.RangeGated() and #C.ns.Camps.Visible() == 1, "where the distance cannot be verified the limit is not applied")
	check(C.ns.Camps.RangeNote():find("unverified", 1, true) ~= nil, "and the note says the range is unverified", C.ns.Camps.RangeNote())
	B.ns.Store.Set("campRangeGate", false)
	B:moveTo(1434, 0.95, 0.95)
	check(#B.ns.Camps.Visible() == 1, "with the limit switched off, the whole zone map sees it")

	-- only the owner changes it
	local ok, why = B.ns.Camps.PackUp(id)
	check(not ok and why:find("owner"), "a guildmate cannot pack up someone else's camp", why)
	local P = B.ns.Protocol
	A:hear("Brann Oakheart", P.Encode("C", { id = id, rev = sim.server + 60, status = "P", map = 1434, x = 0.4, y = 0.4, tier = 1 }))
	check(A.ns.Camps.Mine() ~= nil, "nor by a forged message")

	-- an update restarts the 30 minutes
	sim.advance(25 * 60)
	A:slash("/dw camp")
	check(A:button("Update Camp") ~= nil and A:button("Pack Up") ~= nil, "/dw camp offers the owner Update and Pack Up")
	A:type("camp-building", "anvil done, forge next")
	A:click("Update Camp")
	sim.advance(10 * 60)
	check(#C.ns.Camps.List() == 1 and C.ns.Camps.List()[1].building == "anvil done, forge next", "35 minutes after the first report, the updated camp still stands")
	sim.advance(21 * 60)
	check(#C.ns.Camps.List() == 0 and A.ns.Camps.Mine() == nil, "30 minutes after its last update it is gone")
	-- pack up
	A:slash("/dw camp")
	A:click("Report Camp")
	sim.advance(2)
	check(#C.ns.Camps.List() == 1, "(a new camp)")
	A:slash("/dw camp")
	A:click("Pack Up")
	sim.advance(2)
	check(#C.ns.Camps.List() == 0, "Pack Up removes it for everyone")
	-- the offer can be switched off
	A.ns.Store.Set("campAuto", "off")
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 818)
	sim.advance(1)
	check(not A.ns.CampReport.IsOpen() and A.ns.Camps.Mine() == nil, "with the cast set to do nothing, it opens nothing and reports nothing")
end)

------------------------------------------------------------------------------------------------------------
-- Saved data, and living beside other addons

scenario("saved data: defaults, repair, and data of an unknown older version is set aside, not lost", function(sim, check)
	local fresh = sim.client("Song Sky", { guild = GUILD })
	local db, char = fresh.env.DawnwatchDB, fresh.env.DawnwatchCharDB
	check(db.schema == 1 and char.schema == 1, "a first start writes schema 1")
	check(db.settings.sound == true and db.settings.shareLocation == false and db.settings.shareProfile == false and db.settings.rallyLifetime == 900, "with the defaults : sound on, sharing off, 15 minutes")

	local old = sim.client("Brann Oakheart", { guild = GUILD, saved = {
		DawnwatchDB = { rallies = { { who = "Someone", zone = "Duskwood" } }, sound = false, version = "0.5.0" },
		DawnwatchCharDB = { kos = { "Grukk" } },
	} })
	db, char = old.env.DawnwatchDB, old.env.DawnwatchCharDB
	check(db.schema == 1 and db.legacy ~= nil and db.legacy.version == "0.5.0" and db.legacy.rallies[1].zone == "Duskwood", "data without a schema number is kept whole under legacy")
	check(char.legacy ~= nil and char.legacy.kos[1] == "Grukk", "the character's too")
	check(db.settings.sound == true, "and the settings start from the defaults")
	old:reload()
	check(old.env.DawnwatchDB.legacy.version == "0.5.0" and old.env.DawnwatchDB.legacy.legacy == nil, "a second start leaves it as it is")

	local odd = sim.client("Mira Vale", { guild = GUILD, saved = {
		DawnwatchDB = { schema = 1, settings = { sound = "yes", rallyLifetime = 5, scale = 1.15, banner = false }, guilds = { [GUILD] = { rallies = { junk = 5, ["Mira Vale:x:1"] = { id = "Mira Vale:x:1" } } } } },
		DawnwatchCharDB = { schema = 1, recipes = { [164] = "broken" } },
	} })
	local settings = odd.env.DawnwatchDB.settings
	check(settings.sound == true and settings.banner == false and settings.scale == 1.15, "a setting of the wrong kind goes back to its default, the others are kept")
	check(settings.rallyLifetime == 120, "a lifetime outside the bounds is brought inside", settings.rallyLifetime)
	sim.advance(20)
	check(#odd.ns.Rally.List() == 0 and #odd.errors == 0, "broken records in the saved data are dropped without an error")
	check(#odd.ns.Artisans.Own() == 0, "and so is a broken recipe book")

	local future = sim.client("Tolen Ash", { guild = GUILD, saved = { DawnwatchDB = { schema = 7, settings = { sound = false }, somethingNew = { 1, 2, 3 } } } })
	check(future.env.DawnwatchDB.somethingNew[3] == 3 and future.env.DawnwatchDB.schema == 7, "data written by a later version is left alone")
end)

scenario("beside other addons: other prefixes and other formats under this one are ignored", function(sim, check)
	local A, B = Guild(sim, 2)
	B.prefixes["KinFolkC"] = true
	local before = B.ns.Comms.stats.received
	B:fire("CHAT_MSG_ADDON", "KinFolkC", "12:1:1:somedata", "GUILD", "Song Sky", "", 0, 0, "", 0)
	B:fire("CHAT_MSG_ADDON", "KinFolk", "h:1", "WHISPER", "Song Sky", "", 0, 0, "", 0)
	check(B.ns.Comms.stats.received == before, "messages of another addon's prefix are not even counted")
	B:hear("Song Sky", "RALLY|Song Sky|Duskwood|45|61")
	B:hear("Song Sky", "0.5.0:rally:1434:4500:6100")
	check((B.ns.Comms.stats.dropped.foreign or 0) == 2 and #B.ns.Rally.List() == 0, "an older format under Dawnwatch's own prefix is dropped as foreign", B.ns.Comms.stats.dropped.foreign)
	B:hear("Song Sky", "3^R^whatever^1^2")
	check(B.ns.Comms.newerSeen == true and B:said("runs a newer Dawnwatch"), "a newer version's message is dropped, and the player is told to update")
	B:hear("Song Sky", "4^R^whatever^1^2^3")
	local told = 0
	for _, line in ipairs(B.chat) do if line:find("runs a newer Dawnwatch", 1, true) then told = told + 1 end end
	check(told == 1, "once")
	-- a client where the prefix cannot be registered says so instead of failing quietly
	local C = sim.client("Mira Vale", { guild = GUILD })
	C.refusePrefix = true
	C:reload()
	local made, why = C.ns.Rally.Call({ site = C.ns.Geo.Here() })
	check(made == nil and why:find("prefix", 1, true), "where the game refuses the prefix, a call says why it cannot be sent", why)
	C:slash("/dw")
	check(C:sees("refused Dawnwatch's message prefix"), "and the hub's footer says it")
	-- an event this client lacks does not stop the addon
	local D = sim.client("Tolen Ash", { guild = GUILD, refuse = { PLAYER_SWING = true, NAME_PLATE_UNIT_ADDED = true } })
	sim.advance(20)
	check(D.ns.refusedEvents.PLAYER_SWING and #D.errors == 0 and D.ns.Rally.Call({ site = D.ns.Geo.Here() }) ~= nil, "an event the client refuses is noted and everything else works")
end)
