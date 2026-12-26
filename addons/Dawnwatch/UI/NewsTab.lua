-- Dawnwatch: the News page. What happened in the guild as this client saw it, newest first : when, who, what.
-- A level-up can be congratulated with one click, which says one line in guild chat, once ; so can a guild
-- anniversary of today (0.34.0, from the join dates : Paths.JoinedAt), which leads the list.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local page, list, filter, status
local message, messageColour   -- what the last click led to, shown until the next one

local GOLD = "|cffc9a24b"
local WHAT_COLOUR = { level = "goldHi", join = "good", leave = "dim", rank = "text", anniversary = "goldHi" }

local function Draw()
	if not list then return end
	local items, chosen = {}, filter:Get()
	if chosen == "all" or chosen == "anniversary" then
		for _, entry in ipairs(ns.News.Anniversaries()) do items[#items + 1] = { entry = entry } end
	end
	if chosen ~= "anniversary" then
		for _, entry in ipairs(ns.News.List(chosen)) do items[#items + 1] = { entry = entry } end
	end
	list:SetItems(items, not ns.Guild() and "You are not in a guild." or chosen == "anniversary" and "No guild anniversaries today.\n\nThey come from the members' join dates: KinFolk's, once an officer imports them (Paths Setup), an officer's word, and the joins this computer saw."
		or ns.Guild() and "No news yet.\n\nLevel-ups, joins and leaves show here as Dawnwatch sees them while you are online, along with what the game's own guild log holds."
		or "You are not in a guild.")
	status:SetText(message or (#items == 1 and "1 piece of news" or (#items .. " pieces of news")) .. ", as seen from this computer")
	Kit.Colour(status, message and messageColour or "dim")
end

local function Row(row)
	row.when = Kit.Text(row, 11, "dim")
	row.when:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.when:SetWidth(92)
	row.who = Kit.Text(row, 12, "text")
	row.who:SetPoint("LEFT", row, "LEFT", 104, 0)
	row.who:SetWidth(200)
	row.what = Kit.Text(row, 12, "text")
	row.what:SetPoint("LEFT", row, "LEFT", 308, 0)
	row.what:SetWidth(330)
	row.cheer = Kit.Button(row, "Congratulate", 118, 20, "gold")
	row.cheer:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.cheer:SetScript("OnClick", function()
		local entry = row.item and row.item.entry
		if not entry then return end
		local result, sentence
		if entry.kind == "join" then
			if not ns.Welcome then return end
			result, sentence = ns.Welcome.Greet(entry.who)
		else
			result, sentence = ns.News.Congratulate(entry)
		end
		message, messageColour = sentence, result == "sent" and "good" or (result and "warn" or "bad")
		Draw()
	end)
end

local function Fill(row, item)
	local entry = item.entry
	local member = ns.Roster.Get(entry.who)
	local class = entry.class or (member and member.class)
	row.when:SetText(entry.kind == "anniversary" and "today" or U.Since(ns.Now() - entry.at))
	row.who:SetText(class and U.ClassText(class, entry.who) or (GOLD .. entry.who .. "|r"))
	row.what:SetText(ns.News.Text(entry))
	Kit.Colour(row.what, WHAT_COLOUR[entry.kind] or "text")
	local levelUp = entry.kind == "level" and not entry.down or entry.kind == "anniversary"
	-- a join of the last few days : Welcome (0.19.0), in the same place
	local join = entry.kind == "join" and ns.Welcome ~= nil and entry.who ~= ns.Me() and ns.Now() - entry.at < ns.Config.WELCOME_DAYS * 86400
	row.cheer:SetShown(levelUp or join)
	if join then
		local done = ns.Welcome.Done(entry.who)
		row.cheer:SetLabel(done and "Welcomed" or "Welcome")
		row.cheer:SetOn(ns.Welcome.Can(entry))
		Kit.Tip(row.cheer, "Welcome", done and "You have welcomed them already." or ("Says \"" .. ns.Welcome.Line(entry.who) .. "\" in guild chat. Once. Your own line: Settings, Automatic."))
	elseif levelUp then
		local mine = entry.who == ns.Me()
		row.cheer:SetLabel(entry.cheered and "Congratulated" or "Congratulate")
		row.cheer:SetOn(ns.News.CanCongratulate(entry))
		Kit.Tip(row.cheer, "Congratulate", mine and (entry.kind == "anniversary" and "This is your own anniversary." or "This is your own level.") or (entry.cheered and "You have said it already."
			or ("Says \"" .. ns.News.CheerLine(entry) .. "\" in guild chat. Once.")))
	end
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	filter = Kit.Choice(page, 170, { { "all", "All" }, { "level", "Level-ups" }, { "people", "Joins and leaves" }, { "anniversary", "Anniversaries today" } }, function()
		message = nil
		Draw()
	end)
	filter:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	status = Kit.Text(page, 11, "dim", "RIGHT")
	status:SetPoint("TOPRIGHT", page, "TOPRIGHT", -2, -5)
	status:SetWidth(width - 190)
	list = Kit.List(page, width, height - 30, 26, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30)
	ns.Hub.Grow(list, page, 0, 30, width, height - 30, true, true)
end

ns.Hub.AddTab({ key = "news", title = "News", section = "guild", order = 5, build = Build, refresh = function()
	ns.News.AskLog()
	Draw()
end, tick = function()
	if list and (ns.Uptime() % 20) < 1 then Draw() end -- "2 min ago" moves on
end })
ns.Listen("NEWS_CHANGED", function() ns.Hub.Refresh("news") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("news") end)
ns.Listen("PATHS_CHANGED", function(what)
	if what == "kin" or what == "facts" then ns.Hub.Refresh("news") end -- join dates : today's anniversaries
end)
