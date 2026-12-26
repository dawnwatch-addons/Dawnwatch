-- Dawnwatch: the spine. Game events, the addon's own signals, timers, the clock, who the player is, and the
-- order in which the parts start. No feature lives here.
local ADDON, ns = ...

local Config = ns.Config

------------------------------------------------------------------------------------------------------------
-- Chat output

local TAG = "|cffc9a24bDawnwatch|r "

local function Say(frame, text)
	if frame and frame.AddMessage then frame:AddMessage(TAG .. tostring(text)) end
end

-- The answer to something the player just did (a click, a command) : in the chat tab in front, where they look.
-- Before 0.23.0 every line went to the main tab, which a player reading another tab never saw.
function ns.Print(text)
	local front = SELECTED_CHAT_FRAME
	Say(type(front) == "table" and front.AddMessage and front or DEFAULT_CHAT_FRAME, text)
end

-- A line nobody asked for (0.23.0, a guildmate's wish: fewer lines, sorted by kind, or in a tab of their own, as the
-- game does with its channels). Each kind goes to the chat tab the player picked for it on Settings, Chat Box, or
-- nowhere. Every new line of that sort goes through here with one of Chatbox.KINDS, never through ns.Print.
-- Returns whether it was said.
function ns.Notify(kind, text)
	local frame = ns.Chatbox.Frame(kind)
	if not frame then return false end
	Say(frame, text)
	return true
end

-- Where Dawnwatch's chat lines go. The tab is kept by its name, so a character whose tab of that name is closed (or
-- who has none) gets the lines in the main tab instead, and never in some other tab that happens to have its number.
local Chatbox = {}
ns.Chatbox = Chatbox
Chatbox.MAIN, Chatbox.OFF = "main", "off"
Chatbox.KINDS = {
	{ key = "calls", setting = "chatCalls", title = "Calls for help",
		text = "A guildmate's call coming in, who rides to yours, a call secured or expired, the calls open when you log in, and a call Dawnwatch sends by itself." },
	{ key = "enemies", setting = "chatEnemies", title = "Enemies near",
		text = "The watch: enemies coming near, what guildmates and your group see, kill-on-sight names added by guildmates or by Dawnwatch, fights won, and someone on the guild's avoid list in your group." },
	{ key = "asks", setting = "chatAsks", title = "Requests and polls",
		text = "A crafting request you can make, a guildmate asking the bank (officers), the answers to your own requests, and polls." },
	{ key = "news", setting = "chatNews", title = "Guild news",
		text = "Events and raid nights posted, someone joining the guild, a recruit's first day, and achievements." },
	{ key = "own", setting = "chatOwn", title = "Your camp, plan and loot",
		text = "Your camp going on or off the map by itself, things put down at it, your plan's materials complete, a profession gone, something reserved dropping, a key that did not take." },
	{ key = "updates", setting = "chatUpdates", title = "Dawnwatch updates",
		text = "Your Dawnwatch out of date, the officers' message of the day, and a guildmate running a newer version." },
}
local SETTING = {}
for _, kind in ipairs(Chatbox.KINDS) do SETTING[kind.key] = kind.setting end

local COMBAT_LOG = 2 -- ChatFrame2 is the combat log (COMBATLOG = ChatFrame2) : never offered

local function Fold(text) return string.lower(tostring(text or "")) end

