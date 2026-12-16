local function Shown(sim, client)
	local names = {}
	for _, widget in ipairs(client.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "zone") and rawget(widget, "item") then
			names[#names + 1] = widget.item.member.name
		end
	end
	return table.concat(names, ",")
end

local function Choice(client, title, value)
	local button = assert(client:button(title .. "  v") or client:button(title), title)
	button:Set(value)
	button.dwOnPick(value)
end

local function Bar(sim, client, label)
	for _, row in ipairs(client.widgets) do
		if sim.visible(row) and rawget(row, "dwPick") and rawget(row, "label") and row.label._text == label then
			row._scripts.OnMouseUp(row, "LeftButton")
			return
		end
	end
	error("no bar " .. label)
end

local function ExportBox(sim, client)
	for _, box in ipairs(client.widgets) do
		if rawget(box, "dwTag") == "roster-export" and sim.visible(box) then return box end
	end
end

scenario("roster overhaul: filters, charts, sorted export, privacy, and officer-only alt-aware review", function(sim, check)
	local guild = "Lantern Company"
	local A = sim.client("Marn Fen", { guild = guild, class = "DRUID", level = 60 })
	local B = sim.client("Edda Reed", { guild = guild, class = "PRIEST", level = 60 })
	local C = sim.client("Lio Flint", { guild = guild, class = "SHAMAN", level = 55 })
	local D = sim.client("Fenn Bark", { guild = guild, class = "WARLOCK", level = 40 })
	sim.roster["Marn Fen"] = { rank = "Captain", rankIndex = 0 }
	sim.roster["Edda Reed"] = { rank = "Caretaker", rankIndex = 3, note = "public-do-not-export", officerNote = "officer-do-not-export" }
	sim.roster["Lio Flint"] = { rank = "Caretaker", rankIndex = 3 }
	local function Offline(name, away)
		sim.extras[#sim.extras + 1] = { guild = guild, name = name, class = "ROGUE", level = 60 }
		sim.roster[name] = { rank = "Caretaker", rankIndex = 3, away = away }
	end
	Offline("Ash Holm", { 0, 2, 0, 0 })
	Offline("Tarn Elm", { 0, 2, 0, 0 })
	Offline("Veil Moss", nil)
	sim.advance(40)
	B.ns.Store.Char().profile.role = "H"
	B.ns.Store.Set("shareProfile", true)
	D.ns.Store.Char().profile.main = "Ash Holm"
	D.ns.Store.Set("shareProfile", true)
	sim.advance(50)
	A.ns.Roster.SetNote("Edda Reed", "private-do-not-export")
	A:slash("/dw roster")
	check(A:sees("4 online of 7, 4 shown"), "existing online default survives")
	local initial = #A.sent
	Choice(A, "All roles", "H")
	check(Shown(sim, A) == "Edda Reed", "healer filter includes declared healer, not undeclared hybrids", Shown(sim,A))
	Choice(A, "All ranks", 0)
	check(Shown(sim, A) == "", "rank combines with role instead of bypassing it")
	A:click("Reset")
	Choice(A, "All roles", "?")
	check(Shown(sim, A) == "Lio Flint,Marn Fen", "unknown stays separate from damage")
	A:click("Reset")
	A:click("Mains only")
	check(not Shown(sim,A):find("Fenn Bark",1,true) and A.ns.Roster.MainOf("Fenn Bark") == "Ash Holm", "mains-only hides linked alts even when main is offline")
	A:click("Reset")
	Choice(A, "All activity", 30)
	check(Shown(sim,A) == "Tarn Elm", "officer review excludes active-alt families and unknown absences", Shown(sim,A))
	check(not A:button("Export"):IsEnabled(), "inactivity review isn't exportable")
	check(#B.ns.Roster.List({inactiveDays=30}) == 0, "member cannot use officer review directly")
	B:slash("/dw roster")
	check(not B:button("All activity  v") and not B:button("All activity"), "regular member does not see inactivity review")

	A:slash("/dw makeup")
	Choice(A, "Everyone", "max")
	Bar(sim, A, "Healers")
	check(A.ns.Hub.Current() == "roster" and Shown(sim,A) == "Edda Reed", "class/role chart opens matching roster and preserves chart scope", Shown(sim,A))
	A:click("Export")
	local csvBox = ExportBox(sim, A)
	local csv = csvBox and csvBox:GetText() or ""
	check(csv:find('"Edda Reed","60","Priest","Healer","Caretaker","Online"',1,true) ~= nil, "CSV uses shown members and the allowed fields", csv)
	check(not csv:find("Marn Fen",1,true) and not csv:find("do-not-export",1,true), "CSV excludes unshown members and all notes")
	A:click("Discord")
	local discord = ExportBox(sim,A):GetText()
	check(discord:find("Edda Reed | 60 | Priest | Healer",1,true) ~= nil and not discord:find("do-not-export",1,true), "Discord preview is formatted and excludes notes")
	A:click("Reset")
	check(ExportBox(sim,A) == nil, "reset closes stale roster preview")
	A:slash("/dw makeup")
	Bar(sim, A, "Rogue")
	local names = Shown(sim,A)
	check(names:find("Tarn Elm",1,true) and not names:find("Edda Reed",1,true), "class bar drills down and includes offline rows when chart did", names)
	local fmt = A.ns.Roster.ExportShown({
		{ name = "Rook Oak", rank = "=2+2", note = "secret", online = true },
		{ name = "Ari Fog", rank = 'A, "B"' },
	}, "csv")
	check(fmt:find("'=2+2",1,true) and fmt:find('"A, ""B"""',1,true), "CSV escapes formulas, commas, and quotes")
	check(fmt:find("Rook Oak",1,true) < fmt:find("Ari Fog",1,true), "export preserves displayed input order")
	check(#A.sent == initial, "the UI operations did not send a guild message", #A.sent - initial)
end)
