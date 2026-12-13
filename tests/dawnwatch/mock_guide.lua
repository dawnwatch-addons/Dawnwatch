-- The mock's part for 0.27.0, the Gear Guide :
--   client.talents = { { name, points }, ... }   the talent trees (C_SpecializationInfo.GetSpecializationInfo)
--   sim.itemStats[item] = { ITEM_MOD_STRENGTH_SHORT = 12, ... }   what C_Item.GetItemStats says of an item
local sim = ...

sim.itemStats = sim.itemStats or {}

sim.extend(function(client, env)
	env.C_SpecializationInfo = {
		GetSpecializationInfo = function(index)
			local tree = client.talents and client.talents[index]
			if not tree then return 0 end
			-- specId, name, description, icon, role, primaryStat, pointsSpent, ...
			return 100 + index, tree[1], "", 0, nil, nil, tree[2]
		end,
	}
	env.C_Item.GetItemStats = function(link)
		local id = tonumber(tostring(link):match("item:(%d+)"))
		local stats = id and sim.itemStats[id]
		if not stats then return nil end
		local out = {}
		for key, value in pairs(stats) do out[key] = value end
		return out
	end
	env.ITEM_MOD_STRENGTH_SHORT, env.ITEM_MOD_STAMINA_SHORT, env.ITEM_MOD_AGILITY_SHORT = "Strength", "Stamina", "Agility"
end)
