local ADDON, ns = ...

local P = ns.Part("RaidPlanner")
local U = ns.Util
P.sizes = {10,20,40}
P.roles = {"Unassigned","Tank","Healer","Melee","Ranged"}
P.statuses = {"Planned","Confirmed","Tentative","Unavailable"}
P.classes = {"Unknown","Druid","Hunter","Mage","Paladin","Priest","Rogue","Shaman","Warlock","Warrior","Other"}
P.specs = {
	Druid={"Balance","Feral (cat)","Feral (bear)","Restoration"}, Hunter={"Beast Mastery","Marksmanship","Survival"},
	Mage={"Arcane","Fire","Frost"}, Paladin={"Holy","Protection","Retribution"},
	Priest={"Discipline","Holy","Shadow"}, Rogue={"Assassination","Combat","Subtlety"},
	Shaman={"Elemental","Enhancement","Restoration"}, Warlock={"Affliction","Demonology","Destruction"},
	Warrior={"Arms","Fury","Protection"},
}
local function validSize(n) return n==10 or n==20 or n==40 end
local function clean(v,n)
	if type(v)~="string" then return "" end
	return U.Bytes(U.Clean(v), n)
end
P.clean=clean
local function allowed(list,v) for _,x in ipairs(list) do if x==v then return v end end return list[1] end
local function key(name) return U.Fold(name) end
function P.member(m)
	if type(m)~="table" then return nil end
	local name=clean(m.name,64)
	if name=="" then return nil end
	local level=tonumber(m.level)
	if not level or level<1 or level>100 or level~=math.floor(level) then level=nil end
	return {name=name,class=allowed(P.classes,m.class),spec=clean(m.spec,40),role=allowed(P.roles,m.role),
									status=allowed(P.statuses,m.status),notes=clean(m.notes,220),level=level}
end
local function sizeIndex(plan,i)
	return type(i)=="number" and i>=1 and i<=plan.size and i==math.floor(i)
end
function P.newPlan(size,title)
	return {size=validSize(size) and size or 10,title=clean(title,55),slots={},bench={}}
