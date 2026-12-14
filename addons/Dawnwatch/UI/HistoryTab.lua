-- Dawnwatch: Guild History (0.36.0), Officers section. Every join, invitation, change of rank and departure the guild's
-- history holds (Features\History.lua : the game's guild log as Dawnwatch kept it, and KinFolk's record on this
-- computer), newest first, by kind and by name ; the last thirty days in numbers ; who brings members in and how many
-- stay ; and, for the member of the line picked, their record on Promotions.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local DAY = 86400
local LIST_WIDTH = 500

local page, list, search, filter, right, numbers, bringers, source, open
local FILTERS = { { "all", "Everything" }, { "in", "Joins and invitations" }, { "rank", "Rank changes" }, { "out", "Departures" } }
local OF = { join = "in", invite = "in", promote = "rank", demote = "rank", quit = "out", remove = "out" }
local COLOUR = { join = "good", invite = "text", promote = "gold", demote = "bad", remove = "bad", quit = "dim" }

-- One event in words : "Kael Stone invited Mira Dale."
local function Sentence(event)
	local who, by = event.who, event.by
	if event.kind == "join" then return who .. " joined the guild." end
	if event.kind == "invite" then return (by or "Someone") .. " invited " .. who .. "." end
	if event.kind == "promote" then return by and (by .. " promoted " .. who .. " to " .. event.rank .. ".") or (who .. " was promoted to " .. event.rank .. ".") end
	if event.kind == "demote" then return by and (by .. " demoted " .. who .. " to " .. event.rank .. ".") or (who .. " was demoted to " .. event.rank .. ".") end
	if event.kind == "remove" then return by and (by .. " removed " .. who .. " from the guild.") or (who .. " was removed from the guild.") end
	return who .. " left the guild."
end

local function Row(row)
	row.day = Kit.Text(row, 11, "dim")
	row.day:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.day:SetWidth(60)
	row.text = Kit.Text(row, 12, "text")
	row.text:SetPoint("LEFT", row, "LEFT", 70, 0)
	row.text:SetPoint("RIGHT", row, "RIGHT", -16, 0)
	row.text:SetWordWrap(false)
end

local function Fill(row, item)
	row.day:SetText(ns.Paths.Day(item.event.at))
	row.text:SetText(Sentence(item.event))
	Kit.Colour(row.text, COLOUR[item.event.kind] or "text")
end

local function Picked()
	local item = list and list:Selected()
	return item and item.event or nil
end

local function Draw()
	if not list then return end
	local typed, shown = U.Trim(search:GetText()), filter:Get()
	local items = {}
	for _, event in ipairs(ns.History.Events()) do
		if (shown == "all" or OF[event.kind] == shown) and (typed == "" or U.Contains(event.who, typed) or (event.by and U.Contains(event.by, typed))) then
			items[#items + 1] = { key = event.kind .. "|" .. event.who .. "|" .. event.at, event = event }
			if #items >= 3000 then break end
		end
	end
	list:SetItems(items, typed ~= "" and "Nothing kept about anyone of that name."
		or "Nothing kept yet. From 0.36.0 Dawnwatch keeps what the game's guild log says, and reads KinFolk's record when KinFolk is on this computer.")

	-- the last thirty days in numbers
	local from = ns.Now() - 30 * DAY
	local count = { join = 0, invite = 0, promote = 0, demote = 0, quit = 0, remove = 0 }
	for _, event in ipairs(ns.History.Events()) do
		if event.at < from then break end
		count[event.kind] = (count[event.kind] or 0) + 1
	end
	numbers:SetText(count.join .. " joined, " .. count.invite .. " invitations.\n" .. count.quit .. " left, " .. count.remove .. " removed.\n"
		.. count.promote .. " promotions, " .. count.demote .. " demotions.")

	-- who brings members in
	local lines = {}
	for index, entry in ipairs(ns.History.Recruiters(ns.Now() - 90 * DAY)) do
		if index > 8 then break end
		lines[#lines + 1] = entry.name .. ": " .. entry.invited .. " invited, " .. entry.here .. " still here"
	end
	bringers:SetText(#lines > 0 and table.concat(lines, "\n") or "Nobody's invitations are known for the last 90 days.")

	local members, events = ns.History.Size()
	source:SetText("From the game's guild log, as Dawnwatch kept it since 0.36.0" .. (ns.Bridges.HasKinFolk() and ", and KinFolk's record on this computer" or "")
		.. ": " .. members .. " members, " .. events .. " events. The game's own log holds only its latest events; this list keeps them.")

	local event = Picked()
	open:SetOn(event ~= nil and ns.Roster.Get(event.who) ~= nil)
	open.dwWho = event and event.who
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	search = Kit.Edit(page, 230, 22, "history-search", "find a name", 40)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	search.dwOnChange = Draw
	filter = Kit.Choice(page, 190, FILTERS, function() Draw() end)
	filter:SetPoint("LEFT", search, "RIGHT", 8, 0)
	list = Kit.List(page, LIST_WIDTH, height - 28, 22, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -28)
	list.onSelect = Draw
	ns.Hub.Grow(list, page, 0, 28, LIST_WIDTH, height - 28, false, true)

	local x = LIST_WIDTH + 8
	right = Kit.Panel(page, C.panel)
	right:SetSize(width - x, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", x, 0)
	ns.Hub.Grow(right, page, x, 0, width - x, height, true, true)
	local inner = width - x - 20
	local function Block(heading, y, tall)
		local head = Kit.Heading(right, heading)
		head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
		local text = Kit.Text(right, 11, "text")
		text:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y - 18)
		text:SetWidth(inner)
		text:SetHeight(tall)
		text:SetWordWrap(true)
		text:SetJustifyV("TOP")
		return text
	end
	numbers = Block("The last 30 days", -10, 44)
	bringers = Block("Who brings members in (90 days)", -82, 128)
	source = Block("Where this comes from", -238, 84)
	Kit.Colour(source, "dim")

	open = Kit.Button(right, "Their Record", 120, 24, "gold")
	open:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 10)
	open:SetScript("OnClick", function()
		if not open.dwWho then return ns.Print("Pick a line first.") end
		if not ns.Hub.OpenRecord(open.dwWho) then ns.Print(open.dwWho .. " is on no path on Promotions (their rank leads nowhere there).") end
	end)
	Kit.Tip(open, "Their record", "Opens Promotions on the member of the line picked: their path, their history in the guild, what they did lately.")
	local ask = Kit.Button(right, "Read the Guild Log", 140, 24, "plain")
	ask:SetPoint("LEFT", open, "RIGHT", 6, 0)
	ask:SetScript("OnClick", function()
		if not ns.Compat.RequestGuildLog() then return ns.Print("This client has no guild log to read.") end
		ns.Print("Asked the game for its guild log: what is new in it is kept in a moment.")
	end)
	Kit.Tip(ask, "Read the guild log", "Asks the game for its guild log now (Dawnwatch also asks every few minutes). What is new in it is added here.")
end

ns.Hub.AddTab({ key = "guildhistory", title = "Guild History", section = "officers", order = 3.5, build = Build, refresh = Draw,
	about = "Every join, invitation, change of rank and departure, kept from the game's guild log and KinFolk; who brings members in and how many stay.",
	visible = function() return ns.Officers.Am() end })

ns.Listen("HISTORY_CHANGED", function() ns.Hub.Refresh("guildhistory") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("guildhistory") end)
