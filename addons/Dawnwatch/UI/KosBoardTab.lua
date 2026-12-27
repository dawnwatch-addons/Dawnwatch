-- Dawnwatch: the kill-on-sight board (0.44.0 ; Features\KosBoard.lua has what it shows). Who in the guild kills the
-- enemies on its kill-on-sight lists, the most points first, a player's alts with their main.
--
-- The first page of Hiscores (0.48.0) ; until then it was a view of the Guild Leaderboard, behind its "Rank by". The
-- user, 2026-12-25 : "the leaderboard for kos should be the first one that comes up".
local ADDON, ns = ...

local U, Kit, Config = ns.Util, ns.Kit, ns.Config
local KosBoard = ns.KosBoard

local DIM, GOLD, GREEN = "|cff8a8078", "|cffffd100", "|cff7ad178"

ns.KosBoardView = true    -- this file was loaded (Commands.Missing asks)

local frame, rules, mine, chat, list

local function Row(row)
	row.rank = Kit.Text(row, 13, "gold", "RIGHT")
	row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.rank:SetWidth(34)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 48, 0)
	row.name:SetWidth(220)
	row.points = Kit.Text(row, 13, "goldHi")
	row.points:SetPoint("LEFT", row, "LEFT", 276, 0)
	row.points:SetWidth(90)
	row.kills = Kit.Text(row, 12, "text")
	row.kills:SetPoint("LEFT", row, "LEFT", 372, 0)
	row.kills:SetWidth(130)
	row.last = Kit.Text(row, 11, "dim")
	row.last:SetPoint("LEFT", row, "LEFT", 508, 0)
	row.last:SetPoint("RIGHT", row, "RIGHT", -8, 0)
end

local function Plural(count, one, many)
	return count .. " " .. (count == 1 and one or many)
end

local function Fill(row, item)
	row.rank:SetText(item.rank .. ".")
	local words = U.ClassText(item.class, item.name)
	if #item.names > 1 then words = words .. " " .. DIM .. "and " .. Plural(#item.names - 1, "alt", "alts") .. "|r" end
	if item.me then words = words .. " " .. DIM .. "(you)|r" end
	row.name:SetText(words)
	row.points:SetText(Plural(item.points, "point", "points"))
	row.kills:SetText(Plural(item.kills, "kill", "kills") .. (item.own > 0 and (DIM .. ", " .. item.own .. " own|r") or ""))
	row.last:SetText(item.last and (item.last .. ", " .. U.Since(ns.Now() - item.lastAt)) or "")
	Kit.Tip(row, item.name, function()
		local lines = {}
		lines[#lines + 1] = { Plural(item.kills - item.own, "kill", "kills") .. " on a guildmate's list (" .. Config.KOS_POINTS .. " each), "
			.. Plural(item.own, "kill", "kills") .. " on their own (" .. Config.KOS_POINTS_OWN .. " each).", "text" }
		if item.last then
			local on = (item.lastBy and item.lastBy ~= "") and (item.lastBy .. "'s list") or "their own list"
			lines[#lines + 1] = { "Last: " .. item.last .. " (" .. on .. "), " .. U.Since(ns.Now() - item.lastAt)
				.. (item.lastName ~= item.name and (" by " .. item.lastName) or "") .. ".", "dim" }
		end
		if #item.names > 1 then lines[#lines + 1] = { "Characters: " .. table.concat(item.names, ", ") .. ".", "dim" } end
		return lines
	end)
end

local function Draw()
	if not frame then return end
	local rows = KosBoard.Board()
	for _, row in ipairs(rows) do row.key = row.name end
	list:SetItems(rows, "Nobody has killed anyone on a kill-on-sight list yet. Put the enemies who gank guildmates on the list "
		.. "(the Watch page, or /dw kos Name Surname: reason) and go hunting.")
	local kills, own, points = KosBoard.Tally()
	if kills == 0 then
		mine:SetText("Yours: no kills on this character yet.")
	else
		mine:SetText("Yours: " .. GOLD .. Plural(points, "point", "points") .. "|r from " .. Plural(kills, "kill", "kills")
			.. (own > 0 and (", " .. own .. " of them on your own marks") or "") .. ".")
	end
	chat:Set(ns.Store.Setting("kosBoardChat") == true)
end

local function Build(page)
	frame = CreateFrame("Frame", nil, page)
	Kit.Stretch(frame, page, 0, 30, 0, 0)
	local heading = Kit.Title(Kit.Text(page, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -2)
	heading:SetText("Kill on Sight")
	local width = ns.Hub.PAGE_WIDTH
	chat = Kit.Check(frame, "Say guildmates' kills in chat", function(on)
		ns.Store.Set("kosBoardChat", on and true or false)
	end)
	chat:SetPoint("TOPRIGHT", page, "TOPRIGHT", -210, 0)
	Kit.Tip(chat, "Say guildmates' kills in chat", "A line in chat when a guildmate kills someone on a kill-on-sight list. Your own kills are always said.")
	rules = Kit.Text(frame, 12, "text")
	rules:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, 0)
	rules:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
	rules:SetWordWrap(true)
	rules:SetText("Kill someone on a guildmate's kill-on-sight list: " .. GREEN .. Plural(Config.KOS_POINTS, "point", "points") .. "|r. "
		.. "On only your own list (or an alt's): " .. GREEN .. Plural(Config.KOS_POINTS_OWN, "point", "points") .. "|r, so marking someone to score pays little. "
		.. "The same enemy scores for you once an hour. Everyone who fought them and saw them fall scores.")
	mine = Kit.Text(frame, 12, "text")
	mine:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -36)
	mine:SetWidth(width - 12)
	list = Kit.List(frame, width, 300, 26, Row, Fill)
	Kit.Stretch(list, frame, 0, 60, 0, 0)
end

ns.Hub.AddTab({ key = "kosboard", title = "Kill on Sight", section = "hiscores", order = 1,
	about = "Who in the guild kills the enemies on its kill-on-sight lists, the most points first.", build = Build, refresh = Draw })
ns.Listen("OPEN_KOSBOARD", function() ns.Hub.Open("kosboard") end)

for _, signal in ipairs({ "KOSBOARD_CHANGED", "ROSTER_CHANGED", "SETTING_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("kosboard") end)
end
