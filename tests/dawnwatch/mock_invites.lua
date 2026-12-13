-- The guild invite as this client allows it (0.25.1), and the game's secure action button as far as Dawnwatch's
-- Invite button uses it.
--   C_GuildInfo.Invite (and the old GuildInvite) refuse addon code : KinFolk's author saw the game say "only available
--   to the Blizzard UI" for it. A call here is an error, and fails the scenario.
--   SecureActionButtonTemplate : attributes kept ; a click runs the action the attributes name on the press or the
--   release as the game would (useOnKeyDown, else the "cast on key down" setting, on unless client.keyUp), for the
--   clicks the button was registered for ; which attribute counts is picked by the keys held and the mouse button,
--   as the game picks it (0.35.0 : shift-type1, type2, then type...) ; a macro's /ginvite is the game's own code and invites : client.invited
--   lists who the game was asked to invite. PreClick and PostClick run round it.
--   CanGuildInvite : client.canInvite (true unless a scenario sets it false).
--   A secure button, and every frame that holds it, refuses to be shown, hidden, moved or changed by addon code in a
--   fight (client.combat), as the game does ("ADDON_ACTION_BLOCKED") : an error, which fails the scenario.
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
			local who = macro:match("^/ginvite (.+)$")
			if who then client.invited[#client.invited + 1] = who end
			-- the game's other guild slash commands (0.32.0 : /gpromote, /gmotd) : mock_paths.lua
			for _, act in ipairs(sim.macroActs or {}) do act(client, macro) end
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
end)
