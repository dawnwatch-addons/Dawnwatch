-- Dawnwatch: rally calls. A guildmate under attack calls ; the guild sees where ; some ride to aid ; the
-- caller marks the area secured. This file is the state and its rules ; the windows are in UI\.
--
-- A call, as kept and saved (per guild) :
--   { id, owner, rev, status = "O" open | "S" secured, created, ttl, map, x, y, place, dead, count, level,
--     class, enemy, note, resp = { [name] = { rev, riding, at } }, heard = { [name] = true }, got, securedAt,
--     superseded, delivered, test }
--
-- The rules, all of which hold whatever order messages arrive in :
--   * the owner of a call is the name inside its id, and a call is only taken from the sender of that name.
--     So nobody can open, change or secure a call in another's name.
--   * a response is the sender's own : "riding" and "stood down" are recorded under the name the game gave.
--   * every change carries a revision that only grows. An older or equal revision is ignored, so repeats and
--     late arrivals change nothing. Secured is final : nothing reopens a secured call.
--   * a call is open until its owner secures it or until `ttl` seconds after the owner's last revision
--     (revisions follow the realm's clock). Nobody sends "expired" : every client works it out the same way.
--   * a caller has one open call at a time : a newer call from the same caller closes the older one.
local ADDON, ns = ...

local Config, U, P, Comms, Geo, Store, Compat = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Geo, ns.Store, ns.Compat

local Rally = ns.Part("Rally")

local calls = {}          -- id -> call ; the guild's saved table once the guild is known
local pending = {}        -- id of a call not heard of yet -> { [sender] = { rev, riding, at } }
local asked = {}          -- id -> game time a sync was last asked for it
local resent = {}         -- "R:id" / "A:id" -> game time it was last re-announced
local handles, byHandle, lastHandle = {}, {}, 0
local lastAnnounce = -1000
Rally.rejected = {}       -- reason -> count, for /dw diag and the tests

local function Reject(reason)
	Rally.rejected[reason] = (Rally.rejected[reason] or 0) + 1
end

------------------------------------------------------------------------------------------------------------
-- Reading

function Rally.Get(id)
	return calls[id]
end

function Rally.EndsAt(call)
	return call.rev + call.ttl
end

-- "open", "secured" or "expired"
function Rally.State(call, now)
	if call.status == "S" then return "secured" end
	if (now or ns.Now()) >= Rally.EndsAt(call) then return "expired" end
	return "open"
end

function Rally.IsMine(call)
	return call.owner == ns.Me()
end

-- The player's own open call, if any.
function Rally.Mine()
	local me, now = ns.Me(), ns.Now()
	for _, call in pairs(calls) do
		if call.owner == me and not call.test and Rally.State(call, now) == "open" then return call end
	end
	return nil
end

-- Who is riding to a call, by name.
function Rally.Riders(call)
	local out = {}
	for name, response in pairs(call.resp or {}) do
		if response.riding then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

-- How fast the player gets about, in yards a second (0.32.0, rough) : the mount they sit on as itself ; else a
-- riding mount from Config.ETA_MOUNT_LEVEL, on foot below it.
function Rally.Speed()
	if Compat.Plain(Compat.Try(IsMounted)) == true then
		local _, run = Compat.Try(GetUnitSpeed, "player")
		run = Compat.Plain(run)
		if type(run) == "number" and run > Config.ETA_WALK then return run end
	end
	local level = Compat.Plain(Compat.Try(UnitLevel, "player"))
	if type(level) == "number" and level >= Config.ETA_MOUNT_LEVEL then return Config.ETA_MOUNT end
	return Config.ETA_WALK
end

-- The player's rough time to the call, in seconds, by the straight line : nil where the distance cannot be
-- trusted (another continent, an instance, a map whose yards are unknown). Roads, hills and fights make it longer.
function Rally.Eta(call)
	local here = Geo.Here()
	if not here or not Geo.RangeTrusted() then return nil end
	local yards = Geo.Yards(here, Rally.Site(call))
	if not yards then return nil end
	return math.max(1, math.min(7200, math.floor(yards / Rally.Speed() + 0.5)))
end

-- What is left of a rider's rough time, in seconds, counted down from when it was heard ; nil : not known.
function Rally.EtaLeft(call, name)
	local response = call.resp and call.resp[name or ""]
	if not response or not response.riding or not response.eta then return nil end
	return response.eta - (ns.Now() - (response.at or ns.Now()))
end

-- "about 4 min (rough)" ("about 4 min" short) ; nil for nil. It never says anyone arrived : only that they could be
-- there about now.
function Rally.EtaText(seconds, short)
	if not seconds then return nil end
	local text = seconds <= 30 and "about now" or ("about " .. math.max(1, math.floor(seconds / 60 + 0.5)) .. " min")
	return short and text or (text .. " (rough)")
end

function Rally.AmRiding(call)
	local mine = call.resp and call.resp[ns.Me() or ""]
	return mine ~= nil and mine.riding == true
end

function Rally.Site(call)
	return { map = call.map, x = call.x, y = call.y, place = call.place }
end

-- The enemy as a short text : "Grukk (Orc Rogue 42) +2", or nil when nothing is known.
function Rally.EnemyText(call, coloured)
	local parts = {}
	if call.enemy and call.enemy ~= "" then
		local name = coloured and U.ClassText(call.class, call.enemy) or call.enemy
		local detail = {}
		if U.ClassName(call.class) then detail[#detail + 1] = U.ClassName(call.class) end
		if (call.level or 0) > 0 then detail[#detail + 1] = tostring(call.level) end
		parts[#parts + 1] = #detail > 0 and (name .. " (" .. table.concat(detail, " ") .. ")") or name
		if (call.count or 0) > 1 then parts[#parts + 1] = "+" .. (call.count - 1) end
	elseif (call.count or 0) > 0 then
		parts[#parts + 1] = call.count .. (call.count == 1 and " enemy" or " enemies")
	end
	if #parts == 0 then return nil end
	return table.concat(parts, " ")
end

-- Every call still worth showing : open ones first, newest first, then the closed.
function Rally.List()
	local now, out = ns.Now(), {}
	for _, call in pairs(calls) do out[#out + 1] = call end
	table.sort(out, function(a, b)
		local openA, openB = Rally.State(a, now) == "open", Rally.State(b, now) == "open"
		if openA ~= openB then return openA end
		if a.created ~= b.created then return a.created > b.created end
		return a.id < b.id
	end)
	return out
end

-- A short number for a call, for links in chat (an id has letters a link would choke on).
function Rally.Handle(id)
	if not handles[id] then
		lastHandle = lastHandle + 1
		handles[id], byHandle[lastHandle] = lastHandle, id
	end
	return handles[id]
end

function Rally.ByHandle(handle)
	return calls[byHandle[tonumber(handle) or 0] or ""]
end

------------------------------------------------------------------------------------------------------------
-- The player's own actions

local function Changed(id, what)
	-- a closed call is not pointed at any more : neither Dawnwatch's ring nor the game's waypoint (0.18.4)
	if what == "secured" or what == "expired" or what == "removed" then
		ns.Pins.Unfocus("rally:" .. id)
		local call = calls[id]
		if call then Geo.ClearWaypointAt(Rally.Site(call)) end
	end
	ns.Fire("RALLY_CHANGED", id, what)
	ns.Fire("PINS_CHANGED")
end

local function Announce(call, fresh)
	return Comms.Send("R", {
		id = call.id, rev = call.rev, status = call.status, created = call.created, ttl = call.ttl,
		map = call.map, x = call.x, y = call.y, dead = call.dead, count = call.count, level = call.level,
		class = call.class, enemy = call.enemy, place = call.place, note = call.note,
	}, { prio = 1, key = "R:" .. call.id, unique = true })
end

-- How long until the player may announce again : 0 when now.
function Rally.Cooldown()
	return math.max(0, math.ceil(Config.RALLY_COOLDOWN - (ns.Uptime() - lastAnnounce)))
end

-- Call the guild, or update the player's open call. draft = { site = { map, x, y, place }, dead, enemy =
-- { name, class, level } or nil, count, note }. Returns the call's id, or nil and why.
function Rally.Call(draft, force)
	local me = ns.Me()
	if not me or not ns.Guild() then return nil, "You are not in a guild." end
	local site = draft.site
	if not (site and Geo.Valid(site.map, site.x, site.y)) then return nil, "There is no map position to send." end
	if not force and Rally.Cooldown() > 0 then
		return nil, "You called a moment ago. Wait " .. Rally.Cooldown() .. " s."
	end
	local now = ns.Now()
	local call = Rally.Mine()
	local fresh = call == nil
	if fresh then
		local nonce = (tonumber(Store.Char().revs.nonce) or 0) + 1
		Store.Char().revs.nonce = nonce
		call = { id = P.MakeId(me, now, nonce), owner = me, created = now, resp = {}, heard = {}, got = now }
	end
	call.rev = Store.NextRev("rally")
	call.status = "O"
	call.ttl = U.Clamp(Store.Setting("rallyLifetime"), Config.RALLY_LIFETIME_MIN, Config.RALLY_LIFETIME_MAX)
	call.map, call.x, call.y = site.map, site.x, site.y
	call.place = U.Clean(site.place or "", 28)
	call.dead = draft.dead and true or false
	local enemy = draft.enemy
	call.enemy = enemy and U.Clean(enemy.name or "", 24) or ""
	call.class = enemy and U.CLASSES[enemy.class or ""] and enemy.class or "-"
	call.level = enemy and U.Clamp(math.floor(tonumber(enemy.level) or 0), 0, 99) or 0
	call.count = U.Clamp(math.floor(tonumber(draft.count) or (call.enemy ~= "" and 1 or 0)), 0, 40)
	call.note = U.Clean(draft.note or "", 60)
	call.delivered = false

	local sent, why = Announce(call)
	if not sent then return nil, "The call could not be sent: " .. tostring(why) .. "." end
	calls[call.id] = call
	lastAnnounce = ns.Uptime()
	Changed(call.id, fresh and "opened" or "updated")
	return call.id
end

-- A call as one line of guild chat, for guildmates without Dawnwatch : plain words, no colours or links.
-- "Backup needed at Stranglethorn Vale 45.2, 61.0 (Nesingwary's Expedition). Enemy: Grukk (Rogue 42) +2. "at the bridge""
function Rally.ChatText(call)
	local text = (call.dead and "I fell at " or "Backup needed at ") .. Geo.Describe(Rally.Site(call), true) .. (call.dead and " and need backup." or ".")
	local enemy = Rally.EnemyText(call)
	if enemy then text = text .. " Enemy: " .. enemy .. "." end
	if call.note and call.note ~= "" then text = text .. " \"" .. call.note .. "\"" end
	return U.Bytes(U.Clean(text), 250)
end

-- Say the player's own open call in guild chat. Only ever from a click. Returns what Chat.Send returns.
function Rally.Say(id)
	local call = calls[id]
	if not call or not Rally.IsMine(call) then return nil, "gone", "That call is gone." end
	return ns.Chat.Send(Rally.ChatText(call))
end

-- The draft a call was made from, to send it again with something changed.
local function DraftOf(call)
	return { site = Rally.Site(call), dead = call.dead, count = call.count, note = call.note,
		enemy = call.enemy ~= "" and { name = call.enemy, class = call.class, level = call.level } or nil }
end

-- More enemies are in view than the player's open call says : the call is brought up to date, by itself, a
-- few times a minute at most. Only ever upwards : enemies out of sight have not left.
local followedAt = -1000
function Rally.Follow()
	if not Store.Setting("rallyFollow") then return false end
	local mine = Rally.Mine()
	if not mine or Rally.Cooldown() > 0 or ns.Uptime() - followedAt < Config.FOLLOW_GAP then return false end
	local seen = math.min(ns.Watch.Near().now, 40)
	if seen <= (mine.count or 0) then return false end
	local draft = DraftOf(mine)
	draft.count = seen
	followedAt = ns.Uptime()
	if not Rally.Call(draft) then return false end
	ns.Notify("calls", "Your call now says " .. seen .. " enemies.")
	return true
end

-- The one call Dawnwatch makes without a click (the maker's word after the first evening in the game : a call
-- belongs to being hunted, not to every fight). The player died in the open world and the same hostile player was on them
-- at an earlier death not long ago : the call goes out from the place of this death, with that player's name
-- and how many were about. Not when a call of the player's is open already, nor while they are writing one.
-- It is never said in guild chat : a chat line needs the player's own click.
Rally.REPEAT_NOTE = "Killed twice by the same player."

local function Hunted(name, death)
	if not Store.Setting("rallyRepeat") or not ns.Guild() then return end
	if type(death) ~= "table" or not Geo.Valid(death.map, death.x, death.y) then return end -- an instance : no place to send
	local entry = ns.Watch.Get(name)
	local draft = { site = { map = death.map, x = death.x, y = death.y, place = death.place }, dead = true,
		enemy = { name = name, class = entry and entry.class, level = entry and entry.level },
		count = math.max(tonumber(death.count) or 0, 1), note = Rally.REPEAT_NOTE }
	local function Go(again)
		if Rally.Mine() or ns.RallyDraft.IsOpen() then return end
		local wait = Rally.Cooldown()
		if wait > 0 then
			-- the player announced something a moment ago : once that pause is over, and only once
			if again then ns.After(wait + 0.5, function() Go(false) end) end
			return
		end
		local id = Rally.Call(draft)
		if not id then return end
		ns.Notify("calls", name .. " was on you at your last two deaths: Dawnwatch has called the guild for backup at " .. Geo.Describe(draft.site, true)
			.. ". /dw secure calls it off; /dw automatic has the switch.")
		ns.Fire("RALLY_BY_ITSELF", id, name)
	end
	Go(true)
end

-- Area Secured : the caller closes the call for everyone.
function Rally.Secure(id)
	local call = calls[id]
	if not call then return false, "That call is gone." end
	if call.test then
		call.status, call.securedAt = "S", ns.Now()
		Changed(id, "secured")
		return true
	end
	if not Rally.IsMine(call) then return false, "Only the caller can mark a call secured." end
	if Rally.State(call) ~= "open" then return false, "That call is closed already." end
	call.status, call.securedAt = "S", ns.Now()
	call.rev = Store.NextRev("rally")
	Announce(call)
	Changed(id, "secured")
	ns.Fire("RALLY_SECURED", id)
	return true
end

-- Ride to Aid (riding = true) or Stand Down (false).
function Rally.Respond(id, riding)
	local call = calls[id]
	local me = ns.Me()
	if not call or not me then return false, "That call is gone." end
	if Rally.IsMine(call) then return false, "This is your own call." end
	if Rally.State(call) ~= "open" then return false, "That call is closed." end
	riding = riding and true or false
	local response = { rev = Store.NextRev("response"), riding = riding, at = ns.Now(), eta = riding and Rally.Eta(call) or nil }
	call.resp = call.resp or {}
	if not call.test then
		local sent, why = Comms.Send("A", { id = id, rev = response.rev, riding = riding, eta = response.eta }, { prio = 1, key = "A:" .. id })
		if not sent then return false, "Your answer could not be sent: " .. tostring(why) .. "." end
	end
	call.resp[me] = response
	Changed(id, "response")
	return true
end

-- Show on Map.
function Rally.Show(id)
	local call = calls[id]
	if not call then return nil end
	local title = (call.owner or "A guildmate") .. " calls for backup"
	local result = Geo.Show(Rally.Site(call), "rally:" .. id, title)
	ns.Print(Geo.ShowReport(Rally.Site(call), result))
	return result
end

-- A call that never leaves this client, to see the alert and the pin without a second character.
function Rally.Test(site, enemy)
	local now = ns.Now()
	local id = P.MakeId("Test Caller", now, math.random(1, 30000))
	calls[id] = {
		id = id, owner = "Test Caller", rev = now, status = "O", created = now, ttl = 300, map = site.map, x = site.x, y = site.y,
		place = site.place or "", dead = false, count = enemy and 1 or 0, level = enemy and enemy.level or 0,
		class = enemy and enemy.class or "-", enemy = enemy and enemy.name or "", note = "A test. Nothing was sent to the guild.",
		resp = {}, heard = {}, got = now, test = true,
	}
	ns.Fire("RALLY_INCOMING", id, true)
	Changed(id, "opened")
	return id
end

------------------------------------------------------------------------------------------------------------
-- What the guild sends

local function Supersede(owner, keep)
	local now = ns.Now()
	for id, other in pairs(calls) do
		if id ~= keep.id and other.owner == owner and not other.test and other.status == "O" then
			if other.created < keep.created or (other.created == keep.created and id < keep.id) then
				other.status, other.securedAt, other.superseded = "S", now, true
				Changed(id, "secured")
			elseif keep.status == "O" then
				keep.status, keep.securedAt, keep.superseded = "S", now, true
			end
		end
	end
end

local function Heard(call)
	-- a few receipts go back so the caller knows the call got through ; not one from everybody
	ns.After(ns.Random(0.5, 5), function()
		if calls[call.id] ~= call or Rally.State(call) ~= "open" then return end
		if U.Count(call.heard or {}) >= Config.RALLY_HEARD_CAP then return end
		Comms.Send("K", { id = call.id }, { prio = 3, key = "K:" .. call.id })
	end)
end

Comms.On("R", function(data, sender)
	if P.OwnerOf(data.id) ~= sender then return Reject("not the owner") end
	local now = ns.Now()
	if data.created > now + Config.RALLY_FUTURE_SLACK or data.rev > now + Config.RALLY_FUTURE_SLACK then return Reject("dated ahead") end
	if data.rev < data.created then return Reject("revision before creation") end
	if data.rev + data.ttl + Config.RALLY_HISTORY < now then return Reject("too old") end

	local call = calls[data.id]
	local fresh = call == nil
	if call then
		if data.rev <= call.rev then return Reject("not newer") end
		if call.status == "S" and data.status == "O" then return Reject("already secured") end
	else
		call = { id = data.id, owner = sender, resp = {}, heard = {}, got = now }
		calls[data.id] = call
	end
	local was = call.status
	call.rev, call.status, call.created, call.ttl = data.rev, data.status, data.created, data.ttl
	call.map, call.x, call.y, call.place = data.map, data.x, data.y, data.place
	call.dead, call.count, call.level, call.class = data.dead, data.count, data.level, data.class
	call.enemy, call.note = data.enemy, data.note
	if call.status == "S" and not call.securedAt then call.securedAt = now end

	-- responses that came before the call itself
	local early = pending[data.id]
	if early then
		pending[data.id] = nil
		for name, response in pairs(early) do
			if name ~= call.owner and (not call.resp[name] or call.resp[name].rev < response.rev) then
				call.resp[name] = { rev = response.rev, riding = response.riding, at = response.heard or now, eta = response.eta }
			end
		end
	end
	Supersede(sender, call)

	if fresh and call.status == "O" and Rally.State(call, now) == "open" then
		local loud = now - call.created <= Config.RALLY_ALERT_FRESH
		ns.Fire("RALLY_INCOMING", call.id, loud)
		if loud then Heard(call) end
	end
	if was == "O" and call.status == "S" and not call.superseded then ns.Fire("RALLY_SECURED", call.id) end
	Changed(call.id, fresh and "opened" or (call.status == "S" and "secured" or "updated"))
end)

Comms.On("A", function(data, sender)
	local call = calls[data.id]
	if not call then
		-- the call itself has not arrived yet : keep the response a while, and ask for the call
		if not P.ParseId(data.id) then return end
		pending[data.id] = pending[data.id] or {}
		local had = pending[data.id][sender]
		if not had or had.rev < data.rev then pending[data.id][sender] = { rev = data.rev, riding = data.riding, eta = data.eta, at = ns.Uptime(), heard = ns.Now() } end
		local now = ns.Uptime()
		if not asked[data.id] or now - asked[data.id] > 20 then
			asked[data.id] = now
			Comms.Send("Q", { scope = "R", id = data.id }, { prio = 2, key = "Q:" .. data.id })
		end
		return
	end
	if sender == call.owner then return Reject("caller answering own call") end
	local had = call.resp[sender]
	if had and data.rev <= had.rev then return Reject("not newer") end
	if Rally.State(call) ~= "open" then return Reject("call closed") end
	call.resp[sender] = { rev = data.rev, riding = data.riding, at = ns.Now(), eta = data.riding and data.eta or nil }
	if Rally.IsMine(call) then
		Comms.MarkReach(sender)
		ns.Fire("RALLY_RESPONSE", call.id, sender, data.riding)
	end
	Changed(call.id, "response")
end)

Comms.On("K", function(data, sender)
	local call = calls[data.id]
	if not call or sender == call.owner then return end
	call.heard = call.heard or {}
	if call.heard[sender] then return end
	call.heard[sender] = true
	if Rally.IsMine(call) then
		Comms.MarkReach(sender)
		Changed(call.id, "heard")
	end
end)

-- Someone logged in or reloaded and asks what is going on : the owner repeats the call, riders repeat
-- their answer. The same thing is not repeated twice within a few seconds, however many ask.
local function Repeat(key, send)
	local now = ns.Uptime()
	if resent[key] and now - resent[key] < Config.SYNC_REPLY_FLOOR then return end
	resent[key] = now
	ns.After(ns.Random(Config.SYNC_REPLY_MIN, Config.SYNC_REPLY_MAX), send)
end

Comms.On("Q", function(data, sender)
	if not data.scope:find("R", 1, true) then return end
	local me, now = ns.Me(), ns.Now()
	for id, call in pairs(calls) do
		if not call.test and (data.id == "" or data.id == nil or data.id == id) and Rally.State(call, now) == "open" then
			if call.owner == me then
				Repeat("R:" .. id, function()
					if calls[id] == call then Announce(call) end
				end)
			elseif Rally.AmRiding(call) then
				Repeat("A:" .. id, function()
					local mine = calls[id] == call and call.resp[me]
					-- what is left of the rough time : whoever hears it only now counts down from now
					local left = mine and mine.eta and math.max(1, mine.eta - (ns.Now() - mine.at)) or nil
					if mine then Comms.Send("A", { id = id, rev = mine.rev, riding = mine.riding, eta = left }, { prio = 2, key = "A:" .. id }) end
				end)
			end
		end
	end
end)

-- The player's own call came back from the guild channel : it went out.
ns.Listen("COMMS_ECHO", function(kind, data)
	if kind ~= "R" then return end
	local call = calls[data.id]
	if call and not call.delivered then
		call.delivered = true
		Changed(call.id, "delivered")
	end
end)

-- The realm spells the player's name another way than the client did : a call opened under the old spelling
-- is one nobody accepted. It goes out again under the right one.
ns.Listen("ME_CHANGED", function(name, was)
	for id, call in pairs(calls) do
		if call.owner == was and not call.test and call.status == "O" and Rally.State(call) == "open" then
			calls[id] = nil
			Rally.Call(DraftOf(call), true)
		end
	end
end)

------------------------------------------------------------------------------------------------------------
-- Time passing

function Rally.Tick()
	local now, uptime = ns.Now(), ns.Uptime()
	for id, call in pairs(calls) do
		local state = Rally.State(call, now)
		if state == "expired" and not call.expiredSeen then
			call.expiredSeen = true
			ns.Fire("RALLY_EXPIRED", id)
			Changed(id, "expired")
		end
		local closedAt = state == "secured" and (call.securedAt or call.rev) or (state == "expired" and Rally.EndsAt(call)) or nil
		if closedAt and now - closedAt > Config.RALLY_HISTORY then
			Geo.ClearWaypointAt(Rally.Site(call))
			calls[id] = nil
			if handles[id] then byHandle[handles[id]], handles[id] = nil, nil end
			Changed(id, "removed")
		end
	end
	for id, senders in pairs(pending) do
		for name, response in pairs(senders) do
			if uptime - response.at > Config.PENDING_KEPT then senders[name] = nil end
		end
		if next(senders) == nil then pending[id] = nil end
	end
	-- the player's own call : kept up to date, and when it has been quiet a while the caller is asked, once
	-- a call, whether the area is secured (a call nobody closes stays open until it runs out)
	local mine = Rally.Mine()
	if mine then
		Rally.Follow()
		local quiet = ns.Watch.Quiet()
		if not mine.quietAsked and Store.Setting("secureOffer") and now - mine.rev >= Config.SECURE_QUIET
			and (quiet == nil or quiet >= Config.SECURE_QUIET) and not ns.Compat.InCombat() and not ns.Compat.IsDead() then
			mine.quietAsked = true
			ns.Fire("RALLY_QUIET", mine.id)
		end
	end
end

------------------------------------------------------------------------------------------------------------
-- The place of a death. Taken the moment the player dies, so releasing the spirit or walking back as a ghost
-- does not move it.

function Rally.DeathSite()
	local death = Store.Char().death
	if type(death) ~= "table" or not Geo.Valid(death.map, death.x, death.y) then return nil end
	if ns.Now() - (tonumber(death.at) or 0) > Config.DEATH_SITE_KEPT then return nil end
	return death
end

local function OnDeath()
	if type(UnitIsFeignDeath) == "function" and ns.Compat.Plain(ns.Compat.Try(UnitIsFeignDeath, "player")) == true then return end
	local site, why = Geo.Here()
	if not site then
		ns.Fire("PLAYER_DIED", nil, why)
		return
	end
	site.at = ns.Now()
	Store.Char().death = site
	ns.Fire("PLAYER_DIED", site)
end

------------------------------------------------------------------------------------------------------------

-- A call that ended while the player was away (or before 0.18.4) may have left the game's waypoint on its place.
local function Sweep()
	for _, call in pairs(calls) do
		if Rally.State(call) ~= "open" then Geo.ClearWaypointAt(Rally.Site(call)) end
	end
end

local function Bind()
	local guild = Store.Guild()
	if not guild then
		calls = {}
		return
	end
	calls = guild.rallies
	local now = ns.Now()
	for id, call in pairs(calls) do
		local owner = P.OwnerOf(id)
		local sound = type(call) == "table" and call.id == id and owner and call.owner == owner
			and type(call.rev) == "number" and type(call.created) == "number" and type(call.ttl) == "number"
			and (call.status == "O" or call.status == "S") and Geo.Valid(call.map, call.x, call.y) and not call.test
		if not sound then
			calls[id] = nil
		else
			if type(call.resp) ~= "table" then call.resp = {} end
			if type(call.heard) ~= "table" then call.heard = {} end
			if Rally.State(call, now) == "expired" then call.expiredSeen = true end -- no "has expired" line for old news
		end
	end
	Sweep()
	Rally.Tick()
end

function Rally.Init()
	ns.OnEvent("PLAYER_DEAD", OnDeath)
	ns.Listen("PLAYER_HUNTED", Hunted)
end

function Rally.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.After(15, Sweep) -- the game may put its waypoint back a little after login
	ns.Every(2, Rally.Tick)
	ns.Pins.Source("rallies", function()
		local out, now = {}, ns.Now()
		for id, call in pairs(calls) do
			if Rally.State(call, now) == "open" then
				local lines = { Geo.Describe(Rally.Site(call), true), "Called " .. U.Since(now - call.created) }
				local enemy = Rally.EnemyText(call)
				if enemy then table.insert(lines, 2, "Enemy: " .. enemy) end
				local riders = Rally.Riders(call)
				if #riders > 0 then lines[#lines + 1] = "Riding: " .. table.concat(riders, ", ") end
				lines[#lines + 1] = "Click to open the Calls page"
				out[#out + 1] = { key = "rally:" .. id, map = call.map, x = call.x, y = call.y, kind = "rally",
					title = call.owner .. " calls for backup", lines = lines,
					onClick = function() ns.Fire("OPEN_MUSTER", id) end }
			end
		end
		return out
	end)
end
