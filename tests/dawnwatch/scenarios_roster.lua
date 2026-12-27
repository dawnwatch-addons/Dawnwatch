-- Scenarios for the Guild section's three pages : the roster with its member card, Nearby, and My Profile ;
-- and for what stands behind them : roster fields the game may hide, private notes, mains and alts.
-- Joined to scenarios.lua by run.py ; the client stand-ins beyond mock.lua are in mock_roster.lua.

-- The names in the roster list, top to bottom, and who is listed under whom.
local function Rows(sim, client)
	local names, under = {}, {}
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "zone") and rawget(widget, "item") then
			names[#names + 1] = widget.item.member.name
			if widget.item.under then under[widget.item.member.name] = widget.item.under end
		end
	end
	return table.concat(names, ", "), under
end

-- Click a member's row in the roster list.
local function Pick(sim, client, name)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "zone") and rawget(widget, "item") and widget.item.member.name == name then
			widget:Click()
			return true
		end
	end
	error("no row for " .. name, 2)
end

-- Click a column heading of the roster list.
local function Head(sim, client, key)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "dwSort") == key then
			widget:Click()
			return widget
		end
	end
	error("no heading " .. key, 2)
end

-- Is that text on screen, colours aside ?
local function Reads(sim, client, text)
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "FontString" and widget._text and sim.visible(widget) then
			local plain = widget._text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if plain:find(text, 1, true) then return true end
		end
	end
	return false
end

local function Renew(sim, client)
	client:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
end

local function Smithing(sim)
	sim.items[2835], sim.items[2840], sim.items[2880] = "Rough Stone", "Copper Bar", "Weak Flux"
	return { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = {
		[2660] = { name = "Rough Sharpening Stone", mats = { { 2835, 1 } } },
		[2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } },
		[2663] = { name = "Copper Bracers", mats = { { 2840, 2 } } },
		[3319] = { name = "Copper Chain Boots", mats = { { 2840, 8 }, { 2880, 2 } } },
		[3320] = { name = "Rough Grinding Stone", mats = { { 2835, 2 } } },
	} }
end

scenario("roster page: every column sorts and turns round, every filter narrows, and an absence is told", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID", level = 42 })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR", level = 44 })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST", level = 39 })
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE", level = 41 })
	B.zone, C.zone, D.zone = "Duskwood", "Stormwind City", "Arathi Highlands"
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Nell Brightwater", class = "MAGE", level = 23 }
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Osric Vane", class = "ROGUE", level = 29 }
	sim.roster["Song Sky"] = { rank = "Guild Master", rankIndex = 0 }
	sim.roster["Brann Oakheart"] = { rank = "Officer", rankIndex = 1 }
	sim.roster["Old Garrick"] = { rank = "Veteran", rankIndex = 2, away = { 0, 0, 3, 5 }, note = "Smith, has the bank keys" }
	sim.roster["Nell Brightwater"] = { away = { 0, 2, 4, 0 } }
	sim.advance(40)
	A:slash("/dw roster")
	sim.advance(2)

	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "the page opens on the members online, by name", Rows(sim, A))
	check(A:sees("4 online of 7, 4 shown"), "the count line says how many are online, in the guild and in the list")
	A:click("Online only")
	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash, Old Garrick, Nell Brightwater, Osric Vane",
		"without Online only : those online, then the shortest absence first, those the game says nothing of last", Rows(sim, A))
	check(A:sees("7 shown"), "and the count follows")
	check(A:sees("3 d") and A:sees("2 mo"), "an offline member's row says how long they have been away")
	check(A:sees("offline"), "and plainly offline where the game does not say")
	check(A.ns.Roster.Get("Old Garrick").away == 77 and A.ns.Roster.Get("Brann Oakheart").away == nil, "the absence is kept in hours, and only for the offline")

	-- each heading sorts by its column ; a second click turns the order round
	local orders = {
		{ "name", "Brann Oakheart, Mira Vale, Nell Brightwater, Old Garrick, Osric Vane, Song Sky, Tolen Ash",
			"Tolen Ash, Song Sky, Osric Vane, Old Garrick, Nell Brightwater, Mira Vale, Brann Oakheart" },
		{ "level", "Old Garrick, Brann Oakheart, Song Sky, Tolen Ash, Mira Vale, Osric Vane, Nell Brightwater",
			"Nell Brightwater, Osric Vane, Mira Vale, Tolen Ash, Song Sky, Brann Oakheart, Old Garrick" },
		{ "class", "Song Sky, Nell Brightwater, Tolen Ash, Old Garrick, Mira Vale, Osric Vane, Brann Oakheart",
			"Brann Oakheart, Osric Vane, Mira Vale, Old Garrick, Nell Brightwater, Tolen Ash, Song Sky" },
		{ "rank", "Song Sky, Brann Oakheart, Old Garrick, Mira Vale, Nell Brightwater, Osric Vane, Tolen Ash",
			"Mira Vale, Nell Brightwater, Osric Vane, Tolen Ash, Old Garrick, Brann Oakheart, Song Sky" },
		{ "zone", "Tolen Ash, Brann Oakheart, Mira Vale, Song Sky, Nell Brightwater, Old Garrick, Osric Vane",
			"Nell Brightwater, Old Garrick, Osric Vane, Song Sky, Mira Vale, Brann Oakheart, Tolen Ash" },
		{ "seen", "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash, Old Garrick, Nell Brightwater, Osric Vane",
			"Osric Vane, Nell Brightwater, Old Garrick, Brann Oakheart, Mira Vale, Song Sky, Tolen Ash" },
	}
	for _, order in ipairs(orders) do
		local head = Head(sim, A, order[1])
		check(Rows(sim, A) == order[2], "a click on the " .. order[1] .. " heading sorts by it", Rows(sim, A))
		check(head.dwLabel._text:sub(-2) == " ^", "and the heading shows it", head.dwLabel._text)
		Head(sim, A, order[1])
		check(Rows(sim, A) == order[3], "a second click on " .. order[1] .. " turns the order round", Rows(sim, A))
		check(head.dwLabel._text:sub(-2) == " v", "and the heading shows that too", head.dwLabel._text)
	end
	Head(sim, A, "name")

	-- the search : name, zone, class, rank, the public note
	A:type("roster-search", "duskwood")
	check(Rows(sim, A) == "Brann Oakheart", "the search finds a zone", Rows(sim, A))
	A:type("roster-search", "veteran")
	check(Rows(sim, A) == "Old Garrick", "a rank", Rows(sim, A))
	A:type("roster-search", "bank keys")
	check(Rows(sim, A) == "Old Garrick", "and a word of the public note", Rows(sim, A))
	A:type("roster-search", "zzz")
	check(Rows(sim, A) == "" and A:sees("0 shown") and A:sees("Pick a member"), "a search nobody matches leaves the list and the card empty", Rows(sim, A))
	A:type("roster-search", "")
	-- the class choice
	A:click("All classes  v")
	A:click("Mage")
	check(Rows(sim, A) == "Nell Brightwater, Tolen Ash", "the class choice keeps one class", Rows(sim, A))
	A:click("Online only")
	check(Rows(sim, A) == "Tolen Ash", "filters add up : a class, and online", Rows(sim, A))
	A:click("Online only")
	A:click("Mage  v")
	A:click("All classes")
	-- Has Dawnwatch
	A:click("Has Dawnwatch")
	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "Has Dawnwatch keeps those whose Dawnwatch was heard, and the player", Rows(sim, A))
	D:logout()
	sim.advance(3)
	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "a member who logs out still has it", Rows(sim, A))
	sim.jump(15 * 24 * 3600)
	A.ns.Hub.Refresh()
	check(Rows(sim, A) == "Song Sky", "one not heard from for two weeks no longer counts", Rows(sim, A))
	A:click("Has Dawnwatch")
	check(A:sees("3 online of 7, 7 shown"), "and without the filter everyone is back")
	check(#A.errors == 0, "none of it raised an error")
end)

