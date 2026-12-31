-- The planner is a local officer tool. These members and raid names are fictional.
local function RaidRanks(client)
 local old=client.roster
 client.roster=function(self)
  local list=old(self)
  for _,row in ipairs(list) do if row[1]=="Hesta Brass" then row[2],row[3]="Officer",1 end end
  return list
 end
 client.ns.Roster.Refresh()
end
scenario("raid planner: officers can open it; members and combat cannot", function(sim, check)
	local officer = sim.client("Hesta Brass", { guild = GUILD, level = 60 })
	local member = sim.client("Tess Vale", { guild = GUILD, level = 60 })
	RaidRanks(officer); RaidRanks(member)
	sim.advance(16)
	check(officer.ns.Officers.Am() and not member.ns.Officers.Am(), "mock gives the two characters different ranks")
	check(officer.ns.Hub.Has("raidplanner"), "officer can find the Officers page")
	check(not member.ns.Hub.Has("raidplanner"), "ordinary member cannot find the Officers page")
	member:slash("/dw raidplanner")
	check(not member.env.DawnwatchRaidPlanner, "shortcut does not create a member's window")
	check(member.env.DawnwatchDB.raidPlannerLocal == nil, "no plans are allocated for an ordinary member")
	officer.combat = true
	officer:slash("/dw raidplanner")
	check(not officer.env.DawnwatchRaidPlanner, "shortcut cannot open in combat")
	officer.combat = false
	officer.ns.Hub.Open("raidplanner")
	check(officer.ns.Hub.Current() == "raidplanner", "native Officers tab can be selected")
	officer:click("Open Raid Planner")
	local frame = officer.env.DawnwatchRaidPlanner
	check(frame and frame:IsShown(), "native button opens the workspace")
	officer.combat = true
	officer:fire("PLAYER_REGEN_DISABLED")
	check(frame and not frame:IsShown(), "entering combat closes the workspace")
	officer.combat = false
	officer:slash("/dw raidplan")
	check(frame and frame:IsShown(), "the alias reopens the same workspace")
	officer.ns.Fire("GUILD_CHANGED")
	check(frame and not frame:IsShown(), "a guild change closes the workspace")
end)

