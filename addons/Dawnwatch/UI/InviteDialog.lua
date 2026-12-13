-- Dawnwatch: the Add a Member window (0.25.1), opened by the hub's Add Member button, /dw invite, a request on the
-- Invites page and a recruit's record.
--
-- This client refuses a guild invite to addon code. KinFolk's author saw the game's "only available to the Blizzard
-- UI" message for a call from an addon, and a /ginvite line an addon had written into the chat box was refused too (a
-- lead : docs\FINDINGS.md, Dawnwatch 0.25.1). What the game does run is a macro the player clicks : the Invite button
-- here is the game's own secure action button (SecureActionButtonTemplate ; its macro action is
-- Blizzard_FrameXML\SecureTemplates.lua:450-462) with "/ginvite <name>" for its macro, laid over a button of
-- Dawnwatch's look. Dawnwatch writes the name into it before the click and never calls the invite itself. The name
-- is the whole name, first name and surname with a space : the form this game's own /ginvite takes from a target
-- (Blizzard_FrameXMLUtil\Camelot\NameUtil.lua:4-12, Blizzard_ChatFrameBase\Shared\SlashCommands.lua:1082-1091).
--
-- A secure button, and a window that holds it, cannot be shown, hidden or changed by addon code in a fight. So the
-- window does not open in a fight, and closes as one starts (the game still allows that at that moment).
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local InviteDialog = ns.Part("InviteDialog")

local WINDOW = "DawnwatchInvite"
local WIDTH, HEIGHT = 440, 290

local window, intro, name, rankLine, note, invite, secure, ask, close, status, requests
local onInvited                 -- what the opener wants done once the game was asked (a recruit's record says Invited)
local clickedAt                 -- ns.Uptime() of the last click on Invite
local waitFor                   -- { first = their first name, till = ns.Uptime() } : the game's answer to look for
local message, messageColour    -- what the last click led to

local function Fight() return Compat.InCombat() end

local function Say(text, colour)
	message, messageColour = text, colour
	if status then
		status:SetText(text or "")
		Kit.Colour(status, colour or "dim")
	end
end

-- The name in the box, or "".
local function Typed()
	return name and ns.Invites.Clean(name:GetText()) or ""
end

-- The secure button's macro : the name in the box, or nothing (then a click does nothing). Out of a fight only.
local function Aim(who)
	if not secure or Fight() then return end
	if who ~= "" then
		secure:SetAttribute("type", "macro")
		secure:SetAttribute("macrotext", "/ginvite " .. who)
	else
		secure:SetAttribute("type", nil)
		secure:SetAttribute("macrotext", nil)
	end
	secure:SetShown(who ~= "" and invite:IsShown())
end

-- The row of buttons and the line under it : under the note box when it shows (one who asks), else in its place.
local function Place(can)
	local top, left = window.dwTop, 16
	local row = can and 116 or 148
	for _, button in ipairs({ invite, ask }) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + row))
	end
	close:ClearAllPoints()
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -left, -(top + row))
	status:ClearAllPoints()
	status:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + row + 38))
end

