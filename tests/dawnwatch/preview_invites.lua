-- Pictures for 0.25.1 : Add Member at the hub's bottom right (with a request waiting), the Add a Member window for one
-- whose rank can invite and for one whose rank cannot, and the Invites page. Every name is invented.

A.rankIndex = 0
C.canInvite = false
for _, who in ipairs(folk) do who:fire("GUILD_ROSTER_UPDATE", false) end
sim.advance(3)

C:slash("/dw invite Lysa Brightwater")
C:type("invite-note", "met her in Duskwood, a healer looking for a guild")
C:click("Ask Someone Who Can")
sim.advance(3)
shot("invite-ask", C, "DawnwatchInvite")
C.ns.InviteDialog.Close()
D.canInvite = false
D.ns.Invites.Ask("Corin Ashdown", "my brother's alt")
sim.advance(20 * 60)

A:slash("/dw roster")
sim.advance(1)
shot("invite-hub", A, "DawnwatchHub")

A:slash("/dw invite Lysa Brightwater")
sim.advance(1)
shot("invite-window", A, "DawnwatchInvite")
-- 0.40.2 : the game's guild window open on the guild : Invite presses its Invite Members button
A.toggleGuildWindow(true)
sim.frames(1)
shot("invite-window-ready", A, "DawnwatchInvite")
A:typeInChat("/ginvite Lysa Brightwater")
sim.advance(1)
shot("invite-sent", A, "DawnwatchInvite")
-- 0.40.0 : names suggested as they are typed
A.knownNames = { "Lyra Dawnwhisper", "Lysander Vale" }
A:box("invite-name"):SetFocus()
A:type("invite-name", "ly")
sim.advance(1)
shot("invite-names", A, "DawnwatchInvite")
A.ns.InviteDialog.Close()

A:slash("/dw invites")
sim.advance(1)
shot("invites", A, "DawnwatchHub")
A.ns.Hub.Close()
C.canInvite, D.canInvite = nil, nil
