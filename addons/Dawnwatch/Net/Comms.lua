-- Dawnwatch: guild messaging. One queue out, one door in.
--
-- Out : messages wait in a queue and leave one at a time at the pace this client delivers reliably
-- (Config.SEND_GAP). Urgent ones (a rally, a response) go to the front. When the game holds addon messages
-- back (a restricted area or state) the queue waits and goes on by itself the moment it may.
-- In : only the guild channel is read. A message is dropped when the game hides any part of it, when the same
-- sender floods, when it is an exact repeat within a few seconds, or when it is not a well-formed message of
-- this version. What is left reaches the parts with the sender's name as the game gave it.
local ADDON, ns = ...

local Config, U, P, Compat = ns.Config, ns.Util, ns.Protocol, ns.Compat

local Comms = ns.Part("Comms")

local queue = {}          -- { kind, text, prio, key, unique }
local handlers = {}       -- kind -> { fn, ... }
local nextAt = 0          -- game time before which nothing is sent
local waiting = false     -- a timer is already set to carry on
local recent = {}         -- sender .. "\031" .. text -> game time : repeats
local buckets = {}        -- sender -> { tokens, at } : floods
local sentUnique = {}     -- text of own messages no one else could have written -> game time

Comms.stats = { sent = 0, received = 0, handled = 0, dropped = {} }
Comms.held = false        -- the game is holding messages back
Comms.registered = false
Comms.reach = nil         -- { at = realm time, by = name } : the last proof that a guildmate heard this client
Comms.newerSeen = false

local function Drop(reason)
	Comms.stats.dropped[reason] = (Comms.stats.dropped[reason] or 0) + 1
end

local function SetHeld(held)
	if Comms.held == held then return end
	Comms.held = held
	ns.Fire("COMMS_HELD", held)
end

function Comms.On(kind, fn)
	handlers[kind] = handlers[kind] or {}
	table.insert(handlers[kind], fn)
end

function Comms.Waiting()
	return #queue
end

-- A guildmate showed they heard something this client sent.
function Comms.MarkReach(by)
	Comms.reach = { at = ns.Now(), by = by }
	ns.Fire("COMMS_REACH", by)
end

------------------------------------------------------------------------------------------------------------
-- Out

local Pump

local function Later(seconds)
	if waiting then return end
	waiting = true
	ns.After(math.max(0.05, seconds), function()
		waiting = false
		Pump()
	end)
end

Pump = function()
	if waiting or #queue == 0 then return end
	local now = ns.Uptime()
	if now < nextAt then return Later(nextAt - now) end
	if not ns.Guild() then
		queue = {}
		return
	end
	if Compat.MessagingHeld() then
		SetHeld(true)
		return Later(Config.HELD_RETRY)
	end
	local item = table.remove(queue, 1)
	local result, raw = Compat.SendGuild(Config.PREFIX, item.text)
	if result == "ok" then
		SetHeld(false)
		Comms.stats.sent = Comms.stats.sent + 1
		nextAt = now + Config.SEND_GAP
		if item.unique then sentUnique[item.text] = now end
		ns.Fire("COMMS_SENT", item.kind, item.key)
	elseif result == "throttle" then
		table.insert(queue, 1, item)
		nextAt = now + Config.THROTTLE_WAIT
	elseif result == "held" then
		table.insert(queue, 1, item)
		SetHeld(true)
		nextAt = now + Config.HELD_RETRY
	elseif result == "noguild" then
		queue = {}
		Drop("noguild")
		return
	else
		Drop("send")
		Comms.lastError = tostring(raw)
		nextAt = now + Config.SEND_GAP
	end
	if #queue > 0 then Later(nextAt - ns.Uptime()) end
end

-- Queue a message for the guild. options : prio 1 urgent, 2 normal (default), 3 bulk ; key : a waiting message
-- with the same key is replaced, not added to ; unique : no one else could write this exact text.
-- Returns true, or false and why.
function Comms.Send(kind, data, options)
	options = options or {}
	if not Comms.registered then return false, "the game refused the message prefix" end
	if not ns.Guild() then return false, "not in a guild" end
	local text, why = P.Encode(kind, data)
	if not text then
		Drop("encode")
		return false, why
	end
	local item = { kind = kind, text = text, prio = options.prio or 2, key = options.key, unique = options.unique }
	if item.key then
		for index = #queue, 1, -1 do
			if queue[index].key == item.key then table.remove(queue, index) end
		end
	end
	if #queue >= 240 then
		-- never let bulk crowd out a call : the newest bulk message goes
		for index = #queue, 1, -1 do
			if queue[index].prio >= 3 then
				table.remove(queue, index)
				Drop("full")
				break
			end
		end
		if #queue >= 240 then
			Drop("full")
			if item.prio >= 2 then return false, "too many messages waiting" end
		end
	end
	local at = #queue + 1
	for index = 1, #queue do
		if queue[index].prio > item.prio then
			at = index
			break
		end
	end
	table.insert(queue, at, item)
	Pump()
	return true
end

------------------------------------------------------------------------------------------------------------
-- In

local function Flooding(sender, now)
	local bucket = buckets[sender]
	if not bucket then
		bucket = { tokens = Config.INBOUND_BURST, at = now }
		buckets[sender] = bucket
	end
	bucket.tokens = math.min(Config.INBOUND_BURST, bucket.tokens + (now - bucket.at) * Config.INBOUND_PER_SECOND)
	bucket.at = now
	if bucket.tokens < 1 then return true end
	bucket.tokens = bucket.tokens - 1
	return false
end