-- The player's chat tabs now : { { index = 1, name = "General" }, ... }, the main one first, the combat log left out.
function Chatbox.Tabs()
	local tabs = { { index = 1, name = (type(FCF_GetChatWindowInfo) == "function" and FCF_GetChatWindowInfo(1)) or "General" } }
	if type(FCF_IsChatWindowIndexActive) ~= "function" or type(FCF_GetChatWindowInfo) ~= "function" then return tabs end
	local most = Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows or 10
	for index = 2, most do
		if index ~= COMBAT_LOG and FCF_IsChatWindowIndexActive(index) then
			local name = FCF_GetChatWindowInfo(index)
			if type(name) == "string" and name ~= "" then tabs[#tabs + 1] = { index = index, name = name } end
		end
	end
	return tabs
end

-- The open tab of that name (not the main one) : its number, or nil.
function Chatbox.Find(name)
	for _, tab in ipairs(Chatbox.Tabs()) do
		if tab.index ~= 1 and Fold(tab.name) == Fold(name) then return tab.index end
	end
end

-- What a kind is set to : "main", "off" or a tab's name.
function Chatbox.Chosen(kind)
	local value = ns.Store and ns.Store.Setting(SETTING[kind] or "")
	if type(value) ~= "string" or value == "" then return Chatbox.MAIN end
	return value
end

-- Where a kind's lines go now : a chat frame, or nil for nowhere. A kind Dawnwatch does not know goes to the main tab.
function Chatbox.Frame(kind)
	local chosen = Chatbox.Chosen(kind)
	if chosen == Chatbox.OFF then return nil end
	local index = chosen ~= Chatbox.MAIN and Chatbox.Find(chosen)
	local frame = index and (type(FCF_GetChatFrameByID) == "function" and FCF_GetChatFrameByID(index) or _G["ChatFrame" .. index])
	return frame or DEFAULT_CHAT_FRAME
end

-- In words, for the self-check : "Calls for help: General; Guild news: Dawnwatch (not open: General); ..."
function Chatbox.Describe()
	local main, parts = Chatbox.Tabs()[1].name, {}
	for _, kind in ipairs(Chatbox.KINDS) do
		local chosen, where = Chatbox.Chosen(kind.key), nil
		if chosen == Chatbox.OFF then
			where = "nowhere"
		elseif chosen == Chatbox.MAIN then
			where = main
		else
			where = Chatbox.Find(chosen) and chosen or (chosen .. " (not open: " .. main .. ")")
		end
		parts[#parts + 1] = kind.title .. ": " .. where
	end
	return table.concat(parts, "; ")
end

------------------------------------------------------------------------------------------------------------
-- Errors in one handler must not silence the others.

local function Report(problem)
	local handler = type(geterrorhandler) == "function" and geterrorhandler() or nil
	if handler then handler(problem) end
end

function ns.Safely(fn, ...)
	local ok, problem = pcall(fn, ...)
	if not ok then Report(problem) end
	return ok
end

------------------------------------------------------------------------------------------------------------
-- The addon's own signals : ns.Listen("RALLY_CHANGED", fn), ns.Fire("RALLY_CHANGED", id)

local listeners = {}

function ns.Listen(signal, fn)
	listeners[signal] = listeners[signal] or {}
	table.insert(listeners[signal], fn)
end

function ns.Fire(signal, ...)
	local list = listeners[signal]
	if not list then return end
	for index = 1, #list do ns.Safely(list[index], ...) end
end

------------------------------------------------------------------------------------------------------------
-- Game events. This client raises an error when an unknown event is registered, so every registration is
-- tried and the ones it refused are kept for /dw diag.

local frame = CreateFrame("Frame")
local unitFrame = CreateFrame("Frame")
local handlers, unitHandlers = {}, {}
ns.refusedEvents = {}

local function Valid(event)
	if C_EventUtils and C_EventUtils.IsEventValid then
		local ok, valid = pcall(C_EventUtils.IsEventValid, event)
		if ok and valid == false then return false end
	end
	return true
end

function ns.OnEvent(event, fn)
	if not handlers[event] then
		if not Valid(event) or not pcall(frame.RegisterEvent, frame, event) then
			ns.refusedEvents[event] = true
			return false
		end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
	return true
end

-- For events that carry a unit : only the player's are delivered.
function ns.OnPlayerEvent(event, fn)
	if not unitHandlers[event] then
		if not Valid(event) or not pcall(unitFrame.RegisterUnitEvent, unitFrame, event, "player") then
			ns.refusedEvents[event] = true
			return false
		end
		unitHandlers[event] = {}
	end
	table.insert(unitHandlers[event], fn)
	return true
end

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for index = 1, #list do ns.Safely(list[index], ...) end
end)

unitFrame:SetScript("OnEvent", function(_, event, ...)
	local list = unitHandlers[event]
	if not list then return end
	for index = 1, #list do ns.Safely(list[index], ...) end
end)

------------------------------------------------------------------------------------------------------------
-- Time. Calls are dated by the realm's clock, which every guildmate shares ; the computer's own clock is the
-- fallback, and GetTime (seconds since the game started) is for pacing only.

function ns.Now()
	if type(GetServerTime) == "function" then
		local ok, now = pcall(GetServerTime)
		if ok and type(now) == "number" then return now end
	end
	return time()
end

function ns.Uptime()
	return GetTime()
end

function ns.After(seconds, fn)
	C_Timer.After(seconds, function() ns.Safely(fn) end)
end

function ns.Every(seconds, fn)
	return C_Timer.NewTicker(seconds, function() ns.Safely(fn) end)
end

function ns.Random(low, high)
	return low + (high - low) * math.random()
end

------------------------------------------------------------------------------------------------------------
-- Who the player is.

local me, myClass

-- The player's name as guildmates see it. The realm's own spelling of it, learned from the echo of one of
-- the player's own messages, wins over what the client says of the "player" unit (they may differ : names
-- here have two words) and is remembered for the next session.
function ns.Me()
	if not me then
		local saved = ns.Store and ns.Store.char and ns.Store.char.me
		if type(saved) == "string" and saved ~= "" then
			me = saved
		else
			-- first name and surname : this game hands them back as two values
			local name, second = UnitName("player")
			local hidden = issecretvalue and (issecretvalue(name) or issecretvalue(second))
			if type(name) == "string" and not hidden then me = ns.Util.Joined(name, second) end
		end
	end
	return me
