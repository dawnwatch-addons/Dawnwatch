-- What requests, events and polls need of the client beyond mock.lua : a clock that can tell the day and the
-- hour, and the game's own guild calendar (empty unless a scenario fills client.calendar).
local sim = ...

sim.extend(function(client, env)
	-- the game's date and time work in the player's own time zone ; here that is the test machine's
	env.date = function(format, moment)
		return os.date(format or "%c", math.floor(moment or sim.server))
	end
	env.time = function(parts)
		if parts then return os.time(parts) end
		return math.floor(sim.server)
	end
	env.C_Calendar = {
		OpenCalendar = function() client.calendarAsked = (client.calendarAsked or 0) + 1 end,
		GetNumGuildEvents = function() return #(client.calendar or {}) end,
		GetGuildEventInfo = function(index) return (client.calendar or {})[index] end,
	}
end)
