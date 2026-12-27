-- Dawnwatch: the Achievements page (Hiscores). Who has earned the most, player by player (0.48.0), or every achievement
-- there is, with its icon, what it takes and who has it ; what the player has earned at the top. Worked out by Features\Achievements.lua.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store
local C = Kit.C

local list, ranks, view, summary, onlyEarned
local ICONS = 15          -- as many as there are to earn

local function Row(row)
	Kit.Links(row)
	row.icon = Kit.Icon(row, 30)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.title = Kit.Title(Kit.Text(row, 14, "goldHi"), 14)
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -4)
	row.title:SetWidth(260)
	row.text = Kit.Text(row, 11, "dim")
	row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -22)
	row.text:SetWidth(260)
	row.count = Kit.Text(row, 18, "goldHi", "RIGHT")
	row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.count:SetWidth(40)
	row.who = Kit.Text(row, 11, "text")
	row.who:SetPoint("LEFT", row, "LEFT", 310, 0)
	row.who:SetWidth(ns.Hub.PAGE_WIDTH - 310 - 70)
	row.who:SetWordWrap(true)
	row.who:SetHeight(36)
end

local function Names(names)
	if #names == 0 then return "|cff8a8078Nobody yet.|r" end
	local shown = {}
	for index = 1, math.min(#names, 8) do
		local member = ns.Roster.Get(names[index])
		shown[index] = member and member.online and U.ClassText(member.class, names[index]) or names[index]
	end
	return table.concat(shown, ", ") .. (#names > 8 and (" and " .. (#names - 8) .. " more") or "")
end

local function Fill(row, item)
	local def = item.def
	row.icon:SetIcon(def.icon)
	-- a ring of gold round what someone has earned
	Kit.Paint(row.icon.dwEdge, #item.names > 0 and C.goldHi or { 0.06, 0.03, 0.02, 0.95 })
	row.icon:SetAlpha(#item.names > 0 and 1 or 0.55)
	row.title:SetText(def.title)
	row.text:SetText(def.text .. (item.mine and "  |cff1e6b14You have it.|r" or ""))
	row.count:SetText(#item.names > 0 and tostring(#item.names) or "")
	row.who:SetText(Names(item.names))
end

-- A player's line : their place, how many, and the icon of each.
local function RankRow(row)
	row.rank = Kit.Text(row, 13, "gold", "RIGHT")
	row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.rank:SetWidth(34)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 48, 0)
	row.name:SetWidth(210)
	row.count = Kit.Text(row, 13, "goldHi")
	row.count:SetPoint("LEFT", row, "LEFT", 266, 0)
	row.count:SetWidth(110)
	row.icons = {}
	for index = 1, ICONS do
		local icon = Kit.Icon(row, 20)
		icon:SetPoint("LEFT", row, "LEFT", 384 + (index - 1) * 25, 0)
		row.icons[index] = icon
	end
end

local function FillRank(row, item)
	row.rank:SetText(item.rank .. ".")
	local words = U.ClassText(item.class, item.name)
	if #item.names > 1 then words = words .. " |cff8a8078and " .. (#item.names - 1) .. (#item.names == 2 and " alt|r" or " alts|r") end
	if item.me then words = words .. " |cff8a8078(you)|r" end
	row.name:SetText(words)
	row.count:SetText(item.count .. (item.count == 1 and " achievement" or " achievements"))
	for index, icon in ipairs(row.icons) do
		local def = item.defs[index]
		icon:SetShown(def ~= nil)
		if def then icon:SetIcon(def.icon) end
	end
	Kit.Tip(row, item.name, function()
		local lines = {}
		for _, def in ipairs(item.defs) do lines[#lines + 1] = { def.title .. ": " .. def.text, "text" } end
		if #item.names > 1 then lines[#lines + 1] = { "Characters: " .. table.concat(item.names, ", ") .. ".", "dim" } end
		return lines
	end)
end

local function DrawRanks()
	local rows, mine = ns.Achievements.Board(), nil
	for _, row in ipairs(rows) do
		row.key = row.name
		if row.me then mine = row end
	end
	ranks:SetItems(rows, "Nobody in the guild has earned one yet, as far as Dawnwatch knows.")
	summary:SetText(mine and ("You are number " .. mine.rank .. " with " .. mine.count .. " of " .. #ns.Achievements.List() .. ". Alts count with their main.")
		or ("You have none of the " .. #ns.Achievements.List() .. " yet. Show: Achievements says what there is to earn."))
end

local function Draw()
	if not list then return end
	local byMember = view:Get() == "members"
	ranks:SetShown(byMember)
	list:SetShown(not byMember)
	onlyEarned:SetShown(not byMember)
	if byMember then return DrawRanks() end
	local items, earnedCount, mine = {}, 0, 0
	for _, def in ipairs(ns.Achievements.List()) do
		local names = ns.Achievements.Earners(def.key)
		local has = false
		for _, name in ipairs(names) do
			if name == ns.Me() then has = true end
		end
		if has then mine = mine + 1 end
		if #names > 0 then earnedCount = earnedCount + 1 end
		if not onlyEarned:Get() or #names > 0 then
			items[#items + 1] = { key = def.key, def = def, names = names, mine = has, still = true }
		end
	end
	-- earned ones first, the most earned first ; then the rest in the list's order
	table.sort(items, function(a, b)
		if (#a.names > 0) ~= (#b.names > 0) then return #a.names > 0 end
		if #a.names ~= #b.names then return #a.names > #b.names end
		return a.def.title < b.def.title
	end)
	list:SetItems(items, "Nobody in the guild has earned one yet, as far as Dawnwatch knows.")
	summary:SetText("You have " .. mine .. " of " .. #ns.Achievements.List() .. ". The guild has earned " .. earnedCount .. " of them.")
end

local function Build(frame)
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Achievements")
	summary = Kit.Text(frame, 11, "dim")
	summary:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -24)
	summary:SetWidth(width - 350)
	onlyEarned = Kit.Check(frame, "Only what someone has", function() Draw() end)
	onlyEarned:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -150, -4)
	Kit.Tip(onlyEarned, "Only what someone has", "Leave out what nobody in the guild has earned yet.")
	view = Kit.Choice(frame, 150, { { "members", "Members" }, { "all", "Achievements" } }, function() Draw() end)
	view:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -186, -2)
	Kit.Tip(view, "Show", "Members: who has earned the most. Achievements: each one, what it takes and who has it.")
	local note = Kit.Text(frame, 11, "dim")
	note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 4)
	note:SetWidth(width - 4)
	note:SetText("A master (" .. Config.MASTER_SKILL .. ") is marked with the profession's icon in gold on the roster and among the crafters.")
	list = Kit.List(frame, width, height - 44 - 26, 44, Row, Fill)
	list:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -44)
	list.menuTitle = function(item) return item.def.title end
	ns.Hub.Grow(list, frame, 0, 44, width, height - 44 - 26, true, true)
	ranks = Kit.List(frame, width, height - 44 - 26, 28, RankRow, FillRank)
	ranks:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -44)
	ns.Hub.Grow(ranks, frame, 0, 44, width, height - 44 - 26, true, true)
	list.onMenu = function(item, entries)
		for index = 1, math.min(#item.names, 6) do
			local name = item.names[index]
			if name ~= ns.Me() then
				entries[#entries + 1] = { text = "Whisper " .. name, disabled = not ns.Roster.IsOnline(name), func = function() ns.Roster.Whisper(name, "") end }
			end
		end
	end
end

ns.Hub.AddTab({ key = "achievements", title = "Achievements", section = "hiscores", order = 4, build = Build, refresh = Draw })
ns.Listen("ACHIEVEMENTS_CHANGED", function() ns.Hub.Refresh("achievements") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("achievements") end)
