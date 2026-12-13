-- Scenarios for the watch for hostile players (0.12.0) : threat, the announcement and its sounds, when it keeps
-- quiet, kill on sight, what group and guild are told, fights won, the Sounds page, the scanner, and TrueSpy's
-- lists taken over. Joined to scenarios.lua by run.py. The stand-ins are mock_spy.lua's.

local CONTACT, KOS, DEADLY, CALL = 8459, 12889, 12867, 8959

local function Enemy(client, token, name, class, level, extra)
	local unit = { name = name, class = class or "ROGUE", level = level or 40, hostile = true, faction = "Horde" }
	for key, value in pairs(extra or {}) do unit[key] = value end
	client:unit(token, unit)
end

local function Count(list, value)
	local count = 0
	for _, item in ipairs(list) do
		if item == value then count = count + 1 end
	end
	return count
end

local function Has(list, name)
	for _, item in ipairs(list) do
		if item == name then return true end
	end
	return false
end

scenario("spy: an enemy who comes near is scored and announced, and not when it would be noise", function(sim, check)
	local A, B = Guild(sim, 2)
	local Spy = A.ns.Spy
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	check(Spy.Rank(Spy.Threat({ name = "X", level = 40 })) == "low" and Spy.Threat({ name = "X", level = 43 }) == 40 and Spy.Rank(40) == "caution",
		"an enemy of the player's level is no great threat; three levels above is one to be wary of", Spy.Threat({ name = "X", level = 43 }))
	check(Spy.Threat({ name = "X" }) == 40 and Spy.Threat({ name = "X", level = 20 }) == 1, "a level the game hides counts as higher; one far below barely counts")
	check(Spy.Threat({ name = "X", level = 40, deaths = 2 }) == 41 and Spy.Threat({ name = "X", level = 40, wins = 3 }) == 10, "fights lost raise it, fights won lower it")
	check(Spy.Rank(80) == "deadly" and Spy.Rank(60) == "serious" and Spy.Rank(10) == "low", "four ranks: low, caution, serious, deadly")

	local before = #A.chat
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(A.sounds, CONTACT) == 1 and A.channel == "Master", "a hostile player comes near: the contact sound, on the master channel", #A.sounds)
	check(#A.chat == before, "and no chat line, as installed")
	check(A.ns.Scanner.IsShown() and A.ns.Scanner.Names()[1] == "Grukk Bloodtusk" and A:sees("WATCH   1 near"), "the scanner comes up with them in it")
	A:plateGone("nameplate1")
	sim.advance(20)
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(A.sounds, CONTACT) == 1, "seen again within a minute: not announced again")
	A:plateGone("nameplate1")
	sim.advance(70)
	check(not A.ns.Scanner.IsShown(), "with nobody near any more, the scanner is gone")
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(A.sounds, CONTACT) == 2, "after a minute out of sight they are announced again")
	A.ns.Store.Set("spyChat", true)
	Enemy(A, "nameplate2", "Morg", "WARRIOR", 48)
	check(Count(A.sounds, DEADLY) == 0 and A:said("Enemy near: Morg (Warrior 48), threat 55."), "with chat lines on, a line says who and how dangerous")
	A.ns.Watch.Ensure("Thokk").deaths = 3 -- higher by far, and he has killed the player three times
	Enemy(A, "nameplate3", "Thokk", "WARRIOR", 52)
	check(Count(A.sounds, DEADLY) == 1, "a deadly one has a sound of its own", Spy.Threat(A.ns.Watch.Get("Thokk")))

	-- when it keeps quiet
	local function Quiet(set, name, why)
		local sounds = #A.sounds
		set(true)
		Enemy(A, "nameplate7", name, "MAGE", 41)
		check(#A.sounds == sounds and A.ns.Watch.Get(name) ~= nil, why .. ": listed, not announced", #A.sounds - sounds)
		set(false)
		A:plateGone("nameplate7")
	end
	Quiet(function(on) A.resting = on end, "Aaa", "in a city or an inn")
	Quiet(function(on) A.instance = on end, "Bbb", "in an instance")
	Quiet(function(on) A.taxi = on end, "Ccc", "on a flight path")
	Quiet(function(on) A.ns.Store.Set("spyKosOnly", on) end, "Ddd", "with only kill-on-sight names announced")
	Quiet(function(on) if on then Spy.Snooze(true) else Spy.Snooze(false) end end, "Eee", "quiet for a while")
	Quiet(function(on) A.ns.Store.Set("spy", not on) end, "Fff", "with the watch switched off")
	A.unflagged = true
	local heardBefore = #A.sounds
	Enemy(A, "nameplate7", "Fgh", "MAGE", 41)
	check(#A.sounds == heardBefore + 1, "with the player's own flag down an enemy is announced all the same, as installed")
	A.unflagged = false
	A:plateGone("nameplate7")
	A.ns.Store.Set("spyQuietUnflagged", true)
	Quiet(function(on) A.unflagged = on end, "Ggg", "with the player's own flag down, for those who chose that")
	local sounds = #A.sounds
	Enemy(A, "nameplate7", "Hhh", "MAGE", 30)
	check(#A.sounds == sounds, "an enemy far below the player's level is listed, not announced")
	A.ns.Store.Set("spyGrey", false)
	Enemy(A, "nameplate8", "Iii", "MAGE", 30)
	check(#A.sounds == sounds + 1, "unless the player wants those too")
	Spy.Ignore("Jjj", true)
	sounds = #A.sounds
	Enemy(A, "nameplate9", "Jjj", "MAGE", 41)
	check(#A.sounds == sounds and Spy.IsIgnored("Jjj"), "an ignored name is never announced")
	A.resting = true
	sounds = #A.sounds
	Enemy(A, "nameplate6", "Kkk", "MAGE", 41)
	check(#A.sounds == sounds, "(quiet in the city)")
	A.resting = false
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("spy: kill on sight, by the player's own list and the guild's, and whoever kills them twice", function(sim, check)
	local A, B = Guild(sim, 2)
	local Spy = A.ns.Spy
	A:moveTo(1434, 0.45, 0.61, "Nesingwary's Expedition")
	B:moveTo(1434, 0.50, 0.55)
	A.ns.Store.Set("spyTell", false)
	B.ns.Store.Set("spyTell", false)
	Enemy(A, "target", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	A:slash("/dw watch")
	A.ns.Fire("WATCH_SELECT", "Grukk Bloodtusk")
	check(A:button("Kill on Sight") ~= nil and A:button("Kill on Sight"):IsEnabled() and A:sees("Threat 30 (low)"), "the Watch page has the button for the one selected, and says how dangerous they are")
	A:type("kos-reason", "camps the bridge")
	A:click("Kill on Sight")
	local isKos, reason, whose = Spy.IsKos("Grukk Bloodtusk")
	check(isKos and reason == "camps the bridge" and whose == "you" and A:said("Grukk Bloodtusk is on your kill-on-sight list: camps the bridge."), "one click puts them on the list, with the reason")
	check(A:button("Off the List") ~= nil and A:sees("Threat 60 (serious)") and A:sees("kill on sight: camps the bridge"), "the page shows it, and they count as more dangerous")
	sim.advance(3)
	local shared = B.ns.Spy.GuildKos()
	check(#shared == 1 and shared[1].name == "Grukk Bloodtusk" and shared[1].reason == "camps the bridge" and shared[1].owner == "Song Sky", "the guild is told the entry", #shared)
	check(B:said("Song Sky put Grukk Bloodtusk on the kill-on-sight list: camps the bridge."), "and a guildmate is told once in chat")
	-- seen again a while later : the kill-on-sight sound and a line, even in a city
	A:unit("target", nil)
	sim.advance(70)
	A.resting = true
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(A.sounds, KOS) == 1 and A:said("Kill on sight:|r Grukk Bloodtusk (Rogue 41) is near (camps the bridge)."), "they are announced with the kill-on-sight sound and a line, even where others are passed over")
	A.resting = false
	-- a guildmate meets them : on Song Sky's list
	Enemy(B, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(B.sounds, KOS) == 1 and B:said("is near (camps the bridge), on Song Sky's list."), "a guildmate who meets them is told whose list they are on")
	B:plateGone("nameplate1")
	B.ns.Store.Set("kosGuild", false)
	sim.advance(70)
	Enemy(B, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	check(Count(B.sounds, KOS) == 1 and Count(B.sounds, CONTACT) == 1, "who does not want guildmates' entries gets an ordinary sighting")
	B.ns.Store.Set("kosGuild", true)

	-- by command, with a two-word name and a reason after the colon ; and off again
	A:slash("/dw kos Morg Ironjaw: ganked me at the dock")
	check(select(2, Spy.IsKos("Morg Ironjaw")) == "ganked me at the dock" and #Spy.KosList() == 2, "/dw kos Name Surname: reason")
	A:slash("/dw unkos Morg Ironjaw")
	sim.advance(3)
	check(not Spy.IsKos("Morg Ironjaw") and #B.ns.Spy.GuildKos() == 1, "/dw unkos takes them off, for the guild too", #B.ns.Spy.GuildKos())
	A:slash("/dw kos Song Sky")
	check(#Spy.KosList() == 1, "the player cannot list themselves")
	A:click("Off the List")
	sim.advance(3)
	check(not Spy.IsKos("Grukk Bloodtusk") and #B.ns.Spy.GuildKos() == 0 and A:button("Kill on Sight") ~= nil, "Off the List takes the entry back, here and in the guild")

	-- not told to the guild for those who keep their list to themselves
	A.ns.Store.Set("kosShare", false)
	Spy.Kos("Vosh Fellblade", "")
	sim.advance(3)
	check(Spy.IsKos("Vosh Fellblade") and #B.ns.Spy.GuildKos() == 0, "with telling the guild switched off, an entry stays the player's own")

	-- killed twice by the same player : on the list by itself
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(40)
	C:moveTo(1434, 0.45, 0.61)
	for round = 1, 2 do
		C.recap = { { sourceName = "Zagra Fellblade" } }
		Enemy(C, "nameplate1", "Zagra", "HUNTER", 42, { surname = "Fellblade" })
		C:die()
		sim.advance(2)
		C:plateGone("nameplate1")
		C:release(0.9, 0.1)
		C:revive()
		C:moveTo(1434, 0.45, 0.61)
		sim.advance(60)
	end
	check(select(2, C.ns.Spy.IsKos("Zagra Fellblade")) == "Killed me twice", "whoever kills the player twice goes on their list", tostring(select(2, C.ns.Spy.IsKos("Zagra Fellblade"))))
	local D = sim.client("Tolen Ash", { guild = GUILD })
	sim.advance(40)
	D.ns.Store.Set("kosAuto", false)
	D:moveTo(1434, 0.45, 0.61)
	for round = 1, 2 do
		D.recap = { { sourceName = "Zagra Fellblade" } }
		Enemy(D, "nameplate1", "Zagra", "HUNTER", 42, { surname = "Fellblade" })
		D:die()
		sim.advance(2)
		D:plateGone("nameplate1")
		D:release(0.9, 0.1)
		D:revive()
		D:moveTo(1434, 0.45, 0.61)
		sim.advance(60)
	end
	check(#D.ns.Spy.KosList() == 0, "unless they switched that off")

	-- a chat line by itself only for those who asked for one
	check(#A.spoken == 0, "no line was said in any chat so far")
	A.ns.Store.Set("kosSayGuild", true)
	sim.advance(70)
	Enemy(A, "nameplate4", "Vosh", "MAGE", 39, { surname = "Fellblade" })
	check(#A.spoken == 1 and A.spoken[1].text:find("Kill on sight: Vosh Fellblade (Mage 39) at Stranglethorn Vale", 1, true) ~= nil, "with that switched on, a kill-on-sight sighting is said in guild chat",
		A.spoken[1] and A.spoken[1].text)
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("spy: what the group and the guild see, and whose sightings make a sound", function(sim, check)
	local A, B = Guild(sim, 2)
	local X = sim.client("Stranger", {})
	sim.advance(30)
	sim.group = { members = { "Song Sky", "Stranger" }, leader = "Song Sky" }
	sim.groupChanged()
	A:moveTo(1434, 0.45, 0.61)
	B:moveTo(1434, 0.20, 0.20)
	X:moveTo(1434, 0.46, 0.60)
	local sent, group = #A.sent, #(A.groupSent or {})
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	sim.advance(3)
	check(#A.sent == sent + 1 and #A.groupSent == group + 1, "a sighting is told once to the guild and once to the group")
	check(#A.spoken == 0, "over Dawnwatch's own channel, not in chat")
	-- the guildmate, in the same zone
	check(B.ns.Scanner.IsShown() and B.ns.Scanner.Names()[1] == "Grukk Bloodtusk" and B:sees("via Song"), "a guildmate's scanner lists them, marked with who saw them")
	check(B:said("Guild|r (Song Sky): Grukk Bloodtusk (Rogue 41) seen at Stranglethorn Vale 45.0, 61.0."), "with a line in chat")
	check(Count(B.sounds, CONTACT) == 0, "and no sound: the guild's sightings are silent as installed")
	-- the group member, a stranger to the guild
	check(X.ns.Scanner.Names()[1] == "Grukk Bloodtusk" and X:said("Group|r (Song Sky): Grukk Bloodtusk (Rogue 41) seen at"), "someone in the group gets it too, guild or not")
	check(Count(X.sounds, CONTACT) == 1, "with the sound: the group's sightings sound as installed")
	check(#X.sent == 0 and #(X.groupSent or {}) == 0, "and passes nothing on")
	-- not told twice in two minutes ; told again later
	A:plateGone("nameplate1")
	sim.advance(70)
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	sim.advance(3)
	check(#A.groupSent == group + 1, "the same enemy is not told again within two minutes")
	A:plateGone("nameplate1")
	sim.advance(130)
	B.ns.Store.Set("sndFrom_guild", true)
	X.ns.Store.Set("sndFrom_group", false)
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	sim.advance(3)
	check(#A.groupSent == group + 2, "and is told again after that")
	check(Count(B.sounds, CONTACT) == 1, "with the guild's sightings switched on, they sound")
	check(Count(X.sounds, CONTACT) == 1, "with the group's switched off, they are silent")
	-- another zone : listed, no sound, no line
	A:plateGone("nameplate1")
	B:moveTo(1431, 0.5, 0.5)
	sim.advance(6) -- sightings are told a few seconds apart at the least
	local lines = #B.chat
	Enemy(A, "nameplate2", "Morg", "WARRIOR", 41)
	sim.advance(3)
	check(Has(B.ns.Scanner.Names(), "Morg") and Count(B.sounds, CONTACT) == 1 and #B.chat == lines, "a sighting in another zone is listed without sound or line")
	-- what the player sees for themselves they are not told
	sim.advance(6)
	B:moveTo(1434, 0.2, 0.2)
	Enemy(B, "nameplate3", "Thokk", "WARRIOR", 41)
	Enemy(A, "nameplate3", "Thokk", "WARRIOR", 41)
	sim.advance(3)
	local own
	for _, item in ipairs(B.ns.Spy.Nearby()) do
		if item.name == "Thokk" then own = item end
	end
	check(own ~= nil and own.told == nil and not B:said("Thokk (Warrior 41) seen at"), "an enemy the player sees themselves is theirs, whoever else reports them: no line, no second entry")
	-- kill on sight travels with the sighting
	A.ns.Spy.Kos("Zagra Fellblade", "")
	A.ns.Store.Set("kosShare", false)
	sim.advance(6)
	B:moveTo(1431, 0.5, 0.5)
	Enemy(A, "nameplate4", "Zagra", "HUNTER", 41, { surname = "Fellblade" })
	sim.advance(3)
	check(B:said("kill on sight|r Zagra Fellblade (Hunter 41) seen at Stranglethorn Vale"), "a kill-on-sight sighting gets its line wherever the guildmate is")
	-- switched off
	B.ns.Store.Set("spyHearGuild", false)
	X.ns.Store.Set("spyHearGroup", false)
	A.ns.Store.Set("spyTell", false)
	sim.advance(6)
	local told = #A.sent
	Enemy(A, "nameplate5", "Vosh", "MAGE", 41)
	sim.advance(3)
	check(#A.sent == told, "with telling switched off, nothing is sent")
	A.ns.Store.Set("spyTell", true)
	sim.advance(6)
	told = #A.sent
	Enemy(A, "nameplate6", "Krag", "HUNTER", 41)
	sim.advance(3)
	check(#A.sent == told + 1 and not Has(B.ns.Scanner.Names(), "Krag") and not Has(X.ns.Scanner.Names(), "Krag"), "who does not take others' sightings is not shown them, though they were told")
	-- junk on either channel
	B.ns.Store.Set("spyHearGuild", true)
	B:hear("Song Sky", "1^W^Nobody^ROGUE^41^0^1434^7^0.5")
	X:fire("CHAT_MSG_ADDON", "Dawnwatch", "1^R^junk", "PARTY", "Song Sky", "", 0, 0, "", 0)
	check(not Has(B.ns.Scanner.Names(), "Nobody") and #X.ns.Rally.List() == 0, "a sighting at no place, or a call on the group's channel, is not taken")
	check(#A.errors == 0 and #B.errors == 0 and #X.errors == 0, "none of it raised an error")
end)

scenario("spy: a fight won is counted when the one attacked lies dead", function(sim, check)
	local A, B = Guild(sim, 2)
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	Enemy(A, "target", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	A.units.target.dead = true
	A:fire("PLAYER_TARGET_CHANGED")
	sim.advance(3)
	check((A.ns.Watch.Get("Grukk Bloodtusk").wins or 0) == 0, "a dead enemy the player never attacked is no win")
	A.units.target.dead = false
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	A:fire("PLAYER_SWING", 2.0, 0)
	sim.advance(2)
	A.units.target.dead = true
	sim.advance(2)
	local entry = A.ns.Watch.Get("Grukk Bloodtusk")
	check(entry.wins == 1 and A:said("Won|r against Grukk Bloodtusk (Rogue 41): 1 won, 0 lost."), "the one the player attacked lies dead: a win", entry.wins)
	sim.advance(30)
	check(entry.wins == 1, "counted once")
	A:slash("/dw watch")
	check(A:sees("1 / 0"), "the Watch page shows won and lost")
	check(A.ns.Spy.Threat(entry) == 25, "and they count as a little less dangerous", A.ns.Spy.Threat(entry))
	check(#A.errors == 0, "none of it raised an error")
end)

scenario("spy: the Sounds page - each kind's sound chosen, tested, switched off; sounds of the player's own; the voice", function(sim, check)
	local A, B = Guild(sim, 2)
	local Sounds = A.ns.Sounds
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	A:slash("/dw sounds")
	check(A.ns.Hub.Current() == "sounds" and A:sees("WHAT SOUNDS, AND WHAT IT SOUNDS LIKE") and A:sees("ENEMIES NEAR: WHOSE SIGHTINGS MAKE A SOUND"), "Settings has a Sounds page")
	for _, kind in ipairs(Sounds.KINDS) do
		check(A:button(kind.title) ~= nil and A:button("Test " .. kind.key) ~= nil, "it has a switch, a choice and a Test button for \"" .. kind.title .. "\"")
	end
	-- Test plays the kind's sound now
	A:click("Test contact")
	check(A.sounds[#A.sounds] == CONTACT, "Test plays the sound chosen")
	-- another sound for it
	A:click("Battle horn  v")
	A:click("Boss warning")
	check(A.ns.Store.Setting("snd_contact") == "boss" and A:button("Boss warning  v") ~= nil, "a sound is picked from the list")
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41)
	check(A.sounds[#A.sounds] == 12197, "and that is what an enemy near sounds like from then on", A.sounds[#A.sounds])
	-- a sound this client has no data for : Test says so
	A.silent[12197] = true
	A:click("Test contact")
	check(A:said("That sound did not play: the game played nothing."), "a sound the game does not play is said to be silent")
	A.silent[12197] = nil
	-- the kind switched off
	A:click("A hostile player comes near")
	local count = #A.sounds
	Enemy(A, "nameplate2", "Morg", "WARRIOR", 41)
	check(#A.sounds == count and A.ns.Store.Setting("sndOn_contact") == false, "a kind switched off makes no sound")
	A:click("Test contact")
	check(#A.sounds == count + 1, "though Test still plays it")
	A:click("A hostile player comes near")
	-- whose sightings
	A:click("Enemies I see myself")
	count = #A.sounds
	Enemy(A, "nameplate3", "Thokk", "WARRIOR", 41)
	check(#A.sounds == count and A.ns.Store.Setting("sndFrom_me") == false, "with the player's own sightings switched off, they are silent")
	A:click("Enemies I see myself")
	-- the channel
	A:click("Master sound  v")
	A:click("Sound effects")
	A:click("Test contact")
	check(A.channel == "SFX", "sounds go out on the channel chosen")
	-- the one switch over all
	A:click("Sounds on")
	count = #A.sounds
	Enemy(A, "nameplate4", "Vosh", "MAGE", 41)
	check(#A.sounds == count and A.ns.Store.Setting("sound") == false, "the one switch over all stills everything")
	A:click("Sounds on")

	-- a call's sound is the player's to choose too
	B.ns.Store.Set("snd_call", "alarm2")
	A.ns.Rally.Call({ site = A.ns.Geo.Here() })
	sim.advance(3)
	check(B.sounds[#B.sounds] == DEADLY and Count(B.sounds, CALL) == 0, "a guildmate's call sounds as the player chose", B.sounds[#B.sounds])

	-- sounds of the player's own
	A:type("sound-name", "Horn")
	A:type("sound-file", "Interface\\AddOns\\MySounds\\horn.txt")
	A:click("Add Sound")
	check(#A.ns.Store.Setting("soundFiles") == 0 and A:said("neither a .ogg, .mp3 or .wav file"), "something that is no sound file is refused")
	A:type("sound-file", "Interface\\AddOns\\MySounds\\horn.ogg")
	A:click("Add Sound")
	check(#A.ns.Store.Setting("soundFiles") == 1 and A:sees("Horn") and A:said("\"Horn\" is among the sounds to choose from now."), "a sound file of the player's own is added")
	A:click("Boss warning  v")
	A:click("Horn (yours)")
	A:click("Test contact")
	check(A.files[#A.files] == "Interface\\AddOns\\MySounds\\horn.ogg", "and plays when chosen", tostring(A.files[#A.files]))
	A:type("sound-name", "Horn")
	A:type("sound-file", "Interface\\AddOns\\MySounds\\other.ogg")
	A:click("Add Sound")
	check(#A.ns.Store.Setting("soundFiles") == 1, "two sounds cannot share a name")
	A:click("x Horn")
	check(#A.ns.Store.Setting("soundFiles") == 0 and Sounds.Of("contact").key == "pvpqueue", "taken away again, the kind goes back to the sound it came with", Sounds.Of("contact").key)

	-- a sound another addon registered, by its name there
	local C = sim.client("Mira Vale", { guild = GUILD })
	C.shared = { ["Air Horn"] = "Interface\\AddOns\\SharedMedia\\airhorn.ogg" }
	C:reload()
	sim.advance(30)
	check(C.ns.Sounds.AddFile("Honk", "Air Horn") and C.ns.Store.Setting("soundFiles")[1].file == "Interface\\AddOns\\SharedMedia\\airhorn.ogg", "a sound another addon registered is taken by its name")
	check(not C.ns.Sounds.AddFile("Nope", "No Such Sound"), "and a name nobody registered is not")

	-- the game's voice
	check(#A.voiced == 0, "nothing was spoken so far")
	A:click("Say alerts aloud, in the game's voice")
	Enemy(A, "nameplate5", "Krag", "HUNTER", 41)
	check(A.voiced[#A.voiced] == "Hunter nearby", "with the voice on, an enemy near is spoken of", tostring(A.voiced[#A.voiced]))
	A:type("speech-kos", "Enemy of the guild, {name}")
	A:enter("speech-kos")
	A.ns.Spy.Kos("Zagra Fellblade", "")
	Enemy(A, "nameplate6", "Zagra", "HUNTER", 41, { surname = "Fellblade" })
	check(A.voiced[#A.voiced] == "Enemy of the guild, Zagra", "in the player's own words", tostring(A.voiced[#A.voiced]))
	local D = sim.client("Tolen Ash", { guild = GUILD })
	D.noVoice = true
	D:reload()
	sim.advance(30)
	D.ns.Store.Set("speech", true)
	D.ns.Store.Set("spyTell", false)
	Enemy(D, "nameplate1", "Grukk", "ROGUE", 40)
	check(#D.errors == 0 and Count(D.sounds, CONTACT) == 1, "a client without the voice still sounds, and raises nothing")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "none of it raised an error")
end)

scenario("spy: the scanner - when it shows, what a click does", function(sim, check)
	local A, B = Guild(sim, 2)
	local Scanner = A.ns.Scanner
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	check(not Scanner.IsShown(), "with nobody near, no scanner")
	A:slash("/dw scan")
	check(Scanner.IsShown() and A:sees("WATCH   nobody near") and A:sees("No hostile player in sight."), "/dw scan opens it by hand")
	A:slash("/dw scan")
	check(not Scanner.IsShown(), "and closes it")
	sim.advance(6)
	A.ns.Watch.Ensure("Morg").deaths = 2 -- well above the player, and has killed them twice
	Enemy(A, "nameplate1", "Grukk", "ROGUE", 41, { surname = "Bloodtusk" })
	Enemy(A, "nameplate2", "Morg", "WARRIOR", 48)
	sim.advance(3)
	local names = Scanner.Names()
	check(Scanner.IsShown() and names[1] == "Morg" and names[2] == "Grukk Bloodtusk", "it shows by itself while enemies are near, the most dangerous first", table.concat(names, ", "))
	-- a click
	local function Row(name)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.name == name and widget._parent == A.env.DawnwatchScanner then return widget end
		end
	end
	A.shift = true
	Row("Grukk Bloodtusk"):Click()
	A.shift = false
	check(A.ns.Spy.IsKos("Grukk Bloodtusk") and Scanner.Names()[1] == "Grukk Bloodtusk" and A.ns.Spy.Threat(A.ns.Watch.Get("Morg")) > A.ns.Spy.Threat(A.ns.Watch.Get("Grukk Bloodtusk")),
		"shift-click puts them on the kill-on-sight list, and at the top, above one more dangerous who is not on it", table.concat(Scanner.Names(), ", "))
	A.shift = true
	Row("Grukk Bloodtusk"):Click()
	A.shift = false
	check(not A.ns.Spy.IsKos("Grukk Bloodtusk"), "and takes them off again")
	A.alt = true
	Row("Morg"):Click()
	A.alt = false
	check(A.ns.Spy.IsIgnored("Morg"), "alt-click has them ignored")
	A.ns.Store.Set("scannerClick", "page") -- 0.35.0 : a click targets, as installed
	Row("Grukk Bloodtusk"):Click()
	check(A.ns.Hub.Current() == "watch" and A:button("Rally Naming Grukk") ~= nil, "with \"Opens the Watch page\" chosen, a plain click opens the Watch page on them")
	A.ns.Store.Set("scannerClick", "target")
	A.ns.Hub.Close()
	A:hoverAll()
	-- closed by hand, it stays closed while they are near, and is its own again afterwards
	A:slash("/dw scan")
	Enemy(A, "nameplate3", "Thokk", "WARRIOR", 41)
	sim.advance(3)
	check(not Scanner.IsShown(), "closed by hand it stays closed, whoever else comes near")
	A:plateGone("nameplate1")
	A:plateGone("nameplate2")
	A:plateGone("nameplate3")
	sim.advance(120)
	Enemy(A, "nameplate1", "Vosh", "MAGE", 41)
	sim.advance(3)
	check(Scanner.IsShown(), "once nobody was near, it shows by itself again the next time")
	-- the other two ways
	A.ns.Store.Set("scanner", "hand")
	check(not Scanner.IsShown(), "\"only when I open it\": gone")
	A.ns.Store.Set("scanner", "always")
	A:plateGone("nameplate1")
	sim.advance(120)
	check(Scanner.IsShown() and A:sees("WATCH   nobody near"), "\"always\": there with nobody near")
	-- the quiet button
	A:click("quiet")
	check(A.ns.Spy.Snoozed() ~= nil and A:button("loud") ~= nil and A:sees("Quiet for 15 min more."), "its button stills the announcements for a while")
	local count = #A.sounds
	Enemy(A, "nameplate4", "Krag", "HUNTER", 41)
	check(#A.sounds == count and Has(Scanner.Names(), "Krag"), "the list goes on in silence")
	A:click("loud")
	check(A.ns.Spy.Snoozed() == nil, "and brings them back")
	A:slash("/dw snooze")
	sim.advance(15 * 60 + 5)
	check(A.ns.Spy.Snoozed() == nil, "left alone, the quiet ends by itself after a quarter of an hour")
	-- dragged, and locked
	A.env.DawnwatchScanner:SetPoint("CENTER", A.env.UIParent, "CENTER", 0, 0)
	A:drag(A.env.DawnwatchScanner)
	check(A.ns.Store.db.hub.scanX ~= nil, "dragging it remembers where it was put")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

-- 0.35.0 : "let it be scrollable, let targets be clickable ... Let it be resizable, and just more customizable"
scenario("spy: the watch window - a click targets, it scrolls and sizes, it holds still in a fight", function(sim, check)
	local A, B = Guild(sim, 2)
	local Scanner = A.ns.Scanner
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	local FIRST = { "Ark", "Brak", "Cuzz", "Drel", "Esk", "Fral", "Gorm", "Hask", "Irk", "Jund", "Kaz", "Lurk" }
	for index, name in ipairs(FIRST) do Enemy(A, "nameplate" .. index, name, "WARRIOR", 30 + index, { surname = "Stone" }) end
	sim.advance(3)
	local frame = A.env.DawnwatchScanner
	local names = Scanner.Names()
	check(Scanner.IsShown() and #names == 8 and A:sees("WATCH   12 near") and Scanner.Places() == 8, "twelve near: eight places, as before 0.35.0", #names)
	local function Hit(name)
		for place, armed in ipairs(Scanner.Armed()) do
			if armed == name then return Scanner.Hit(place) end
		end
	end
	local function Row(name)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.name == name and widget._parent == frame then return widget end
		end
	end
	local armed, same = Scanner.Armed(), true
	for place = 1, 8 do same = same and armed[place] == names[place] end
	check(same and Scanner.Hit(1):GetAttribute("macrotext") == "/targetexact " .. names[1] and sim.visible(Scanner.Hit(1)) and not sim.visible(Scanner.Hit(9)),
		"over each name lies one of the game's buttons, set to /targetexact with the whole name", tostring(Scanner.Hit(1):GetAttribute("macrotext")))
	-- a click
	local first = names[1]
	Hit(first):Click()
	check(A.ns.Compat.FullName("target") == first and A.targeted[#A.targeted] == first and not A:said("Unknown unit."), "a click on a name targets them", tostring(A.ns.Compat.FullName("target")))
	-- one the list still holds, no longer drawn near
	local far = names[2]
	for token, unit in pairs(A.units) do
		if type(unit) == "table" and unit.surname and (unit.name .. " " .. unit.surname) == far and token ~= "target" then A.units[token] = nil end
	end
	Hit(far):Click()
	sim.advance(1)
	check(A.targeted[#A.targeted] == far and not A:said("Unknown unit.") and A:said(far .. " is not near enough to target"),
		"a name no longer near: the game's \"Unknown unit.\" is left out, and Dawnwatch says why")
	local lines = #A.chat
	if Hit(far) then Hit(far):Click() end
	sim.advance(1)
	check(#A.chat == lines and not A:said("Unknown unit."), "said once, not at every click")
	-- keys and the other button : Dawnwatch's own, and no target
	local tries = #A.targeted
	A.shift = true
	Hit(first):Click()
	A.shift = false
	check(A.ns.Spy.IsKos(first) and #A.targeted == tries, "shift-click on it: kill on sight, and the game targets nobody")
	A.shift = true
	Hit(first):Click()
	A.shift = false
	check(not A.ns.Spy.IsKos(first) and #A.targeted == tries, "and off again")
	Hit(first):Click("RightButton")
	check(A.ns.Kit.MenuOpen() ~= nil and #A.targeted == tries, "right-click: the menu, and no target")
	A.alt = true
	Hit(first):Click()
	A.alt = false
	check(A.ns.Spy.IsIgnored(first) and #A.targeted == tries, "alt-click: ignored, and no target")
	A.ns.Spy.Ignore(first, false)
	-- and attack
	A.ns.Store.Set("scannerClick", "attack")
	local top = Scanner.Names()[1]
	check(Hit(top):GetAttribute("macrotext") == "/targetexact " .. top .. "\n/startattack [harm,nodead]", "\"Targets them and attacks\": /startattack after it")
	Hit(top):Click()
	check(A.attacking == true and A.ns.Compat.FullName("target") == top, "and a click targets and attacks")
	A.ns.Store.Set("scannerClick", "target")
	check(Hit(top):GetAttribute("macrotext") == "/targetexact " .. top, "back to targeting only")

	-- the mouse wheel
	local before = Scanner.Names()
	frame._scripts.OnMouseWheel(frame, -1)
	check(Scanner.Names()[1] == before[2] and Scanner.Armed()[1] == before[2] and Hit(before[1]) == nil, "the mouse wheel scrolls it by a name, and the game's buttons follow")
	local list = Scanner.List()
	for _ = 1, 20 do Scanner.Scroll(-1) end
	check(Scanner.Names()[8] == list[#list].name and #Scanner.Names() == 8, "down to the last, and no further")
	for _ = 1, 20 do Scanner.Scroll(1) end
	check(Scanner.Names()[1] == list[1].name, "and up to the first again")

	-- sized by its corner
	local grip = frame.dwGrip
	grip._scripts.OnMouseDown(grip, "LeftButton")
	frame:SetSize(300, 26 + 12 * 18 + 8)
	grip._scripts.OnMouseUp(grip, "LeftButton")
	check(A.ns.Store.db.hub.scanW == 300 and A.ns.Store.db.hub.scanH == 250 and Scanner.Places() == 12 and #Scanner.Names() == math.min(12, #Scanner.List()),
		"dragged by its corner: wider and taller, more names fit, and the size is kept", Scanner.Places())
	check(Scanner.Hit(1):GetWidth() == 300 - 18, "the game's buttons as wide as the window")
	-- the player's choices
	A.ns.Store.Set("scannerText", "large")
	check(Scanner.Places() == 9 and #Scanner.Names() == 9, "large text: fewer names fit in the same height", Scanner.Places())
	A.ns.Store.Set("scannerText", "small")
	check(Scanner.Places() == 14, "small text: more", Scanner.Places())
	A.ns.Store.Set("scannerText", "normal")
	top = Scanner.Names()[1]
	check(sim.visible(Row(top).level) and not sim.visible(Row(top).age), "as installed: level and class, no time")
	A.ns.Store.Set("scannerLevel", false)
	A.ns.Store.Set("scannerAge", true)
	A.ns.Store.Set("scannerPip", false)
	check(not sim.visible(Row(top).level) and sim.visible(Row(top).age) and Row(top).age:GetText() == "now" and not sim.visible(Row(top).pip), "columns come and go as chosen")
	A.ns.Store.Set("scannerSort", "name")
	local sorted = Scanner.Names()
	check(sorted[1] < sorted[2] and sorted[2] < sorted[3] and sorted[3] < sorted[4], "\"By name\": in the order of the alphabet", table.concat(sorted, ", "))
	A.ns.Store.Set("scannerSort", "level")
	check(Row(Scanner.Names()[1]).item.entry.level >= Row(Scanner.Names()[2]).item.entry.level, "\"Highest level first\"")
	A.ns.Store.Set("scannerSort", "threat")
	A.ns.Store.Set("scannerBack", "none")
	A.ns.Store.Set("scannerBack", "faint")
	A.ns.Store.Set("scannerLock", true)
	check(not sim.visible(grip), "locked: no corner to drag")
	A.ns.Store.Set("scannerLock", false)
	check(sim.visible(grip), "free: the corner is back")
	-- back to the first size ; then few near, and the window shrinks to them
	A.ns.Hub.Open("watchwindow")
	check(A:sees("A CLICK ON A NAME") and A:sees("names fit at the height you gave it"), "Settings has a page of its own for it", tostring(A.ns.Hub.Current()))
	A:click("First Size and Place")
	check(A.ns.Store.db.hub.scanW == nil and Scanner.Places() == 8 and A:said("back at its first size and place"), "\"First Size and Place\" puts it back")
	A.ns.Hub.Close()
	for index = 3, 12 do A:plateGone("nameplate" .. index) end
	sim.advance(130)
	local few = Scanner.Names()
	check(#few >= 1 and #few <= 3 and math.abs(frame:GetHeight() - (26 + #few * 18 + 8)) < 1, "few near: it shrinks to them", #few)
	A.ns.Store.Set("scannerFit", false)
	check(math.abs(frame:GetHeight() - (26 + 8 * 18 + 8)) < 1, "\"Shrink to the names\" off: it keeps its height")
	A.ns.Store.Set("scannerFit", true)

	-- a fight
	local armedBefore = Scanner.Armed()
	local errors = #A.errors
	A.combat = true
	A:fire("PLAYER_REGEN_DISABLED")
	Enemy(A, "nameplate30", "Zorn", "ROGUE", 60, { surname = "Night" }) -- far above : the most dangerous
	sim.advance(2)
	local armedNow = Scanner.Armed()
	same = true
	for place = 1, 8 do same = same and armedNow[place] == armedBefore[place] end
	local zorn
	for place, name in ipairs(Scanner.Names()) do if name == "Zorn Night" then zorn = place end end
	check(same and #A.errors == errors, "in a fight the game's buttons keep their names, and nothing the game forbids is tried", A.errors[#A.errors])
	check(zorn == #few + 1 and armedNow[zorn] == false and sim.visible(Scanner.Tail()), "who comes near in the fight is listed after them, on a panel below the window, not clickable yet", tostring(zorn))
	Row("Zorn Night"):Click()
	check(A:said("Zorn Night can be clicked when the fight ends") and A.targeted[#A.targeted] ~= "Zorn Night", "a click on them says so")
	check(Hit(few[1]) ~= nil, "the names that were there can still be clicked")
	Hit(few[1]):Click()
	check(A.ns.Compat.FullName("target") == few[1], "and target, in the fight")
	frame._scripts.OnMouseWheel(frame, -1)
	grip._scripts.OnMouseDown(grip, "LeftButton")
	check(A:said("changes size when the fight ends") and Scanner.Names()[zorn] == "Zorn Night" and Scanner.Offset() == 0, "it does not scroll or size in a fight, and says so", Scanner.Offset())
	A:drag(frame)
	check(A:said("moves when the fight ends"), "nor move")
	A:slash("/dw scan")
	check(Scanner.IsShown() and A:said("closes when the fight ends") and #A.errors == errors, "closed in a fight: it closes when the fight ends", A.errors[#A.errors])
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.advance(1)
	check(not Scanner.IsShown() and not sim.visible(Scanner.Tail()), "the fight over, it closes as asked")
	A:slash("/dw scan")
	sim.advance(1)
	check(Scanner.IsShown() and Hit("Zorn Night") ~= nil and Scanner.Names()[1] == "Zorn Night", "opened again: the most dangerous first, and clickable")
	check(#A.errors == errors, "none of it raised an error", A.errors[#A.errors])

	-- "Opens the Watch page" from the start : no game buttons, and the window free in a fight
	local C = sim.client("Tolen Ash", { guild = GUILD })
	C:reload()
	sim.advance(30)
	C.ns.Store.Set("spyTell", false)
	C.ns.Store.Set("scannerClick", "page")
	C:moveTo(1434, 0.45, 0.61)
	Enemy(C, "nameplate1", "Vosh", "MAGE", 41, { surname = "Fell" })
	sim.advance(3)
	check(C.ns.Scanner.IsShown() and C.ns.Scanner.Hit(1) == nil, "\"Opens the Watch page\": no game buttons are made")
	C.combat = true
	C:fire("PLAYER_REGEN_DISABLED")
	C:slash("/dw scan")
	check(not C.ns.Scanner.IsShown() and #C.errors == 0, "and it closes in a fight at once")
	C.combat = false
	C:fire("PLAYER_REGEN_ENABLED")

	-- a client without the game's secure buttons
	local D = sim.client("Mira Dale", { guild = GUILD })
	D.noTemplates = true
	D:reload()
	sim.advance(30)
	D.ns.Store.Set("spyTell", false)
	D:moveTo(1434, 0.45, 0.61)
	Enemy(D, "nameplate1", "Vosh", "MAGE", 41, { surname = "Fell" })
	sim.advance(3)
	local plain
	for _, widget in ipairs(D.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.name == "Vosh Fell" then plain = widget end
	end
	plain:Click()
	check(D.ns.Scanner.noButtons and D:said("none of the game's target buttons") and #D.errors == 0, "without them it lists as before and says a click cannot target")
end)

scenario("spy: TrueSpy's lists taken over with one click", function(sim, check)
	sim.addons["Song Sky"] = { truespy = {
		kos = { ["Grukk Bloodtusk"] = { reason = "camps the bridge", added = 100 }, ["Morg Ironjaw"] = { reason = "", added = 200 }, ["Song Sky"] = { reason = "me", added = 300 } },
		history = { ["Zagra Fellblade"] = { wins = 2, losses = 5 }, ["Nobody Much"] = { wins = 0, losses = 0 } },
		ignore = { ["Vosh Fellblade"] = true },
	} }
	local A, B = Guild(sim, 2)
	A.ns.Store.Set("spyTell", false)
	A:moveTo(1434, 0.45, 0.61)
	A:slash("/dw enemies")
	check(A.ns.Hub.Current() == "enemies" and A:button("Take Over TrueSpy's Lists") ~= nil, "Settings has an Enemies page with the button")
	-- before : TrueSpy's list already counts, as TrueSpy's
	check(select(3, A.ns.Spy.IsKos("Grukk Bloodtusk")) == "TrueSpy", "before, a name on TrueSpy's list counts as on TrueSpy's list")
	A:click("Take Over TrueSpy's Lists")
	check(A:said("From TrueSpy: 2 kill-on-sight names, 1 ignored names, 1 win and loss records."), "one click copies kill-on-sight names, ignored names and records")
	local isKos, reason, whose = A.ns.Spy.IsKos("Grukk Bloodtusk")
	check(isKos and reason == "camps the bridge" and whose == "you" and #A.ns.Spy.KosList() == 2, "the names are the player's own now, with their reasons; the player is not on their own list", #A.ns.Spy.KosList())
	check(A.ns.Spy.IsIgnored("Vosh Fellblade"), "the ignored are ignored")
	local entry = A.ns.Watch.Get("Zagra Fellblade")
	check(entry ~= nil and entry.wins == 2 and entry.deaths == 5 and A.ns.Watch.Get("Nobody Much") == nil, "wins and losses are on the watch list")
	sim.advance(5)
	check(#B.ns.Spy.GuildKos() == 2, "and the guild is told the names, as it is told the player's own", #B.ns.Spy.GuildKos())
	A:click("Take Over TrueSpy's Lists")
	check(A:said("From TrueSpy: 0 kill-on-sight names, 0 ignored names, 0 win and loss records."), "a second click brings nothing twice")
	check(A.env.TrueSpyDB.realms["Azeroth Forever"].kos["Grukk Bloodtusk"].reason == "camps the bridge", "TrueSpy's own data is as it was")
	-- without TrueSpy
	B:slash("/dw enemies")
	B:click("Take Over TrueSpy's Lists")
	check(B:said("TrueSpy's saved data is not there"), "without TrueSpy the button says so")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)

scenario("spy: an update taken in with /reload - the new files are missing, nothing raises, and the player is told to restart", function(sim, check)
	local A, B = Guild(sim, 2)
	-- the game was running when 0.12.0 arrived : its four new files are not loaded at the reload
	local names = {}
	for at = 1, #sim.files, 2 do names[#names + 1] = sim.files[at] end
	A.without = {}
	for _, name in ipairs(names) do
		for _, new in ipairs({ "Sounds.lua", "Spy.lua", "Scanner.lua", "SoundsTab.lua" }) do
			if name:sub(-#new) == new and (name:sub(-#new - 1, -#new - 1) == "\\" or name:sub(-#new - 1, -#new - 1) == "/") then A.without[name] = true end
		end
	end
	local gone = 0
	for _ in pairs(A.without) do gone = gone + 1 end
	check(gone == 4, "(the four files of 0.12.0 are found in the list)", gone)
	A:reload()
	sim.advance(30)
	check(A.ns.Spy == nil and A.ns.Sounds == nil and #A.ns.Commands.Missing() == 3, "the parts in the new files are not there")
	check(A:said("Dawnwatch was updated while the game was running") and A:said("/reload is not enough"), "the player is told to start the game again")
	A:moveTo(1434, 0.45, 0.61)
	A:unit("target", { name = "Grukk", surname = "Bloodtusk", class = "ROGUE", level = 41, hostile = true, faction = "Horde" })
	A:slash("/dw watch")
	A.ns.Fire("WATCH_SELECT", "Grukk Bloodtusk")
	check(A:button("Kill on Sight") ~= nil and not A:button("Kill on Sight"):IsEnabled(), "the Watch page opens, its new buttons greyed")
	for _, key in ipairs({ "home", "rally", "guild", "chat", "artisans", "plan", "bank", "events", "reserves", "board", "camps", "settings", "automatic" }) do A:slash("/dw " .. key) end
	A:slash("/dw diag")
	check(A:said("Watch for enemies: NOT LOADED"), "the self-check says what is missing")
	B.ns.Rally.Call({ site = B.ns.Geo.Here() })
	sim.advance(3)
	check(A.ns.Alert.Shown() ~= nil and A.sounds[#A.sounds] == 8959, "a guildmate's call still arrives, with the sound it always had", tostring(A.sounds[#A.sounds]))
	check(#A.errors == 0 and #B.errors == 0, "and none of it raised an error")
end)

scenario("spy: the watch and the calls rest in battlegrounds and neutral places, as the player set it", function(sim, check)
	local A, B = Guild(sim, 2)
	local Spy, Watch = A.ns.Spy, A.ns.Watch
	local function Enemy(token, name, surname, extra)
		local unit = { name = name, surname = surname, class = "ROGUE", level = 41, hostile = true, faction = "Horde" }
		for key, value in pairs(extra or {}) do unit[key] = value end
		A:unit(token, unit)
	end
	check(Spy.IsSafePlace("Booty Bay") and Spy.IsSafePlace("ratchet") and #Spy.SafePlaces() == 10, "the list of neutral places starts with the neutral towns", #Spy.SafePlaces())
	B:moveTo(1434, 0.30, 0.70)
	A:moveTo(1434, 0.27, 0.77, "Booty Bay")
	check(Spy.Place() == "Booty Bay" and Spy.OffHere() == "Booty Bay" and Spy.CallsOffHere() == "Booty Bay", "Booty Bay is one: the watch and the calls rest there")
	Spy.Kos("Morga Flayer", "", true)
	local sounds, sent = #A.sounds, #A.sent
	Enemy("nameplate1", "Grukk", "Bloodtusk")
	Enemy("nameplate2", "Morga", "Flayer")
	sim.advance(3)
	check(#A.sounds == sounds and not A.ns.Scanner.IsShown(), "in a neutral place nobody is announced, not even a kill-on-sight name, and no scanner comes up")
	check(#A.sent == sent and #B.ns.Spy.Nearby() == 0, "and nothing is told to the guild")
	check(Watch.Get("Grukk Bloodtusk") == nil, "bystanders there are not put on the Watch list")
	Enemy("target", "Krenn", "Ironjaw")
	check(Watch.Get("Krenn Ironjaw") ~= nil and #A.sounds == sounds, "one the player targets is, in silence")
	A:slash("/dw scan")
	check(A.ns.Scanner.IsShown() and A:sees("WATCH   resting") and A:sees("The watch rests here: Booty Bay."), "the scanner, opened by hand, says why it is empty")
	A:slash("/dw scan")
	-- what a guildmate sees is not passed on to someone in a neutral place
	B:unit("nameplate1", { name = "Sizzik", class = "MAGE", level = 41, hostile = true, faction = "Horde" })
	sim.advance(3)
	check(#A.sounds == sounds and not A:said("Sizzik"), "a guildmate's sighting is not announced there either")
	-- the switch
	A.ns.Store.Set("spyOffNeutral", false)
	Enemy("nameplate3", "Dusk", "Hollow")
	check(#A.sounds == sounds + 1 and Spy.OffHere() == nil, "with that switched off, the watch is awake in Booty Bay")
	A.ns.Store.Set("spyOffNeutral", true)

	-- the list is the player's : the Places page
	A:slash("/dw places")
	check(A.ns.Hub.Current() == "places" and A:sees("NEUTRAL PLACES") and A:sees("Booty Bay") and A:sees("A neutral place: the watch rests here, and calls by themselves rest."),
		"Settings has a Places page with the switches, the list, and what this place is")
	A:click("x Booty Bay")
	check(not Spy.IsSafePlace("Booty Bay") and Spy.OffHere() == nil and A:sees("Nothing special: the watch is awake here."), "a place taken off the list is like anywhere else")
	A:click("Add Where I Stand")
	check(Spy.IsSafePlace("Booty Bay") and A:said("Booty Bay is a neutral place now."), "Add Where I Stand puts it back")
	A:type("place-name", "Marshal's Refuge")
	A:click("Add Place")
	check(Spy.IsSafePlace("Marshal's Refuge") and #Spy.SafePlaces() == 11, "a place is added by name")
	A:type("place-name", "booty bay")
	A:click("Add Place")
	check(#Spy.SafePlaces() == 11 and A:said("booty bay is on the list already."), "not twice")
	A:click("The List as Installed")
	check(#Spy.SafePlaces() == 10 and not Spy.IsSafePlace("Marshal's Refuge"), "The List as Installed puts back what Dawnwatch came with")
	A:moveTo(1434, 0.45, 0.61, "Nesingwary's Expedition")
	A:slash("/dw safe")
	check(Spy.IsSafePlace("Nesingwary's Expedition") and A:said("Nesingwary's Expedition is a neutral place now"), "/dw safe makes the place the player stands in one")
	A:slash("/dw safe")
	check(not Spy.IsSafePlace("Nesingwary's Expedition"), "and takes it off again")
	Spy.RemovePlace("Ratchet")
	A:reload()
	sim.advance(40)
	Spy, Watch = A.ns.Spy, A.ns.Watch
	check(#Spy.SafePlaces() == 9 and Spy.IsSafePlace("Booty Bay") and not Spy.IsSafePlace("Ratchet"), "the list is the player's own over a reload: what they took off stays off", #Spy.SafePlaces())
	-- "always" is always : the scanner stays, and says the watch rests
	A.ns.Store.Set("scanner", "always")
	A:moveTo(1434, 0.27, 0.77, "Booty Bay")
	sim.advance(6)
	check(A.ns.Scanner.IsShown() and A:sees("WATCH   resting"), "a scanner set to show always stays in a neutral place, and says the watch rests")
	A.ns.Store.Set("scanner", "near")
	A:moveTo(1434, 0.45, 0.61, "Nesingwary's Expedition")
	A.ns.Hub.Close()

	-- a sanctuary, by the game's own word
	A.sanctuary = true
	check(Spy.Place() == "a sanctuary" and Spy.OffHere() ~= nil, "what the game calls a sanctuary is a neutral place")
	A.sanctuary = false

	-- a battleground
	A.battleground = true
	sounds = #A.sounds
	Spy.Kos("Vosh Fellblade", "", true)
	Enemy("nameplate4", "Vosh", "Fellblade")
	check(#A.sounds == sounds and Spy.Place() == "a battleground", "in a battleground the watch rests altogether")
	A.ns.Store.Set("spyOffBattleground", false)
	sim.advance(70)
	Enemy("nameplate5", "Zagra", "Fellblade")
	Spy.Kos("Sizzik Blackfuse", "", true)
	Enemy("nameplate6", "Sizzik", "Blackfuse")
	check(#A.sounds == sounds + 1, "with that switched off, it is quiet there as in any instance: only a kill-on-sight name is announced", #A.sounds - sounds)
	A.ns.Store.Set("spyOffBattleground", true)
	A.battleground = false

	-- calls by themselves : a death in a neutral place counts towards none
	local function Dies(place, x)
		A:moveTo(1434, x, 0.61, place)
		A.recap = { { sourceName = "Thokk Skullsplitter", sourceGUID = "Player-1-0000000A" } }
		A:die()
		sim.advance(2)
		A:release(0.9, 0.1)
		A:revive()
		sim.advance(60)
	end
	A.ns.Store.Set("deathAsk", "always")
	A:moveTo(1434, 0.27, 0.77, "Booty Bay")
	A.recap = { { sourceName = "Thokk Skullsplitter", sourceGUID = "Player-1-0000000A" } }
	A:die()
	sim.advance(2)
	check(not A.ns.RallyDraft.OfferShown() and Watch.LastDeath().safe == true, "a death in a neutral place asks nothing, though the player chose to be asked")
	A:slash("/dw rally")
	check(A.ns.RallyDraft.IsOpen() and A:button("Send to Guild"):IsEnabled(), "a call the player makes themselves is theirs to make, there too")
	A.ns.RallyDraft.Close()
	A:release(0.9, 0.1)
	A:revive()
	sim.advance(60)
	A.ns.Store.Set("deathAsk", "never")
	Dies("Booty Bay", 0.27)
	check(A.ns.Rally.Mine() == nil, "killed twice by the same player in Booty Bay: no call goes out")
	Dies("Nesingwary's Expedition", 0.45)
	check(A.ns.Rally.Mine() == nil, "and those deaths do not count as the first of two elsewhere")
	Dies("Nesingwary's Expedition", 0.45)
	check(A.ns.Rally.Mine() ~= nil, "twice outside: the call goes out, as before")
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)
	sim.advance(1000)
	Dies("Nesingwary's Expedition", 0.45)
	Dies("Booty Bay", 0.27)
	check(A.ns.Rally.Mine() == nil, "once outside, then in Booty Bay: the death in the neutral place is not the second of two")
	sim.advance(1000)
	A.ns.Store.Set("rallyOffSafe", false)
	Dies("Booty Bay", 0.27)
	Dies("Booty Bay", 0.27)
	check(A.ns.Rally.Mine() ~= nil, "with that switched off, a neutral place is like anywhere else")
	A:slash("/dw diag")
	check(A:said("This place: "), "the self-check says what kind of place this is")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)
