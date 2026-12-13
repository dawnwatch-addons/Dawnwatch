-- Scenarios for officers : who counts as one, notices, the guild's profile, who may start polls.
-- Joined to scenarios.lua by run.py. Ranks come from mock_officers.lua (client.rankIndex ; 0 is the Guild Master).

local function Ranked(sim)
	local A = sim.client("Song Sky", { guild = GUILD, class = "DRUID" })
	local B = sim.client("Brann Oakheart", { guild = GUILD, class = "WARRIOR" })
	local C = sim.client("Mira Vale", { guild = GUILD, class = "PRIEST" })
	A.rankIndex, B.rankIndex, C.rankIndex = 0, 1, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(45)
	return A, B, C
end

scenario("officers: rank decides, notices and the profile are theirs to write, and nobody else's", function(sim, check)
	local A, B, C = Ranked(sim)
	check(A.ns.Officers.AmMaster() and A.ns.Officers.Am() and B.ns.Officers.Am() and not B.ns.Officers.AmMaster() and not C.ns.Officers.Am(),
		"by default the Guild Master and the rank below are officers, a member is not")
	check(C.ns.Officers.IsOfficer("Brann Oakheart") and not C.ns.Officers.IsOfficer("Mira Vale") and C.ns.Officers.Describe() == "Guild Master, Officer",
		"every client reads the same from the game's roster", C.ns.Officers.Describe())
	A:slash("/dw")
	C:slash("/dw")
	check(A:button("Officers") ~= nil and C:button("Officers") == nil, "the Officers section shows in an officer's sidebar and not in a member's")
	check(not C.ns.Hub.Has("officers"), "and /dw officers leads a member nowhere")

	-- a notice
	B:slash("/dw officers")
	B:type("notice-title", "Guild meeting moved to Sunday")
	B:type("notice-body", "Same place, eight bells.")
	B:click("Post Notice")
	sim.advance(2)
	local notices = C.ns.Officers.Notices()
	check(#notices == 1 and notices[1].title == "Guild meeting moved to Sunday" and notices[1].owner == "Brann Oakheart", "an officer's notice reaches the guild", #notices)
	C:slash("/dw board")
	check(C:sees("FROM THE OFFICERS") and C:sees("Guild meeting moved to Sunday") and C:sees("A notice from the officers, by Brann Oakheart"), "it stands first on the Board, marked as from the officers")
	check(C:button("Edit") == nil and C:button("Close Post") == nil and C:button("Hide for Me") == nil, "a notice is not a post : a member cannot edit, close or hide it")
	C:slash("/dw home")
	check(C:sees("FROM THE OFFICERS"), "and on Home")
	local made, why = C.ns.Officers.PostNotice("I am in charge now", "")
	check(made == nil and why:find("Only officers"), "a member cannot post a notice", why)
	local P = C.ns.Protocol
	local now = math.floor(sim.server)
	A:hear("Mira Vale", P.Encode("NO", { id = P.MakeId("Mira Vale", now, 5), rev = now, status = "O", created = now, title = "Forged notice" }))
	check(#A.ns.Officers.Notices() == 1 and A.ns.Officers.notices.rejected["not an officer"] == 1, "a notice sent by a member is refused : not an officer")
	A:hear("Stranger Danger", P.Encode("NO", { id = P.MakeId("Stranger Danger", now, 5), rev = now, status = "O", created = now, title = "Who am I" }))
	check(#A.ns.Officers.Notices() == 1 and A.ns.Officers.notices.rejected["sender not in the roster"] == 1, "and one from a sender the roster does not show is refused too")
	check(not C.ns.Officers.WithdrawNotice(notices[1].id), "a member cannot withdraw an officer's notice")

	-- the profile
	B:type("guild-motto", "The dawn holds the line.")
	B:type("guild-about", "A band of Alliance regulars out of Theramore. PvE, PvP and stories told by the fire.")
	B:type("guild-link", "discord.gg/crimsondawn")
	B:click("Save Profile")
	sim.advance(2)
	local profile = C.ns.Officers.Profile()
	check(profile.motto == "The dawn holds the line." and profile.link == "discord.gg/crimsondawn" and profile.by == "Brann Oakheart", "an officer writes the guild's profile for everyone")
	C.ns.Hub.Refresh()
	check(C:sees("A band of Alliance regulars out of Theramore") and C:box("home-link") ~= nil and C:box("home-link"):GetText() == "discord.gg/crimsondawn",
		"it shows on a member's Home page, the link in a box to copy from")
	local ok
	ok, why = C.ns.Officers.WriteProfile({ motto = "Mine now" })
	check(not ok and why:find("Only officers"), "a member cannot write it", why)
	A:hear("Mira Vale", P.Encode("GP", { rev = now + 999, motto = "Forged", about = "", link = "" }))
	check(A.ns.Officers.Profile().motto == "The dawn holds the line." and A.ns.Officers.rejected["not an officer"] == 1, "nor forge it")

	-- the Guild Master narrows who is an officer
	ok, why = B.ns.Officers.Configure({ officerRank = 3 })
	check(not ok and why:find("Only the Guild Master"), "an officer cannot change who is an officer", why)
	C:hear("Brann Oakheart", P.Encode("GO", { rev = now + 999, officerRank = 9, pollsBy = "A" }))
	check(not C.ns.Officers.IsOfficer("Mira Vale") and C.ns.Officers.rejected["not the Guild Master"] == 1, "nor forge that setting")
	A:slash("/dw officers")
	A:click("Down to: Officer  v")
	A:click("Down to: Guild Master")
	sim.advance(2)
	check(not C.ns.Officers.IsOfficer("Brann Oakheart") and C.ns.Officers.Threshold() == 0, "the Guild Master's setting reaches everyone")
	check(#C.ns.Officers.Notices() == 0, "a notice by someone who is no longer an officer is no longer shown")
	B.ns.Hub.Refresh()
	-- 0.32.0 : the game still lets B's rank set the message of the day, so the Guild Info page stays for B
	check(B.ns.Hub.Current() ~= "officers" and B.ns.Hub.Has("guildinfo") and not B.ns.Hub.Has("officers"), "and their Officers page closes under them, Guild Info staying while the game lets their rank set the message of the day")
	B.canMotd = false
	B.ns.Hub.Refresh()
	check(B:button("Officers") == nil, "without that leave, the whole section goes")
	made = B.ns.Officers.PostNotice("Still here?", "")
	check(made == nil, "they can post no more notices")
	A:click("Down to: Guild Master  v")
	A:click("Down to: Officer")
	sim.advance(2)
	check(#C.ns.Officers.Notices() == 1, "restored, the notice shows again")

	-- polls for officers only
	check(C.ns.Polls.Start("May I?", { "Yes", "No" }) ~= nil, "while polls are open to all, a member starts one")
	sim.advance(2)
	A:click("Polls: anyone may start one  v")
	A:click("Polls: officers only")
	sim.advance(2)
	made, why = C.ns.Polls.Start("And now?", { "Yes", "No" })
	check(made == nil and why:find("only officers"), "once the Guild Master keeps polls to officers, a member cannot", why)
	A:hear("Mira Vale", P.Encode("PO", { id = P.MakeId("Mira Vale", now + 50, 9), rev = now + 50, status = "O", created = now + 50, question = "Forged poll", options = "a;b" }))
	local forged = false
	for _, poll in ipairs(A.ns.Polls.List()) do if poll.question == "Forged poll" then forged = true end end
	check(not forged, "and a poll sent by a member is refused")
	check(B.ns.Polls.Start("Officers' poll", { "Aye", "Nay" }) ~= nil, "an officer still can")

	-- it all survives a reload, and a newcomer learns it
	C:reload()
	sim.advance(1)
	check(C.ns.Officers.Profile().motto == "The dawn holds the line." and C.ns.Officers.PollsBy() == "O" and #C.ns.Officers.Notices() == 1, "settings, profile and notices survive a reload")
	local D = sim.client("Tolen Ash", { guild = GUILD })
	D.rankIndex = 3
	sim.advance(50)
	check(D.ns.Officers.PollsBy() == "O" and D.ns.Officers.Profile().link == "discord.gg/crimsondawn" and #D.ns.Officers.Notices() == 1,
		"a guildmate who logs in later gets the settings from the Guild Master, the profile from an officer, the notice from its writer")
	-- a setting dated ahead, an older one
	D:hear("Song Sky", P.Encode("GO", { rev = now + 99999, officerRank = 9, pollsBy = "A" }))
	D:hear("Song Sky", P.Encode("GO", { rev = 5, officerRank = 9, pollsBy = "A" }))
	check(D.ns.Officers.Threshold() == 1 and D.ns.Officers.rejected["dated ahead"] == 1 and D.ns.Officers.rejected["not newer"] >= 1, "a setting dated ahead, or older than the one held, is refused")
	local X = sim.client("Lone Wolf", {})
	sim.advance(20)
	check(not X.ns.Officers.Am() and X.ns.Officers.PostNotice("x", "") == nil, "a character without a guild is no officer of anything")
end)
