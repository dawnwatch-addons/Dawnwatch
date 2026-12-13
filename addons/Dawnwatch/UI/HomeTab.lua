-- Dawnwatch: the Home tab, the page the hub opens on. The guild at a glance : the message of the day, who
-- is online, calls and camps that are live, the newest posts, and a box to find a crafter. Everything on it
-- leads somewhere with one click ; nothing on it is new data, it only gathers what the other tabs hold.
local ADDON, ns = ...

local Config, U, Kit, Geo, Compat = ns.Config, ns.Util, ns.Kit, ns.Geo, ns.Compat
local C = Kit.C

local page, guildName, counts, motd, about, linkBox, linkLabel, live, posts, online, find, status

local function LiveRow(row)
	row.badge = Kit.Text(row, 10, "good")
	row.badge:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.badge:SetWidth(150)
	row.age = Kit.Text(row, 10, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
	row.age:SetWidth(80)
	row.title = Kit.Text(row, 12, "text")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
	row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -19) -- as wide as the row : wider in a bigger window
end

local function LiveFill(row, item)
	row.badge:SetText(item.badge)
	Kit.Colour(row.badge, item.colour)
	row.age:SetText(item.age)
	row.title:SetText(item.title)
end

local function OnlineRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.where = Kit.Text(row, 10, "dim", "RIGHT")
	row.where:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.where:SetWidth(104)
	row.name:SetPoint("RIGHT", row.where, "LEFT", -6, 0)
end

local function OnlineFill(row, item)
	local member = item.member
	row.name:SetText(U.ClassText(member.class, member.name))
	row.where:SetText(member.zone ~= "" and member.zone or ((member.level > 0 and (member.level .. " ") or "") .. (U.ClassName(member.class) or "")))
end

