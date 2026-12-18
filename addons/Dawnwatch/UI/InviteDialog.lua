-- Dawnwatch: the Add a Member window (0.25.1), opened by the hub's Add Member button, /dw invite, a request on the
-- Invites page and a recruit's record.
--
-- This client refuses a guild invite to addon code. KinFolk's author saw the game's "only available to the Blizzard
-- UI" message for a call from an addon, and a /ginvite line an addon had written into the chat box was refused too (a
-- lead : docs\FINDINGS.md, Dawnwatch 0.25.1). From 0.25.1 to 0.39.3 the Invite button was the game's secure action
-- button with "/ginvite <name>" for its macro ; the user saw the game refuse that too (2026-12-17 : "A macro script
-- has been blocked from an action only available to the Blizzard UI"). The source says why : /ginvite is not one of
-- the game's secure slash commands (Blizzard_ChatFrameBase\Shared\SlashCommands.lua:1083, CheckAddSlashCommand ;
-- /gpromote at 778 is CheckAddSecureSlashCommand), so no macro may run it. What the game takes is the line the
-- player sends in chat themselves. So since 0.40.0 the window shows "/ginvite <name>" to type, or to copy (Copy the
-- Line marks it for Ctrl+C) and paste into chat ; Dawnwatch never writes into the chat box for it. The game's answer
-- ("You have invited ...", ERR_GUILD_INVITE_S) marks the invite sent : a guildmate's request is answered, a recruit's
-- record says Invited. The name is the whole name, first name and surname with a space : the form this game's own
-- /ginvite takes from a target (Blizzard_FrameXMLUtil\Camelot\NameUtil.lua:4-12, SlashCommands.lua:1082-1091).
--
-- The name box suggests players who are not in the guild as you type (0.40.0, the user : "we should add autocomplete
-- to that window") : Kit.Suggest with Invites.Suggest. Nothing of the game's own is in the window any more, so it
-- opens in a fight too.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local InviteDialog = ns.Part("InviteDialog")

local WINDOW = "DawnwatchInvite"
local WIDTH, HEIGHT = 460, 318
local WATCH = 600                -- seconds the game's answer is looked for after the line was last shown

local window, intro, name, rankLine, line, note, copy, ask, close, status, requests
local onInvited, openedFor      -- what the opener wants done once the invite was sent, and for whom (a recruit)
local pending                   -- { who, first, till, after } : the line shown, whose answer is looked for
local message, messageColour    -- what the last click, or the game's last answer, led to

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

-- The line the player sends for that name.
local function Line(who) return "/ginvite " .. who end

-- Look for the game's answer about them from now on : the window shows their line.
local function Watch(who)
	if pending and U.Fold(pending.who) == U.Fold(who) then
		pending.till = ns.Uptime() + WATCH
		return
	end
	pending = { who = who, first = U.FirstName(who), till = ns.Uptime() + WATCH,
		after = (openedFor and U.Fold(openedFor) == U.Fold(who)) and onInvited or nil }
end

-- The box with the line, or the note box : under the rank's line. The buttons under them, the status under those.
local function Place()
	local top, left = window.dwTop, 16
	for _, box in ipairs({ line, note }) do
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 130))
	end
	for _, button in ipairs({ copy, ask }) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 162))
	end
	close:ClearAllPoints()
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -left, -(top + 162))
	status:ClearAllPoints()
	status:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 200))
end

local function Draw()
	if not window or not window:IsShown() then return end
	local can, who = ns.Invites.Can(), Typed()
	local member = who ~= "" and ns.Invites.InGuild(who)
	local open = who ~= "" and ns.Invites.For(who) or nil
	intro:SetText("Who should join " .. (ns.Guild() or "the guild") .. "? Their first name and surname, as the game writes them. "
		.. "They must be online and in no guild.")
	Place()
	copy:SetShown(can)
	line:SetShown(can)
	ask:SetShown(not can)
	note:SetShown(not can)
	if can then
		rankLine:SetText("Your rank can invite. The game sends the invitation only when you send this line in chat yourself: "
			.. "type it there, or Copy the Line and paste it with Ctrl+V. Then press Enter.")
		local ready = who ~= "" and not member
		line:SetLine(ready and Line(who) or "")
		copy:SetOn(ready)
		if ready then Watch(who) end
	else
		rankLine:SetText("Your rank cannot invite. Ask, and Dawnwatch puts your request on the bell of everyone whose rank can.")
		ask:SetOn(who ~= "" and not member and open == nil)
	end
	Kit.Colour(rankLine, can and "good" or "dim")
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

