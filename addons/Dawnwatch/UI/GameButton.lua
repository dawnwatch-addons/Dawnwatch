-- Dawnwatch: the game's own button, for what this client refuses to addon code (0.32.0) : promoting a guildmate one
-- rank (/gpromote, Features\Paths.lua) and setting the guild's message of the day (/gmotd, UI\GuildInfoTab.lua).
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
local WIDTH, HEIGHT = 460, 250

local window, intro, act, secure, close, status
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

-- view = { text, label, macro (nil : not now), status, colour, typed (what to type in chat without the button) }
local function Draw()
	if not window or not window:IsShown() or Fight() or not spec then return end
	local view = spec.draw() or {}
	if window.dwTitle then window.dwTitle:SetText(spec.title) end
	intro:SetText(view.text or "")
	act:SetLabel(view.label or "Go")
	act:SetOn(view.macro ~= nil and secure ~= nil)
	Aim(view.macro)
	local line = view.status or ""
	if not secure and view.typed then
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

	act = Kit.Button(window, "Go", 200, 28, "gold")
	act:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 116))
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
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -left, -(top + 116))
	close:SetScript("OnClick", function() window:Hide() end)

	status = Kit.Text(window, 12, "dim")
	status:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 154))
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

function GameButton.Login()
	ns.OnEvent("PLAYER_REGEN_DISABLED", function()
		if window and window:IsShown() then
			window:Hide()
			ns.Print("Dawnwatch's window with the game's button closed for the fight.")
		end
	end)
	for _, signal in ipairs({ "PATHS_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED", "GUILD_TEXT_CHANGED" }) do ns.Listen(signal, Draw) end
end