local function Draw()
	local now = ns.Now()
	guildName:SetText(ns.Guild() or "No guild")
	local total, here = ns.Roster.Counts()
	counts:SetText(ns.Guild() and (here .. " online of " .. total) or "not in a guild")
	local profile = ns.Officers.Profile()
	-- a guild's own motto when its officers wrote one ; the guild Dawnwatch was made for has one to begin with
	local motto = profile.motto and profile.motto ~= "" and profile.motto or (ns.Guild() == Config.GUILD_NAME and Config.MOTTO or "")
	motd:SetText(Compat.GuildMOTD() or motto)
	about:SetText(profile.about and profile.about ~= "" and profile.about or (Compat.GuildMOTD() and motto or ""))
	local link = profile.link or ""
	linkLabel:SetText("Guild link")
	-- 0.18.2 : an older Dawnwatch than the one on CurseForge says so here, with the address to update from ; else
	-- the officers' message of the day
	local release = ns.Versions and ns.Versions.Release() or {}
	local behind = ns.Versions and ns.Versions.Behind()
	if behind then
		about:SetText("|cff9a2a12Update Dawnwatch: " .. behind .. " is on CurseForge, you have " .. ns.VERSION .. ".|r")
		if (release.link or "") ~= "" then
			link = release.link
			linkLabel:SetText("Update at")
		end
	elseif (release.motd or "") ~= "" then
		about:SetText(release.motd)
	end
	linkBox:SetShown(link ~= "")
	linkLabel:SetShown(link ~= "")
	if link ~= "" and not linkBox:HasFocus() and linkBox:GetText() ~= link then linkBox:SetText(link) end

	-- what is live : open calls first, then standing camps
	local items = {}
	for _, call in ipairs(ns.Rally.List()) do
		if ns.Rally.State(call, now) == "open" then
			local riders = #ns.Rally.Riders(call)
			items[#items + 1] = { key = "call:" .. call.id, call = call, badge = "CALL FOR BACKUP", colour = "bad",
				age = U.Ago(now - call.created), title = call.owner .. ", " .. Geo.MapName(call.map) .. (riders > 0 and ("  (" .. riders .. " riding)") or "") }
		end
	end
	for _, camp in ipairs(ns.Camps.List()) do
		items[#items + 1] = { key = "camp:" .. camp.id, camp = camp, badge = string.upper(ns.Camps.TierName(camp.tier)), colour = "gold",
			age = U.Ago(now - camp.rev), title = camp.owner .. ", " .. Geo.MapName(camp.map) }
	end
	live:SetItems(items, "All quiet.\n\nNo open calls, no camps standing.")

	local list = {}
	for _, notice in ipairs(ns.Officers.Notices()) do
		list[#list + 1] = { key = "notice:" .. notice.id, badge = "FROM THE OFFICERS", colour = "goldHi", age = U.Ago(now - notice.created), title = notice.title }
	end
	for index, entry in ipairs(ns.Board.List()) do
		if index > 12 then break end
		list[#list + 1] = { key = entry.id, post = entry, badge = string.upper(ns.Board.KINDS[entry.kind] or "?"),
			colour = entry.kind == "C" and "goldHi" or (entry.kind == "G" and "good" or "dim"), age = U.Ago(now - entry.created),
			title = entry.title }
	end
	posts:SetItems(list, "No posts on the board yet.")

	local people = {}
	for _, member in ipairs(ns.Roster.List({ online = true })) do
		if member.name ~= ns.Me() then people[#people + 1] = { key = member.name, member = member } end
	end
	online:SetItems(people, ns.Guild() and "Nobody else is online." or "You are not in a guild.")

	local recipes, crafters = ns.Artisans.Totals()
	status:SetText(recipes .. " recipes known from " .. crafters .. " crafters")
end

local function Find()
	ns.Fire("OPEN_ARTISANS", find:GetText())
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT

	local band = Kit.Panel(page, C.panel)
	band:SetSize(width, 78)
	band:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	guildName = Kit.Text(band, 16, "goldHi")
	guildName:SetPoint("TOPLEFT", band, "TOPLEFT", 12, -9)
	guildName:SetWidth(width - 200)
	counts = Kit.Text(band, 12, "good", "RIGHT")
	counts:SetPoint("TOPRIGHT", band, "TOPRIGHT", -12, -11)
	counts:SetWidth(170)
	motd = Kit.Text(band, 12, "text")
	motd:SetPoint("TOPLEFT", band, "TOPLEFT", 12, -32)
	motd:SetWidth(width - 24)
	about = Kit.Text(band, 11, "dim")
	about:SetPoint("TOPLEFT", band, "TOPLEFT", 12, -53)
	about:SetWidth(width - 330)
	-- the guild's link in a box : the game lets no addon copy for the player, so the player selects and copies
	linkBox = Kit.Edit(band, 230, 20, "home-link", "", 80)
	linkBox:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -10, 6)
	linkBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	linkLabel = Kit.Text(band, 10, "gold", "RIGHT")
	linkLabel:SetPoint("RIGHT", linkBox, "LEFT", -6, 0)
	linkLabel:SetWidth(70)
	linkLabel:SetText("Guild link")
	Kit.Tip(linkBox, "The guild's link", "Click it, then press Ctrl+C to copy. The game does not let an addon copy for you or open a web page.")

	local column = math.floor((width - 16) / 3)
	local top, listHeight = -88, height - 88 - 18 - 40
	page.dwHeads = {}
	local function Column(index, title)
		local heading = Kit.Heading(page, title)
		heading:SetPoint("TOPLEFT", page, "TOPLEFT", (index - 1) * (column + 8) + 2, top)
		page.dwHeads[index] = heading
		return (index - 1) * (column + 8)
	end

	local x = Column(1, "Calls and camps")
	live = Kit.List(page, column, listHeight, 38, LiveRow, LiveFill)
	live:SetPoint("TOPLEFT", page, "TOPLEFT", x, top - 18)
	live.onSelect = function(item)
		live.selected = nil
		if item.call then ns.Fire("OPEN_MUSTER", item.call.id) else ns.Hub.Open("camps") end
	end

	x = Column(2, "Guild board")
	posts = Kit.List(page, column, listHeight, 38, LiveRow, LiveFill)
	posts:SetPoint("TOPLEFT", page, "TOPLEFT", x, top - 18)
	posts.onSelect = function()
		posts.selected = nil
		ns.Hub.Open("board")
	end

	x = Column(3, "Online now")
	online = Kit.List(page, column, listHeight, 22, OnlineRow, OnlineFill)
	online:SetPoint("TOPLEFT", page, "TOPLEFT", x, top - 18)
	online.onSelect = function(item)
		online.selected = nil
		ns.Roster.Whisper(item.member.name, "")
	end

	local label = Kit.Text(page, 12, "gold")
	label:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 9)
	label:SetText("Who makes...")
	find = Kit.Edit(page, 250, 24, "home-find", "a recipe or a material, then Enter", 40)
	find:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 92, 4)
	find.dwOnEnter = Find
	local go = Kit.Button(page, "Find a Crafter", 120, 24, "gold")
	go:SetPoint("LEFT", find, "RIGHT", 6, 0)
	go:SetScript("OnClick", Find)
	Kit.Tip(go, "Find a crafter", "Opens Artisans with your search: who makes it, what it takes, and a whisper to the crafter.")
	status = Kit.Text(page, 11, "dim", "RIGHT")
	status:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -2, 9)
	status:SetWidth(280)

	-- a bigger window : the band as wide as the page, the three columns sharing its width and as tall as it is
	band:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
	motd:SetPoint("TOPRIGHT", band, "TOPRIGHT", -12, -32)
	local heads = { page.dwHeads[1], page.dwHeads[2], page.dwHeads[3] }
	local function Columns()
		local wide = Kit.Size(page)
		if wide < width then wide = width end
		local each = math.floor((wide - 16) / 3)
		for index, list in ipairs({ live, posts, online }) do
			local left = (index - 1) * (each + 8)
			heads[index]:ClearAllPoints()
			heads[index]:SetPoint("TOPLEFT", page, "TOPLEFT", left + 2, top)
			Kit.Stretch(list, page, left, -(top - 18), wide - left - each, 40)
		end
	end
	Columns()
	page:SetScript("OnSizeChanged", Columns)
end

ns.Hub.AddTab({ key = "home", title = "Home", section = "home", order = 1, build = Build, refresh = function()
	ns.Roster.Ask()
	Draw()
end, tick = function()
	if live and (ns.Uptime() % 5) < 1 then Draw() end
end })

for _, signal in ipairs({ "RALLY_CHANGED", "CAMPS_CHANGED", "BOARD_CHANGED", "ROSTER_CHANGED", "ARTISANS_CHANGED", "OFFICERS_CHANGED", "NOTICES_CHANGED", "RELEASE_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("home") end)
end
ns.OnEvent("GUILD_MOTD", function() ns.Hub.Refresh("home") end)
