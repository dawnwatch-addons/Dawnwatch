-- Stand-ins for the guild's avoid list (0.46.0) : the units of a party or raid (after mock_soft.lua, which names a
-- party's), guilds of others, invitations, the game's unit menus and unit tooltips.
--   sim.group.members may hold strangers' names.  sim.guildOf["Sneaky Rat"] = "Ninja Club" ; known only while that
--   member is in client.near.  client:menu("PARTY", context) opens a right-click menu : { { text, click }, ... }
--   client:unitTip(token) the lines Dawnwatch adds to that unit's tooltip.
local sim = ...

sim.guildOf = {}

sim.extend(function(client, env)
	local function InGroup(token)
		local group = sim.group
		if not group then return nil end
		local raid, party = tostring(token):match("^raid(%d+)$"), tostring(token):match("^party(%d)$")
		if raid then return group.raid and group.members[tonumber(raid)] or nil end
		if not party then return nil end
		local at = 0
		for _, name in ipairs(group.members) do
			if name ~= client.name then
				at = at + 1
				if at == tonumber(party) then return name end
			end
		end
	end
	local function Grouped(token) return tostring(token):find("^raid%d") ~= nil or tostring(token):find("^party%d") ~= nil end
	local name, exists, player, same, guild, faction = env.UnitName, env.UnitExists, env.UnitIsPlayer, env.UnitIsUnit, env.GetGuildInfo, env.UnitFactionGroup
	env.UnitName = function(token)
		if tostring(token):find("^raid%d") then return InGroup(token) end
		if client.nameless and InGroup(token) == client.nameless then return nil end
		return name(token)
	end
	env.UnitExists = function(token) if Grouped(token) then return InGroup(token) ~= nil end return exists(token) end
	env.UnitIsPlayer = function(token) if Grouped(token) then return InGroup(token) ~= nil end return player(token) end
	env.UnitFactionGroup = function(token) if Grouped(token) then return InGroup(token) and "Alliance" end return faction(token) end
	env.UnitIsUnit = function(a, b) if Grouped(a) and b == "player" then return InGroup(a) == client.name end return same(a, b) end
	env.GetGuildInfo = function(token)
		if token == nil or token == "player" then return guild(token) end
		local who = InGroup(token)
		if who then return (client.near or {})[who] and sim.guildOf[who] or nil end
		local unit = client.units[token]
		return unit and unit.guild
	end
	client.unitMenus, client.unitTips = {}, {}
	env.Menu = { ModifyMenu = function(tag, fn) -- every addon's function runs, in the order they came
		client.unitMenus[tag] = client.unitMenus[tag] or {}
		table.insert(client.unitMenus[tag], fn)
	end }
	env.Enum = env.Enum or {}
	env.Enum.TooltipDataType = env.Enum.TooltipDataType or { Unit = 2 }
	env.TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) client.unitTips[#client.unitTips + 1] = fn end }
	function client:menu(which, context)
		local out = {}
		local root = { CreateDivider = function() end, CreateTitle = function() end, CreateButton = function(_, text, click) out[#out + 1] = { text, click } end }
		for _, fn in ipairs(self.unitMenus["MENU_UNIT_" .. which]) do fn(nil, root, context) end
		return out
	end
	function client:unitTip(token)
		local lines, tip = {}, env.GameTooltip
		local add, get = tip.AddLine, rawget(tip, "GetUnit")
		rawset(tip, "AddLine", function(_, text) lines[#lines + 1] = text end)
		rawset(tip, "GetUnit", function() return nil, token end)
		for _, fn in ipairs(self.unitTips) do fn(tip, {}) end
		rawset(tip, "AddLine", nil)
		rawset(tip, "GetUnit", get)
		return lines
	end
end)
