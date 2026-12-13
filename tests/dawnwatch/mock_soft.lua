-- What the Raids pages need of the client : the player's group, the loot window, the group's rolls, the game's
-- loot history, and chat to the group. A stand-in : it answers the way the game's own interface code uses these
-- functions, not the way the game does. (Named to load after mock_roster.lua, which makes C_PartyInfo.)
--
--   sim.group = { raid = true, leader = "First Last", members = { "First Last", ... }, assistants = { [name] = true },
--                 joins = true }      joins : whoever is invited by the leader joins at once
--   sim.roll(name, value, low, high)      everyone in the group reads the game's line for a /roll
--   sim.groupSaid                         { { who, text, kind }, ... } : lines said to the group through an addon's call
--   client:lootWindow({ { id, "Name", quality }, ... })     the player opens loot
--   client:groupRoll(rollID, { id, "Name", quality })       the game's own roll window opens for an item
--   client:historyWinner(encounter, key, { id, "Name" }, "Winner Name", roll)
--   client.noRollLink = true              the client gives no link for a roll's item, only its name
local sim = ...

sim.groupSaid = {}

local function Link(item)
	return "|cffa335ee|Hitem:" .. item[1] .. "::::::::60:::::|h[" .. item[2] .. "]|h|r"
end

local function GroupOf(client)
	local group = sim.group
	if not group then return nil end
	for _, name in ipairs(group.members) do
		if name == client.name then return group end
	end
	return nil
end