end

function ns.LearnMe(name)
	if type(name) ~= "string" or name == "" or name == me then return end
	-- a first name alone never replaces first name and surname : it would make two characters of one
	if me and me:find(" ", 1, true) and ns.Util.FirstName(me) == name then return end
	local was = me
	me = name
	if ns.Store and ns.Store.char then ns.Store.char.me = name end
	ns.Fire("ME_CHANGED", name, was)
end

function ns.MyClass()
	if not myClass then
		local _, token = UnitClass("player")
		if type(token) == "string" then myClass = token end
	end
	return myClass
end

-- The guild's name, or nil while the game has not said yet or when the character has none.
function ns.Guild()
	if type(IsInGuild) == "function" and not IsInGuild() then return nil end
	if type(GetGuildInfo) ~= "function" then return nil end
	local name = GetGuildInfo("player")
	if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
	return name
end

------------------------------------------------------------------------------------------------------------
-- Start-up. A part is a table with any of Init (saved data is there), Login (the character is in the world's
-- data), Ready (the guild is known and messages may go out).

local parts = {}
local loaded, loggedIn, ready = false, false, false
local guildNow            -- the guild the parts are bound to

function ns.Part(name, part)
	part = part or {}
	part.name = name
	parts[#parts + 1] = part
	ns[name] = part
	return part
end

local function Each(method)
	for index = 1, #parts do
		local part = parts[index]
		if type(part[method]) == "function" then ns.Safely(part[method]) end
	end
end

local function TryReady()
	if ready or not loggedIn or not ns.Guild() then return end
	ready = true
	guildNow = ns.Guild()
	Each("Ready")
	ns.Fire("READY")
end

function ns.IsReady()
	return ready
end

ns.OnEvent("ADDON_LOADED", function(name)
	if name ~= ADDON or loaded then return end
	loaded = true
	ns.Store.Load()
	Each("Init")
end)

ns.OnEvent("PLAYER_LOGIN", function()
	loggedIn = true
	Each("Login")
	TryReady()
	-- Right after login the game may not have said which guild the character is in. Asking for the roster
	-- makes it say ; this stops as soon as the guild is known, or after a minute for a character without one.
	local tries = 0
	local function Poll()
		if ready then return end
		tries = tries + 1
		if type(IsInGuild) == "function" and IsInGuild() then ns.Compat.RequestRoster() end
		TryReady()
		if not ready and tries < 20 then ns.After(3, Poll) end
	end
	ns.After(2, Poll)
end)

-- The guild's name can arrive after login.
ns.OnEvent("PLAYER_GUILD_UPDATE", function(unit)
	-- the event comes for other units too ; only the player's own guild matters here
	if unit ~= nil and (ns.Compat.IsSecret(unit) or unit ~= "player") then return end
	if not ready then return TryReady() end
	local guild = ns.Guild()
	if guild ~= guildNow then
		guildNow = guild
		ns.Fire("GUILD_CHANGED")
	end
end)
ns.OnEvent("GUILD_ROSTER_UPDATE", TryReady)
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
	TryReady()
	ns.Fire("ENTERING_WORLD")
end)
