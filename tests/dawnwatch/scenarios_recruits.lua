-- Scenarios for 0.18.0 : recruiting, for officers. Joined to scenarios.lua by run.py. Every name is invented.

scenario("recruits: officers keep records together, notes are never lost, a recruit who joins goes on trial", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A.rankIndex, B.rankIndex, C.rankIndex = 0, 1, 3
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(5)
	check(not C.ns.Hub.Has("recruits") and not C.ns.Hub.Has("interview"), "a member has no recruiting pages")
	A:slash("/dw recruits")
	check(A.ns.Hub.Current() == "recruits", "an officer opens them")
	A:type("recruit-name", "Kael Stormwind")
	A:click("Add")
	local sheet = A.ns.Recruits.Find("kael stormwind")
	check(sheet ~= nil and sheet.fields.status == "C" and sheet.fields.recruiter == "Song Sky" and A:sees("Kael Stormwind"), "added, contacted today by the player, and open")
	A:type("recruit-name", "KAEL STORMWIND")
	A:enter("recruit-name")
	check(#A.ns.Recruits.List() == 1 and A:sees("Already on the list"), "the same name again opens the record")
	A:type("recruit-where", "Trade chat in Stormwind")
	A:enter("recruit-where")
	A:click("Contacted  v")
	A:click("Talking")
	A:type("recruit-flag", "left two guilds this month")
	A:enter("recruit-flag")
	sim.advance(5)
	local seen = B.ns.Recruits.Find("Kael Stormwind")
	check(seen and seen.fields.where == "Trade chat in Stormwind" and seen.fields.status == "I" and #seen.fields.flags == 1, "the other officer has the record")
	check(C.ns.Recruits.Due() == 0 and not C.ns.Recruits.Add("Someone"), "a member keeps none")
	-- two officers add a note at the same moment : both stay, everywhere
	A.ns.Recruits.AddNote(sheet.id, "keen, asked about raids")
	sim.jump(2) -- (B writes a newer revision before A's has reached them)
	B.ns.Recruits.AddNote(sheet.id, "plays late evenings")
	sim.advance(5)
	local mine, theirs = A.ns.Recruits.Get(sheet.id).fields.notes, B.ns.Recruits.Get(sheet.id).fields.notes
	check(#mine == 2 and #theirs == 2, "both notes kept on both sides", #mine .. " / " .. #theirs)
	-- Invite (0.25.1 : the Add a Member window ; 0.40.0 : the player sends its /ginvite line in chat ; 0.43.1 : no Invite
	-- button, the record says what to type), and the interview
	check(A:button("Invite") == nil and A:sees("Invite: /ginvite Kael Stormwind") and A.ns.Recruits.Get(sheet.id).fields.status ~= "V",
		"no Invite button : the record says what to type ; not Invited yet")
	A:typeInChat("/ginvite Kael Stormwind")
	sim.advance(1)
	check(A.invited[1] == "Kael Stormwind" and A.chatBox.text == "" and A.ns.Recruits.Get(sheet.id).fields.status == "V", "the typed line invites ; the record says Invited when the game answers")
	A:slash("/dw interview")
	check(A:button("Kael Stormwind  v") ~= nil and A:sees("1. What are you looking for in a guild?"), "the interview page has the recruit and the guild's questions")
	local question = nil
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.index == 3 then question = widget end
	end
	question:Click()
	sim.advance(1)
	check(A.chatBox.target == "Kael Stormwind" and A.chatBox.text == "Which evenings and hours are you usually on?" and A:sees("asked"), "a click puts the question in a whisper")
	A:type("interview-question", "Do you use voice chat?")
	A:type("interview-listen", "Discord")
	A:click("Add Question")
	sim.advance(5)
	check(#B.ns.Recruits.Questions() == 7 and B.ns.Recruits.Questions()[7][1] == "Do you use voice chat?", "a question of the guild's own reaches the officers")
	-- the recruit joins : trial, by itself ; a week later, a check-in due
	sim.extras[#sim.extras + 1] = { name = "Kael Stormwind", guild = GUILD, level = 41, class = "PALADIN" }
	-- (0.24.1) one officer's roster shows the join first : they move the record, the other hears it moved
	A:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(10)
	B:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(10)
	local joined = B.ns.Recruits.Get(sheet.id).fields
	check(joined.status == "T" and joined.trial > 0 and joined.class == "PALADIN" and joined.level == 41, "on trial since they joined, class and level from the roster")
	check(A:said("Kael Stormwind joined the guild") and B:said("Kael Stormwind joined the guild"), "every officer is told, whichever moved the record")
	sim.jump(8 * 86400)
	sim.advance(1)
	check(A.ns.Recruits.Due() == 1, "a week on, the check-in is due")
	A:slash("/dw recruits")
	check(A:sees("CHECK-INS AND TRIALS DUE  (1)") and A:sees("check-in due"), "on top of the list")
	A:click("Check-in Done")
	sim.advance(5)
	check(B.ns.Recruits.Get(sheet.id).fields.checked > 0 and B.ns.Recruits.Due() == 0, "done, for both officers")
	A:click("Copy Record")
	check(A:box("recruit-export"):GetText():find("Red flags: left two guilds this month", 1, true) ~= nil, "the record copies out as text")
	A:click("Delete Record")
	A:click("Really Delete?")
	sim.advance(5)
	check(B.ns.Recruits.Get(sheet.id) == nil, "deleted for every officer")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)
