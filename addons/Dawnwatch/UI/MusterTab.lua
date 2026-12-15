-- Dawnwatch: the Muster board. Every call at a glance (who, where, how long ago, how it stands), and for the
-- selected one the place, the enemy, who rides, and the buttons : Show on Map, Ride to Aid / Stand Down, and
-- for the caller Area Secured.
local ADDON, ns = ...

local Config, U, Kit, Geo = ns.Config, ns.Util, ns.Kit, ns.Geo
local C = Kit.C

local page, list, detail
local wanted              -- the id to select when the page is next drawn

local STATE = {
	open = { "OPEN", "good" }, secured = { "SECURED", "gold" }, expired = { "EXPIRED", "off" },
}

local function Row(row)
	row.state = Kit.Text(row, 10, "good")
	row.state:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -5)
	row.state:SetWidth(60)
	row.who = Kit.Text(row, 13, "text")
	row.who:SetPoint("TOPLEFT", row, "TOPLEFT", 70, -4)
	row.who:SetWidth(170)
	row.age = Kit.Text(row, 11, "dim", "RIGHT")
	row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.age:SetWidth(70)
	row.where = Kit.Text(row, 11, "dim")
	row.where:SetPoint("TOPLEFT", row, "TOPLEFT", 70, -22)
	row.where:SetWidth(150)
	row.riders = Kit.Text(row, 11, "gold", "RIGHT")
	row.riders:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -22)
	row.riders:SetWidth(96)
end

local function Fill(row, item)
	local call, now = item.call, ns.Now()
	local state = ns.Rally.State(call, now)
	local look = STATE[state]
	row.state:SetText(call.superseded and "REPLACED" or look[1])
	Kit.Colour(row.state, look[2])
	local member = ns.Roster.Get(call.owner)
	row.who:SetText(U.ClassText(member and member.class, call.owner) .. (call.test and " (test)" or ""))
	row.age:SetText(U.Ago(now - call.created))
	row.where:SetText(Geo.MapName(call.map) .. (item.yards and (" · " .. string.format("~%.0f yd", item.yards)) or ""))
	local riders = #ns.Rally.Riders(call)
	row.riders:SetText(state == "open" and (riders == 0 and "nobody riding" or (riders .. " riding")) or "")
end

local function Selected()
	local item = list:Selected()
	return item and ns.Rally.Get(item.key) or nil
end

