-- Dawnwatch: the Nearby page. The guildmates who share their location and stand on the zone map the player is
-- on, nearest first, and the switch for the player's own location with what it means.
-- A click on a guildmate only ever drafts a whisper : the chat box opens with the text, nothing is sent.
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local LIST_WIDTH = 470

local page, near, whisperHere, whisperFell, shareLocation, nearNote, tally

local function NearRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.name:SetWidth(160)
	row.what = Kit.Text(row, 11, "dim")
	row.what:SetPoint("LEFT", row, "LEFT", 174, 0)
	row.what:SetWidth(96)
	row.far = Kit.Text(row, 12, "goldHi", "RIGHT")
	row.far:SetPoint("RIGHT", row, "RIGHT", -104, 0)
	row.far:SetWidth(84)
	row.age = Kit.Text(row, 11, "dim", "RIGHT")
	row.age:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.age:SetWidth(90)
end

local function NearFill(row, item)
	local mate = item.mate
	local member = ns.Roster.Get(mate.name)
	row.name:SetText(U.ClassText(member and member.class, mate.name))
	row.what:SetText(member and ((U.ClassName(member.class) or "") .. (member.level > 0 and (" " .. member.level) or "")) or "")
	row.far:SetText(mate.yards and string.format("%.0f yd", mate.yards) or (U.Coord(mate.x) .. ", " .. U.Coord(mate.y)))
	row.age:SetText("seen " .. U.Since(mate.age))
end

local function Draw()
	local nearby, why = ns.Roster.Nearby()
	local items = {}
	for _, mate in ipairs(nearby) do items[#items + 1] = { key = mate.name, mate = mate } end
	near:SetItems(items, why or "No guildmate on this zone map shares a location right now.")
	local picked = near:Selected()
	whisperHere:SetOn(picked ~= nil)
	whisperFell:SetOn(picked ~= nil and ns.Rally.DeathSite() ~= nil)

	local on = Store.Setting("shareLocation")
	shareLocation:Set(on)
	nearNote:SetText(on and (Compat.IsDead() and "You are dead: your own location is not shared." or "Your location is shared with the guild while you live.")
		or "Your own location is not shared.")
	Kit.Colour(nearNote, on and not Compat.IsDead() and "good" or "dim")
	local sharing = ns.Roster.SharedCount()
	tally:SetText(sharing == 0 and "No guildmate shares a location right now."
		or (sharing .. (sharing == 1 and " guildmate shares" or " guildmates share") .. " a location right now, " .. #items .. " on your zone map."))
end

local function Whisper(where)
	local picked = near:Selected()
	if not picked then return end
	local text = ns.Roster.PlaceText(where)
	if not text then return ns.Print("There is no place to tell: no map position here.") end
	ns.Roster.Whisper(picked.mate.name, text)
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT

	local heading = Kit.Heading(page, "Guildmates on your zone map")
	heading:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -3)
	heading:SetWidth(LIST_WIDTH)
	near = Kit.List(page, LIST_WIDTH, height - 20 - 70, 24, NearRow, NearFill)
	near:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -20)
	-- a click drafts the whisper with the player's place ; a dead player chooses below which place to tell
	near.onSelect = function()
		Draw()
		if not Compat.IsDead() then Whisper("here") end
	end
	whisperHere = Kit.Button(page, "Whisper: Where I Am", 150, 26, "crimson")
	whisperHere:SetPoint("TOPLEFT", near, "BOTTOMLEFT", 0, -8)
	whisperHere:SetScript("OnClick", function() Whisper("here") end)
	Kit.Tip(whisperHere, "Draft a whisper", "Opens the chat box with a whisper to the selected guildmate and a pin of where you are. Nothing is sent until you press Enter.")
	whisperFell = Kit.Button(page, "Where I Fell", 104, 26, "plain")
	whisperFell:SetPoint("LEFT", whisperHere, "RIGHT", 6, 0)
	whisperFell:SetScript("OnClick", function() Whisper("fell") end)
	Kit.Tip(whisperFell, "Draft a whisper", "The same, with the place of your last death. It stays where you fell after you release.")
	local hint = Kit.Text(page, 11, "dim")
	hint:SetPoint("TOPLEFT", whisperHere, "BOTTOMLEFT", 2, -8)
	hint:SetWidth(LIST_WIDTH - 4)
	hint:SetText("A click on a guildmate drafts a whisper with a pin of where you are.")

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - LIST_WIDTH - 8, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", LIST_WIDTH + 8, 0)
	-- a bigger window : more guildmates in the list (the buttons under it follow it down)
	ns.Hub.Grow(near, page, 0, 20, LIST_WIDTH, height - 20 - 70, false, true)
	ns.Hub.Grow(right, page, LIST_WIDTH + 8, 0, width - LIST_WIDTH - 8, height, true, true)
	local inner = width - LIST_WIDTH - 8 - 20
	local own = Kit.Heading(right, "Your own location")
	own:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	own:SetWidth(inner)
	shareLocation = Kit.Check(right, "Share my location with the guild", function(value)
		Store.Set("shareLocation", value)
		Draw()
	end)
	shareLocation:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -30)
	Kit.Tip(shareLocation, "Share my location", "Off unless you turn it on. Sent only while you are alive and in the open world, and kept by others for two minutes. Guildmates see it only on the zone map you are on.")
	nearNote = Kit.Text(right, 12, "dim")
	nearNote:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -58)
	nearNote:SetWidth(inner)

	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -84)
	rule:SetSize(inner, 1)
	Kit.Paint(rule, C.goldDim)
	local what = Kit.Heading(right, "What sharing means")
	what:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -96)
	what:SetWidth(inner)
	local words = Kit.Text(right, 11, "text")
	words:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -114)
	words:SetWidth(inner)
	words:SetHeight(230)
	words:SetWordWrap(true)
	words:SetJustifyV("TOP")
	words:SetText("It is off unless you turn it on, here or in Settings."
		.. "\n\nYour map and position go to the guild only while you are alive and in the open world: at most every "
		.. Config.LOCATION_MOVING .. " seconds while you move, once every " .. Config.LOCATION_HEARTBEAT .. " seconds while you stand."
		.. "\n\nGuildmates keep it for " .. math.floor(Config.LOCATION_TTL / 60) .. " minutes at most. They see you only while they are on the same zone map: in this list, and as a dot on their map."
		.. "\n\nNothing is sent inside instances, nothing once you die, and turning it off takes you out of their lists at once.")
	tally = Kit.Text(right, 11, "dim")
	tally:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 12)
	tally:SetWidth(inner)
	tally:SetHeight(28)
	tally:SetWordWrap(true)
	tally:SetJustifyV("BOTTOM")
end

ns.Hub.AddTab({ key = "nearby", title = "Nearby", section = "guild", order = 9, build = Build, refresh = Draw, tick = function()
	-- distances and ages move on
	if near and (ns.Uptime() % 5) < 1 then Draw() end
end })
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("nearby") end)
ns.Listen("LOCATIONS_CHANGED", function() ns.Hub.Refresh("nearby") end)
ns.Listen("SETTING_CHANGED", function(key)
	if key == "shareLocation" then ns.Hub.Refresh("nearby") end
end)