local function Draw()
	if not window or not window:IsShown() or Fight() then return end
	local can, who = ns.Invites.Can(), Typed()
	local member = who ~= "" and ns.Invites.InGuild(who)
	local open = who ~= "" and ns.Invites.For(who) or nil
	intro:SetText("Who should join " .. (ns.Guild() or "the guild") .. "? Their first name and surname, as the game writes them. "
		.. "They must be online and in no guild.")
	Place(can)
	invite:SetShown(can)
	ask:SetShown(not can)
	note:SetShown(not can)
	if can then
		rankLine:SetText(secure and "Your rank can invite. Invite to Guild asks the game to send the invitation; its answer shows in your chat."
			or ("This client has no secure button for Dawnwatch: type /ginvite " .. (who ~= "" and who or "<name>") .. " in chat and press Enter."))
		invite:SetOn(who ~= "" and not member and secure ~= nil)
	else
		rankLine:SetText("Your rank cannot invite. Ask, and Dawnwatch puts your request on the bell of everyone whose rank can.")
		ask:SetOn(who ~= "" and not member and open == nil)
	end
	Kit.Colour(rankLine, can and "good" or "dim")
	Aim(can and not member and who or "")
	if member then
		Say(who .. " is in the guild already.", "warn")
	elseif message then
		Say(message, messageColour)
	elseif open and not can then
		Say((ns.Invites.IsMine(open) and "You have" or (open.owner .. " has")) .. " asked for " .. open.who .. " already.", "dim")
	else
		Say(who == "" and "Type a name, or target the player and open this window again." or "", "dim")
	end
	local waiting = ns.Invites.Waiting()
	requests:SetLabel(waiting > 0 and ("Invite Requests (" .. waiting .. ")") or "Invite Requests")
end
InviteDialog.Draw = Draw

-- After the click on Invite. The secure part has run the macro by now : what is left is Dawnwatch's own.
local function Invited()
	if clickedAt and ns.Uptime() - clickedAt < 0.5 then return end -- a click told twice (pressed and let go)
	clickedAt = ns.Uptime()
	local who = Typed()
	if who == "" then return end
	ns.Invites.Invited(who)
	waitFor = { first = U.FirstName(who), till = ns.Uptime() + 15 }
	message, messageColour = "The game was asked to invite " .. who .. ". Its answer is in your chat.", "good"
	if onInvited then
		ns.Safely(onInvited, who)
		onInvited = nil
	end
	Draw()
end

-- The game's answer to the invite, a system line naming them, shown in the window too.
local function Heard(text)
	if not waitFor or ns.Uptime() > waitFor.till or Compat.IsSecret(text) or type(text) ~= "string" then return end
	if waitFor.first == "" or not text:find(waitFor.first, 1, true) then return end
	waitFor = nil
	message, messageColour = "The game: " .. U.Clean(text, 120), "text"
	Draw()
end

local function Ask()
	local id, why = ns.Invites.Ask(name:GetText(), note:GetText())
	if not id then
		message, messageColour = why, "bad"
	else
		message, messageColour = "Asked. Whoever can invite sees it on their bell; the request stays three days, or until "
			.. Typed() .. " joins.", "good"
		note:SetText("")
	end
	Draw()
end