-- Copy the Line : the line marked in its box, for Ctrl+C.
local function Copy()
	local who = Typed()
	if who == "" or ns.Invites.InGuild(who) then return end
	line:Select()
	message, messageColour = "Press Ctrl+C to copy it, then Enter. Open chat with Enter, paste with Ctrl+V and press Enter to send it.", "good"
	Draw()
end

-- The game's answer to the invite : a system line naming them. "You have invited ..." : sent (the asker's request
-- is answered, the opener's after() is called) ; any other (not found, in a guild already, declined) is shown.
local function Heard(text)
	if Compat.IsSecret(text) or type(text) ~= "string" then return end
	if not pending or ns.Uptime() > pending.till or pending.first == "" or not text:find(pending.first, 1, true) then return end
	local who, after = pending.who, pending.after
	local named = text:match(Compat.InvitedPattern() or "^You have invited (.-) to join your guild%.$")
	if named and U.Fold(U.FirstName(named)) == U.Fold(pending.first) then
		pending = nil
		ns.Invites.Invited(who)
		if after then
			ns.Safely(after, who)
			if openedFor and U.Fold(openedFor) == U.Fold(who) then onInvited, openedFor = nil, nil end
		end
		message, messageColour = "Sent: " .. U.Clean(text, 120), "good"
	else
		message, messageColour = "The game: " .. U.Clean(text, 120), "text"
	end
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

	name = Kit.Edit(window, inner, 24, "invite-name", "first name and surname (names you may mean show as you type)", 48)
	name:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 52))
	name.dwOnChange = function(_, typed)
		if typed then message = nil end
		Draw()
	end
	name.dwOnEnter = function() if not ns.Invites.Can() then Ask() end end
	Kit.Suggest(name, function(text) return ns.Invites.Suggest(text, 6) end, function()
		message = nil
		Draw()
	end)

	rankLine = Kit.Text(window, 11, "dim")
	rankLine:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 84))
	rankLine:SetWidth(inner)
	rankLine:SetHeight(42)
	rankLine:SetWordWrap(true)
	rankLine:SetJustifyV("TOP")

	line = Kit.CopyLine(window, inner, 24, "invite-line")
	line.dwOnEnter = function()
		message, messageColour = "Now press Enter to open chat, paste the line with Ctrl+V and press Enter to send it.", "good"
		Draw()
	end
	Kit.Tip(line, "The line to send", "The game sends a guild invite only when you send this line in chat yourself. Click it and press Ctrl+C to copy it.")

	note = Kit.Edit(window, inner, 22, "invite-note", "a word for whoever invites (optional)", 60)
	note.dwOnEnter = Ask

	copy = Kit.Button(window, "Copy the Line", 140, 28, "gold")
	copy:SetScript("OnClick", Copy)
	Kit.Tip(copy, "Copy the line", "Marks the /ginvite line for Ctrl+C. Paste it in chat and press Enter: the game sends a guild invite only when you send it, never an addon. Its answer shows here and in your chat.")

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
		if name then name:ClearFocus() end
		if line then line:ClearFocus() end
	end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end -- Escape closes it
end

-- The player to suggest : the target, when it is a player who is not in the guild.
local function Suggestion()
	local target = Compat.TargetPlayer()
	if target and target ~= ns.Me() and not ns.Invites.InGuild(target) then return target end
	return nil
end

-- Open it, with that name (or the target's) in the box. `after(name)` : called once the game says the invite was
-- sent to that name.
function InviteDialog.Open(who, after)
	if not ns.Guild() then return ns.Print("You are not in a guild.") end
	if not window then Build() end
	message = nil
	name:SetText(ns.Invites.Clean(who or Suggestion() or ""))
	openedFor, onInvited = Typed(), after
	if pending and U.Fold(pending.who) == U.Fold(openedFor) then pending.after = after end
	note:SetText("")
	window:Show()
	window:Raise()
	Draw()
	if Typed() == "" then name:SetFocus() end
end

function InviteDialog.Close()
	if window and window:IsShown() then window:Hide() end
end

function InviteDialog.IsOpen() return window ~= nil and window:IsShown() end
function InviteDialog.Frame() return window end
-- The line the window shows to send, "" when none.
function InviteDialog.Line() return line and line:GetText() or "" end

function InviteDialog.Login()
	ns.OnEvent("CHAT_MSG_SYSTEM", Heard)
	for _, signal in ipairs({ "INVITES_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do ns.Listen(signal, Draw) end
	ns.Commands.Add("invite", function(rest) InviteDialog.Open(rest ~= "" and rest or nil) end,
		"/dw invite [name] - add a member: the /ginvite line to send if your rank can invite, or ask the guildmates who can")
end
