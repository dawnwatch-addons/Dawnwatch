-- Dawnwatch: the Speedruns page (Members section, 0.43.0 ; Features\Speedrun.lua has what it shows). The guild's
-- levelling times by time played : fastest to 60 and to each ten levels, and who is levelling now at what pace ; by
-- class, all time or the officers' season. The player's own line shows (marked) even while not shared.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local Speedrun = ns.Speedrun

local DIM, GOLD = "|cff8a8078", "|cffffd100"

local page, kind, class, when, share, mine, list, start, stop, seasonLine
local Draw

local KINDS = { { "all", "Everyone" }, { "to60", "Fastest to 60" }, { "to50", "Fastest to 50" }, { "to40", "Fastest to 40" }, { "to30", "Fastest to 30" },
	{ "to20", "Fastest to 20" }, { "to10", "Fastest to 10" }, { "now", "Levelling now" } }

local function Classes()
	local out = { { "", "All classes" } }
	for _, token in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		out[#out + 1] = { token, U.ClassName(token) or token }
	end
	return out
end

local function Row(row)
	row.rank = Kit.Text(row, 13, "gold", "RIGHT")
	row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.rank:SetWidth(34)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 48, 0)
	row.name:SetWidth(260)
	row.time = Kit.Text(row, 13, "goldHi")
	row.time:SetPoint("LEFT", row, "LEFT", 316, 0)
	row.time:SetWidth(150)
	row.note = Kit.Text(row, 11, "dim")
	row.note:SetPoint("LEFT", row, "LEFT", 474, 0)
	row.note:SetPoint("RIGHT", row, "RIGHT", -8, 0)
end

local function Fill(row, item)
	row.rank:SetText(item.rank .. ".")
	local words = U.ClassText(item.class, item.name) .. " " .. DIM .. (U.ClassName(item.class) or "") .. " " .. item.level .. "|r"
	row.name:SetText(words)
	row.time:SetText(item.pace and (Speedrun.Duration(item.seconds) .. " a level") or Speedrun.Duration(item.seconds))
	local notes = {}
	if item.own or item.alt then notes[#notes + 1] = (item.own and "you" or "your alt") .. (item.hidden and " (only you see this)" or "") end
	if item.all then notes[#notes + 1] = item.reached and ("when reaching " .. item.level) or "played so far" end
	if item.first and item.first > 1 then notes[#notes + 1] = "seen from level " .. item.first end
	row.note:SetText(table.concat(notes, " - "))
	Kit.Tip(row, item.name, item.all and "Everyone who shares, the highest level first: the time played when that level was reached, or in all when Dawnwatch did not see it reached."
		or item.pace and ("Time played per level since Dawnwatch first saw this character (level " .. tostring(item.first) .. ").")
		or ("Time played when the level was reached (/played), read by Dawnwatch at that level."))
end

Draw = function()
	if not page then return end
	local which = Speedrun.Season()
	local seasonal = when:Get() == "season"
	local rows = Speedrun.Board(kind:Get(), class:Get() ~= "" and class:Get() or nil, seasonal)
	for _, row in ipairs(rows) do row.key = row.name end
	local empty = seasonal and not which and "The officers have not started a season."
		or (kind:Get() == "now" and "Nobody below 60 has shared their levelling times in the last two weeks.")
		or "Nobody has a time for this yet. A level counts when Dawnwatch reads the time played at it.\n\nOnly guildmates who tick \"Share my levelling times\" show here."
	list:SetItems(rows, empty)
	mine:SetText("Yours: " .. Speedrun.MineText() .. ".")
	share:Set(ns.Store.Setting("sharePlayed") == true)
	if which then
		seasonLine:SetText(GOLD .. tostring(which.name) .. "|r" .. DIM .. ": since " .. date("%d %b %Y", which.from)
			.. (which.to and (", ended " .. date("%d %b %Y", which.to)) or ", running") .. ". Its boards hold characters first seen at level 1 or 2 within it.|r")
	else
		seasonLine:SetText(DIM .. "No season. Officers may start one: its boards hold only fresh characters.|r")
	end
	local officer = ns.Officers.Am()
	start:SetShown(officer)
	stop:SetShown(officer and which ~= nil and not which.to)
end

local function Build(frame)
	page = frame
	local width = ns.Hub.PAGE_WIDTH
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Speedruns")
	kind = Kit.Choice(frame, 150, KINDS, function() Draw() end)
	kind:SetPoint("TOPLEFT", frame, "TOPLEFT", 110, 0)
	kind:Set("all")
	class = Kit.Choice(frame, 130, Classes(), function() Draw() end)
	class:SetPoint("LEFT", kind, "RIGHT", 8, 0)
	class:Set("")
	when = Kit.Choice(frame, 120, { { "all", "All time" }, { "season", "This season" } }, function() Draw() end)
	when:SetPoint("LEFT", class, "RIGHT", 8, 0)
	when:Set("all")
	share = Kit.Check(frame, "Share my levelling times", function(on)
		ns.Store.Set("sharePlayed", on and true or false)
		Draw()
	end)
	share:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -178, -28)
	Kit.Tip(share, "Share my levelling times", "Tell the guild the level of each character you play, its time played, and the time played when it reached 10, 20, ... 60. "
		.. "Off until you tick it.")

	mine = Kit.Text(frame, 12, "text")
	mine:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -32)
	mine:SetWidth(width - 240)
	seasonLine = Kit.Text(frame, 11, "dim")
	seasonLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -50)
	seasonLine:SetWidth(width - 240)
	start = Kit.Button(frame, "Start a Season", 110, 22, "plain")
	start:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -120, -46)
	start:SetScript("OnClick", function()
		Speedrun.StartSeason()
		Draw()
	end)
	Kit.Tip(start, "Start a Season", "A new season from now, for the whole guild: its boards hold the characters first seen at level 1 or 2 from now on. "
		.. "Ends the season before.")
	stop = Kit.Button(frame, "End the Season", 110, 22, "plain")
	stop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -46)
	stop:SetScript("OnClick", function()
		Speedrun.EndSeason()
		Draw()
	end)
	Kit.Tip(stop, "End the Season", "The season's boards stay as they are; no new character joins it.")

	list = Kit.List(frame, width, 300, 26, Row, Fill)
	Kit.Stretch(list, frame, 0, 76, 0, 0)
end

ns.Hub.AddTab({ key = "speedruns", title = "Speedruns", section = "hiscores", order = 2, build = Build, refresh = function() if page then Draw() end end,
	about = "The guild's levelling times by time played: fastest to 60 and to each ten levels, who is levelling now, by class and season." })

ns.Listen("PLAYED_CHANGED", function() ns.Hub.Refresh("speedruns") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("speedruns") end)
ns.Listen("OPEN_SPEEDRUNS", function() ns.Hub.Open("speedruns") end)