local function DrawDetail()
	local call = Selected()
	detail.none:SetShown(call == nil)
	for _, widget in ipairs(detail.all) do widget:SetShown(call ~= nil) end
	if not call then return end
	local now = ns.Now()
	local state = ns.Rally.State(call, now)
	local mine = ns.Rally.IsMine(call)
	local member = ns.Roster.Get(call.owner)
	detail.who:SetText(U.ClassText(member and member.class, call.owner) .. (call.dead and "  (fallen)" or ""))
	local site, here = ns.Rally.Site(call), Geo.Here()
	local yards = here and Geo.Yards(here, site)
	detail.where:SetText(Geo.Describe(site, true) .. (yards and string.format(" · ~%.0f yd straight-line", yards) or ""))
	local enemy = ns.Rally.EnemyText(call, true)
	detail.enemy:SetText(enemy and ("Enemy: " .. enemy) or "Enemy: unknown")
	detail.note:SetText(call.note ~= "" and ("\"" .. call.note .. "\"") or "")
	local status
	if state == "open" then
		status = "Called " .. U.Since(now - call.created) .. ". Open for another " .. U.Span(ns.Rally.EndsAt(call) - now) .. "."
	elseif state == "secured" then
		status = call.superseded and ("Replaced by a newer call from " .. call.owner .. ".")
			or ("Area secured " .. U.Since(now - (call.securedAt or call.rev)) .. ".")
	else
		status = "Expired " .. U.Since(now - ns.Rally.EndsAt(call)) .. " (nobody secured it)."
	end
	detail.status:SetText(status)
	Kit.Colour(detail.status, STATE[state][2])

	local riders = ns.Rally.Riders(call)
	local names = {}
	for _, name in ipairs(riders) do
		local rider = ns.Roster.Get(name)
		-- the rider's rough time (0.32.0) : the player's own worked out afresh, a guildmate's counted down
		local left = state == "open" and (name == ns.Me() and ns.Rally.Eta(call) or ns.Rally.EtaLeft(call, name)) or nil
		local eta = ns.Rally.EtaText(left, true)
		names[#names + 1] = U.ClassText(rider and rider.class, name) .. (eta and (" (" .. eta .. ", rough)") or "")
	end
	detail.riders:SetText(#names > 0 and table.concat(names, ", ") or (state == "open" and "Nobody yet." or "Nobody rode."))
	local stood = {}
	for name, response in pairs(call.resp or {}) do
		if not response.riding then stood[#stood + 1] = name end
	end
	table.sort(stood)
	detail.stood:SetText(#stood > 0 and ("Stood down: " .. table.concat(stood, ", ")) or "")
	if mine and state == "open" then
		local heard = U.Count(call.heard or {})
		detail.heard:SetText(heard > 0 and ("Reached the guild: " .. heard .. (heard >= Config.RALLY_HEARD_CAP and " or more" or "") .. (heard == 1 and " guildmate" or " guildmates") .. " confirmed it.")
			or (call.delivered and "Sent. No guildmate has confirmed it yet." or (ns.Comms.held and "Held by the game: it goes out the moment it may." or "Sending...")))
	else
		detail.heard:SetText("")
	end

	detail.map:SetOn(Geo.Valid(call.map, call.x, call.y))
	local open = state == "open"
	detail.aid:SetShown(not mine)
	detail.secure:SetShown(mine)
	detail.update:SetShown(open and (mine or call.test == true))
	detail.update:SetLabel(call.test and "End Test" or "Update Call")
	if not mine then
		local riding = ns.Rally.AmRiding(call)
		detail.aid:SetLabel(riding and "Stand Down" or "Ride to Aid")
		detail.aid:SetStyle(riding and "plain" or "gold")
		detail.aid:SetOn(open)
	end
	detail.secure:SetOn(open)
end

local function Draw()
	local items = {}
	local here, now = Geo.Here(), ns.Now()
	for order, call in ipairs(ns.Rally.List()) do
		local open = ns.Rally.State(call, now) == "open"
		local yards = here and open and Geo.Yards(here, ns.Rally.Site(call)) or nil
		items[#items + 1] = { key = call.id, call = call, yards = yards, order = order, open = open }
	end
	table.sort(items, function(a,b)
		if a.open ~= b.open then return a.open end
		local x,y = a.yards or math.huge,b.yards or math.huge
		if x ~= y then return x < y end
		return a.order < b.order
	end)
	list:SetItems(items, ns.Guild() and "No calls.\n\nWhen a guildmate calls for backup it shows here, with a pin for the map."
		or "You are not in a guild.")
	if wanted and ns.Rally.Get(wanted) then
		list:Select(wanted)
	elseif not list:Selected() and items[1] then
		list:Select(items[1].key)
	end
	wanted = nil
	DrawDetail()
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	list = Kit.List(page, 330, height, 42, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	list.onSelect = DrawDetail

	detail = Kit.Panel(page, C.panel)
	detail:SetSize(width - 338, height)
	detail:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
	-- a bigger window : more calls in the list, more room for the one chosen
	ns.Hub.Grow(list, page, 0, 0, 330, height, false, true)
	detail:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
	detail.all = {}
	local inner = width - 338 - 24
	local function Line(size, colour, y, wrap)
		local text = Kit.Text(detail, size, colour)
		text:SetPoint("TOPLEFT", detail, "TOPLEFT", 12, y)
		text:SetWidth(inner)
		if wrap then text:SetWordWrap(true) end
		detail.all[#detail.all + 1] = text
		return text
	end
	detail.none = Kit.Text(detail, 12, "dim", "CENTER")
	detail.none:SetPoint("CENTER", detail, "CENTER", 0, 0)
	detail.none:SetWidth(inner)
	detail.none:SetWordWrap(true)
	detail.none:SetText("Select a call on the left.\n\nUnder attack yourself? Rally for Backup is at the top of this window, and /dw rally opens it from anywhere.")

	detail.who = Line(17, "goldHi", -12)
	detail.where = Line(14, "text", -38)
	detail.enemy = Line(12, "text", -60)
	detail.note = Line(12, "dim", -78)
	detail.status = Line(12, "good", -100)
	local heading = Kit.Heading(detail, "Riding to aid")
	heading:SetPoint("TOPLEFT", detail, "TOPLEFT", 12, -128)
	detail.all[#detail.all + 1] = heading
	detail.riders = Line(13, "text", -144, true)
	detail.riders:SetHeight(52)
	detail.riders:SetJustifyV("TOP")
	detail.stood = Line(11, "dim", -200)
	detail.heard = Line(11, "dim", -220, true)

	detail.map = Kit.Button(detail, "Show on Map", 140, 30, "crimson")
	detail.map:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 12, 12)
	detail.map:SetScript("OnClick", function()
		local call = Selected()
		if call then ns.Rally.Show(call.id) end
	end)
	Kit.Tip(detail.map, "Show on Map", "Opens your map on the call's zone and pins the place.")
	detail.aid = Kit.Button(detail, "Ride to Aid", 140, 30, "gold")
	detail.aid:SetPoint("LEFT", detail.map, "RIGHT", 8, 0)
	detail.aid:SetScript("OnClick", function()
		local call = Selected()
		if not call then return end
		local ok, why = ns.Rally.Respond(call.id, not ns.Rally.AmRiding(call))
		if not ok then ns.Print(why) end
	end)
	Kit.Tip(detail.aid, "Ride to Aid", "Tells the caller and the guild you are coming. Stand Down takes it back.")
	detail.secure = Kit.Button(detail, "Area Secured", 140, 30, "gold")
	detail.secure:SetPoint("LEFT", detail.map, "RIGHT", 8, 0)
	detail.secure:SetScript("OnClick", function()
		local call = Selected()
		if not call then return end
		local ok, why = ns.Rally.Secure(call.id)
		if not ok then ns.Print(why) end
	end)
	Kit.Tip(detail.secure, "Area Secured", "Closes your call for everyone. Only the caller can do this.")
	detail.update = Kit.Button(detail, "Update Call", 110, 30, "plain")
	detail.update:SetPoint("LEFT", detail.secure, "RIGHT", 8, 0)
	detail.update:SetScript("OnClick", function()
		local call = Selected()
		if call and call.test then ns.Rally.Secure(call.id) else ns.RallyDraft.Open() end
	end)
	for _, button in ipairs({ detail.map, detail.aid, detail.secure, detail.update }) do detail.all[#detail.all + 1] = button end
end

ns.Hub.AddTab({
	key = "muster", title = "Calls", was = "Muster", section = "rally", order = 1, build = Build, refresh = Draw, tick = function() if list then Draw() end end,
	badge = function()
		local open = 0
		for _, call in ipairs(ns.Rally.List()) do
			if ns.Rally.State(call) == "open" then open = open + 1 end
		end
		return open > 0 and tostring(open) or nil
	end,
})

ns.Listen("RALLY_CHANGED", function() ns.Hub.Refresh("muster") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("muster") end)
-- A new call comes in while the board shows a closed one (or none) : the board turns to the new call.
-- A player reading an open call is not pulled away from it.
ns.Listen("RALLY_INCOMING", function(id)
	if not list then return end
	local item = list:Selected()
	local call = item and ns.Rally.Get(item.key)
	if not call or ns.Rally.State(call) ~= "open" then
		wanted = id
		ns.Hub.Refresh("muster")
	end
end)
ns.Listen("OPEN_MUSTER", function(id)
	wanted = id
	ns.Hub.Open("muster")
end)
