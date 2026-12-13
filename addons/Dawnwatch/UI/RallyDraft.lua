-- Dawnwatch: the rally draft. A small window : where, who (if known), how many, a word, Send. And the small
-- bars that appear by themselves : the note that a call went out because the same player killed the player
-- twice, the question whether a quiet call is secured, and (for those who chose it in Settings) the offer after
-- a death in the open world. None of them shows or stays in a fight : an offer in the middle of combat was
-- tried in 0.10.0 and was in the way.
--
-- What it fills in by itself (Settings, Automatic) : the place ; how many enemies, counted from the hostile
-- players in view ; and the attacker, when one of them is aiming at the player. Each can be changed by hand,
-- and what was changed by hand is left alone.
--
-- Two things it is careful about :
--   * the place is taken once, when the draft opens (or when the player presses one of the two place buttons),
--     and then left alone. A draft opened on a death holds the place of the death ; releasing the spirit or
--     running back does not move it.
--   * from here nothing is sent without a click of the player's own. Send arms the button for a few seconds
--     and the second click sends (one click, for those who chose that in Settings) ; an offer's Call Now is
--     that click. The one call that goes out by itself is Features\Rally.lua's ("killed twice").
local ADDON, ns = ...

local Config, U, Kit, Geo, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Geo, ns.Store, ns.Compat
local C = Kit.C

local Draft = ns.Part("RallyDraft")

local window, offer
local state = {}          -- site, dead, enemy (a watch entry or nil), count, auto (the count follows what is seen),
                          -- byHand (the player chose the enemy), unpicked (the player chose nobody)
local WIDTH = 400

