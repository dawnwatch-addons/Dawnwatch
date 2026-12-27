scenario("harbor merge: saved drafts coexist with Song's field review and loot", function(sim, check)
	local A,B=Guild(sim,2)
	for _, c in ipairs({A,B}) do c.ns.Officers.IsOfficer=function(name) return name==A.ns.Me() end end
	sim.maps[1413]={name="The Barrens",continent=1,left=-2100,top=-2100,width=5100,height=4500}
	sim.maps[1446]={name="Tanaris",continent=1,left=2200,top=-5000,width=4900,height=4300}
	A:slash("/dw patrols")
	A:click("Publish Patrol")
	local menu=assert(A:button("Saved Field Drafts  v") or A:button("Saved Field Drafts"))
	local P=A.ns.Patrols
	for _, d in ipairs({{"ratchet","Ratchet Roadwatch","1413","62.2"},{"theramore","Theramore Harbor Watch","1445","67.5"},{"tanaris","Tanaris Dune Watch","1446","55"}}) do
		menu.dwOnPick(d[1])
		check(A:box("patrol-title"):GetText()==d[2] and A:box("patrol-map"):GetText()==d[3]
			and A:box("patrol-x"):GetText()==d[4],"saved draft fields: "..d[2])
		check(#P.List()==0,"loading a draft does not publish it")
	end
	check(A:box("patrol-target"):GetText()=="5" and A:box("patrol-standing"):GetText()=="20","Tanaris keeps five eligible kills and 20 Dawn Points")
	A:click("Publish assignment")
	sim.advance(45)
	local row=P.List()[1]
	check(row and row.kind=="pvp" and row.target==5 and row.standing==20 and not row.mixed,"explicit publish uses the native PvP model")
	check(row and B.ns.Patrols.Get(row.id),"native patrol sync delivers assignment")
	check(A.ns.PatrolPresets.byId.pumpkin~=nil and A.ns.Overlord.Available()~=nil,"Song's presets and read-only Overlord integration remain loaded")
	local tabs={}
	for _, tab in ipairs(A.ns.Hub.Keys()) do tabs[tab.key]=true end
	check(tabs.patrols and tabs.fieldreviews and tabs.patrolpoints and tabs.kosboard and tabs.overlordreport and tabs.myloot and tabs.loothistory and tabs.guildhistory,"Song's tabs are present")
	check(tabs.uniforms and tabs.forming and tabs.bankledger,"test additions coexist")
	B:slash("/dw patrols")
	check(not B:sees("Publish Patrol"),"members cannot publish")
end)
scenario("harbor merge: both leather uniforms and copied links in the real hub", function(sim, check)
	local A=Guild(sim,1)
	A:slash("/dw uniforms")
	local choice=assert(A:button("Plate  v") or A:button("Plate"))
	choice:Click(); A:click("Leather: Theramore Harbor Marshal")
	check(A:sees("Theramore Harbor Marshal") and A:sees("level 53"),"new outfit and its minimum level")
	A:click("Select link to copy")
	local link=assert(A:box("uniform-url"))
	check(link:HasFocus() and link:GetText():find("wowhead.com/transmog-set=159",1,true),"copy exposes the model reference")
	choice:Click(); A:click("Leather: Dawn Rider")
	check(A:sees("Dawn Rider") and not link:HasFocus(),"original leather outfit remains and clears old link")
	A:click("Select link to copy")
	check(link:GetText():find("armor=leather",1,true),"Dawn Rider retains the original Forever link")
end)
