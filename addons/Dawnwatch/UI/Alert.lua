-- Dawnwatch: what a guildmate sees and hears when a call comes in, and the lines chat gets as a call goes on.
--
-- The banner : who calls, where, the enemy when known, and three buttons (Show on Map, Ride to Aid, Dismiss).
-- The chat line carries the same with links to click. The links are the game's "addon" kind, which only ever
-- work on the client that printed them ; clicking one runs the same code as the button.
local ADDON, ns = ...

local Config, U, Kit, Geo, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Geo, ns.Store, ns.Compat
local C = Kit.C

local Alert = ns.Part("Alert")

local banner
local shownId
local held = {} -- (0.24.0) calls kept quiet while the player was busy with a moment that passes : [id] = true

local function Link(action, id, label)
	return "|Haddon:" .. ADDON .. ":" .. action .. ":" .. ns.Rally.Handle(id) .. "|h|cffefcf75[" .. label .. "]|r|h"
end

-- "Ayla Brightwood calls for backup at Stranglethorn Vale 45.2, 61.0 (Nesingwary's Expedition). Enemy: Grukk (Rogue 42)."
local function Sentence(call)
	local text = U.ClassText(ns.Roster.Get(call.owner) and ns.Roster.Get(call.owner).class, call.owner)
		.. (call.dead and " has fallen and calls for backup at " or " calls for backup at ") .. Geo.Describe(ns.Rally.Site(call), true) .. "."
	local enemy = ns.Rally.EnemyText(call, true)
	if enemy then text = text .. " Enemy: " .. enemy .. "." end
	if ns.Bridges.IsKos(call.enemy) then text = text .. " On your kill-on-sight list (TrueSpy)." end
	if call.note and call.note ~= "" then text = text .. " \"" .. call.note .. "\"" end
	return text
end
Alert.Sentence = Sentence

