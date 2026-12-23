-- Scenarios for 0.25.1 : Add Member at the bottom right of the hub ; the Add a Member window ; requests of those whose
-- rank cannot invite, on the bell and the Invites page of those who can. 0.40.0 : the game refuses /ginvite run from
-- a macro (the user saw it), so the window gives the /ginvite line for the player to send in chat (client:typeInChat in
-- mock_invites.lua, which also refuses C_GuildInfo.Invite to addon code and /ginvite in a macro), and suggests names
-- as they are typed. 0.40.2 : Invite presses the game's own Invite Members button in its guild window (opening that
-- window first when it is closed), so the game's own Add Member box opens with the name in it, and the player
-- presses its Accept (mock_invites.lua : the guild window, its buttons, the box). Joined to scenarios.lua by run.py.

-- 0.43.1 : Add Member and the Invite buttons are off as shipped (Config.CLICK_INVITE) ; these scenarios try the window
-- with it turned back on, the way it comes back once it works in the game.
local function ClickInvite(...)
	for _, client in ipairs({ ... }) do client.ns.Config.CLICK_INVITE = true end
	return ...
end

local function Joins(sim, client, name)
	sim.extras[#sim.extras + 1] = { guild = GUILD, name = name, class = "MAGE", level = 30 }
	client:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
end

scenario("invites: Add Member is at the bottom right of the hub for everyone in a guild, and its window gives the /ginvite line the player sends in chat", function(sim, check)
	local A, B = ClickInvite(Guild(sim, 2))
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
	check(not A:button("Copy the Line"):IsEnabled() and Dialog.Line() == "", "with no name, there is no line to send")
	A:type("invite-name", "  /ginvite Kael  Stormwind ")
	check(Dialog.Line() == "/ginvite Kael Stormwind" and A:box("invite-line"):GetText() == "/ginvite Kael Stormwind",
		"the line to send is /ginvite and the name, tidied", Dialog.Line())
	A:click("Copy the Line")
	check(A:box("invite-line"):HasFocus() and A:sees("Press Ctrl+C"), "Copy the Line marks it for Ctrl+C and says what comes next")
	A:type("invite-line", "/ginvite someone else")
	check(Dialog.Line() == "/ginvite Kael Stormwind", "what is typed into the line is put back")
	check(#A.invited == 0 and #A.macros == 0 and A.chatBox.text == "", "Dawnwatch sends nothing itself: no call, no macro, nothing in the chat box")
	A:typeInChat("/ginvite Kael Stormwind")
	sim.advance(1)
	check(#A.invited == 1 and A.invited[1] == "Kael Stormwind", "the player sends the line: the game invites", table.concat(A.invited, ", "))
	check(A:sees("Sent: You have invited Kael Stormwind to join your guild."), "the game's answer shows in the window as sent")
	check(A.ns.Invites.AskedThisSession("Kael Stormwind"), "and Dawnwatch counts it as sent")

	-- another answer of the game's is shown, not counted
	A:type("invite-name", "Rhea Dunmoor")
	A:fire("CHAT_MSG_SYSTEM", "Rhea Dunmoor is already in a guild.")
	check(A:sees("The game: Rhea Dunmoor is already in a guild.") and not A.ns.Invites.AskedThisSession("Rhea Dunmoor"), "the game's other answers show, and count as nothing sent")
	A:fire("CHAT_MSG_SYSTEM", "You have invited Tolen Ash to join your guild.")
	check(A.ns.Invites.AskedThisSession("Tolen Ash"), "since 0.43.1 an invite the player typed for someone else counts too (the game says it went out)")

	-- someone in the guild already
	Joins(sim, A, "Kael Stormwind")
	A:type("invite-name", "kael stormwind")
	check(A:sees("is in the guild already") and Dialog.Line() == "" and not A:button("Copy the Line"):IsEnabled(), "a guildmate's name : no line, and the window says why")

	-- the target is suggested
	A.ns.InviteDialog.Close()
	A:unit("target", { name = "Lysa", surname = "Brightwater", player = true, class = "PRIEST", level = 28 })
	A:click("Add Member")
	check(A:box("invite-name"):GetText() == "Lysa Brightwater", "a targeted player who is not in the guild is filled in", A:box("invite-name"):GetText())
end)

scenario("invites: a member whose rank cannot invite asks; the request is on the bell and the Invites page of whoever can; the invite answers it; joining closes it", function(sim, check)
	local A, B, C = ClickInvite(Guild(sim, 3))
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
	check(A:box("invite-name"):GetText() == "Kael Stormwind" and A.ns.InviteDialog.Line() == "/ginvite Kael Stormwind", "Invite Them opens the window with the name and its line")
	check(B.ns.Invites.StateOf(B.ns.Invites.Get(record.id)) == "open", "opening the window answers nothing yet")
	A.ns.InviteDialog.Close()
	A:typeInChat("/ginvite Kael Stormwind")
	sim.advance(3)
	check(A.invited[1] == "Kael Stormwind", "the game was asked, from the line sent in chat")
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

scenario("invites: since 0.40.0 the window holds nothing of the game's own (0.40.2 : its secure button hangs from UIParent), so it stays open in a fight and opens in one", function(sim, check)
	local A, B = ClickInvite(Guild(sim, 2))
	A.rankIndex = 0
	A:slash("/dw invite Kael Stormwind")
	check(A.ns.InviteDialog.IsOpen(), "open before the fight")
	A:fire("PLAYER_REGEN_DISABLED")
	A.combat = true
	check(A.ns.InviteDialog.IsOpen(), "a fight leaves it open")
	A.ns.InviteDialog.Close()
	A:slash("/dw roster")
	sim.advance(1)
	A:click("Add Member")
	check(A.ns.InviteDialog.IsOpen(), "Add Member opens it in a fight")
	B:slash("/dw invite Rhea Dunmoor")
	sim.advance(3)
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	check(#A.errors == 0, "nothing in it is refused in combat", A.errors[1])
end)

scenario("invites: a recruit is invited through the Add a Member window, and the record says Invited after the click", function(sim, check)
	local A = ClickInvite(Guild(sim, 1))
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(5)
	local id = A.ns.Recruits.Add("Kael Stormwind")
	check(id ~= nil, "an officer adds a recruit")
	local ok = A.ns.Recruits.Invite(id)
	check(ok and A.ns.InviteDialog.IsOpen() and A:box("invite-name"):GetText() == "Kael Stormwind", "Invite opens the window with the recruit's name")
	A:click("Copy the Line")
	check(A.ns.Recruits.Get(id).fields.status ~= "V", "not Invited before the game says it sent the invite")
	A:typeInChat("/ginvite Kael Stormwind")
	sim.advance(1)
	check(A.invited[1] == "Kael Stormwind" and A.ns.Recruits.Get(id).fields.status == "V", "the line sent, the game's answer marks the record Invited")
	check(A.chatBox.text == "", "nothing was written into the chat box")
end)

scenario("invites, names 0.40.0: the name box suggests players who are not in the guild as you type: requests, recruits, the game's own; arrows, Enter and a click take one", function(sim, check)
	local A, B = ClickInvite(Guild(sim, 2))
	A.rankIndex, B.canInvite = 0, false
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	B.ns.Invites.Ask("Kaelen Ashdown", "met in Duskwood")
	sim.advance(3)
	A.knownNames = { "Kara Moonfall", "Brann Oakheart", "Kaz Rivers" }
	local recruit = A.ns.Recruits.Add("Kestrel Moon")
	check(recruit ~= nil, "an officer has a recruit")
	local function Suggested(name)
		local row = A:button("suggest: " .. name)
		return row ~= nil and row:IsVisible()
	end
	A:slash("/dw invite")
	local box = A:box("invite-name")
	check(box:HasFocus() and Suggested("Kaelen Ashdown") and Suggested("Kestrel Moon"), "with nothing typed: the guild's requests and recruits")
	check(not Suggested("Kara Moonfall"), "the game's names wait for a letter")
	A:type("invite-name", "ka")
	check(Suggested("Kaelen Ashdown") and Suggested("Kara Moonfall") and Suggested("Kaz Rivers") and not Suggested("Kestrel Moon"),
		"\"ka\": the request, then the game's names that start so")
	check(A:sees("asked by Brann") and A:sees("online, known to the game"), "each says where it comes from")
	A:type("invite-name", "moon")
	check(Suggested("Kestrel Moon") and not Suggested("Kara Moonfall"), "a surname finds Dawnwatch's own names (the game's list goes by the start of the whole name)")
	A:type("invite-name", "bran")
	check(not Suggested("Brann Oakheart") and A.ns.Invites.Suggest("bran")[1] == nil, "a guildmate is never suggested, even when the game names them")
	-- arrows and Enter
	A:type("invite-name", "ka")
	box._scripts.OnArrowPressed(box, "DOWN")
	box._scripts.OnArrowPressed(box, "DOWN")
	A:enter("invite-name")
	check(box:GetText() == "Kara Moonfall" and A.ns.InviteDialog.Line() == "/ginvite Kara Moonfall", "Down twice and Enter take the second", box:GetText())
	check(not Suggested("Kaz Rivers"), "and the names go away")
	-- a click
	box:SetFocus()
	A:type("invite-name", "kaz")
	A:click("suggest: Kaz Rivers")
	check(box:GetText() == "Kaz Rivers" and A.ns.InviteDialog.Line() == "/ginvite Kaz Rivers" and not Suggested("Kaz Rivers"), "a click takes one")
	-- Enter with none marked is the box's own : nothing taken, the names go
	box:SetFocus()
	A:type("invite-name", "Kae")
	A:enter("invite-name")
	check(box:GetText() == "Kae" and not Suggested("Kaelen Ashdown"), "Enter with none marked keeps what was typed")
	-- the target comes first
	A:unit("target", { name = "Lysa", surname = "Brightwater", player = true, class = "PRIEST", level = 28 })
	box:SetFocus()
	A:type("invite-name", "")
	check(A.ns.Invites.Suggest("")[1].name == "Lysa Brightwater" and A:sees("your target"), "the target first")
	A.ns.InviteDialog.Close()
	check(not Suggested("Lysa Brightwater"), "closing the window hides the names")
	check(#A.errors == 0, "no errors", A.errors[1])
end)

scenario("invites 0.40.2: Invite opens the game's own Add Member box with the name in it, through the game's guild window; the player's Accept there invites", function(sim, check)
	local A, B = ClickInvite(Guild(sim, 2))
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
	local Dialog = A.ns.InviteDialog
	A.ns.Hub.Open()
	A:slash("/dw invite Kael Stormwind")
	check(A:button("Open the Guild Window") ~= nil and A:sees("Open the Guild Window first"), "the game's guild window closed: the button opens it first")
	check(Dialog.Secure() ~= nil and Dialog.Secure():IsVisible(), "the game's secure button lies over it")
	check(A:button("Copy the Line") ~= nil and Dialog.Line() == "/ginvite Kael Stormwind", "the /ginvite line stays, under it")
	A:click("Open the Guild Window")
	check(A.guildWindow.shown and not A.guildWindow.tainted and (A.guildFrameOpened or 0) == 0,
		"the game's own guild button opened its guild window, as the game's: Dawnwatch called nothing itself")
	check(A:sees("The game's guild window is open"), "the window says what comes next")
	check(not A.ns.Hub.IsOpen() and Dialog.IsOpen(), "the hub closed, so the game's window (in a lower layer) can be seen; Add a Member stays")
	local press = A.ns.Store.db.gamePresses and A.ns.Store.db.gamePresses[1]
	check(press and press.pressed == "GuildMicroButton" and press.aim == "window" and press.window == true and press.box == false,
		"the press is kept in the saved file, with what the game showed after it")
	local said = table.concat(A.ns.Diag.Lines(), "\n")
	check(said:find("The game's buttons: the game's guild button: shown yes, on yes", 1, true) and said:find("last press 0 s ago: GuildMicroButton (window), then the guild window open", 1, true),
		"the self-check says what the guild button allows and what the last press did")
	sim.frames(1)
	check(A:button("Invite") ~= nil and A:button("Invite"):IsEnabled() and A:sees("Invite opens the game's own Add Member box"), "now the button says Invite")
	check(#A.invited == 0, "nothing sent yet")
	A:click("Invite")
	check(A.guildBox.shown and A.guildBox.which == "ADD_GUILDMEMBER" and A.guildBox.trusted, "the game's own Add Member box opened, as the game's")
	check(A.guildBox.text == "Kael Stormwind", "with the name in it", A.guildBox.text)
	check(not Dialog.IsOpen() and not Dialog.Secure():IsShown(), "Dawnwatch's window steps aside, its secure button with it")
	check(#A.invited == 0, "nothing is sent before the player's Accept")
	A:acceptGuildBox()
	sim.frames(1)
	check(A.invited[1] == "Kael Stormwind" and A.ns.Invites.AskedThisSession("Kael Stormwind"), "the player's Accept invites; Dawnwatch hears the game's answer")
	check(#A.macros == 0 and A.chatBox.text == "", "no macro, nothing written into the chat box")

	-- the guild window still open on the guild : Invite at once
	A:slash("/dw invite Rhea Dunmoor")
	check(A:button("Invite") ~= nil and A:button("Invite"):IsEnabled(), "with the game's guild window still open, Invite at once")
	-- it closes while the window is open : noticed
	A.toggleGuildWindow(true)
	sim.frames(1)
	check(A:button("Open the Guild Window") ~= nil, "the game's guild window closed: Open the Guild Window again")
	-- another community chosen in it
	A.lastClub = 9999
	A:click("Open the Guild Window")
	sim.frames(1)
	check(A:sees("shows another community") and not A:button("Invite"):IsEnabled() and not Dialog.Secure():IsShown(),
		"the game's window on another community: Invite off, and the window says to choose the guild")
	A.guildWindow.selectedClubId = A.env.C_Club.GetGuildClubId()
	sim.frames(1)
	check(A:button("Invite"):IsEnabled() and Dialog.Secure():IsVisible(), "the guild chosen in it: Invite")

	-- a fight : the game's button goes, the window stays ; after it, back
	A:fire("PLAYER_REGEN_DISABLED")
	A.combat = true
	check(Dialog.IsOpen() and not Dialog.Secure():IsShown(), "a fight: the secure button goes, the window stays")
	sim.frames(1)
	check(A:sees("In a fight") and not A:button("Invite"):IsEnabled(), "Invite waits for the end of the fight")
	A.combat = false
	A:fire("PLAYER_REGEN_ENABLED")
	sim.frames(1)
	check(A:button("Invite"):IsEnabled() and Dialog.Secure():IsVisible(), "after it, Invite again")

	-- a guild with a Guild Finder listing : the game's other Add Member box
	A.guildListed = true
	A:type("invite-name", "Tolen Ash")
	A:click("Invite")
	check(A.guildBox.shown and A.guildBox.which == "ADD_GUILDMEMBER_WITH_FINDER_LINK" and A.guildBox.text == "Tolen Ash", "the box with the Guild Finder link is filled too")
	A:acceptGuildBox()
	sim.frames(1)
	check(A.invited[2] == "Tolen Ash", "and its Accept invites")

	-- a rank that cannot invite : no Invite, no secure button
	B.canInvite = false
	B:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
	B:slash("/dw invite Kael Stormwind")
	check(B:button("Ask Someone Who Can") ~= nil and B:button("Invite") == nil and not (B.ns.InviteDialog.Secure() and B.ns.InviteDialog.Secure():IsShown()),
		"a rank that cannot invite: Ask, and nothing of the game's")
	check(#A.errors == 0 and #B.errors == 0, "no errors", A.errors[1] or B.errors[1])
end)

scenario("invites 0.40.2: when the game refuses Dawnwatch's press of its buttons, the window says so and the /ginvite line still works", function(sim, check)
	local A = ClickInvite(Guild(sim, 1))
	A.rankIndex = 0
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(2)
	A.scriptedClicksRefused = true
	A:slash("/dw invite Kael Stormwind")
	A:click("Open the Guild Window")
	check(not A.guildWindow.shown and A:sees("did not open its guild window") and A:sees("Shift+J"), "the guild window refused: press Shift+J")
	A.toggleGuildWindow(true) -- the player presses Shift+J
	sim.frames(1)
	A:click("Invite")
	check(not A.guildBox.shown and A:sees("did not open its Add Member box") and A.ns.InviteDialog.IsOpen(), "the box refused: the window stays and says to send the line")
	A:click("Copy the Line")
	A:typeInChat(A.ns.InviteDialog.Line())
	sim.frames(1)
	check(A.invited[1] == "Kael Stormwind", "the line sent in chat invites")
	-- a client with no guild micro button : the line only
	A.scriptedClicksRefused, A.noGuildMicroButton = nil, true
	A.toggleGuildWindow(true) -- closed
	A:slash("/dw invite Rhea Dunmoor")
	sim.frames(1)
	check(not A:button("Invite"):IsEnabled() and A:sees("cannot reach the game's Add Member box"), "no way to the game's box: the window says to send the line")
	check(#A.errors == 0, "no errors", A.errors[1])
end)

scenario("invites 0.43.1: Add Member and the Invite buttons are off ; every place says to type /ginvite Name ; a typed invite still answers", function(sim, check)
	local A, B = Guild(sim, 2)
	A.rankIndex, B.rankIndex, B.canInvite = 0, 3, false
	for _, client in ipairs({ A, B }) do client:fire("GUILD_ROSTER_UPDATE", false) end
	sim.advance(5)
	A:slash("/dw home")
	sim.advance(1)
	check(A:button("Add Member") == nil and A:sees("To invite: type /ginvite Name in chat"), "no Add Member at the bottom right : the line to type in its place")
	A:slash("/dw invite Kael Dawn")
	sim.advance(1)
	check(not A.ns.InviteDialog.IsOpen() and A:said("To invite Kael Dawn, type /ginvite Kael Dawn in chat and press Enter"), "/dw invite says what to type, no window")
	A:slash("/dw invites")
	sim.advance(1)
	check(A:button("Add Member") == nil and A:button("Invite Them") == nil and A:sees("type /ginvite Name in chat"), "the Invites page : no buttons, the line to type")
	-- a guildmate's request : answered when the game says the typed invite went out
	local id = B.ns.Invites.Ask("Kael Dawn", "met in Goldshire")
	sim.advance(10)
	A.ns.Hub.Refresh("invites")
	sim.advance(1)
	check(id and A:sees("To invite Kael Dawn, type /ginvite Kael Dawn in chat"), "a request : the line with its name")
	A:typeInChat("/ginvite Kael Dawn")
	sim.advance(10)
	check(A.invited[#A.invited] == "Kael Dawn", "the typed line invites")
	check(B.ns.Invites.StateOf(B.ns.Invites.Get(id)) == "invited", "the asker's request is answered", B.ns.Invites.StateOf(B.ns.Invites.Get(id)))
	B:slash("/dw invite Wren Ash")
	sim.advance(1)
	check(B:said("Your rank cannot invite to the guild: ask an officer"), "a rank that cannot invite is told whom to ask")
	check(A.ns.InviteDialog.HowTo():find("/ginvite Name", 1, true) ~= nil, "the line without a name")
end)
