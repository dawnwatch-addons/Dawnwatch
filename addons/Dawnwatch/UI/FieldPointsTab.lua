local _, ns = ...
local Kit, Patrols = ns.Kit, ns.Patrols
local standings, ranking, reports, details, reviewNote, approve, deny, selectedReport, kosView

local function Row(row)
	row.label = Kit.Text(row, 12, "text")
	row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
	row.label:SetPoint("RIGHT", row, "RIGHT", -9, 0)
end

local function DrawStandings()
	-- 0.44.0 : Rank by, Kill on sight shows the kill-on-sight board (UI\KosBoardTab.lua) in the list's place
	local kos = kosView ~= nil and ranking:Get() == "kos"
	standings:SetShown(not kos)
	if kosView then kosView:SetShown(kos) end
	if kos then return ns.KosBoardView.Draw() end
	local rows = Patrols.Leaderboard(ranking:Get())
	for _, row in ipairs(rows) do row.key = row.name end
	standings:SetItems(rows, "No approved Crimson Points or Dawn Points yet.")
end

local function BuildStandings(page)
	local description = Kit.Text(page, 12, "dim")
	description:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -5)
	description:SetText("Rank by")
	-- the board's files are new in 0.44.0 : after a /reload (which loads no new file) they are not there yet
	local options = {{"points", "Total points"}, {"crimson", "Crimson Points"}, {"dawn", "Dawn Points"}}
	-- first, and what the page opens with, since 0.46.0 (the user : "the leaderboard for kos should be the first one that comes up")
	if ns.KosBoardView then table.insert(options, 1, {"kos", "Kill on sight"}) end
	ranking = Kit.Choice(page, 170, options, DrawStandings)
	ranking:SetPoint("LEFT", description, "RIGHT", 10, 0)
	standings = Kit.List(page, ns.Hub.PAGE_WIDTH, 300, 30, Row, function(row, item)
		row.label:SetText(("%d. %s    %s    %d total"):format(
			item.rank, item.name, Patrols.PointText(item.crimson, item.dawn), item.points))
		Kit.Tip(row, item.name, "Crimson Points and Dawn Points approved in the last 90 days.")
	end)
	Kit.Stretch(standings, page, 0, 30, 0, 0)
	kosView = ns.KosBoardView and ns.KosBoardView.Build(page, 30)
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
	help:SetText(("Report a completed Overlord objective for officer review. Earn %d Dawn Points once per objective per UTC day."):format(Patrols.OVERLORD_REPORT_POINTS))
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

ns.Hub.AddTab({ key = "overlordreport", title = "Overlord Reports", section = "rally", order = 7,
	about = "Report Overlord objectives you completed to earn Dawn Points after officer review.", build = BuildOverlord })
ns.Hub.AddTab({ key = "leaderboard", title = "KOS & Points", was = "Guild Leaderboard", wasIn = "0.47.0", section = "hiscores", order = 1,
	about = "Guild members ranked by kills of the enemies on the guild's kill-on-sight lists, or by approved patrol and campaign points.",
	build = BuildStandings, refresh = DrawStandings })
ns.Hub.AddTab({ key = "fieldreviews", title = "Field Reviews", section = "officers", order = 3,
	about = "Review field reports and approve or deny points.",
	visible = function() return ns.Officers.Am() end, build = BuildReviews, refresh = DrawReviews })
ns.Listen("OPEN_KOSBOARD", function()
	ns.Hub.Open("leaderboard")
	if ranking and kosView then
		ranking:Set("kos")
		DrawStandings()
	end
end)
for _, signal in ipairs({ "PATROLS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED", "GUILD_CHANGED" }) do
	ns.Listen(signal, function()
		ns.Hub.Refresh("fieldreviews")
		ns.Hub.Refresh("leaderboard")
	end)
end