local function Draw()
	if not banner or not banner:IsShown() then return end
	local call = ns.Rally.Get(shownId)
	if not call or ns.Rally.State(call) ~= "open" then return banner:Hide() end
	banner.title:SetText(call.owner .. (call.dead and " has fallen and calls for backup!" or " calls for backup!"))
	banner.where:SetText(Geo.Describe(ns.Rally.Site(call), true))
	local enemy = ns.Rally.EnemyText(call)
	banner.enemy:SetText((enemy and ("Enemy: " .. enemy) or "Enemy unknown") .. (ns.Bridges.IsKos(call.enemy) and "  |cffff6a5aOn your kill-on-sight list|r" or "")
		.. (call.note ~= "" and ("   \"" .. call.note .. "\"") or ""))
	local riding = ns.Rally.AmRiding(call)
	banner.aid:SetLabel(riding and "Stand Down" or "Ride to Aid")
	banner.aid:SetStyle(riding and "plain" or "gold")
	local riders = ns.Rally.Riders(call)
	-- the banner has room for a count ; the names are on the Muster board
	-- and, for the caller, how soon the first might be there (0.32.0, rough) ; for a rider, their own
	local soonest
	for _, name in ipairs(riders) do
		local left = name == ns.Me() and ns.Rally.Eta(call) or ns.Rally.EtaLeft(call, name)
		if left and (not soonest or left < soonest) then soonest = left end
	end
	local eta = ns.Rally.EtaText(soonest, true)
	banner.riders:SetText(#riders > 0 and (#riders .. " riding" .. (eta and ("\nfirst " .. eta .. ", roughly") or "")) or (call.test and "A test call" or ""))
end

local function Build()
	banner = Kit.Panel(UIParent, C.bg, C.goldHi, "DawnwatchAlert")
	banner:SetSize(520, 118)
	banner:SetPoint("TOP", UIParent, "TOP", 0, -130)
	-- above every other Dawnwatch window, whole : two frames of one level show through each other where they overlap
	banner:SetFrameStrata("DIALOG")
	banner:SetFrameLevel(100)
	banner:SetToplevel(true)
	banner:SetClampedToScreen(true)
	banner:SetMovable(true)
	banner:EnableMouse(true)
	banner:RegisterForDrag("LeftButton")
	banner:SetScript("OnDragStart", function(self) self:StartMoving() end)
	banner:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	banner:Hide()
	local band = banner:CreateTexture(nil, "BORDER")
	band:SetPoint("TOPLEFT", banner, "TOPLEFT", 4, -4)
	band:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -4, -4)
	band:SetHeight(30)
	Kit.Paint(band, C.crimson)
	local crest = banner:CreateTexture(nil, "ARTWORK")
	crest:SetTexture(Kit.MEDIA .. "crest")
	crest:SetSize(52, 52)
	crest:SetPoint("TOPLEFT", banner, "TOPLEFT", 10, -8)
	banner.title = Kit.Text(banner, 15, "goldHi", "LEFT", "OUTLINE")
	banner.title:SetPoint("TOPLEFT", banner, "TOPLEFT", 72, -9)
	banner.title:SetWidth(436)
	banner.where = Kit.Text(banner, 13, "text")
	banner.where:SetPoint("TOPLEFT", banner, "TOPLEFT", 72, -38)
	banner.where:SetWidth(436)
	banner.enemy = Kit.Text(banner, 12, "dim")
	banner.enemy:SetPoint("TOPLEFT", banner, "TOPLEFT", 72, -56)
	banner.enemy:SetWidth(436)

	banner.map = Kit.Button(banner, "Show on Map", 130, 26, "crimson")
	banner.map:SetPoint("BOTTOMLEFT", banner, "BOTTOMLEFT", 12, 10)
	banner.map:SetScript("OnClick", function() ns.Rally.Show(shownId) end)
	banner.aid = Kit.Button(banner, "Ride to Aid", 130, 26, "gold")
	banner.aid:SetPoint("LEFT", banner.map, "RIGHT", 8, 0)
	banner.aid:SetScript("OnClick", function()
		local call = ns.Rally.Get(shownId)
		if not call then return end
		local ok, why = ns.Rally.Respond(shownId, not ns.Rally.AmRiding(call))
		if not ok then ns.Print(why) end
		Draw()
	end)
	local dismiss = Kit.Button(banner, "Dismiss", 90, 26, "plain")
	dismiss:SetPoint("LEFT", banner.aid, "RIGHT", 8, 0)
	dismiss:SetScript("OnClick", function() banner:Hide() end)
	banner.riders = Kit.Text(banner, 11, "dim", "RIGHT")
	banner.riders:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -12, 10)
	banner.riders:SetWidth(132)
	banner.riders:SetHeight(28)
	banner.riders:SetWordWrap(true)
	banner.riders:SetJustifyV("BOTTOM")
end

function Alert.Show(id)
	if not banner then Build() end
	shownId = id
	banner:Show()
	Draw()
	local shown = ns.Uptime()
	banner.shownAt = shown
	ns.After(Config.RALLY_ALERT_SHOWN, function()
		if banner.shownAt == shown then banner:Hide() end
	end)
end

function Alert.Shown()
	return banner ~= nil and banner:IsShown() and shownId or nil
end

local function Incoming(id, loud)
	local call = ns.Rally.Get(id)
	if not call then return end
	local settings = Store.Settings()
	local links = "  " .. Link("map", id, "Show on Map") .. " " .. Link("aid", id, "Ride to Aid") .. " " .. Link("muster", id, "Calls")
	-- the game's own map-pin link : the one that opens the map even in a fight
	local pin = Geo.ChatLink(ns.Rally.Site(call))
	if pin then links = links .. " " .. pin end
	if loud then
		if settings.chatLine then ns.Notify("calls", Sentence(call) .. links) end
		local busy = ns.Notices.Busy()
		if busy then return Alert.Hold(id, busy) end
		if settings.banner then Alert.Show(id) end
		if settings.sound then Compat.Sound("rally") end
	else
		-- old news on arrival (a login, a reload) : listed without the noise
		ns.Notify("calls", "Open call, " .. U.Since(ns.Now() - call.created) .. ": " .. Sentence(call) .. links)
	end
end

-- (0.24.0) A call that comes while the player is busy : no banner, no warning. It waits on the bell (UI\Bell.lua) ;
-- after a moment that passes (Features\Notices.lua), its banner shows if the call is still open.
function Alert.Key(id) return "call:" .. id end

