-- Dawnwatch: keys (0.19.0, the user: "the ability to rebind /dw to J and make guild shift+J, (this will also have to
-- overwrite kinfolk if kinfolk has already replaced that keybind)").
--
-- J opens Dawnwatch and Shift+J the game's guild window, by default ; either key can be changed or turned off
-- (Settings, Look ; /dw keys). They are the game's temporary bindings (Compat.SetKeys) : the player's own key
-- bindings are never written, and turning a key off gives it back to whatever it did before. Another addon may
-- take J the same way at login (KinFolk does, when its J option is on) ; Dawnwatch sets its keys a moment after
-- login and again after every loading screen, so the newest, Dawnwatch's, is the one the key runs. The game takes
-- no binding in a fight : a change waits for the fight's end.
local ADDON, ns = ...

local Store, Compat = ns.Store, ns.Compat

local Keys = ns.Part("Keys")

local BUTTON = "DawnwatchKeyButton"
local GUILD_ACTION = "TOGGLEGUILDTAB"   -- the game's own "open the guild window" (Bindings_Camelot.xml:1244)

Keys.CHOICES = { { "", "None" }, { "J", "J" }, { "SHIFT-J", "Shift+J" }, { "CTRL-J", "Ctrl+J" }, { "ALT-J", "Alt+J" },
	{ "G", "G" }, { "SHIFT-G", "Shift+G" }, { "CTRL-G", "Ctrl+G" }, { "F9", "F9" }, { "F10", "F10" } }

local owner, waiting
Keys.state = nil          -- the last setting : "set", "combat", "missing"

-- "SHIFT-J" -> "Shift+J"
function Keys.Name(key)
	if type(key) ~= "string" or key == "" then return "none" end
	return (key:gsub("SHIFT%-", "Shift+"):gsub("CTRL%-", "Ctrl+"):gsub("ALT%-", "Alt+"))
end

-- The hidden button the key clicks : it opens or closes the hub.
local function Owner()
	if not owner then
		owner = CreateFrame("Button", BUTTON, UIParent)
		owner:SetScript("OnClick", function() ns.Hub.Toggle() end)
	end
	return owner
end

local function Wanted()
	local open, guild = Store.Setting("keyOpen") or "", Store.Setting("keyGuild") or ""
	if guild == open then guild = "" end
	return open, guild
end

-- Set the keys as chosen. Returns "set", "combat" (waits for the fight's end) or "missing".
function Keys.Apply()
	local open, guild = Wanted()
	local list = {}
	if open ~= "" then list[#list + 1] = { key = open, button = BUTTON } end
	if guild ~= "" then list[#list + 1] = { key = guild, action = GUILD_ACTION } end
	local result = Compat.SetKeys(Owner(), list)
	waiting = result == "combat"
	Keys.state = result
	ns.Fire("KEYS_CHANGED")
	return result
end

-- Does each chosen key do what Dawnwatch set it to ? { open = true/false/nil, guild = ... } (nil : no key chosen).
function Keys.Check()
	local open, guild = Wanted()
	local out = {}
	if open ~= "" then out.open = (Compat.KeyAction(open) or ""):find(BUTTON, 1, true) ~= nil end
	if guild ~= "" then out.guild = Compat.KeyAction(guild) == GUILD_ACTION end
	return out
end

-- What the keys do, in a sentence.
function Keys.Describe()
	local open, guild = Wanted()
	local held = Keys.Check()
	local parts = {}
	if open ~= "" then parts[#parts + 1] = Keys.Name(open) .. " opens Dawnwatch" .. (held.open and "" or " (NOT NOW: " .. Keys.Taker(open) .. ")") end
	if guild ~= "" then parts[#parts + 1] = Keys.Name(guild) .. " opens the guild window" .. (held.guild and "" or " (NOT NOW: " .. Keys.Taker(guild) .. ")") end
	if #parts == 0 then return "Dawnwatch sets no keys." end
	return table.concat(parts, "; ") .. (waiting and ". Set after the fight." or ".")
end

-- Who holds a key Dawnwatch could not take, as far as can be told.
function Keys.Taker(key)
	if waiting then return "after the fight" end
	if Keys.state == "missing" then return "this client takes no bindings from addons" end
	local action = Compat.KeyAction(key) or ""
	if action:find("KinFolk", 1, true) then return "KinFolk's J key option holds it: turn that off in KinFolk" end
	return action ~= "" and ("it runs " .. action) or "it does nothing"
end

local function Settle()
	local result = Keys.Apply()
	if result ~= "set" then return end
	local held = Keys.Check()
	local open = Wanted()
	if open ~= "" and held.open == false and not Keys.told then
		Keys.told = true
		ns.Notify("own", Keys.Name(open) .. " did not take: " .. Keys.Taker(open) .. ". /dw keys")
	end
end

function Keys.Login()
	-- a moment after login, so that what other addons set at login comes first and Dawnwatch's is the newest
	ns.After(2, Settle)
	ns.OnEvent("PLAYER_ENTERING_WORLD", function() ns.After(1, Settle) end)
	ns.OnEvent("PLAYER_REGEN_ENABLED", function() if waiting then Settle() end end)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "keyOpen" or key == "keyGuild" then
			Keys.told = nil
			Settle()
		end
	end)
	ns.Commands.Add("keys", function()
		Settle()
		ns.Print(Keys.Describe() .. " Change them on Settings, Look.")
	end, "/dw keys - which keys open Dawnwatch and the guild window (change them on Settings, Look)")
end
