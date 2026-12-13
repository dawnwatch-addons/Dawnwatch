-- The Christmas look (0.21.0) follows this computer's calendar : date("*t") with no moment given. A scenario puts
-- one client's calendar on a day of its choosing with client.today = { month = 12, day = 2 } ; the hour and the
-- moments other parts ask about (date("*t", at)) stay as the clock says.
-- Named to load after every other mock_*.lua : mock_ledger.lua and mock_chat.lua put a date() of their own, and this
-- one wraps whichever is there.
local sim = ...

sim.extend(function(client, env)
	local date = env.date
	env.date = function(format, at)
		local answer = date(format, at)
		if format == "*t" and at == nil and type(client.today) == "table" and type(answer) == "table" then
			answer.month = client.today.month or answer.month
			answer.day = client.today.day or answer.day
		end
		return answer
	end
end)

-- Santa's sleigh (0.22.0) flies lower where the screen has little room above the window. Every widget's top is 700
-- in this mock ; the screen's own top is 900, its height, so a window has room above it unless a scenario moves it
-- (client.screenTop).
sim.extend(function(client, env)
	rawset(env.UIParent, "GetTop", function() return client.screenTop or 900 end)
end)
