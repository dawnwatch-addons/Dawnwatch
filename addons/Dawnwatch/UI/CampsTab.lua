-- Dawnwatch: the Field Camps tab, and the small report that /dw camp (or the campfire cast) opens.
-- A camp's owner chooses its tier, says what is ready and what is still being built, updates it, packs it up.
local ADDON, ns = ...

local Config, U, Kit, Geo, Store = ns.Config, ns.Util, ns.Kit, ns.Geo, ns.Store
local C = Kit.C

local Report = ns.Part("CampReport")

local page, list, title, lines, showMap, say, rangeNote, reportButton
local window

local function Row(row)
	row.owner = Kit.Text(row, 12, "text")
	row.owner:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.owner:SetWidth(190)
	row.tier = Kit.Text(row, 11, "gold", "RIGHT")
	row.tier:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.tier:SetWidth(130)
	row.where = Kit.Text(row, 10, "dim")
	row.where:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -20)
	row.where:SetWidth(330)
end

local function Fill(row, item)
	local camp, now = item.camp, ns.Now()
	local member = ns.Roster.Get(camp.owner)
	row.owner:SetText(U.ClassText(member and member.class, camp.owner) .. (ns.Camps.IsMine(camp) and "  (yours)" or ""))
	row.tier:SetText(ns.Camps.TierName(camp.tier))
	row.where:SetText(Geo.Describe(ns.Camps.Site(camp)) .. "  -  updated " .. U.Since(now - camp.rev))
end

