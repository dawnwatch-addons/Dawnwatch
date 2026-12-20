-- Scenario for 0.18.2 : developer mode shows officers everyone's version ; an officer says which version is on
-- CurseForge, and every older Dawnwatch asks its player to update. Joined to scenarios.lua by run.py.

scenario("versions: officers see everyone's version, and older copies are asked to update", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A.rankIndex, B.rankIndex, C.rankIndex = 0, 3, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(5)
	local V = A.ns.Versions
	check(V.Compare("0.18.10", "0.18.9") == 1 and V.Compare("0.18.2-beta", "0.18.2") == -1 and V.Compare("1.0", "0.99.9") == 1 and V.Compare("0.18.2", "0.18.2") == 0,
		"versions compare part by part, a test build before its release")
	-- Mira runs an old copy (its hello says so)
	C.ns.VERSION = "0.17.0"
	C.ns.Roster.Hello(false)
	sim.advance(5)
	-- developer mode : a member gets nothing from it, an officer gets the page
	B:slash("/dw settings")
	B:click("Developer mode: everyone's Dawnwatch version")
	check(B.ns.Store.Setting("devMode") == true and not B.ns.Hub.Has("versions"), "a member with developer mode on still has no Versions page")
	A:slash("/dw settings")
	check(not A.ns.Hub.Has("versions"), "an officer has none until developer mode is on")
	A:click("Developer mode: everyone's Dawnwatch version")
	A:slash("/dw versions")
	check(A.ns.Hub.Current() == "versions", "an officer with developer mode on opens it")
	check(A:sees("0.17.0  old") and A:sees(A.ns.VERSION) and A:sees("You run " .. A.ns.VERSION), "Mira's old version is marked, the others' shown")
	local list = V.List()
	check(list[1].name == "Mira Vale" and list[1].behind, "the old ones first")
	-- ask everyone again : the hello asks for one back
	local before = #B.sent
	A:click("Ask Everyone Now")
	sim.advance(40)
	local answered = false
	for index = before + 1, #B.sent do if B.sent[index].text:find("^1%^H%^") then answered = true end end
	check(answered, "Ask Everyone : guildmates answer with their hello (and version)")
	-- the version on CurseForge, its address, a message of the day
	local link = "https://www.curseforge.com/wow/addons/dawnwatch"
	A:type("release-version", "5.0.0")
	A:type("release-link", link)
	A:type("release-motd", "Raid on Thursday: answer it on /dw nights")
	A:click("Tell the Guild")
	sim.advance(5)
	check(B:said("Your Dawnwatch is out of date:") and B:said("you have " .. B.ns.VERSION .. ", 5.0.0 is on CurseForge. Update it from " .. link), "an older copy asks its player to update, with the address")
	check(B:said("Message of the day:") and B:said("Raid on Thursday: answer it on /dw nights"), "and prints the message of the day")
	check(C:said("you have 0.17.0, 5.0.0 is on CurseForge"), "the oldest too")
	B:slash("/dw home")
	check(B:sees("Update Dawnwatch: 5.0.0 is on CurseForge, you have " .. B.ns.VERSION .. ".") and B:box("home-link"):GetText() == link, "Home says it, with the address to copy")
	B.ns.Versions.Tell()
	local times = 0
	for _, line in ipairs(B.chat) do if line:find("Message of the day", 1, true) then times = times + 1 end end
	check(times == 1, "said once a session, not every time", times)
	-- a version that is not newer : nothing said
	A:type("release-version", "0.1.0")
	A:click("Tell the Guild")
	sim.advance(5)
	local beforeChat = #B.chat
	B.ns.Versions.Tell()
	check(not B.ns.Versions.Behind() and #B.chat == beforeChat, "a version older than yours asks nothing")
	A:type("release-version", "5.0.0")
	A:click("Tell the Guild")
	sim.advance(5)
	-- only officers' word counts ; a member cannot set it
	check(not B.ns.Versions.Set({ version = "9.9.9" }), "a member cannot say which version is out")
	local P = A.ns.Protocol
	A:hear("Brann Oakheart", P.Encode("DV", { rev = math.floor(sim.server) + 50, version = "9.9.9", link = "", motd = "" }))
	check(A.ns.Versions.Release().version == "5.0.0" and A.ns.Versions.rejected["not an officer"] == 1, "a member's word is refused")
	A:type("release-version", "not a version")
	A:click("Tell the Guild")
	check(A:sees("Type a version like 0.18.2."), "what is not a version is refused")
	-- someone who logs in later hears it from an officer
	local D = sim.client("Tolen Ash", { guild = GUILD, class = "MAGE" })
	D.rankIndex = 3
	sim.advance(60)
	check(D.ns.Versions.Release().version == "5.0.0" and D:said("5.0.0 is on CurseForge"), "a newcomer is told by an officer who holds it")
	A:slash("/dw diag")
	check(A:said("Versions: this is " .. A.ns.VERSION .. " (not a release zip); 5.0.0 is on CurseForge, said by Song Sky (update!)"), "the self-check says it")
	-- kept across a reload
	B:reload()
	sim.advance(1)
	check(B.ns.Versions.Release().version == "5.0.0", "the word is kept across a reload (before anyone repeats it)")
	sim.advance(20)
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1] or D.errors[1])
end)