function sim.roll(name, value, low, high)
	for _, client in ipairs(sim.clients) do
		if GroupOf(client) and client.env then
			client:fire("CHAT_MSG_SYSTEM", string.format(client.env.RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)", name, value, low or 1, high or 100))
		end
	end
end

local function Changed()
	for _, client in ipairs(sim.clients) do
		if client.env then client:fire("GROUP_ROSTER_UPDATE") end
	end
end
sim.groupChanged = Changed

sim.extend(function(client, env)
	env.RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
	env.IsInGroup = function() return GroupOf(client) ~= nil end
	env.IsInRaid = function()
		local group = GroupOf(client)
		return group ~= nil and group.raid == true
	end
	env.GetNumGroupMembers = function()
		local group = GroupOf(client)
		return group and #group.members or 0
	end
	local function Other(name)
		for _, other in ipairs(sim.clients) do
			if other.name == name then return other end
		end
	end
	env.GetRaidRosterInfo = function(index)
		local group = GroupOf(client)
		local name = group and group.raid and group.members[index]
		if not name then return nil end
		local other = Other(name)
		local rank = name == group.leader and 2 or ((group.assistants or {})[name] and 1 or 0)
		return other and other.wire or name, rank, (group.subgroups or {})[name] or 1, 60, "Class", other and other.class or "WARRIOR", "Zone",
			other ~= nil and other.online ~= false, false, "NONE", false
	end
	-- moving raid members between groups (sim.group.subgroups[name] = 1..8) : the leader's and assistants' to do
	local function Leads()
		local group = GroupOf(client)
		return group and group.raid and (group.leader == client.name or (group.assistants or {})[client.name])
	end
	env.SetRaidSubgroup = function(index, subgroup)
		local group = GroupOf(client)
		assert(Leads(), "SetRaidSubgroup: only the raid's leader or an assistant")
		local name = group.members[index]
		assert(name and subgroup >= 1 and subgroup <= 8, "SetRaidSubgroup: no such member or group")
		group.subgroups = group.subgroups or {}
		local count = 0
		for _, other in ipairs(group.members) do
			if (group.subgroups[other] or 1) == subgroup then count = count + 1 end
		end
		if count >= 5 then return end
		group.subgroups[name] = subgroup
		sim.moves = (sim.moves or 0) + 1
	end
	env.SwapRaidSubgroup = function(a, b)
		local group = GroupOf(client)
		assert(Leads(), "SwapRaidSubgroup: only the raid's leader or an assistant")
		group.subgroups = group.subgroups or {}
		local first, second = group.members[a], group.members[b]
		group.subgroups[first], group.subgroups[second] = group.subgroups[second] or 1, group.subgroups[first] or 1
		sim.moves = (sim.moves or 0) + 1
	end
	-- /roll : the game's line goes to everyone in the group (client.nextRoll : what it comes out at)
	env.RandomRoll = function(low, high)
		sim.roll(client.wire or client.name, client.nextRoll or 50, low or 1, high or 100)
	end
	env.UnitIsGroupLeader = function(unit)
		local group = GroupOf(client)
		return group ~= nil and unit == "player" and group.leader == client.name
	end
	env.UnitIsGroupAssistant = function(unit)
		local group = GroupOf(client)
		return group ~= nil and unit == "player" and (group.assistants or {})[client.name] == true
	end
	env.UnitIsConnected = function() return true end
	-- (0.25.0) close enough to draw : the player, and a party member named in client.near
	env.UnitIsVisible = function(token)
		if token == "player" then return true end
		local slot = tonumber(tostring(token):match("^party(%d)$"))
		local group = GroupOf(client)
		if not group or not slot then return false end
		local at = 0
		for _, name in ipairs(group.members) do
			if name ~= client.name then
				at = at + 1
				if at == slot then return (client.near or {})[name] == true end
			end
		end
		return false
	end
	env.IsUnitModelReadyForUI = function(token) return client.modelNotReady ~= true end
	-- the party's units, beside whatever mock.lua answers for other units
	local unitName, unitClass = env.UnitName, env.UnitClass
	local function PartyMember(token)
		local group = GroupOf(client)
		local slot = tonumber(tostring(token):match("^party(%d)$"))
		if not group or not slot then return nil end
		local at = 0
		for _, name in ipairs(group.members) do
			if name ~= client.name then
				at = at + 1
				if at == slot then return Other(name), name end
			end
		end
	end
	env.UnitName = function(token)
		local other, name = PartyMember(token)
		if name then return other and other.wire or name end
		if tostring(token):find("^party%d$") then return nil end
		return unitName(token)
	end
	env.UnitClass = function(token)
		local other, name = PartyMember(token)
		if name then return "Class", other and other.class or "WARRIOR" end
		return unitClass(token)
	end

	-- inviting, and making a raid of a party
	-- (a client mock_roster.lua left without C_PartyInfo stays without it)
	local invite = env.C_PartyInfo and env.C_PartyInfo.InviteUnit
	if invite then
		env.C_PartyInfo.InviteUnit = function(name)
			invite(name)
			local group = sim.group
			if not group or not group.joins then return end
			local key = tostring(name):match("^([^%-]*)")
			if not GroupOf(client) and #group.members == 0 then group.members[1], group.leader = client.name, client.name end
			if group.leader ~= client.name then return end
			if #group.members >= (group.raid and 40 or 5) then return end
			for _, member in ipairs(group.members) do
				if member == key then return end
			end
			group.members[#group.members + 1] = key
			Changed()
		end
	end
	if env.C_PartyInfo then
		env.C_PartyInfo.ConvertToRaid = function()
			local group = GroupOf(client)
			if group and group.leader == client.name and #group.members > 1 then
				group.raid = true
				Changed()
			end
		end
	end

	-- loot
	env.GetNumLootItems = function() return client.loot and #client.loot or 0 end
	env.GetLootSlotLink = function(slot)
		local item = client.loot and client.loot[slot]
		return item and Link(item) or nil
	end
	env.GetLootSlotInfo = function(slot)
		local item = client.loot and client.loot[slot]
		if not item then return nil end
		return 134400, item[2], 1, nil, item[3] or 4, false
	end
	env.GetLootRollItemLink = function(rollID)
		local item = client.rollItems and client.rollItems[rollID]
		if not item or client.noRollLink then return nil end
		return Link(item)
	end
	env.GetLootRollItemInfo = function(rollID)
		local item = client.rollItems and client.rollItems[rollID]
		if not item then return nil end
		return 134400, item[2], 1, item[3] or 4, true, true, true, false
	end
	env.C_LootHistory = { GetSortedInfoForDrop = function(encounter, key)
		local drop = client.history and client.history[encounter .. ":" .. key]
		if not drop then return nil end
		return { lootListKey = key, itemHyperlink = Link(drop.item), allPassed = false, rollInfos = {}, startTime = 0, duration = 60, isTied = false, playerRollState = 4,
			winner = drop.winner and { playerName = drop.winner, playerGUID = "Player-1-1", playerClass = "WARRIOR", isSelf = false, state = 0, isWinner = true, roll = drop.roll } or nil }
	end }
	client.lootWindow = function(self, items)
		self.loot = items
		self:fire("LOOT_OPENED", false)
	end
	client.groupRoll = function(self, rollID, item)
		self.rollItems = self.rollItems or {}
		self.rollItems[rollID] = item
		self:fire("START_LOOT_ROLL", rollID, 60)
	end
	client.historyWinner = function(self, encounter, key, item, winner, roll)
		self.history = self.history or {}
		self.history[encounter .. ":" .. key] = { item = item, winner = winner, roll = roll }
		self:fire("LOOT_HISTORY_UPDATE_DROP", encounter, key)
	end

	-- a line to the group : mock_chat.lua's stand-in refuses, raises or blocks as the scenario says ; what gets
	-- through is noted here
	local say = env.C_ChatInfo.SendChatMessage
	env.C_ChatInfo.SendChatMessage = function(text, kind, ...)
		if kind ~= "RAID" and kind ~= "PARTY" then return say(text, kind, ...) end
		say(text, kind, ...)
		if client.lockdown or client.chatBlocked then return end
		if client.chatBlockedLate then
			sim.after(0.2, function() if client.session == env then client:fire("ADDON_ACTION_FORBIDDEN", "Dawnwatch", "SendChatMessage()") end end)
			return
		end
		if GroupOf(client) then sim.groupSaid[#sim.groupSaid + 1] = { who = client.name, text = text, kind = kind } end
	end
end)
