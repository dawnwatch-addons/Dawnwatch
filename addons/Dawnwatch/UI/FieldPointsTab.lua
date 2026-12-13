local _, ns = ...
local Kit, Patrols = ns.Kit, ns.Patrols
local standings, ranking, reports, details, reviewNote, approve, deny, selectedReport

local function Row(row)
    row.label = Kit.Text(row, 12, "text")
    row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -9, 0)
end

local function DrawStandings()
    local rows = Patrols.Leaderboard(ranking:Get())
    for _, row in ipairs(rows) do row.key = row.name end
    standings:SetItems(rows, "No approved field points yet.")
end

local function BuildStandings(page)
    local description = Kit.Text(page, 12, "dim")
    description:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -5)
    description:SetText("Rank by")
    ranking = Kit.Choice(page, 170, {{"points", "Total points"}, {"crimson", "Crimson Points"}, {"dawn", "Dawn Points"}}, DrawStandings)
    ranking:SetPoint("LEFT", description, "RIGHT", 10, 0)
    standings = Kit.List(page, ns.Hub.PAGE_WIDTH, 300, 30, Row, function(row, item)
        row.label:SetText(("%d. %s    %s    %d total"):format(
            item.rank, item.name, Patrols.PointText(item.crimson, item.dawn), item.points))
        Kit.Tip(row, item.name, item.points - item.crimson - item.dawn > 0
            and "Some older points are awaiting assignment sync." or "Approved patrol and campaign points.")
    end)
    Kit.Stretch(standings, page, 0, 30, 0, 0)
end

local function ShowReport(item)
    local key = item and item.key
    if key ~= selectedReport then reviewNote:SetText(""); selectedReport = key end
    if not item or not ns.Officers.Am() then
        details:SetText("")
        approve:SetOn(false)
        deny:SetOn(false)
        return
    end
    local assignment = Patrols.Get(item.campaign)
    local lines = {
        item.name .. " | " .. item.title,
        item.standalone and Patrols.PointText(0, item.standing) or (assignment and Patrols.PointText(Patrols.PointSplit(assignment)) or (item.standing .. " total points")),
        item.standalone and ("Overlord objective in " .. item.zone) or (assignment and Patrols.Goal(assignment) or "Waiting for assignment synchronization."),
        assignment and assignment.note or "",
        item.evidence,
        item.note,
    }
    for index, stop in ipairs(Patrols.Stops(assignment)) do
        lines[#lines + 1] = index .. ". " .. stop.title .. ": " .. ((item.stopReports or {})[index] or "Missing report")
    end
    details:SetText(table.concat(lines, "\n\n"))
    approve:SetOn(Patrols.CanReview(item.id, true))
    deny:SetOn(Patrols.CanReview(item.id, false))
end

local function DrawReviews()
    local rows = ns.Officers.Am() and Patrols.Claims(true) or {}
    for _, row in ipairs(rows) do row.key = row.id end
    reports:SetItems(rows, "No field reports awaiting review.")
    ShowReport(reports:Selected())
end

local function Review(approved)
    local item = reports:Selected()
    if not item then return end
    local ok, message = Patrols.Decide(item.id, approved, reviewNote:GetText())
    if ok then reviewNote:SetText("") end
    ns.Print(message)
end

local function BuildReviews(page)
    reports = Kit.List(page, 270, 300, 32, Row, function(row, item)
        row.label:SetText(item.name .. " | " .. item.title)
    end)
    Kit.Stretch(reports, page, 0, 0, nil, 0)
    details = Kit.ReadText(page, 284, 4, 0, 68, 12, "text")
    reviewNote = Kit.Edit(page, 290, 24, "field-review-note", "Officer note", 280)
    reviewNote:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 284, 33)
    approve = Kit.Button(page, "Approve", 106, 25, "crimson")
    approve:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 284, 0)
    approve:SetScript("OnClick", function() Review(true) end)
    deny = Kit.Button(page, "Deny", 106, 25, "plain")
    deny:SetPoint("LEFT", approve, "RIGHT", 8, 0)
    deny:SetScript("OnClick", function() Review(false) end)
    reports.onSelect = ShowReport
end

local function BuildOverlord(page)
    local help = Kit.Text(page, 12, "text")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -4)
    help:SetPoint("TOPRIGHT", page, "TOPRIGHT", -4, -4)
    help:SetHeight(38)
    help:SetWordWrap(true)
    help:SetText(("Report an Overlord objective you completed. An officer can approve it for %d Dawn Points."):format(Patrols.OVERLORD_REPORT_POINTS))
    local zone = Kit.Edit(page, 280, 24, "overlord-report-zone", "Zone name", 36)
    zone:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -50)
    local objective = Kit.Edit(page, 280, 24, "overlord-report-objective", "Overlord objective name", 40)
    objective:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -86)
    local contribution = Kit.Edit(page, ns.Hub.PAGE_WIDTH - 16, 26, "overlord-report-contribution",
        "What did you complete and how did you contribute?", 280)
    Kit.Stretch(contribution, page, 4, 122, 12, nil)
    local submit = Kit.Button(page, "Submit Overlord Report", 174, 26, "gold")
    submit:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -162)
    local status = Kit.Text(page, 12, "goldHi")
    status:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -202)
    status:SetPoint("RIGHT", page, "RIGHT", -12, 0)
    status:SetWordWrap(true)
    submit:SetScript("OnClick", function()
        local ok, message = Patrols.ReportOverlord(zone:GetText(), objective:GetText(), contribution:GetText())
        status:SetText(message)
        if ok then zone:SetText(""); objective:SetText(""); contribution:SetText("") end
    end)
end

ns.Hub.AddTab({ key = "overlordreport", title = "Overlord Reports", section = "rally", order = 2.55,
    about = "Report Overlord objectives you completed to earn Dawn Points after officer review.", build = BuildOverlord })
ns.Hub.AddTab({ key = "leaderboard", title = "Guild Leaderboard", section = "rally", order = 2.6,
    about = "Guild members ranked by approved patrol and campaign points.",
    build = BuildStandings, refresh = DrawStandings })
ns.Hub.AddTab({ key = "fieldreviews", title = "Field Reviews", section = "officers", order = 5,
    about = "Review field reports and approve or deny points.",
    visible = function() return ns.Officers.Am() end, build = BuildReviews, refresh = DrawReviews })
for _, signal in ipairs({ "PATROLS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED", "GUILD_CHANGED" }) do
    ns.Listen(signal, function()
        ns.Hub.Refresh("fieldreviews")
        ns.Hub.Refresh("leaderboard")
    end)
end
