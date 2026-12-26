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
-- to that window") : Kit.Suggest with Invites.Suggest.
--
-- 0.40.2 (the user : "i didnt mean to literally make people copy/paste it") : Invite presses the game's own Invite
-- Members button in its guild window for the player's click (GameButton.Overlay, a secure "click" button), so the
-- game's own Add Member box opens, as the game's ; Dawnwatch writes the name into it (Compat.GuildInviteBox says why
-- its Accept stays the game's) and the player presses its Accept. The game's button is on only while its guild window
-- is open on the guild : until then the same button says Open the Guild Window and presses the game's guild micro
-- button. The /ginvite line stays under it, for when that cannot be done. The secure button hangs from UIParent, not
-- from this window, so the window still opens and stays open in a fight (Invite waits for its end). Unproven in the
-- game until the user tries it (2026-12-18).
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local InviteDialog = ns.Part("InviteDialog")

local WINDOW = "DawnwatchInvite"
local WIDTH, HEIGHT = 460, 318
local WATCH = 600                -- seconds the game's answer is looked for after the line was last shown
local POLL = 0.25                -- seconds between looks at the game's guild window while the window is open

local window, intro, name, rankLine, line, note, invite, game, copy, ask, close, status, requests
local onInvited, openedFor      -- what the opener wants done once the invite was sent, and for whom (a recruit)
local pending                   -- { who, first, till, after } : the line shown, whose answer is looked for
local message, messageColour    -- what the last click, or the game's last answer, led to
local drawnWay                  -- the way to the game's Add Member box when last drawn (Way's key)

local function Fight() return Compat.InCombat() end

-- How Invite reaches the game's Add Member box now : "invite" (it presses the guild window's Invite Members), "window"
-- (it opens that window first), or nil ; then the game's button to press, and why not when nil : "fight", "other",
-- "off", "missing" (UI\GameButton.lua, Compat.GuildInviteButton).
local function Way()
	if not game then return nil, nil, "missing" end
	if Fight() then return nil, nil, "fight" end
	local button, why = Compat.GuildInviteButton()
	if button then return "invite", button end
	if why == "closed" then
		local open = Compat.GuildWindowButton()
		if open then return "window", open end
		return nil, nil, "missing"
	end
	return nil, nil, why
end

local function WayKey()
	local way, _, why = Way()
	return (way or "-") .. ":" .. (why or "")
end

local WHY = {
	fight = "Your rank can invite. In a fight Dawnwatch cannot press the game's buttons: Invite works after it. Or send the line below in chat yourself.",
	other = "Your rank can invite. The game's guild window shows another community: choose your guild on its left, then Invite. Or send the line below in chat.",
	off = "The game's guild window has its Invite Members button off: your rank may not invite, or the guild is full.",
	missing = "Your rank can invite. Dawnwatch cannot reach the game's Add Member box here: send this line in chat yourself. Type it there, or Copy the Line and paste it with Ctrl+V. Then press Enter.",
}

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
	for _, button in ipairs({ invite, ask }) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 162))
	end
	copy:ClearAllPoints()
	if invite:IsShown() then
		copy:SetPoint("LEFT", invite, "RIGHT", 8, 0)
	else
		copy:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 162))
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
	local way, target, why = Way()
	drawnWay = (way or "-") .. ":" .. (why or "")
	invite:SetShown(can and game ~= nil)
	copy:SetShown(can)
	line:SetShown(can)
	ask:SetShown(not can)
	note:SetShown(not can)
	Place()
	if can then
		local ready = who ~= "" and not member
		invite:SetLabel(way == "window" and "Open the Guild Window" or "Invite")
		invite:SetOn(way == "window" or (way == "invite" and ready))
		if game then game:Aim(invite:IsEnabled() and target or nil, way) end
		if way == "invite" then
			rankLine:SetText("Your rank can invite. Invite opens the game's own Add Member box with the name in it: press its Accept. "
				.. "Or send the line below in chat yourself.")
		elseif way == "window" then
			rankLine:SetText("Your rank can invite. Open the Guild Window first (the game's own); then Invite opens its Add Member box "
				.. "with the name in it. Or send the line below in chat yourself.")
		else
			rankLine:SetText(WHY[why] or WHY.missing)
		end
		line:SetLine(ready and Line(who) or "")
		copy:SetOn(ready)
		if ready then Watch(who) end
	else
		if game then game:Aim(nil) end
		rankLine:SetText("Your rank cannot invite. Ask, and Dawnwatch puts your request on the bell of everyone whose rank can.")
		ask:SetOn(who ~= "" and not member and open == nil)
	end
	Kit.Colour(rankLine, not can and "dim" or ((way or why == "missing") and "good" or "warn"))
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

