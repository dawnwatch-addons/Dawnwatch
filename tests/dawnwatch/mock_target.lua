-- Targeting by name, as far as the watch window's target buttons use it (0.35.0). Stand-ins written from this
-- build's SlashCommands.lua (/targetexact : SecureCmdOptionParse, then TargetUnit(name, true)) and from what TrueSpy's
-- author found the game to say ; nothing here proves the game answers so.
--   /targetexact <whole name>  the unit near (client.units : nameplates, mouseover...) whose whole name it is becomes
--                              the target (client.units.target, PLAYER_TARGET_CHANGED) ; with nobody of that name near,
--                              the game says "Unknown unit." on the system channel : a chat line, unless a chat
--                              filter (ChatFrameUtil.AddMessageEventFilter) leaves it out
--   /startattack               client.attacking, when the target can be attacked
--   client.targeted            every name a macro tried to target, in order
local sim = ...

local function Whole(unit)
	if type(unit) ~= "table" or type(unit.name) ~= "string" then return nil end
	return unit.surname and (unit.name .. " " .. unit.surname) or unit.name
end

sim.extend(function(client, env)
	client.chatFilters, client.targeted = {}, {}
	env.ERR_UNIT_NOT_FOUND = "Unknown unit."
	if env.ChatFrameUtil then
		env.ChatFrameUtil.AddMessageEventFilter = function(event, fn)
			assert(type(event) == "string" and type(fn) == "function", "AddMessageEventFilter: an event and a function")
			client.chatFilters[event] = client.chatFilters[event] or {}
			table.insert(client.chatFilters[event], fn)
		end
	end
end)

-- A line of the game's own on the system channel : through the chat filters, then into chat.
function sim.systemLine(client, text)
	for _, fn in ipairs(client.chatFilters.CHAT_MSG_SYSTEM or {}) do
		if fn(nil, "CHAT_MSG_SYSTEM", text) then return false end
	end
	client.chat[#client.chat + 1] = text
	return true
end

sim.macroActs = sim.macroActs or {}
sim.macroActs[#sim.macroActs + 1] = function(client, macro)
	for line in (macro .. "\n"):gmatch("([^\n]*)\n") do
		local name = line:match("^/targetexact (.+)$")
		if name then
			client.targeted[#client.targeted + 1] = name
			local found
			for token, unit in pairs(client.units) do
				if token ~= "target" and not token:find("target$") and Whole(unit) == name then found = unit end
			end
			if found then client:unit("target", found) else sim.systemLine(client, "Unknown unit.") end
		elseif line:match("^/startattack") then
			local target = client.units.target
			if target and target.hostile and not target.dead then client.attacking = true end
		end
	end
end
