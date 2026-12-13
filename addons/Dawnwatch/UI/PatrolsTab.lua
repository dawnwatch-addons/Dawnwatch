-- Dawnwatch: guild assignments live with the existing rally and field tools.
-- Officer decisions award standing; neither tracking nor this page changes rank.
local ADDON, ns = ...
local Kit, Geo, Patrols = ns.Kit, ns.Geo, ns.Patrols
local C = Kit.C
local page, available, minePage, publishPage, assignmentList, showClosed
local title, details, accept, mapButton, closeAssignment, standingLine, status
local mineTitle, mineBody, reportNote, reportLabel, submitReport, clearAssignment, mineNavigate, manualButton
local manualReport = false
local availableButton, mineButton, publishButton, reviewButton
local fields, objectiveChoice, objectiveInfo = {}, nil, nil
local mode, selected, objectiveId = "available", nil, ""
local objectives = {}
local presetId, starterChoice, kalimdorChoice, confirmed = "", nil, nil, nil
local stopChoice, stopNote, saveStop, stopCampaign
local pointsPreview, mixedCheck, creatureField
local presets = ns.PatrolPresets
local Draw, DrawPublish

local function Officer() return ns.Officers.Am() end
local function Say(ok, why)
    local text = why or (ok and "Saved." or "That action could not be completed.")
    if status then status:SetText(text) end
    ns.Print(text)
end
local function Text(parent, value, x, y, width, height, size, colour)
    local label = Kit.Text(parent, size or 12, colour or "text")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    label:SetWidth(width)
    if height then label:SetHeight(height); label:SetWordWrap(true); label:SetJustifyV("TOP") end
    label:SetText(value or "")
    return label
end
-- The smallest supported page must keep its actions reachable even when an
-- assignment or officer review is long. Read-only text scrolls within its own
-- region; it never runs behind the report field or the bottom action rows.
local function Kind(kind)
    return ({ patrol = "Patrol", pvp = "PvP campaign", overlord = "Dawn Path / Overlord", pve = "Crimson Path / PvE", gold = "Crimson Path / Gold farming" })[kind] or "Assignment"
end
local function Date(at)
    return ns.Compat.DateText("%Y-%m-%d %H:%M", at) or "Date unavailable"
end
local function Site(campaign)
    return {map = campaign.map, x = campaign.x, y = campaign.y, place = campaign.zone}
end
local function ShowMap(campaign)
    if not campaign then return end
    local site = Patrols.Stops(campaign)[1] or Site(campaign)
    local key = "patrol:" .. campaign.id .. (campaign.preset and ":1" or "")
    Geo.Show(site, key, campaign.title)
end
local function Navigate(campaign)
    if not campaign then return end
    local can = ns.Navigation and ns.Navigation.Available()
    if can then
        local ok, why = ns.Navigation.Start(Site(campaign), campaign.title, "patrol:" .. campaign.id)
        Say(ok, why)
        if ok then return end
    end
    ShowMap(campaign)
end
local function Row(row)
    row.title = Text(row, "", 6, 4, 270, 18, 12, "goldHi")
    row.meta = Text(row, "", 6, 23, 270, 30, 10, "dim")
end
local function Fill(row, item)
    local f = item.campaign
    row.title:SetText(f.title)
    row.meta:SetText(Kind(f.kind) .. " | " .. f.zone .. "\n+" .. f.standing .. " standing | levels " .. f.minLevel .. "-" .. f.maxLevel .. (f.active and "" or " | Closed"))
    Kit.Tip(row, f.title, {Kind(f.kind), f.note ~= "" and f.note or "Select for the assignment and its review requirements."})