-- "Grukk (Rogue 42)", and on a button the mark of TrueSpy's kill-on-sight list after it.
local function EnemyLabel(entry, plain)
	local detail = {}
	if U.ClassName(entry.class) then detail[#detail + 1] = U.ClassName(entry.class) end
	if entry.level then detail[#detail + 1] = tostring(entry.level) end
	return entry.name .. (#detail > 0 and (" (" .. table.concat(detail, " ") .. ")") or "") .. (not plain and ns.Bridges.IsKos(entry.name) and "  KOS" or "")
end

-- What Dawnwatch can tell of the enemy by itself : how many, and who (an entry of the watch list or nil).
-- `fell` : for a call from the place of a death, where the view has emptied since.
local function Seen(fell)
	local near = ns.Watch.Near()
	local count, who = near.count, near.aimed
	if not who and #near.named == 1 then who = near.named[1] end
	local death = fell and ns.Watch.LastDeath() or nil
	if death then
		count = math.max(count, tonumber(death.count) or 0)
		-- who was on the player then : the death recap's word where there is one (none, after a death by creatures)
		local likely = death.recap and (type(death.on) == "table" and death.on[1]) or (not death.recap and (death.aimer or death.likely)) or nil
		if death.pve then who = nil elseif likely and (not who or death.recap) then who = ns.Watch.Get(likely) or who end
	end
	return math.min(count, 40), who
end

local function Disarm()
	state.armed = nil
	if window then
		window.send:SetStyle("gold")
		window.send:SetLabel(ns.Rally.Mine() and "Send Update" or "Send to Guild")
	end
end

local function CountText()
	if state.count == 0 then return "unknown" end
	if state.auto then return state.count .. " seen" end
	return state.count >= 5 and "5 or more" or tostring(state.count)
end

local function Draw()
	if not window or not window:IsShown() then return end
	local mine = ns.Rally.Mine()
	window.title:SetText(mine and "Update your call" or "Rally for backup")
	local site = state.site
	if site then
		window.where:SetText(Geo.Describe(site, true))
		window.whereNote:SetText(state.dead and ("Where you fell, " .. U.Since(ns.Now() - (site.at or ns.Now())) .. ". It stays there if you release or move.")
			or "Where you stood when this opened.")
		Kit.Colour(window.where, "goldHi")
	else
		window.where:SetText("No map position here")
		window.whereNote:SetText("Rally calls are for the open world: inside an instance there is no place to send.")
		Kit.Colour(window.where, "warn")
	end
	local death = ns.Rally.DeathSite()
	window.fell:SetShown(death ~= nil)
	window.fell:SetStyle(state.dead and "crimson" or "plain")
	window.stand:SetStyle(not state.dead and "crimson" or "plain")

	-- counted and picked for the player, until they do it themselves ; the count only grows while the draft
	-- is open (enemies out of sight have not left)
	if state.auto then
		local count, who = Seen(state.dead)
		state.count = math.max(state.count, count)
		if not state.enemy and not state.unpicked and who then state.enemy = who end
		if state.enemy and state.count == 0 then state.count = 1 end
	end

	-- hostile players seen lately, to pick from ; none need be picked
	local recent = ns.Watch.Recent(Config.ENEMY_RECENT)
	if state.enemy then
		-- the enemy already chosen is always among the four shown, first
		local shown = { state.enemy }
		for _, entry in ipairs(recent) do
			if entry.name ~= state.enemy.name then shown[#shown + 1] = entry end
		end
		recent = shown
	end
	for index, button in ipairs(window.enemies) do
		local entry = recent[index]
		button.entry = entry
		if entry then
			button:SetLabel(EnemyLabel(entry))
			button:SetStyle(state.enemy and state.enemy.name == entry.name and "crimson" or "plain")
			button:Show()
		else
			button:Hide()
		end
	end
	window.noEnemies:SetShown(#recent == 0)
	window.count:SetText(CountText())
	window.chat:Set(Store.Setting("rallyChat"))

	local wait = ns.Rally.Cooldown()
	local status, colour = Store.Setting("rallyQuick") and "One click sends (Settings, Automatic)." or "Nothing is sent until you confirm.", "dim"
	if not ns.Guild() then
		status, colour = "You are not in a guild.", "bad"
	elseif ns.Comms.held then
		status, colour = "The game is holding guild messages back right now. Your call will go out the moment it may.", "warn"
	elseif wait > 0 then
		status, colour = "You called a moment ago. You can send again in " .. wait .. " s.", "warn"
	elseif state.armed then
		status, colour = "Click again to call the guild.", "goldHi"
	end
	window.status:SetText(status)
	Kit.Colour(window.status, colour)
	window.send:SetOn(site ~= nil and ns.Guild() ~= nil and wait == 0)
	window.secure:SetShown(mine ~= nil)
end

local function UseHere()
	local site = Geo.Here()
	state.site, state.dead = site, false
	Disarm()
	Draw()
end

local function UseDeath()
	local death = ns.Rally.DeathSite()
	if not death then return end
	state.site = { map = death.map, x = death.x, y = death.y, place = death.place, at = death.at }
	state.dead = true
	Disarm()
	Draw()
end

-- A call went out : say so, and say it in guild chat too when the player chose that. `shown` : open the
-- Muster board on it (the draft does ; an offer's one click in the middle of a fight does not).
local function Sent(id, site, shown)
	ns.Print("Your call is out: " .. Geo.Describe(site, true) .. ". " .. (shown and "The Calls page shows who rides." or "/dw muster shows who rides."))
	if Store.Setting("rallyChat") then
		local how, _, sentence = ns.Rally.Say(id)
		if how ~= "sent" and sentence then ns.Print(sentence) end
	end
	if shown then
		ns.Hub.Open("muster")
		ns.Fire("OPEN_MUSTER", id)
	end
end

local function Send()
	if not state.armed and not Store.Setting("rallyQuick") then
		state.armed = ns.Uptime()
		window.send:SetStyle("crimson")
		window.send:SetLabel("Confirm: Call the Guild")
		local armed = state.armed
		ns.After(Config.RALLY_CONFIRM_WINDOW, function()
			if state.armed == armed then
				Disarm()
				Draw()
			end
		end)
		return Draw()
	end
	local typed = U.Clean(window.name:GetText(), 24)
	local enemy
	if typed ~= "" then
		local known = ns.Watch.Get(typed)
		enemy = { name = typed, class = known and known.class, level = known and known.level }
	elseif state.enemy then
		enemy = { name = state.enemy.name, class = state.enemy.class, level = state.enemy.level }
	end
	local count = state.count
	if count == 0 and enemy then count = 1 end
	local site = state.site
	local id, why = ns.Rally.Call({ site = site, dead = state.dead, enemy = enemy, count = count, note = window.note:GetText() })
	Disarm()
	if not id then
		ns.Print(why)
		return Draw()
	end
	-- naming the enemy in a call sent from the place of the death counts that death against them : when the
	-- player named them, not when Dawnwatch picked a likely one
	if state.dead and enemy and (state.byHand or typed ~= "") then ns.Watch.NameKiller(enemy.name) end
	window:Hide()
	Sent(id, site, true)
end

-- One click : the call goes out with what Dawnwatch can tell by itself. For the offers.
local function CallNow(fell)
	local death = fell and ns.Rally.DeathSite() or nil
	local site = death and { map = death.map, x = death.x, y = death.y, place = death.place } or Geo.Here()
	if not site then return ns.Print("There is no map position to send.") end
	local count, who = Seen(death ~= nil)
	local enemy = who and { name = who.name, class = who.class, level = who.level } or nil
	if count == 0 and enemy then count = 1 end
	local id, why = ns.Rally.Call({ site = site, dead = death ~= nil, enemy = enemy, count = count, note = "" })
	if not id then return ns.Print(why) end
	Sent(id, site, false)
end

local function Build()
	-- the game's own window : its title bar says what the draft is for
	window = Kit.Window("DawnwatchDraft", WIDTH, 374, "Rally for backup")
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	window:SetFrameStrata("DIALOG")
	window:SetFrameLevel(60)
	window:SetToplevel(true)
	window:Hide()
	window.title = window.dwTitle

	local y = -(window.dwTop + 12)
	window:SetHeight(374 - (48 + y))
	local function Heading(text)
		local heading = Kit.Heading(window, text)
		heading:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
		y = y - 16
		return heading
	end

	Heading("Where")
	window.where = Kit.Text(window, 14, "goldHi")
	window.where:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	window.where:SetWidth(WIDTH - 24)
	y = y - 18
	window.whereNote = Kit.Text(window, 11, "dim")
	window.whereNote:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	window.whereNote:SetWidth(WIDTH - 24)
	y = y - 18
	window.stand = Kit.Button(window, "Where I Stand", 130, 22, "plain")
	window.stand:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	window.stand:SetScript("OnClick", UseHere)
	window.fell = Kit.Button(window, "Where I Fell", 130, 22, "plain")
	window.fell:SetPoint("LEFT", window.stand, "RIGHT", 6, 0)
	window.fell:SetScript("OnClick", UseDeath)
	y = y - 34

	Heading("Attacker (optional)")
	window.enemies = {}
	for index = 1, 4 do
		local button = Kit.Button(window, "", (WIDTH - 30) / 2, 22, "plain")
		button:SetPoint("TOPLEFT", window, "TOPLEFT", 12 + ((index - 1) % 2) * ((WIDTH - 30) / 2 + 6), y - math.floor((index - 1) / 2) * 26)
		button:SetScript("OnClick", function(self)
			if not self.entry then return end
			local same = state.enemy and state.enemy.name == self.entry.name
			state.enemy = not same and self.entry or nil
			-- chosen by hand from here on : nobody is picked for the player again
			state.byHand, state.unpicked = not same, same
			if state.enemy and state.count == 0 then state.count = 1 end
			Disarm()
			Draw()
		end)
		window.enemies[index] = button
	end
	window.noEnemies = Kit.Text(window, 11, "dim")
	window.noEnemies:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y - 4)
	window.noEnemies:SetWidth(WIDTH - 24)
	window.noEnemies:SetWordWrap(true)
	window.noEnemies:SetText("No hostile player seen in the last few minutes. This client only shows an addon the enemies you target, mouse over or see a nameplate of. You can still call.")
	y = y - 56
	window.name = Kit.Edit(window, 190, 22, "enemy", "or type a name", 24)
	window.name:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	window.name.dwOnChange = function() Disarm() end
	local fewer = Kit.Button(window, "-", 22, 22, "plain")
	fewer:SetPoint("LEFT", window.name, "RIGHT", 14, 0)
	window.count = Kit.Text(window, 12, "text", "CENTER")
	window.count:SetPoint("LEFT", fewer, "RIGHT", 4, 0)
	window.count:SetWidth(72)
	local more = Kit.Button(window, "+", 22, 22, "plain")
	more:SetPoint("LEFT", window.count, "RIGHT", 4, 0)
	Kit.Tip(more, "How many enemies", "Counted for you from the hostile players in view (\"seen\"). Minus and plus set it yourself; leave it at unknown if you cannot tell.")
	Kit.Tip(fewer, "How many enemies", "Counted for you from the hostile players in view (\"seen\"). Minus and plus set it yourself; leave it at unknown if you cannot tell.")
	-- set by hand : from then on the number is the player's own
	fewer:SetScript("OnClick", function()
		state.auto = false
		state.count = math.max(0, math.min(state.count, 5) - 1)
		Draw()
	end)
	more:SetScript("OnClick", function()
		state.auto = false
		state.count = math.min(5, state.count + 1)
		Draw()
	end)
	y = y - 32

	Heading("A word for the guild (optional)")
	window.note = Kit.Edit(window, WIDTH - 24, 22, "note", "for example: two rogues at the bridge", 60)
	window.note:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	y = y - 30

	window.chat = Kit.Check(window, "Also say it in guild chat", function(value) Store.Set("rallyChat", value) end)
	window.chat:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	Kit.Tip(window.chat, "Also say it in guild chat", "The call always goes to guildmates who run Dawnwatch. With this ticked your click also says one line in guild chat, for those who do not: where, and the enemy. It stays ticked for your next call.")
	y = y - 24

	window.status = Kit.Text(window, 11, "dim")
	window.status:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
	window.status:SetWidth(WIDTH - 24)
	window.status:SetWordWrap(true)

	window.send = Kit.Button(window, "Send to Guild", 190, 32, "gold")
	window.send:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -12, 10)
	window.send:SetScript("OnClick", Send)
	window.secure = Kit.Button(window, "Area Secured", 130, 26, "plain")
	window.secure:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 12, 13)
	window.secure:SetScript("OnClick", function()
		local mine = ns.Rally.Mine()
		if not mine then return end
		local ok, why = ns.Rally.Secure(mine.id)
		if not ok then ns.Print(why) end
		window:Hide()
	end)
	Kit.Tip(window.secure, "Area Secured", "Closes your open call for everyone.")
	window:SetScript("OnHide", function() state.armed = nil end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "DawnwatchDraft") end
end

-- Open the draft. options : { fell = true } to start from the place of the death, { enemy = watch entry }.
function Draft.Open(options)
	options = options or {}
	if not window then Build() end
	local mine = ns.Rally.Mine()
	state.armed, state.enemy, state.count = nil, options.enemy, options.enemy and 1 or 0
	state.auto, state.byHand, state.unpicked = Store.Setting("rallyCount") and true or false, options.enemy ~= nil, false
	if mine then
		-- an update starts from what the call says
		state.count = mine.count or 0
		if not state.enemy and mine.enemy ~= "" then
			state.enemy = ns.Watch.Get(mine.enemy) or { name = mine.enemy, class = mine.class ~= "-" and mine.class or nil, level = (mine.level or 0) > 0 and mine.level or nil }
		end
	end
	window.name:SetText("")
	window.note:SetText(mine and mine.note or "")
	local death = ns.Rally.DeathSite()
	window:Show()
	if death and (options.fell or Compat.IsDead()) then UseDeath() else UseHere() end
	if offer then offer:Hide() end
	Disarm()
	Draw()
end

function Draft.IsOpen()
	return window ~= nil and window:IsShown()
end

function Draft.Close()
	if window then window:Hide() end
end

-- What the draft would send as its place, its count and its enemy's name (for the tests).
function Draft.Site()
	return state.site, state.dead
end

function Draft.Enemy()
	return state.count, state.enemy and state.enemy.name or nil, state.auto
end

------------------------------------------------------------------------------------------------------------
-- The bars : small, at the top of the screen, easy to ignore, gone by themselves, and gone when a fight starts.
--   death   the player fell in the open world (only for those who chose to be asked)
--   called  a call went out by itself : the same hostile player was on the player at two deaths
--   quiet   the player's own call is open and no enemy has been seen for a while

local offerKind

local function BuildOffer()
	offer = Kit.Panel(UIParent, C.bg, C.gold, "DawnwatchOffer")
	offer:SetClampedToScreen(true) -- on any screen, never off its edge
	offer:SetSize(450, 62)
	offer:SetPoint("TOP", UIParent, "TOP", 0, -210)
	offer:SetFrameStrata("DIALOG")
	offer:SetFrameLevel(40)
	offer:Hide()
	offer.text = Kit.Text(offer, 12, "text")
	offer.text:SetPoint("TOPLEFT", offer, "TOPLEFT", 12, -8)
	offer.text:SetWidth(426)
	offer.text:SetWordWrap(true)
	offer.text:SetJustifyV("TOP")
	offer.now = Kit.Button(offer, "Call Now", 110, 24, "gold")
	offer.now:SetPoint("BOTTOMLEFT", offer, "BOTTOMLEFT", 12, 8)
	offer.now:SetScript("OnClick", function()
		offer:Hide()
		CallNow(offerKind == "death")
	end)
	Kit.Tip(offer.now, "Call now", "One click: the call goes to the guild with the place, the enemies counted and the attacker when one is known.")
	offer.draft = Kit.Button(offer, "Rally for Backup", 150, 24, "plain")
	offer.draft:SetPoint("LEFT", offer.now, "RIGHT", 8, 0)
	offer.draft:SetScript("OnClick", function()
		offer:Hide()
		Draft.Open({ fell = offerKind == "death" })
	end)
	Kit.Tip(offer.draft, "Rally for backup", "Opens the draft, to look it over or add a word before it is sent.")
	offer.secure = Kit.Button(offer, "Area Secured", 130, 24, "gold")
	offer.secure:SetPoint("BOTTOMLEFT", offer, "BOTTOMLEFT", 12, 8)
	offer.secure:SetScript("OnClick", function()
		offer:Hide()
		local mine = ns.Rally.Mine()
		if not mine then return end
		local ok, why = ns.Rally.Secure(mine.id)
		if not ok then ns.Print(why) end
	end)
	offer.no = Kit.Button(offer, "Not Now", 90, 24, "plain")
	offer.no:SetPoint("BOTTOMRIGHT", offer, "BOTTOMRIGHT", -12, 8)
	offer.no:SetScript("OnClick", function() offer:Hide() end)
end

local function ShowOffer(kind, text, stays)
	if not offer then BuildOffer() end
	offerKind = kind
	offer:SetHeight(kind == "called" and 78 or 62) -- that one says who and why : two lines
	offer.text:SetText(text)
	offer.now:SetShown(kind == "death")
	offer.draft:SetShown(kind == "death")
	offer.secure:SetShown(kind ~= "death")
	offer.secure:SetLabel(kind == "called" and "Call It Off" or "Area Secured")
	offer.no:SetLabel((kind == "quiet" and "Not Yet") or (kind == "called" and "OK") or "Not Now")
	offer:Show()
	local shown = ns.Uptime()
	offer.shownAt = shown
	ns.After(stays, function()
		if offer.shownAt == shown then offer:Hide() end
	end)
end

-- Asked after a death, for those who chose to be : once the game's death recap has been looked at, so that
-- "only when players killed me" can mean it. Where the recap says nothing, hostile players seen stand in.
local function Offer(death)
	local site = ns.Rally.DeathSite()
	if not site or type(death) ~= "table" or not death.map or not ns.Guild() then return end
	if death.safe then return end -- a neutral town : nothing asks there
	local when = Store.Setting("deathAsk")
	if when ~= "always" and when ~= "seen" then return end
	if when == "seen" and (death.pve or (not death.pvp and #ns.Watch.Recent(90) == 0)) then return end
	if Draft.IsOpen() or Draft.OfferShown() or Compat.InCombat() or not Compat.IsDead() then return end
	ShowOffer("death", "You fell at " .. Geo.Describe(site) .. ". Call the guild for backup?", Config.DEATH_OFFER_SHOWN)
end

-- A call went out by itself : the player is told, with the one button that takes it back. It replaces an offer
-- that was asking about the same death.
local function Called(id, name)
	local mine = ns.Rally.Mine()
	if not mine or mine.id ~= id then return end
	local entry = ns.Watch.Get(name)
	ShowOffer("called", (entry and EnemyLabel(entry, true) or name) .. (ns.Bridges.IsKos(name) and ", on your kill-on-sight list," or "")
		.. " was on you at your last two deaths. Your call for backup is out.", Config.CALLED_SHOWN)
end

local function Quiet(id)
	local mine = ns.Rally.Mine()
	if not mine or mine.id ~= id or Draft.IsOpen() or Draft.OfferShown() or Compat.InCombat() then return end
	ShowOffer("quiet", "No enemy seen for " .. U.Span(Config.SECURE_QUIET) .. ". Is the area secured? Your call is still open.", Config.SECURE_OFFER_SHOWN)
end

function Draft.OfferShown()
	return offer ~= nil and offer:IsShown()
end

-- "death", "called" or "quiet" while a bar is on screen.
function Draft.OfferKind()
	return Draft.OfferShown() and offerKind or nil
end

function Draft.Login()
	ns.Listen("PLAYER_DIED", function(site)
		-- a draft already open keeps its own place ; only its "Where I Fell" button appears
		if site and Draft.IsOpen() then Draw() end
	end)
	ns.Listen("DEATH_READ", Offer)
	ns.Listen("RALLY_BY_ITSELF", Called)
	ns.Listen("RALLY_QUIET", Quiet)
	ns.Listen("RALLY_CHANGED", function()
		-- a call that was closed needs no answer any more
		if (offerKind == "quiet" or offerKind == "called") and Draft.OfferShown() and not ns.Rally.Mine() then offer:Hide() end
	end)
	-- nothing of this stays on screen in a fight
	ns.OnEvent("PLAYER_REGEN_DISABLED", function()
		if Draft.OfferShown() then offer:Hide() end
	end)
	for _, signal in ipairs({ "COMMS_HELD", "WATCH_CHANGED", "RALLY_CHANGED", "SETTING_CHANGED" }) do
		ns.Listen(signal, Draw)
	end
	ns.Every(1, function()
		if window and window:IsShown() and ns.Rally.Cooldown() >= 0 then Draw() end
	end)
end
