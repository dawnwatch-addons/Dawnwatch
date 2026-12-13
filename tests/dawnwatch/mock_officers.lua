-- Guild ranks for the simulated guildmates. A scenario sets client.rankIndex (0 is the Guild Master) and, if it
-- likes, client.rankName ; the roster every other client sees carries them. Without that everyone is rank 3.
local sim = ...

local NAMES = { [0] = "Guild Master", [1] = "Officer", [2] = "Veteran", [3] = "Member", [4] = "Initiate" }

sim.extend(function(client, env)
	local before = env.GetGuildRosterInfo
	env.GetGuildRosterInfo = function(index)
		local row = { before(index) }
		if row[1] == nil then return nil end
		for _, other in ipairs(sim.clients) do
			if other.wire == row[1] and other.rankIndex then
				row[2], row[3] = other.rankName or NAMES[other.rankIndex] or ("Rank " .. other.rankIndex), other.rankIndex
			end
		end
		return unpack(row, 1, 17)
	end
end)
