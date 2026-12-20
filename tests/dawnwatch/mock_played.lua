-- The mock's part for 0.43.0, the levelling speedruns (/played) :
--   client.played      seconds played in all (default : 5 hours), counted on while the client is online
--   client.levelTime   seconds played at this level (default : 20 minutes), the same
--   RequestTimePlayed() answers TIME_PLAYED_MSG(total, this level) a moment later, as the game does. The game's chat
--   window (ChatFrame1) shows the answer as "Total time played: ..." while it listens for TIME_PLAYED_MSG, the way
--   ChatFrameMixin:SystemEventHandler does (Blizzard_ChatFrameBase\Mainline\ChatFrameOverrides.lua).
--   client.levelUp(level) : PLAYER_LEVEL_UP, and this level's time starts at nothing.
local sim = ...

sim.extend(function(client, env)
	client.played = client.played or 5 * 3600
	client.levelTime = client.levelTime or 20 * 60
	client.playedFrom = sim.uptime
	local function Now()
		local gone = math.max(0, sim.uptime - (client.playedFrom or sim.uptime))
		return math.floor(client.played + gone), math.floor(client.levelTime + gone)
	end
	client.timePlayed = Now
	client.playedAsked = 0
	env.RequestTimePlayed = function()
		client.playedAsked = client.playedAsked + 1
		sim.after(0.3, function()
			if client.env ~= env or not client.online then return end
			client:fire("TIME_PLAYED_MSG", Now())
		end)
	end
	-- the game's chat window listens for the answer (mock_chatbox.lua makes the windows : plain tables, given here what
	-- the game's frames have for events)
	local chat = env.ChatFrame1
	if not chat then
		chat = { AddMessage = function(_, text) client.chat[#client.chat + 1] = text end }
		env.ChatFrame1 = chat
	end
	local listens = { TIME_PLAYED_MSG = true }
	chat.IsEventRegistered = function(_, event) return listens[event] == true end
	chat.RegisterEvent = function(_, event) listens[event] = true end
	chat.UnregisterEvent = function(_, event) listens[event] = nil end
	local relay = env.CreateFrame("Frame")
	relay:RegisterEvent("TIME_PLAYED_MSG")
	relay:SetScript("OnEvent", function(_, event, total)
		if event == "TIME_PLAYED_MSG" and listens.TIME_PLAYED_MSG then chat:AddMessage("Total time played: " .. tostring(total)) end
	end)
	env.NUM_CHAT_WINDOWS = 10
	client.levelUp = function(level)
		client.played, client.levelTime = Now()
		client.levelTime, client.playedFrom = 0, sim.uptime
		client.level, client.me.level = level, level
		client:fire("PLAYER_LEVEL_UP", level)
	end
end)