local function Draw()
	local items = {}
	for _, camp in ipairs(ns.Camps.List()) do items[#items + 1] = { key = camp.id, camp = camp } end
	list:SetItems(items, ns.Guild() and "No camps standing.\n\nLight a campfire, or sit down by one, and it is reported by itself. The button on the right, or /dw camp, reports one by hand." or "You are not in a guild.")
	if not list:Selected() and items[1] then list:Select(items[1].key) end
	local picked = list:Selected()
	local camp = picked and picked.camp
	if camp then
		local now = ns.Now()
		title:SetText(camp.owner .. "'s " .. ns.Camps.TierName(camp.tier))
		local text = { Geo.Describe(ns.Camps.Site(camp), true) }
		if camp.how == "S" then text[#text + 1] = "A fire found burning: " .. camp.owner .. " sat down by it." end
		if camp.auto and ns.Camps.IsMine(camp) then
			text[#text + 1] = Store.Setting("campLeave") and "Reported by itself. It is packed up when you walk away." or "Reported by itself."
		end
		local ready = ns.Camps.ReadyText(camp)
		text[#text + 1] = "Ready: " .. (ready ~= "" and ready or "nothing said")
		text[#text + 1] = "Under construction: " .. (camp.building ~= "" and camp.building or "nothing said")
		text[#text + 1] = "Updated " .. U.Since(now - camp.rev) .. ". Gone in " .. U.Span(camp.rev + Config.CAMP_TTL - now) .. " unless updated."
		local here = Geo.Here()
		if here and here.map == camp.map and Geo.RangeTrusted() then
			local yards = Geo.Yards(here, ns.Camps.Site(camp))
			if yards then text[#text + 1] = string.format("%.0f yards from you.", yards) end
		end
		lines:SetText(table.concat(text, "\n"))
		showMap:Show()
		say:Show()
	else
		title:SetText("Pick a camp")
		lines:SetText("")
		showMap:Hide()
		say:Hide()
	end
	rangeNote:SetText(ns.Camps.RangeNote())
	reportButton:SetLabel(ns.Camps.Mine() and "Update My Camp" or "Report a Camp Here")
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 360, height, 38, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = Draw
	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - 368, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", 368, 0)
	ns.Hub.Grow(list, page, 0, 0, 360, height, false, true)
	ns.Hub.Grow(right, page, 368, 0, width - 368, height, true, true)
	local inner = width - 368 - 20
	title = Kit.Text(right, 16, "goldHi")
	title:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	title:SetWidth(inner)
	lines = Kit.Text(right, 12, "text")
	lines:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -36)
	lines:SetWidth(inner)
	lines:SetHeight(150)
	lines:SetWordWrap(true)
	lines:SetJustifyV("TOP")
	showMap = Kit.Button(right, "Show on Map", 130, 28, "crimson")
	showMap:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -196)
	showMap:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		local site = ns.Camps.Site(picked.camp)
		ns.Print(Geo.ShowReport(site, Geo.Show(site, "camp:" .. picked.camp.id, picked.camp.owner .. "'s camp")))
	end)
	say = Kit.Button(right, "Say in Guild Chat", 150, 28, "plain")
	say:SetPoint("LEFT", showMap, "RIGHT", 8, 0)
	say:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		local how, _, sentence = ns.Chat.Send(ns.Camps.ChatText(picked.camp))
		if how == "sent" then ns.Print("Said in guild chat.") elseif sentence then ns.Print(sentence) end
	end)
	Kit.Tip(say, "Say in guild chat", "One line in guild chat with where this camp is and what is ready, for guildmates without Dawnwatch. Nothing is said without this click.")
	reportButton = Kit.Button(right, "Report a Camp Here", 170, 28, "gold")
	reportButton:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 44)
	reportButton:SetScript("OnClick", function() Report.Open() end)
	rangeNote = Kit.Text(right, 11, "dim")
	rangeNote:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	rangeNote:SetWidth(inner)
	rangeNote:SetHeight(30)
	rangeNote:SetWordWrap(true)
	rangeNote:SetJustifyV("BOTTOM")
end

ns.Hub.AddTab({ key = "camps", title = "Camps", section = "rally", order = 3, build = Build, refresh = Draw, tick = function()
	if list and (ns.Uptime() % 10) < 1 then Draw() end
end, badge = function()
	local count = #ns.Camps.List()
	return count > 0 and tostring(count) or nil
end })
ns.Listen("CAMPS_CHANGED", function() ns.Hub.Refresh("camps") end)

------------------------------------------------------------------------------------------------------------
-- The report

local tier, ready, building, where, send, pack

local function DrawReport()
	if not window or not window:IsShown() then return end
	local mine = ns.Camps.Mine()
	local site = mine and ns.Camps.Site(mine) or Geo.Here()
	window.site = site
	where:SetText(site and Geo.Describe(site, true) or "No map position here: camps are reported in the open world.")
	Kit.Colour(where, site and "goldHi" or "warn")
	send:SetLabel(mine and "Update Camp" or "Report Camp")
	send:SetOn(site ~= nil and ns.Guild() ~= nil)
	pack:SetShown(mine ~= nil)
end

local function BuildReport()
	window = Kit.Window("DawnwatchCamp", 400, 262, "Crimson Field Camp")
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
	window:SetFrameStrata("DIALOG")
	window:SetFrameLevel(70)
	window:SetToplevel(true)
	window:Hide()
	where = Kit.Text(window, 13, "goldHi")
	where:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -40)
	where:SetWidth(376)
	local tierLabel = Kit.Text(window, 12, "text")
	tierLabel:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -70)
	tierLabel:SetText("Tier")
	local options = {}
	for index, name in ipairs(Config.CAMP_TIERS) do options[index] = { index, name } end
	tier = Kit.Choice(window, 180, options)
	tier:SetPoint("LEFT", tierLabel, "RIGHT", 12, 0)
	local readyHead = Kit.Heading(window, "What is ready")
	readyHead:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -100)
	ready = Kit.Edit(window, 376, 22, "camp-ready", "for example: fire, cooking pot, bandages", 60)
	ready:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -116)
	local buildHead = Kit.Heading(window, "Under construction")
	buildHead:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -148)
	building = Kit.Edit(window, 376, 22, "camp-building", "for example: anvil, needs 10 more wood", 60)
	building:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -164)
	local note = Kit.Text(window, 11, "dim")
	note:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -194)
	note:SetWidth(376)
	note:SetText("A camp is gone 30 minutes after its last update.")
	send = Kit.Button(window, "Report Camp", 150, 30, "gold")
	send:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -12, 10)
	send:SetScript("OnClick", function()
		local id, why = ns.Camps.Report({ site = window.site, tier = tier:Get(), ready = ready:GetText(), building = building:GetText() })
		if not id then return ns.Print(why) end
		ns.Print("Your camp is on the guild's map: " .. Geo.Describe(window.site) .. ".")
		window:Hide()
	end)
	pack = Kit.Button(window, "Pack Up", 110, 26, "plain")
	pack:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 12, 12)
	pack:SetScript("OnClick", function()
		local mine = ns.Camps.Mine()
		if mine then
			local ok, why = ns.Camps.PackUp(mine.id)
			ns.Print(ok and "Camp packed up." or why)
		end
		window:Hide()
	end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "DawnwatchCamp") end
end

function Report.Open()
	if not window then BuildReport() end
	local mine = ns.Camps.Mine()
	tier:Set(mine and mine.tier or 1)
	ready:SetText(mine and mine.ready or "")
	building:SetText(mine and mine.building or "")
	window:Show()
	DrawReport()
end

function Report.IsOpen()
	return window ~= nil and window:IsShown()
end

function Report.Login()
	ns.Listen("CAMP_OFFER", function()
		if ns.Guild() and not Report.IsOpen() then Report.Open() end
	end)
	ns.Listen("CAMPS_CHANGED", DrawReport)
end