local function Build()
	window = Kit.Window(WINDOW, WIDTH, HEIGHT, "Add a Member", false)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	window:Hide()
	local top, left, inner = window.dwTop, 16, WIDTH - 32

	intro = Kit.Text(window, 12, "text")
	intro:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 12))
	intro:SetWidth(inner)
	intro:SetHeight(32)
	intro:SetWordWrap(true)
	intro:SetJustifyV("TOP")

	name = Kit.Edit(window, inner, 24, "invite-name", "first name and surname", 48)
	name:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 52))
	name.dwOnChange = function(_, typed)
		if typed then message = nil end
		Draw()
	end
	name.dwOnEnter = function() if not ns.Invites.Can() then Ask() end end

	rankLine = Kit.Text(window, 11, "dim")
	rankLine:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 84))
	rankLine:SetWidth(inner)
	rankLine:SetHeight(28)
	rankLine:SetWordWrap(true)
	rankLine:SetJustifyV("TOP")

	note = Kit.Edit(window, inner, 22, "invite-note", "a word for whoever invites (optional)", 60)
	note:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 116))
	note.dwOnEnter = Ask

	invite = Kit.Button(window, "Invite to Guild", 140, 28, "gold")
	Kit.Tip(invite, "Invite to guild", "Type a name first.")
	-- the game's own button over it : a click on it runs /ginvite with the name, as if the player had typed it
	local made, native = Kit.Make("Button", nil, window, "SecureActionButtonTemplate")
	if native then
		secure = made
		secure:SetAllPoints(invite)
		secure:SetFrameLevel(invite:GetFrameLevel() + 5)
		secure:RegisterForClicks("AnyUp")
		-- the action on the button's release, whatever the game's "cast on key down" says (SecureTemplates.lua:792-800)
		secure:SetAttribute("useOnKeyDown", false)
		secure:SetScript("PostClick", Invited)
		secure:HookScript("OnEnter", function()
			invite.dwOver = true
			invite.dwDress(invite)
		end)
		secure:HookScript("OnLeave", function()
			invite.dwOver = false
			invite.dwDress(invite)
		end)
		Kit.Tip(secure, "Invite to guild", function() return "Asks the game to invite " .. Typed() .. " to the guild: the game's own /ginvite, run by your click. They must be online and in no guild." end)
		secure:Hide()
	else
		made:Hide()
	end

	ask = Kit.Button(window, "Ask Someone Who Can", 190, 28, "gold")
	ask:SetScript("OnClick", Ask)
	Kit.Tip(ask, "Ask someone who can", "Officers and every rank that may invite see it on their bell and on the Invites page, with your word. Done when they join.")

	close = Kit.Button(window, "Close", 90, 28, "plain")
	close:SetScript("OnClick", function() window:Hide() end)

	status = Kit.Text(window, 12, "dim")
	status:SetWidth(inner)
	status:SetHeight(48)
	status:SetWordWrap(true)
	status:SetJustifyV("TOP")

	requests = Kit.Button(window, "Invite Requests", 150, 22, "plain")
	requests:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", left, 12)
	requests:SetScript("OnClick", function()
		window:Hide()
		ns.Hub.Open("invites")
	end)
	Kit.Tip(requests, "Invite requests", "Guildmates' requests to invite someone, and your own: Members, Invites.")

	window:SetScript("OnShow", Draw)
	window:SetScript("OnHide", function()
		onInvited = nil
		if name then name:ClearFocus() end
	end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end -- Escape closes it
end

-- The player to suggest : the target, when it is a player who is not in the guild.
local function Suggestion()
	local target = Compat.TargetPlayer()
	if target and target ~= ns.Me() and not ns.Invites.InGuild(target) then return target end
	return nil
end

-- Open it, with that name (or the target's) in the box. `after(name)` : called once the game was asked to invite.
function InviteDialog.Open(who, after)
	if not ns.Guild() then return ns.Print("You are not in a guild.") end
	if Fight() then
		return ns.Print("After the fight: the Add a Member window does not open in combat (the game's invite button cannot be shown then).")
	end
	if not window then Build() end
	onInvited = after
	message, waitFor = nil, nil
	name:SetText(ns.Invites.Clean(who or Suggestion() or ""))
	note:SetText("")
	window:Show()
	window:Raise()
	Draw()
	if Typed() == "" then name:SetFocus() end
end

function InviteDialog.Close()
	if window and window:IsShown() and not Fight() then window:Hide() end
end

function InviteDialog.IsOpen() return window ~= nil and window:IsShown() end
function InviteDialog.Frame() return window end
function InviteDialog.Secure() return secure end
function InviteDialog.Has() return secure ~= nil end

function InviteDialog.Login()
	-- a fight starts : the window goes now, while the game still lets addon code hide it
	ns.OnEvent("PLAYER_REGEN_DISABLED", function()
		if window and window:IsShown() then
			window:Hide()
			ns.Print("The Add a Member window closed for the fight. /dw invite opens it again.")
		end
	end)
	ns.OnEvent("CHAT_MSG_SYSTEM", Heard)
	for _, signal in ipairs({ "INVITES_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do ns.Listen(signal, Draw) end
	ns.Commands.Add("invite", function(rest) InviteDialog.Open(rest ~= "" and rest or nil) end,
		"/dw invite [name] - add a member: invite them if your rank can, or ask the guildmates who can")
end
