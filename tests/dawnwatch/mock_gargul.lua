-- Gargul, as far as Dawnwatch's loot history uses it (0.31.0) : _G.Gargul.Events (register, fire) with the events
-- GL.ITEM_AWARDED, GL.ITEM_AWARD_EDITED and GL.ITEM_UNAWARDED, and GargulDB.AwardHistory. A stand-in written from what
-- Gargul 8.1.5 does (read for its behaviour, not copied) : the loot master's Gargul fires an award it makes with
-- awardedBy = itself, and every raider's Gargul that hears the award fires it as well, with awardedBy = the loot master.
-- Each listener is called as listener(event, entry), inside a pcall (Gargul's Events:listen).
--
-- Every client has Gargul, unless sim.noGargul is set before it is made (then neither Gargul nor GargulDB).
--   sim.gargulAward(master, { item, to, os, sr, de, at, checksum }, raiders)  -> the award's checksum
--        master : a client (its own Gargul makes the award), or { name = "First Last" } for a loot master whose Gargul
--        is not one of the clients (no Dawnwatch) ; raiders : the clients whose Gargul hears it
--   sim.gargulEdit(master, checksum, { to, os }, raiders)      sim.gargulUnaward(master, checksum, raiders)
--   client.gargulFirstNames = true     this client's Gargul names players by first name and realm ("Brann-MockRealm")
--   client.raidZone = "Molten Core"    the client is inside that raid (GetInstanceInfo)
local sim = ...

sim.GARGUL_REALM = "Azeroth Forever" -- the realm mock_zbridges.lua gives every client (GetRealmName)
local made = 0

sim.extend(function(client, env)
	-- client.raidZone = "Molten Core" : the player is inside that raid (name, kind, ... as GetInstanceInfo gives them)
	env.GetInstanceInfo = env.GetInstanceInfo or function()
		if client.raidZone then return client.raidZone, "raid", 9, "40 Player", 40, 0, false, 409, 40 end
		return client.zone or "Stranglethorn Vale", "none", 0, "", 0, 0, false, 0, 0
	end
	client.gargul = nil
	if sim.noGargul then return end
	local listeners = {}
	local events = {}
	function events.register(self, identifier, event, callback)
		if type(event) ~= "string" or type(callback) ~= "function" then return false end
		listeners[event] = listeners[event] or {}
		listeners[event][identifier or tostring(callback)] = callback
		return true
	end
	function events.fire(self, event, ...)
		for _, callback in pairs(listeners[event] or {}) do
			local ok, problem = pcall(callback, event, ...)
			if not ok then client.gargulErrors = (client.gargulErrors or 0) + 1 client.errors[#client.errors + 1] = "in a Gargul listener: " .. tostring(problem) end
		end
	end
	client.gargul = { Events = events, listeners = listeners }
	env.Gargul = client.gargul
	env.GargulDB = client.gargulDB or { AwardHistory = {} }
	client.gargulDB = env.GargulDB
end)

-- How Gargul writes a player : name-realm, the realm without spaces ; by first name when it reads names that way.
local function Fqn(name, firstNames)
	local realm = sim.GARGUL_REALM:gsub(" ", "")
	if firstNames then name = name:match("^(%S+)") end
	return name .. "-" .. realm
end

local function Copy(entry)
	local out = {}
	for key, value in pairs(entry) do out[key] = value end
	return out
end

local function Hear(client, event, entry, received)
	if not client.gargul or not client.online then return end
	local copy = Copy(entry)
	copy.received = received
	if event == "GL.ITEM_UNAWARDED" then
		client.gargulDB.AwardHistory[copy.checksum] = nil
	else
		client.gargulDB.AwardHistory[copy.checksum] = copy
	end
	client.gargul.Events:fire(event, copy)
end

local entries = {}

local function Send(master, event, entry, raiders)
	if master.gargul then Hear(master, event, entry, false) end
	for _, raider in ipairs(raiders or {}) do
		if raider ~= master then Hear(raider, event, entry, true) end
	end
end

function sim.gargulAward(master, award, raiders)
	made = made + 1
	local checksum = award.checksum or string.format("%010d%010d", 1000000000 + made * 7919, made)
	local to = award.de and "||de||" or Fqn(award.to, master.gargulFirstNames)
	local entry = { checksum = checksum, itemID = award.item, awardedTo = to, awardedBy = Fqn(master.name, master.gargulFirstNames),
		itemLink = "|cffa335ee|Hitem:" .. award.item .. "::::::::60:::::|h[" .. tostring(sim.items[award.item] or "Item") .. "]|h|r",
		timestamp = award.at or math.floor(sim.server), OS = award.os == true, SR = award.sr == true, received = false, Rolls = {} }
	entries[checksum] = entry
	Send(master, "GL.ITEM_AWARDED", entry, raiders)
	return checksum
end

function sim.gargulEdit(master, checksum, change, raiders)
	local entry = Copy(entries[checksum])
	if change.to then entry.awardedTo = Fqn(change.to, master.gargulFirstNames) end
	if change.os ~= nil then entry.OS = change.os end
	entries[checksum] = entry
	Send(master, "GL.ITEM_AWARD_EDITED", entry, raiders)
end

function sim.gargulUnaward(master, checksum, raiders)
	local entry = entries[checksum]
	entries[checksum] = nil
	Send(master, "GL.ITEM_UNAWARDED", entry, raiders)
end
