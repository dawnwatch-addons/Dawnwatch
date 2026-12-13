-- What the watch for hostile players asks of the client (0.12.0) : sounds that say whether they played, the
-- game's voice, resting, flight paths, the PvP flag, a dead target, the keys held at a click, and the group's
-- addon channel. Stand-ins, written from this build's documentation ; nothing here proves the game answers so.
--   client.resting / client.taxi / client.unflagged      where an alert would be noise
--   client.silent = { [kit or file] = true }              sounds this client has no data for : PlaySound says false
--   client.files                                          every sound file asked for, in order
--   client.voiced                                         what the game's voice was asked to say
--   client.shift / client.alt                             the keys held at the next click
--   client.shared = { [name] = file }                     sounds "another addon registered" (LibSharedMedia)
--   sim.group = { members = { names }, leader, raid }     the party or raid (mock_soft.lua) ; messages on its
--                                                         channel reach the other members who run the addon
local sim = ...

sim.extend(function(client, env)
	client.files, client.voiced, client.silent = client.files or {}, client.voiced or {}, client.silent or {}
	env.PlaySound = function(kit, channel)
		assert(type(kit) == "number", "PlaySound: a sound kit number expected")
		assert(channel == nil or channel == "Master" or channel == "SFX" or channel == "Dialog" or channel == "Music" or channel == "Ambience", "PlaySound: unknown channel " .. tostring(channel))
		if client.silent[kit] then return false end
		client.sounds[#client.sounds + 1] = kit
		client.channel = channel
		return true, #client.sounds
	end
	env.PlaySoundFile = function(file, channel)
		assert(type(file) == "string" or type(file) == "number", "PlaySoundFile: a file expected")
		if client.silent[file] then return false end
		client.files[#client.files + 1] = file
		client.channel = channel
		return true, #client.files
	end
	env.C_VoiceChat = {
		GetTtsVoices = function() return { { voiceID = 2, name = "Voice" } } end,
		SpeakText = function(voice, text, rate, volume, overlap)
			assert(type(voice) == "number" and type(text) == "string" and type(rate) == "number" and type(volume) == "number", "SpeakText: voice, text, rate, volume")
			client.voiced[#client.voiced + 1] = text
		end,
	}
	if client.noVoice then env.C_VoiceChat = nil end
	env.IsResting = function() return client.resting == true end
	-- client.battleground : inside a battleground ; client.sanctuary : the game calls the place a sanctuary
	local inside = env.IsInInstance
	env.IsInInstance = function()
		if client.battleground then return true, "pvp" end
		return inside()
	end
	env.C_PvP = env.C_PvP or {}
	env.C_PvP.GetZonePVPInfo = function() return client.sanctuary and "sanctuary" or "contested", false, nil end
	env.GetRealZoneText = function() return client.zone or "Stranglethorn Vale" end
	env.UnitOnTaxi = function(token) return token == "player" and client.taxi == true end
	env.UnitIsPVP = function(token) return token == "player" and not client.unflagged end
	env.IsShiftKeyDown = function() return client.shift == true end
	env.IsAltKeyDown = function() return client.alt == true end
	local dead = env.UnitIsDeadOrGhost
	env.UnitIsDeadOrGhost = function(token)
		local unit = client.units[token]
		if unit then return unit.dead == true end
		return dead(token)
	end
	local level = env.UnitLevel
	env.UnitLevel = function(token)
		if token == "player" then return client.me.level end
		return level and level(token)
	end
	if client.shared then
		local lib = { Fetch = function(_, kind, name) return kind == "sound" and client.shared[name] or nil end }
		env.LibStub = { GetLibrary = function(_, name) return name == "LibSharedMedia-3.0" and lib or nil end }
	end

	local function InGroup()
		local group = sim.group
		for _, name in ipairs(group and group.members or {}) do
			if name == client.name then return group end
		end
		return nil
	end
	env.IsInRaid = env.IsInRaid or function() local group = InGroup() return group ~= nil and group.raid == true end
	local send = env.C_ChatInfo.SendAddonMessage
	env.C_ChatInfo.SendAddonMessage = function(prefix, text, channel, target)
		if channel ~= "PARTY" and channel ~= "RAID" then return send(prefix, text, channel, target) end
		assert(type(prefix) == "string" and type(text) == "string", "SendAddonMessage: text expected")
		local group = InGroup()
		if not group then return 9 end
		if #text > 255 then return 2 end
		client.groupSent = client.groupSent or {}
		client.groupSent[#client.groupSent + 1] = { text = text, channel = channel }
		for _, other in ipairs(sim.clients) do
			local member = false
			for _, name in ipairs(group.members) do
				if name == other.name then member = true end
			end
			if member and other.online and other.env and other.prefixes[prefix] then
				other:fire("CHAT_MSG_ADDON", prefix, text, channel, client.wire, "", 0, 0, "", 0)
			end
		end
		return 0
	end
end)
