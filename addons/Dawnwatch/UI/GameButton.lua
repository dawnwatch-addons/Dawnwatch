-- Dawnwatch: the game's own button, for what this client refuses to addon code (0.32.0) : promoting a guildmate one
-- rank (/gpromote, Features\Paths.lua) and setting the guild's message of the day (/gmotd, UI\GuildInfoTab.lua).
--
-- 0.40.0 : a macro may run only the game's secure slash commands. /gpromote is one
-- (Blizzard_ChatFrameBase\Shared\SlashCommands.lua:778, CheckAddSecureSlashCommand) ; /gmotd (1094) and /ginvite
-- (1083) are not, and the game refused /ginvite from this button's kind with "A macro script has been blocked from
-- an action only available to the Blizzard UI" (the user, 2026-12-17). So a view may give, instead of a macro, a
-- line to copy (view.copy) : the window shows it in a box, the button marks it for Ctrl+C, and the player pastes it
-- in chat and sends it, which the game takes.
--
-- As with Add a Member (UI\InviteDialog.lua, 0.25.1), the button is the game's SecureActionButtonTemplate with the
-- game's slash command for its macro, laid over a button of Dawnwatch's look : the player's click runs the command as
-- if typed. Dawnwatch writes the macro before the click and never calls the guild functions itself
-- (C_GuildInfo.Promote, SetMOTD : Core\Compat.lua, "The guild's ranks"). Whether this client takes the macro is
-- unproven until a guild tries it ; the window says what to type in chat where it has no such button.
--
-- A secure button, and the window that holds it, cannot be shown, hidden or changed in a fight : the window does
-- not open in one, and closes as one starts.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat

local GameButton = ns.Part("GameButton")

local WINDOW = "DawnwatchGameAction"
local WIDTH, HEIGHT = 460, 282

local window, intro, act, secure, close, status, copyLine
local shownView    -- the view drawn last
local spec          -- what the window is for now : { title, draw = function() return view end, clicked = function() end }
local clickedAt

local function Fight() return Compat.InCombat() end

-- The secure button's macro, out of a fight only ; nil : a click does nothing.
local function Aim(macro)
	if not secure or Fight() then return end
	if macro then
		secure:SetAttribute("type", "macro")
		secure:SetAttribute("macrotext", macro)
	else
		secure:SetAttribute("type", nil)
		secure:SetAttribute("macrotext", nil)
	end
	secure:SetShown(macro ~= nil)
end

-- view = { text, label, macro (nil : not now), status, colour, typed (what to type in chat without the button),
-- copy (0.40.0 : a line for the player to copy and send in chat, for a command no macro may run ; then no macro) }
local function Draw()
	if not window or not window:IsShown() or Fight() or not spec then return end
	local view = spec.draw() or {}
	shownView = view
	if window.dwTitle then window.dwTitle:SetText(spec.title) end
	intro:SetText(view.text or "")
	act:SetLabel(view.label or "Go")
	local copying = view.copy ~= nil
	copyLine:SetShown(copying)
	copyLine:SetLine(view.copy or "")
	act:SetOn((view.macro ~= nil and secure ~= nil) or copying)
	Aim((not copying) and view.macro or nil)
	local line = view.status or ""
	if not secure and view.typed and not copying then
		line = "This client gives Dawnwatch no game button: type " .. view.typed .. " in chat and press Enter." .. (line ~= "" and (" " .. line) or "")
	end
	status:SetText(line)
	Kit.Colour(status, view.colour or "dim")
end
GameButton.Draw = Draw

local function Clicked()
	if clickedAt and ns.Uptime() - clickedAt < 0.5 then return end -- a click told twice (pressed and let go)
	clickedAt = ns.Uptime()
	if spec and spec.clicked then ns.Safely(spec.clicked) end
	Draw()
end

