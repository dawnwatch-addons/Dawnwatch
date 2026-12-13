-- Dawnwatch: officer-issued patrols, PvP campaigns and reviewed guild standing.
-- A member's observations are evidence, not an officer decision. Standing is the
-- sum of one approved decision per member/assignment; it never changes a rank.
local ADDON, ns = ...
local U, P, Store, Sheets, Compat = ns.Util, ns.Protocol, ns.Store, ns.Sheets, ns.Compat
local Patrols = ns.Part("Patrols")

Patrols.DEFAULT_PATROL_STANDING = 10
Patrols.DEFAULT_CAMPAIGN_STANDING = 25
Patrols.VISIT_RADIUS = 100
Patrols.VISIT_SECONDS = 15
Patrols.VICTIM_COOLDOWN = 10 * 60
local TYPES = { patrol = true, pvp = true, overlord = true, pve = true, gold = true }
local REPORTED = { pve = true, gold = true }
local PRESETS = ns.PatrolPresets.byId
Patrols.OVERLORD_REPORT_POINTS = 25

-- Reward the route's suggested level or a custom patrol's minimum level.
function Patrols.PointsForLevel(level)
    if level >= 55 then return 30 end
    if level >= 50 then return 25 end
    if level >= 40 then return 20 end
    if level >= 30 then return 15 end
    if level >= 20 then return 10 end
    return 5
end

function Patrols.PointSplit(campaign)
    local total = campaign.standing
    local route = PRESETS[campaign.preset]
    if campaign.mixed or (route and campaign.kind == "overlord") then
        local crimson = math.floor(total / 2)
        return crimson, total - crimson
    end
    if campaign.kind == "overlord" or campaign.kind == "pvp" then return 0, total end
    return total, 0
end

function Patrols.PointText(crimson, dawn)
    return ("%d Crimson Points | %d Dawn Points"):format(crimson, dawn)
end

function Patrols.Stops(campaign)
    local route = campaign and PRESETS[campaign.preset]
    if not route then return {} end
    local stops = U.Copy(route.stops)
    stops[1].map, stops[1].x, stops[1].y = campaign.rallyMap, campaign.rallyX, campaign.rallyY
    if campaign.kind == "overlord" then
        stops[4] = { title = campaign.objectiveName, map = campaign.map, x = campaign.x, y = campaign.y }
    end
    return stops
end

-- Newly published PvE routes can complete from attributed creature kills.
function Patrols.CreatureGoals(campaign)
    if not campaign.autoKill then return nil end
    local route = PRESETS[campaign.preset]
    if route then return route.combat end
    return {{campaign.target, campaign.creatureName, {U.Fold(campaign.creatureName)}}}
end
local function GoalTotal(goals)
    local total = 0
    for _, goal in ipairs(goals) do total = total + goal[1] end
    return total
end
local function CompleteStops(campaign, reports)
    if campaign.autoKill then return true end
    for index in ipairs(Patrols.Stops(campaign)) do
        if not reports or #(reports[index] or "") < 4 then return false end
    end
    return true
end

