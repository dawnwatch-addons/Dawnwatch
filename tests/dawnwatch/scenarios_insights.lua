-- Scenarios for 0.18.0 : the Insights pages (activity, makeup, needs). Joined to scenarios.lua by run.py.

scenario("insights: activity is counted and shared, the makeup is drawn, goals and helpers meet", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A.rankIndex = 0
	for _, client in ipairs({ A, B, C }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(30)
	-- activity : this hour counted ; another guildmate's count for an hour the player was away is taken
	local week, hour = A.ns.Activity.Slot()
	local _, filled = A.ns.Activity.Usual()
	check(filled >= 1, "the hour the player is on is counted", filled)
	local P = A.ns.Protocol
	local other = (hour + 5) % 168
	A:hear("Brann Oakheart", P.Encode("AC", { week = week, hour = other, count = 9 }))
	A:hear("Brann Oakheart", P.Encode("AC", { week = week - 30, hour = other, count = 40 }))
	A:hear("Brann Oakheart", P.Encode("AC", { week = week + 2, hour = other, count = 40 }))
	local grid
	grid, filled = A.ns.Activity.Usual()
	local found = 0
	for day = 1, 7 do
		for h = 0, 23 do if grid[day][h] == 9 then found = found + 1 end end
	end
	check(found == 1 and filled == 2, "a guildmate's count fills in an hour ; counts from too long ago or ahead are not taken", found .. " " .. filled)
	local kept = A.ns.Store.GuildPart("activity").weeks
	check(kept[week - 30] == nil and kept[week + 2] == nil, "nor kept")
	sim.advance(700)
	local sent = 0
	for _, client in ipairs({ A, B, C }) do
		for _, message in ipairs(client.sent) do if message.text:find("^1%^AC%^") then sent = sent + 1 end end
	end
	check(sent == 1, "one guildmate tells the hour's count, not all of them", sent)
	A:slash("/dw activity")
	check(A.ns.Hub.Current() == "activity" and A:sees("Online now: 3 of 3.") and A:sees("Hours counted: 2 of 168."), "the Activity page says what is known", A.ns.Hub.Current())
	-- makeup
	A:slash("/dw makeup")
	check(A:sees("Druid") and A:sees("Warrior") and A:sees("3 members counted."), "classes are drawn")
	A:click("Everyone  v")
	A:click("Level 60")
	check(A:sees("0 members counted."), "and narrowed to the top level")
	-- needs : goals ticked, a helper found
	A:slash("/dw needs")
	-- the tick box "Levelling" (a tile above the list has the same word)
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "dwBox") and widget.dwLabel._text == "Levelling" then widget:Click() end
	end
	local tickedA = A.ns.Activity.MyGoals().wants
	B:slash("/dw needs")
	B:click("I like to help others")
	sim.advance(10)
	check(tickedA == "L" and B.ns.Activity.Goals("Song Sky") and B.ns.Activity.Goals("Song Sky").wants == "L", "a goal ticked reaches the guild", tickedA)
	check(C.ns.Activity.Goals("Brann Oakheart") and C.ns.Activity.Goals("Brann Oakheart").helper, "and so does a helper")
	C:slash("/dw needs")
	check(C:sees("Levelling") and C:sees("Helper"), "the Needs page lists them")
	local row
	for _, widget in ipairs(C.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.member and widget.item.member.name == "Song Sky" then row = widget end
	end
	row:Click("RightButton")
	C:click("menu: Ask a Helper for Them")
	sim.advance(1)
	check(C.chatBox.target == "Brann Oakheart" and C.chatBox.text:find("Could you help Song Sky with levelling", 1, true), "a whisper to an online helper is drafted, not sent", C.chatBox.text)
	-- the guild's gaps : professions without a master (raid teams' missing roles went with the teams in 0.31.0)
	C:slash("/dw needs")
	check(C:sees("No master yet:") and not C:sees("is short of"), "the guild's gaps : professions without a master")
	-- a bigger window : the heat map widens with the page
	A:slash("/dw activity")
	local hub = A.env.DawnwatchHub
	local cell
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "heat" then cell = widget.dwCells[1][1] end
	end
	local before = cell:GetWidth()
	A:resize(hub, A.ns.Hub.MIN_WIDTH + 240, A.ns.Hub.MIN_HEIGHT)
	check(cell:GetWidth() > before + 8, "a bigger window : wider hours", before .. " -> " .. cell:GetWidth())
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)
