-- What recruiting, welcomes and keys need of the client (0.19.0), added to mock.lua's world : public channels a client
-- has joined and the lines said in them, the game's chat box aimed at a channel, the game's /who and its answers, the
-- game's who window that opens itself when an answer comes, a realm rule that turns /who off, and key bindings with
-- temporary ones laid over the player's own.
-- A simulation : it shows what the addon does with these answers, not what the game answers. In particular, which
-- of two temporary bindings on one key wins is modelled as "the newest", which is what Dawnwatch counts on.
local sim = ...

sim.whoWorld = {}         -- everyone /who can find : { name, guild ("" none), level, class, zone }
sim.channelSaid = {}      -- every line said in a channel : { from, name, text }

local DEFAULT_CHANNELS = { { number = 1, name = "General - Stranglethorn Vale" }, { number = 2, name = "Trade - City" }, { number = 4, name = "LookingForGroup" } }

-- A line in a channel : every online client in a channel of that name hears it.
function sim.channelSay(from, name, text)
	sim.channelSaid[#sim.channelSaid + 1] = { from = from, name = name, text = text }
	for _, client in ipairs(sim.clients) do
		if client.online then
			for _, channel in ipairs(client.channels or {}) do
				if channel.name == name then
					client:fire("CHAT_MSG_CHANNEL", text, from.wire, "", channel.number .. ". " .. name, "", "", 0, channel.number, name, 0, 0, "", 0, false, false, false, false, { userID = 0 })
				end
			end
		end
	end
end

-- Does a /who text ask for this player ? The zone tag z-"..." and a level range "low-high", as the game reads them.
local function Asks(text, player)
	local zone = text:match('z%-"([^"]+)"')
	local low, high = text:match("(%d+)%-(%d+)")
	if zone and player.zone ~= zone then return false end
	if low and (player.level < tonumber(low) or player.level > tonumber(high)) then return false end
	return true
end

sim.extend(function(client, env)
	-- public channels
	if not client.channels then
		client.channels = {}
		for index, channel in ipairs(DEFAULT_CHANNELS) do client.channels[index] = { number = channel.number, name = channel.name } end
	end
	-- the game's own channel list : a header first, then the channels (Blizzard_Channels\Mainline\ChannelList.lua:59)
	env.GetNumDisplayChannels = function() return #client.channels + 1 end
	env.GetChannelDisplayInfo = function(index)
		if index == 1 then return "Channels", true, false, nil, 0, true, "CHANNEL_CATEGORY_WORLD", 0 end
		local channel = client.channels[index - 1]
		if channel then return channel.name, false, false, channel.number, 12, channel.active ~= false, "CHANNEL_CATEGORY_WORLD", 0 end
		return nil
	end
	local say = env.C_ChatInfo.SendChatMessage
	env.C_ChatInfo.SendChatMessage = function(text, kind, language, target)
		if kind ~= "CHANNEL" then return say(text, kind, language, target) end
		assert(type(text) == "string" and not env.issecretvalue(text), "SendChatMessage: text expected")
		client.channelTries = (client.channelTries or 0) + 1
		if client.channelBlocked then
			-- the game refuses an addon's line in a public channel, and says so while the call runs
			client:fire("ADDON_ACTION_BLOCKED", "Dawnwatch", "SendChatMessage()")
			return
		end
		if #text > 255 then error("SendChatMessage: over 255 bytes") end
		for _, channel in ipairs(client.channels) do
			if channel.number == target and channel.active ~= false then return sim.channelSay(client, channel.name, text) end
		end
	end
	-- the chat box aimed at a channel by its number ; Enter there says it, by the game's own code
	function client.chatBox:SetChannelTarget(number) self.channelTarget = number end
	local Client = getmetatable(client).__index
	local enter = Client.pressEnterInChatBox
	function Client:pressEnterInChatBox()
		local box = self.chatBox
		if box.shown and box.kind == "CHANNEL" then
			local text = box.text
			box.shown, box.text = false, ""
			for _, channel in ipairs(self.channels or {}) do
				if channel.number == box.channelTarget and text ~= "" then
					sim.channelSay(self, channel.name, text)
					return true
				end
			end
			return false
		end
		return enter(self)
	end

	-- /who
	env.Enum = env.Enum or {}
	env.Enum.SocialWhoOrigin = { Unknown = 0, Social = 1, Chat = 2, Item = 3 }
	env.Enum.GameRule = env.Enum.GameRule or {}
	env.Enum.GameRule.IngameWhoListDisabled = 71
	env.Enum.UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 }
	env.C_GameRules = env.C_GameRules or {}
	local rule = env.C_GameRules.IsGameRuleActive
	env.C_GameRules.IsGameRuleActive = function(which)
		if which == 71 then return client.whoRule == true end
		return rule and rule(which) or false
	end
	env.GetMaxPlayerLevel = function() return 60 end
	-- the game's who window, a tab of its group finder : it opens itself with an answer once the game has loaded it
	local panel = env.CreateFrame("Frame", "LFGParentFrame", env.UIParent)
	panel:Hide()
	client.whoPanel = panel
	env.HideUIPanel = function(frame) frame:Hide() end
	env.ShowUIPanel = function(frame) frame:Show() end
	client.whoToUi = false
	env.C_FriendList = {
		SetWhoToUi = function(flag)
			assert(type(flag) == "boolean", "SetWhoToUi: true or false expected")
			client.whoToUi = flag
		end,
		SendWho = function(text, origin)
			assert(type(text) == "string" and not env.issecretvalue(text), "SendWho: text expected")
			client.whoAsked = client.whoAsked or {}
			client.whoAsked[#client.whoAsked + 1] = text
			if client.whoSilent then return end
			local results = {}
			for _, player in ipairs(sim.whoWorld) do
				if Asks(text, player) and #results < 50 then results[#results + 1] = player end
			end
			sim.after(0.5, function()
				if client.session ~= env then return end
				client.whoResults = results
				if client.whoToUi or #results > 3 then
					if client.whoPanelLoaded then panel:Show() end
					client:fire("WHO_LIST_UPDATE")
				else
					-- a short answer, with the window not asked for : lines in chat
					for _, player in ipairs(results) do client.chat[#client.chat + 1] = player.name .. ": Level " .. player.level .. " - " .. player.zone end
				end
			end)
		end,
		GetNumWhoResults = function()
			local count = #(client.whoResults or {})
			return count, count
		end,
		GetWhoInfo = function(index)
			assert(type(index) == "number", "GetWhoInfo: an index expected")
			local player = (client.whoResults or {})[index]
			if not player then return nil end
			local name = client.whoHidden and sim.secret("string") or player.name
			return { fullName = name, fullGuildName = player.guild or "", level = player.level, raceStr = "Human",
				classStr = player.class:sub(1, 1) .. player.class:sub(2):lower(), area = player.zone, filename = player.class, gender = 2 }
		end,
	}
	-- the world's zones as the game lists them, when a scenario says so (client.mapZones = { "Duskwood", ... })
	if client.mapZones then
		env.C_Map.GetMapChildrenInfo = function(map, kind, all)
			local out = {}
			for index, name in ipairs(client.mapZones) do out[index] = { mapID = 9000 + index, name = name, mapType = 3, parentMapID = map } end
			return out
		end
	end

	-- key bindings : the player's own (client.bindings) and temporary ones over them, the newest first
	client.bindings = client.bindings or { J = "TOGGLEGUILDTAB" }
	client.overrides = {}     -- key -> { { owner, priority, action }, ... } in the order they were set
	client.bindingBlocked = 0
	local function Refused()
		if client.combat then
			client.bindingBlocked = client.bindingBlocked + 1
			client:fire("ADDON_ACTION_BLOCKED", "Dawnwatch", "SetOverrideBinding()")
			return true
		end
		return false
	end
	local function Set(owner, priority, key, action)
		assert(type(owner) == "table" and owner._kind, "SetOverrideBinding: a frame owns a binding")
		assert(type(key) == "string" and key ~= "", "SetOverrideBinding: a key expected")
		if Refused() then return end
		local list = client.overrides[key] or {}
		for index = #list, 1, -1 do
			if list[index].owner == owner then table.remove(list, index) end
		end
		if action ~= nil and action ~= "" then list[#list + 1] = { owner = owner, priority = priority and true or false, action = action } end
		client.overrides[key] = list
	end
	env.SetOverrideBinding = function(owner, priority, key, action) Set(owner, priority, key, action) end
	env.SetOverrideBindingClick = function(owner, priority, key, button, mouse)
		assert(type(button) == "string" and env[button] ~= nil, "SetOverrideBindingClick: no button of that name")
		Set(owner, priority, key, "CLICK " .. button .. ":" .. (mouse or "LeftButton"))
	end
	env.ClearOverrideBindings = function(owner)
		if Refused() then return end
		for _, list in pairs(client.overrides) do
			for index = #list, 1, -1 do
				if list[index].owner == owner then table.remove(list, index) end
			end
		end
	end
	if client.noBindings then env.SetOverrideBinding, env.SetOverrideBindingClick, env.ClearOverrideBindings = nil, nil, nil end
	local function Action(key, overrides)
		if overrides then
			local list = client.overrides[key] or {}
			for _, wanted in ipairs({ true, false }) do
				for index = #list, 1, -1 do
					if list[index].priority == wanted then return list[index].action end
				end
			end
		end
		return client.bindings[key] or ""
	end
	env.GetBindingAction = function(key, overrides) return Action(key, overrides) end
	-- the player presses a key
	function Client:press(key)
		local action = Action(key, true)
		local name = action:match("^CLICK ([^:]+)")
		if name then
			self.env[name]:Click("LeftButton")
		elseif action == "TOGGLEGUILDTAB" then
			self.guildToggles = (self.guildToggles or 0) + 1
		end
		return action
	end
end)
