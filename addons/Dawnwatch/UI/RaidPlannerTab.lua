local ADDON, ns = ...

local P, U, Kit = ns.RaidPlanner, ns.Util, ns.Kit
local gold={.92,.72,.40}
local soft={.68,.68,.73}
local bright={.97,.91,.82}
local normal={.15,.12,.14}
local edge={.33,.26,.24}
local pink={1,.52,.45}
local labels={DRUID="Druid",HUNTER="Hunter",MAGE="Mage",PALADIN="Paladin",PRIEST="Priest",ROGUE="Rogue",
	SHAMAN="Shaman",WARLOCK="Warlock",WARRIOR="Warrior"}
local colors={Druid={1,.55,.23},Hunter={.67,.82,.45},Mage={.44,.79,.96},Paladin={.96,.59,.73},
	Priest={.93,.93,.93},Rogue={1,.93,.48},Shaman={.39,.63,.98},Warlock={.72,.63,.91},Warrior={.86,.68,.49}}
local function roster()
	local list={}
	for _,member in ipairs(ns.Roster.List({sort="name"})) do
		local class=labels[member.class] or "Unknown"
		local role=ns.Roster.RoleOf(member.name)
		list[#list+1]={name=member.name,rank=member.rank,level=member.level,class=class,online=member.online,
			role=role=="T" and "Tank" or role=="H" and "Healer" or "Unassigned"}
	end
	return list
end
local function point(f,anchor,parent,other,x,y) f:SetPoint(anchor,parent,other,x,y); return f end
local function textAt(parent,label,x,y,width,size)
	local f=Kit.Text(parent,size=="large" and 16 or size=="small" and 11 or 13,"text")
	point(f,"TOPLEFT",parent,"TOPLEFT",x,-y)
	if width then f:SetWidth(width) end
	f:SetJustifyH("LEFT"); f:SetWordWrap(false); f:SetText(label or ""); f:SetTextColor(unpack(bright))
	return f
end
local function box(parent,x,y,w,h,color,border,kind)
	local f=CreateFrame(kind or "Frame",nil,parent)
	f:SetSize(w,h); point(f,"TOPLEFT",parent,"TOPLEFT",x,-y)
	Kit.Fill(f,color or normal)
	Kit.Border(f,border or edge)

	return f
end
local function btn(parent,name,x,y,w,h,click)
	local f=Kit.Button(parent,name,w,h or 24)
	point(f,"TOPLEFT",parent,"TOPLEFT",x,-y)
	if click then f:SetScript("OnClick",click) end
	return f
end
local function input(parent,x,y,w,h,max)
	local f=CreateFrame("EditBox",nil,parent)
	Kit.Fill(f,{.06,.05,.06}); Kit.Border(f,edge)
	Kit.Font(f,Kit.FONT,12,"")
	point(f,"TOPLEFT",parent,"TOPLEFT",x,-y)
	f:SetSize(w,h); f:SetTextInsets(5,5,1,1); f:SetAutoFocus(false); f:SetMaxLetters(max or 80)
	f:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
	return f
