-- The guild invite as this client allows it (0.25.1), and the game's secure action button as far as Dawnwatch's
-- Invite button uses it.
--   C_GuildInfo.Invite (and the old GuildInvite) refuse addon code : KinFolk's author saw the game say "only available
--   to the Blizzard UI" for it. A call here is an error, and fails the scenario.
--   SecureActionButtonTemplate : attributes kept ; a click runs the action the attributes name on the press or the
--   release as the game would (useOnKeyDown, else the "cast on key down" setting, on unless client.keyUp), for the
--   clicks the button was registered for ; which attribute counts is picked by the keys held and the mouse button,
--   as the game picks it (0.35.0 : shift-type1, type2, then type...). PreClick and PostClick run round it.
--   A macro runs only the game's secure slash commands (0.40.0) : /ginvite and /gmotd in a macro are refused, as the
--   user saw the game refuse /ginvite ("A macro script has been blocked from an action only available to the Blizzard
--   UI") : an error, which fails the scenario.
--   client:typeInChat(line) : the player sends a line in the game's chat box themselves. "/ginvite <name>" invites :
--   client.invited lists who the game was asked to invite, and a moment later the game says ERR_GUILD_INVITE_S
--   ("You have invited <name> to join your guild.") in a system line. Others : sim.chatActs (mock_paths.lua : /gmotd).
--   C_AutoComplete.GetAutoCompleteResults : the names of client.knownNames (online players the game knows) that
--   start with what is typed, each { name, priority, bnetID = 0 }.
--   CanGuildInvite : client.canInvite (true unless a scenario sets it false).
--   A secure button, and every frame that holds it, refuses to be shown, hidden, moved or changed by addon code in a
--   fight (client.combat), as the game does ("ADDON_ACTION_BLOCKED") : an error, which fails the scenario.
--   0.40.2 : the "click" action presses the button its clickbutton attribute names, from the game's own code
--   (SecureTemplates.lua:557-564) : what that press opens is the game's (sim.trusted while it runs).
--   client.scriptedClicksRefused : the game refuses such presses (a button's ScriptedInput forbidden aspect).
--   The game's guild window (CommunitiesFrame : open or not, the community chosen in it), its Invite Members button,
--   its guild micro button (GuildMicroButton : toggles the window) and its Add Member box (StaticPopup_Visible).
--   client.toggleGuildWindow(trusted) : the window opened or closed by the game's own code (the micro button, Shift+J)
--   or by an addon's call (then all it opens runs as the addon's). Opened, it shows client.lastClub when set (another
--   community, chosen last), else the guild ; client.guildWindow = { shown, selectedClubId, tainted }.
--   The Invite Members button is on while the window shows the guild and the rank may invite (client.guildFull : off).
--   Pressed, it opens the Add Member box (client.guildBox = { shown, which, text, trusted } ; which is
--   ADD_GUILDMEMBER_WITH_FINDER_LINK when client.guildListed). client:acceptGuildBox() : the player presses its
--   Accept : the game invites the name in it when the box is the game's, and refuses an addon's (an error).
local sim = ...

local GUARDED = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight",
	"SetScale", "SetAttribute", "SetFrameLevel", "SetFrameStrata", "Raise", "Lower", "EnableMouse", "SetEnabled", "Enable", "Disable" }

