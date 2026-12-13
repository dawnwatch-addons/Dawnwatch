-- What the roster pages need of the client beyond mock.lua : notes and ranks in the guild roster, the time
-- since a member was last online, the leave to read officer notes, and the function that invites to a group.
-- A stand-in : it answers the way installed addons use these functions on this client, not the way the game does.
--
--   sim.roster["First Last"] = { rank = "Officer", rankIndex = 1, note = "...", officer = "...",
--                                 away = { years, months, days, hours },
--                                 hide = { rank = true, note = true, officer = true, level = true, zone = true,
--                                          class = true, online = true, name = true, away = true } }
--   client.officer = true          this character may read officer notes
--   client.officerHidden = true    the game hides the answer to that question
--   client.noLastOnline = true     the client has no GetGuildRosterLastOnline (set, then client:reload())
--   client.noInvite = true         the client has no C_PartyInfo.InviteUnit (set, then client:reload())
--   client.invites                 the names the game was asked to invite, in order
local sim = ...

sim.roster = {}

-- position of each field in what GetGuildRosterInfo returns
local FIELD = { name = 1, rank = 2, rankIndex = 3, level = 4, zone = 6, note = 7, officer = 8, online = 9, class = 11 }
local KIND = { rankIndex = "number", level = "number", online = "boolean" }

local function Key(wire)
	return (tostring(wire):match("^([^%-]*)"))
end

sim.extend(function(client, env)
	local base = env.GetGuildRosterInfo
	env.GetGuildRosterInfo = function(index)
		local row = { base(index) }
		if row[1] == nil then return end
		local more = sim.roster[Key(row[1])]
		if more then
			if more.rank then row[2] = more.rank end
			if more.rankIndex then row[3] = more.rankIndex end
			if more.note then row[7] = more.note end
			if more.officer then row[8] = more.officer end
			for field in pairs(more.hide or {}) do
				if FIELD[field] then row[FIELD[field]] = sim.secret(KIND[field] or "string") end
			end
		end
		return unpack(row, 1, 11)
	end

	if not client.noLastOnline then
		env.GetGuildRosterLastOnline = function(index)
			local row = client:roster()[index]
			if not row or row[9] then return end
			local more = sim.roster[Key(row[1])]
			if not more or not more.away then return end
			if more.hide and more.hide.away then return sim.secret("number"), sim.secret("number"), sim.secret("number"), sim.secret("number") end
			return more.away[1], more.away[2], more.away[3], more.away[4]
		end
	end

	env.C_GuildInfo.CanViewOfficerNote = function()
		if client.officerHidden then return sim.secret("boolean") end
		return client.officer == true
	end

	client.invites = {}
	if not client.noInvite then
		env.C_PartyInfo = { InviteUnit = function(name)
			assert(type(name) == "string" and name ~= "", "InviteUnit: a name expected")
			client.invites[#client.invites + 1] = name
		end }
	end
end)
