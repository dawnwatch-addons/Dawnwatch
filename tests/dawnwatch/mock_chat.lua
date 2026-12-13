-- What guild chat and guild news need of the client, added to mock.lua's world : guild chat that every
-- client of a guild hears, a record of what each client said, the game's own chat box sending on Enter, the
-- guild log, the game's sentences for joins and leaves, a roster that can be partly loaded or change a rank,
-- a clock that tells the time of day, and texts that know how tall they are when they wrap.
-- A simulation : it shows what the addon does with these answers, not what the game answers.
local sim = ...

sim.guildLog = {}         -- guild -> { { kind, who, whom, rank, at = realm time }, ... }
sim.ranks = {}            -- member's name -> { "Officer", 1 } : overrides the mock's "Member", 3
sim.gameText = {
	ERR_GUILD_JOIN_S = "%s has joined the guild.",
	ERR_GUILD_LEAVE_S = "%s has left the guild.",
	ERR_GUILD_REMOVE_SS = "%s has been kicked out of the guild by %s.",
	ERR_GUILD_PROMOTE_SSS = "%s has promoted %s to %s.",
	ERR_GUILD_DEMOTE_SSS = "%s has demoted %s to %s.",
}
local lineId = 0

-- The game's own way of filling a sentence : %s in turn, or %2$s by number (plain Lua has only the first).
function sim.fill(format, ...)
	local values, turn = { ... }, 0
	return (format:gsub("%%(%d*)%$?s", function(number)
		if number ~= "" then return tostring(values[tonumber(number)]) end
		turn = turn + 1
		return tostring(values[turn])
	end))
end