scenario("raid planner: it stays open as the roster is read again, also half loaded; it closes for one who is no officer any more", function(sim, check)
	local a = sim.client("Hesta Brass", { guild = GUILD, level = 60 })
	RaidRanks(a)
	sim.advance(16)
	a:slash("/dw raidplanner")
	local frame = a.env.DawnwatchRaidPlanner
	check(frame and frame:IsShown(), "open")
	for _ = 1, 5 do
		a:fire("GUILD_ROSTER_UPDATE", false)
		sim.advance(12)
	end
	check(frame:IsShown(), "still open a minute and five roster updates later")
	local whole = a.roster
	a.roster = function(self)
		local out = {}
		for _, row in ipairs(whole(self)) do if row[1] ~= "Hesta Brass" then out[#out + 1] = row end end
		out[#out + 1] = { "Tess Vale", "Member", 5, 60 }
		return out
	end
	a.ns.Roster.Refresh()
	check(a.ns.Officers.RankOf("Hesta Brass") == nil and frame:IsShown(), "a roster still loading, without the player, does not close it")
	a.roster = function(self)
		local list = whole(self)
		for _, row in ipairs(list) do if row[1] == "Hesta Brass" then row[2], row[3] = "Member", 5 end end
		return list
	end
	a.ns.Roster.Refresh()
	check(not frame:IsShown(), "demoted : it closes")
end)

scenario("raid planner: the level and online filters intersect without removing assignments", function(sim, check)
	local a = sim.client("Hesta Brass", { guild = GUILD, level = 60 })
	local b = sim.client("Berrin Lake", { guild = GUILD, level = 60 })
	local c = sim.client("Kell Quill", { guild = GUILD, level = 57 })
	RaidRanks(a)
	sim.advance(18)
	b:logout()
	a.ns.Roster.Refresh()
	a:slash("/dw raidplanner")
	local frame = a.env.DawnwatchRaidPlanner
	check(frame and frame:IsShown(), "officer opens the workspace")
	-- Check the roster rows, not visible names in other Dawnwatch windows or notices.
	local level = a:button("Level: 60")
	local rosterPane = level and level:GetParent()
	local function RosterRow(name)
		for _, widget in ipairs(a.widgets) do
			local member = rawget(widget, "member")
			if member and widget:GetParent() == rosterPane and widget:IsVisible() and member.name == name then return widget end
		end
	end
	local function Shown()
		local names = {}
		for _, name in ipairs({ "Hesta Brass", "Berrin Lake", "Kell Quill" }) do
			if RosterRow(name) then names[#names + 1] = name end
		end
		return table.concat(names, ", ")
	end
	local offline = a.ns.Roster.Get("Berrin Lake")
	check(offline and offline.online == false, "fixture supplies an offline level 60")
	check(RosterRow("Hesta Brass") and RosterRow("Berrin Lake") and not RosterRow("Kell Quill"),
		"the default shows online and offline level 60s", Shown())
	a:click("Online: Off")
	check(RosterRow("Hesta Brass") and not RosterRow("Berrin Lake") and not RosterRow("Kell Quill"),
		"Online intersects with level 60", Shown())
	a:click("Level: 60")
	check(RosterRow("Hesta Brass") and RosterRow("Kell Quill") and not RosterRow("Berrin Lake"),
		"all levels still respect the Online filter", Shown())
	local db = a.env.DawnwatchDB.raidPlannerLocal[GUILD]
	local p = db.plans[1]
	local row,slot = RosterRow("Kell Quill"),nil
	for _,widget in ipairs(a.widgets) do
		if widget.nameT and widget.nameT:GetText() == "Open slot 1" and widget:IsVisible() then slot = widget end
	end
	check(row and slot, "source row and a slot exist")
	if row and slot then
		row:GetScript("OnDragStart")(row,"LeftButton")
		a.over=slot
		row:GetScript("OnDragStop")(row)
		a.over=nil
	end
	check(p.slots[1] and p.slots[1].name == "Kell Quill", "actual drag handler adds the member")
	a:click("Level: All")
	check(p.slots[1] and p.slots[1].level == c.level, "changing a roster filter leaves the saved assignment in place")
	check(slot and slot.nameT:GetText() == "Kell Quill", "slot now displays the assigned member")
end)

scenario("raid planner: standalone copy and roster edits stay local", function(sim, check)
	local a = sim.client("Hesta Brass", { guild = GUILD, level = 60 })
	local b = sim.client("Berrin Lake", { guild = GUILD, level = 60 })
	RaidRanks(a)
	sim.advance(15)
	local P=a.ns.RaidPlanner
	local db=P.Bind()
	local g=db.plans[1]; g.title="Moonrise team"
	check(P.resize(g,40),"plans support forty slots")
	check(P.place(g,{name="Errin Moss",class="Warrior",spec="Protection",role="Tank",notes="private marker"},40),"manual recruit can be assigned")
	local ok,moved=P.resize(g,20)
	check(ok and moved==1 and g.bench[1].name=="Errin Moss","overflow moves to reserves")
	check(P.place(g,{name="Errin Moss"},3) and #g.bench==0 and g.slots[3].role=="Tank","recall preserves manual fields")
	check(not P.export(g):find("private marker",1,true),"private notes are excluded from copy")
	local source={plans={{title="Thursday roster",size=10,slots={[1]={name="Vett Brook",class="Rogue",role="Melee"}}}}}
	local imported,count=P.ImportStandalone(db,source)
	check(imported and count==1 and #db.plans==2,"explicit import appends without replacing")
	check(db.plans[1].title=="Moonrise team" and db.plans[2].slots[1].name=="Vett Brook","the two lineups remain independent")
	db.plans[2].slots[1].name="Rann Mire"
	check(source.plans[1].slots[1].name=="Vett Brook","import copies, rather than sharing references with the standalone addon")
	check(not P.ImportStandalone(db,source),"one-time import cannot create repeated copies")
	sim.advance(10)
	check(b.env.DawnwatchDB.raidPlannerLocal==nil,"no raid plan data is stored by another guild client")
	a:reload()
	local restored=a.ns.RaidPlanner.Bind()
	check(restored.plans[1].slots[3].role=="Tank" and restored.imported,"team and import flag survive reload")
end)