-- One message from the guild channel, the sender's name already tidied. Tests call this directly.
-- Take messages that have not gone out yet back out of the queue : those with this key, or (prefix) whose key
-- begins with it. Returns how many.
function Comms.Unsend(key, prefix)
	local dropped = 0
	for index = #queue, 1, -1 do
		local have = queue[index].key
		if have and (have == key or (prefix and have:sub(1, #key) == key)) then
			table.remove(queue, index)
			dropped = dropped + 1
		end
	end
	return dropped
end

function Comms.Receive(text, sender)
	local stats, now = Comms.stats, ns.Uptime()
	stats.received = stats.received + 1

	-- the realm's spelling of the player's own name, learned from a message only this client could have written
	if sentUnique[text] and sender ~= ns.Me() then ns.LearnMe(sender) end
	local mine = sender == ns.Me()

	if not mine and Flooding(sender, now) then return Drop("flood") end
	local key = sender .. "\031" .. text
	if recent[key] and now - recent[key] < Config.DUPLICATE_WINDOW then return Drop("repeat") end
	recent[key] = now

	local kind, data = P.Decode(text)
	if not kind then
		if data == "newer" and not Comms.newerSeen then
			Comms.newerSeen = true
			ns.Fire("NEWER_VERSION_SEEN", sender)
		end
		return Drop(data or "malformed")
	end
	if mine then
		ns.Fire("COMMS_ECHO", kind, data)
		return
	end
	stats.handled = stats.handled + 1
	local list = handlers[kind]
	if list then
		for index = 1, #list do ns.Safely(list[index], data, sender) end
	end
end

-- The group's channel (party or raid). Only the few kinds a feature asked for by Comms.OnGroup are taken
-- from it : a group may hold strangers, and nothing of the guild's is theirs to write. What goes out on it
-- goes at once and is not kept waiting : it is about this moment (who is near), and a group is small.
local groupHandlers = {}
local groupAt = -1000

function Comms.OnGroup(kind, fn)
	groupHandlers[kind] = fn
end

function Comms.SendGroup(kind, data)
	if not Comms.registered then return false, "the game refused the message prefix" end
	local text, why = P.Encode(kind, data)
	if not text then return false, why end
	local now = ns.Uptime()
	if now - groupAt < Config.SEND_GAP or Compat.MessagingHeld() then return false, "not now" end
	local result = Compat.SendGroup(Config.PREFIX, text)
	if result ~= "ok" then return false, result end
	groupAt = now
	Comms.stats.group = (Comms.stats.group or 0) + 1
	return true
end

local function FromGroup(text, sender)
	if sender == ns.Me() then return end
	local kind, data = P.Decode(text)
	local handler = kind and groupHandlers[kind]
	if not handler or not data then return Drop("group") end
	local now = ns.Uptime()
	if Flooding(sender, now) then return Drop("flood") end
	ns.Safely(handler, data, sender)
end

ns.OnEvent("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
	local IsSecret = Compat.IsSecret
	if IsSecret(prefix) or prefix ~= Config.PREFIX then return end
	if IsSecret(text) or IsSecret(channel) or IsSecret(sender) then return Drop("hidden") end
	local group = channel == "PARTY" or channel == "RAID"
	if channel ~= "GUILD" and not group then return Drop("channel") end
	if type(text) ~= "string" or type(sender) ~= "string" then return Drop("malformed") end
	local name = U.Name(sender)
	if not name then return Drop("malformed") end
	if group then return FromGroup(text, name) end
	-- one name for one guildmate, however the channel writes them
	if ns.Roster and ns.Roster.Canon then name = ns.Roster.Canon(name) end
	Comms.Receive(text, name)
end)

------------------------------------------------------------------------------------------------------------
-- Reach check : "does anyone hear me ?" One guildmate answers ; the others see the answer and stay quiet.

local pingToken
local answering = {}      -- token -> true while an answer is planned

function Comms.Ping()
	pingToken = U.Base36(math.random(1, 1600000))
	Comms.pingAt = ns.Uptime()
	return Comms.Send("P", { mode = "q", token = pingToken }, { prio = 2, key = "ping" })
end

Comms.On("P", function(data, sender)
	if data.mode == "q" then
		local token = data.token
		answering[token] = true
		ns.After(ns.Random(1, 6), function()
			if not answering[token] then return end
			answering[token] = nil
			Comms.Send("P", { mode = "a", token = token }, { prio = 3 })
		end)
	else
		answering[data.token] = nil -- someone answered already
		if pingToken and data.token == pingToken then
			pingToken = nil
			Comms.MarkReach(sender)
		end
	end
end)

------------------------------------------------------------------------------------------------------------

function Comms.Init()
	local ok, result = Compat.RegisterPrefix(Config.PREFIX)
	Comms.registered, Comms.registerResult = ok, result
end

function Comms.Ready()
	ns.Every(30, function()
		local now = ns.Uptime()
		for key, at in pairs(recent) do
			if now - at > 30 then recent[key] = nil end
		end
		for key, at in pairs(sentUnique) do
			if now - at > 60 then sentUnique[key] = nil end
		end
		for sender, bucket in pairs(buckets) do
			if now - bucket.at > 120 then buckets[sender] = nil end
		end
	end)
end

-- When a restriction lifts, do not wait for the retry timer.
local function Resume()
	if #queue > 0 and Comms.held then
		nextAt = math.min(nextAt, ns.Uptime())
		ns.After(0.2, Pump)
	end
end
ns.OnEvent("ADDON_RESTRICTION_STATE_CHANGED", Resume)
ns.OnEvent("PLAYER_REGEN_ENABLED", Resume)