-- A line in guild chat : every online client of that guild gets CHAT_MSG_GUILD.
-- options : hiddenText, hiddenSender (the game hides them from addons), flags ("DISCORD"), discord (the
-- game's record of who wrote it there)
function sim.guildChat(guild, sender, text, options)
	options = options or {}
	lineId = lineId + 1
	for _, client in ipairs(sim.clients) do
		if client.online and client.guild == guild then
			client:fire("CHAT_MSG_GUILD", options.hiddenText and sim.secret("string") or text, options.hiddenSender and sim.secret("string") or sender,
				"", "", sender, options.flags or "", 0, 0, "", 0, lineId, "Player-1-" .. lineId, 0, false, false, false, false,
				options.discord or { userID = 0, globalName = "", lastOnlineName = "" })
		end
	end
end

-- One of the game's own guild sentences, to every online client of the guild, each in its own language.
function sim.guildSystem(guild, name, ...)
	for _, client in ipairs(sim.clients) do
		if client.online and client.guild == guild then
			local format = (client.gameText or sim.gameText)[name] or sim.gameText[name]
			client:fire("CHAT_MSG_SYSTEM", sim.fill(format, ...), "", "", "", "", "", 0, 0, "", 0, 0, "", 0, false, false, false, false, { userID = 0 })
		end
	end
end

function sim.logEvent(guild, kind, who, whom, rank, secondsAgo)
	sim.guildLog[guild] = sim.guildLog[guild] or {}
	table.insert(sim.guildLog[guild], { kind = kind, who = who, whom = whom, rank = rank, at = sim.server - (secondsAgo or 0) })
end

local function Visible(text)
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H[^|]*|h", ""):gsub("|h", ""):gsub("|A[^|]*|a", ""):gsub("|T[^|]*|t", ""))
end

-- How tall a text is : one line, or as many as it wraps into at the mock's six pixels a letter.
local function StringHeight(self)
	local size = self._font and self._font[2] or 12
	if not self._wrap or not self._width or self._width <= 0 then return size end
	local count = 0
	for part in (Visible(self._text or "") .. "\n"):gmatch("([^\n]*)\n") do
		count = count + 1
		local used = 0
		for word, space in part:gmatch("(%S+)(%s*)") do
			if used > 0 and used + #word * 6 > self._width then
				count = count + 1
				used = 0
			end
			used = used + (#word + #space) * 6
		end
	end
	return count * size * 1.18
end

sim.extend(function(client, env)
	-- texts that wrap know their height (mock.lua's answer is one line for all)
	local meta = getmetatable(env.UIParent)
	if not meta.dwWrapAware then
		meta.dwWrapAware = true
		local index = meta.__index
		meta.__index = function(self, key)
			if key == "GetStringHeight" and rawget(self, "_kind") == "FontString" then return StringHeight end
			return index(self, key)
		end
	end

	-- the computer's clock, as text, in the test machine's own time zone, the same as mock_ledger.lua gives it
	-- (whichever of the two files is loaded last, the answer is the same)
	env.date = function(format, at)
		return os.date(format or "%c", math.floor(at or sim.server))
	end

	-- saying a line. client.spoken holds what this client said through an addon's call.
	client.spoken = {}
	env.C_ChatInfo.SendChatMessage = function(text, kind, language, target)
		assert(not env.issecretvalue(text), "SendChatMessage: secret values are not allowed from an addon")
		assert(type(text) == "string", "SendChatMessage: text expected")
		client.chatTries = (client.chatTries or 0) + 1
		if client.chatError then error("SendChatMessage: this client raises") end
		if client.lockdown or client.chatBlocked then
			-- the game does nothing, and says so while the call runs
			client:fire("ADDON_ACTION_BLOCKED", "Dawnwatch", "SendChatMessage()")
			return
		end
		if #text > 255 then error("SendChatMessage: over 255 bytes") end
		if kind ~= "GUILD" or not client.guild then return end
		if client.chatBlockedLate then
			sim.after(0.2, function() if client.session == env then client:fire("ADDON_ACTION_FORBIDDEN", "Dawnwatch", "SendChatMessage()") end end)
			return
		end
		client.spoken[#client.spoken + 1] = { text = text, kind = kind, at = sim.uptime }
		sim.guildChat(client.guild, client.wire, text)
	end
	env.C_GuildInfo.CanSpeakInGuildChat = function() return client.muted ~= true end

	-- the game's own chat box : Enter there sends what it holds, by the game's own code, whatever addons may do
	local Client = getmetatable(client).__index
	function Client:pressEnterInChatBox()
		local box = self.chatBox
		if not box.shown then return false end
		local text, kind = box.text, box.kind
		box.shown, box.text = false, ""
		if kind == "GUILD" and self.guild and text ~= "" then
			self.gameSaid = self.gameSaid or {}
			self.gameSaid[#self.gameSaid + 1] = text
			sim.guildChat(self.guild, self.wire, text)
			return true
		end
		return false
	end
	-- the player types a line into the game's own chat, addon or no addon
	function Client:say(text)
		sim.guildChat(self.guild, self.wire, text)
	end

	-- the guild log
	if not client.noGuildLog then
		env.QueryGuildEventLog = function()
			client.logAsked = (client.logAsked or 0) + 1
			sim.after(0.3, function()
				if client.session == env then client:fire("GUILD_EVENT_LOG_UPDATE") end
			end)
		end
		env.GetNumGuildEvents = function() return #(sim.guildLog[client.guild or ""] or {}) end
		env.GetGuildEventInfo = function(index)
			local event = (sim.guildLog[client.guild or ""] or {})[index]
			if not event then return nil end
			local hours = math.floor(math.max(0, sim.server - event.at) / 3600)
			local years = math.floor(hours / (365 * 24))
			hours = hours - years * 365 * 24
			local months = math.floor(hours / (30 * 24))
			hours = hours - months * 30 * 24
			local days = math.floor(hours / 24)
			return event.kind, event.who, event.whom, event.rank, years, months, days, hours - days * 24
		end
	end

	-- the game's sentences
	for name, text in pairs(client.gameText or sim.gameText) do env[name] = text end

	-- a roster that shows only its first rows while it loads, and ranks that can change
	local count, info = env.GetNumGuildMembers, env.GetGuildRosterInfo
	env.GetNumGuildMembers = function()
		local total = count()
		if client.rosterShows then total = math.min(total, client.rosterShows) end
		return total
	end
	env.GetGuildRosterInfo = function(index)
		if client.rosterShows and index > client.rosterShows then return nil end
		local row = { info(index) }
		if row[1] == nil then return nil end
		local rank = sim.ranks[row[1]]
		if rank then row[2], row[3] = rank[1], rank[2] end
		return unpack(row, 1, 11)
	end
end)
