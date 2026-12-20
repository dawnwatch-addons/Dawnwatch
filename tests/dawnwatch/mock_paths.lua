-- The guild's ranks as the game names them, and what 0.32.0's paths and Guild Info page ask of the client.
--   sim.rankNames = { [0] = "Highlord", ..., [9] = "Initiate" } : the guild's ranks (GuildControlGetNumRanks,
--     GuildControlGetRankName) ; a client with client.rankIndex and no client.rankName is listed in the roster with
--     that rank's name. Without it, mock_officers.lua's five (Guild Master ... Initiate).
--   /gpromote First Last, run by the game's secure button (mock_invites.lua) : if client.canPromote allows (default :
--     rank 0 or 1) and the member's rank is more than one below the promoter's, half a second later their rank goes
--     up one and every guild client's roster says so. client.promoteSilent : the game does nothing. client.promoted
--     lists the names.
--   /gmotd text, sent by the player in chat (client:typeInChat, mock_invites.lua ; 0.40.0 : no macro may run it) : a
--     moment later every guild client's message of the day is the text, and GUILD_MOTD fires (client.canMotd,
--     default as above).
--   GetGuildInfoText : sim.guildInfo. Guild news : sim.news = { { whoText, whatText, newsType, isSticky, day,
--     month }, ... } ; GuildNewsSetSticky changes isSticky (only for whoever may set the message of the day).
--   C_GuildInfo.Promote, SetMOTD, SetInfoText, SetNote, SetGuildRankOrder, GuildPromote, GuildSetMOTD : refused to
--   addon code, as this build marks them : an error, which fails the scenario.
--   IsMounted, GetUnitSpeed : client.mounted, client.speed (yards a second, 11.2 if not said).
local sim = ...

local FIVE = { [0] = "Guild Master", [1] = "Officer", [2] = "Veteran", [3] = "Member", [4] = "Initiate" }

local function Names() return sim.rankNames or FIVE end

local function Count(names)
	local count = 0
	while names[count] do count = count + 1 end
	return count
end

local function Leading(client)
	return (client.rankIndex or 3) <= 1
end

local function Guildmates(client, fn)
	for _, other in ipairs(sim.clients) do
		if other.guild and other.guild == client.guild then fn(other) end
	end
end

sim.macroActs = sim.macroActs or {}
sim.macroActs[#sim.macroActs + 1] = function(client, macro)
	local who = macro:match("^/gpromote (.+)$")
	if who then
		client.promoted = client.promoted or {}
		client.promoted[#client.promoted + 1] = who
		local may = client.canPromote
		if may == nil then may = Leading(client) end
		if not may or client.promoteSilent then return end
		local target
		Guildmates(client, function(other) if other.wire == who or other.name == who then target = other end end)
		if not target then return end
		local own, theirs = client.rankIndex or 3, target.rankIndex or 3
		if theirs - 1 <= own then return end
		sim.after(0.5, function()
			target.rankIndex, target.rankName = theirs - 1, nil
			Guildmates(client, function(other) if other.online then other:fire("GUILD_ROSTER_UPDATE", false) end end)
		end)
		return
	end
end

-- /gmotd, sent by the player in chat (0.40.0 : no macro may run it, mock_invites.lua)
sim.chatActs = sim.chatActs or {}
sim.chatActs[#sim.chatActs + 1] = function(client, line)
	local text = line:match("^/gmotd ?(.*)$")
	if text then
		local may = client.canMotd
		if may == nil then may = Leading(client) end
		if not may then return end
		-- the server's answer comes a moment later, as GUILD_MOTD
		sim.after(0.3, function()
			Guildmates(client, function(other)
				other.motd = text
				if other.online then other:fire("GUILD_MOTD", text) end
			end)
		end)
	end
end

sim.extend(function(client, env)
	local function Refused(name)
		return function()
			client.errors[#client.errors + 1] = "ADDON_ACTION_BLOCKED: Dawnwatch called " .. name .. "(), which only the game's own code may"
		end
	end
	for _, name in ipairs({ "Promote", "SetMOTD", "SetInfoText", "SetNote", "Demote", "Remove" }) do env.C_GuildInfo[name] = Refused("C_GuildInfo." .. name) end
	for _, name in ipairs({ "SetGuildRankOrder", "GuildPromote", "GuildDemote", "GuildSetMOTD", "SetGuildInfoText" }) do env[name] = Refused(name) end

	env.GuildControlGetNumRanks = function() return Count(Names()) end
	env.GuildControlGetRankName = function(index) return Names()[index - 1] end
	local before = env.GetGuildRosterInfo
	env.GetGuildRosterInfo = function(index)
		local row = { before(index) }
		if row[1] == nil then return nil end
		if sim.rankNames then
			for _, other in ipairs(sim.clients) do
				if other.wire == row[1] and other.rankIndex and not other.rankName then row[2] = sim.rankNames[other.rankIndex] or row[2] end
			end
		end
		return unpack(row, 1, 17)
	end
	env.CanGuildPromote = function()
		if client.canPromote ~= nil then return client.canPromote end
		return Leading(client)
	end
	env.CanEditMOTD = function()
		if client.canMotd ~= nil then return client.canMotd end
		return Leading(client)
	end
	env.CanEditGuildInfo = env.CanEditMOTD
	env.GetGuildInfoText = function() return sim.guildInfo or "" end

	env.GetNumGuildNews = function() return #(sim.news or {}) end
	env.C_GuildInfo.GetGuildNewsInfo = function(index)
		local item = (sim.news or {})[index]
		if not item then return nil end
		return { isSticky = item.isSticky == true, isHeader = false, newsType = item.newsType or 3, whoText = item.whoText, whatText = item.whatText,
			newsDataID = 0, data = { 0, 0 }, weekday = 1, day = item.day or 9, month = item.month or 11, year = 26, guildMembersPresent = 0 }
	end
	env.QueryGuildNews = function()
		client.newsAsked = (client.newsAsked or 0) + 1
		sim.after(0.2, function() client:fire("GUILD_NEWS_UPDATE") end)
	end
	env.GuildNewsSetSticky = function(index, value)
		if not env.CanEditMOTD() then
			client.errors[#client.errors + 1] = "GuildNewsSetSticky by a rank that may not"
			return
		end
		local item = (sim.news or {})[index]
		if item then item.isSticky = value == 1 end
		Guildmates(client, function(other) if other.online then other:fire("GUILD_NEWS_UPDATE") end end)
	end
	-- an addon's call : since 0.40.2 Dawnwatch makes none (the window would run as the addon's : mock_invites.lua)
	env.ToggleGuildFrame = function()
		client.guildFrameOpened = (client.guildFrameOpened or 0) + 1
		if client.toggleGuildWindow then client.toggleGuildWindow(false) end
	end

	env.IsMounted = function() return client.mounted == true end
	env.GetUnitSpeed = function()
		local run = client.mounted and (client.speed or 11.2) or 7
		return 0, run, run, 4.7
	end
end)