end
local W, H = 1080, 565
local window, openWindow
local function BuildWindow()
	local f=CreateFrame("Frame","DawnwatchRaidPlanner",UIParent)
	window=f
	f:SetSize(W,H); f:SetPoint("CENTER"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
	f:SetFrameStrata("HIGH")
	Kit.Fill(f,{.075,.063,.072,.99})
	Kit.Border(f,{.64,.44,.22,1},2)
	f:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames,"DawnwatchRaidPlanner") end
	local header=box(f,1,1,W-2,47,{.24,.087,.098},{.36,.18,.15})
	header:EnableMouse(true); header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart",function() f:StartMoving() end)
	header:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
	textAt(header,"DAWNWATCH",16,9,240,"large"):SetTextColor(unpack(gold))
	textAt(header,"RAID PLANNER  /  GUILD TEAMS",17,30,320,"small"):SetTextColor(unpack(soft))
	local pTitle=textAt(header,"",310,15,665,"large")
	btn(f,"Close",993,10,73,24,function() f:Hide() end)
	local db,plan,rows,slots,groups,benchRows,filtered
	rows,slots,groups,benchRows,filtered={},{},{},{},{}
	local guild,rosterOffset,benchOffset,selected,armed,drag,ignoreClick={},0,0,nil,nil,nil,0
	local render, renderRoster, renderBench, openEditor, showPicker, closePicker, selectPlan
	local popup, menu
	local benchOpen=false
	local notice=textAt(f,"",18,539,1030,"small")
	local function say(msg,bad) notice:SetText(msg or ""); notice:SetTextColor(unpack(bad and pink or gold)) end
	local function mutation(ok,err) if ok then say(""); render() else say(err,true) end end
	local function requestRoster() ns.Roster.Ask() end
	local rosterBox=box(f,14,90,238,438,{.105,.087,.105},edge)
	textAt(rosterBox,"GUILD ROSTER",12,10,151):SetTextColor(unpack(gold))
	btn(rosterBox,"Refresh",155,5,72,22,function()
		requestRoster(); guild=roster(); if render then render() end
	end)
	local search=input(rosterBox,13,34,210,24,64)
	local searchHint=textAt(rosterBox,"Search name / class",17,40,195,"small")
	searchHint:SetTextColor(unpack(soft))
	searchHint:SetAlpha(.62)
	local onlyOnline,onlySixty=false,true
	btn(rosterBox,"Level: 60",10,63,106,24,function(self)
		onlySixty=not onlySixty; self:SetLabel(onlySixty and "Level: 60" or "Level: All"); rosterOffset=0; renderRoster()
	end)
	btn(rosterBox,"Online: Off",121,63,106,24,function(self)
		onlyOnline=not onlyOnline; self:SetLabel(onlyOnline and "Online: On" or "Online: Off"); rosterOffset=0; renderRoster()
	end)
	search:SetScript("OnTextChanged",function(s)
		searchHint:SetShown(s:GetText()==""); rosterOffset=0
		if renderRoster and plan then renderRoster() end
	end)
	search:SetScript("OnEditFocusGained",function() searchHint:Hide() end)
	search:SetScript("OnEditFocusLost",function(s) searchHint:SetShown(s:GetText()=="") end)
	local guildCount=textAt(rosterBox,"",13,91,207,"small")
	guildCount:SetTextColor(unpack(soft))
	local function nameView(m) return (m.name:gsub("%-.*$","")) end
	local function badge(m)
		local meta=m.spec~="" and m.spec or m.class
		if m.role~="Unassigned" then meta=m.role..(m.spec~="" and " / "..m.spec or "") end
		return meta..(m.status~="Planned" and "  /  "..m.status or "")
	end
	local function tip(self,member,secondary)
		if not member then return end
		GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
		GameTooltip:SetText(member.name,1,.86,.6)
		if secondary and secondary~="" then GameTooltip:AddLine(secondary,.83,.82,.8,true) end
		if member.notes and member.notes~="" then GameTooltip:AddLine(member.notes,.87,.84,.78,true) end
		GameTooltip:Show()
	end
	local function makeRow(parent,x,y,w,h)
		local b=box(parent,x,y,w,h,{.143,.113,.126},edge,"Button")
		b:RegisterForClicks("LeftButtonUp","RightButtonUp")
		b:RegisterForDrag("LeftButton")
		b.dwHover = Kit.Fill(b,{.9,.69,.40,.10},"HIGHLIGHT")
		return b
	end
	local ghost=box(f,0,0,225,28,{.31,.12,.14,.99},{.85,.63,.32,1})
	ghost:SetFrameStrata("TOOLTIP")
	local ghostT=textAt(ghost,"",9,7,204,"small"); ghost:Hide()
	ghost:SetScript("OnUpdate",function(self)
		local x,y=ns.Compat.Try(GetCursorPosition)
		if not x or not y then return end
		local s=UIParent:GetEffectiveScale() or 1; self:ClearAllPoints(); self:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x/s+14,y/s-26)
	end)
	local benchToggle
	local function markDrag(m)
		if not m or (popup and popup:IsShown()) or (menu and menu:IsShown()) then return end
		drag=m; ghostT:SetText(nameView(m).."  /  Drag to a slot"); ghost:Show()
	end
	local function endDrag()
		if not drag then return end
		local m=drag; drag=nil; ghost:Hide(); ignoreClick=ns.Uptime()+.18
		if benchToggle and benchToggle:IsMouseOver() then armed=nil; mutation(P.bench(plan,m)); return end
		if not benchOpen then
			for i,b in ipairs(slots) do
				if b:IsVisible() and b:IsMouseOver() then selected=i; armed=nil; mutation(P.place(plan,m,i)); return end
			end
		end
		say("Drop on a raid slot or the Bench button.")
	end
	local visibleRoster=13
	for i=1,visibleRoster do
		local b=makeRow(rosterBox,10,108+(i-1)*23,218,22); rows[i]=b
		b.nameT=textAt(b,"",6,4,126,"small"); b.meta=textAt(b,"",135,4,79,"small")
		b:SetScript("OnDragStart",function(self) markDrag(self.member) end)
		b:SetScript("OnDragStop",endDrag)
		b:SetScript("OnEnter",function(self) local m=self.member; if m then tip(self,m,(m.class or "").."  •  Lv "..tostring(m.level or "?").."  •  "..(m.rank or "").."  •  "..(m.online and "Online" or "Offline")) end end)
		b:SetScript("OnLeave",function() GameTooltip:Hide() end)
		b:SetScript("OnClick",function(self,mouse)
			if not self.member or ns.Uptime()<ignoreClick then return end
			if mouse=="RightButton" then mutation(P.bench(plan,self.member)); return end
			if not benchOpen and selected and not plan.slots[selected] then mutation(P.place(plan,self.member,selected)); return end
			armed=self.member; say("Selected "..nameView(armed)..". Click a raid slot or drag to Bench.")
		end)
	end
	local function scrollRoster(step)
		rosterOffset=math.max(0,math.min(math.max(#filtered-visibleRoster,0),rosterOffset+step))
		renderRoster()
	end
	rosterBox:EnableMouseWheel(true)
	rosterBox:SetScript("OnMouseWheel",function(_,delta) scrollRoster(-delta*3) end)
	for _,b in ipairs(rows) do b:EnableMouseWheel(true); b:SetScript("OnMouseWheel",function(_,delta) scrollRoster(-delta*3) end) end
	btn(rosterBox,"Prev",10,408,64,22,function() scrollRoster(-visibleRoster) end)
	btn(rosterBox,"Next",162,408,64,22,function() scrollRoster(visibleRoster) end)
	local range=textAt(rosterBox,"",81,414,79,"small"); range:SetJustifyH("CENTER")
	renderRoster=function()
		local q=U.Fold(search:GetText())
		filtered={}
		for _,m in ipairs(guild) do
			if (not onlyOnline or m.online) and (not onlySixty or tonumber(m.level)==60) and (q=="" or U.Fold(m.name.." "..m.class):find(q,1,true)) then filtered[#filtered+1]=m end
		end
		rosterOffset=math.min(rosterOffset,math.max(0,#filtered-visibleRoster))
		for i,b in ipairs(rows) do
			local m=filtered[i+rosterOffset]
			b.member=m; b:SetShown(m~=nil)
			if m then
				local idx,onBench=P.find(plan,m.name)
				b.nameT:SetText(nameView(m)); b.nameT:SetTextColor(unpack(colors[m.class] or bright))
				b.meta:SetText((onBench and "Bench") or (idx and ("G"..math.ceil(idx/5))) or (m.online and "Online") or ("Lv "..tostring(m.level or "?")))
				b.meta:SetTextColor(unpack(idx and gold or soft))
			end
		end
		guildCount:SetText(#guild>0 and (#filtered.." shown  /  "..#guild.." guild members") or (not ns.Guild() and "Not in a guild. Use Add Player." or "No guild data yet. Try Refresh."))
		range:SetText(#filtered==0 and "0" or (rosterOffset+1).."-"..math.min(#filtered,rosterOffset+visibleRoster))
	end
	local board=box(f,263,90,803,438,{.095,.078,.093},edge)
	local summary=textAt(board,"",13,12,775); summary:SetTextColor(unpack(gold))
	for i=1,8 do
		local col=(i-1)%4; local row=math.floor((i-1)/4)
		local g=box(board,11+col*197,39+row*170,190,160,{.115,.092,.108},edge); groups[i]=g
		textAt(g,"GROUP "..i,9,8,164,"small"):SetTextColor(unpack(gold))
		for j=1,5 do
			local n=(i-1)*5+j
			local b=makeRow(g,7,26+(j-1)*25,176,24); slots[n]=b
			b.nameT=textAt(b,"",6,5,87,"small"); b.meta=textAt(b,"",95,5,77,"small")
			b:SetScript("OnDragStart",function() markDrag(plan.slots[n]) end)
			b:SetScript("OnDragStop",endDrag)
			b:SetScript("OnEnter",function(self) local m=plan.slots[n]; if m then tip(self,m,m.class.." / "..badge(m)) end end)
			b:SetScript("OnLeave",function() GameTooltip:Hide() end)
			b:SetScript("OnClick",function(_,mouse)
				if ns.Uptime()<ignoreClick then return end
				selected=n
				if mouse=="LeftButton" and armed then local m=armed; armed=nil; mutation(P.place(plan,m,n)); return end
				armed=nil
				if plan.slots[n] or mouse=="RightButton" then openEditor(n,false)
				else say("Slot "..n.." selected. Click a guild member, or use Add Player."); render() end
			end)
		end
	end
	local bench=box(board,9,37,785,342,{.128,.093,.111},edge)
	bench:SetFrameLevel(board:GetFrameLevel()+5)
	textAt(bench,"BENCH  /  RESERVES",12,10,600,"large"):SetTextColor(unpack(gold))
	textAt(bench,"Right-click a name to edit. Click Place, then choose a raid slot.",13,35,740,"small")
	for i=1,10 do
		local b=makeRow(bench,11,54+(i-1)*25,748,24); benchRows[i]=b
		b.nameT=textAt(b,"",7,5,240,"small"); b.meta=textAt(b,"",249,5,370,"small")
		b:SetScript("OnEnter",function(self) local m=plan.bench[self.index or 0]; if m then tip(self,m,badge(m)) end end)
		b:SetScript("OnLeave",function() GameTooltip:Hide() end)
		b:SetScript("OnClick",function(self) if self.index then openEditor(self.index,true) end end)
		b.place=btn(b,"Place",665,1,76,21,function()
			armed=plan.bench[b.index or 0]; if not armed then return end
			benchOpen=false; render(); say("Choose a raid slot for "..nameView(armed)..".")
		end)
	end
	local benchRange=textAt(bench,"",92,316,300,"small")
	local function benchPage(step) benchOffset=math.max(0,math.min(math.max(0,#plan.bench-10),benchOffset+step)); renderBench() end
	btn(bench,"Prev",13,311,68,24,function() benchPage(-10) end)
	btn(bench,"Next",690,311,68,24,function() benchPage(10) end)
	bench:EnableMouseWheel(true); bench:SetScript("OnMouseWheel",function(_,delta) benchPage(-delta*3) end)
	renderBench=function()
		benchOffset=math.min(benchOffset,math.max(0,#plan.bench-10))
		for i,b in ipairs(benchRows) do local j=i+benchOffset; local m=plan.bench[j]
			b.index=m and j or nil; b:SetShown(m~=nil)
			if m then b.nameT:SetText(nameView(m)); b.nameT:SetTextColor(unpack(colors[m.class] or bright)); b.meta:SetText(badge(m)) end
		end
		benchRange:SetText(#plan.bench==0 and "No reserves yet. Drop a guild member on Bench to add one." or (benchOffset+1).."-"..math.min(benchOffset+10,#plan.bench).." of "..#plan.bench)
	end
	benchToggle=btn(board,"Bench",637,395,151,27,function()
		if ns.Uptime()<ignoreClick then return end
		benchOpen=not benchOpen; armed=nil; render()
	end)
	local function firstEmpty() for i=1,plan.size do if not plan.slots[i] then return i end end end
	btn(board,"Add Player",13,395,116,27,function()
		local i=selected and not plan.slots[selected] and selected or firstEmpty()
		if benchOpen then openEditor(nil,true)
		elseif i then selected=i; openEditor(i,false)
		else say("Raid is full. Open Bench to add a reserve.",true) end
	end)
	textAt(board,"Drag to place or swap. Click a filled slot to edit.",143,403,476,"small"):SetTextColor(unpack(soft))
	render=function()
		if not plan then return end
		pTitle:SetText((plan.title~="" and plan.title or "Untitled plan").."  /  "..plan.size.."-player")
		local x=P.summary(plan)
		summary:SetText(string.format("%d/%d FILLED    |    %d TANK    %d HEAL    %d MELEE    %d RANGED    %d UNASSIGNED",x.filled,plan.size,x.Tank,x.Healer,x.Melee,x.Ranged,x.Unassigned))
		for i,g in ipairs(groups) do g:SetShown(i<=plan.size/5 and not benchOpen) end
		for i,b in ipairs(slots) do
			local m=plan.slots[i]
			b.nameT:SetText(m and nameView(m) or "Open slot "..i)
			b.nameT:SetTextColor(unpack(m and (colors[m.class] or bright) or soft))
			b.meta:SetText(m and (m.role~="Unassigned" and m.role or (m.spec~="" and m.spec or "")) or "")
			b.meta:SetTextColor(unpack(m and m.status=="Unavailable" and pink or soft))
			local rim=i==selected and gold or edge; for _,line in ipairs(b.dwEdges) do Kit.Paint(line,rim) end
		end
		bench:SetShown(benchOpen)
		benchToggle:SetLabel(benchOpen and "Back to raid" or ("Bench ("..#plan.bench..")"))
		if benchOpen then renderBench() end
		renderRoster()
	end

	-- Local dropdown: no dependencies on secure Blizzard menu templates.
	closePicker=function() if menu then menu:Hide() end end
	showPicker=function(anchor,choices,onChoose)
		if menu and menu:IsShown() and menu.anchor==anchor then menu:Hide(); return end
		closePicker()
		if not menu then
			menu=box(f,0,0,226,245,{.13,.09,.11},{.69,.48,.24})
			menu:SetFrameStrata("TOOLTIP"); menu:EnableMouse(true); menu:EnableMouseWheel(true)
		end
		menu.anchor=anchor
		menu:ClearAllPoints(); menu:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-3)
		local offset=0
		local limit=math.min(8,#choices)
		local function draw()
			menu:SetHeight(8+limit*23+27)
			for i=1,8 do
				local b=menu[i]
				if not b then b=btn(menu,"",5,4+(i-1)*23,216,22); menu[i]=b end
				local v=choices[i+offset]
				b:SetShown(i<=limit and v~=nil)
				if v then
					b:SetLabel(v.label or v)
					b:SetScript("OnClick",function() menu:Hide(); onChoose(v) end)
				end
			end
			local function scroll(delta)
				offset=math.min(math.max(0,offset+delta),math.max(0,#choices-limit)); draw()
			end
			if not menu.exit then
				menu.exit=btn(menu,"Close list",59,0,108,23,function() menu:Hide() end)
				menu.prev=btn(menu,"Prev",5,0,50,23)
				menu.next=btn(menu,"Next",171,0,50,23)
			end
			local y=-(6+limit*23)
			for _,entry in ipairs({{menu.exit,59},{menu.prev,5},{menu.next,171}}) do
				entry[1]:ClearAllPoints(); point(entry[1],"TOPLEFT",menu,"TOPLEFT",entry[2],y)
			end
			menu.prev:SetShown(#choices>limit); menu.next:SetShown(#choices>limit)
			menu.prev:SetScript("OnClick",function() scroll(-limit) end)
			menu.next:SetScript("OnClick",function() scroll(limit) end)
			menu:SetScript("OnMouseWheel",function(_,delta) scroll(-delta*3) end)
			for i=1,limit do
				menu[i]:EnableMouseWheel(true)
				menu[i]:SetScript("OnMouseWheel",function(_,delta) scroll(-delta*3) end)
			end
		end
		draw(); menu:Show()
	end
	local shield=box(f,0,0,W,H,{0,0,0,.42},{0,0,0,0})
	shield:SetFrameStrata("DIALOG"); shield:EnableMouse(true); shield:Hide()
	local function newPopup(w,h,title)
		local p=box(f,0,0,w,h,{.122,.083,.105,.99},{.72,.50,.26})
		p:ClearAllPoints(); p:SetPoint("CENTER",f,"CENTER",0,0); p:SetFrameStrata("DIALOG"); p:SetFrameLevel(shield:GetFrameLevel()+4); p:EnableMouse(true)
		p.title=textAt(p,title,16,13,w-35,"large"); p.title:SetTextColor(unpack(gold))
		p.error=textAt(p,"",16,h-63,w-32,"small"); p.error:SetTextColor(unpack(pink))
		p:SetScript("OnHide",function() closePicker(); if popup==p then popup=nil; shield:Hide() end end)
		p:Hide()
		return p
	end
	local function pop(p)
		if popup and popup~=p then popup:Hide() end
		closePicker(); popup=p; p.error:SetText(""); shield:Show(); p:Show()
	end
	local editor=newPopup(486,352,"Edit player")
	local name,level,spec,notes
	textAt(editor,"Character (include -Realm if needed)",17,51,275,"small")
	name=input(editor,21,68,290,24,64)
	textAt(editor,"Level (optional)",336,51,125,"small")
	level=input(editor,340,68,119,24,3)
	textAt(editor,"Class",17,108,171,"small")
	local classBtn=btn(editor,"Unknown",16,125,192,24)
	textAt(editor,"Spec (pick or type your own)",224,108,235,"small")
	spec=input(editor,229,125,164,24,40)
	local pickSpec=btn(editor,"Pick",404,125,65,24)
	textAt(editor,"Role",17,165,172,"small")
	local roleBtn=btn(editor,"Unassigned",16,181,192,24)
	textAt(editor,"Attendance",224,165,230,"small")
	local statusBtn=btn(editor,"Planned",224,181,243,24)
	textAt(editor,"Private planning notes (not included in export)",17,219,442,"small")
	notes=input(editor,21,237,438,24,220)
	local eClass,eRole,eStatus,eIndex,eBench
	classBtn:SetScript("OnClick",function()
		showPicker(classBtn,P.classes,function(v)
			if eClass~=v then spec:SetText("") end
			eClass=v; classBtn:SetLabel(v)
		end)
	end)
	roleBtn:SetScript("OnClick",function() showPicker(roleBtn,P.roles,function(v) eRole=v; roleBtn:SetLabel(v) end) end)
	statusBtn:SetScript("OnClick",function() showPicker(statusBtn,P.statuses,function(v) eStatus=v; statusBtn:SetLabel(v) end) end)
	pickSpec:SetScript("OnClick",function()
		local list={{label="Unknown / clear",value=""}}
		for _,v in ipairs(P.specs[eClass] or {}) do list[#list+1]={label=v,value=v} end
		showPicker(pickSpec,list,function(v) spec:SetText(v.value) end)
	end)
	local remove=btn(editor,"Remove",16,310,83,27,function()
		if eBench then table.remove(plan.bench,eIndex) else plan.slots[eIndex]=nil end
		editor:Hide(); render()
	end)
	local benchIt=btn(editor,"Send to bench",103,310,125,27,function()
		local ok,err=P.bench(plan,plan.slots[eIndex])
		if ok then editor:Hide(); render() else editor.error:SetText(err or "") end
	end)
	btn(editor,"Cancel",277,310,83,27,function() editor:Hide() end)
	btn(editor,"Save",366,310,103,27,function()
		local m={name=name:GetText(),class=eClass,level=level:GetText(),spec=spec:GetText(),role=eRole,status=eStatus,notes=notes:GetText()}
		local ok,err
		if not P.member(m) then editor.error:SetText("Enter a character name."); return end
		if level:GetText()~="" and not P.member(m).level then editor.error:SetText("Level must be a whole number from 1 to 100."); return end
		if eIndex and ((eBench and plan.bench[eIndex]) or (not eBench and plan.slots[eIndex])) then ok,err=P.edit(plan,eIndex,eBench,m)
		elseif P.find(plan,P.member(m).name) then ok,err=false,"That character is already in this plan."
		elseif eBench then ok,err=P.bench(plan,m) else ok,err=P.place(plan,m,eIndex) end
		if ok then editor:Hide(); mutation(true) else editor.error:SetText(err or "") end
	end)
	openEditor=function(i,b)
		eIndex,eBench=i,b
		local m=i and (b and plan.bench[i] or not b and plan.slots[i]) or nil
		editor.title:SetText(m and ("Edit  /  "..nameView(m)) or (b and "Add reserve" or ("Add player  /  slot "..i)))
		eClass=m and m.class or "Unknown"; eRole=m and m.role or "Unassigned"; eStatus=m and m.status or "Planned"
		name:SetText(m and m.name or ""); level:SetText(m and tostring(m.level or "") or "")
		spec:SetText(m and m.spec or ""); notes:SetText(m and m.notes or "")
		classBtn:SetLabel(eClass); roleBtn:SetLabel(eRole); statusBtn:SetLabel(eStatus)
		remove:SetShown(m~=nil); benchIt:SetShown(m~=nil and not b)
		pop(editor); if not m then name:SetFocus() end
	end
	local plansBtn, sizeBtn
	selectPlan=function(i)
		db.selected=i; plan=db.plans[i]
		selected,armed,drag,benchOpen,benchOffset=nil,nil,nil,false,0
		ghost:Hide(); sizeBtn:SetLabel(plan.size.." players"); say(""); render()
	end
	plansBtn=btn(f,"Saved plans",14,57,130,25,function(self)
		local choices={}
		for i,p in ipairs(db.plans) do choices[#choices+1]={label=(p.title~="" and p.title or "Untitled").." ("..p.size..")",index=i} end
		showPicker(self,choices,function(v) selectPlan(v.index) end)
	end)
	local function planLabel(p) return p.title~="" and p.title or "Untitled" end
	btn(f,"New",150,57,63,25,function()
		if #db.plans>=100 then say("Delete an unused plan before creating another.",true); return end
		db.plans[#db.plans+1]=P.newPlan(plan.size,"Raid Team "..(#db.plans+1)); selectPlan(#db.plans)
		say("New plan created. Use Rename to give it a raid or team name.")
	end)
	btn(f,"Duplicate",219,57,91,25,function()
		if #db.plans>=100 then say("Delete an unused plan before duplicating.",true); return end
		local copy=P.load({plans={plan}}).plans[1]
		copy.title=P.clean("Copy of "..planLabel(plan),55)
		db.plans[#db.plans+1]=copy; selectPlan(#db.plans); say("Copied the plan, including its reserves.")
	end)
	local rename=newPopup(380,144,"Rename plan")
	local newName=input(rename,25,50,326,25,55)
	btn(rename,"Cancel",178,105,90,26,function() rename:Hide() end)
	local function saveName()
		local v=P.clean(newName:GetText(),55)
		if v=="" then rename.error:SetText("Enter a name."); return end
		plan.title=v; rename:Hide(); render()
	end
	btn(rename,"Save",275,105,88,26,saveName); newName:SetScript("OnEnterPressed",saveName)
	btn(f,"Rename",316,57,82,25,function() newName:SetText(plan.title); pop(rename); newName:SetFocus(); newName:HighlightText() end)
	local del=newPopup(416,140,"Delete this plan?")
	local delText=textAt(del,"",16,52,380,"small")
	btn(del,"Cancel",206,101,90,26,function() del:Hide() end)
	btn(del,"Delete plan",301,101,98,26,function()
		table.remove(db.plans,db.selected)
		if #db.plans==0 then db.plans[1]=P.newPlan(10,"Raid Team 1") end
		del:Hide(); selectPlan(math.min(db.selected,#db.plans))
	end)
	btn(f,"Delete",404,57,69,25,function() delText:SetText("Remove "..planLabel(plan).." and its roster from your saved plans?"); pop(del) end)
	sizeBtn=btn(f,"10 players",486,57,111,25,function(self)
		local choices={{label="10 players",n=10},{label="20 players",n=20},{label="40 players",n=40}}
		showPicker(self,choices,function(v)
			local ok,count=P.resize(plan,v.n)
			if ok then
				if selected and selected>plan.size then selected=nil end
				sizeBtn:SetLabel(plan.size.." players"); render()
				say(count>0 and (count.." overflow player(s) moved to the bench.") or "Raid size updated.")
			else say(count,true) end
		end)
	end)
	local exp=newPopup(710,478,"Export  /  Copy text")
	textAt(exp,"Ctrl+C to copy. Private notes are not included. Nothing is posted.",17,46,674,"small")
	local surround=box(exp,16,66,678,354,{.075,.06,.077},edge)
	local sc=CreateFrame("ScrollFrame",nil,surround)
	sc:SetPoint("TOPLEFT",surround,"TOPLEFT",10,-7); sc:SetPoint("BOTTOMRIGHT",surround,"BOTTOMRIGHT",-28,7)
	local output=CreateFrame("EditBox",nil,sc)
	output:SetMultiLine(true); Kit.Font(output,Kit.FONT,11,""); output:SetAutoFocus(false)
	output:SetWidth(629); sc:SetScrollChild(output)
	sc:EnableMouseWheel(true)
	sc:SetScript("OnMouseWheel",function(self,delta)
		self:SetVerticalScroll(math.max(0,math.min(math.max(0,output:GetHeight()-340),self:GetVerticalScroll()-delta*36)))
	end)
	output:SetScript("OnEscapePressed",function() exp:Hide() end)
	btn(exp,"Select all",16,435,104,27,function() output:SetFocus(); output:HighlightText() end)
	btn(exp,"Close",590,435,104,27,function() exp:Hide() end)
	btn(f,"Copy roster",609,57,110,25,function()
		pop(exp)
		local export=P.export(plan)
		local _,lines=export:gsub("\n","")
		output:SetHeight(math.max(340,(lines+4)*16))
		output:SetText(export); output:SetCursorPosition(0); sc:SetVerticalScroll(0); output:SetFocus(); output:HighlightText()
	end)
	local import=btn(f,"Import Forgewatch",725,57,132,25,function()
		local ok,result=P.ImportStandalone(db,ForgewatchPlannerDB)
		if ok then
			say(result.." standalone plan(s) copied. Originals were not altered.")
		else say(result,true) end
	end)
	textAt(f,"LOCAL ONLY  /  NO INVITES",870,65,193,"small"):SetTextColor(unpack(soft))
	Kit.Tip(import,"Import standalone plans","Your existing DawnWatch plans stay intact. This copies local Forgewatch plans once per guild and does not share or remove the originals.")
	f:SetScript("OnHide",function()
		if popup then popup:Hide() end
		closePicker(); drag=nil; ghost:Hide(); GameTooltip:Hide()
	end)
	f:SetScript("OnShow",function()
		local w,h=UIParent:GetWidth(),UIParent:GetHeight()
		if w>0 and h>0 then f:SetScale(math.min(1,(w-36)/W,(h-36)/H)) end
		guild=roster(); requestRoster(); render()
	end)
	openWindow=function()
		db=P.Bind()
		if not db then return end
		selectPlan(db.selected)
		f:Show()
	end
	ns.Listen("ROSTER_CHANGED",function()
		if not f:IsShown() then return end
		guild=roster(); renderRoster()
	end)
end

function P.Open()
	if not P.CanOpen() then
		ns.Print("Raid Planner is for DawnWatch officers and cannot open in combat.")
		return false
	end
	if not ns.Store.db then return false end
	if window and window:IsShown() then return true end
	if not window then BuildWindow() end
	openWindow()
	return true
end

function P.Close()
	if window and window:IsShown() then window:Hide() end
end
ns.Listen("GUILD_CHANGED",P.Close)
-- OFFICERS_CHANGED comes with every read of the roster (and opening the planner asks for one) : it closes only for someone
-- the roster shows below the officers now. One not in it, or without a rank, is a roster still loading.
ns.Listen("OFFICERS_CHANGED",function()
	local rank=ns.Officers.RankOf(ns.Me() or "")
	if rank and rank<99 and not ns.Officers.Am() then P.Close() end
end)
ns.OnEvent("PLAYER_REGEN_DISABLED",P.Close)

local function BuildTab(page)
	local heading=Kit.Heading(page,"Raid Planner")
	heading:SetPoint("TOPLEFT",page,"TOPLEFT",10,-10)
	local intro=Kit.Text(page,13,"text")
	intro:SetPoint("TOPLEFT",page,"TOPLEFT",10,-48)
	intro:SetWidth(510); intro:SetWordWrap(true)
	intro:SetText("Drag guild members into 10-, 20-, and 40-player teams. Set specs, roles, attendance and reserves. Plans are saved only on this account for this guild, not shared with other officers.")
	local b=Kit.Button(page,"Open Raid Planner",166,29,"gold")
	b:SetPoint("TOPLEFT",page,"TOPLEFT",10,-110)
	b:SetScript("OnClick",P.Open)
end
ns.Hub.AddTab({key="raidplanner",title="Raid Planner",section="officers",order=7,
	visible=function() return ns.Officers.Am() end, build=BuildTab})