function Patrols.Goal(f)
    local goals = Patrols.CreatureGoals(f)
    if goals then
        local lines = {}
        for _, goal in ipairs(goals) do lines[#lines + 1] = ("%d × %s"):format(goal[1], goal[2]) end
        return "Defeat " .. table.concat(lines, " and ") .. "."
    end
    if f.preset then return "Complete the numbered route stops and record what happened at each." end
    if f.kind=="gold" then return "Farm "..f.target.." gold and report what you farmed and how much you earned." end
    if f.kind=="pve" then return "Complete "..f.target.." of the PvE objective in the orders and report the result." end
    if f.kind=="pvp" then return "Earn "..f.target.." Horde honorable kills in "..f.zone.."." end
    if f.kind=="overlord" then return "Visit the Overlord objective and report your contribution." end
    return "Visit the destination and remain nearby for 15 seconds."
end
local campaigns, claims, decisions
local localData, boundGuild, activeName
local enemies, creatures, pendingKills, honorCredits = {}, {}, {}, {}
local honorBaseline, honorSource, baselineUnconfirmed, transitionUntil
local visitingSince, transitionToken
local receiveContext

local function Plain(value)
    if Compat.IsSecret and Compat.IsSecret(value) then return nil end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        if not ok or not accessible then return nil end
    end
    return value
end
local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return Plain(a), Plain(b)
end
local function Number(value, low, high)
    return type(value) == "number" and Plain(value) ~= nil and value == value
        and value ~= math.huge and value ~= -math.huge and value >= low and value <= high
end
local function Integer(value, low, high)
    return Number(value, low, high) and value == math.floor(value)
end
local function Officer(name)
    return type(name) == "string" and ns.Roster.Get(name) ~= nil and ns.Officers.IsOfficer(name)
end
local function Member(name)
    return type(name) == "string" and ns.Roster.Get(name) ~= nil
end
local function ValidName(name)
    return type(name) == "string" and name ~= "" and U.Name(name) == name
end
local function SoundId(id)
    return type(id) == "string" and P.ParseId(id) ~= nil
end
-- Standalone reports use the objective and the server day for one credit per member.
local function OverlordReportId(objective, at)
    local day = math.floor(at / 86400) * 86400
    return P.MakeId("Overlord", day, U.TextNumber(objective))
end
local function IsOverlordReport(id)
    local owner, day = P.ParseId(id)
    return owner == "Overlord" and day > 0 and day % 86400 == 0
end
local function Key(name, campaign)
    return P.MakeId(name, 0, U.TextNumber(campaign))
end
Patrols.ClaimId = Key
local function Changed()
    ns.Fire("PATROLS_CHANGED")
    ns.Fire("PINS_CHANGED")
end
local function Copy(value) return U.Copy(value) end

local function EncodeCampaign(f)
    return Sheets.Pack({ {"t",f.title},{"k",f.kind},{"m",f.map},{"x",math.floor(f.x*1000000+.5)},
        {"y",math.floor(f.y*1000000+.5)},{"z",f.zone},{"q",f.target},{"s",f.standing},
        {"l",f.minLevel},{"h",f.maxLevel},{"a",f.created},{"e",f.expires},{"b",f.author},
        {"n",f.note},{"o",f.objectiveId},{"c",f.closedAt or 0},{"preset",f.preset},{"objective",f.objectiveName},{"mixed",f.mixed and 1 or nil},{"auto",f.autoKill and 1 or nil},{"creature",f.creatureName},
        {"rm",f.rallyMap},{"rx",f.rallyX and math.floor(f.rallyX*1000000+.5)},{"ry",f.rallyY and math.floor(f.rallyY*1000000+.5)} })
end
local function DecodeCampaign(text)
    local r = Sheets.Unpack(text)
    local f = { title=Sheets.Text(r.t,60),kind=Sheets.Text(r.k,10),zone=Sheets.Text(r.z,60),
        author=Sheets.Text(r.b,40),note=Sheets.Text(r.n,240),objectiveId=Sheets.Text(r.o,80) }
    f.map,f.x,f.y = Sheets.Num(r.m,1,999999),Sheets.Num(r.x,0,1000000),Sheets.Num(r.y,0,1000000)
    f.target,f.standing = Sheets.Num(r.q,1,100),Sheets.Num(r.s,1,100)
    f.minLevel,f.maxLevel = Sheets.Num(r.l,1,60),Sheets.Num(r.h,1,60)
    f.created,f.expires = Sheets.Num(r.a,1,ns.Now()+240),Sheets.Num(r.e,1,ns.Now()+31*86400)
    f.closedAt = Sheets.Num(r.c,0,ns.Now()+240,0)
    if f.title=="" or not TYPES[f.kind] or not ValidName(f.author) or not f.map or not f.x or not f.y
        or not f.target or not f.standing or not f.minLevel or not f.maxLevel or f.minLevel>f.maxLevel
        or not f.created or not f.expires or f.expires<=f.created or f.expires-f.created>30*86400
        or (f.closedAt~=0 and f.closedAt<f.created) then return nil end
    if f.kind~="pvp" and not REPORTED[f.kind] and f.target~=1 then return nil end
    if f.kind=="overlord" and f.objectiveId=="" then return nil end
    if r.mixed then
        if Sheets.Num(r.mixed,1,1) ~= 1 or (f.kind~="overlord" and f.kind~="pvp") or f.note=="" then return nil end
        f.mixed = true
    end
    f.x,f.y=f.x/1000000,f.y/1000000
    local key = Sheets.Text(r.preset, 24)
    if key ~= "" then
        local route = PRESETS[key]
        if not route or (f.kind ~= "pve" and (route.starter or f.kind ~= "overlord")) then return nil end
        local map, x, y = Sheets.Num(r.rm,1,999999), Sheets.Num(r.rx,0,1000000), Sheets.Num(r.ry,0,1000000)
        if map~=route.map or not x or not y or (x==0 and y==0) then return nil end
        f.preset, f.rallyMap, f.rallyX, f.rallyY = key, map, x/1000000, y/1000000
        f.objectiveName = Sheets.Text(r.objective, 100)
        if f.kind == "overlord" and f.objectiveName == "" then return nil end
    end
    if r.auto then
        if f.kind~="pve" or Sheets.Num(r.auto,1,1)~=1 then return nil end
        f.autoKill, f.creatureName = true, Sheets.Text(r.creature, 60)
        if not f.preset and f.creatureName=="" then return nil end
        if GoalTotal(Patrols.CreatureGoals(f))~=f.target then return nil end
    end
    return f
end
local function EncodeClaim(f)
    return Sheets.Pack({ {"n",f.name},{"c",f.campaign},{"t",f.title},{"k",f.kind},{"m",f.map},
        {"z",f.zone},{"p",f.progress},{"q",f.target},{"s",f.standing},{"a",f.startedAt},{"b",f.submittedAt},
        {"v",f.verified and 1 or 0},{"e",f.evidence},{"r",f.note},{"i",f.objectiveId or ""},{"stops",f.stopReports} })
end
local function DecodeClaim(text)
    local r=Sheets.Unpack(text)
    local f={name=Sheets.Text(r.n,40),campaign=Sheets.Text(r.c,72),title=Sheets.Text(r.t,60),
        kind=Sheets.Text(r.k,10),zone=Sheets.Text(r.z,60),evidence=Sheets.Text(r.e,280),note=Sheets.Text(r.r,280),
        objectiveId=Sheets.Text(r.i,80)}
    f.map,f.progress,f.target,f.standing=Sheets.Num(r.m,1,999999),Sheets.Num(r.p,0,100),Sheets.Num(r.q,1,100),Sheets.Num(r.s,1,100)
    f.startedAt,f.submittedAt=Sheets.Num(r.a,1,ns.Now()+240),Sheets.Num(r.b,1,ns.Now()+240)
    local verified=Sheets.Num(r.v,0,1)
    if not ValidName(f.name) or not SoundId(f.campaign) or not TYPES[f.kind] or f.title==""
        or not f.progress or not f.target or f.progress>f.target or not f.standing or not f.startedAt
        or not f.submittedAt or f.submittedAt<f.startedAt or verified==nil then return nil end
    if IsOverlordReport(f.campaign) then
        if f.kind~="overlord" or f.zone=="" or f.objectiveId~=U.Fold(f.zone).."/"..U.Fold(f.title)
            or #f.note<8 or verified~=0
            or f.progress~=0 or f.target~=1 or f.standing~=Patrols.OVERLORD_REPORT_POINTS
            or f.campaign~=OverlordReportId(f.objectiveId,f.startedAt) then return nil end
    elseif not f.map then return nil end
    local notes = Sheets.List(r.stops, 4, 100)
    f.stopReports = {}
    for index = 1, math.min(4, #notes) do f.stopReports[index] = U.Clean(notes[index], 100) end
    f.verified=verified==1
    if f.verified and f.progress<f.target then return nil end
    return f
end
local function EncodeDecision(f)
    return Sheets.Pack({ {"n",f.name},{"c",f.campaign},{"r",f.claimRev},{"t",f.title},{"s",f.status},
        {"p",f.standing},{"b",f.reviewedBy},{"a",f.reviewedAt},{"d",f.note},{"cp",f.crimson},{"dp",f.dawn} })
end
local function DecodeDecision(text)
    local r=Sheets.Unpack(text)
    local f={name=Sheets.Text(r.n,40),campaign=Sheets.Text(r.c,72),title=Sheets.Text(r.t,60),
        status=Sheets.Text(r.s,10),reviewedBy=Sheets.Text(r.b,40),note=Sheets.Text(r.d,280)}
    f.claimRev,f.standing,f.reviewedAt=Sheets.Num(r.r,1,ns.Now()+240),Sheets.Num(r.p,0,100),Sheets.Num(r.a,1,ns.Now()+240)
    if not ValidName(f.name) or not ValidName(f.reviewedBy) or f.name==f.reviewedBy or not SoundId(f.campaign)
        or f.title=="" or (f.status~="approved" and f.status~="denied") or not f.claimRev or not f.standing or not f.reviewedAt then return nil end
    if (f.status=="denied" and f.standing~=0) or (f.status=="approved" and f.standing<1) then return nil end
    if r.cp or r.dp then
        f.crimson, f.dawn = Sheets.Num(r.cp,0,100), Sheets.Num(r.dp,0,100)
        if not f.crimson or not f.dawn or f.crimson + f.dawn ~= f.standing then return nil end
    end
    return f
end

local function CampaignWriter(name,held,f,id)
    if not Officer(name) or not f then return false end
    if id then
        local author,at=P.ParseId(id)
        if author~=f.author or at~=f.created then return false end
        if held and (f.author~=held.fields.author or f.created~=held.fields.created) then return false end
    end
    return true
end
local function ClaimWriter(name,held,f,id)
    if not Member(name) or not f or not Member(f.name) or not id or id~=Key(f.name,f.campaign) then return false end
    if held and (held.fields.name~=f.name or held.fields.campaign~=f.campaign) then return false end
    return name==f.name or Officer(name)
end
local function DecisionWriter(name,held,f,id)
    if not Officer(name) or not f or not id or id~=Key(f.name,f.campaign) or name==f.name then return false end
    if held and (held.fields.name~=f.name or held.fields.campaign~=f.campaign) then return false end
    return true
end

campaigns=Sheets.New({name="patrol_campaigns",kind="PC",scope="p",editor=CampaignWriter,
    encode=EncodeCampaign,decode=DecodeCampaign,keep=90*86400})
claims=Sheets.New({name="patrol_claims",kind="PG",scope="g",editor=ClaimWriter,
    encode=EncodeClaim,decode=DecodeClaim,keep=90*86400})
decisions=Sheets.New({name="patrol_decisions",kind="FV",scope="d",editor=DecisionWriter,
    encode=EncodeDecision,decode=DecodeDecision,keep=90*86400})
Patrols.campaigns,Patrols.claims,Patrols.decisions=campaigns,claims,decisions

-- Sheets checks editor authority against the held revision. This second check
-- checks the incoming body too, so a member cannot change another claim's owner
-- or assignment by replacing their own already-authorized sheet.
local function Harden(book,check)
    local decode,receive=book.def.decode,book.Receive
    book.def.decode=function(text)
        local f=decode(text)
        local ctx=receiveContext
        if f and ctx and ctx.book==book and not check(f,ctx.id,ctx.sender,book.sheets[ctx.id]) then return nil end
        return f
    end
    function book:Receive(data,sender)
        if ns.Guild()~=boundGuild or not Member(sender) or type(data)~="table" or not SoundId(data.id) then return end
        -- No player may erase awards, claims, or assignments through a tombstone.
        if data.status~="O" then return end
        local previous=receiveContext
        receiveContext={book=self,id=data.id,sender=sender}
        local ok=pcall(receive,self,data,sender)
        receiveContext=previous
        if not ok then self.rejected["malformed patrol record"]=(self.rejected["malformed patrol record"] or 0)+1 end
    end
end
Harden(campaigns,function(f,id,sender,held)
    if not CampaignWriter(sender,held,f,id) then return false end
    if held and held.status=="O" then
        local previous,nextFields=Copy(held.fields),Copy(f)
        previous.closedAt,nextFields.closedAt=0,0
        if EncodeCampaign(previous)~=EncodeCampaign(nextFields) then return false end
        if (held.fields.closedAt or 0)>0 and f.closedAt~=held.fields.closedAt then return false end
    end
    return true
end)
Harden(claims,function(f,id,sender,held)
    if not ClaimWriter(sender,held,f,id) then return false end
    local decision=decisions:Get(id)
    if decision and decision.fields.status=="approved" and held and EncodeClaim(f)~=EncodeClaim(held.fields) then return false end
    if held and f.submittedAt<held.fields.submittedAt then return false end
    return true
end)
Harden(decisions,function(f,id,sender,held)
    if not DecisionWriter(sender,held,f,id) then return false end
    if held and held.fields.status=="approved" and EncodeDecision(f)~=EncodeDecision(held.fields) then return false end
    if IsOverlordReport(f.campaign) and f.status=="approved" then
        return f.standing==Patrols.OVERLORD_REPORT_POINTS and f.crimson==0 and f.dawn==f.standing
    end
    local campaign=campaigns:Get(f.campaign)
    if campaign and f.status=="approved" then
        if f.standing~=campaign.fields.standing then return false end
        local crimson, dawn = Patrols.PointSplit(campaign.fields)
        if f.crimson and (f.crimson~=crimson or f.dawn~=dawn) then return false end
    end
    return true
end)

-- Unlike generic 30-sheet sync, every retained record is eventually offered by
-- an eligible writer. Generation tokens stop a paced sync on a guild change.
for _,book in ipairs({campaigns,claims,decisions}) do
    function book:Answer(data)
        local count,_,hash=self:Digest()
        if count==data.count and hash==data.hash or self.answering or not ns.Me() then return end
        local now=ns.Uptime()
        if self.answeredAt and now-self.answeredAt<ns.Config.SYNC_REPLY_FLOOR then return end
        self.answeredAt,self.answering=now,true
        local guild,token,ids=ns.Guild(),{},{}
        self.answerToken=token
        for id,sheet in pairs(self.sheets) do
            if sheet.status=="O" and self.def.editor(ns.Me(),sheet,sheet.fields,id) then ids[#ids+1]=id end
        end
        table.sort(ids)
        local index=0
        local function Next()
            if self.answerToken~=token then return end
            if ns.Guild()~=guild then self.answering=false;return end
            index=index+1
            local id=ids[index]
            if not id then self.answering=false;return end
            local sheet=self:Get(id)
            if sheet and self.def.editor(ns.Me(),sheet,sheet.fields,id) then self:Announce(sheet,3) end
            ns.After(6,Next)
        end
        ns.After(ns.Random(1,6),Next)
    end
end

function Patrols.Get(id)
    local sheet=campaigns:Get(id)
    if not sheet then return nil end
    local f=Copy(sheet.fields)
    f.id,f.rev=id,sheet.rev
    f.retired=f.preset ~= nil and f.kind == "overlord"
    f.active=not f.retired and (f.closedAt or 0)==0 and ns.Now()<f.expires
    return f
end
function Patrols.List(includeClosed)
    local out={}
    for _,sheet in ipairs(campaigns:List()) do
        local f=Patrols.Get(sheet.id)
        if includeClosed or f.active then out[#out+1]=f end
    end
    table.sort(out,function(a,b) if a.active~=b.active then return a.active end if a.created~=b.created then return a.created>b.created end return a.id<b.id end)
    return out
end
function Patrols.Create(values)
    if not Officer(ns.Me()) then return nil,"Only a guild officer can publish an assignment." end
    if type(values)~="table" then return nil,"Describe the assignment first." end
    local route = PRESETS[values.preset]
    if values.preset and values.preset ~= "" and not route then return nil,"Choose a known route preset." end
    if route and values.confirmed ~= true then return nil,"Confirm the draft pins and creature targets in Forever before publishing." end
    local kind = route and "pve" or values.kind or "patrol"
    if not TYPES[kind] then return nil,"Choose a valid assignment type." end
    local f={title=U.Clean(values.title or "",60),kind=kind,map=tonumber(values.map),x=tonumber(values.x),y=tonumber(values.y),
        zone=U.Clean(values.zone or "",60),target=tonumber(values.target) or 1,standing=kind=="pvp" and (tonumber(values.standing) or 25) or nil,
        minLevel=tonumber(values.minLevel) or 1,maxLevel=tonumber(values.maxLevel) or 60,created=ns.Now(),author=ns.Me(),
        note=U.Clean(values.note or "",240),objectiveId=U.Clean(values.objectiveId or "",80),closedAt=0}
    if not route and values.mixed == true and (kind=="overlord" or kind=="pvp") then
        if f.note=="" then return nil,"Describe the required PvE leg in the patrol orders." end
        f.mixed = true
    end
    if route then
        if f.map~=route.map or not ns.Geo.Valid(f.map,f.x,f.y) or (f.x==0 and f.y==0) then return nil,"Set a rally point on the preset zone map." end
        f.preset, f.rallyMap, f.rallyX, f.rallyY = route.id, f.map, f.x, f.y
        f.zone, f.target, f.objectiveId = route.zone, 1, ""
        if f.title=="" then f.title=route.title end
        if f.note=="" then f.note=route.instructions end
    end
    if kind=="overlord" then
        local objective = ns.Overlord.Get(f.objectiveId)
        if not objective then return nil,"That Overlord objective is unavailable. You can report participation separately." end
        f.objectiveId, f.objectiveName = objective.id, objective.name
        f.map,f.x,f.y=objective.map,objective.x,objective.y
        f.zone=objective.frontName or f.zone
        if f.title=="" then f.title=U.Clean("Patrol: "..objective.name,60) end
    end
    if kind=="pve" then
        f.creatureName = U.Clean(values.creatureName or "",60)
        f.autoKill = route ~= nil or f.creatureName ~= ""
        if route then f.target = GoalTotal(route.combat) end
        if f.autoKill and f.note=="" then f.note = Patrols.Goal(f) end
    end
    if kind~="pvp" and not REPORTED[kind] then f.target=1 end
    if REPORTED[kind] and f.note=="" then return nil,"Describe the farming route or PvE objective in the orders." end
    local hours=tonumber(values.durationHours) or 72
    if not Number(hours,1,720) then return nil,"An assignment lasts from 1 to 720 hours." end
    f.expires=f.created+math.floor(hours*3600)
    if not ns.Geo.Valid(f.map,f.x,f.y) or (f.x==0 and f.y==0) then return nil,"Choose a valid map and destination." end
    if f.zone=="" then f.zone=U.Clean(ns.Geo.MapName(f.map),60) end
    if kind~="pvp" then f.standing=Patrols.PointsForLevel(route and route.minLevel or f.minLevel) end
    if not Integer(f.target,1,100) or not Integer(f.standing,1,100) or not Integer(f.minLevel,1,60)
        or not Integer(f.maxLevel,f.minLevel,60) or f.title=="" then return nil,"Use a title, levels 1-60, a goal of 1-100 and standing of 1-100." end
    if #campaigns:List()>=1000 then return nil,"The assignment archive is full. Ask the addon maintainer to archive it before publishing more." end
    local id,why=campaigns:Write(nil,f)
    if id then Changed() end
    return id,why
end
function Patrols.Close(id)
    local f=Patrols.Get(id)
    if not f or not Officer(ns.Me()) then return false,"Only an officer can close an assignment." end
    if f.closedAt>0 then return false,"That assignment is already closed." end
    f.closedAt=ns.Now()
    local written,why=campaigns:Write(id,f)
    return written~=nil,why or "Assignment closed; submitted reviews remain available."
end

local function Work()
    if ns.Guild()~=boundGuild or not localData or not activeName then return nil end
    return localData[activeName]
end
function Patrols.SaveStop(index, note)
    local work = Work()
    local campaign = work and Patrols.Get(work.campaign)
    local stop = Patrols.Stops(campaign)[index]
    if not stop or work.submitted then return false,"Join a route before recording its stops." end
    note = U.Clean(note or "", 100)
    if #note < 4 then return false,"Describe what the group completed at this stop." end
    work.stopReports = work.stopReports or {}
    work.stopReports[index] = note
    Changed()
    return true,"Recorded: " .. stop.title
end

local function DecisionFor(id,claimRev)
    local sheet=decisions:Get(id)
    if not sheet then return nil end
    if sheet.fields.status=="approved" or sheet.fields.claimRev>=claimRev then return sheet.fields end
    return nil
end
function Patrols.Mine()
    local work=Work()
    if not work then return nil end
    local f=Patrols.Get(work.campaign)
    if not f then return nil end
    local out=Copy(work)
    out.id,out.campaignId,out.campaign,out.target=f.id,f.id,f,f.target
    local claim=claims:Get(Key(ns.Me(),f.id))
    local decision=claim and DecisionFor(claim.id,claim.rev)
    out.state=decision and decision.status or (work.submitted and "submitted" or (not f.active and "expired" or (work.progress>=f.target and "ready" or "active")))
    out.evidence=work.evidence or "No automatic evidence recorded yet."
    return out
end
local function Outdoors()
    if Compat.InInstance and Compat.InInstance() then return false end
    local inside=Try(IsInInstance)
    return inside~=true
end
local function HonorCounter()
    local source=type(GetPVPLifetimeStats)=="function" and "lifetime" or "session"
    local value=Try(source=="lifetime" and GetPVPLifetimeStats or GetPVPSessionStats)
    if not Integer(value,0,1000000000) then return nil end
    return value,source
end
local function ResetEvidence(transition)
    enemies,creatures,pendingKills,honorCredits={}, {}, {}, {}
    visitingSince=nil
    honorBaseline,honorSource=HonorCounter()
    baselineUnconfirmed=true
    transitionUntil=transition and ns.Uptime()+120 or nil
    transitionToken={}
    local token,guild=transitionToken,ns.Guild()
    if transition then
        for _,delay in ipairs({1,3}) do ns.After(delay,function()
            if transitionToken~=token or ns.Guild()~=guild then return end
            local value,source=HonorCounter()
            if value~=nil then honorBaseline,honorSource=value,source end
        end) end
    end
end
function Patrols.Accept(id)
    local member=ns.Roster.Get(ns.Me() or "")
    local f=Patrols.Get(id)
    if not member or not localData then return false,"Wait for your guild roster to load." end
    if not f or not f.active then return false,"That assignment is no longer open." end
    if member.level<f.minLevel or member.level>f.maxLevel then return false,"This assignment is for levels "..f.minLevel.."-"..f.maxLevel.."." end
    local old=decisions:Get(Key(member.name,id))
    if old and old.fields.status=="approved" then return false,"You already earned this assignment's standing." end
    local reported=claims:Get(Key(member.name,id))
    if reported and not DecisionFor(reported.id,reported.rev) then return false,"This assignment already has a report waiting for officer review." end
    local work=Work()
    if work and work.campaign~=id and not work.submitted then return false,"Finish or abandon your active assignment first." end
    if work and work.campaign==id and not work.submitted then return true,"This is already your active assignment." end
    localData[activeName]={campaign=id,progress=0,startedAt=ns.Now(),victims={},evidence="No automatic evidence recorded yet."}
    ResetEvidence(false)
    Changed()
    return true,f.autoKill and "Patrol started. Dawnwatch sends the report when it can verify the required kills." or "Patrol started. Submit a report when you finish."
end
function Patrols.Recommended()
    local own=ns.Roster.Get(ns.Me() or "")
    if not own then return nil end
    local here=ns.Geo.Here()
    local choices={}
    for _,f in ipairs(Patrols.List()) do
        local decision=decisions:Get(Key(own.name,f.id))
        local claim=claims:Get(Key(own.name,f.id))
        local pending=claim and not DecisionFor(claim.id,claim.rev)
        if own.level>=f.minLevel and own.level<=f.maxLevel and not pending and not (decision and decision.fields.status=="approved") then
            choices[#choices+1]=f
        end
    end
    table.sort(choices,function(a,b)
        if here and (a.map==here.map)~=(b.map==here.map) then return a.map==here.map end
        if (a.autoKill==true)~=(b.autoKill==true) then return a.autoKill==true end
        if a.created~=b.created then return a.created>b.created end
        return a.id<b.id
    end)
    return choices[1] and choices[1].id
end
function Patrols.Abandon()
    if not Work() then return false,"You have no active assignment." end
    localData[activeName]=nil
    ResetEvidence(false)
    Changed()
    return true,"Active assignment cleared. Any submitted officer review remains on record."
end

local function Tracking(kind)
    local work=Work()
    local f=work and Patrols.Get(work.campaign)
    if not f or not f.active or work.submitted or (kind and f.kind~=kind) or not Outdoors() then return nil end
    local here=ns.Geo.Here()
    if not here or here.map~=f.map then return nil end
    return work,f,here
end
function Patrols.CheckVisit()
    local work,f,here=Tracking()
    if not work or f.kind=="pvp" or REPORTED[f.kind] or work.progress>=f.target then visitingSince=nil;return false end
    if not (ns.Geo.RangeTrusted and ns.Geo.RangeTrusted()) then visitingSince=nil;return false end
    local yards=ns.Geo.Yards(here,f)
    -- Zero is a valid measured distance: standing exactly at the destination.
    if not Number(yards,0,Patrols.VISIT_RADIUS) then visitingSince=nil;return false end
    visitingSince=visitingSince or ns.Uptime()
    if ns.Uptime()-visitingSince<Patrols.VISIT_SECONDS then return false end
    work.progress,work.completedAt=1,ns.Now()
    work.evidence=f.kind=="overlord" and "Arrival observed at the Overlord objective for 15 seconds. Capture or participation still needs officer review."
        or "Arrival observed within 100 yards for 15 seconds."
    Changed()
    return true
end

local function CreatureGuid(guid)
    return type(guid)=="string" and #guid<=128 and guid:match("^Creature%-") ~= nil
end

function Patrols.ObserveUnit(unit)
    if type(unit)~="string" then return end
    local work,f=Tracking()
    if not work then return end
    if f.autoKill then
        local guid,name=Try(UnitGUID,unit),Try(UnitName,unit)
        if CreatureGuid(guid) and type(name)=="string" and Try(UnitCanAttack,"player",unit)==true then
            creatures[guid]={name=U.Fold(name),at=ns.Uptime()}
        end
        return
    end
    if f.kind~="pvp" then return end
    if Try(UnitExists,unit)~=true or Try(UnitIsPlayer,unit)~=true or Try(UnitCanAttack,"player",unit)~=true then return end
    if Try(UnitFactionGroup,unit)~="Horde" or Try(UnitFactionGroup,"player")~="Alliance" then return end
    local guid=Try(UnitGUID,unit)
    local name=Compat.FullName and Try(Compat.FullName,unit) or Try(UnitName,unit)
    if type(guid)~="string" or guid:sub(1,7)~="Player-" or type(name)~="string" then return end
    name=U.Name(name)
    if not name or Member(name) then return end
    local level=Try(UnitLevel,unit)
    if not Integer(level,1,100) then return end
    local here=ns.Geo.Here()
    enemies[guid]={name=name,map=here.map,at=ns.Uptime(),level=level}
end
local function GroupSource(guid)
    if type(guid)~="string" then return false end
    if guid==Try(UnitGUID,"player") or guid==Try(UnitGUID,"pet") then return true end
    for n=1,4 do if guid==Try(UnitGUID,"party"..n) or guid==Try(UnitGUID,"partypet"..n) then return true end end
    for n=1,40 do if guid==Try(UnitGUID,"raid"..n) or guid==Try(UnitGUID,"raidpet"..n) then return true end end
    return false
end
local function PairKills()
    local work,f=Tracking("pvp")
    if not work or Try(UnitFactionGroup,"player")~="Alliance" then return end
    local now=ns.Uptime()
    for index=#pendingKills,1,-1 do if now-pendingKills[index].at>5 then table.remove(pendingKills,index) end end
    for index=#honorCredits,1,-1 do if now-honorCredits[index].at>5 or honorCredits[index].count<=0 then table.remove(honorCredits,index) end end
    local changed=false
    while #pendingKills>0 and #honorCredits>0 do
        local kill=table.remove(pendingKills,1)
        local credit=honorCredits[1]
        credit.count=credit.count-1
        if credit.count<=0 then table.remove(honorCredits,1) end
        local last=work.victims[kill.guid]
        if work.progress<f.target and (not last or ns.Now()-last>=Patrols.VICTIM_COOLDOWN) then
            work.victims[kill.guid]=ns.Now()
            work.progress=work.progress+1
            work.evidence="Client observed "..work.progress.." Horde honorable kill"..(work.progress==1 and "" or "s").." in "..f.zone.."; paired official honor credit with a readable opposing-player identity."
            if work.progress>=f.target then work.completedAt=ns.Now() end
            changed=true
        end
    end
    if changed then Changed() end
end
local function CreatureCounts(work, goals)
    local counts,total={},0
    for _,index in pairs(work.creatureKills or {}) do
        local goal=goals[index]
        if goal and (counts[index] or 0)<goal[1] then
            counts[index]=(counts[index] or 0)+1
            total=total+1
        end
    end
    return counts,total
end
local function SubmitCreaturePatrol(work, campaign)
    if work.submitted or work.progress<campaign.target or ns.Now()>campaign.expires+7*86400 then return end
    local now=ns.Uptime()
    if work.retryAfter and now<work.retryAfter then return end
    work.retryAfter=now+10
    Patrols.Submit("")
end
local function RecordCreatureKill(work, campaign, guid, here)
    if not CreatureGuid(guid) or work.progress>=campaign.target then return end
    local stop=Patrols.Stops(campaign)[2] or campaign
    -- Use the same objective pin shown on the map. Allow either approach on
    -- forked routes, and fall back to the zone when no reliable range exists.
    local radius=(campaign.preset=="everstill" or campaign.preset=="centaur") and 1400 or 800
    if ns.Geo.RangeTrusted() then
        local range=ns.Geo.Yards(here,stop)
        if range and range>radius then return end
    end
    work.creatureKills=work.creatureKills or {}
    if work.creatureKills[guid] then return end
    Patrols.ObserveUnit("target")
    local observed=creatures[guid]
    local name=observed and ns.Uptime()-observed.at<=60 and observed.name
    local npc=tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local goals=Patrols.CreatureGoals(campaign)
    local counts,total=CreatureCounts(work,goals)
    for index,goal in ipairs(goals) do
        local matches=npc and goal[4] and goal[4][npc]
        for _,word in ipairs(goal[3]) do
            if name and name:find(word,1,true) then matches=true; break end
        end
        if matches and (counts[index] or 0)<goal[1] then
            work.creatureKills[guid]=index
            work.progress=total+1
            counts[index]=(counts[index] or 0)+1
            local lines={}
            for i,item in ipairs(goals) do lines[i]=("%s %d/%d"):format(item[2],counts[i] or 0,item[1]) end
            work.evidence="Client-observed party kills: "..table.concat(lines,", ").."."
            if work.progress>=campaign.target then
                work.completedAt=ns.Now()
                SubmitCreaturePatrol(work,campaign)
            end
            Changed()
            return
        end
    end
end

function Patrols.OnPartyKill(sourceGUID,destGUID)
    sourceGUID,destGUID=Plain(sourceGUID),Plain(destGUID)
    local work,f,here=Tracking()
    if not work or type(destGUID)~="string" or not GroupSource(sourceGUID) then return end
    if f.autoKill then RecordCreatureKill(work,f,destGUID,here); return end
    if f.kind~="pvp" then return end
    Patrols.ObserveUnit("target")
    local enemy=enemies[destGUID]
    if not enemy or enemy.map~=f.map or ns.Uptime()-enemy.at>60 then return end
    -- A timer can be delayed by a loading screen or a slow client. Expire old
    -- evidence before deduplicating, rather than relying on the periodic tick.
    for index=#pendingKills,1,-1 do
        if ns.Uptime()-pendingKills[index].at>5 then table.remove(pendingKills,index) end
    end
    for _,pending in ipairs(pendingKills) do if pending.guid==destGUID then return end end
    local last=work.victims[destGUID]
    if last and ns.Now()-last<Patrols.VICTIM_COOLDOWN then return end
    if #pendingKills>=100 then return end
    pendingKills[#pendingKills+1]={guid=destGUID,name=enemy.name,at=ns.Uptime()}
    PairKills()
end
function Patrols.OnHonorChanged()
    local current,source=HonorCounter()
    if current==nil then return end
    local previous,oldSource=honorBaseline,honorSource
    if source=="lifetime" and source==oldSource and previous and current<previous then return end
    honorBaseline,honorSource=current,source
    local transition=transitionUntil and ns.Uptime()<transitionUntil
    if transitionUntil and not transition then transitionUntil=nil end
    if previous==nil or source~=oldSource then
        baselineUnconfirmed=true
        pendingKills,honorCredits={},{}
        return
    end
    local delta=current-previous
    if delta<=0 then return end
    -- Do not import history after login/reload, counter-source changes or an
    -- instance/zone transition. These ambiguous credits can be reviewed manually.
    if transition or (baselineUnconfirmed and delta>1) or (source=="lifetime" and previous==0 and delta>1) then
        baselineUnconfirmed,transitionUntil=false,nil
        pendingKills,honorCredits={},{}
        return
    end
    baselineUnconfirmed=false
    local work=Tracking("pvp")
    if not work or Try(UnitFactionGroup,"player")~="Alliance" then return end
    honorCredits[#honorCredits+1]={count=math.min(delta,100),at=ns.Uptime()}
    PairKills()
end

function Patrols.Submit(note)
    local work=Work()
    local f=work and Patrols.Get(work.campaign)
    if not work or not f or not Member(ns.Me()) then return false,"Accept an assignment before submitting a report." end
    if work.submitted then return false,"Your report is already waiting for officer review." end
    if f.retired then return false,"This older route was retired. Clear it and join the PvE version." end
    if ns.Now()>f.expires+7*86400 then return false,"This assignment's report window has expired." end
    note=U.Clean(note or "",280)
    if not CompleteStops(f, work.stopReports) then return false,"Record the outcome at each required stop before submitting." end
    if f.preset and not f.autoKill and note == "" then note = "See the stop reports." end
    if f.mixed and #note<8 then return false,"Describe the completed PvE leg and your contribution to the PvP objective." end
    local verified=work.progress>=f.target and (f.autoKill or (f.kind~="overlord" and not REPORTED[f.kind]))
    if f.autoKill and not verified and #note<8 then return false,"Describe the completed objective so an officer can review it." end
    if not verified and #note<8 then return false,"Add a note for officer review when automatic evidence is incomplete." end
    local id=Key(ns.Me(),f.id)
    local decision=decisions:Get(id)
    if decision and decision.fields.status=="approved" then return false,"Standing was already awarded for this assignment." end
    local fields={name=ns.Me(),campaign=f.id,title=f.title,kind=f.kind,map=f.map,zone=f.zone,
        progress=work.progress,target=f.target,standing=f.standing,startedAt=work.startedAt,submittedAt=ns.Now(),
        verified=verified,evidence=work.evidence or "No automatic evidence recorded.",note=note,objectiveId=f.objectiveId,stopReports=work.stopReports}
    local written,why=claims:Write(id,fields)
    if not written then return false,why end
    work.submitted=true
    Changed()
    return true,"Report sent for officer review. Standing is awarded once an officer approves it."
end
function Patrols.ReportOverlord(zone, objective, contribution)
    local name, now = ns.Me(), ns.Now()
    if not ns.Guild() or not Member(name) then return false,"Wait for your guild roster to load." end
    zone, objective = U.Clean(zone or "", 36), U.Clean(objective or "", 40)
    contribution = U.Clean(contribution or "",280)
    if zone == "" or objective == "" or #contribution < 8 then
        return false,"Enter the zone, the Overlord objective name and what you completed."
    end
    local objectiveId = U.Fold(zone) .. "/" .. U.Fold(objective)
    local campaign = OverlordReportId(objectiveId, now)
    local id = Key(name, campaign)
    local decision, prior = decisions:Get(id), claims:Get(id)
    if decision and decision.fields.status == "approved" then return false,"You already earned points for this objective today." end
    if prior and not DecisionFor(id, prior.rev) then return false,"That objective is already awaiting review." end
    local written, why = claims:Write(id, {name=name,campaign=campaign,title=objective,kind="overlord",zone=zone,
        progress=0,target=1,standing=Patrols.OVERLORD_REPORT_POINTS,startedAt=now,submittedAt=now,verified=false,
        evidence="Member-reported Overlord participation.",note=contribution,objectiveId=objectiveId})
    if not written then return false,why end
    Changed()
    return true,"Overlord objective sent for officer review."
end

function Patrols.Claims(openOnly)
    local out={}
    for _,sheet in ipairs(claims:List()) do
        local f=Copy(sheet.fields)
        local decision=DecisionFor(sheet.id,sheet.rev)
        f.id,f.rev,f.status=sheet.id,sheet.rev,decision and decision.status or "pending"
        f.standalone=IsOverlordReport(f.campaign)
        f.reviewedBy,f.reviewedAt,f.reviewNote=decision and decision.reviewedBy,decision and decision.reviewedAt,decision and decision.note
        if not openOnly or not decision then out[#out+1]=f end
    end
    table.sort(out,function(a,b) if a.submittedAt~=b.submittedAt then return a.submittedAt>b.submittedAt end return a.id<b.id end)
    return out
end
local function Reviewable(id,approve)
    if not Officer(ns.Me()) then return nil,"Only a guild officer can review a completion report." end
    local claim=claims:Get(id)
    if not claim then return nil,"That report is no longer available." end
    if claim.fields.name==ns.Me() then return nil,"Another officer must review your own report." end
    local old=decisions:Get(id)
    if old and old.fields.status=="approved" then return nil,"This assignment's standing was already awarded." end
    local f=Patrols.Get(claim.fields.campaign)
    -- Officers must be able to dismiss an invalid/stale report too. Approval is
    -- the action that requires the current member and complete matching policy.
    if not approve then return claim,nil,f end
    if not Member(claim.fields.name) then return nil,"That guild member is no longer available." end
    if IsOverlordReport(claim.fields.campaign) then
        return claim,nil,{id=claim.fields.campaign,title=claim.fields.title,kind="overlord",standing=Patrols.OVERLORD_REPORT_POINTS}
    end
    if not f then return nil,"Wait for the assignment to synchronize before reviewing its report." end
    local report=claim.fields
    if report.startedAt<f.created or report.startedAt>=f.expires or report.submittedAt>f.expires+7*86400
        or (f.closedAt>0 and report.startedAt>=f.closedAt) or report.target~=f.target or report.standing~=f.standing
        or report.map~=f.map or report.kind~=f.kind or report.objectiveId~=f.objectiveId
        or ((f.mixed or (f.autoKill and not report.verified)) and #report.note<8) or not CompleteStops(f, report.stopReports) then return nil,"The report does not match this assignment. Ask the member to submit a valid report." end
    return claim,nil,f
end
function Patrols.CanReview(id,approve)
    local claim,why=Reviewable(id,approve==true)
    return claim~=nil,why
end
function Patrols.NeedsReviewCount()
    return #Patrols.Claims(true)
end
function Patrols.Decide(id,approve,note)
    approve=approve==true
    local claim,why,f=Reviewable(id,approve)
    if not claim then return false,why end
    local report=claim.fields
    local fields={name=report.name,campaign=f and f.id or report.campaign,claimRev=claim.rev,title=f and f.title or report.title,status=approve and "approved" or "denied",
        standing=approve and f.standing or 0,reviewedBy=ns.Me(),reviewedAt=ns.Now(),note=U.Clean(note or "",280)}
    if approve then fields.crimson, fields.dawn = Patrols.PointSplit(f) end
    local written,why=decisions:Write(id,fields)
    if not written then return false,why end
    Changed()
    return true,approve and ("Approved: " .. Patrols.PointText(fields.crimson, fields.dawn) .. " awarded to " .. report.name .. ".") or "Report denied; no standing awarded."
end
local function AddAward(out, award)
    local crimson, dawn = award.crimson, award.dawn
    if crimson == nil then
        local campaign = Patrols.Get(award.campaign)
        if campaign then crimson, dawn = Patrols.PointSplit(campaign) end
    end
    out.points = out.points + award.standing
    out.crimson = out.crimson + (crimson or 0)
    out.dawn = out.dawn + (dawn or 0)
end

function Patrols.Standing(name)
    local out={name=name,points=0,crimson=0,dawn=0,completed=0,pending=0,lastAt=0}
    for _,sheet in ipairs(decisions:List()) do
        local f=sheet.fields
        if f.name==name and f.status=="approved" and sheet.id==Key(f.name,f.campaign) then
            AddAward(out, f)
            out.completed=out.completed+1
            out.lastAt=math.max(out.lastAt,f.reviewedAt)
        end
    end
    for _,claim in ipairs(Patrols.Claims(true)) do if claim.name==name then out.pending=out.pending+1 end end
    return out
end
-- Count distinct approved Overlord objectives for Dawn Rider, including older Overlord patrols.
function Patrols.PromotionCredit(name)
    local distinct, qualifying, starter = {}, 0, 0
    for _, sheet in ipairs(decisions:List()) do
        local award = sheet.fields
        if award.name == name and award.status == "approved" and sheet.id == Key(award.name, award.campaign) then
            local campaign = Patrols.Get(award.campaign)
            local route = campaign and PRESETS[campaign.preset]
            local claim = claims:Get(sheet.id)
            if claim and claim.rev == award.claimRev then
                local objective
                if IsOverlordReport(award.campaign) then
                    objective = claim.fields.objectiveId
                elseif campaign and campaign.kind == "overlord" and campaign.objectiveId ~= ""
                    and claim.fields.objectiveId == campaign.objectiveId and CompleteStops(campaign, claim.fields.stopReports) then
                    objective = campaign.objectiveId
                elseif route and route.starter and CompleteStops(campaign, claim.fields.stopReports) then
                    starter = starter + 1
                end
                if objective and not distinct[objective] then
                    distinct[objective], qualifying = true, qualifying + 1
                end
            end
        end
    end
    return qualifying, starter
end

function Patrols.Leaderboard(category)
    local rankBy = (category == "crimson" or category == "dawn") and category or "points"
    local totals, rows = {}, {}
    for _, sheet in ipairs(decisions:List()) do
        local award = sheet.fields
        if award.status == "approved" and sheet.id == Key(award.name, award.campaign) and Member(award.name) then
            local row = totals[award.name]
            if not row then
                row = { name = award.name, points = 0, crimson = 0, dawn = 0 }
                totals[award.name] = row
                rows[#rows + 1] = row
            end
            AddAward(row, award)
        end
    end
    table.sort(rows, function(a,b)
        if a[rankBy] ~= b[rankBy] then return a[rankBy] > b[rankBy] end
        return a.name < b.name
    end)
    local rank
    for index, row in ipairs(rows) do
        if index == 1 or row[rankBy] ~= rows[index - 1][rankBy] then rank = index end
        row.rank = rank
    end
    return rows
end

function Patrols.History(name)
    local out={}
    for _,sheet in ipairs(decisions:List()) do
        if sheet.fields.name==name then local f=Copy(sheet.fields);f.id=sheet.id;out[#out+1]=f end
    end
    table.sort(out,function(a,b) if a.reviewedAt~=b.reviewedAt then return a.reviewedAt>b.reviewedAt end return a.id<b.id end)
    return out
end
function Patrols.TrackingStatus()
    if not Work() then return "No active assignment." end
    local mine=Patrols.Mine()
    if not mine then return "Waiting for the assignment to synchronize." end
    if mine.campaign.autoKill then
        return ("Kills recorded: %d/%d. The report is sent automatically when complete."):format(mine.progress,mine.target)
    end
    if REPORTED[mine.campaign.kind] then return Patrols.Goal(mine.campaign) end
    if mine.campaign.kind=="pvp" then
        local counter=HonorCounter()
        if counter==nil then return "Honor data unavailable. Submit a report for officer review." end
        return "Counts world Horde players only when official honor credit and readable victim evidence agree."
    end
    if not (ns.Geo.RangeTrusted and ns.Geo.RangeTrusted()) then return "Distance cannot be verified. Submit a report for officer review." end
    return "Remain within 100 yards of the destination for 15 seconds, then submit your report."
end

ns.Pins.Source("patrol-route", function()
    local own = Patrols.Mine()
    if not own or not own.campaign.active or own.submitted then return {} end
    local pins, seen = {}, {}
    for index, stop in ipairs(Patrols.Stops(own.campaign)) do
        local location = ("%d:%.6f:%.6f"):format(stop.map, stop.x, stop.y)
        local pin = seen[location]
        if pin then
            pin.label = pin.label .. "/" .. index
            pin.lines[#pin.lines + 1] = index .. ". " .. stop.title
        else
            pin = { key = "patrol:" .. own.campaign.id .. ":" .. index, map = stop.map, x = stop.x, y = stop.y,
                kind = "site", label = tostring(index), title = own.campaign.title, lines = {index .. ". " .. stop.title},
                onClick = function(clicked) ns.Geo.Show(clicked, clicked.key, clicked.title) end }
            pins[#pins + 1], seen[location] = pin, pin
        end
        if index == 2 then pin.lines[#pin.lines + 1] = PRESETS[own.campaign.preset].instructions end
    end
    return pins
end)

function Patrols.Ready()
    local function Bind()
        boundGuild,activeName=ns.Guild(),ns.Me()
        localData=boundGuild and activeName and Store.GuildPart("patrol_local") or nil
        if localData then
            local work=localData[activeName]
            if type(work)~="table" or not SoundId(work.campaign) or not Integer(work.progress,0,100)
                or not Integer(work.startedAt,1,ns.Now()+240) then localData[activeName]=nil
            else
                local victims,kept={},0
                for guid,at in pairs(type(work.victims)=="table" and work.victims or {}) do
                    if kept<100 and type(guid)=="string" and guid:sub(1,7)=="Player-" and #guid<=128
                        and Integer(at,math.max(1,ns.Now()-Patrols.VICTIM_COOLDOWN),ns.Now()+240) then
                        victims[guid],kept=at,kept+1
                    end
                end
                work.victims=victims
                if type(work.creatureKills)=="table" then
                    local kills,count={},0
                    for guid,index in pairs(work.creatureKills) do
                        if count<100 and CreatureGuid(guid) and Integer(index,1,4) then
                            kills[guid],count=index,count+1
                        end
                    end
                    work.creatureKills=kills
                else work.creatureKills=nil end
                work.retryAfter=nil
                work.submitted=work.submitted==true
                work.evidence=type(work.evidence)=="string" and U.Clean(work.evidence,280) or "No automatic evidence recorded yet."
            end
        end
        for _,book in ipairs({campaigns,claims,decisions}) do book.answering,book.answerToken=nil,nil end
        ResetEvidence(false)
        Changed()
    end
    Bind()
    ns.Listen("GUILD_CHANGED",Bind)
    for _,signal in ipairs({"PATROL_CAMPAIGNS_CHANGED","PATROL_CLAIMS_CHANGED","PATROL_DECISIONS_CHANGED"}) do ns.Listen(signal,Changed) end
    ns.OnEvent("PLAYER_PVP_KILLS_CHANGED",Patrols.OnHonorChanged)
    ns.OnEvent("PARTY_KILL",Patrols.OnPartyKill)
    ns.OnEvent("PLAYER_TARGET_CHANGED",function() Patrols.ObserveUnit("target") end)
    ns.OnEvent("UPDATE_MOUSEOVER_UNIT",function() Patrols.ObserveUnit("mouseover") end)
    ns.OnEvent("NAME_PLATE_UNIT_ADDED",Patrols.ObserveUnit)
    ns.OnEvent("PLAYER_ENTERING_WORLD",function() ResetEvidence(true) end)
    ns.OnEvent("ZONE_CHANGED_NEW_AREA",function() ResetEvidence(true) end)
    ns.Every(2,function()
        Patrols.CheckVisit()
        Patrols.ObserveUnit("target")
        local now=ns.Uptime()
        for guid,enemy in pairs(enemies) do if now-enemy.at>60 then enemies[guid]=nil end end
        for guid,creature in pairs(creatures) do if now-creature.at>60 then creatures[guid]=nil end end
        local work=Work()
        local campaign=work and Patrols.Get(work.campaign)
        if campaign and campaign.autoKill and not work.submitted then SubmitCreaturePatrol(work,campaign) end
        PairKills()
    end)
end