-- After the player's click pressed the game's button (GameButton.Overlay's PostClick : the game's own code has run).
-- "window" : its guild window should be open now. "invite" : its Add Member box should be ; the name goes into it,
-- and this window steps aside so it covers nothing of the box. Its Accept is the player's to press.
local function Pressed(aim)
	if aim == "window" then
		local _, why = Compat.GuildInviteButton()
		if why == "closed" then
			message, messageColour = "The game did not open its guild window for Dawnwatch's button. Press Shift+J, then Invite.", "bad"
		else
			message, messageColour = "The game's guild window is open. Now Invite opens its Add Member box.", "good"
		end
		Draw()
		return
	end
	local box = Compat.GuildInviteBox()
	if not box then
		message, messageColour = "The game did not open its Add Member box for Dawnwatch's button. Send the line below in chat instead.", "bad"
		Draw()
		return
	end
	local who = Typed()
	if who ~= "" and not ns.Invites.InGuild(who) then
		pcall(box.SetText, box, who)
		Watch(who)
	end
	window:Hide()
	if game then game:Sync() end
end

-- The game's answer to the invite : a system line naming them. "You have invited ..." : sent (the asker's request
-- is answered, the opener's after() is called) ; any other (not found, in a guild already, declined) is shown.
-- 0.43.1 : an invite the player typed (/ginvite) : the asker's request is answered, a recruit's record says Invited.
local function InvitedByHand(named)
	ns.Invites.Invited(named)
	local recruit = ns.Recruits and ns.Recruits.Find and ns.Recruits.Find(named)
	if recruit and (recruit.fields.status == "C" or recruit.fields.status == "I") then ns.Recruits.Set(recruit.id, { status = "V" }) end
end

local function Heard(text)
	if Compat.IsSecret(text) or type(text) ~= "string" then return end
	if not pending or ns.Uptime() > pending.till or pending.first == "" or not text:find(pending.first, 1, true) then
		local named = text:match(Compat.InvitedPattern() or "^You have invited (.-) to join your guild%.$")
		if named then InvitedByHand(named) end
		return
	end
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

	-- Invite : Dawnwatch's look ; over it, out of a fight, the secure button that presses the game's own
	invite = Kit.Button(window, "Invite", 170, 28, "gold")
	invite:SetScript("OnClick", function()
		-- only when the secure button is not over it : in a fight, or before it could be laid there
		message, messageColour = Fight() and "After the fight: Dawnwatch cannot press the game's buttons in one." or nil, "warn"
		Draw()
	end)
	game = ns.GameButton.Overlay(invite, Pressed)
	if game then
		Kit.Tip(game.button, "The game's own button", function()
			if game:Aimed() == "window" then
				return "Opens the game's own guild window, as Shift+J does. Then Invite presses its Invite Members button for you."
			end
			return "Presses the game's own Invite Members button for you: its Add Member box opens with the name in it. Press its Accept, and the game sends the invitation."
		end)
	end

	copy = Kit.Button(window, "Copy the Line", 130, 28, "plain")
	copy:SetScript("OnClick", Copy)
	Kit.Tip(copy, "Copy the line", "Marks the /ginvite line for Ctrl+C, for when Invite cannot be used. Paste it in chat and press Enter: the game takes the line when you send it yourself. Its answer shows here and in your chat.")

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
	Kit.Tip(requests, "Invite requests", "Guildmates' requests to invite someone, and your own: Recruiting, Invites.")

	window:SetScript("OnShow", Draw)
	window:SetScript("OnHide", function()
		-- only its own boxes : the game's Add Member box may have the keys now
		if name and name:HasFocus() then name:ClearFocus() end
		if line and line:HasFocus() then line:ClearFocus() end
	end)
	-- the game's guild window opens, closes and changes without telling : looked at while this window is open
	local waited = 0
	window:SetScript("OnUpdate", function(_, elapsed)
		waited = waited + (elapsed or 0)
		if waited < POLL then return end
		waited = 0
		if ns.Invites.Can() and WayKey() ~= drawnWay then Draw() end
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
-- 0.43.1 : what to type instead, while the window is off (Config.CLICK_INVITE) : "To invite Kael Dawn, type
-- /ginvite Kael Dawn in chat and press Enter. ..." ; for a rank that cannot invite, who can.
function InviteDialog.HowTo(who)
	who = ns.Invites.Clean(who or "")
	local line = "/ginvite " .. (who ~= "" and who or "Name")
	if not ns.Invites.Can() then
		return "Your rank cannot invite to the guild: ask an officer (or anyone whose rank can) to type " .. line .. " in chat."
	end
	return "To invite " .. (who ~= "" and who or "someone") .. ", type " .. line .. " in chat and press Enter. The game takes a guild invite only when you type it yourself."
end

function InviteDialog.Open(who, after)
	if not ns.Guild() then return ns.Print("You are not in a guild.") end
	if not ns.Config.CLICK_INVITE then return ns.Print(InviteDialog.HowTo(who)) end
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
-- The secure button laid over Invite (UI\GameButton.lua), nil when this client has none or the window was not built.
function InviteDialog.Secure() return game and game.button or nil end

function InviteDialog.Login()
	ns.OnEvent("CHAT_MSG_SYSTEM", Heard)
	ns.OnEvent("PLAYER_REGEN_ENABLED", Draw)
	for _, signal in ipairs({ "INVITES_CHANGED", "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do ns.Listen(signal, Draw) end
	ns.Commands.Add("invite", function(rest) InviteDialog.Open(rest ~= "" and rest or nil) end,
		"/dw invite [name] - add a member: the /ginvite line to send if your rank can invite, or ask the guildmates who can")
end