local function Guard(widget, client)
	if rawget(widget, "_guarded") then return end
	rawset(widget, "_guarded", true)
	for _, method in ipairs(GUARDED) do
		local own = rawget(widget, method)
		rawset(widget, method, function(self, ...)
			if client.combat then
				client.errors[#client.errors + 1] = "ADDON_ACTION_BLOCKED: " .. method .. " on a secure frame, or on one that holds it, in combat"
				return
			end
			if own then return own(self, ...) end
			return getmetatable(self).__index(self, method)(self, ...)
		end)
	end
end

sim.templates.SecureActionButtonTemplate = function(widget, client, env)
	local attributes, clicks = {}, { LeftButtonUp = true }
	-- SecureButton_GetModifiedAttribute (SecureTemplates.lua:70-136) : alt-ctrl-shift- before, the button's number
	-- after, then the "*" forms, then the bare name ; "" is the game's ATTRIBUTE_NOOP : nothing
	local SUFFIX = { LeftButton = "1", RightButton = "2", MiddleButton = "3" }
	local function Modified(name, button)
		local prefix = client.shift and "shift-" or ""
		if client.ctrl then prefix = "ctrl-" .. prefix end
		if client.alt then prefix = "alt-" .. prefix end
		local suffix = SUFFIX[button] or ""
		for _, key in ipairs({ prefix .. name .. suffix, "*" .. name .. suffix, prefix .. name .. "*", "*" .. name .. "*", name }) do
			local value = attributes[key]
			if value ~= nil then
				if value == "" then return nil end
				return value
			end
		end
	end
	rawset(widget, "SetAttribute", function(self, key, value) attributes[key] = value end)
	rawset(widget, "GetAttribute", function(self, key) return attributes[key] end)
	rawset(widget, "RegisterForClicks", function(self, ...)
		clicks = {}
		for index = 1, select("#", ...) do clicks[(select(index, ...))] = true end
	end)
	-- SecureActionButton_OnClick (SecureTemplates.lua:802-820, the "macro" action at 450-462)
	widget:SetScript("OnClick", function(self, button, down)
		local onDown = attributes.useOnKeyDown
		if onDown == nil then onDown = not client.keyUp end
		if (down and true or false) ~= (onDown and true or false) then return end
		local macro = Modified("macrotext", button)
		if Modified("type", button) == "macro" and type(macro) == "string" then
			client.macros[#client.macros + 1] = macro
			local command = macro:match("^(/%a+)")
			if command == "/ginvite" or command == "/gmotd" then
				client.errors[#client.errors + 1] = "MACRO_ACTION_FORBIDDEN: a macro ran " .. command .. ", which is not one of the game's secure slash commands"
				return
			end
			-- the game's secure guild slash command (0.32.0 : /gpromote) : mock_paths.lua
			for _, act in ipairs(sim.macroActs or {}) do act(client, macro) end
		elseif Modified("type", button) == "click" then
			local delegate = Modified("clickbutton", button)
			if delegate and not client.scriptedClicksRefused then
				sim.trusted = (sim.trusted or 0) + 1
				local ok, err = pcall(delegate.Click, delegate, button)
				sim.trusted = sim.trusted - 1
				if not ok then error(err, 0) end
			end
		end
	end)
	-- the mouse pressed and let go on it : each half that it was registered for
	rawset(widget, "Click", function(self, button)
		button = button or "LeftButton"
		if not self._enabled or not sim.visible(self) then return end
		for _, down in ipairs({ true, false }) do
			local wanted = clicks["Any" .. (down and "Down" or "Up")] or clicks[button .. (down and "Down" or "Up")]
			if wanted then
				for _, script in ipairs({ "PreClick", "OnClick", "PostClick" }) do
					local handler = self._scripts[script]
					if handler then handler(self, button, down) end
				end
			end
		end
	end)
	local frame = widget
	while frame and frame ~= env.UIParent do
		Guard(frame, client)
		frame = frame._parent
	end
end

sim.extend(function(client, env)
	client.invited, client.macros = {}, {}
	local function Refused(name)
		return function()
			client.errors[#client.errors + 1] = "ADDON_ACTION_BLOCKED: Dawnwatch called " .. name .. "(), which only the game's own code may"
		end
	end
	env.C_GuildInfo.Invite = Refused("C_GuildInfo.Invite")
	env.GuildInvite = Refused("GuildInvite")
	env.CanGuildInvite = function() return client.canInvite ~= false end
	env.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
	-- the game's flags for its own Add Member box (Blizzard_AutoComplete\AutoComplete.lua:39-42, 97 ; the numbers are the mock's)
	env.AUTOCOMPLETE_LIST = { GUILD_INVITE = { include = 0x1, exclude = 0x6 } }
	env.C_AutoComplete = { GetAutoCompleteResults = function(text, count, cursor, full, include, exclude)
		assert(type(text) == "string" and type(count) == "number" and type(cursor) == "number" and type(include) == "number" and type(exclude) == "number",
			"GetAutoCompleteResults: name, numResults, cursorPosition, allowFullMatch, includeFlags, excludeFlags")
		local out, wanted = {}, text:lower()
		for _, name in ipairs(client.knownNames or {}) do
			if #out < count and name:lower():sub(1, #wanted) == wanted then out[#out + 1] = { name = name, priority = 1, bnetID = 0 } end
		end
		return out
	end }
	-- 0.40.2 : the game's guild window, its buttons and its Add Member box (plain tables : nothing of them is drawn)
	local function GuildClub() return client.guild and 7001 or nil end
	local function Trusted() return (sim.trusted or 0) > 0 end
	env.C_Club = env.C_Club or {}
	env.C_Club.GetGuildClubId = GuildClub
	local guildWindow = { shown = false, selectedClubId = nil, tainted = false }
	client.guildWindow = guildWindow
	client.toggleGuildWindow = function(trusted)
		if guildWindow.shown then
			guildWindow.shown = false
			return
		end
		guildWindow.shown = true
		guildWindow.selectedClubId = client.lastClub or GuildClub()
		if not trusted then guildWindow.tainted = true end
	end
	local box = { shown = false, text = "", trusted = false }
	client.guildBox = box
	local editBox = {
		SetText = function(_, text) box.text = text end,
		GetText = function() return box.text end,
	}
	local dialog = { GetEditBox = function() return editBox end }
	env.StaticPopup_Visible = function(which)
		if box.shown and which == box.which then return "StaticPopup1", dialog end
		return nil
	end
	local inviteButton = {}
	function inviteButton:IsEnabled()
		return guildWindow.shown and guildWindow.selectedClubId ~= nil and guildWindow.selectedClubId == GuildClub()
			and client.canInvite ~= false and not client.guildFull
	end
	-- CommunitiesInviteButton_OnClick -> CommunitiesUtil.OpenInviteDialog -> StaticPopup_Show ; a hidden or disabled
	-- button does nothing when clicked (as Methods:Click in mock.lua)
	function inviteButton:Click()
		if not self:IsEnabled() then return end
		box.shown, box.text = true, ""
		box.which = client.guildListed and "ADD_GUILDMEMBER_WITH_FINDER_LINK" or "ADD_GUILDMEMBER"
		box.trusted = Trusted() and not guildWindow.tainted
	end
	env.CommunitiesFrame = {
		InviteButton = inviteButton,
		IsVisible = function() return guildWindow.shown end,
		GetSelectedClubId = function() return guildWindow.selectedClubId end,
	}
	env.GuildMicroButton = {
		GetName = function() return "GuildMicroButton" end,
		IsVisible = function() return true end,
		IsEnabled = function() return client.noGuildMicroButton ~= true end,
		Click = function() client.toggleGuildWindow(Trusted()) end,
	}
	client.acceptGuildBox = function(self)
		if not box.shown then error("the game's Add Member box is not open", 2) end
		box.shown = false
		if not box.trusted then
			self.errors[#self.errors + 1] = "ADDON_ACTION_FORBIDDEN: the Add Member box was opened by addon code; the game refuses its Accept (C_GuildInfo.Invite)"
			return
		end
		if box.text == "" then return end
		local who = box.text
		self.invited[#self.invited + 1] = who
		sim.after(0.3, function() self:fire("CHAT_MSG_SYSTEM", env.ERR_GUILD_INVITE_S:format(who)) end)
	end
	-- the player sends a line in chat themselves : the game's own code runs it
	client.typeInChat = function(self, text)
		local who = text:match("^/ginvite (.+)$")
		if who then
			self.invited[#self.invited + 1] = who
			sim.after(0.3, function() self:fire("CHAT_MSG_SYSTEM", env.ERR_GUILD_INVITE_S:format(who)) end)
			return
		end
		for _, act in ipairs(sim.chatActs or {}) do act(self, text) end
	end
end)
