-- A picture of Settings, Chat Box (0.23.0) : a tab called Dawnwatch made in the game's chat box, guild news and the
-- watch's lines sent to it, requests and polls to nowhere. Everything is put back afterwards for the pictures after.
local tab = A:openTab("Dawnwatch")
A.ns.Store.Set("chatNews", "Dawnwatch")
A.ns.Store.Set("chatEnemies", "Dawnwatch")
A.ns.Store.Set("chatAsks", "off")
A:slash("/dw chatbox")
sim.advance(1)
shot("chatbox", A, "DawnwatchHub")
for _, key in ipairs({ "chatNews", "chatEnemies", "chatAsks" }) do A.ns.Store.Set(key, "main") end
A:closeTab(tab)