end
local function DrawAvailable()
    local rows = {}
    for _, campaign in ipairs(ns.Patrols.List(showClosed:Get())) do rows[#rows + 1] = {key = campaign.id, campaign = campaign} end
    assignmentList:SetItems(rows, "No assignments are open.\n\nOfficers can publish Crimson Path, Dawn Path and other field assignments here.")
    if selected then assignmentList:Select(selected) end
    if not assignmentList:Selected() and rows[1] then assignmentList:Select(Patrols.Recommended() or rows[1].key) end
    local row = assignmentList:Selected()
    local f = row and ns.Patrols.Get(row.key)
    selected = f and f.id or nil
    if f then
        title:SetText(f.title)
        local goal = ns.Patrols.Goal(f)
        local lines = {Kind(f.kind) .. " | levels " .. f.minLevel .. "-" .. f.maxLevel,
            Geo.Describe(Site(f), true), goal, "On approval: " .. Patrols.PointText(Patrols.PointSplit(f)),
            "Published by " .. f.author .. " | closes " .. Date(f.expires)}
        local route = presets.byId[f.preset]
        if f.note ~= "" and (not route or f.note ~= route.instructions) then lines[#lines + 1] = f.note end
        if route then
            lines[#lines + 1] = route.instructions
            local suggested = ("Suggested levels %d-%d."):format(route.minLevel, route.maxLevel)
            if route.starter then suggested = suggested .. " Initiates can scout, escort or write the report. Guardsmen can lead with a mentor." end
            lines[#lines + 1] = suggested
            for index, stop in ipairs(Patrols.Stops(f)) do lines[#lines + 1] = index .. ". " .. stop.title end
        end
        if f.kind == "overlord" then lines[#lines + 1] = "Presence at an Overlord objective does not prove a capture. Officers review your contribution." end
        if f.autoKill then
            lines[#lines + 1] = "Start to open the map. Dawnwatch sends the report when it records all required kills."
        end
        details:SetText(table.concat(lines, "\n\n"))
    else
        title:SetText("Patrols & Campaigns")
        details:SetText("No patrols available. An officer can publish one under Publish Patrol.")
    end
    accept:SetOn(f ~= nil and f.active)
    mapButton:SetOn(f ~= nil)
    closeAssignment:SetShown(Officer())
    closeAssignment:SetOn(f ~= nil and f.active and Officer())
end
local function DrawMine()
    local own = ns.Patrols.Mine()
    local standing = ns.Patrols.Standing(ns.Me())
    mineTitle:SetText(own and own.campaign.title or "No active assignment")
    local lines = {Patrols.PointText(standing.crimson, standing.dawn) .. " | " .. standing.pending .. " awaiting review"}
    local unclassified = standing.points - standing.crimson - standing.dawn
    if unclassified > 0 then lines[#lines + 1] = unclassified .. " older points awaiting assignment sync." end
    if own then
        lines[#lines + 1] = Kind(own.campaign.kind) .. " | " .. own.campaign.zone .. " | " .. own.state
        lines[#lines + 1] = ns.Patrols.Goal(own.campaign) .. " | " .. Patrols.PointText(Patrols.PointSplit(own.campaign)) .. " on approval"
        lines[#lines + 1] = own.evidence
        lines[#lines + 1] = ns.Patrols.TrackingStatus()
        if own.campaign.retired and not own.submitted then
            lines[#lines + 1] = "This old route is retired. Clear it and join the PvE preset when published."
        elseif own.state == "denied" then
            lines[#lines + 1] = "The report was denied. Clear this assignment and accept it again to provide new evidence."
        elseif own.state == "submitted" then
            lines[#lines + 1] = "Your report is in Officers > Field Reviews. You can start another patrol while it is reviewed."
        elseif own.campaign.autoKill then
            lines[#lines + 1] = "If WoW did not expose the kills, use Report Manually."
        else
            lines[#lines + 1] = own.campaign.mixed
                and "Describe the completed PvE leg and your contribution to the PvP objective."
                or "If tracking is incomplete, describe what you did below. An officer can review a reported completion."
        end
    else
        lines[#lines + 1] = "Choose an open assignment or ask Dawnwatch to choose one for your level. Completed reports stay on record after you clear an assignment."
    end
    local history = ns.Patrols.History(ns.Me())
    if history[1] then
        local last = history[1]
        lines[#lines + 1] = "Last review: " .. last.title .. " — " .. last.status .. " by " .. last.reviewedBy
            .. (last.note ~= "" and (". " .. last.note) or "")
    end
    local stops = Patrols.Stops(own and own.campaign)
    local options = {}
    if own and own.campaign.id ~= stopCampaign then
        stopCampaign = own.campaign.id
        stopNote:SetText("")
        stopChoice:Set(1)
    end
    for index, stop in ipairs(stops) do
        options[index] = {index, index .. ". " .. stop.title}
        local recorded = own.stopReports and own.stopReports[index]
        if not own.campaign.autoKill then lines[#lines + 1] = options[index][2] .. (recorded and (": " .. recorded) or " (report needed)") end
    end
    stopChoice:SetOptions(options)
    if not options[stopChoice:Get()] and options[1] then stopChoice:Set(1) end
    local automatic = own and own.campaign.autoKill
    local reporting = #options > 0 and not automatic and not own.submitted
    stopChoice:SetShown(reporting)
    stopNote:SetShown(reporting)
    saveStop:SetShown(reporting)
    mineBody:SetText(table.concat(lines, "\n\n"))
    local canReport = own ~= nil and not own.campaign.retired and not own.submitted and own.state ~= "approved"
    local showForm = canReport and (not automatic or manualReport)
    reportLabel:SetShown(showForm)
    reportNote:SetShown(showForm)
    submitReport:SetShown(showForm)
    submitReport:SetOn(showForm)
    manualButton:SetShown(canReport and automatic and not manualReport)
    clearAssignment:SetOn(own ~= nil)
    mineNavigate:SetLabel(automatic and "Show Objective on Map" or (#stops > 0 and "Open selected stop" or "Show destination"))
    mineNavigate:SetOn(own ~= nil)
end
local function SetObjective(id)
    objectiveId = id or ""
    local objective = objectives[objectiveId]
    if objective then
        fields.title:SetText("Patrol: " .. objective.name)
        fields.map:SetText(tostring(objective.map))
        fields.x:SetText(string.format("%.2f", objective.x * 100))
        fields.y:SetText(string.format("%.2f", objective.y * 100))
        fields.zone:SetText(objective.frontName)
    end
    DrawPublish()
end
local function RefreshObjectives()
    local rows, why = {}, "Overlord is not installed or has no readable objectives."
    if ns.Overlord then rows, why = ns.Overlord.Objectives() end
    objectives = {}
    local options = {{"", "Choose an Overlord objective"}}
    for _, item in ipairs(rows) do
        objectives[item.id] = item
        options[#options + 1] = {item.id, item.frontName .. ": " .. item.name}
    end
    objectiveChoice:SetOptions(options)
    if not objectives[objectiveId] then objectiveId = "" end
    objectiveChoice:Set(objectiveId)
    objectiveChoice.reason = why
    DrawPublish()
end
DrawPublish = function()
    if not publishPage then return end
    local isObjective = fields.kind:Get() == "overlord"
    local route = presets.byId[presetId]
    objectiveChoice:SetOn(isObjective and Officer() and not route)
    confirmed:SetShown(route ~= nil)
    creatureField:SetShown(not route and fields.kind:Get() == "pve")
    local kind = fields.kind:Get()
    local editablePoints = not route and kind == "pvp"
    local customMixed = not route and (isObjective or editablePoints)
    mixedCheck:SetShown(customMixed)
    fields.standing:SetShown(editablePoints)
    pointsPreview:SetShown(not editablePoints)
    local rewardLevel = route and route.minLevel or tonumber(fields.minLevel:GetText())
    local validLevel = rewardLevel and rewardLevel >= 1 and rewardLevel <= 60 and rewardLevel % 1 == 0
    local points = validLevel and Patrols.PointsForLevel(rewardLevel)
    if editablePoints then points = tonumber(fields.standing:GetText()) end
    local reward
    if points and points >= 1 and points <= 100 and points % 1 == 0 then
        reward = Patrols.PointText(Patrols.PointSplit({
            kind = kind, preset = presetId, mixed = customMixed and mixedCheck:Get(), standing = points,
        }))
    end
    pointsPreview:SetText(validLevel and tostring(Patrols.PointsForLevel(rewardLevel)) or "?")
    if route then
        local lines = {("%s | suggested levels %d-%d"):format(route.zone, route.minLevel, route.maxLevel),
            reward,
            route.instructions, "Draft pins: confirm in the Forever client before publishing."}
        for index, stop in ipairs(route.stops) do
            local x, y = stop.x * 100, stop.y * 100
            if index == 1 then x, y = tonumber(fields.x:GetText()) or x, tonumber(fields.y:GetText()) or y end
            lines[#lines + 1] = ("%d. %s (%.1f, %.1f)"):format(index, stop.title, x, y)
        end
        if route.starter then
            lines[#lines + 1] = ("Suggested levels %d-%d. Initiates can scout, escort or write the report. Guardsmen can lead with a mentor."):format(route.minLevel, route.maxLevel)
        end
        objectiveInfo:SetText(table.concat(lines, "\n\n"))
        return
    end
    local objective = objectives[objectiveId]
    local description
    if isObjective and objective then
        description = objective.name .. "\n" .. objective.frontName .. " | " .. objective.status
            .. " | " .. (objective.owner or "Owner unconfirmed") .. "\n"
            .. (objective.attackableConfirmed and (objective.attackable and "Attackable in the current Overlord data." or "Not currently attackable in Overlord.") or "Attackability unconfirmed.")
            .. "\nA patrol is a visit; a capture requires officer review."
    else
        description = isObjective and (objectiveChoice.reason or "Choose a current objective from the list.") or "Use your current location, or enter a map ID and map coordinates. X and Y are percentages, from 0 to 100."
    end
    objectiveInfo:SetText((reward and (reward .. " on approval.\n\n") or "") .. description .. "\n\nPatrols: arrival within 100 yards for 15 seconds, when reliable distance data is available.\n\nPvP: client-observed Horde honorable kills in this map. Repeat victims have a 10-minute credit cooldown; instanced kills do not count.\n\nIf automatic evidence is unavailable, members can submit a description for review.\n\nAn officer approves each award. Standing supports promotion reviews and never changes a guild rank by itself.")
end
Draw = function()
    if not page then return end
    if mode == "publish" and not Officer() then mode = "available" end
    available:SetShown(mode == "available")
    minePage:SetShown(mode == "mine")
    publishPage:SetShown(mode == "publish")
    availableButton:SetStyle(mode == "available" and "crimson" or "plain")
    mineButton:SetStyle(mode == "mine" and "crimson" or "plain")
    publishButton:SetStyle(mode == "publish" and "crimson" or "plain")
    publishButton:SetShown(Officer())
    reviewButton:SetShown(Officer())
    local standing = ns.Patrols.Standing(ns.Me())
    standingLine:SetText(("%d Crimson | %d Dawn"):format(standing.crimson, standing.dawn))
    if mode == "available" then DrawAvailable() elseif mode == "mine" then DrawMine() else DrawPublish() end
end

local function BuildAvailable(width, height)
    assignmentList = Kit.List(available, 286, height - 42, 58, Row, Fill)
    Kit.Stretch(assignmentList, available, 0, 0, nil, 42)
    assignmentList.onSelect = function(item) selected = item and item.key or nil; Draw() end
    showClosed = Kit.Check(available, "Show closed assignments", Draw)
    showClosed:SetPoint("BOTTOMLEFT", available, "BOTTOMLEFT", 0, 10)
    local right = Kit.Panel(available, C.panel)
    Kit.Stretch(right, available, 296, 0, 0, 0)
    local inner = width - 320
    title = Text(right, "", 12, 12, inner, 24, 16, "goldHi")
    details = Kit.ReadText(right, 12, 46, 12, 88, 11, "text")
    accept = Kit.Button(right, "Start Patrol", 156, 28, "gold")
    accept:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 12, 48)
    accept:SetScript("OnClick", function()
        local ok, why = ns.Patrols.Accept(selected)
        if ok then mode, manualReport = "mine", false; reportNote:SetText("") end
        Say(ok, why); Draw()
        if ok then ShowMap(Patrols.Get(selected)) end
    end)
    mapButton = Kit.Button(right, "Preview Map", 122, 26, "plain")
    mapButton:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 12, 12)
    mapButton:SetScript("OnClick", function() ShowMap(ns.Patrols.Get(selected)) end)
    closeAssignment = Kit.Button(right, "Close assignment", 156, 26, "plain")
    closeAssignment:SetPoint("LEFT", mapButton, "RIGHT", 8, 0)
    closeAssignment:SetScript("OnClick", function()
        local ok, why = ns.Patrols.Close(selected); Say(ok, why); Draw()
    end)
    Kit.Tip(closeAssignment, "Close assignment", "Stops new acceptance and automatic tracking. Existing reports and earned standing remain on record.")
end
local function BuildMine(width)
    mineTitle = Text(minePage, "", 12, 12, width - 24, 24, 16, "goldHi")
    mineBody = Kit.ReadText(minePage, 12, 46, 12, 136, 11, "text")
    stopChoice = Kit.Choice(minePage, 216, {}, function(index)
        local own = Patrols.Mine()
        stopNote:SetText(own and own.stopReports and own.stopReports[index] or "")
    end)
    stopChoice:SetPoint("BOTTOMLEFT", minePage, "BOTTOMLEFT", 12, 106)
    stopNote = Kit.Edit(minePage, width - 352, 24, "patrol-stop-note", "Describe the completed stop", 100)
    stopNote:SetPoint("LEFT", stopChoice, "RIGHT", 8, 0)
    saveStop = Kit.Button(minePage, "Record stop", 104, 24, "plain")
    saveStop:SetPoint("LEFT", stopNote, "RIGHT", 8, 0)
    saveStop:SetScript("OnClick", function()
        local ok, why = Patrols.SaveStop(stopChoice:Get(), stopNote:GetText())
        Say(ok, why)
    end)
    reportLabel = Text(minePage, "Completion report", 12, 0, width - 24, 18, 12, "gold")
    reportLabel:ClearAllPoints(); reportLabel:SetPoint("BOTTOMLEFT", minePage, "BOTTOMLEFT", 12, 82)
    reportNote = Kit.Edit(minePage, width - 24, 24, "patrol-report-note", "Describe participation for the officer reviewing your report", 280)
    reportNote:SetPoint("BOTTOMLEFT", minePage, "BOTTOMLEFT", 12, 54)
    submitReport = Kit.Button(minePage, "Submit for officer review", 210, 28, "gold")
    submitReport:SetPoint("BOTTOMLEFT", minePage, "BOTTOMLEFT", 12, 12)
    submitReport:SetScript("OnClick", function()
        local ok, why = ns.Patrols.Submit(reportNote:GetText()); Say(ok, why); Draw()
    end)
    manualButton = Kit.Button(minePage, "Report Manually", 210, 28, "plain")
    manualButton:SetAllPoints(submitReport)
    manualButton:SetScript("OnClick", function() manualReport = true; Draw() end)
    mineNavigate = Kit.Button(minePage, "Show destination", 194, 28, "crimson")
    mineNavigate:SetPoint("LEFT", submitReport, "RIGHT", 8, 0)
    mineNavigate:SetScript("OnClick", function()
        local own = Patrols.Mine()
        if not own then return end
        local stops = Patrols.Stops(own.campaign)
        local index = own.campaign.autoKill and 2 or stopChoice:Get()
        local stop = stops[index]
        if stop then
            local key = "patrol:" .. own.campaign.id .. ":" .. index
            Say(true, Geo.ShowReport(stop, Geo.Show(stop, key, stop.title)))
        else
            Navigate(own.campaign)
        end
    end)
    clearAssignment = Kit.Button(minePage, "Clear assignment", 154, 28, "plain")
    clearAssignment:SetPoint("LEFT", mineNavigate, "RIGHT", 8, 0)
    clearAssignment:SetScript("OnClick", function()
        local ok, why = ns.Patrols.Abandon(); reportNote:SetText(""); Say(ok, why); Draw()
    end)
    Kit.Tip(clearAssignment, "Clear active assignment", "Discards local unfinished progress. Submitted reports and awarded standing are kept.")
end
local function Field(parent, key, label, x, y, width, value, max)
    Text(parent, label, x, y, width, 16, 11, "gold")
    local box = Kit.Edit(parent, width, 24, "patrol-" .. key, label, max or 60)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -(y + 18))
    box:SetText(value or "")
    fields[key] = box
    return box
end
local function BuildPublish(width)
    Field(publishPage, "title", "Assignment title", 0, 0, 376, "", 60)
    Text(publishPage, "Assignment type", 0, 44, 376, 16, 11, "gold")
    fields.kind = Kit.Choice(publishPage, 376, {{"patrol", "Patrol / destination visit"}, {"overlord", "Dawn Path / Overlord objective"}, {"pve", "Crimson Path / PvE"}, {"gold", "Crimson Path / Gold farming"}, {"pvp", "PvP campaign / Horde honorable kills"}}, function(kind)
        fields.target:SetText((kind == "pvp" or kind == "gold") and "10" or "1")
        if kind == "pvp" then fields.standing:SetText("25") end
        mixedCheck:Set(false)
        if presetId ~= "" then
            presetId = ""
            starterChoice:Set(""); kalimdorChoice:Set(""); confirmed:Set(false)
        end
        if kind == "overlord" then RefreshObjectives() else DrawPublish() end
    end)
    fields.kind:SetPoint("TOPLEFT", publishPage, "TOPLEFT", 0, -62)
    Text(publishPage, "Overlord objective (optional addon)", 0, 88, 376, 16, 11, "gold")
    objectiveChoice = Kit.Choice(publishPage, 290, {{"", "Choose an Overlord objective"}}, SetObjective)
    objectiveChoice:SetPoint("TOPLEFT", publishPage, "TOPLEFT", 0, -106)
    local refresh = Kit.Button(publishPage, "Refresh", 78, 24, "plain")
    refresh:SetPoint("LEFT", objectiveChoice, "RIGHT", 8, 0)
    refresh:SetScript("OnClick", RefreshObjectives)
    Field(publishPage, "map", "Map ID", 0, 132, 74, "", 6)
    Field(publishPage, "x", "X %", 82, 132, 70, "", 8)
    Field(publishPage, "y", "Y %", 160, 132, 70, "", 8)
    local here = Kit.Button(publishPage, "Use my location", 138, 24, "plain")
    here:SetPoint("TOPLEFT", publishPage, "TOPLEFT", 238, -150)
    here:SetScript("OnClick", function()
        if fields.kind:Get() == "overlord" and presetId == "" then return Say(false, "Choose an Overlord objective to set its destination, or switch to a normal patrol.") end
        local site = Geo.Here()
        if not site then return Say(false, "Your map position is unavailable here.") end
        fields.map:SetText(tostring(site.map)); fields.x:SetText(string.format("%.2f", site.x * 100)); fields.y:SetText(string.format("%.2f", site.y * 100))
        fields.zone:SetText(Geo.MapName(site.map))
        confirmed:Set(false); DrawPublish()
    end)
    Field(publishPage, "zone", "Zone / front name", 0, 176, 376, "", 60)
    Field(publishPage, "target", "Goal count", 0, 220, 64, "1", 3)
    local customPoints = Field(publishPage, "standing", "Points", 72, 220, 64, "25", 3)
    customPoints.dwOnChange = function(_, userInput)
        if userInput then DrawPublish() end
    end
    pointsPreview = Text(publishPage, "", 78, 242, 52, 20, 12, "goldHi")
    local minLevel = Field(publishPage, "minLevel", "Min level", 144, 220, 70, "1", 2)
    minLevel.dwOnChange = function(_, userInput)
        if userInput then DrawPublish() end
    end
    Field(publishPage, "maxLevel", "Max level", 222, 220, 70, "60", 2)
    Field(publishPage, "durationHours", "Hours", 300, 220, 76, "72", 3)
    Field(publishPage, "note", "Instructions for members", 0, 264, 376, "", 240)
    local publish = Kit.Button(publishPage, "Publish assignment", 184, 28, "gold")
    publish:SetPoint("BOTTOMLEFT", publishPage, "BOTTOMLEFT", 0, 8)
    creatureField = Kit.Edit(publishPage, 240, 24, "patrol-creature", "Creature name for automatic kills", 60)
    creatureField:SetPoint("LEFT", publish, "RIGHT", 12, 0)
    Kit.Tip(creatureField, "Optional creature name", "For a custom PvE kill patrol, enter the creature name (or part of it) and set Goal count.")
    mixedCheck = Kit.Check(publishPage, "Includes a PvE leg", DrawPublish)
    mixedCheck:SetPoint("LEFT", publish, "RIGHT", 12, 0)
    Kit.Tip(mixedCheck, "Includes a PvE leg", "Describe the required PvE objective in the orders. The approved reward is split between Crimson and Dawn Points.")
    publish:SetScript("OnClick", function()
        local values = {}
        for key, box in pairs(fields) do if key ~= "kind" then values[key] = box:GetText() end end
        values.kind, values.objectiveId, values.creatureName = fields.kind:Get(), objectiveId, creatureField:GetText()
        values.preset, values.confirmed, values.mixed = presetId, confirmed:Get(), mixedCheck:Get()
        values.x, values.y = (tonumber(values.x) or -100) / 100, (tonumber(values.y) or -100) / 100
        local id, why = ns.Patrols.Create(values)
        if id then selected = id; mode = "available" end
        Say(id ~= nil, why or (id and "Assignment published for guild members.")); Draw()
    end)
    local help = Kit.Panel(publishPage, C.panel)
    Kit.Stretch(help, publishPage, 390, 0, 0, 0)
    Text(help, "Patrol orders", 12, 12, width - 414, 22, 16, "goldHi")
    local starterOptions = {{"", "Starter Patrols"}}
    local kalimdorOptions = {{"", "Kalimdor PvE Patrols"}}
    for _, route in ipairs(presets.list) do
        local options = route.starter and starterOptions or kalimdorOptions
        options[#options + 1] = {route.id, route.title}
    end
    local function Pick(key)
        presetId = key
        confirmed:Set(false)
        mixedCheck:Set(false)
        local route = presets.byId[key]
        starterChoice:Set(route and route.starter and key or "")
        kalimdorChoice:Set(route and not route.starter and key or "")
        if route then
            local rally = route.stops[1]
            fields.title:SetText(route.title)
            fields.kind:Set("pve")
            fields.map:SetText(tostring(rally.map))
            fields.x:SetText(tostring(rally.x * 100)); fields.y:SetText(tostring(rally.y * 100))
            fields.zone:SetText(route.zone)
            fields.target:SetText("1")
            fields.minLevel:SetText("1")
            fields.maxLevel:SetText("60")
            fields.note:SetText(route.instructions)
        end
        DrawPublish()
    end
    starterChoice = Kit.Choice(help, width - 414, starterOptions, Pick)
    starterChoice:SetPoint("TOPLEFT", help, "TOPLEFT", 12, -42)
    kalimdorChoice = Kit.Choice(help, width - 414, kalimdorOptions, Pick)
    kalimdorChoice:SetPoint("TOPLEFT", help, "TOPLEFT", 12, -70)
    confirmed = Kit.Check(help, "Confirmed in Forever", nil)
    confirmed:SetPoint("TOPLEFT", help, "TOPLEFT", 12, -102)
    Kit.Tip(confirmed, "Confirmed in Forever", "Check the rally, creature targets and regroup pin in the client.")
    objectiveInfo = Kit.ReadText(help, 12, 128, 12, 12, 11, "text")
    for _, key in ipairs({"map", "x", "y"}) do
        fields[key].dwOnChange = function(_, userInput)
            if userInput and presetId ~= "" then confirmed:Set(false); DrawPublish() end
        end
    end
end
local function Build(frame)
    page = frame
    local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
    availableButton = Kit.Button(page, "Assignments", 122, 28, "crimson")
    availableButton:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    availableButton:SetScript("OnClick", function() mode = "available"; Draw() end)
    mineButton = Kit.Button(page, "My Patrol", 140, 28, "plain")
    mineButton:SetPoint("LEFT", availableButton, "RIGHT", 8, 0)
    mineButton:SetScript("OnClick", function() mode = "mine"; Draw() end)
    publishButton = Kit.Button(page, "Publish Patrol", 164, 28, "plain")
    publishButton:SetPoint("LEFT", mineButton, "RIGHT", 8, 0)
    publishButton:SetScript("OnClick", function() if Officer() then
            mode = "publish"
            if fields.kind:Get() == "overlord" then RefreshObjectives() end
            Draw()
        end end)
    reviewButton = Kit.Button(page, "Officer reviews", 142, 28, "plain")
    reviewButton:SetPoint("LEFT", publishButton, "RIGHT", 8, 0)
    reviewButton:SetScript("OnClick", function() if Officer() then ns.Hub.Open("fieldreviews") end end)
    standingLine = Text(page, "", width - 186, 0, 186, 32, 10, "gold")
    standingLine:ClearAllPoints(); standingLine:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    standingLine:SetJustifyH("RIGHT")
    available = Kit.Panel(page, C.panel); minePage = Kit.Panel(page, C.panel); publishPage = Kit.Panel(page, C.panel)
    for _, panel in ipairs({available, minePage, publishPage}) do Kit.Stretch(panel, page, 0, 42, 0, 34) end
    BuildAvailable(width, height - 76)
    BuildMine(width)
    BuildPublish(width)
    status = Text(page, "", 0, 0, width, 26, 10, "goldHi")
    status:ClearAllPoints()
    status:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    DrawPublish()
end
ns.Hub.AddTab({key = "patrols", title = "Patrols", section = "rally", order = 2.5,
    build = Build, refresh = Draw,
    about = "Officer-published patrols, Overlord destinations, PvP campaigns, completion reports and guild standing.",
    badge = function() local own = ns.Patrols.Mine(); return own and own.state == "ready" and "!" or nil end})
for _, signal in ipairs({"PATROLS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED", "GUILD_CHANGED"}) do
    ns.Listen(signal, function() ns.Hub.Refresh("patrols") end)
end
ns.Listen("OPEN_PATROL_ASSIGNMENT", function(id)
    selected, mode = id, "available"; ns.Hub.Open("patrols"); Draw()
end)