scenario("roster fields: what the game hides or does not have is stepped over, and officer notes need the game's leave", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	sim.roster["Old Garrick"] = { away = { 0, 0, 3, 0 }, note = "Away |cffff0000till|r spring", officer = "Trial until the first" }
	Renew(sim, A)
	local garrick = A.ns.Roster.Get("Old Garrick")
	check(garrick.note == "Away cffff0000tillr spring", "a public note is read, with nothing left in it that a chat frame would act on", garrick.note)
	check(garrick.officerNote == nil, "an officer note is not read while the game says this character may not")
	check(garrick.away == 72, "and the absence is read", garrick.away)

	-- hidden values, field by field
	sim.roster["Mira Vale"] = { note = "Healer", hide = { rank = true, rankIndex = true, level = true, zone = true, class = true, note = true } }
	sim.roster["Tolen Ash"] = { hide = { name = true } }
	sim.roster["Brann Oakheart"] = { hide = { online = true } }
	sim.roster["Old Garrick"].hide = { away = true, officer = true }
	A.officer = true
	Renew(sim, A)
	local mira = A.ns.Roster.Get("Mira Vale")
	check(mira ~= nil and mira.rank == "" and mira.rankIndex == 99 and mira.level == 0 and mira.zone == "" and mira.class == nil and mira.note == "",
		"a member whose rank, level, zone, class and note are hidden is listed with those left empty")
	check(A.ns.Roster.Get("Tolen Ash") == nil and select(1, A.ns.Roster.Counts()) == 4, "a member whose name is hidden is not listed at all", select(1, A.ns.Roster.Counts()))
	check(A.ns.Roster.Get("Brann Oakheart").online == false, "a hidden online flag counts as not online")
	garrick = A.ns.Roster.Get("Old Garrick")
	check(garrick.away == nil, "a hidden absence counts as not told")
	check(garrick.officerNote == "", "a hidden officer note is empty, even with leave to read them", tostring(garrick.officerNote))
	A:slash("/dw roster")
	A:click("Online only")
	for _, key in ipairs({ "name", "level", "class", "rank", "zone", "seen" }) do
		Head(sim, A, key)
		Head(sim, A, key)
	end
	Pick(sim, A, "Mira Vale")
	Pick(sim, A, "Old Garrick")
	check(A:sees("Offline (the game does not say for how long)"), "the card of an offline member whose absence is hidden says so")
	A:hoverAll()
	check(#A.errors == 0 and #sim.errors == 0, "sorting, selecting and drawing them raises nothing", A.errors[1])

	-- officer notes : only with the game's leave
	sim.roster["Old Garrick"].hide = nil
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick").officerNote == "Trial until the first" and A:sees("Officer note: Trial until the first"), "with leave, the officer note is read and shown on the card")
	A.officer = false
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick").officerNote == nil and not A:sees("Officer note"), "without leave it is neither read nor shown")
	A.officer, A.officerHidden = true, true
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick").officerNote == nil, "a hidden answer to \"may I read officer notes\" counts as no")
	A.officerHidden = false
	A.env.C_GuildInfo.CanViewOfficerNote = nil
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick").officerNote == nil, "and so does a client that cannot be asked")

	-- a client without the last-online function
	A.noLastOnline = true
	A:reload()
	sim.advance(3)
	check(A.env.GetGuildRosterLastOnline == nil and A.ns.Roster.Get("Old Garrick") ~= nil and A.ns.Roster.Get("Old Garrick").away == nil,
		"a client without the last-online function gives a roster all the same, without absences")
	A:slash("/dw roster")
	A:click("Online only")
	Pick(sim, A, "Old Garrick")
	check(A:sees("offline") and A:sees("Offline (the game does not say for how long)"), "and the list and the card say offline, no more")
	-- answers that are no sound numbers
	A.env.GetGuildRosterLastOnline = function() return "soon", -1 end
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick").away == nil, "an absence that is not made of sound numbers is not taken")
	A.env.GetGuildRosterLastOnline = function() error("not now") end
	Renew(sim, A)
	check(A.ns.Roster.Get("Old Garrick") ~= nil and #A.errors == 0, "nor does a function that raises stop the roster")
end)

scenario("roster card: an online member with a shared profile and professions, an offline one, and Their Recipes", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	sim.roster["Brann Oakheart"] = { rank = "Officer", rankIndex = 1, note = "Smith. Keys to the bank." }
	sim.roster["Old Garrick"] = { rank = "Veteran", rankIndex = 2, away = { 0, 0, 3, 5 }, note = "Away till spring", officer = "Trial until the first" }
	B.zone = "Duskwood"
	B.book = Smithing(sim)
	B:fire("TRADE_SKILL_SHOW")
	A.book = { open = true, id = 197, name = "Tailoring", skill = 60, max = 75, recipes = { [2963] = { name = "Bolt of Linen Cloth", mats = { { 2589, 2 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	local mine = B.ns.Store.Char().profile
	mine.role, mine.pve = "T", true
	B.ns.Store.Set("shareProfile", true)
	sim.advance(45)
	Renew(sim, A)

	A:slash("/dw roster")
	Pick(sim, A, "Brann Oakheart")
	check(A.chatBox.shown ~= true and #A.invites == 0, "selecting a member whispers nobody and invites nobody")
	check(Reads(sim, A, "Brann Oakheart") and A:sees("Level 40 Warrior, Officer"), "the card names the member, with level, class and rank")
	check(A:sees("Online in Duskwood"), "online, and where")
	check(A:sees("Runs Dawnwatch " .. A.ns.VERSION .. ", heard"), "that they run Dawnwatch, and which version")
	check(A:sees("Tank - PvE"), "the role and interests they shared")
	check(A:sees("Smith. Keys to the bank."), "the public note")
	check(not A:sees("Officer note"), "no officer note without the game's leave")
	check(A:sees("1 profession told of, list not fetched yet"), "a profession they told of whose list is not here yet is said to be so")
	check(A:button("Whisper"):IsEnabled() and A:button("Invite"):IsEnabled() and A:button("Their Recipes"):IsEnabled(), "and the three buttons work for someone online")

	-- Their Recipes : Artisans, on what that member makes and nothing else
	A:click("Their Recipes")
	check(A.ns.Hub.Current() == "artisans", "Their Recipes opens Artisans")
	sim.advance(12)
	check(A:sees("What Brann Oakheart makes") and A:sees("5 recipes"), "showing what that member makes", nil)
	check(A:sees("Copper Chain Boots") and not A:sees("Bolt of Linen Cloth"), "and nobody else's recipes")
	check(#A.ns.Artisans.Search("", { crafter = "Brann Oakheart" }) == 5 and #A.ns.Artisans.Search("", { crafter = "Song Sky" }) == 1
		and #A.ns.Artisans.Search("") == 6, "the search can be asked for one crafter's recipes")
	A:type("recipe-search", "boots")
	check(A:sees("What Brann Oakheart makes") and A:sees("1 recipe match"), "a search there stays with that member")
	A:type("recipe-search", "")
	A:click("Back")
	check(not A:sees("What Brann Oakheart makes") and A:sees("Who can make it?") and A:sees("Tailoring") and A:button("Back") == nil, "Back brings everyone's back")
	A:slash("/dw roster")
	A:click("Their Recipes")
	A.ns.Fire("OPEN_ARTISANS", "linen")
	check(A:sees("Bolt of Linen Cloth") and not A:sees("What Brann Oakheart makes"), "and a search from the Home page is not held to one crafter")

	A:slash("/dw roster")
	check(A:sees("Blacksmithing 110  (5 recipes)"), "once the list is here, the card names the profession, the skill and the number of recipes")
	local profs, written, waiting = A.ns.Artisans.ProfessionsOf("Brann Oakheart")
	check(#profs == 1 and profs[1].name == "Blacksmithing" and profs[1].skill == 110 and profs[1].count == 5 and written == 0 and waiting == 0, "from the catalog Artisans keeps")
	check(#A.ns.Artisans.ProfessionsOf("Old Garrick") == 0 and #A.ns.Artisans.ProfessionsOf("Nobody At All") == 0, "which is empty for someone it knows nothing of")

	-- the player's own card
	Pick(sim, A, "Song Sky")
	check(A:sees("Online: this is you") and A:sees("Runs Dawnwatch " .. A.ns.VERSION .. "") and A:sees("Your profile is not shared (My Profile)"), "the player's own card says what guildmates are told")
	check(A:sees("Tailoring 60  (1 recipe)"), "with the player's own profession")
	check(not A:button("Whisper"):IsEnabled() and not A:button("Invite"):IsEnabled(), "nobody whispers or invites themselves")

	-- an offline member
	A:click("Online only")
	Pick(sim, A, "Old Garrick")
	check(A:sees("Level 52 Paladin, Veteran") and A:sees("Offline for 3 days"), "an offline member's card says offline, and for how long")
	check(A:sees("Dawnwatch has not heard from this character") and A:sees("No role or interests shared"), "that nothing was heard from them")
	check(A:sees("Not known: professions are told by Dawnwatch."), "that their professions are not known")
	check(A:sees("Away till spring"), "and their public note")
	check(not A:button("Whisper"):IsEnabled() and not A:button("Invite"):IsEnabled() and not A:button("Their Recipes"):IsEnabled(), "with no button to press")
	A.officer = true
	Renew(sim, A)
	check(A:sees("Officer note: Trial until the first"), "the officer note shows once the game says this character may read it")
	B:logout()
	sim.advance(3)
	Pick(sim, A, "Brann Oakheart")
	check(A:sees("Offline (the game does not say for how long)") and A:sees("Runs Dawnwatch " .. A.ns.VERSION .. "") and A:sees("Tank - PvE"), "someone who logged out keeps what they shared on their card")
	check(not A:button("Whisper"):IsEnabled() and A:button("Their Recipes"):IsEnabled(), "cannot be whispered, and their recipes can still be looked up")
	check(A:hoverAll() >= 10 and #A.errors == 0, "every tooltip of the page shows, and nothing raised an error")
end)

scenario("roster notes: a private note is kept across a reload, per guild, and never sent", function(sim, check)
	local A, B = Guild(sim, 2)
	A:slash("/dw roster")
	Pick(sim, A, "Brann Oakheart")
	check(A:box("member-note") ~= nil and A:box("member-note"):GetText() == "", "the card has a box for a note, empty at first")
	A:type("member-note", "Owes me 3 Mithril Bar | ask on Friday")
	check(A.ns.Roster.Note("Brann Oakheart") == "Owes me 3 Mithril Bar ask on Friday", "what is typed there is kept, cleaned", A.ns.Roster.Note("Brann Oakheart"))
	check(A.env.DawnwatchDB.guilds[GUILD].notes["Brann Oakheart"] == "Owes me 3 Mithril Bar ask on Friday", "in the account's saved data, under the guild")
	Pick(sim, A, "Song Sky")
	check(A:box("member-note"):GetText() == "", "another member's card shows that member's note, here none")
	A:type("member-note", "me")
	Pick(sim, A, "Brann Oakheart")
	check(A:box("member-note"):GetText() == "Owes me 3 Mithril Bar ask on Friday", "and going back shows the first again")
	A:type("roster-search", "mithril")
	check(Rows(sim, A) == "Brann Oakheart", "the roster's search finds a member by the player's own note", Rows(sim, A))
	A:type("roster-search", "")
	-- everything that can make Dawnwatch talk : time, a profile change, a reload, a new login
	A.ns.Store.Set("shareProfile", true)
	sim.advance(120)
	A:reload()
	sim.advance(60)
	check(A.ns.Roster.Note("Brann Oakheart") == "Owes me 3 Mithril Bar ask on Friday", "the note is still there after a reload")
	A:slash("/dw roster")
	Pick(sim, A, "Brann Oakheart")
	check(A:box("member-note"):GetText() == "Owes me 3 Mithril Bar ask on Friday", "and on the card")
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(60)
	local told, mine = false, 0
	for _, item in ipairs(sim.log) do
		if item.from == A then mine = mine + 1 end
		if item.text:find("Mithril", 1, true) or item.text:find("Friday", 1, true) or item.text:find("Owes", 1, true) then told = true end
	end
	check(mine >= 4 and not told, "of all the messages that went out meanwhile, none carries a word of it", mine)
	check(B.ns.Roster.Note("Brann Oakheart") == "" and C.ns.Roster.Note("Brann Oakheart") == "", "and no guildmate has it")
	-- emptied, it is gone
	A:type("member-note", "")
	check(A.ns.Roster.Note("Brann Oakheart") == "" and A.env.DawnwatchDB.guilds[GUILD].notes["Brann Oakheart"] == nil, "an emptied note is removed")
	check(A.ns.Roster.Note("Song Sky") == "me", "the others stay")
	-- a broken file is tidied, not trusted
	A.env.DawnwatchDB.guilds[GUILD].notes["Mira Vale"] = { "not a note" }
	A.env.DawnwatchDB.guilds[GUILD].notes[7] = "not a name"
	A:reload()
	check(A.ns.Roster.Note("Mira Vale") == "" and A.ns.Roster.Note("Song Sky") == "me", "what a saved file holds there that is not a note is dropped")
	-- long text is cut
	A.ns.Roster.SetNote("Mira Vale", string.rep("é", 200))
	check(A.ns.Roster.Note("Mira Vale") == string.rep("é", 80), "a note is at most 80 letters, never cut inside a letter")
	-- without a guild there is nowhere to keep one, and nothing breaks
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X.ns.Roster.SetNote("Brann Oakheart", "hello")
	check(#X.errors == 0 and #X.sent == 0, "a character without a guild can do no harm with it")
end)

scenario("mains and alts: a declaration is its sender's word about itself, needs the opt-in and a main in the roster ; chains end at the top, rings count for nothing", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	Renew(sim, A)
	local R, P = A.ns.Roster, A.ns.Protocol
	local function Sent(client, text)
		for _, item in ipairs(client.sent) do if item.text:find(text, 1, true) then return item.text end end
		return nil
	end
	local nonce = 0
	local function Hello(sender, main, more)
		nonce = nonce + 1
		A:hear(sender, P.Encode("H", { ver = "0.6.0", nonce = "t" .. nonce, want = false, main = main }) .. (more or ""))
	end

	-- declared on the My Profile page
	C:slash("/dw profile")
	check(C:sees("Empty: this character is a main, or says nothing."), "the box for a main starts empty")
	C:type("profile-main", "brann oak")
	check(C:sees("No match") and C.ns.Store.Char().profile.main == nil, "part of a name is no match, and declares nothing")
	C:type("profile-main", "  brann OAKHEART ")
	check(C:sees("Matched: Brann Oakheart (Warrior 40).") and C.ns.Store.Char().profile.main == "Brann Oakheart", "a roster member's name matches whatever its capitals, and is kept as the roster spells it", C.ns.Store.Char().profile.main)
	check(C:sees("your profile is not shared"), "the summary says nothing of it is shared yet")
	C.ns.Roster.Hello(false)
	sim.advance(60)
	check(R.MainOf("Mira Vale") == nil and Sent(C, "Brann Oakheart") == nil, "without the profile opt-in the declaration is not sent, whatever makes Dawnwatch say hello")
	C:click("Share my profile with the guild")
	check(C:sees("An alt of Brann Oakheart: listed with that character in their rosters."), "once shared, the summary says what guildmates see")
	sim.advance(40)
	check(R.MainOf("Mira Vale") == "Brann Oakheart", "with it, guildmates learn the main", tostring(R.MainOf("Mira Vale")))
	check(table.concat(R.AltsOf("Brann Oakheart"), ", ") == "Mira Vale" and #R.AltsOf("Mira Vale") == 0, "and the main's alts")
	check(C.ns.Roster.MainOf("Mira Vale") == "Brann Oakheart" and B.ns.Roster.MainOf("Mira Vale") == "Brann Oakheart", "the alt's own roster and the main's show the same")
	local wire = Sent(C, "Brann Oakheart")
	check(wire ~= nil and wire:find("%^Brann Oakheart$") ~= nil and #A.ns.Util.Split(wire, "^") == 11, "it travels as one more field at the end of the hello", wire)
	-- a client from before the field reads the same hello as it always did
	local spec = P.KINDS.H
	local tail = {} -- the fields 0.32.0 put after it (svc, pvpmain) are unknown to that client too
	while spec[#spec][1] ~= "main" do table.insert(tail, 1, table.remove(spec)) end
	local last = table.remove(spec)
	local kind, old = P.Decode(wire)
	table.insert(spec, last)
	for _, field in ipairs(tail) do spec[#spec + 1] = field end
	check(last[1] == "main" and kind == "H" and old.ver == A.ns.VERSION and old.main == nil and old.profs == "", "a client that does not know the field still reads the rest")

	-- a name that is not in the roster, and the character's own
	C:type("profile-main", "Nobody Here")
	check(C:sees("No match: nobody in the roster is called that. Nothing is declared.") and C.ns.Store.Char().profile.main == nil, "a name nobody in the roster has is refused on the page")
	sim.advance(40)
	check(R.MainOf("Mira Vale") == nil and #R.AltsOf("Brann Oakheart") == 0, "and the earlier declaration is taken back from guildmates")
	C:type("profile-main", "mira vale")
	check(C:sees("That is this character.") and C.ns.Store.Char().profile.main == nil, "a character cannot be its own main")
	C:type("profile-main", "Brann Oakheart")
	sim.advance(40)
	check(R.MainOf("Mira Vale") == "Brann Oakheart", "(declared again)")

	-- from the wire : the same rules, whatever a message claims
	Hello("Tolen Ash", "Nobody Here")
	check(R.MainOf("Tolen Ash") == nil, "a hello naming a main who is not in the roster makes no alt")
	Hello("Tolen Ash", "Tolen Ash")
	check(R.MainOf("Tolen Ash") == nil, "nor one naming its own sender")
	Hello("Tolen Ash", "Song Sky")
	check(R.MainOf("Tolen Ash") == "Song Sky", "a hello speaks for its sender")
	check(R.MainOf("Mira Vale") == "Brann Oakheart" and R.MainOf("Song Sky") == nil and R.MainOf("Brann Oakheart") == nil, "and for nobody else")
	Hello("Tolen Ash", "Song Sky", "^Mira Vale^Song Sky")
	check(R.MainOf("Mira Vale") == "Brann Oakheart" and R.Profile("Mira Vale").main == "Brann Oakheart", "a forged hello with another member's name and a main tacked on changes nothing for that member")
	check(R.Profile("Song Sky").main == nil, "nor is the named main made to say anything")
	-- the main leaves the guild
	Hello("Tolen Ash", "Old Garrick")
	check(R.MainOf("Tolen Ash") == "Old Garrick", "(an offline member can be a main)")
	table.remove(sim.extras)
	Renew(sim, A)
	check(R.MainOf("Tolen Ash") == nil and #R.AltsOf("Old Garrick") == 0, "when the main leaves the roster, the declaration counts no more")

	-- a chain : an alt of an alt belongs to the top
	Hello("Tolen Ash", "Mira Vale")
	check(R.MainOf("Tolen Ash") == "Brann Oakheart", "an alt of an alt points at the top main", tostring(R.MainOf("Tolen Ash")))
	check(table.concat(R.AltsOf("Brann Oakheart"), ", ") == "Mira Vale, Tolen Ash" and #R.AltsOf("Mira Vale") == 0, "and is listed there, not under the alt")

	-- the list groups alts under their main, and the card tells it both ways
	A:slash("/dw roster")
	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "(the list by name)", Rows(sim, A))
	A:click("Group alts")
	local rows, under = Rows(sim, A)
	check(rows == "Brann Oakheart, Mira Vale, Tolen Ash, Song Sky", "Group alts lists each alt under its main", rows)
	check(under["Mira Vale"] == "Brann Oakheart" and under["Tolen Ash"] == "Brann Oakheart" and under["Song Sky"] == nil and under["Brann Oakheart"] == nil, "and marks them as standing under it")
	Head(sim, A, "level")
	Head(sim, A, "name")
	Head(sim, A, "name")
	rows = Rows(sim, A)
	check(rows == "Song Sky, Brann Oakheart, Tolen Ash, Mira Vale", "whatever the order, alts stay with their main", rows)
	Head(sim, A, "name")
	Pick(sim, A, "Mira Vale")
	check(Reads(sim, A, "Alt of Brann Oakheart. Other alts: Tolen Ash"), "an alt's card names the main and the other alts")
	Pick(sim, A, "Brann Oakheart")
	check(Reads(sim, A, "Main of Mira Vale, Tolen Ash"), "the main's card names the alts")
	A:type("roster-search", "mira")
	rows, under = Rows(sim, A)
	check(rows == "Mira Vale" and under["Mira Vale"] == nil, "an alt whose main is filtered out of the list stands by itself", rows)
	A:type("roster-search", "")
	A:click("Group alts")
	check(Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "without Group alts the list is as it was", Rows(sim, A))

	-- a ring : the claims in it count for nothing
	Hello("Brann Oakheart", "Tolen Ash")
	check(R.MainOf("Brann Oakheart") == nil and R.MainOf("Tolen Ash") == nil and R.MainOf("Mira Vale") == nil, "three characters who name each other in a ring have no main, any of them")
	check(#R.AltsOf("Brann Oakheart") == 0 and #R.AltsOf("Tolen Ash") == 0 and #R.AltsOf("Mira Vale") == 0, "and no alts")
	A.ns.Store.Char().profile.main = "Mira Vale"
	A.ns.Store.Set("shareProfile", true)
	check(R.MainOf("Song Sky") == "Mira Vale" and R.MainOf("Mira Vale") == nil, "a character outside the ring that names one in it is that one's alt")
	A:click("Group alts")
	check(#A.errors == 0 and Rows(sim, A) == "Brann Oakheart, Mira Vale, Song Sky, Tolen Ash", "and the list draws", Rows(sim, A))
	A:click("Group alts")
	-- the ring is broken : everything falls into place
	Hello("Brann Oakheart", nil)
	check(R.MainOf("Tolen Ash") == "Brann Oakheart" and R.MainOf("Mira Vale") == "Brann Oakheart" and R.MainOf("Song Sky") == "Brann Oakheart", "when one of them takes its claim back, the chain ends at that one")

	-- a hello from before the field
	A:hear("Tolen Ash", "1^H^0.6.0^old1^0^H^1^0^0")
	local tolen = R.Profile("Tolen Ash")
	check(tolen.role == "H" and tolen.pve == true and tolen.pvp == false and tolen.main == nil, "a hello in the old format, without the field, is read as before")
	check(R.MainOf("Tolen Ash") == nil, "and says nothing of a main")
	A:hear("Tolen Ash", "1^H^0.6.0^old2^0^D^0^1^0^4k:32:6:deadbeef")
	check(R.Profile("Tolen Ash").role == "D" and select(3, A.ns.Artisans.ProfessionsOf("Tolen Ash")) == 1, "so is one that ends with the professions")

	-- kept across a reload
	A:reload()
	check(A.ns.Roster.MainOf("Mira Vale") == "Brann Oakheart" and A.ns.Roster.MainOf("Song Sky") == "Brann Oakheart", "what was declared is still known after a reload")
	check(#A.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("roster invite: the game is asked once, by the click, and never for someone offline or for oneself", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = "Old Garrick", class = "PALADIN", level = 52 }
	Renew(sim, A)
	A:slash("/dw roster")
	A:click("Online only")
	Pick(sim, A, "Old Garrick")
	Pick(sim, A, "Song Sky")
	Pick(sim, A, "Brann Oakheart")
	A:hoverAll()
	sim.advance(60)
	check(#A.invites == 0, "opening the page, selecting members and waiting invites nobody")
	A:click("Invite")
	check(#A.invites == 1 and A.invites[1] == "Brann Oakheart", "Invite asks the game to invite the selected member, once", table.concat(A.invites, ", "))
	sim.advance(60)
	check(#A.invites == 1, "and never again by itself")
	Pick(sim, A, "Old Garrick")
	check(not A:button("Invite"):IsEnabled(), "the button is off for a member who is offline")
	local ok, why = A.ns.Roster.Invite("Old Garrick")
	check(ok == false and why == "Only a guildmate who is online can be invited." and #A.invites == 1, "and asked all the same, Dawnwatch does not pass it to the game")
	Pick(sim, A, "Song Sky")
	check(not A:button("Invite"):IsEnabled() and A.ns.Roster.Invite("Song Sky") == false, "nor an invitation to oneself")
	check(A.ns.Roster.Invite("Nobody Here") == false and #A.invites == 1, "nor one to somebody who is not in the roster")
	B:logout()
	sim.advance(3)
	Pick(sim, A, "Brann Oakheart")
	check(not A:button("Invite"):IsEnabled() and A.ns.Roster.Invite("Brann Oakheart") == false and #A.invites == 1, "someone who logged out cannot be invited any more")
	-- a client without the function, and one that raises
	B:login()
	sim.advance(30)
	A.env.C_PartyInfo.InviteUnit = function() error("not allowed now") end
	Pick(sim, A, "Brann Oakheart")
	A:click("Invite")
	check(A:said("The game did not take the invitation.") and #A.errors == 0, "if the game refuses, the player is told and nothing breaks")
	A.noInvite = true
	A:reload()
	sim.advance(30)
	A:slash("/dw roster")
	Pick(sim, A, "Brann Oakheart")
	A:click("Invite")
	check(A.env.C_PartyInfo == nil and A:said("The game did not take the invitation.") and #A.errors == 0, "the same on a client that has no way to invite")
end)

scenario("guild pages: Roster, Nearby and My Profile open with and without a guild, and say what is shared", function(sim, check)
	local A, B = Guild(sim, 2)
	for _, key in ipairs({ "roster", "nearby", "profile" }) do
		A:slash("/dw " .. key)
		-- My Profile is under Me, with the player's other pages ; Roster and Nearby under Guild (0.47.0)
		local mine = key == "profile"
		check(A.ns.Hub.Current() == key and select(2, A.ns.Hub.Current()) == (mine and "character" or "guild"),
			"/dw " .. key .. " opens that page of the " .. (mine and "Me" or "Guild") .. " section", A.ns.Hub.Current())
		check(A:button(mine and "Gear Guide" or "Roster") ~= nil and A:button(mine and "My Profile" or "Nearby") ~= nil
			and (A:button("My Profile") == nil) == not mine, "with the section's pages in the sidebar")
	end
	A:click("Guild")
	A:click("Nearby")
	check(A.ns.Hub.Current() == "nearby" and A:sees("GUILDMATES ON YOUR ZONE MAP"), "the Nearby tab opens the nearby list")
	check(A:sees("Your own location is not shared.") and A:sees("No guildmate shares a location right now."), "which says that nothing is shared yet")
	check(A:button("Whisper: Where I Am") ~= nil and not A:button("Whisper: Where I Am"):IsEnabled() and A:button("Where I Fell") ~= nil, "with the two whisper buttons, off while nobody is selected")
	A:click("Share my location with the guild")
	check(A.ns.Store.Setting("shareLocation") == true and A:sees("Your location is shared with the guild while you live."), "and the switch for the player's own location")
	B:moveTo(1434, 0.36, 0.40)
	sim.advance(10)
	B:slash("/dw nearby")
	check(B:sees("Song Sky") and B:sees("64 yd") and B:sees("1 guildmate shares a location right now, 1 on your zone map."), "a guildmate on the same zone map sees the sharer there, with the distance")
	A:click("Me")
	A:click("My Profile")
	check(A.ns.Hub.Current() == "profile" and A:sees("WHAT GUILDMATES SEE"), "the My Profile tab opens the profile")
	check(A:sees("That this character runs Dawnwatch " .. A.ns.VERSION .. ".") and A:sees("No role, nothing you enjoy and no main: your profile is not shared."), "with nothing of it shared at first")
	check(A:sees("Where you are, while you live, on your zone map (Nearby)."), "and the location just switched on named")
	A:click("Not said  v")
	A:click("Healer")
	A:click("RP")
	check(A.ns.Store.Char().profile.role == "H" and A.ns.Store.Char().profile.rp == true, "role and interests are set there")
	sim.advance(60)
	check(B.ns.Roster.ProfileText(B.ns.Roster.Profile("Song Sky")) == "", "and told to nobody while the profile is not shared")
	A:click("Share my profile with the guild")
	check(A:sees("Preferred role: Healer.") and A:sees("Enjoys: RP.") and A:sees("Main or alt: not said"), "once shared, the summary lists exactly what goes out")
	sim.advance(40)
	check(B.ns.Roster.ProfileText(B.ns.Roster.Profile("Song Sky")) == "Healer - RP", "and guildmates have it", B.ns.Roster.ProfileText(B.ns.Roster.Profile("Song Sky")))
	A:click("Share my profile with the guild")
	check(A:sees("your profile is not shared"), "switched off again, the summary says so")
	sim.advance(40)
	check(B.ns.Roster.ProfileText(B.ns.Roster.Profile("Song Sky")) == "", "and the next hello takes it back")
	A:click("Guild")
	check(A.ns.Hub.Current() == "nearby", "the Guild section remembers the page last looked at")
	A:click("Roster")
	check(A.ns.Hub.Current() == "roster" and A:sees("2 online of 2, 2 shown"), "the Roster tab opens the roster")
	A:reload()
	A:slash("/dw")
	check(A.ns.Hub.Current() == "roster", "and the hub opens there again after a reload")
	local tips = 0
	for _, key in ipairs({ "roster", "nearby", "profile" }) do
		A:slash("/dw " .. key)
		tips = tips + A:hoverAll()
	end
	check(tips >= 23 and #A.errors == 0, "every tooltip on the three pages shows without an error", tips)

	-- without a guild
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	X:slash("/dw roster")
	check(X.ns.Hub.Current() == "roster" and X:sees("You are not in a guild.") and X:sees("No guild") and X:sees("0 online of 0, 0 shown"), "without a guild the Roster page opens and says so")
	check(not X:button("Whisper"):IsEnabled() and not X:button("Invite"):IsEnabled() and not X:button("Their Recipes"):IsEnabled(), "with nothing to press on the card")
	for _, key in ipairs({ "name", "level", "class", "rank", "zone", "seen" }) do Head(sim, X, key) end
	X:click("Online only")
	X:click("Has Dawnwatch")
	X:click("Group alts")
	X:type("roster-search", "anyone")
	X:slash("/dw nearby")
	check(X.ns.Hub.Current() == "nearby" and X:sees("No guildmate on this zone map shares a location right now."), "the Nearby page opens")
	X:click("Share my location with the guild")
	X:slash("/dw profile")
	check(X.ns.Hub.Current() == "profile" and X:sees("That this character runs Dawnwatch " .. X.ns.VERSION .. "."), "the My Profile page opens")
	X:type("profile-main", "Brann Oakheart")
	check(X:sees("You are not in a guild: there is no roster to find a main in.") and X.ns.Store.Char().profile.main == nil, "and a main cannot be named with no roster to find it in")
	X:click("PvE")
	X:click("Share my profile with the guild")
	X:hoverAll()
	sim.advance(60)
	check(#X.sent == 0 and #X.errors == 0, "nothing is sent by the guildless character, and nothing raises an error")
end)

scenario("achievements: masters marked from the game's skills, told beside the hello ; level 60 ; a new one told", function(sim, check)
	local A, B = Guild(sim, 2)
	local D = sim.client("Wren Dale", { guild = GUILD, level = 60 })
	sim.advance(30)
	A.skills = { [171] = { name = "Alchemy", rank = 300, max = 300 }, [182] = { name = "Herbalism", rank = 300, max = 300 }, [185] = { name = "Cooking", rank = 150, max = 225 } }
	B.skills = { [164] = { name = "Blacksmithing", rank = 300, max = 300 }, [186] = { name = "Mining", rank = 275, max = 300 } }
	A:fire("SKILL_LINES_CHANGED")
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(10)
	local Ach, me, brann = B.ns.Achievements, A.ns.Me(), B.ns.Me()
	check(Ach.Skill(me, 182) == 300 and Ach.Skill(me, 185) == 150, "a guildmate's skills arrive, a gathering profession's too")
	local titles = {}
	for _, mark in ipairs(Ach.Marks(me)) do titles[#titles + 1] = mark.title end
	table.sort(titles)
	check(table.concat(titles, ", ") == "Master Alchemist, Master Herbalist", "masters of what is at 300, not of what is below", table.concat(titles, ", "))
	local earners = Ach.Earners("two")
	check(#earners == 1 and earners[1] == me, "two primary professions at 300 : Two Masteries")
	check(#Ach.Earners("lvl") == 1 and Ach.Earners("lvl")[1] == "Wren Dale", "level 60 from the roster")
	-- one primary profession and Cooking at 300 : not Two Masteries
	D.skills = { [197] = { name = "Tailoring", rank = 300, max = 300 }, [185] = { name = "Cooking", rank = 300, max = 300 } }
	D:fire("SKILL_LINES_CHANGED")
	sim.advance(10)
	check(Ach.Skill("Wren Dale", 185) == 300 and #Ach.Earners("two") == 1, "a primary profession and a secondary one at 300 are not Two Masteries")
	-- someone who logs in later hears the skills with the hellos that answer theirs
	local E = sim.client("Edda Stone", { guild = GUILD })
	sim.advance(40)
	check(E.ns.Achievements.Skill(me, 182) == 300, "a guildmate who logs in later learns the skills beside the hellos that answer theirs", E.ns.Achievements.Skill(me, 182))
	check(not B:said("earned Master Alchemist") and not B:said("earned Level 60"), "what was earned before Dawnwatch knew of it is not told")
	-- a new one, earned while watched
	B.skills[186].rank = 300
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(10)
	check(A:said(brann .. " earned Master Miner!") and B:said("You earned Master Miner!"), "a mastery earned while watched is told, to the guild and to the player")
	-- the roster : marks after a name, and on the card
	A:slash("/dw roster")
	sim.advance(2)
	local row
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.member and widget.item.member.name == brann then row = widget end
	end
	check(row ~= nil and row.marks.dwShown == 2 and sim.visible(row.marks.icons[1]) and row.marks.icons[1].dwEdge._SetColorTexture[1] > 0.8,
		"on the roster a master's marks stand after the name, in rings of gold", row and row.marks.dwShown)
	local icons = { row.marks.icons[1].dwArt._texture, row.marks.icons[2].dwArt._texture }
	table.sort(icons)
	check(icons[1] == "Interface\\Icons\\Trade_BlackSmithing" and icons[2] == "Interface\\Icons\\Trade_Mining", "each the profession's own icon", icons[1] .. " " .. icons[2])
	row:Click()
	check(A.ns.Achievements.Marks(brann)[1] and sim.visible(A.ns.Achievements and row.marks) , "(the member picked)")
	local card
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "marks" and sim.visible(widget) and widget.dwShown == 2 and widget.icons[1]._width == 18 then card = widget end
	end
	check(card ~= nil, "and on their card")
	-- the Crafters page : a master's mark among a profession's crafters
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 300, max = 300, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw crafters")
	sim.advance(20)
	local function Row(text)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") then
				for _, key in ipairs({ "title", "barTitle" }) do
					local title = rawget(widget, key)
					if title and title._text and title._text:find(text, 1, true) and sim.visible(title) then return widget end
				end
			end
		end
	end
	check(A:sees("1 crafter, 1 online, 1 master"), "a profession says how many masters it has")
	Row("Blacksmithing"):Click()
	local crafter = Row(brann)
	check(crafter ~= nil and sim.visible(crafter.master) and crafter.master.dwArt._texture == "Interface\\Icons\\Trade_BlackSmithing", "and the master has their mark among its crafters")
	-- the page
	A:slash("/dw achievements")
	-- who has the most, first (0.48.0)
	local board = A.ns.Achievements.Board()
	check(A.ns.Hub.Current() == "achievements" and #board == 3 and board[1].name == brann and board[1].count == 3, "every player with one is on the board", #board .. " " .. board[1].name .. " " .. board[1].count)
	check(board[2].count == 3 and board[3].count == 3 and board[2].rank == 1 and board[3].rank == 1, "as many share a rank", board[2].count .. " " .. board[3].count .. " " .. board[3].rank)
	check(A:sees("You are number 1 with 3 of") and A:sees("(you)") and A:sees("3 achievements") and A:sees("Wren Dale"), "the page opens on the members")
	-- an alt counts with the main, and what both have counts once
	local MainOf = A.ns.Roster.MainOf
	A.ns.Roster.MainOf = function(name) return name == "Wren Dale" and brann or MainOf(name) end
	local both = A.ns.Achievements.Board()
	check(#both == 2 and both[1].name == brann and both[1].count == 6 and #both[1].names == 2 and both[2].name == me and both[2].me and both[2].rank == 2, "an alt's count with the main, and the most come first", #both .. " " .. both[1].name .. " " .. both[1].count)
	A.ns.Roster.MainOf = function(name) return name == brann and me or MainOf(name) end
	both = A.ns.Achievements.Board()
	check(both[1].name == me and both[1].count == 5, "what two characters of a player have counts once", both[1].count)
	A.ns.Roster.MainOf = MainOf
	A:click("Members  v")
	-- the choice's own line, not the page's in the sidebar : the last one drawn
	local pick
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "dwLabel") and widget.dwLabel:GetText() == "Achievements" and widget._parent ~= A.env.DawnwatchHub.side then pick = widget end
	end
	pick:Click()
	A:sees("")
	check( A:sees("Master Miner") and A:sees("Two Masteries") and A:sees("Level 60") and A:sees("Wren Dale"), "the Achievements page lists them, with who has them")
	check(A:sees("You have 3 of"), "and what the player has", nil)
	-- the switch
	A.ns.Store.Set("achieveNotice", false)
	B.skills[185] = { name = "Cooking", rank = 300, max = 300 }
	B.skills[164].rank = 300
	B:fire("SKILL_LINES_CHANGED")
	sim.advance(40)
	check(not A:said(brann .. " earned Master Cook") and A.ns.Achievements.Skill(brann, 185) == 300, "with the switch off, nothing is told (the skill did arrive)")
	A:slash("/dw diag")
	check(A:said("Achievements: your skills: Alchemy 300, Cooking 150, Herbalism 300"), "the self-check says what was read")
	check(#A.errors == 0 and #B.errors == 0 and #D.errors == 0 and #E.errors == 0, "none of it raised an error")
end)

-- Attune's saved data and its list of attunements, as a client has them (only what Dawnwatch reads)
local function Attune(client, toons)
	client.env.AttuneLang = { RAIDS = "Raids", KEYS = "Keys", DUNGEONS = "Dungeons", MISC = "Misc" }
	client.env.Attune_Data = { attunes = {
		{ ID = "160", NAME = "Ragefire Chasm", SHORT = "RFC", GROUP = "Dungeons", FACTION = "Horde", ICON = "Interface\\Icons\\spell_fire_fire" },
		{ ID = "170", NAME = "The Deadmines", SHORT = "VC", GROUP = "Dungeons", FACTION = "Alliance", ICON = "Interface\\Icons\\inv_misc_head_01" },
		{ ID = "120", NAME = "Blackrock Depths", SHORT = "BRD Key", GROUP = "Keys", FACTION = "Both", ICON = "Interface\\Icons\\inv_misc_key_08" },
		{ ID = "520", NAME = "Molten Core", SHORT = "MC", GROUP = "Raids", FACTION = "Both", ICON = "Interface\\Icons\\spell_fire_lavaspawn" },
		{ ID = "530", NAME = "Onyxia's Lair", SHORT = "Ony", GROUP = "Raids", FACTION = "Alliance", ICON = "Interface\\Icons\\inv_misc_head_dragon_01" },
		{ ID = "531", NAME = "Onyxia's Lair", SHORT = "Ony", GROUP = "Raids", FACTION = "Horde", ICON = "Interface\\Icons\\inv_misc_head_dragon_01" },
	} }
	client.env.Attune_DB = { toons = toons }
end

scenario("attunements: who in the guild is attuned to what, as Attune knows it", function(sim, check)
	local A, B, C = Guild(sim, 3)
	check(C.ns.Me() == "Mira Vale", "(the third guildmate is Mira Vale)", C.ns.Me())
	local me, brann = A.ns.Me(), B.ns.Me()
	Attune(A, {
		[me] = { name = me, guild = GUILD, owner = 1, attuned = { ["520"] = 100, ["530"] = 40, ["170"] = 100 } },
		[brann] = { name = brann, guild = GUILD, owner = 0, attuned = { ["520"] = 100, ["530"] = "100", ["120"] = 55 } },
		["Mira Vale"] = { name = "Mira Vale", guild = GUILD, owner = 0, attuned = { ["520"] = 20 } },
		["Some Stranger"] = { name = "Some Stranger", guild = "Other Guild", owner = 0, attuned = { ["520"] = 100 } },
	})
	A:slash("/dw attunements")
	check(A.ns.Hub.Current() == "attunements" and A:sees("Molten Core") and A:sees("Onyxia's Lair") and A:sees("Blackrock Depths"), "the page lists the raids and keys Attune tracks")
	check(not A:sees("The Deadmines") and not A:sees("Ragefire Chasm"), "dungeon quests are another view")
	local mc = A.ns.Attunements.Coverage("520")
	check(#mc.done == 2 and mc.going[1] and mc.going[1].name == "Mira Vale" and mc.going[1].pct == 20, "Molten Core : two attuned, one on the way at 20%")
	check(A:sees("Attuned: ") and A:sees("On the way: ") and A:sees("Mira Vale 20%") and A:sees("2/3"), "the page says who, and how many of those Attune knows")
	local ony = A.ns.Attunements.Coverage("530")
	check(#ony.done == 1 and ony.done[1] == brann and ony.going[1].name == me and ony.going[1].pct == 40, "a percent Attune wrote as text counts too")
	local count = 0
	for _, def in ipairs(A.ns.Attunements.List()) do if def.name == "Onyxia's Lair" then count = count + 1 end end
	check(count == 1, "only the player's side's version of an attunement")
	check(not A:sees("Some Stranger"), "someone outside the guild is left out")
	A:click("Raids and keys  v")
	A:click("Dungeon quests")
	check(A:sees("The Deadmines") and not A:sees("Molten Core"), "the dungeon quests on their own")
	-- without Attune
	B:slash("/dw attunements")
	check(B:sees("Attune is not installed here, and no guildmate has told their attunements yet."), "without Attune (and nothing told yet) the page says so")
	A.ns.Store.Set("useAttune", false)
	A:slash("/dw attunements")
	check(A:sees("Reading Attune is switched off"), "and with it switched off")
	A.ns.Store.Set("useAttune", true)
	A:slash("/dw diag")
	check(A:said("Attunements: 4 attunements listed by Attune; guildmates known: 3 (0 from their Dawnwatch, 2 from Attune's survey, 0 from quests)") and A:said("Attune 4 characters read"), "the self-check says what was read")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("gear: what guildmates wear, told by their own Dawnwatch ; the item's own tooltip ; who wears an item", function(sim, check)
	local A, B = Guild(sim, 2)
	local me, brann = A.ns.Me(), B.ns.Me()
	sim.items[16866], sim.items[16865], sim.items[18823], sim.items[6795] = "Helm of Might", "Breastplate of Might", "Aged Core Leather Gloves", "White Swashbuckler's Shirt"
	sim.ilvl = { [16866] = 66, [16865] = 66, [18823] = 70, [6795] = 1 }
	B.equipped = { [1] = "16866:0:0:0:0:0:0", [5] = "16865:1891:0:0:0:0:0", [10] = "18823:0:0:0:0:0:-12", [4] = "6795:0:0:0:0:0:0" }
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	local worn = A.ns.Gear.Of(brann)
	check(worn ~= nil and worn.slots[1].id == 16866 and worn.slots[5].enchant == 1891 and worn.slots[10].suffix == -12, "a guildmate's gear arrives : items, enchant, random suffix")
	check(A.ns.Gear.Level(brann) == 67, "the average item level leaves the shirt out", A.ns.Gear.Level(brann))
	A:slash("/dw gear")
	check(A.ns.Hub.Current() == "gear" and A:sees(brann) and A:sees("ilvl 67") and A:sees("[Helm of Might]") and A:sees("[Aged Core Leather Gloves]"), "the Gear page lists who and what, items in brackets")
	local gloves
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.label == "Hands" then gloves = widget end
	end
	check(gloves ~= nil and gloves.item.item.id == 18823 and gloves.icon.dwLink == "item:18823:0:0:0:0:0:-12", "an item's icon carries its whole link, suffix and all")
	gloves.icon._scripts.OnEnter(gloves.icon)
	check(A.env.GameTooltip._link == "item:18823:0:0:0:0:0:-12", "its tooltip is the item's own")
	-- who wears an item
	local function Listed(name)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.who and widget.item.who.name == name then return true end
		end
		return false
	end
	A:type("gear-search", "gloves")
	check(Listed(brann), "the search finds who wears it")
	A:type("gear-search", "Thunderfury")
	check(A:sees("Nobody wears anything of that name"), "and says when nobody does")
	A:type("gear-search", "")
	-- the gear changes : a new picture
	B.equipped[10] = nil
	B:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	check(A.ns.Gear.Of(brann).slots[10] == nil and A.ns.Gear.Of(brann).slots[1] ~= nil, "taken off is gone from the picture")
	-- the roster's menu leads there
	A:slash("/dw roster")
	sim.advance(2)
	A.ns.Fire("OPEN_GEAR", brann)
	check(A.ns.Hub.Current() == "gear", "a member's gear opens from the roster")
	-- not shared
	A.equipped = { [1] = "16866:0:0:0:0:0:0" }
	A.ns.Store.Set("shareGear", false)
	A:fire("PLAYER_EQUIPMENT_CHANGED")
	sim.advance(20)
	check(B.ns.Gear.Of(me) == nil and A.ns.Gear.Of(me) ~= nil, "with sharing off, the player's own gear stays at home")
	A:slash("/dw diag")
	check(A:said("Gear: your gear: 1 items read; 1 guildmates' gear known; yours is not shared"), "the self-check says what is known")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)