function Alert.Hold(id, busy)
	local call = ns.Rally.Get(id)
	if not call then return end
	if Store.Setting("quietLater") and ns.Notices.Passes(busy) then held[id] = true end
	if Store.Setting("bell") then
		ns.Notices.Add({ key = Alert.Key(id), kind = "call", call = id,
			text = call.owner .. (call.dead and " has fallen and calls for backup" or " calls for backup"),
			open = function()
				held[id] = nil
				Alert.Show(id)
				ns.Hub.Open("muster")
				ns.Fire("OPEN_MUSTER", id)
			end,
			dismiss = function() held[id] = nil end })
		ns.Notices.Chime()
	end
end

function Alert.Held(id) return held[id] == true end

-- Nothing keeps the player busy any more : the newest call kept quiet that is still open shows its banner, once.
-- The others stay on the bell.
local function Free()
	local newest
	for id in pairs(held) do
		local call = ns.Rally.Get(id)
		if call and ns.Rally.State(call) == "open" and (not newest or call.created > newest.created) then newest = call end
	end
	for id in pairs(held) do held[id] = nil end
	if not newest then return end
	ns.Notices.Remove(Alert.Key(newest.id))
	if Store.Setting("banner") then Alert.Show(newest.id) end
end

-- A call that closed leaves the bell, and is no longer waited for.
local function Tidy()
	for id in pairs(held) do
		local call = ns.Rally.Get(id)
		if not call or ns.Rally.State(call) ~= "open" then held[id] = nil end
	end
	for _, notice in ipairs(ns.Notices.List()) do
		if notice.kind == "call" then
			local call = ns.Rally.Get(notice.call)
			if not call or ns.Rally.State(call) ~= "open" then ns.Notices.Remove(notice.key) end
		end
	end
end

local function OnLink(_, link)
	if type(link) ~= "string" then return end
	local action, handle = link:match("^addon:" .. ADDON .. ":([a-z]+):(%d+)")
	-- a call's own links only : other parts print links of their own (Features\Welcome.lua)
	if action ~= "map" and action ~= "aid" and action ~= "muster" then return end
	local call = ns.Rally.ByHandle(handle)
	if not call then return ns.Print("That call is gone.") end
	if action == "map" then
		ns.Rally.Show(call.id)
	elseif action == "aid" then
		local ok, why = ns.Rally.Respond(call.id, true)
		ns.Print(ok and ("You ride to " .. call.owner .. "'s aid.") or why)
	elseif action == "muster" then
		ns.Hub.Open("muster")
		ns.Fire("OPEN_MUSTER", call.id)
	end
end

function Alert.Login()
	ns.Listen("RALLY_INCOMING", Incoming)
	ns.Listen("RALLY_CHANGED", Draw)
	ns.Listen("RALLY_CHANGED", Tidy)
	-- the riders' rough times count down on the banner
	ns.Every(15, function() if banner and banner:IsShown() then Draw() end end)
	ns.Listen("RALLY_EXPIRED", Tidy)
	ns.Listen("NOTICES_FREE", Free)
	ns.Listen("RALLY_RESPONSE", function(id, who, riding)
		ns.Notify("calls", U.ClassText(ns.Roster.Get(who) and ns.Roster.Get(who).class, who) .. (riding and " rides to your aid." or " stands down."))
		if riding and Store.Setting("sound") then Compat.Sound("aid") end
	end)
	ns.Listen("RALLY_SECURED", function(id)
		local call = ns.Rally.Get(id)
		if not call then return end
		if ns.Rally.IsMine(call) then
			ns.Print("You marked the area secured. The call is closed for everyone.")
		else
			ns.Notify("calls", call.owner .. " marked the area secured.")
			if ns.Rally.AmRiding(call) and Store.Setting("sound") then Compat.Sound("secured") end
		end
	end)
	ns.Listen("RALLY_EXPIRED", function(id)
		local call = ns.Rally.Get(id)
		if call and (ns.Rally.IsMine(call) or ns.Rally.AmRiding(call)) then
			ns.Notify("calls", (ns.Rally.IsMine(call) and "Your call" or ("The call from " .. call.owner)) .. " has expired.")
		end
	end)
	ns.Listen("NEWER_VERSION_SEEN", function(who)
		ns.Notify("updates", who .. " runs a newer Dawnwatch whose messages this version cannot read. Update when you can.")
	end)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", OnLink, Alert)
	end
end