local function Build()
	window = Kit.Window(WINDOW, WIDTH, HEIGHT, "Dawnwatch", false)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	window:Hide()
	local top, left, inner = window.dwTop, 16, WIDTH - 32

	intro = Kit.Text(window, 12, "text")
	intro:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 12))
	intro:SetWidth(inner)
	intro:SetHeight(96)
	intro:SetWordWrap(true)
	intro:SetJustifyV("TOP")

	-- a line to copy (view.copy) : the button marks it ; the game's button stays hidden
	copyLine = Kit.CopyLine(window, inner, 24, "game-line")
	copyLine:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 112))
	copyLine:Hide()
	Kit.Tip(copyLine, "The line to send", "The game takes this only when you send it in chat yourself. Click it and press Ctrl+C to copy it.")

	act = Kit.Button(window, "Go", 200, 28, "gold")
	act:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 144))
	act:SetScript("OnClick", function()
		if not (shownView and shownView.copy) then return end
		copyLine:Select()
		Clicked()
	end)
	local made, native = Kit.Make("Button", nil, window, "SecureActionButtonTemplate")
	if native then
		secure = made
		secure:SetAllPoints(act)
		secure:SetFrameLevel(act:GetFrameLevel() + 5)
		secure:RegisterForClicks("AnyUp")
		secure:SetAttribute("useOnKeyDown", false) -- on the release, whatever "cast on key down" says
		secure:SetScript("PostClick", Clicked)
		secure:HookScript("OnEnter", function()
			act.dwOver = true
			act.dwDress(act)
		end)
		secure:HookScript("OnLeave", function()
			act.dwOver = false
			act.dwDress(act)
		end)
		Kit.Tip(secure, "The game's own button", function()
			local macro = secure:GetAttribute("macrotext")
			return "The game's own " .. (type(macro) == "string" and macro:match("^(/%S+)") or "command") .. ", run by your click, as if you had typed it."
		end)
		secure:Hide()
	else
		made:Hide()
	end

	close = Kit.Button(window, "Close", 90, 28, "plain")
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -left, -(top + 144))
	close:SetScript("OnClick", function() window:Hide() end)

	status = Kit.Text(window, 12, "dim")
	status:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 182))
	status:SetWidth(inner)
	status:SetHeight(52)
	status:SetWordWrap(true)
	status:SetJustifyV("TOP")

	window:SetScript("OnShow", Draw)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end -- Escape closes it
end

-- Open it for something : spec = { title, draw = function() return view end, clicked = function() end }.
function GameButton.Open(what)
	if Fight() then
		return ns.Print("After the fight: this window holds one of the game's own buttons, which cannot be shown in combat.")
	end
	if not window then Build() end
	spec, clickedAt = what, nil
	window:Show()
	window:Raise()
	Draw()
end

function GameButton.Close()
	if window and window:IsShown() and not Fight() then window:Hide() end
end

function GameButton.IsOpen() return window ~= nil and window:IsShown() end
function GameButton.For() return window ~= nil and window:IsShown() and spec or nil end
function GameButton.Secure() return secure end
function GameButton.Frame() return window end

