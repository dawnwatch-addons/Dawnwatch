-- Scenarios for what Dawnwatch does by itself (0.10.0) : camps that report themselves, the enemy counted and
-- the attacker picked in a call, the call that goes out by itself, and the plan with its farm list. Joined to scenarios.lua by run.py,
-- so `scenario`, `Guild` and `GUILD` are that file's. The stand-ins are mock_auto.lua's.

local function Enemy(client, token, name, class, level, aims)
	client:unit(token, { name = name, class = class or "ROGUE", level = level or 42, hostile = true, faction = "Horde", aims = aims })
end

local function Cast(client, spell)
	client:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-" .. spell, spell)
end

local function SaidTimes(client, text)
	local count = 0
	for _, line in ipairs(client.chat) do
		if line:find(text, 1, true) then count = count + 1 end
	end
	return count
end

------------------------------------------------------------------------------------------------------------
-- Camps

scenario("auto camps: a fire the player lights is on the guild's map by itself ; a kit made is not", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.spells[1307227], sim.spells[1307252], sim.spells[1229737], sim.spells[1307230] = "Basic Campfire", "Journeyman Campfire", "Basic Campfire", "Camp Tent"
	sim.spells[777001], sim.spells[777002], sim.spells[2550] = "Expert Campfire", "Journeyman Campfire", "Cooking"
	A:moveTo(1434, 0.40, 0.40)
	-- making the kit at a cooking fire is a cast of the same name
	Cast(A, 1229737)
	Cast(A, 2550)
	sim.advance(2)
	check(A.ns.Camps.Mine() == nil and #B.ns.Camps.List() == 0, "making a campfire kit, or cooking, reports nothing")
	Cast(A, 1307252)
	sim.advance(2)
	local camps = B.ns.Camps.List()
	check(#camps == 1 and camps[1].owner == "Song Sky" and camps[1].tier == 2 and camps[1].ready == "fire" and camps[1].how == "L",
		"lighting a journeyman campfire puts a camp of that grade on the guild's map", #camps)
	check(#camps == 1 and math.abs(camps[1].x - 0.40) < 0.0001 and camps[1].map == 1434, "where the player stood")
	check(not A.ns.CampReport.IsOpen(), "and no window opens for it")
	check(A:said("Your camp is on the guild's map: Stranglethorn Vale 40.0, 40.0") and A:said("Settings, Automatic, changes that"), "the player is told, and the first time how to change it")
	check(A.ns.Camps.Mine().auto == true and B.ns.Camps.List()[1].auto == nil, "that it reported itself is the owner's own note, not the guild's")
	-- a tent put up there is added ; a better fire, known here only by its name, names the camp
	Cast(A, 1307230)
	sim.advance(2)
	check(#B.ns.Camps.List() == 1 and B.ns.Camps.List()[1].ready == "fire, tent", "a tent put up at the camp is added to what is ready", B.ns.Camps.List()[1].ready)
	Cast(A, 777001)
	sim.advance(2)
	check(B.ns.Camps.List()[1].tier == 3 and B.ns.Camps.List()[1].ready == "fire, tent", "a better fire, recognised by its name, raises the camp's grade")
	Cast(A, 1307227)
	sim.advance(2)
	check(B.ns.Camps.List()[1].tier == 3, "a lesser fire lit beside it does not lower it")
	check(SaidTimes(A, "Settings, Automatic, changes that") == 1 and SaidTimes(A, "Your camp is on the guild's map") == 1, "the player is told once of the camp, not at every cast")
	check(A.ns.Camps.castSeen.name == "Basic Campfire" and A.ns.Camps.castSeen.spell == 1307227 and #A.ns.Camps.castLog == 5, "the casts are kept for the self-check", #A.ns.Camps.castLog)

	-- a guildmate lights a fire at a camp that stands : one pin is enough
	B:moveTo(1434, 0.4003, 0.40)
	Cast(B, 1307227)
	sim.advance(2)
	check(#A.ns.Camps.List() == 1 and B.ns.Camps.Mine() == nil, "a fire lit at a guildmate's camp makes no second camp")

	-- a recipe of the open book with a fire's name is a making, not a fire
	local id = A.ns.Camps.Mine().id
	A.ns.Camps.PackUp(id)
	sim.advance(2)
	A.book = { open = true, id = 185, name = "Cooking", skill = 30, max = 75, recipes = { [777002] = { name = "Journeyman Campfire", mats = {} } } }
	Cast(A, 777002)
	sim.advance(2)
	check(A.ns.Camps.Mine() == nil, "a recipe of the open profession book that is named like a fire lights nothing")
	A.book = nil
	-- nothing inside an instance, and nothing from a number the game hides
	A.instance = true
	Cast(A, 1307252)
	A.instance = false
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-x", sim.secret("number"))
	sim.advance(2)
	check(A.ns.Camps.Mine() == nil and #A.errors == 0, "inside an instance, or with the spell hidden, nothing is reported and nothing breaks")
	-- the guildless
	local X = sim.client("Lone Wolf", {})
	X:moveTo(1434, 0.2, 0.2)
	Cast(X, 1307252)
	sim.advance(2)
	check(#X.sent == 0 and #X.errors == 0, "a character without a guild reports to nobody")
	-- set to ask : the report opens instead
	A.ns.Store.Set("campAuto", "ask")
	Cast(A, 1307252)
	sim.advance(1)
	check(A.ns.CampReport.IsOpen() and A.ns.Camps.Mine() == nil, "set to ask, the cast opens the report and sends nothing")
end)

scenario("auto camps: a fire sat by goes on the map, is renewed while sat by, and is packed up when its reporter walks away", function(sim, check)
	local A, B, C = Guild(sim)
	A:moveTo(1434, 0.40, 0.40)
	B:moveTo(1434, 0.4002, 0.40)
	C:moveTo(1434, 0.60, 0.60)
	A:sit(true)
	sim.advance(2)
	local camps = C.ns.Camps.List()
	check(#camps == 1 and camps[1].owner == "Song Sky" and camps[1].how == "S" and camps[1].tier == 1 and camps[1].ready == "fire",
		"sitting down by a fire nobody reported puts it on the guild's map", #camps)
	check(A:said("The fire you sat down by is on the guild's map: Stranglethorn Vale 40.0, 40.0"), "and the player is told")
	C:slash("/dw camps")
	check(C:sees("A fire found burning: Song Sky sat down by it."), "the Camps page says how it came to be known")
	B:sit(true)
	sim.advance(2)
	check(#C.ns.Camps.List() == 1 and B.ns.Camps.Mine() == nil, "a guildmate sitting down by the same fire reports no second camp")
	-- renewed while its reporter sits by it
	local rev = C.ns.Camps.List()[1].rev
	sim.advance(4 * 60)
	check(C.ns.Camps.List()[1].rev == rev, "(not renewed before it is due)")
	sim.advance(2 * 60)
	check(C.ns.Camps.List()[1].rev > rev and C.ns.Camps.List()[1].owner == "Song Sky", "while its reporter sits by it the camp is renewed")
	-- in a fight the game hides auras : what was known stands
	A.aurasHidden = true
	A:fire("UNIT_AURA", "player", { isFullUpdate = true })
	check(A.ns.Camps.sitting == true and #A.errors == 0, "while the game hides auras, nothing is concluded and nothing breaks")
	A.aurasHidden = false
	-- the reporter walks away : packed up after three minutes ; the guildmate still sitting there reports it anew
	B:sit(false)
	A:sit(false)
	A:moveTo(1434, 0.50, 0.40)
	sim.advance(100)
	check(#C.ns.Camps.List() == 1, "a minute and a half away, the camp still stands")
	sim.advance(130)
	check(#C.ns.Camps.List() == 0 and A.ns.Camps.Mine() == nil and A:said("You left your camp at Stranglethorn Vale 40.0, 40.0"), "three minutes away, it is packed up and the player is told", #C.ns.Camps.List())
	check(not C:sees("A fire found burning"), "and gone from the Camps page")

	-- two sit down at the same moment by a fire nobody reported : both report, and one pin stays
	B:moveTo(1434, 0.70, 0.70)
	C:moveTo(1434, 0.7001, 0.70)
	B:sit(true)
	C:sit(true)
	check(B.ns.Camps.Mine() ~= nil and C.ns.Camps.Mine() ~= nil, "(both reported before they heard of each other)")
	sim.advance(4)
	check(#A.ns.Camps.List() == 1 and A.ns.Camps.List()[1].owner == "Brann Oakheart" and C.ns.Camps.Mine() == nil, "one of the two packs up: one pin for one fire",
		#A.ns.Camps.List())
	-- whoever lit a fire keeps the pin over one who only sat by it
	local P = A.ns.Protocol
	local lit = P.MakeId("Mira Vale", sim.server + 5, 9)
	B:hear("Mira Vale", P.Encode("C", { id = lit, rev = sim.server + 5, status = "O", map = 1434, x = 0.7001, y = 0.70, tier = 2, ready = "fire", how = "L" }))
	sim.advance(3)
	check(B.ns.Camps.Mine() == nil, "a fire reported by the one who lit it replaces the report of one who sat by it")
	local _, old = P.Decode(P.Encode("C", { id = lit, rev = 5, status = "O", map = 1434, x = 0.5, y = 0.5 }))
	check(old.how == "-", "a camp from a Dawnwatch that says nothing of how reads as plainly reported")

	-- the switches
	B:sit(false)
	C:sit(false)
	sim.advance(40 * 60)
	check(#A.ns.Camps.List() == 0, "(all camps gone)")
	A.ns.Store.Set("campSpot", false)
	A:moveTo(1434, 0.20, 0.20)
	A:sit(true)
	sim.advance(2)
	check(A.ns.Camps.Mine() == nil, "with the switch off, a fire sat by is not reported")
	A:sit(false)
	A.ns.Store.Set("campSpot", true)
	A.ns.Store.Set("campLeave", false)
	A:sit(true)
	sim.advance(2)
	A:sit(false)
	A:moveTo(1434, 0.60, 0.20)
	sim.advance(6 * 60)
	check(A.ns.Camps.Mine() ~= nil, "with packing up switched off, a camp left behind stands until it runs out")
	A.ns.Store.Set("campLeave", true)
	sim.advance(30)
	check(A.ns.Camps.Mine() ~= nil, "switched on again, the three minutes start then")
	sim.advance(190)
	check(A.ns.Camps.Mine() == nil, "and when they are over it is packed up")
	-- a camp reported by hand is the player's own to pack up
	A:slash("/dw camp")
	A:click("Report Camp")
	sim.advance(2)
	A:moveTo(1434, 0.20, 0.60)
	sim.advance(6 * 60)
	check(A.ns.Camps.Mine() ~= nil and A.ns.Camps.Mine().auto == nil, "a camp reported by hand is not packed up by walking away")
	-- a client with no way to ask for an aura
	local D = sim.client("Tolen Ash", { guild = GUILD })
	D.noAuras = true
	D:reload()
	sim.advance(40)
	check(D.ns.Camps.sitting == false and #D.errors == 0, "a client without the aura function concludes nothing and raises nothing")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

------------------------------------------------------------------------------------------------------------
-- Calls for backup

scenario("auto rally: the draft counts the enemies in view and picks the one aiming at the player", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.45, 0.61)
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 42, true)
	Enemy(A, "nameplate2", "Zul'rak", "SHAMAN", 38)
	A:unit("nameplate3", { name = "Hidden One", hostile = true, faction = "Horde", hidden = true })
	A:unit("nameplate4", { name = "Kobold Miner", hostile = true, faction = "Horde", player = false })
	A:unit("nameplate5", { name = "Duel Partner", class = "MAGE", hostile = true, faction = "Alliance" })
	sim.advance(1)
	local near = A.ns.Watch.Near()
	check(near.count == 3 and near.now == 3 and near.aimed and near.aimed.name == "Grukk", "three hostile players are in view: one of them unnamed, creatures and duel partners not counted", near.count)
	A:slash("/dw rally")
	local count, enemy, auto = A.ns.RallyDraft.Enemy()
	check(count == 3 and enemy == "Grukk" and auto == true and A:sees("3 seen"), "the draft opens with the count and the attacker filled in", tostring(count) .. " " .. tostring(enemy))
	Enemy(A, "nameplate6", "Morg", "WARRIOR", 40)
	sim.advance(1)
	check(A:sees("4 seen"), "one more comes into view while the draft is open: the count follows")
	A:plateGone("nameplate2")
	A:plateGone("nameplate6")
	sim.advance(125)
	check(A:sees("4 seen") and A.ns.Watch.Near().now == 2 and A.ns.Watch.Near().count == 2, "enemies out of sight have not left: the draft's count does not fall", A.ns.Watch.Near().now)
	-- the attacker taken out, while the count is still Dawnwatch's
	A:click("Grukk (Rogue 42)")
	sim.advance(3)
	check(select(2, A.ns.RallyDraft.Enemy()) == nil and select(3, A.ns.RallyDraft.Enemy()) == true, "clicking the attacker takes them out, and nobody is picked again")
	-- the number by hand from here on
	A:click("-")
	check(A.ns.RallyDraft.Enemy() == 3 and not A:sees("3 seen") and select(3, A.ns.RallyDraft.Enemy()) == false, "minus sets the number by hand, one less")
	Enemy(A, "nameplate7", "Krag", "HUNTER", 41)
	Enemy(A, "nameplate8", "Vosh", "MAGE", 39)
	sim.advance(1)
	check(A.ns.RallyDraft.Enemy() == 3, "and what was set by hand stays, whoever comes into view")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	local call = B.ns.Rally.List()[1]
	check(call ~= nil and call.count == 3 and call.enemy == "", "the call says what the player settled on", call and call.count)

	-- switched off : the draft opens empty, as it used to
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.ns.Store.Set("rallyCount", false)
	C:moveTo(1434, 0.30, 0.30)
	Enemy(C, "nameplate1", "Grukk", "ROGUE", 42, true)
	sim.advance(1)
	C:slash("/dw rally")
	check(C.ns.RallyDraft.Enemy() == 0 and select(2, C.ns.RallyDraft.Enemy()) == nil and C:sees("unknown"), "with counting switched off the draft opens with nothing filled in")
	C:click("+")
	check(C.ns.RallyDraft.Enemy() == 1 and C:sees("1"), "and plus and minus work as before")
	-- one click, for those who chose it
	C.ns.Store.Set("rallyQuick", true)
	sim.advance(10) -- the sighting told and what the login still had to say are out
	local before = #C.sent
	C:click("Send to Guild")
	sim.advance(2)
	check(#C.sent == before + 1 and not C.ns.RallyDraft.IsOpen(), "with one click chosen in Settings, Send sends at once")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

-- A fight in the open world that the player loses : the enemies come into view, the player is hurt and dies,
-- and the view empties. enemies = { { token, name, class, level, aims }, ... }
local function Killed(sim, client, enemies)
	for _, one in ipairs(enemies) do Enemy(client, one[1], one[2], one[3], one[4], one[5]) end
	client.combat = true
	client:fire("PLAYER_REGEN_DISABLED")
	client:fire("UNIT_COMBAT", "player", "WOUND", "", 300, 1)
	client:die()
	client.combat = false
	client:fire("PLAYER_REGEN_ENABLED")
	sim.advance(2) -- the game's recap, and what follows from it
	for _, one in ipairs(enemies) do client:plateGone(one[1]) end
end

local function Risen(sim, client, x, y, wait)
	client:release(0.9, 0.1)
	client:revive()
	client:moveTo(1434, x, y)
	sim.advance(wait or 60)
end

local function OpenCalls(client, owner)
	local count, last = 0, nil
	for _, call in ipairs(client.ns.Rally.List()) do
		if call.owner == owner and client.ns.Rally.State(call) == "open" then count, last = count + 1, call end
	end
	return count, last
end

scenario("auto rally: killed twice by the same player, the call goes out by itself ; nothing pops up in a fight", function(sim, check)
	local A, B = Guild(sim, 2)
	A.ns.Store.Set("rallyChat", true) -- even so, nothing may be said in guild chat by itself
	A:moveTo(1434, 0.45, 0.61, "Nesingwary's Expedition")
	-- a fight : hurt, with a hostile player on the player
	Enemy(A, "nameplate1", "Zul'rak", "SHAMAN", 38)
	Enemy(A, "nameplate2", "Grukk", "ROGUE", 42, true)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
	sim.advance(3)
	check(not A.ns.RallyDraft.OfferShown() and not A.ns.RallyDraft.IsOpen() and #B.ns.Rally.List() == 0,
		"hurt in a fight with a hostile player on the player: nothing pops up and nothing is sent")
	-- the first death
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 300, 1)
	A:die()
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(3)
	check(#B.ns.Rally.List() == 0 and not A.ns.RallyDraft.OfferShown(), "one death calls nobody, and nothing asks")
	local first = A.ns.Watch.LastDeath()
	check(first ~= nil and #first.on == 1 and first.on[1] == "Grukk" and first.count == 2, "the death notes who was on the player and how many were about", first and #first.on)
	A:plateGone("nameplate1")
	A:plateGone("nameplate2")
	Risen(sim, A, 0.47, 0.63, 120)

	-- the second death, to the same player, at another spot
	Killed(sim, A, { { "nameplate3", "Grukk", "ROGUE", 42, true } })
	local count, call = OpenCalls(B, "Song Sky")
	check(count == 1, "the second death to the same player calls the guild by itself", count)
	check(call ~= nil and call.dead == true and call.enemy == "Grukk" and call.class == "ROGUE" and call.level == 42, "the call names that player")
	check(call ~= nil and math.abs(call.x - 0.47) < 0.0001 and math.abs(call.y - 0.63) < 0.0001, "from the place of this death")
	check(call ~= nil and call.count == 1 and call.note == "Killed twice by the same player.", "with how many were about, and a word saying why", call and call.note)
	check(B.ns.Alert.Shown() ~= nil and B:sees("has fallen and calls for backup!") and B:sees("Enemy: Grukk (Rogue 42)"), "the guildmate gets the banner, as for any call")
	check(A:said("Grukk was on you at your last two deaths: Dawnwatch has called the guild for backup at Stranglethorn Vale 47.0, 63.0"), "the player is told in chat")
	check(A.ns.RallyDraft.OfferKind() == "called" and A:sees("Grukk (Rogue 42) was on you at your last two deaths. Your call for backup is out."),
		"and on screen, with the way back")
	check(A:button("Call Now") == nil and A:button("Rally for Backup") == nil, "it asks nothing")
	check(#A.spoken == 0, "nothing is said in guild chat, though the player has that ticked for the calls they send")
	check((A.ns.Watch.Get("Grukk").deaths or 0) == 0, "and no death is counted against the player it names")
	check(not A.ns.Hub.IsOpen() and not A.ns.RallyDraft.IsOpen(), "no window opens")
	A:click("Call It Off")
	sim.advance(2)
	check(A.ns.Rally.Mine() == nil and not A.ns.RallyDraft.OfferShown() and B:said("Song Sky marked the area secured."), "Call It Off closes the call for everyone")

	-- every second death, not every death after the first
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate4", "Grukk", "ROGUE", 42, true } })
	check(A.ns.Rally.Mine() == nil and not A.ns.RallyDraft.OfferShown(), "a third death does not call again: each death counts towards one pair")
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate5", "Grukk", "ROGUE", 42, true } })
	check(A.ns.Rally.Mine() ~= nil and A.ns.RallyDraft.OfferKind() == "called", "the fourth does")
	-- the note does not stay on screen in a fight
	A:release(0.9, 0.1)
	A:revive()
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	check(not A.ns.RallyDraft.OfferShown() and A.ns.Rally.Mine() ~= nil, "the note is gone the moment a fight starts; the call stays")
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	check(#A.spoken == 0, "still nothing was said in guild chat")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("auto rally: what does not count as killed twice", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.45, 0.61)
	-- two deaths, two different players
	Killed(sim, A, { { "nameplate1", "Grukk", "ROGUE", 42, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Morg", "WARRIOR", 40, true } })
	check(OpenCalls(B, "Song Sky") == 0, "two deaths to two different players call nobody")
	-- the first of them again : the death in between does not hide it
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate3", "Grukk", "ROGUE", 42, true } })
	local count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Grukk", "killed again by the first of them: that is twice, whoever came between", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- long apart
	Killed(sim, A, { { "nameplate1", "Krag", "HUNTER", 41, true } })
	Risen(sim, A, 0.45, 0.61, 16 * 60)
	Killed(sim, A, { { "nameplate2", "Krag", "HUNTER", 41, true } })
	check(OpenCalls(B, "Song Sky") == 0, "two deaths to the same player more than a quarter of an hour apart are not \"twice\"")
	Risen(sim, A, 0.45, 0.61, 1000)

	-- a hostile player who only stands near, while something else kills the player
	Killed(sim, A, { { "nameplate1", "Vosh", "MAGE", 39 } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Vosh", "MAGE", 39 } })
	check(OpenCalls(B, "Song Sky") == 0 and #A.ns.Watch.LastDeath().on == 0, "a hostile player who stood near and never aimed at the player is not taken for the killer")
	Risen(sim, A, 0.45, 0.61, 1000)

	-- the client will not say who aims at whom : nobody is guessed
	A.hideComparisons = true
	Killed(sim, A, { { "nameplate1", "Sizzik", "MAGE", 40, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Sizzik", "MAGE", 40, true } })
	check(OpenCalls(B, "Song Sky") == 0, "where the client hides who aims at whom, nobody is taken for the killer and no call goes out by itself")
	Risen(sim, A, 0.45, 0.61, 1000)
	-- but the game's own recap, where an addon may read it, names the killing blow
	A.recap = { { sourceName = "Sizzik" } }
	Killed(sim, A, { { "nameplate1", "Sizzik", "MAGE", 40, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Sizzik", "MAGE", 40, true } })
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Sizzik", "named by the game's death recap at both deaths: that counts", count)
	A.recap, A.hideComparisons = nil, false
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- switched off
	A.ns.Store.Set("rallyRepeat", false)
	Killed(sim, A, { { "nameplate1", "Thokk", "WARRIOR", 44, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Thokk", "WARRIOR", 44, true } })
	check(OpenCalls(B, "Song Sky") == 0 and not A.ns.RallyDraft.OfferShown(), "switched off, nothing goes out by itself")
	A.ns.Store.Set("rallyRepeat", true)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- a call of the player's own is open already : it is left as the player wrote it
	Killed(sim, A, { { "nameplate1", "Urzog", "SHAMAN", 43, true } })
	Risen(sim, A, 0.30, 0.30, 30)
	A:slash("/dw rally")
	A:type("note", "by the river")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(30)
	A:moveTo(1434, 0.45, 0.61)
	Killed(sim, A, { { "nameplate2", "Urzog", "SHAMAN", 43, true } })
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.note == "by the river" and math.abs(call.x - 0.30) < 0.0001 and call.dead == false, "with a call of the player's own open, it is left as they wrote it", call and call.note)
	check(A.ns.RallyDraft.OfferKind() ~= "called", "and nothing is announced")
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- the player is writing a call : nothing is sent over their head
	Killed(sim, A, { { "nameplate1", "Zagra", "HUNTER", 42, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	A:slash("/dw rally")
	Killed(sim, A, { { "nameplate2", "Zagra", "HUNTER", 42, true } })
	check(OpenCalls(B, "Song Sky") == 0 and A.ns.RallyDraft.IsOpen(), "while the draft is open, nothing is sent over the player's head")
	A.ns.RallyDraft.Close()

	-- inside an instance there is no place to send
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.instance = true
	Killed(sim, C, { { "nameplate1", "Grukk", "ROGUE", 42, true } })
	C:revive()
	sim.advance(60)
	Killed(sim, C, { { "nameplate2", "Grukk", "ROGUE", 42, true } })
	check(OpenCalls(B, "Mira Vale") == 0 and C.ns.Rally.Mine() == nil, "inside an instance nothing is called")

	-- the first death is remembered over a reload
	local D = sim.client("Tolen Ash", { guild = GUILD, x = 0.7, y = 0.7 })
	sim.advance(30)
	Killed(sim, D, { { "nameplate1", "Grukk", "ROGUE", 42, true } })
	D:release(0.9, 0.1)
	D:revive()
	D:reload()
	sim.advance(40)
	D:moveTo(1434, 0.7, 0.7)
	Killed(sim, D, { { "nameplate2", "Grukk", "ROGUE", 42, true } })
	count, call = OpenCalls(B, "Tolen Ash")
	check(count == 1 and call.enemy == "Grukk", "a reload between the two deaths forgets nothing", count)

	-- a character with no guild : nobody to call
	local X = sim.client("Lone Wolf", {})
	sim.advance(30)
	Killed(sim, X, { { "nameplate1", "Grukk", "ROGUE", 42, true } })
	X:release(0.9, 0.1)
	X:revive()
	sim.advance(60)
	Killed(sim, X, { { "nameplate2", "Grukk", "ROGUE", 42, true } })
	check(#X.ns.Rally.List() == 0 and not X.ns.RallyDraft.OfferShown(), "without a guild there is nobody to call")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #D.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

scenario("auto rally: the game's death recap says whose doing a death was", function(sim, check)
	local A, B = Guild(sim, 2)
	local count, call, death
	A:moveTo(1434, 0.45, 0.61)
	-- killed by creatures, twice, with the same hostile player standing by with the player in their sights
	A.recap = { { sourceName = "Young Jungle Stalker" }, { sourceName = "Young Jungle Stalker" }, { sourceName = "Jungle Stalker" } }
	Killed(sim, A, { { "nameplate1", "Grukk", "ROGUE", 42, true } })
	death = A.ns.Watch.LastDeath()
	check(death.pve == true and #death.on == 0 and death.rc.creatures == 3 and death.rc.players == 0 and death.rc.kb == "creature",
		"a death whose last blows were all creatures' is nobody's kill, whoever was aiming at the player", death.rc and death.rc.creatures)
	A:slash("/dw rally")
	check(select(2, A.ns.RallyDraft.Enemy()) == nil and select(2, A.ns.RallyDraft.Site()) == true, "a call written from the place of that death names nobody: the bystander is not picked")
	A.ns.RallyDraft.Close()
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Grukk", "ROGUE", 42, true } })
	check(OpenCalls(B, "Song Sky") == 0 and not A.ns.RallyDraft.OfferShown(), "killed by creatures twice with the same hostile player looking on: nothing is called, nothing pops up")
	Risen(sim, A, 0.45, 0.61, 1000)

	-- jumped while fighting creatures : a creature lands the last blow, the player is among the last blows
	A.recap = { { sourceName = "Jungle Stalker" }, { sourceName = "Morg" }, { sourceName = "Jungle Stalker" } }
	Killed(sim, A, { { "nameplate1", "Morg", "WARRIOR", 40 } })
	death = A.ns.Watch.LastDeath()
	check(death.pvp == true and death.on[1] == "Morg" and death.rc.kb == "creature" and death.rc.listed == 1,
		"a hostile player among the last blows was on the player, though a creature struck the last and nobody was seen aiming", death.on[1])
	check((A.ns.Watch.Get("Morg").deaths or 0) == 0, "that death is not counted against them: the killing blow was not theirs")
	Risen(sim, A, 0.45, 0.61, 60)
	A.recap = { { sourceName = "Morg" }, { sourceName = "Morg" } }
	Killed(sim, A, { { "nameplate2", "Morg", "WARRIOR", 40 } })
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Morg" and call.class == "WARRIOR", "among the last blows at two deaths: the call goes out and names them", count)
	check((A.ns.Watch.Get("Morg").deaths or 0) == 1, "and the killing blow the recap names is counted against them")
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- the recap writes a fuller name than the list holds
	A.recap = { { sourceName = "Krag Ironjaw" } }
	Killed(sim, A, { { "nameplate1", "Krag", "HUNTER", 41 } })
	check(A.ns.Watch.LastDeath().rc.words == 2, "(the recap's name has two words; the list holds one)")
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Krag", "HUNTER", 41 } })
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Krag" and call.class == "HUNTER", "a recap that writes a fuller name than the list holds still finds them", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- a creature whose name begins with a word some player, seen long ago, is called
	Enemy(A, "mouseover", "Jungle", "DRUID", 30)
	A.units["mouseover"] = nil
	sim.advance(400)
	A.recap = { { sourceName = "Jungle Stalker" } }
	Killed(sim, A, {})
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, {})
	check(OpenCalls(B, "Song Sky") == 0 and A.ns.Watch.LastDeath().pve == true, "a creature whose name begins with a word a player seen long ago is called is still a creature")
	Risen(sim, A, 0.45, 0.61, 1000)

	-- where the client says what a source is, that decides
	A.recap = { { sourceName = "Vosh", sourceGUID = "Creature-0-1-2-3-4-5" } }
	Killed(sim, A, { { "nameplate1", "Vosh", "MAGE", 39, true } })
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Vosh", "MAGE", 39, true } })
	death = A.ns.Watch.LastDeath()
	check(OpenCalls(B, "Song Sky") == 0 and death.pve == true and death.rc.kinds == true, "a creature the client calls a creature is one, though it bears a listed player's name")
	Risen(sim, A, 0.45, 0.61, 1000)
	A.recap = { { sourceName = "Unseen Stabber", sourceGUID = "Player-1-00000001" } }
	Killed(sim, A, {})
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, {})
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Unseen Stabber" and call.class == "-", "a player the client calls a player counts, though Dawnwatch never saw them", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)
	A.recap = { { sourceName = "Zagra", sourceFlags = 1352 } } -- the combat log's flags : a hostile player
	Killed(sim, A, {})
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, {})
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Zagra", "the same by the combat log's flags, where the client gives those", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)
	-- a pet's blow : somebody's pet, nobody's name
	A.recap = { { sourceName = "Cat", sourceFlags = 4424 } }
	Killed(sim, A, { { "nameplate1", "Urzog", "SHAMAN", 43, true } })
	death = A.ns.Watch.LastDeath()
	check(death.pve == nil and death.pvp == nil and #death.on == 0 and death.rc.pets == 1, "a pet's blow names nobody, and is not a death by creatures either")
	Risen(sim, A, 0.45, 0.61, 1000)

	-- every source hidden : the recap says nothing, and who was aiming at the player is all there is again
	A.recap = { {}, {} }
	Killed(sim, A, { { "nameplate1", "Thokk", "WARRIOR", 44, true } })
	check(A.ns.Watch.LastDeath().recap == nil and A.ns.Watch.LastDeath().rc.hidden == 2, "(a recap with every source hidden is kept as numbers only)")
	Risen(sim, A, 0.45, 0.61, 60)
	Killed(sim, A, { { "nameplate2", "Thokk", "WARRIOR", 44, true } })
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Thokk", "a recap with every source hidden says nothing: who was aiming at the player decides, as where there is no recap", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	Risen(sim, A, 0.45, 0.61, 1000)

	-- the player's own word about the earlier death
	A.recap = nil
	Killed(sim, A, {})
	A.ns.Watch.NameKiller("Sizzik")
	Risen(sim, A, 0.45, 0.61, 60)
	A.recap = { { sourceName = "Sizzik", sourceGUID = "Player-1-00000002" } }
	Killed(sim, A, {})
	count, call = OpenCalls(B, "Song Sky")
	check(count == 1 and call.enemy == "Sizzik", "the killer the player named for the earlier death counts as on them then", count)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)

	-- the self-check says what the recap gave, in numbers
	local line
	for _, text in ipairs(A.ns.Diag.Lines()) do
		if text:find("Death recap of it", 1, true) then line = text end
	end
	check(line ~= nil and line:find("1 blows: 1 by players (1 on your Watch list), 0 by creatures", 1, true) ~= nil and line:find("killing blow by player", 1, true) ~= nil
		and not line:find("Sizzik", 1, true), "the self-check says what the last recap gave, in numbers and without a name", line)
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("auto rally: asked after a death by choice ; the call from there still says who and how many", function(sim, check)
	local A, B = Guild(sim, 2)
	check(A.ns.Store.Setting("deathAsk") == "never", "being asked after a death starts switched off")
	A.ns.Store.Set("deathAsk", "always")
	A.ns.Store.Set("rallyRepeat", false) -- the deaths here are to the same player : this is about the offer and the draft
	A:moveTo(1434, 0.45, 0.61)
	Enemy(A, "nameplate1", "Zul'rak", "SHAMAN", 38)
	Enemy(A, "nameplate2", "Grukk", "ROGUE", 42, true)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 300, 1)
	check(not A.ns.RallyDraft.OfferShown(), "(nothing asks during the fight)")
	A:die()
	A:plateGone("nameplate1")
	A:plateGone("nameplate2")
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(25)
	A:release(0.9, 0.1)
	check(A.ns.RallyDraft.OfferKind() == "death" and A.ns.Watch.Near().now == 0, "the player lies dead and nobody is in view any more")
	local before = #A.sent
	A:click("Call Now")
	sim.advance(2)
	local count, call = OpenCalls(B, "Song Sky")
	check(#A.sent == before + 1 and call ~= nil and call.dead == true and call.enemy == "Grukk" and call.count == 2, "one click on the offer: the call from the place of the death names the one who was on the player, and how many there were",
		call and (tostring(call.enemy) .. " " .. tostring(call.count)))
	check(call ~= nil and math.abs(call.x - 0.45) < 0.0001, "and its place is where the player fell, not the graveyard")
	check(A:said("Your call is out: Stranglethorn Vale 45.0, 61.0") and not A.ns.Hub.IsOpen(), "the player is told in chat; no window opens")
	check(#A.spoken == 0, "and nothing is said in guild chat unless the player chose that")
	check((A.ns.Watch.Get("Grukk").deaths or 0) == 0, "an attacker picked by Dawnwatch is not counted as the killer")
	A:revive()
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	sim.advance(130)

	-- a second death, and the draft opened long after the view emptied
	A:moveTo(1434, 0.45, 0.61)
	Enemy(A, "nameplate1", "Zul'rak", "SHAMAN", 38)
	Enemy(A, "nameplate2", "Grukk", "ROGUE", 42, true)
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("UNIT_COMBAT", "player", "WOUND", "", 300, 1)
	A:die()
	A:plateGone("nameplate1")
	A:plateGone("nameplate2")
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(125) -- the most counted is remembered a minute and a half after they were last in sight
	check(not A.ns.RallyDraft.OfferShown() and A.ns.Watch.Near().count == 0 and A.ns.Rally.Mine() == nil, "(two minutes later the offer is gone, nobody is counted any more, and nothing was sent)", A.ns.Watch.Near().count)
	A:slash("/dw rally")
	local seen, enemy = A.ns.RallyDraft.Enemy()
	check(seen == 2 and enemy == "Grukk" and select(2, A.ns.RallyDraft.Site()) == true, "the draft opened then still holds the place of the death, the count and the one who was on the player",
		tostring(seen) .. " " .. tostring(enemy))
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	check((A.ns.Watch.Get("Grukk").deaths or 0) == 0, "and sending it does not count the death against one Dawnwatch picked")
	A:revive()
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	sim.advance(130)

	-- "only if enemies were seen"
	A.ns.Store.Set("deathAsk", "seen")
	sim.advance(200)
	A:moveTo(1434, 0.45, 0.61)
	A:die()
	sim.advance(1)
	check(not A.ns.RallyDraft.OfferShown(), "\"only when players killed me\": a death with nobody about asks nothing")
	A:release(0.9, 0.1)
	A:revive()
	A:moveTo(1434, 0.45, 0.61)
	Enemy(A, "nameplate3", "Morg", "WARRIOR", 40, true)
	sim.advance(1)
	A.recap = { { sourceName = "Jungle Stalker" }, { sourceName = "Jungle Stalker" } }
	A:die()
	sim.advance(1)
	check(not A.ns.RallyDraft.OfferShown() and A.ns.Watch.LastDeath().pve == true, "a death by creatures asks nothing, though a hostile player was in view")
	A:release(0.9, 0.1)
	A:revive()
	A:moveTo(1434, 0.45, 0.61)
	A.recap = { { sourceName = "Morg" } }
	A:die()
	check(not A.ns.RallyDraft.OfferShown(), "(the question waits for the recap to be read)")
	sim.advance(1)
	check(A.ns.RallyDraft.OfferKind() == "death", "a death with a hostile player among the last blows does ask")
	A:click("Not Now")
	A:release(0.9, 0.1)
	A:revive()
	A:moveTo(1434, 0.45, 0.61)
	A.recap = nil
	A:die()
	sim.advance(1)
	check(A.ns.RallyDraft.OfferKind() == "death", "where the recap cannot be read, a hostile player seen stands in for it")
	-- an offer does not stay on screen in a fight
	A:release(0.9, 0.1)
	A:revive()
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	check(not A.ns.RallyDraft.OfferShown(), "the offer is gone the moment a fight starts")
	-- a death inside an instance, soon after one outside : the old place is not offered again
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	A.ns.Store.Set("deathAsk", "always")
	A.instance = true
	A:die()
	sim.advance(1)
	check(not A.ns.RallyDraft.OfferShown() and A.ns.Rally.DeathSite() ~= nil, "a death inside an instance asks nothing, though the place of an earlier death outside is still remembered")
	A.instance = false
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("auto rally: a call said in guild chat too, kept up to date, and asked about when it has gone quiet", function(sim, check)
	local A, B = Guild(sim, 2)
	A:moveTo(1434, 0.45, 0.61, "Nesingwary's Expedition")
	Enemy(A, "target", "Grukk", "ROGUE", 42, true)
	sim.advance(1)
	A:slash("/dw rally")
	A:click("Also say it in guild chat")
	check(A.ns.Store.Setting("rallyChat") == true, "the draft's box switches saying it in guild chat on")
	A:type("note", "at the bridge")
	A:click("Send to Guild")
	check(#A.spoken == 0, "nothing is said before the confirming click")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	check(#A.spoken == 1 and A.spoken[1].text == "Backup needed at Stranglethorn Vale 45.0, 61.0 (Nesingwary's Expedition). Enemy: Grukk (Rogue 42). \"at the bridge\"",
		"the click that sends the call says one plain line in guild chat", A.spoken[1] and A.spoken[1].text)
	local lines = B.ns.Chat.Lines()
	check(#lines == 1 and lines[1].text:find("Backup needed at Stranglethorn Vale", 1, true) ~= nil, "which every guildmate reads, Dawnwatch or not")
	check(#B.ns.Rally.List() == 1, "and the call itself went to Dawnwatch as before")

	-- more enemies come into view : the open call follows, upwards only
	sim.advance(25)
	Enemy(A, "nameplate1", "Zul'rak", "SHAMAN", 38)
	Enemy(A, "nameplate2", "Morg", "WARRIOR", 40)
	sim.advance(6)
	check(B.ns.Rally.List()[1].count == 3 and A:said("Your call now says 3 enemies."), "the open call's count follows what comes into view", B.ns.Rally.List()[1].count)
	check(#A.spoken == 1, "without another line in guild chat")
	check(B.ns.Rally.List()[1].enemy == "Grukk" and B.ns.Rally.List()[1].note == "at the bridge", "and everything else in the call stays as it was")
	A:plateGone("nameplate1")
	sim.advance(40)
	check(B.ns.Rally.List()[1].count == 3, "it does not fall when one goes out of sight")
	A.ns.Store.Set("rallyFollow", false)
	Enemy(A, "nameplate3", "Krag", "HUNTER", 41)
	Enemy(A, "nameplate4", "Vosh", "MAGE", 39)
	sim.advance(40)
	check(B.ns.Rally.List()[1].count == 3, "switched off, the call is left alone")

	-- quiet : asked once whether the area is secured
	A.units = {}
	A:fire("PLAYER_TARGET_CHANGED")
	sim.advance(100)
	check(not A.ns.RallyDraft.OfferShown(), "(not asked before three quiet minutes)")
	sim.advance(50)
	check(A.ns.RallyDraft.OfferKind() == "quiet" and A:sees("No enemy seen for 3 min. Is the area secured? Your call is still open."), "three minutes without an enemy in sight: the caller is asked whether the area is secured")
	A:click("Not Yet")
	sim.advance(240)
	check(not A.ns.RallyDraft.OfferShown() and A.ns.Rally.Mine() ~= nil, "asked once a call: Not Yet is not asked again")
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	sim.advance(30)

	-- the next call : the game takes no line from an addon just now, so the line waits in the game's own chat box
	A:moveTo(1434, 0.50, 0.50, "")
	A.chatBlocked = true
	A:slash("/dw rally")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	check(#A.spoken == 1 and A.chatBox.shown and A.chatBox.kind == "GUILD" and A.chatBox.text:find("Backup needed at Stranglethorn Vale 50.0, 50.0", 1, true) ~= nil,
		"a line the game does not take from an addon waits in the game's own chat box", tostring(A.chatBox.text))
	check(A:said("press Enter there") and A.ns.Rally.Mine() ~= nil, "the player is told so, and the call to Dawnwatch went out all the same")
	sim.advance(200)
	check(A.ns.RallyDraft.OfferKind() == "quiet", "(the second call goes quiet too)")
	A:click("Area Secured")
	sim.advance(2)
	check(A.ns.Rally.Mine() == nil and B:said("Song Sky marked the area secured."), "Area Secured on the question closes the call for everyone")
	A.ns.Store.Set("secureOffer", false)
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

------------------------------------------------------------------------------------------------------------
-- The plan and its farm list

local function Tailoring(sim)
	sim.items[2589], sim.items[2996], sim.items[2320], sim.items[4238], sim.items[4343], sim.items[2318] =
		"Linen Cloth", "Bolt of Linen Cloth", "Coarse Thread", "Linen Bag", "Brown Linen Pants", "Light Leather"
	return { open = true, id = 197, name = "Tailoring", skill = 60, max = 75, recipes = {
		[2963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } }, out = 2996 },
		[3914] = { name = "Brown Linen Pants", mats = { { 2996, 2 }, { 2320, 1 } }, out = 4343 },
		[3915] = { name = "Linen Bag", mats = { { 2996, 3 }, { 2320, 3 } }, out = 4238 },
	} }
end

local function Row(client, item)
	for _, row in ipairs(client.ns.Plan.Needs().list) do
		if row.item == item then return row end
	end
	return nil
end

scenario("plan: what the recipes take, what is there, what is still to get, and the farm list that follows the bags", function(sim, check)
	local A, B = Guild(sim, 2)
	A.book = Tailoring(sim)
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(3)
	A:fire("TRADE_SKILL_CLOSE")
	A.bags[2589], A.bags[2320], A.banked[2320] = 4, 1, 2
	local Plan = A.ns.Plan
	check(#Plan.Needs().list == 0 and A.ns.FarmList.Shown() == 0, "an empty plan takes nothing and shows no farm list")
	local ok, count = Plan.Add(A.ns.Artisans.Search("Linen Bag")[1], 2)
	check(ok and count == 2, "a recipe goes on the plan, twice")
	local now = Plan.Needs()
	local cloth, thread, bolt = Row(A, 2589), Row(A, 2320), Row(A, 2996)
	check(#now.list == 3 and now.missing == 2, "two bags take bolts and thread, and the bolts take cloth", #now.list)
	check(bolt and bolt.need == 6 and bolt.made == 6 and bolt.maker == "Bolt of Linen Cloth" and bolt.missing == 0, "bolts the player can make are broken down: six makings", bolt and bolt.made)
	check(cloth and cloth.need == 12 and cloth.have == 4 and cloth.missing == 8, "twelve cloth for them, four in the bags, eight to get", cloth and cloth.missing)
	check(thread and thread.need == 6 and thread.have == 3 and thread.bags == 1 and thread.missing == 3, "the bank counts as had: three thread of six", thread and thread.have)
	check(now.list[1].item == 2320 and now.list[2].item == 2589 and now.list[3].item == 2996, "what is short comes first")
	check(A.ns.FarmList.Shown() == 2, "the farm list is on screen with the two materials to gather", A.ns.FarmList.Shown())
	check(A:sees("4 / 12") and A:sees("Linen Cloth") and A:sees("3 / 6"), "with the player's count beside each")
	check(Plan.ChatText() == "Looking for: 3 Coarse Thread, 8 Linen Cloth (for Linen Bag x2). Can anyone help?", "what is missing as one line for guild chat", Plan.ChatText())

	-- the page
	A:slash("/dw plan")
	check(A.ns.Hub.Current() == "plan" and A:sees("Linen Bag") and A:sees("Tailoring  -  you make it") and A:sees("1 recipe planned."), "the Plan page lists the recipe and who makes it")
	check(A:sees("8 to get  -  for Bolt of Linen Cloth") and A:sees("you make it: 6 x Bolt of Linen Cloth  -  for Linen Bag") and A:sees("2 of 3 still short"), "and what it takes, line by line")
	A:click("Break down what I can make")
	check(#Plan.Needs().list == 2 and Row(A, 2996).missing == 6 and Row(A, 2589) == nil, "not broken down, the bolts themselves are what is missing")
	A:click("Break down what I can make")
	check(Row(A, 2589) ~= nil and Row(A, 2589).missing == 8, "and broken down again")
	-- a making that gives two
	A.book.recipes[2963].yield = 2
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(3)
	check(Row(A, 2996).made == 3 and Row(A, 2589).need == 6 and Row(A, 2589).missing == 2, "a making that gives two bolts halves the makings and the cloth", Row(A, 2996).made)

	-- the bags
	A:moveTo(1434, 0.30, 0.30)
	A.bags[2996] = 1
	A:loot(2996, 0)
	sim.advance(1)
	check(Plan.FoundText(2996) == nil and Row(A, 2589).need == 6, "(a bolt made while the profession book is open was not found anywhere)")
	A.bags[2996] = 0
	A:fire("TRADE_SKILL_CLOSE")
	sim.advance(3)
	A:loot(2589, 1)
	sim.advance(1)
	check(Row(A, 2589).have == 5 and A:sees("5 / 6") and not A:said("That one is complete"), "cloth looted moves the count, on the page and on the farm list")
	A:loot(2589, 1)
	sim.advance(1)
	check(A:said("Linen Cloth: 6 of 6. That one is complete.") and A.ns.FarmList.Shown() == 2, "the last piece says the material is complete; the list stays while thread is short")
	check(Plan.FoundText(2589) == "Stranglethorn Vale (2)" and Row(A, 2589).found == "Stranglethorn Vale (2)", "and where it was found is remembered", tostring(Plan.FoundText(2589)))
	-- bought, not found
	A:fire("MERCHANT_SHOW")
	A:loot(2320, 3)
	sim.advance(1)
	A:fire("MERCHANT_CLOSED")
	check(Plan.FoundText(2320) == nil, "thread bought at a vendor was not found anywhere")
	check(A:said("Everything your plan takes is there.") and A.ns.FarmList.Shown() == 0 and Plan.Needs().missing == 0 and Plan.ChatText() == nil, "with everything there the player is told and the farm list goes")
	check(A:sees("Everything is there."), "and the page says so")
	check(SaidTimes(A, "Linen Cloth: 6 of 6. That one is complete.") == 1, "each material is announced once")
	A:loot(2589, -3)
	sim.advance(1)
	check(A.ns.FarmList.Shown() == 2 and Row(A, 2589).missing == 3, "cloth used up: it is short again and the list is back")
	A.ns.Store.Set("farmTracker", false)
	check(A.ns.FarmList.Shown() == 0, "the farm list can be switched off")
	A:slash("/dw farm")
	check(A.ns.FarmList.Shown() == 2 and A:said("The farm list is on screen."), "/dw farm brings it back")

	-- adding from the search box, and the buttons of a planned recipe
	A:type("plan-search", "pants")
	check(A:sees("Brown Linen Pants") and A:sees("1 recipe matches. Empty the box to see your plan."), "typing a name lists the recipes that match")
	A:click("Add")
	check(Plan.CountOf(3914) == 1, "Add puts the recipe on the plan")
	A:type("plan-search", "")
	check(A:sees("2 recipes planned."), "and with the box empty the plan is back")
	A:click("+")
	check(Plan.CountOf(3915) == 3, "plus adds one")
	A:click("-")
	check(Plan.CountOf(3915) == 2, "minus takes one off")
	Plan.SetCount(3914, 0)
	check(Plan.CountOf(3914) == 0 and #Plan.Crafts() == 1, "a recipe set to none is off the plan")

	-- a material added by hand : by name, and by an item shift-clicked into the box
	A:type("want-item", "Light Leather")
	A:type("want-count", "10")
	A:click("Add Material")
	check(Row(A, 2318) ~= nil and Row(A, 2318).need == 10 and Row(A, 2318).wanted and A:sees("added by you"), "a material no recipe asks for can be added by name", Row(A, 2318) and Row(A, 2318).need)
	A:type("want-item", "Dragon Scale of Nowhere")
	A:click("Add Material")
	check(A:said("Dawnwatch does not know an item called \"Dragon Scale of Nowhere\""), "a name nobody knows is said so")
	A:type("want-item", "")
	A:box("want-item"):SetFocus()
	A.env.ChatFrameUtil.InsertLink("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r")
	check(A:box("want-item"):GetText() == "Linen Cloth", "an item shift-clicked while the box has the keyboard lands in it")
	A:type("want-count", "30")
	A:click("Add Material")
	check(Row(A, 2589).need == 36, "and what was added by hand is added to what the recipes take", Row(A, 2589).need)
	Plan.Want(2589, 0)
	Plan.Want(2318, 0)
	check(Row(A, 2318) == nil and Row(A, 2589).need == 6, "taken off again, the recipes' own need stays")

	-- the guild bank : shown beside, and asked with a click
	sim.vault = { { name = "Supplies", slots = { [1] = { 2589, "Linen Cloth", 20 } } } }
	B:openBank()
	sim.advance(25)
	check(Row(A, 2589).bank == 20 and Row(A, 2589).missing == 3 and A:sees("guild bank 20"), "what the guild bank holds is shown beside, not counted in", Row(A, 2589).bank)
	A:click("Ask Bank")
	sim.advance(2)
	local requests = B.ns.Bank.Requests()
	check(#requests == 1 and requests[1].item == "Linen Cloth" and requests[1].amount == 3 and requests[1].itemId == 2589, "Ask Bank posts a bank request for what is short", #requests)
	A:click("Ask Bank")
	sim.advance(2)
	check(#B.ns.Bank.Requests() == 1 and A:said("You have asked the bank for Linen Cloth already."), "once")
	-- said in guild chat with a click
	A:click("Say in Guild Chat")
	sim.advance(1)
	check(#A.spoken == 1 and A.spoken[1].text == "Looking for: 3 Linen Cloth (for Linen Bag x2). Can anyone help?", "Say in Guild Chat says what is missing, once, at the click", A.spoken[1] and A.spoken[1].text)

	-- from the Artisans page
	A:slash("/dw artisans")
	A:type("recipe-search", "Brown Linen")
	A:click("Add to Plan")
	check(Plan.CountOf(3914) == 1 and A:said("Brown Linen Pants is on your plan. /dw plan shows what it takes."), "Add to Plan on Artisans adds the recipe picked there", Plan.CountOf(3914))
	A:click("Add to Plan")
	check(Plan.CountOf(3914) == 2 and A:said("Brown Linen Pants is on your plan, 2 times."), "and once more at the next click")
	Plan.SetCount(3914, 1)

	-- kept
	A:reload()
	sim.advance(5)
	check(A.ns.Plan.CountOf(3915) == 2 and A.ns.Plan.CountOf(3914) == 1 and A.ns.Plan.FoundText(2589) == "Stranglethorn Vale (2)", "the plan and where things were found are kept on the character")
	check(A.ns.FarmList.Shown() > 0, "and the farm list is back after a reload")
	-- counts the game hides
	A.bagsHidden = true
	A:loot(2589, 0)
	sim.advance(1)
	check(Row(A, 2589).have == 0 and #A.errors == 0, "counts the game hides read as none, and nothing breaks")
	A.bagsHidden = false
	-- cleared with two clicks
	A:slash("/dw plan")
	A:click("Clear Plan")
	check(A.ns.Plan.Any(), "one click on Clear Plan clears nothing")
	A:click("Really Clear?")
	check(not A.ns.Plan.Any() and A.ns.FarmList.Shown() == 0 and A.ns.Plan.FoundText(2589) ~= nil, "the second does; where things were found is kept")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("plan: materials that turn into each other are not broken down in circles ; what cannot be planned is said", function(sim, check)
	local A = Guild(sim, 1)
	sim.items[10938], sim.items[10939], sim.items[10940] = "Lesser Magic Essence", "Greater Magic Essence", "Strange Dust"
	A.book = { open = true, id = 333, name = "Enchanting", skill = 120, max = 150, recipes = {
		[13001] = { name = "Greater Magic Essence", mats = { { 10938, 3 } }, out = 10939 },
		[13002] = { name = "Lesser Magic Essence", mats = { { 10939, 1 } }, out = 10938, yield = 3 },
		[13003] = { name = "Enchant Bracer", mats = { { 10939, 2 }, { 10940, 4 } } },
	} }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(3)
	local Plan = A.ns.Plan
	Plan.Add(A.ns.Artisans.Search("Enchant Bracer")[1], 3)
	local greater, lesser, dust = Row(A, 10939), Row(A, 10938), Row(A, 10940)
	check(#Plan.Needs().list == 3 and greater.need == 6 and greater.made == 6 and lesser.need == 18 and lesser.missing == 18 and lesser.made == nil,
		"greater essences are made of lesser ones, and the lesser are not turned back into greater", lesser and lesser.need)
	check(dust.need == 12 and dust.missing == 12, "beside the dust")
	Plan.Clear()
	Plan.Want(10938, 6)
	check(Row(A, 10938).made == 2 and Row(A, 10939).need == 2 and Row(A, 10939).made == nil and Row(A, 10939).missing == 2, "asked the other way round, the same holds", Row(A, 10939) and Row(A, 10939).need)
	A.bags[10939] = 2
	A:loot(10939, 0)
	sim.advance(1)
	check(Plan.Needs().missing == 0, "with the two greater essences in the bags nothing is missing")
	Plan.Clear()

	-- what cannot be planned
	A.ns.Artisans.AddCustom("Lockpicking", "Rogue", "nothing")
	local custom
	for _, entry in ipairs(A.ns.Artisans.Search("Lockpicking")) do custom = entry end
	local ok, why = Plan.Add(custom, 1)
	check(not ok and why:find("no list of materials", 1, true) ~= nil, "a recipe written by hand has no materials to plan", why)
	ok, why = Plan.Add({ id = 999999, name = "Unheard Of", prof = "Tailoring" }, 1)
	check(not ok and why:find("not known here yet", 1, true) ~= nil, "nor one whose materials have not arrived yet", why)
	for index = 1, 30 do A.ns.Plan.Want(20000 + index, 1) end
	ok, why = Plan.Want(30000, 1)
	check(not ok and why:find("30 materials", 1, true) ~= nil, "the list by hand has an end", why)
	check(not Plan.Want("x", 1), "and takes only items")
	-- a saved plan that is not sound is kept as far as it is
	local char = A.env.DawnwatchCharDB
	char.plan.crafts = { { id = 13003, name = "Enchant Bracer", count = 2 }, "rubbish", { id = "x", name = 4, count = 1 }, { id = 13001, name = "Greater Magic Essence", count = 5000 } }
	char.plan.wants = { [10940] = 3, bad = 2, [5] = "many" }
	char.plan.found = { [10940] = { [1434] = 4 }, [7] = "nowhere" }
	A:reload()
	sim.advance(3)
	check(#A.ns.Plan.Crafts() == 2 and A.ns.Plan.CountOf(13001) == 999 and A.ns.Plan.CountOf(13003) == 2, "a saved plan with rubbish in it is kept as far as it is sound", #A.ns.Plan.Crafts())
	check(A.ns.Plan.FoundText(10940) == "Stranglethorn Vale (4)" and A.ns.Plan.FoundText(7) == nil and #A.errors == 0, "the same for what was found, and nothing breaks")
end)

------------------------------------------------------------------------------------------------------------
-- The switches, and the self-check

scenario("automatic: every switch on one page, the old camp switch carried over, and the self-check says what was seen", function(sim, check)
	local A = Guild(sim, 1)
	A:slash("/dw automatic")
	check(A.ns.Hub.Current() == "automatic" and A:sees("CALLS FOR BACKUP") and A:sees("FIELD CAMPS") and A:sees("CRAFTING"), "the Automatic page stands beside Settings")
	A:click("Count the enemies and pick the attacker for me")
	check(A.ns.Store.Setting("rallyCount") == false, "a box there switches its setting")
	A:click("Report it by itself  v")
	A:click("Ask me")
	check(A.ns.Store.Setting("campAuto") == "ask" and A:button("Ask me  v") ~= nil, "and so does the choice for campfires")
	for _, label in ipairs({ "Call for backup by itself when the same player kills me twice", "Keep my open call's enemy count up to date", "Ask me whether the area is secured",
		"Also say my call in guild chat", "Send a call with one click", "Report a fire I sit down by", "Pack up my camp when I walk away",
		"Show the farm list on screen", "Tell me when a material is complete" }) do
		check(A:button(label) ~= nil, "it has the switch \"" .. label .. "\"")
	end
	A:slash("/dw settings")
	A:slash("/dw auto")
	check(A.ns.Hub.Current() == "automatic", "/dw auto opens it too")
	check(A:hoverAll() > 10, "every switch says what it does when pointed at")

	-- the switch of 0.9.0 and before
	local old = sim.client("Brann Oakheart", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, settings = { campOffer = false, sound = false } } } })
	check(old.ns.Store.Setting("campAuto") == "off" and old.env.DawnwatchDB.settings.campOffer == nil and old.ns.Store.Setting("sound") == false,
		"a camp offer switched off before 0.10.0 means nothing is reported by itself now")
	local kept = sim.client("Mira Vale", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, settings = { campOffer = true } } } })
	check(kept.ns.Store.Setting("campAuto") == "auto", "one left on gets the new default")

	-- the self-check
	sim.spells[1307227], sim.spells[888001] = "Basic Campfire", "Camp Stool"
	A.ns.Store.Set("campAuto", "auto")
	A:moveTo(1434, 0.3, 0.3)
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 888001)
	A:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 1307227)
	A:sit(true)
	A:unit("nameplate1", { name = "Grukk", class = "ROGUE", level = 42, hostile = true, faction = "Horde", aims = true })
	A.bags[6948] = 1
	sim.advance(2)
	local lines = table.concat(A.ns.Diag.Lines(), "\n")
	check(lines:find("Camp casts seen: Basic Campfire 1307227, Camp Stool 888001 (NOT taken for a camp)", 1, true) ~= nil, "the self-check names the camp casts it saw, and the ones it did not know", lines:match("Camp casts seen[^\n]*"))
	check(lines:find("Sitting by a campfire: yes", 1, true) ~= nil and lines:find("Enemies in view: 1 now, 1 at most lately, Grukk aiming at you", 1, true) ~= nil, "whether the player sits by a fire, and who is in view",
		lines:match("Sitting by a campfire[^\n]*"))
	check(lines:find("Bag counts: readable (a hearthstone: 1 in bags, 1 with the bank)", 1, true) ~= nil and lines:find("Plan: 0 recipes, 0 materials, 0 still short", 1, true) ~= nil, "and whether the bags can be counted",
		lines:match("Bag counts[^\n]*"))
	check(#A.errors == 0 and #old.errors == 0 and #kept.errors == 0, "none of it raised an error")
end)

scenario("auto camps: an iron oven, an anvil, a loom put down at a camp is added to it, whoever puts it down", function(sim, check)
	local A, B, C = Guild(sim, 3)
	sim.spells[1307227], sim.spells[1307226], sim.spells[1263067], sim.spells[1307175] = "Basic Campfire", "Iron Oven", "Iron Oven", "Anvil" -- the loom (1307255) has no name here : known by its number alone
	sim.spells[888002] = "Iron Oven"
	A:moveTo(1434, 0.40, 0.40)
	Cast(A, 1307227)
	sim.advance(2)
	Cast(A, 1307226)
	sim.advance(2)
	check(#C.ns.Camps.List() == 1 and C.ns.Camps.List()[1].ready == "fire, iron oven", "the owner's iron oven is added to their camp", C.ns.Camps.List()[1] and C.ns.Camps.List()[1].ready)
	-- a guildmate's anvil at that camp
	B:moveTo(1434, 0.4003, 0.40)
	Cast(B, 1307175)
	sim.advance(3)
	check(B.ns.Camps.Mine() == nil and #C.ns.Camps.List() == 1, "a guildmate's anvil makes no second camp")
	check(C.ns.Camps.List()[1].ready == "fire, iron oven, anvil" and A:said(B.ns.Me() .. " put down an anvil at your camp: it is on the camp's list."),
		"the camp's owner adds it to the camp, and is told who put it down", C.ns.Camps.List()[1].ready)
	check(C.ns.Camps.ReadyText(C.ns.Camps.List()[1]) == "fire, iron oven, anvil", "once the owner has it, nobody shows it twice")
	-- making an iron oven is not putting one down ; a number not listed, with the name, is
	B.book = nil -- the profession book already closed when the making ends
	B:moveTo(1434, 0.55, 0.55)
	Cast(B, 1263067)
	sim.advance(3)
	check(#C.ns.Camps.List() == 1 and B.ns.Camps.Mine() == nil, "making an iron oven, away from any camp, puts no camp on the map, even with the book closed")
	B:moveTo(1434, 0.4003, 0.40)
	-- the owner gone : the others' copies show what was put down, and by whom
	A:logout()
	sim.advance(2)
	Cast(B, 1307255)
	sim.advance(3)
	local camp = C.ns.Camps.List()[1]
	check(C.ns.Camps.ReadyText(camp) == "fire, iron oven, anvil, loom (put down by " .. B.ns.Me() .. ")", "with the owner away, a loom put down there shows on everyone's copy, with who put it down",
		C.ns.Camps.ReadyText(camp))
	C:slash("/dw camps")
	check(C:sees("loom (put down by " .. B.ns.Me() .. ")"), "and the Camps page says so")
	-- where no camp stands, something put down makes one
	B:moveTo(1434, 0.70, 0.70)
	Cast(B, 888002)
	sim.advance(2)
	check(B.ns.Camps.Mine() ~= nil and B.ns.Camps.Mine().ready == "iron oven" and B.ns.Camps.castSeen.what == "iron oven",
		"an iron oven put down where no camp stands is a camp of its own (known by its name, its number not listed)")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

-- Auctionator's interface for other addons, as a client has it : prices = { [item] = { copper, days since seen } }
local function Auctionator(client, prices)
	client.env.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(caller, item)
			assert(caller == "Dawnwatch", "the caller names itself")
			return prices[item] and prices[item][1] or nil
		end,
		GetAuctionAgeByItemID = function(caller, item) return prices[item] and prices[item][2] or nil end,
	} } }
end

scenario("bagnon and auctionator: the bank counted away from it ; the freshest price of the same server type", function(sim, check)
	local A, B, C = Guild(sim, 3)
	local D = sim.client("Wren Dale", { guild = GUILD })
	D.hardcore = true -- another server type
	sim.advance(30)
	sim.items[2840], sim.items[2589] = "Copper Bar", "Linen Cloth"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 10 }, { 2589, 4 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	check(A.ns.Plan.Add(A.ns.Artisans.ByRecipe(2662), 1), "(Copper Chain Pants planned)")
	-- Bagnon : this character's bank, the others', and a guild bank (not counted)
	A.bags[2840] = 2
	A.env.BrotherBags = { forever = {
		[A.ns.Me()] = { [0] = { items = { "2840;2" } }, [-1] = { items = { "2840;5", "2840" } }, [6] = { items = { "2589;3" } }, money = 120 },
		["Other Alt"] = { [0] = { items = { "2840;4" } }, [-1] = { items = { "2840:0:0:0;3" } } },
		["Crimson Dawn*"] = { [1] = { items = { "2840;50" } } },
	} }
	A.ns.Bridges.BagnonAgain()
	local row
	local function Row(item)
		A.ns.Plan.SetBreakdown(A.ns.Plan.Breakdown()) -- reckon again
		for _, each in ipairs(A.ns.Plan.Needs().list) do
			if each.item == item then return each end
		end
	end
	row = Row(2840)
	check(row.have == 8 and row.mine == 6 and row.others == 7 and row.missing == 2, "the bank as Bagnon saw it counts ; the other characters are told beside ; a guild's bank is not",
		row.have .. " " .. row.mine .. " " .. row.others)
	check(Row(2589).have == 3 and Row(2589).mine == 3, "a bank bag counts as the bank")
	A.banked[2840] = 6
	check(Row(2840).have == 8, "where the game counts the bank itself, it is not counted twice")
	A.banked[2840] = nil
	A.ns.Store.Set("useBagnon", false)
	check(Row(2840).have == 2 and Row(2840).others == 0, "with Bagnon switched off, the bags alone")
	A.ns.Store.Set("useBagnon", true)

	-- Auctionator : the player's own prices, and fresher ones from guildmates of the same server type
	local today = math.floor(A.env.GetServerTime() / 86400)
	Auctionator(A, { [2840] = { 500, 3 }, [2589] = { 200, 0 } })
	Auctionator(B, { [2840] = { 450, 0 }, [2589] = { 999, 5 } })
	Auctionator(D, { [2840] = { 1, 0 } })
	check(A.ns.Prices.ServerType() == "C-N-A" and D.ns.Prices.ServerType() == "C-H-A", "the server type : the rules, Hardcore or not, the faction", D.ns.Prices.ServerType())
	check(A.ns.Prices.Best(2840).p == 500 and A.ns.Prices.Best(2840).d == today - 3 and A.ns.Prices.Best(2840).own, "the player's own Auctionator gives a price and the day it was seen")
	A:slash("/dw plan")
	sim.advance(10)
	local best = A.ns.Prices.Best(2840)
	check(best.p == 450 and best.d == today and best.by == B.ns.Me(), "a guildmate's fresher price is asked for and taken", best.p .. " " .. tostring(best.by))
	check(A.ns.Prices.Best(2589).p == 200 and A.ns.Prices.Best(2589).own, "the player's own price stands when it is the fresher")
	check(A.ns.Prices.stats.refused == 0 and D.ns.Prices.stats.refused >= 1 and D.ns.Prices.stats.answered == 0, "someone of another server type neither answers nor is believed")
	local questions = {}
	for _, message in ipairs(A.sent) do
		if message.text:find("^1%^PQ%^") then questions[#questions + 1] = message.text end
	end
	check(#questions == 1 and questions[1]:find("2840:" .. (today - 3), 1, true) and not questions[1]:find("2589:", 1, true),
		"one question, for the price that is not from today, with the day of the price known here", table.concat(questions, " / "))
	local bar
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.mat and widget.item.mat.item == 2840 then bar = widget end
	end
	check(bar ~= nil and bar.name._text:find("|Hitem:2840|h[Copper Bar]|h", 1, true) ~= nil, "on the plan a material's name is a link, in brackets")
	bar._scripts.OnEnter(bar)
	check(A.env.GameTooltip._link == "item:2840" and A.env.GameTooltip._lines[2] and A.env.GameTooltip._lines[2]:find("Auction house: 4s 50c each, seen today by", 1, true) ~= nil,
		"its tooltip is the item's own, with the price under it", A.env.GameTooltip._lines[2])
	check(A:sees("about 11s to buy") and A:sees("2 to get (9s)") and A:sees("in your bank 6") and A:sees("your other characters 7"), "the plan says what buying the rest costs, and where the rest is")
	-- asked once, not again so soon
	local asked = A.ns.Prices.stats.asked
	A.ns.Hub.Refresh("plan")
	sim.advance(10)
	check(A.ns.Prices.stats.asked == asked, "a price fresh today is not asked for again")
	-- the Crafters page says it too
	A:slash("/dw crafters")
	A:type("recipe-search", "chain pants")
	check(A:sees("about 11s to buy the rest"), "a recipe's card says what buying what you lack would cost")
	-- one answer serves everyone : a guildmate without Auctionator, who never asked, has it too
	check(C.ns.Prices.Best(2840) ~= nil and C.ns.Prices.Best(2840).p == 450 and C.ns.Prices.Best(2840).by == B.ns.Me(),
		"a guildmate without Auctionator heard the answer and has the freshest price too", C.ns.Prices.Best(2840) and C.ns.Prices.Best(2840).p)
	check(D.ns.Prices.Best(2840).p == 1, "someone of another server type kept their own")
	-- an answer from another server type, and an older one, change nothing
	local P = C.ns.Protocol
	C:hear(D.ns.Me(), P.Encode("PA", { st = "C-H-A", body = "9999:5:" .. today }))
	check(C.ns.Prices.Best(9999) == nil and C.ns.Prices.stats.refused >= 1, "an answer from another server type is not believed")
	C:hear(B.ns.Me(), P.Encode("PA", { st = "C-N-A", body = "2840:111:" .. (today - 5) }))
	check(C.ns.Prices.Best(2840).p == 450, "an older price heard does not replace a fresher one")
	-- the player's own price of the same day as one heard stands
	Auctionator(A, { [2840] = { 480, 0 }, [2589] = { 200, 0 } })
	check(A.ns.Prices.Best(2840).p == 480 and A.ns.Prices.Best(2840).own, "on the same day the player's own Auctionator stands")
	Auctionator(A, { [2840] = { 500, 3 }, [2589] = { 200, 0 } })
	A:slash("/dw diag")
	check(A:said("Prices: server type C-N-A") and A:said("Bagnon this character's bank read, and 1 other characters") and A:said("Auctionator its prices read"), "the self-check says what was read")
	-- kept across a reload
	A:reload()
	sim.advance(40)
	check(A.ns.Prices.Best(2840).p == 450, "prices heard are kept")
	-- switched off
	C.ns.Store.Set("sharePrices", false)
	local before = C.ns.Prices.stats.asked
	C.ns.Prices.Want({ 2589 })
	sim.advance(10)
	check(C.ns.Prices.stats.asked == before, "with sharing off, nothing is asked")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("prices: a party member outside the guild, of the same server type, answers over the group", function(sim, check)
	local A, B = Guild(sim, 2)
	local X = sim.client("Stranger", {})
	sim.advance(30)
	sim.group = { members = { "Song Sky", "Stranger" }, leader = "Song Sky" }
	sim.groupChanged()
	sim.items[2840] = "Copper Bar"
	Auctionator(X, { [2840] = { 420, 0 } })
	A.ns.Prices.Want({ 2840 })
	sim.advance(10)
	check(A.ns.Prices.Best(2840) ~= nil and A.ns.Prices.Best(2840).p == 420 and A.ns.Prices.Best(2840).by == "Stranger", "the stranger's price came over the party", A.ns.Prices.Best(2840) and A.ns.Prices.Best(2840).by)
	check(#A.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

scenario("prices: an update taken in with /reload - the prices file is missing, nothing raises, the player is told", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[2840] = "Copper Bar"
	A.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 10 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(2)
	A.ns.Plan.Add(A.ns.Artisans.ByRecipe(2662), 1)
	A.without = {}
	for at = 1, #sim.files, 2 do
		local name = sim.files[at]
		if name:sub(-11) == "\\Prices.lua" or name:sub(-11) == "/Prices.lua" then A.without[name] = true end
	end
	check(next(A.without) ~= nil, "(the prices file is found in the list)")
	A:reload()
	sim.advance(30)
	Auctionator(A, { [2840] = { 500, 0 } })
	check(A.ns.Prices == nil and A:said("/reload is not enough"), "without the file, the player is told to start the game again")
	A:slash("/dw plan")
	A:slash("/dw crafters")
	A:type("recipe-search", "chain pants")
	A:slash("/dw diag")
	check(A:said("Prices: NOT LOADED"), "the self-check says what is missing")
	check(#A.errors == 0 and #B.errors == 0, "and the plan and the Crafters page open without an error")
end)
