-- Scenarios for 0.25.1 : Add Member at the bottom right of the hub ; the Add a Member window, whose Invite button is the
-- game's secure button running /ginvite (the mock refuses C_GuildInfo.Invite to addon code, as this client does) ;
-- requests of those whose rank cannot invite, on the bell and the Invites page of those who can ; the window and a
-- fight. The secure button is in mock_invites.lua. Joined to scenarios.lua by run.py.

-- The frame the mouse finds over the Invite button's middle : the game's secure button, laid over Dawnwatch's.
local function InviteUnderMouse(client)
	local look = client:button("Invite to Guild")
	if not look then return nil end
	return (client:pointAt(look))
end

local function Joins(sim, client, name)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = name, class = "MAGE", level = 30 }
	client:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
end

scenario("invites: Add Member is at the bottom right of the hub for everyone in a guild, and its window invites by the game's own /ginvite", function(sim, check)
	local A, B = Guild(sim, 2)
	A.rankIndex = 0
	A:slash("/dw roster")
	sim.advance(1)
	local add = A:button("Add Member")
	check(add ~= nil and add:IsVisible(), "Add Member shows on the hub")
	local hub, button, grip = sim.rect(A.env.DawnwatchHub), sim.rect(add), nil
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "grip" and widget._parent == A.env.DawnwatchHub then grip = sim.rect(widget) end
	end
	check(hub[3] - button[3] < 30 and button[2] - hub[2] < 10 and grip and button[3] <= grip[1], "it sits at the window's bottom right, left of the grip",
		table.concat(button, ",") .. " in " .. table.concat(hub, ","))
	B:slash("/dw news")
	sim.advance(1)
	check(B:button("Add Member") ~= nil, "a member who cannot invite has it too")

	A:click("Add Member")
	local Dialog = A.ns.InviteDialog
	check(Dialog.IsOpen() and A:sees("Add a Member"), "the click opens the Add a Member window")
	check(Dialog.Has(), "the game's secure button was made")
	check(not A:button("Invite to Guild"):IsEnabled() and not Dialog.Secure():IsShown(), "with no name, Invite to Guild does nothing")
	A:type("invite-name", "  /ginvite Kael  Stormwind ")
	local secure = Dialog.Secure()
	check(secure:GetAttribute("type") == "macro" and secure:GetAttribute("macrotext") == "/ginvite Kael Stormwind",
		"the name goes into the game's button as /ginvite, tidied", tostring(secure:GetAttribute("macrotext")))
	local under = InviteUnderMouse(A)
	check(under == secure, "the mouse over Invite finds the game's button, not Dawnwatch's")
	under:Click()
	check(#A.invited == 1 and A.invited[1] == "Kael Stormwind", "the click runs /ginvite Kael Stormwind, once", table.concat(A.invited, ", "))
	check(A:sees("The game was asked to invite Kael Stormwind"), "the window says the game was asked")
	A:fire("CHAT_MSG_SYSTEM", "You have invited Kael Stormwind to join your guild.")
	check(A:sees("The game: You have invited Kael Stormwind to join your guild."), "the game's answer shows in the window")

	-- the game's "cast on key down" left off : the action is on the release all the same
	A.keyUp = true
	under:Click()
	sim.advance(1)
	check(#A.invited == 2, "with the setting off, the click still invites", #A.invited)

	-- someone in the guild already
	Joins(sim, A, "Kael Stormwind")
	A:type("invite-name", "kael stormwind")
	check(A:sees("is in the guild already") and not secure:IsShown(), "a guildmate's name : no invite, and the window says why")

	-- the target is suggested
	A.ns.InviteDialog.Close()
	A:unit("target", { name = "Lysa", surname = "Brightwater", player = true, class = "PRIEST", level = 28 })
	A:click("Add Member")
	check(A:box("invite-name"):GetText() == "Lysa Brightwater", "a targeted player who is not in the guild is filled in", A:box("invite-name"):GetText())
end)

scenario("invites: a member whose rank cannot invite asks; the request is on the bell and the Invites page of whoever can; the invite answers it; joining closes it", function(sim, check)
	local A, B, C = Guild(sim, 3)
	A.rankIndex, B.canInvite, C.canInvite = 0, false, false
	A:fire("GUILD_ROSTER_UPDATE")
	B:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
	B:slash("/dw invite Kael Stormwind")
	check(B.ns.InviteDialog.IsOpen() and B:box("invite-name"):GetText() == "Kael Stormwind", "/dw invite opens the window with the name")
	check(B:button("Ask Someone Who Can") ~= nil and B:button("Invite to Guild") == nil, "without the rank's leave : Ask, no Invite to Guild")
	B:type("invite-note", "my friend from Westfall")
	B:click("Ask Someone Who Can")
	sim.advance(3)
	local record = A.ns.Invites.For("Kael Stormwind")
	check(record ~= nil and record.owner == "Brann Oakheart" and record.note == "my friend from Westfall", "the request reached the guild, with the word")
	check(A.ns.Notices.Get("invites") ~= nil and A.ns.Notices.Get("invites").text == "1 invite request waits", "it is on the bell of the one who can invite")
	check(C.ns.Notices.Get("invites") == nil, "not on the bell of another who cannot")
	check(A.ns.Invites.Waiting() == 1 and C.ns.Invites.Waiting() == 0, "it waits for the one who can invite only")
	A:slash("/dw roster")
	sim.advance(1)
	check(A:button("Add Member (1)") ~= nil, "the hub's button says one waits")
	B:slash("/dw invite Kael Stormwind")
	check(B:sees("You have asked for Kael Stormwind already") and not B:button("Ask Someone Who Can"):IsEnabled(), "asking twice is refused")
	B.ns.InviteDialog.Close()

	-- the one who can invite : the page, Invite Them, the game's button
	A.ns.Notices.Open("invites")
	sim.advance(1)
	check(A.ns.Hub.Current() == "invites" and A:sees("my friend from Westfall"), "the bell opens the Invites page, on the request")
	A:click("Invite Them")
	check(A:box("invite-name"):GetText() == "Kael Stormwind", "Invite Them opens the window with the name")
	InviteUnderMouse(A):Click()
	sim.advance(3)
	check(A.invited[1] == "Kael Stormwind", "the game was asked")
	check(B.ns.Invites.StateOf(B.ns.Invites.Get(record.id)) == "invited", "the asker's copy says the invitation was sent")
	check(B:said("Song Sky sent the invitation: Kael Stormwind"), "the asker is told in chat")
	check(A.ns.Notices.Get("invites") == nil and A.ns.Invites.Waiting() == 0, "nothing waits any more")

	-- an officer's no counts ; anyone else's does not
	B:slash("/dw invite Rhea Dunmoor")
	B:click("Ask Someone Who Can")
	sim.advance(3)
	local second = C.ns.Invites.For("Rhea Dunmoor")
	C.ns.Invites.book:Answer(second.id, { verdict = "N", word = "" })
	sim.advance(3)
	check(B.ns.Invites.StateOf(B.ns.Invites.Get(second.id)) == "open", "a member's no is not taken")
	local ok = A.ns.Invites.Decline(second.id, "full for now")
	sim.advance(3)
	check(ok and B.ns.Invites.StateOf(B.ns.Invites.Get(second.id)) == "declined", "an officer's no is")
	check(B.ns.Invites.Decline(second.id) == false, "a member cannot say no")

	-- Kael joins : the asker's request is done, everywhere
	Joins(sim, B, "Kael Stormwind")
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(4)
	check(B.ns.Invites.Get(record.id).status == "D" and A.ns.Invites.StateOf(A.ns.Invites.Get(record.id)) == "joined", "joining closes it for all")
end)

scenario("invites: the window does not open in a fight and closes as one starts; nothing of the game's button is touched in combat", function(sim, check)
	local A, B = Guild(sim, 2)
	A.rankIndex = 0
	A:slash("/dw invite Kael Stormwind")
	check(A.ns.InviteDialog.IsOpen(), "open before the fight")
	A:fire("PLAYER_REGEN_DISABLED")
	A.combat = true
	check(not A.ns.InviteDialog.IsOpen() and A:said("closed for the fight"), "a fight closes it, and says so")
	A:slash("/dw roster")
	sim.advance(1)
	A:click("Add Member")
	check(not A.ns.InviteDialog.IsOpen() and A:said("After the fight"), "Add Member in a fight says to wait")
	-- things that redraw the window come in the fight : nothing of the game's button is touched (the mock fails on it)
	B:slash("/dw invite Rhea Dunmoor")
	sim.advance(3)
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	A:click("Add Member")
	check(A.ns.InviteDialog.IsOpen(), "after the fight it opens again")
end)

scenario("invites: a recruit is invited through the Add a Member window, and the record says Invited after the click", function(sim, check)
	local A = Guild(sim, 1)
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(5)
	local id = A.ns.Recruits.Add("Kael Stormwind")
	check(id ~= nil, "an officer adds a recruit")
	local ok = A.ns.Recruits.Invite(id)
	check(ok and A.ns.InviteDialog.IsOpen() and A:box("invite-name"):GetText() == "Kael Stormwind", "Invite opens the window with the recruit's name")
	check(A.ns.Recruits.Get(id).fields.status ~= "V", "not Invited before the click")
	InviteUnderMouse(A):Click()
	check(A.invited[1] == "Kael Stormwind" and A.ns.Recruits.Get(id).fields.status == "V", "the click invites, and the record says Invited")
	check(A.chatBox.text == "", "nothing was written into the chat box")
end)