------------------------------------------------------------------------------------------------------------
-- 0.40.2 : one of the game's own buttons, pressed for the player. The game refuses a guild invite to addon code, to a
-- macro, and to its own Add Member box when an addon opened it : the box's Accept reads `which`, written by whoever
-- showed the box (Blizzard_StaticPopup\StaticPopup.lua:695-731), so an addon's showing makes the Accept the addon's.
-- What stays the game's is what its own buttons open. A secure action button of the "click" kind presses one of them
-- for the player's click, from the game's own code (SECURE_ACTIONS.click, Blizzard_FrameXML\SecureTemplates.lua:557-
-- 564) : the guild window's Invite Members button (UI\InviteDialog.lua), the guild micro button that opens that
-- window (here, and UI\GuildInfoTab.lua). Whether this client lets such a click through is unproven until the user
-- tries it (2026-12-18) ; the game may refuse scripted clicks on a button (HasAnyForbiddenAspects, ScriptedInput).
--
-- An overlay is such a button laid over a button of Dawnwatch's look (`over`). It hangs from UIParent, not from the
-- window that holds `over`, so that window (the hub, Add a Member) can still be shown and hidden in a fight. As a
-- fight starts it goes and lets go of `over` (the game still allows that in PLAYER_REGEN_DISABLED) ; in a fight a
-- click falls through to `over`, whose own OnClick says what to do then. Out of a fight it follows `over` : shown
-- when `over` is visible, on and aimed at one of the game's buttons, a little above it. It looks every tenth of a
-- second (its own OnUpdate while shown, a watcher's in `over` while that is visible) : hooks on the frames `over` hangs
-- from would be lost to their own SetScript, and a raised window lifts `over` above it. The watcher's look also
-- brings it back after a fight.

local overlays = {}
local LOOK = 0.1 -- seconds between an overlay's looks at `over`

local function Wanted(o)
	return o.target ~= nil and o.over:IsVisible() and o.over:IsEnabled() and true or false
end

local function Sync(o)
	if Fight() then return end
	local over, button = o.over, o.button
	local show = Wanted(o)
	if show then
		button:ClearAllPoints()
		button:SetAllPoints(over)
		button:SetFrameStrata(over:GetFrameStrata())
		button:SetFrameLevel(math.min(10000, over:GetFrameLevel() + 5))
	end
	button:SetShown(show)
end

-- 0.40.2 : the game's guild window opens in its middle layer, below the hub (HIGH), so a press that opened it
-- closes the hub, and the window can be seen ; Add a Member (DIALOG) stays.
local function StepAside()
	if Compat.GuildWindowShown() and ns.Hub and ns.Hub.IsOpen() then ns.Hub.Close() end
end

-- The last presses, kept in the saved file for the self-check and for reading after a /reload : when, what was
-- pressed, and what the game showed after it.
local KEPT = 6
local function Remember(o)
	local store = ns.Store and ns.Store.db
	if type(store) ~= "table" then return end
	local list = type(store.gamePresses) == "table" and store.gamePresses or {}
	local name = o.target and type(o.target.GetName) == "function" and o.target:GetName() or "?"
	table.insert(list, 1, { at = ns.Now(), aim = tostring(o.aim), pressed = tostring(name),
		window = Compat.GuildWindowShown(), box = Compat.GuildInviteBox() ~= nil })
	while #list > KEPT do table.remove(list) end
	store.gamePresses = list
end

-- over : a Kit.Button. clicked(aim) : called after the player's click pressed the game's button, with the aim it was
-- given. Returns a handle, nil when this client has no secure button :
--   handle:Aim(frame, aim) : the game's button a click presses (nil : none) and a word for it ; out of a fight only.
--   handle:Sync() : after `over` was turned on or off.  handle:Aimed() : the aim now.  handle.button : the secure button.
function GameButton.Overlay(over, clicked)
	local made, native = Kit.Make("Button", nil, UIParent, "SecureActionButtonTemplate")
	if not native then
		made:Hide()
		return nil
	end
	made:Hide()
	made:RegisterForClicks("AnyUp")
	made:SetAttribute("useOnKeyDown", false) -- on the release, whatever "cast on key down" says
	local o = { over = over, button = made }
	made:SetScript("PostClick", function()
		if not o.target then return end
		Remember(o)
		if o.aim == "window" then StepAside() end
		if clicked then ns.Safely(clicked, o.aim) end
	end)
	made:HookScript("OnEnter", function()
		over.dwOver = true
		over.dwDress(over)
	end)
	made:HookScript("OnLeave", function()
		over.dwOver = false
		over.dwDress(over)
	end)
	function o:Aim(target, aim)
		if Fight() then return end
		self.target, self.aim = target, target and aim or nil
		made:SetAttribute("type", target and "click" or nil)
		made:SetAttribute("clickbutton", target)
		Sync(self)
	end
	function o:Sync() Sync(self) end
	function o:Aimed() return self.aim end
	-- shown : it goes when `over` does, or is turned off
	local waited = 0
	made:SetScript("OnUpdate", function(_, elapsed)
		waited = waited + (elapsed or 0)
		if waited < LOOK then return end
		waited = 0
		if not Wanted(o) then Sync(o) end
	end)
	-- `over` visible : the overlay comes back, and stays above it
	local watcher = Kit.Make("Frame", nil, over)
	local looked = 0
	watcher:SetScript("OnUpdate", function(_, elapsed)
		looked = looked + (elapsed or 0)
		if looked < LOOK then return end
		looked = 0
		if not Wanted(o) then return end
		if not made:IsShown() or made:GetFrameStrata() ~= over:GetFrameStrata() or made:GetFrameLevel() <= over:GetFrameLevel() then Sync(o) end
	end)
	overlays[#overlays + 1] = o
	return o
end

-- For the self-check : the game's guild button, the overlays, and the last press.
function GameButton.Describe()
	local shown = 0
	for _, o in ipairs(overlays) do
		if o.button:IsShown() then shown = shown + 1 end
	end
	local list = ns.Store and ns.Store.db and ns.Store.db.gamePresses
	local last = type(list) == "table" and list[1] or nil
	return Compat.GuildWindowButtonFacts() .. "; " .. #overlays .. " overlay(s) made, " .. shown .. " shown"
		.. (last and ("; last press " .. math.max(0, ns.Now() - (tonumber(last.at) or 0)) .. " s ago: " .. tostring(last.pressed)
			.. " (" .. tostring(last.aim) .. "), then the guild window " .. (last.window and "open" or "closed")
			.. ", the Add Member box " .. (last.box and "open" or "closed")) or "; no press yet")
end

function GameButton.Login()
	ns.OnEvent("PLAYER_REGEN_DISABLED", function()
		for _, o in ipairs(overlays) do
			o.button:Hide()
			o.button:ClearAllPoints()
		end
		if window and window:IsShown() then
			window:Hide()
			ns.Print("Dawnwatch's window with the game's button closed for the fight.")
		end
	end)
	for _, signal in ipairs({ "PATHS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED", "GUILD_TEXT_CHANGED" }) do ns.Listen(signal, Draw) end
end
