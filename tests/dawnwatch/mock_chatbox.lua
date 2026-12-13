-- The chat windows (0.23.0, Settings, Chat Box). Ten of them, as in the game (ChatFrame1 to ChatFrame10) : the main
-- one, "General", and ChatFrame2, the combat log, are there from the start ; a scenario opens others with
-- client:openTab("Dawnwatch") and closes them with client:closeTab(index). The tab in front is SELECTED_CHAT_FRAME
-- (client:front(index)). Each window keeps its own lines (client.tabs[index]) ; client.chat keeps every line of all
-- of them, so Client:said finds a line wherever it went.
local sim = ...

sim.extend(function(client, env)
	local windows = { { name = "General", shown = true, docked = true }, { name = "Combat Log", docked = true } }
	for index = 3, 10 do windows[index] = { name = "" } end
	client.windows, client.tabs = windows, {}
	for index = 1, 10 do
		local lines = {}
		client.tabs[index] = lines
		env["ChatFrame" .. index] = {
			AddMessage = function(_, text)
				assert(type(text) == "string", "AddMessage: text expected")
				lines[#lines + 1] = text
				client.chat[#client.chat + 1] = text
			end,
			GetID = function() return index end,
		}
	end
	env.DEFAULT_CHAT_FRAME = env.ChatFrame1
	env.SELECTED_CHAT_FRAME = env.ChatFrame1
	env.FCF_GetChatFrameByID = function(index) return env["ChatFrame" .. index] end
	env.FCF_IsChatWindowIndexActive = function(index)
		local window = windows[index]
		return window ~= nil and (window.shown or window.docked) and true or false
	end
	-- name, size, r, g, b, a, shown, locked, docked, uninteractable
	env.FCF_GetChatWindowInfo = function(index)
		local window = windows[index] or { name = "" }
		return window.name, 14, 0, 0, 0, 0.25, window.shown, false, window.docked, false
	end

	local Client = getmetatable(client).__index
	-- what the game does when the player right-clicks a tab, Create New Window : the first free window gets the name
	function Client:openTab(name)
		for index = 3, 10 do
			local window = self.windows[index]
			if not (window.shown or window.docked) then
				window.name, window.docked = name, true
				self:fire("UPDATE_CHAT_WINDOWS")
				return index
			end
		end
	end
	function Client:closeTab(index)
		local window = self.windows[index]
		window.shown, window.docked = false, false
		if self.env.SELECTED_CHAT_FRAME == self.env["ChatFrame" .. index] then self.env.SELECTED_CHAT_FRAME = self.env.ChatFrame1 end
		self:fire("UPDATE_CHAT_WINDOWS")
	end
	function Client:renameTab(index, name)
		self.windows[index].name = name
		self:fire("UPDATE_CHAT_WINDOWS")
	end
	function Client:front(index) self.env.SELECTED_CHAT_FRAME = self.env["ChatFrame" .. index] end
	-- whether a line holding `text` went to that chat window
	function Client:saidIn(index, text)
		for _, line in ipairs(self.tabs[index]) do
			if line:find(text, 1, true) then return true end
		end
		return false
	end
end)