end
function P.load(db)
	db=type(db)=="table" and db or {}
	local plans={}
	if type(db.plans)=="table" then
		for _,p in ipairs(db.plans) do
			if #plans>=100 then break end
			if type(p)=="table" then
				local q=P.newPlan(p.size,p.title)
				local seen={}
				local function get(raw)
					local m=P.member(raw)
					if m and not seen[key(m.name)] then seen[key(m.name)]=true return m end
				end
				if type(p.slots)=="table" then for i=1,q.size do q.slots[i]=get(p.slots[i]) end end
				if type(p.bench)=="table" then for j=1,math.min(#p.bench,100) do local m=get(p.bench[j]); if m then table.insert(q.bench,m) end end end
				plans[#plans+1]=q
			end
		end
	end
	if #plans==0 then plans[1]=P.newPlan(10,"Raid Team 1") end
	local selected=tonumber(db.selected) or 1
	if selected~=math.floor(selected) or not plans[selected] then selected=1 end
	return {plans=plans,selected=selected,version=1}
end
function P.find(p,name)
	local k=key(name)
	for i=1,p.size do local m=p.slots[i]; if m and key(m.name)==k then return i,false end end
	for i,m in ipairs(p.bench) do if key(m.name)==k then return i,true end end
end
function P.place(p,m,dest)
	m=P.member(m)
	if not m then return false,"Enter a character name." end
	if not sizeIndex(p,dest) then return false,"Choose a raid slot first." end
	local old,bench=P.find(p,m.name)
	if old then
		if bench then
			local to=p.slots[dest]
			p.slots[dest]=p.bench[old]
			if to then p.bench[old]=to else table.remove(p.bench,old) end
		else p.slots[old],p.slots[dest]=p.slots[dest],p.slots[old] end
		return true
	end
	if p.slots[dest] then return false,"That slot is occupied. Pick an empty slot." end
	p.slots[dest]=m
	return true
end
function P.bench(p,m)
	m=P.member(m)
	if not m then return false,"Enter a character name." end
	local old,onBench=P.find(p,m.name)
	if onBench then return false,"Already on the bench." end
	if #p.bench>=100 then return false,"The bench is full." end
	if old then m=p.slots[old]; p.slots[old]=nil end
	table.insert(p.bench,m)
	return true
end
function P.edit(p,index,onBench,data)
	local slots=onBench and p.bench or p.slots
	local old=slots[index]
	local m=P.member(data)
	if not old or not m then return false,"Enter a character name." end
	local found,atBench=P.find(p,m.name)
	if found and (found~=index or atBench~=onBench) then return false,"That character is already in this plan." end
	slots[index]=m
	return true
end
function P.resize(p,n)
	if not validSize(n) then return false,"Choose 10, 20, or 40 players." end
	local need=0
	for i=n+1,p.size do if p.slots[i] then need=need+1 end end
	if #p.bench+need>100 then return false,"Free bench space before shrinking this plan." end
	for i=n+1,p.size do if p.slots[i] then table.insert(p.bench,p.slots[i]); p.slots[i]=nil end end
	p.size=n
	return true,need
end
function P.CanOpen()
	return ns.Officers.Am() and ns.Guild() ~= nil and not ns.Compat.InCombat()
end
function P.Bind()
	if not P.CanOpen() or not ns.Store.db then return nil end
	local guild=ns.Guild()
	local root=ns.Store.db
	if type(root.raidPlannerLocal)~="table" then root.raidPlannerLocal={} end
	local previous=root.raidPlannerLocal[guild]
	local cleanDB=P.load(previous)
	cleanDB.imported=type(previous)=="table" and previous.imported==true or false
	root.raidPlannerLocal[guild]=cleanDB
	return cleanDB,guild
end
-- Only a deliberate click copies local plans from the standalone addon.
function P.ImportStandalone(db, source)
	if not P.CanOpen() then return false,"Only officers can import raid plans." end
	if db.imported then return false,"Standalone plans were already copied for this guild." end
	if type(source)~="table" or type(source.plans)~="table" or #source.plans==0 then
		return false,"No standalone plans are loaded. Enable Forgewatch and restart WoW first."
	end
	local entries={}
	for i,raw in ipairs(source.plans) do
		if i>100 then break end
		if type(raw)=="table" then
			local candidate=P.load({plans={raw}}).plans[1]
			if next(candidate.slots) or #candidate.bench>0 or candidate.title~="Raid Team 1" or candidate.size~=10 then
				entries[#entries+1]=candidate
			end
		end
	end
	if #entries==0 then return false,"No saved standalone plans to copy." end
	if #db.plans+#entries>100 then return false,"Free space in the planner before importing." end
	for _,candidate in ipairs(entries) do
		candidate.title=clean("Imported: "..(candidate.title~="" and candidate.title or "Untitled"),55)
		db.plans[#db.plans+1]=candidate
	end
	db.imported=true
	return true,#entries
end
function P.summary(p)
	local result={filled=0,Tank=0,Healer=0,Melee=0,Ranged=0,Unassigned=0}
	for i=1,p.size do local m=p.slots[i]; if m then result.filled=result.filled+1; result[m.role]=result[m.role]+1 end end
	return result
end
function P.export(p)
	local lines={(p.title~="" and p.title or "Raid plan").." ("..p.size.."-player)"}
	local function row(m)
		if not m then return "[Open]" end
		return m.name.." | "..m.class..(m.spec~="" and " / "..m.spec or "").." | "..m.role.." | "..m.status
	end
	for first=1,p.size,5 do
		lines[#lines+1]="Group "..math.floor((first+4)/5)
		for i=first,first+4 do lines[#lines+1]="  "..row(p.slots[i]) end
	end
	lines[#lines+1]="Bench ("..#p.bench..")"
	for _,m in ipairs(p.bench) do lines[#lines+1]="  "..row(m) end
	return table.concat(lines,"\n")
end