-- 0.40.1 : "a version check, and lets people know when theres an update on curseforge". No officer types anything :
-- a copy from a release zip (ns.RELEASED, written by tools\dawnwatch_package.py --release) says so in its hello.
scenario("versions 0.40.1: a guildmate's copy from CurseForge asks older copies to update, an officer passes it on", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	A.rankIndex, B.rankIndex, C.rankIndex, D.rankIndex = 0, 3, 3, 1
	for _, client in ipairs({ A, B, C, D }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(5)
	local P, mine = B.ns.Protocol, B.ns.VERSION
	check(A.ns.Officers.Am() and D.ns.Officers.Am() and not B.ns.Officers.Am(), "Song and Tolen are officers, Brann and Mira are not")
	check(B.ns.RELEASED == false and not B.ns.Versions.Newest(), "a copy from the workspace is not a release, and nobody has said which version is out")
	local function LastHello(client)
		for index = #client.sent, 1, -1 do
			if client.sent[index].text:find("^1%^H%^") then return select(2, P.Decode(client.sent[index].text)), client.sent[index].text end
		end
	end
	B.ns.Roster.Hello(false)
	sim.advance(5)
	local hello, text = LastHello(B)
	check(hello and hello.rel == false, "its hello does not say it is a release", text)
	-- Mira updates from CurseForge : her copy is newer, and packed for a release
	local function DVs(client, version)
		local count = 0
		for _, sent in ipairs(client.sent) do
			local data = sent.text:find("^1%^DV%^") and select(2, P.Decode(sent.text))
			if data and data.version == version then count = count + 1 end
		end
		return count
	end
	-- releases newer than any version this workspace will reach soon (until 0.43.0 : 0.41.0, 0.41.1, 0.42.0)
	local NEW, NEXT, BUILT = "9.1.0", "9.1.1", "9.2.0"
	C.ns.VERSION, C.ns.RELEASED = NEW, true
	C.ns.Roster.Hello(false)
	sim.advance(5)
	check(LastHello(C).rel == true, "a release copy's hello says so")
	check(B.ns.Versions.Heard().version == NEW and B.ns.Versions.Heard().by == "Mira Vale", "Brann's copy keeps the newest release heard, and whose it is")
	check(B:said("Your Dawnwatch is out of date:") and B:said("you have " .. mine .. ", " .. NEW .. " is on CurseForge (Mira Vale runs it). Update it in the CurseForge app, then restart the game."),
		"an older copy asks its player to update, naming who runs the new one")
	B:slash("/dw home")
	check(B:sees("Update Dawnwatch: " .. NEW .. " is on CurseForge, you have " .. mine .. "."), "Home says it")
	check(not C:said("Your Dawnwatch is out of date"), "Mira's own copy is not behind")
	-- the officers : one of them passes it on as the officers' word, which copies from 0.18.2 on read
	sim.advance(30)
	check(DVs(A, NEW) + DVs(D, NEW) == 1, "one officer passes it on, not both", DVs(A, NEW) .. " + " .. DVs(D, NEW))
	local word = B.ns.Versions.Release()
	check(word.version == NEW and (word.by == "Song Sky" or word.by == "Tolen Ash"), "as the officers' word, heard by everyone", word.version, word.by)
	local beforeChat = #B.chat
	B.ns.Versions.Tell()
	check(#B.chat == beforeChat, "told once a session, not again for the officers' word on the same version")
	-- an old copy that knows only the officers' word (0.18.2 to 0.39.x) is asked too
	local E = sim.client("Varn Holloway", { guild = GUILD, class = "ROGUE" })
	E.rankIndex = 3
	sim.advance(60)
	check(E.ns.Versions.Release().version == NEW and E:said(NEW .. " is on CurseForge"), "someone who logs in later hears it from an officer")
	-- what does not count
	B.ns.VERSION = BUILT
	B.ns.Roster.Hello(false)
	sim.advance(30)
	check(A.ns.Versions.Heard().version == NEW and not C:said(BUILT) and DVs(A, BUILT) + DVs(D, BUILT) == 0,
		"a newer copy that is not a release (built from the workspace) asks nobody to update")
	B.ns.VERSION = mine
	B:hear("Mira Vale", P.Encode("H", { ver = "0.39.0", nonce = "a1", want = false, profs = "", rel = true }))
	check(B.ns.Versions.Heard().version == NEW, "an older release heard later changes nothing")
	B:hear("Mira Vale", P.Encode("H", { ver = "beta", nonce = "a2", want = false, profs = "", rel = true }))
	check(B.ns.Versions.Heard().version == NEW and not B.ns.Versions.HeardRelease("not a version", "Mira Vale"), "what is not a version is not taken")
	-- the next release : heard and passed on the same way
	C.ns.VERSION = NEXT
	C.ns.Roster.Hello(false)
	sim.advance(30)
	check(B:said(NEXT .. " is on CurseForge (Mira Vale runs it)") and B.ns.Versions.Release().version == NEXT, "the next release asks again, and the officers' word follows")
	B:slash("/dw diag")
	check(B:said("Versions: this is " .. mine .. " (not a release zip); " .. NEXT .. " is on CurseForge, said by "), "the self-check says where the word came from")
	-- kept across a reload, before anyone repeats it
	B:reload()
	sim.advance(1)
	check(B.ns.Versions.Heard().version == NEXT and B.ns.Versions.Behind() == NEXT, "the release heard is kept across a reload")
	-- the officers' Versions page shows the newest
	A:slash("/dw settings")
	A:click("Developer mode: everyone's Dawnwatch version")
	A:slash("/dw versions")
	check(A:sees("On CurseForge: " .. NEXT .. ", said by "), "the Versions page shows the version on CurseForge")
	sim.advance(20)
	local errors = {}
	for _, client in ipairs({ A, B, C, D, E }) do for _, e in ipairs(client.errors) do errors[#errors + 1] = e end end
	check(#errors == 0, "none of it raised an error", errors[1])
end)
