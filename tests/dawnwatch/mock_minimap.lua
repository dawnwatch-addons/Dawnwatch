-- The minimap and the mouse, for the minimap button. A scenario moves the mouse with client.cursor = { x, y }.
local sim = ...

sim.extend(function(client, env)
	local minimap = env.CreateFrame("Frame", "Minimap", env.UIParent)
	minimap:SetSize(140, 140)
	minimap:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -20, -20)
	-- where the mock says every frame's middle is (mock.lua : GetCenter gives 800, 450)
	env.GetCursorPosition = function()
		local cursor = client.cursor or { 800, 450 }
		return cursor[1], cursor[2]
	end
end)
