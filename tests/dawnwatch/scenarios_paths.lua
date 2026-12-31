-- Scenarios for 0.32.0 : the guild's paths (what each rank means and asks, a member's progress, the ready tick on the
-- roster, a request to the officers, Promote by the game's /gpromote one rank a click, Say No, Paths Setup), the
-- Guild Info page (the message of the day by the game's /gmotd, the guild information drafted and the game's guild
-- window opened, the game's news pinned) and the riders' rough time to a call. The client's side is mock_paths.lua.
-- Joined to scenarios.lua by run.py.

local CRIMSON = { [0] = "Highlord", [1] = "High Inquisitor", [2] = "DawnBringer", [3] = "Crimson Marshal", [4] = "Inquisitor",
	[5] = "Dawn Rider", [6] = "Crimson Templar", [7] = "Crimson Guard", [8] = "Guardsman", [9] = "Initiate" }
local DAY = 86400

-- Ranks for the clients, as the game would send them in the roster.
local function Ranks(sim, pairs)
	for client, rank in next, pairs do client.rankIndex, client.rankName = rank, nil end
	for _, client in ipairs(sim.clients) do client:fire("GUILD_ROSTER_UPDATE") end
	sim.advance(3)
end

local function RowOf(sim, client, match)
	for _, widget in ipairs(client.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and match(item) then return widget end
	end
	return nil
end

-- The player's own first sight of a member at their rank, moved back in time.
local function SeenSince(client, name, days)
	local book = client.ns.Store.GuildPart("paths_seen")
	book[name].at = client.ns.Now() - days * DAY
end

local function PromotionRequest(client, name)
	for _, record in ipairs(client.ns.Paths.requests:List(nil, true)) do
		if record.owner == name then return record end
	end
end

scenario("paths: the guild's ranks lowest first with what each means; a member's own path and what is met; two weeks from first sight or an officer's date; the ready tick and filter on the roster", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B, C = Guild(sim, 3)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8 })
	local Paths = B.ns.Paths
	check(Paths.Ranks().n == 10 and Paths.Ranks()[9] == "Initiate", "the game's ten ranks are read by name", Paths.Ranks().n)
	B:slash("/dw paths")
	check(B:sees("Highlord") and B:sees("Initiate") and B:sees("New recruit."), "the page lists the ranks with what each means")
	check(B:sees("You are Initiate.") and B:sees("TO GUARDSMAN"), "and the member's own path: the next rank")
	check(B:sees("Two weeks in the guild: seen since"), "two weeks count from when this computer first saw them at the rank")
	check(Paths.Check("F", "Brann Oakheart") == "no" and Paths.Eligible("Brann Oakheart") == nil, "seen only now : not two weeks yet")
	SeenSince(B, "Brann Oakheart", 15)
	check(Paths.Check("F", "Brann Oakheart") == "yes" and Paths.Eligible("Brann Oakheart") == "Guardsman", "fifteen days later : ready for Guardsman")
	check(A.ns.Paths.Eligible("Brann Oakheart") == nil, "the officer's computer has its own first sight")

	-- an officer recognises an earlier start
	check(not B.ns.Paths.Judge("Brann Oakheart", "F", B.ns.Now() - 20 * DAY), "a member cannot record an officer's word")
	check(A.ns.Paths.Judge("Brann Oakheart", "F", A.ns.Now() - 20 * DAY), "an officer records an earlier start")
	sim.advance(5)
	local since, how = C.ns.Paths.Since("Brann Oakheart")
	check(how == "officer" and math.abs(since - (C.ns.Now() - 20 * DAY)) < 10, "every guildmate's Dawnwatch hears it", tostring(how))
	check(A.ns.Paths.Eligible("Brann Oakheart") == "Guardsman", "and the officer sees them ready")

	-- Guardsman asks for Dawnwatch and an officer's word that they help
	local mira = C.ns.Paths.Progress("Mira Vale")
	check(#mira.steps == 1 and mira.steps[1].to == "Crimson Guard" and mira.steps[1].checks[1].letter == "I" and mira.steps[1].checks[1].state == "yes"
		and mira.steps[1].checks[2].state == "no", "a Guardsman runs Dawnwatch (heard) but is not yet said to be helpful")
	check(A.ns.Paths.Judge("Mira Vale", "H", 1), "an officer says helpful")
	sim.advance(5)
	check(C.ns.Paths.Eligible("Mira Vale") == "Crimson Guard", "then Mira meets everything Crimson Guard asks")
	check(A.ns.Paths.Judge("Mira Vale", "H", 0), "a later word of another kind")
	sim.advance(5)
	check(C.ns.Paths.Eligible("Mira Vale") == nil and C.ns.Paths.Check("H", "Mira Vale") == "no", "the newest word stands")

	-- the roster
	A:slash("/dw roster")
	A:click("Online only")
	A:click("Ready")
	sim.advance(1)
	local shown = {}
	for _, widget in ipairs(A.widgets) do
		local item = rawget(widget, "item")
		if widget._kind == "Button" and sim.visible(widget) and type(item) == "table" and item.member then shown[#shown + 1] = item.member.name end
	end
	check(table.concat(shown, ",") == "Brann Oakheart", "Ready lists only who meets a step", table.concat(shown, ","))
	local row = RowOf(sim, A, function(item) return item.member and item.member.name == "Brann Oakheart" end)
	check(row and sim.visible(row.ready), "with the game's ready tick on the row")
	check(A:sees("Meets everything Guardsman asks on the guild's paths"), "and a line on the card")

	-- the Guild Master's rank and ranks with no step
	A:slash("/dw paths")
	check(A:sees("You are Highlord.") and A:sees("Your rank has no step after it"), "a rank with no step after it says so")
	check(not A:button("Ask for a Promotion"):IsEnabled(), "and cannot ask")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

scenario("paths: another guild's ranks : nothing matches the standard paths, nothing is marked, nobody can ask", function(sim, check)
	local A, B = Guild(sim, 2)
	Ranks(sim, { [A] = 0, [B] = 4 })
	B:slash("/dw paths")
	check(B:sees("Guild Master") and B:sees("Initiate") and B:sees("You are Initiate."), "the guild's own five ranks show")
	check(B:sees("Your rank has no step after it") and #B.ns.Paths.StepsFrom("Initiate") == 0, "Initiate is a name both have : it leads to Guardsman only if the game has it")
	check(B.ns.Paths.Eligible("Brann Oakheart") == nil, "Guardsman is not a rank here : no step, no mark")
end)

scenario("paths: a request on the officers' bell and Promotions page; Promote is the game's /gpromote, one rank a click, promoted only when the roster shows it; Say No changes no rank", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B, C = Guild(sim, 3)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8 })
	A.ns.Paths.Judge("Brann Oakheart", "F", A.ns.Now() - 20 * DAY)
	sim.advance(5)
	B:slash("/dw paths")
	B:type("paths-note", "two weeks today")
	B:click("Ask for Guardsman")
	sim.advance(5)
	check(B:sees("Your request for Guardsman is with the officers"), "the member sees it sent")
	local again, why = B.ns.Paths.Ask("")
	check(again == nil and why == "Your request is with the officers.", "one request open at a time", why)
	check(A.ns.Notices.Get("promotions") ~= nil and A.ns.Paths.Waiting() == 1, "the officer's bell says a request waits")
	check(C.ns.Paths.Waiting() == 0 and C.ns.Notices.Get("promotions") == nil, "a member's bell says nothing")
	-- a member's answer counts for nothing
	local asked = PromotionRequest(C, "Brann Oakheart")
	C.ns.Paths.requests:Answer(asked.id, { verdict = "N", word = "" })
	sim.advance(3)
	check(A.ns.Paths.StateOf(PromotionRequest(A, "Brann Oakheart")) == "open" and B.ns.Paths.StateOf(PromotionRequest(B, "Brann Oakheart")) == "open",
		"only an officer's answer counts")
	check(#A.ns.Paths.requests:Answers(PromotionRequest(A, "Brann Oakheart")) == 0, "a member's answer is not even kept")

	A:slash("/dw promotions")
	check(A:sees("Brann Oakheart") and A:sees("Asked for Guardsman") and A:sees("two weeks today"), "the request on the Promotions page with its note")
	check(A:sees("TO GUARDSMAN   - asked for   - everything met"), "with the member's path, the rank asked for marked (0.40.0)")
	A:click("Promote to Guardsman")
	local Button = A.ns.GameButton
	local secure = Button.Secure()
	check(Button.IsOpen() and secure:GetAttribute("macrotext") == "/gpromote Brann Oakheart", "Promote opens the window with the game's own button running /gpromote",
		tostring(secure:GetAttribute("macrotext")))
	check(A.promoted == nil and #A.errors == 0, "nothing runs before the click")
	secure:Click()
	check(#A.promoted == 1 and A.promoted[1] == "Brann Oakheart", "the click runs /gpromote once")
	check(A:sees("Waiting for the roster") and not secure:IsShown(), "it waits for the roster, and a second click cannot run it again")
	sim.advance(4)
	check(A.ns.Roster.Get("Brann Oakheart").rank == "Guardsman", "the game moved them up one rank", A.ns.Roster.Get("Brann Oakheart").rank)
	check(A.ns.Paths.Promoting("Brann Oakheart").state == "promoted" and A:said("Brann Oakheart is Guardsman now"), "promoted is said when the roster shows it")
	sim.advance(5)
	check(B.ns.Paths.StateOf(PromotionRequest(B, "Brann Oakheart")) == "promoted" and B:said("You are Guardsman now"), "the member's request is done: promoted")
	check(PromotionRequest(B, "Brann Oakheart").status == "D", "and closed")
	check(A.ns.Paths.Waiting() == 0 and A.ns.Notices.Get("promotions") == nil, "the bell is quiet again")

	-- Say No
	A.ns.Paths.Judge("Mira Vale", "H", 0)
	sim.advance(3)
	C:slash("/dw paths")
	C:click("Ask for Crimson Guard")
	sim.advance(5)
	A.ns.Hub.Open("promotions")
	sim.advance(1)
	local mira = RowOf(sim, A, function(item) return item.name == "Mira Vale" end)
	check(mira ~= nil and mira.item.kind == "asked", "Mira's request is on the list", tostring(A.ns.Hub.Current and A.ns.Hub.Current()))
	if mira then mira:Click() end
	check(A:sees("Mira Vale") and A:button("Promote to Crimson Guard") and not A:button("Promote to Crimson Guard"):IsEnabled(), "who does not meet the step they asked for cannot be promoted from here")
	A:type("promotions-word", "after the next raid")
	A:click("Say No")
	sim.advance(5)
	check(C:said("did not promote you this time") and C:said("after the next raid"), "the member is told, with the word")
	check(C.ns.Roster.Get("Mira Vale").rank == "Guardsman", "no rank changed")
	local can, pause = C.ns.Paths.CanAsk()
	check(not can and pause:find("few minutes", 1, true), "a pause before asking again", pause)
	sim.advance(310)
	check(C.ns.Paths.CanAsk(), "then they may ask again")
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0, "no errors, and nothing called the game's guarded guild functions", table.concat(A.errors, " / "))
end)

scenario("paths: a step of two ranks is two clicks through the rank between; a silent game leaves it unconfirmed and read-only two minutes; the window closes for a fight", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B, C = Guild(sim, 3)
	C.level, C.me.level = 60, 60
	Ranks(sim, { [A] = 0, [B] = 8, [C] = 7 })
	-- Mira tells the guild PvP is her main interest
	C:slash("/dw profile")
	C:click("Share my profile with the guild")
	C:click("PvP is my main interest")
	sim.advance(40)
	check(C.ns.Store.Char().profile.pvp and C.ns.Store.Char().profile.pvpmain, "PvP as the main interest ticks PvP too")
	check(A.ns.Roster.Profile("Mira Vale").pvpmain == true, "and travels with the profile")
	check(A.ns.Paths.Eligible("Mira Vale") == "Dawn Rider", "a level 60 Crimson Guard with PvP first meets Dawn Rider's step", tostring(A.ns.Paths.Eligible("Mira Vale")))
	A:slash("/dw promotions")
	RowOf(sim, A, function(item) return item.name == "Mira Vale" end):Click()
	check(A:button("Promote to Dawn Rider") ~= nil, "Promote names the step's rank")
	A:click("Promote to Dawn Rider")
	local secure = A.ns.GameButton.Secure()
	check(A:sees("click once, wait for the roster, click again"), "the window says it takes two clicks")
	secure:Click()
	sim.advance(4)
	check(A.ns.Roster.Get("Mira Vale").rank == "Crimson Templar" and A.ns.Paths.Promoting("Mira Vale").state == "moved", "the first click : one rank, through Crimson Templar")
	check(secure:IsShown() and A:sees("One rank done"), "the button is back for the next")
	secure:Click()
	sim.advance(4)
	check(A.ns.Roster.Get("Mira Vale").rank == "Dawn Rider" and A.ns.Paths.Promoting("Mira Vale").state == "promoted", "the second : Dawn Rider")
	check(#A.promoted == 2, "two clicks, two /gpromote", #A.promoted)

	-- the game says nothing
	A.ns.Paths.Judge("Brann Oakheart", "H", 1)
	sim.advance(5)
	check(A.ns.Paths.Eligible("Brann Oakheart") == "Crimson Guard", "Brann meets Crimson Guard's step")
	A.ns.GameButton.Close()
	RowOf(sim, A, function(item) return item.name == "Brann Oakheart" end):Click()
	A:click("Promote to Crimson Guard")
	A.promoteSilent = true
	secure:Click()
	sim.advance(25)
	check(A.ns.Paths.Promoting("Brann Oakheart").state == "unconfirmed" and A:sees("has not shown it in 20 seconds"), "20 seconds without the roster : unconfirmed")
	check(not secure:IsShown(), "and no second click while the roster is watched")
	sim.advance(130)
	check(A.ns.Paths.Promoting("Brann Oakheart") == nil and secure:IsShown(), "two minutes on, the officer may try again")
	check(#A.promoted == 3, "nothing was run again by itself", #A.promoted)

	-- a fight
	A:fire("PLAYER_REGEN_DISABLED")
	A.combat = true
	check(not A.ns.GameButton.IsOpen() and A:said("closed for the fight"), "the window closes as a fight starts")
	A.ns.GameButton.Open({ title = "Test", draw = function() return {} end })
	check(not A.ns.GameButton.IsOpen() and A:said("After the fight"), "and does not open in one")
	A.combat = false
	check(#A.errors == 0, "no blocked action", table.concat(A.errors, " / "))
end)

scenario("paths: a promotion is told once, however often the roster is read after it; and the next step of the same member can be clicked", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B = Guild(sim, 2)
	Ranks(sim, { [A] = 0, [B] = 9 })
	A.ns.Paths.Judge("Brann Oakheart", "F", A.ns.Now() - 20 * DAY)
	A.ns.Paths.Judge("Brann Oakheart", "H", 1)
	sim.advance(3)
	local told, notify = 0, A.ns.Notify
	A.ns.Notify = function(kind, text, ...)
		if text:find("Brann Oakheart is ", 1, true) then told = told + 1 end
		return notify(kind, text, ...)
	end
	A:slash("/dw promotions")
	RowOf(sim, A, function(item) return item.name == "Brann Oakheart" end):Click()
	A:click("Promote to Guardsman")
	local secure = A.ns.GameButton.Secure()
	secure:Click()
	sim.advance(4)
	check(A.ns.Roster.Get("Brann Oakheart").rank == "Guardsman" and told == 1, "the promotion is told when the roster shows it", told)
	for _ = 1, 5 do
		A:fire("GUILD_ROSTER_UPDATE")
		sim.advance(3)
	end
	sim.advance(300)
	check(told == 1, "and not again as the roster is read again", told)
	check(A:sees("Brann Oakheart is Guardsman now"), "the window still says it")

	-- the next step, without a /reload between
	A.ns.GameButton.Close()
	A:click("Promote to Crimson Guard")
	check(secure:IsShown() and secure:GetAttribute("macrotext") == "/gpromote Brann Oakheart", "the button is there for the next step")
	secure:Click()
	sim.advance(4)
	check(A.ns.Roster.Get("Brann Oakheart").rank == "Crimson Guard" and told == 2, "and that promotion is told once too", told)
	check(#A.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

scenario("paths: officers set the paths on Paths Setup; every member follows; lines not understood and ranks the game lacks are named; back to standard", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B = Guild(sim, 2)
	Ranks(sim, { [A] = 0, [B] = 9 })
	A:slash("/dw pathrules")
	check(A:sees("Crimson Dawn's standard paths") and A:box("paths-steps"):GetText():find("Initiate > Guardsman: F", 1, true),
		"the setup shows the standard paths as lines", A:box("paths-steps"):GetText())
	A:type("paths-steps", "Initiate Guardsman")
	A:click("Save Paths")
	check(A:sees("Not \"From > To: letters\""), "a line not understood is named, nothing sent")
	A:type("paths-steps", "Initiate > Guardsman: FQ")
	A:click("Save Paths")
	check(A:sees("Letters are FIHRLP"), "an unknown letter is named")
	A:type("paths-steps", "Initiate > Guardsman: I\nGuardsman > Squire: H")
	A:type("paths-meanings", "Initiate: Fresh blood.\nHighlord: The Guild Master.")
	A:click("Save Paths")
	sim.advance(5)
	local rules, by = B.ns.Paths.Rules()
	check(by == "Song Sky" and #rules.steps == 2 and rules.meanings[1][2] == "Fresh blood.", "the guild hears the new paths", tostring(by))
	check(A:sees("Not a rank in this guild (left out): Squire"), "a rank the game does not have is named")
	check(B.ns.Paths.Eligible("Brann Oakheart") == "Guardsman", "Initiate now asks only for Dawnwatch")
	B:slash("/dw paths")
	check(B:sees("Fresh blood.") and not B:sees("New recruit."), "the members' page follows")
	check(not B.ns.Paths.SaveRules(rules), "a member cannot change them")
	A:click("Back to Standard")
	sim.advance(5)
	check(select(2, B.ns.Paths.Rules()) == nil and B.ns.Paths.Eligible("Brann Oakheart") == nil, "back to standard for everyone")
	check(#A.errors == 0 and #B.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

scenario("guild info: officers set the message of the day by the game's /gmotd, draft the guild information and open the game's guild window, pin the game's news; members do not see the page", function(sim, check)
	local A, B = Guild(sim, 2)
	Ranks(sim, { [A] = 0, [B] = 3 })
	sim.guildInfo = "Crimson Dawn: raids Thursday and Sunday."
	sim.news = { { whoText = "Brann Oakheart", whatText = "|cffa335ee|Hitem:19019:0:0:0|h[Thunderfury, Blessed Blade of the Windseeker]|h|r", newsType = 3 },
		{ whoText = "Mira Vale", whatText = "Onyxia", newsType = 2, isSticky = true } }
	B:slash("/dw guildinfo")
	check(not B.ns.Hub.Has("guildinfo") and B.ns.Hub.Current() ~= "guildinfo", "a member whose rank may not set it does not have the page")
	A:slash("/dw motd")
	check(A:sees("The guild has no message of the day.") and A:sees("Crimson Dawn: raids Thursday and Sunday."), "the page shows what the game holds")
	check(not A:button("Set Message of the Day"):IsEnabled(), "an empty box sets nothing")
	A:type("guildinfo-motd", "Raid Thursday at 8 | sign up on Discord")
	A:click("Set Message of the Day")
	-- 0.40.0 : no macro may run /gmotd : the window gives the line, the officer sends it in chat
	check(A:box("game-line"):GetText() == "/gmotd Raid Thursday at 8 sign up on Discord" and not A.ns.GameButton.Secure():IsShown(),
		"the window gives the /gmotd line with the text, cleaned, and no game button", A:box("game-line") and A:box("game-line"):GetText())
	A:click("Copy the Line")
	check(A:box("game-line"):HasFocus() and A:sees("Press Ctrl+C") and #A.macros == 0, "Copy the Line marks it for Ctrl+C; no macro is run")
	A:typeInChat("/gmotd Raid Thursday at 8 sign up on Discord")
	sim.advance(1)
	check(B.motd == "Raid Thursday at 8 sign up on Discord", "the whole guild has the new message")
	check(A:sees("Done: the game shows the new message."), "and the window says so when the game shows it")
	A.ns.GameButton.Close()
	check(A:sees("\"Raid Thursday at 8 sign up on Discord\""), "the page shows it")
	A.canMotd = false
	A:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	A:slash("/dw guildinfo")
	check(not A:button("Set Message of the Day"):IsEnabled(), "a rank the game will not let set it has the button off")
	A.canMotd = nil

	A:click("Start From Current")
	check(A:box("guildinfo-draft"):GetText() == "Crimson Dawn: raids Thursday and Sunday.", "the draft starts from the guild's information")
	A:click("Copy")
	check(A:said("press Ctrl+C"), "Copy selects it for Ctrl+C")
	A:click("Open the Game's Guild Window")
	check(A.guildWindow.shown and not A.guildWindow.tainted and (A.guildFrameOpened or 0) == 0,
		"the game's guild window opens, where it is pasted in: by the game's own guild button (0.40.2), Dawnwatch calls nothing itself")
	check(not A.ns.Hub.IsOpen(), "the hub closed, so the game's window (in a lower layer) can be seen")
	A.toggleGuildWindow(true) -- the player closes it
	A:slash("/dw guildinfo")
	sim.frames(1)
	A.scriptedClicksRefused = true
	A:click("Open the Game's Guild Window")
	check(not A.guildWindow.shown and A.ns.Hub.IsOpen() and A:said("did not open its guild window"), "the game refused the press: the hub stays, and says to press Shift+J")
	A.scriptedClicksRefused = nil

	A:click("Ask Again")
	sim.advance(1)
	check(A:sees("Brann Oakheart looted [Thunderfury, Blessed Blade of the Windseeker]") and A:sees("Mira Vale defeated Onyxia"), "the game's guild news, in words")
	RowOf(sim, A, function(item) return item.index == 1 end):Click()
	A:click("Pin to the Top")
	sim.advance(1)
	check(sim.news[1].isSticky == true, "Pin pins it in the game")
	RowOf(sim, A, function(item) return item.index == 2 end):Click()
	A:click("Unpin")
	sim.advance(1)
	check(sim.news[2].isSticky == false, "and Unpin takes it off")
	check(#A.errors == 0 and #B.errors == 0, "no errors, and nothing called the game's guarded functions", table.concat(A.errors, " / "))
end)

scenario("calls: a rider's rough time to the call, from the distance when they set off, counted down on the caller's banner and Calls page", function(sim, check)
	local A, B, C = Guild(sim, 3)
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(3)
	B.mounted = true
	local eta = B.ns.Rally.Eta(B.ns.Rally.Get(id))
	check(eta ~= nil and eta > 0, "a rider on the same map has a rough time", tostring(eta))
	check(B.ns.Rally.Respond(id, true), "B rides to aid")
	sim.advance(2)
	local heard = A.ns.Rally.EtaLeft(A.ns.Rally.Get(id), "Brann Oakheart")
	check(heard and math.abs(heard - eta) <= 3, "the caller hears it with the answer", tostring(heard))
	check(A.ns.Rally.EtaText(heard):find("(rough)", 1, true), "said as rough")
	sim.advance(60)
	check(A.ns.Rally.EtaLeft(A.ns.Rally.Get(id), "Brann Oakheart") < heard - 50, "it counts down")
	A:slash("/dw muster")
	check(A:sees("Brann Oakheart (about"), "the Calls page shows it beside the rider")
	C:moveTo(1445, 0.5, 0.5)
	check(C.ns.Rally.Respond(id, true), "C rides from another continent")
	sim.advance(2)
	check(A.ns.Rally.EtaLeft(A.ns.Rally.Get(id), "Mira Vale") == nil, "no time when the distance cannot be known")
	check(not A:sees("Arrived") and not A:sees("arrived"), "nobody is ever said to have arrived")
end)

------------------------------------------------------------------------------------------------------------
-- 0.34.0 : what KinFolk recorded, imported by an officer for the whole guild ; guild anniversaries on News

-- Song Sky's KinFolk, as an officer's copy holds it : Brann joined a month ago to the day, Mira forty days ago and
-- was made Guardsman twenty days ago, Tolen was there before KinFolk first looked ; someone gone is in it too.
local function KinFolkOf(sim)
	local now = sim.server
	local parts = os.date("*t", now)
	local monthAgo = os.time({ year = parts.month == 1 and parts.year - 1 or parts.year, month = parts.month == 1 and 12 or parts.month - 1, day = parts.day, hour = 10 })
	return {
		community = true,
		members = {
			["brann oakheart"] = { name = "Brann Oakheart", joined = monthAgo, joinSource = "game", firstSeen = monthAgo, invitedBy = "Song Sky" },
			["mira vale"] = { name = "Mira Vale", joined = now - 40 * DAY, joinSource = "game", firstSeen = now - 40 * DAY, invitedBy = "Tolen Ash",
				ranks = { { from = "Initiate", to = "Guardsman", at = now - 30 * DAY, kind = "promote" }, { from = "Guardsman", to = "Initiate", at = now - 25 * DAY, kind = "demote" },
					{ from = "Initiate", to = "Guardsman", at = now - 20 * DAY, kind = "promote" } }, contacted = { by = "Song Sky", at = now - 39 * DAY } },
			["tolen ash"] = { name = "Tolen Ash", firstSeen = now - 35 * DAY, present = true },
			["old friend"] = { name = "Old Friend", joined = now - 50 * DAY, joinSource = "game", left = now - 30 * DAY },
		},
		tasks = {
			["f:brann oakheart"] = { id = "f:brann oakheart", auto = "follow", cat = "followups", link = { k = "member", key = "brann oakheart", n = "Brann Oakheart" },
				done = { at = monthAgo + DAY, by = "Song Sky" } },
			["f:tolen ash"] = { id = "f:tolen ash", auto = "follow", cat = "followups", link = { k = "member", key = "tolen ash", n = "Tolen Ash" },
				done = { at = now - 20 * DAY, by = "KinFolk", missed = true } },
		},
		pathAuto = {
			["brann oakheart"] = { join = { at = monthAgo, s = "log" } },
			["mira vale"] = { join = { at = now - 40 * DAY }, raid = { at = now - 5 * DAY }, bank3 = { at = now - 10 * DAY }, trial = { at = now - 19 * DAY } },
		},
		pathSet = { ["mira vale"] = { trial = { o = 0, at = now - 2 * DAY, by = "Song Sky" } } },
	}, monthAgo
end

local function Pick(sim, client, name)
	local row = RowOf(sim, client, function(item) return item.name == name end)
	if row and row._scripts and row._scripts.OnClick then row._scripts.OnClick(row, "LeftButton") end
	return row
end

scenario("paths, KinFolk: an officer imports KinFolk's join dates, welcomes, rank changes and path steps once; every member's Dawnwatch counts two weeks from the real join; Promotions shows the rest", function(sim, check)
	sim.rankNames = CRIMSON
	local kin, monthAgo = KinFolkOf(sim)
	sim.addons["Song Sky"] = { kinfolk = kin }
	local A, B, C, D = Guild(sim, 4)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8, [D] = 9 })
	check(B.ns.Paths.Check("F", "Brann Oakheart") == "no" and B.ns.Paths.Eligible("Brann Oakheart") == nil, "before the import : Brann was only seen just now")

	-- what Dawnwatch reads of KinFolk
	local list = A.ns.Bridges.KinFolkMembers()
	local byName = {}
	for _, item in ipairs(list or {}) do byName[item.name] = item end
	check(list and #list == 3 and not byName["Old Friend"] and not byName["Song Sky"], "the three in the roster are read, nobody who left", list and #list)
	check(byName["Brann Oakheart"].joined == monthAgo and byName["Brann Oakheart"].how == "g", "Brann's join from the game's log")
	check(byName["Brann Oakheart"].welcomedAt == monthAgo + DAY and byName["Brann Oakheart"].welcomedBy == "Song Sky", "his hello done by an officer")
	check(byName["Tolen Ash"].how == "f" and byName["Tolen Ash"].welcomedAt == nil, "Tolen : already there when KinFolk looked ; a hello KinFolk closed as missed is no welcome")
	local mira = byName["Mira Vale"]
	check(mira.rank == "Guardsman" and math.abs(mira.rankAt - (sim.server - 20 * DAY)) < 60, "Mira : Guardsman since her last promotion to it")
	check(mira.ticks.R and mira.ticks.B and not mira.ticks.T, "her first raid and gifts to the bank ; the trial an officer took off stays off")
	check(B.ns.Bridges.KinFolkMembers() == nil, "a guildmate without KinFolk reads nothing")

	-- members cannot import ; an officer does, from Paths Setup
	local none, why = B.ns.Paths.ImportKinFolk()
	check(none == nil and why == "Only officers can import from KinFolk.", "a member cannot import", why)
	A:slash("/dw kinfolk")
	check(A.ns.Hub.Current() == "pathrules" and A:sees("KinFolk is installed: import its join dates"), "/dw kinfolk opens Paths Setup, which offers the import")
	A:click("Import from KinFolk")
	check(A:sees("Imported 3 members: 3 join dates, 2 inviters, 2 welcomes, 2 path steps; sent to the guild in 1 part."), "one click : what went, said on the page")
	check(A:said("Imported 3 members"), "and in chat")
	sim.advance(10)

	local Paths = B.ns.Paths
	local import = Paths.KinImport()
	check(import and import.members == 3 and import.by == "Song Sky" and import.parts == 1 and import.of == 1, "every guildmate's Dawnwatch has it")
	local state, text = Paths.Check("F", "Brann Oakheart")
	check(state == "yes" and text:find("joined", 1, true) and text:find("(KinFolk's record)", 1, true), "Brann's two weeks count from his real join", text)
	check(Paths.Eligible("Brann Oakheart") == "Guardsman", "and he is ready for Guardsman")
	B:slash("/dw paths")
	check(B:sees("(KinFolk's record)"), "his own path says where the date comes from")
	local since, how = D.ns.Paths.Since("Tolen Ash")
	check(how == "kinfolk-by" and math.abs(since - (sim.server - 35 * DAY)) < 60, "Tolen : in the guild by KinFolk's first look at the latest", tostring(how))
	check(select(2, D.ns.Paths.Check("F", "Tolen Ash")):find("in the guild by", 1, true) ~= nil, "and his path says so")
	check(D.ns.Paths.JoinedAt("Tolen Ash") == nil, "but that is no join date (no anniversary from it)")
	D:fire("CHAT_MSG_SYSTEM", "Tolen Ash has joined the guild.", "")
	sim.advance(2)
	local joined, from = D.ns.Paths.JoinedAt("Tolen Ash")
	check(from == "news" and math.abs(joined - sim.server) < 10, "a join this computer's guild news saw is one", tostring(from))
	check(select(2, D.ns.Paths.Since("Tolen Ash")) == "kinfolk-by", "though KinFolk's earlier date still counts for two weeks")

	-- the officers see the rest on Promotions
	A:slash("/dw promotions")
	Pick(sim, A, "Mira Vale")
	check(A:sees("In the guild since") and A:sees("(KinFolk's record)"), "Promotions : in the guild since KinFolk's date")
	check(A:sees("From KinFolk: welcomed by Song Sky,") and A:sees("Guardsman since") and A:sees("first raid,") and A:sees("gave 3 items to the guild bank,"),
		"and what KinFolk recorded of her")
	check(not A:sees("trial passed"), "not the step an officer took off in KinFolk")

	-- the wire : only an officer's import is taken
	local refused = B.ns.Paths.kin:Write("kin1", { t = sim.server, n = 1, members = { { name = "Brann Oakheart", joined = sim.server - DAY, how = "g", ticks = {} } } })
	check(refused == nil, "a member's Dawnwatch will not write one")
	local P = B.ns.Protocol
	local held = C.ns.Paths.kin:Get("kin1")
	C:hear("Brann Oakheart", P.Encode("PK", { id = "kin1", rev = held.rev + 50, status = "O", part = 1, total = 1,
		body = "t=" .. B.ns.Util.Base36(sim.server) .. ";n=1;m=Brann Oakheart:" .. B.ns.Util.Base36(sim.server - DAY) .. ":g:::::" }))
	sim.advance(3)
	check(C.ns.Paths.KinOf("Brann Oakheart").joined == monthAgo, "one forged by a member changes nothing")

	-- importing again replaces the whole import, in as many parts as it takes
	A.ns.Paths.KIN_SHEET_TEXT = 40
	local summary = A.ns.Paths.ImportKinFolk()
	sim.advance(10)
	check(summary and summary.sheets == 3 and B.ns.Paths.KinImport().parts == 3 and B.ns.Paths.KinImport().of == 3, "a long one goes in several parts", summary and summary.sheets)
	A.ns.Paths.KIN_SHEET_TEXT = 3600
	sim.advance(2)
	summary = A.ns.Paths.ImportKinFolk()
	sim.advance(10)
	check(summary.sheets == 1 and B.ns.Paths.KinImport().parts == 1 and B.ns.Paths.KinImport().members == 3 and B.ns.Paths.kin:Get("kin2") == nil,
		"a shorter one replaces it, and the parts it no longer needs are removed")

	-- without KinFolk to read
	A.ns.Store.Set("useKinFolk", false)
	none, why = A.ns.Paths.ImportKinFolk()
	check(none == nil and why:find("Reading KinFolk is off", 1, true), "with reading KinFolk off, it says so", why)
	A.ns.Store.Set("useKinFolk", true)
	A:slash("/dw diag")
	check(A:said("from KinFolk: 3 members, imported by Song Sky") or A:sees("from KinFolk: 3 members, imported by Song Sky"), "/dw diag tells the import")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "no errors")
end)

scenario("news, anniversaries: a member's guild anniversary of today (1, 3, 6 months, then years) on News with a one-click congratulation, once; a line in chat once a day", function(sim, check)
	sim.rankNames = CRIMSON
	local kin = KinFolkOf(sim)
	sim.addons["Song Sky"] = { kinfolk = kin }
	local A, B, C = Guild(sim, 3)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8 })
	A.ns.Paths.ImportKinFolk()
	sim.advance(10)

	local Paths = C.ns.Paths
	local list = Paths.Anniversaries()
	check(#list == 1 and list[1].name == "Brann Oakheart" and list[1].months == 1, "Brann's first month in the guild is today ; Mira's 40 days are no anniversary", #list)
	C:slash("/dw anniversaries")
	check(C.ns.Hub.Current() == "news" and C:sees("1 month in the guild today") and C:sees("today"), "/dw anniversaries : on the News page, at the top")
	C:click("All  v")
	C:click("Anniversaries today")
	check(C:sees("1 month in the guild today") and not C:sees("joined the guild"), "the filter shows them alone")
	local button
	for _, widget in ipairs(C.widgets) do
		local item = rawget(widget, "item")
		if rawget(widget, "cheer") and sim.visible(widget) and item and item.entry.kind == "anniversary" then button = widget.cheer end
	end
	check(button and button:IsEnabled() and button:GetLabel() == "Congratulate", "with Congratulate")
	button:Click()
	check(C.spoken[#C.spoken].text == "Happy 1 month in the guild, Brann!" and C.spoken[#C.spoken].kind == "GUILD", "one line in guild chat", C.spoken[#C.spoken] and C.spoken[#C.spoken].text)
	local said = #C.spoken
	local again = C.ns.News.Anniversaries()[1]
	check(again.cheered and not C.ns.News.CanCongratulate(again) and C.ns.News.Congratulate(again) == nil and #C.spoken == said, "once : the next look remembers it")
	B:slash("/dw news")
	local own = B.ns.News.Anniversaries()[1]
	check(own and own.who == "Brann Oakheart" and not B.ns.News.CanCongratulate(own), "his own cannot be congratulated by him")

	-- once a day in chat (Guild news), when there are some
	sim.advance(70)
	C:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	C:fire("GUILD_ROSTER_UPDATE")
	sim.advance(3)
	local told = 0
	for _, line in ipairs(C.chat) do if line:find("Guild anniversaries today: Brann (1 month).", 1, true) then told = told + 1 end end
	check(told == 1, "one line, once a day", told)

	-- the months
	local function At(y, m, d) return os.time({ year = y, month = m, day = d, hour = 12 }) end
	local today = os.date("*t", sim.server)
	local function Later(months) return At(today.year + math.floor((today.month - 1 + months) / 12), (today.month - 1 + months) % 12 + 1, today.day) end
	check(#Paths.Anniversaries(Later(1)) == 0, "two months : no anniversary")
	local three = Paths.Anniversaries(Later(2))
	check(#three == 1 and three[1].months == 3, "three months : one", #three)
	check(Paths.MonthsOn(At(2027, 1, 31), At(2027, 2, 28)) == 1 and Paths.MonthsOn(At(2028, 1, 31), At(2028, 2, 29)) == 1, "the last day of a shorter month counts")
	check(Paths.MonthsOn(At(2027, 1, 31), At(2027, 3, 31)) == 2 and Paths.MonthsOn(At(2027, 1, 15), At(2027, 2, 14)) == nil, "any other day is none")
	check(Paths.MonthsOn(At(2026, 1, 15), At(2027, 1, 15)) == 12 and Paths.MonthsText(12) == "1 year" and Paths.MonthsText(24) == "2 years"
		and Paths.MonthsText(3) == "3 months", "years told as years")
	check(#A.errors + #B.errors + #C.errors == 0, "no errors")
end)

------------------------------------------------------------------------------------------------------------
-- 0.36.0 : the guild's history of its members (the game's guild log kept, KinFolk's record), each member's record on
-- Promotions, and the officers' Guild History page

-- Song Sky's KinFolk with more of what it records : who invited whom, who made a rank change, a removal, and the
-- guild's ranks reordered (eight members moved at once, nobody named), which is no promotion.
local function KinFolkMore(sim)
	local kin, monthAgo = KinFolkOf(sim)
	local now = sim.server
	kin.members["mira vale"].ranks[3].by = "Song Sky"
	kin.members["old friend"].leftHow, kin.members["old friend"].leftBy = "removed", "Song Sky"
	kin.members["old friend"].invitedBy = "Tolen Ash"
	for index = 1, 8 do
		local name = "Moved Member" .. string.char(96 + index)
		kin.members[string.lower(name)] = { name = name, joined = now - 60 * DAY, joinSource = "game",
			ranks = { { from = "Guardsman", to = "Initiate", at = now - 12 * DAY + index * 30, kind = "demote" } } }
	end
	return kin, monthAgo
end

-- The whole of the member's record on Promotions, scrolled or not (its lines joined), on that client's screen.
local function RecordText(sim, client)
	for _, widget in ipairs(client.widgets) do
		local items = rawget(widget, "items")
		if type(items) == "table" and items[1] and items[1].still and sim.visible(widget) then
			local parts = {}
			for _, item in ipairs(items) do parts[#parts + 1] = item.text end
			return table.concat(parts, " ")
		end
	end
	return ""
end

scenario("history: the guild log's joins, invitations, rank changes and departures are kept, KinFolk's record fills in, reordered ranks are no promotion", function(sim, check)
	sim.rankNames = CRIMSON
	local kin = KinFolkMore(sim)
	sim.addons["Song Sky"] = { kinfolk = kin }
	sim.logEvent(GUILD, "invite", "Song Sky", "Ash Newcomer", nil, 5 * 3600)
	sim.logEvent(GUILD, "join", "Ash Newcomer", nil, nil, 5 * 3600 - 120)
	sim.logEvent(GUILD, "promote", "Tolen Ash", "Brann Oakheart", "Guardsman", 3 * DAY)
	sim.logEvent(GUILD, "promote", "Song Sky", "Mira Vale", "Guardsman", 20 * DAY - 3600)
	sim.logEvent(GUILD, "quit", "Gone Quietly", nil, nil, 2 * DAY)
	sim.logEvent(GUILD, "remove", "Song Sky", "Grim Shade", nil, DAY)
	local A, B, C, D = Guild(sim, 4)
	Ranks(sim, { [A] = 0, [B] = 8, [C] = 8, [D] = 9 })
	sim.advance(400)
	local H = A.ns.History

	local ash = H.Of("Ash Newcomer")
	check(ash.invitedBy == "Song Sky" and ash.joined and math.abs(ash.joined - (sim.server - 5 * 3600)) < 7200, "from the game's log : who invited Ash, and when Ash joined", tostring(ash.invitedBy))
	local brann = H.Of("Brann Oakheart")
	check(brann.ranks[1] and brann.ranks[1].to == "Guardsman" and brann.ranks[1].up and brann.ranks[1].by == "Tolen Ash", "Brann's promotion, and who gave it")
	check(brann.invitedBy == "Song Sky", "who invited Brann, from KinFolk")
	local mira = H.Of("Mira Vale")
	local promotions = 0
	for _, change in ipairs(mira.ranks) do
		if change.to == "Guardsman" and change.up and math.abs(change.at - (sim.server - 20 * DAY)) < 2 * DAY then promotions = promotions + 1 end
	end
	check(promotions == 1 and mira.ranks[1].by == "Song Sky", "the promotion both the log and KinFolk tell is one, with who gave it", #mira.ranks)
	check(#mira.ranks == 3 and mira.invitedBy == "Tolen Ash", "Mira's three rank changes from KinFolk, and her inviter")
	local old = H.Of("Old Friend")
	check(old.left[1] and old.left[1].how == "r" and old.left[1].by == "Song Sky", "a former member removed, by whom (KinFolk)")
	check(H.Of("Grim Shade").left[1].how == "r" and H.Of("Gone Quietly").left[1].how == "q", "removed and left, from the game's log")
	local moved = 0
	for index = 1, 8 do moved = moved + #H.Of("Moved Member" .. string.char(96 + index)).ranks end
	check(moved == 0, "eight members moved at once with nobody named : the ranks reordered, not demotions", moved)

	-- the log names who made a change KinFolk saw without a name
	sim.logEvent(GUILD, "demote", "Tolen Ash", "Mira Vale", "Initiate", 25 * DAY)
	A.ns.History.ReadLog()
	local filled
	for _, change in ipairs(H.Of("Mira Vale").ranks) do
		if change.to == "Initiate" then filled = change end
	end
	check(filled and filled.by == "Tolen Ash" and #H.Of("Mira Vale").ranks == 3, "the log fills in who demoted Mira, still one change", filled and tostring(filled.by))

	-- the game's log moves on ; what it said is kept
	sim.guildLog[GUILD] = {}
	A.ns.Compat.RequestGuildLog()
	sim.advance(2)
	A:reload()
	sim.advance(40)
	check(A.ns.History.Of("Ash Newcomer").invitedBy == "Song Sky" and #A.ns.History.Of("Mira Vale").ranks == 3, "after the log moved on and a reload, all of it is still known")
	local kinds = {}
	for _, event in ipairs(A.ns.History.Events()) do kinds[event.kind] = (kinds[event.kind] or 0) + 1 end
	check(kinds.invite and kinds.join and kinds.promote and kinds.demote and kinds.remove and kinds.quit, "every kind of event is listed")
	check(A.ns.History.Events()[1].at >= A.ns.History.Events()[#A.ns.History.Events()].at, "newest first")
	local recruiters = A.ns.History.Recruiters(0)
	check(recruiters[1].name == "Song Sky" and recruiters[1].invited == 2 and recruiters[1].here == 1, "Song Sky brought in two (Brann and Ash), one still in the roster",
		recruiters[1] and (recruiters[1].name .. " " .. recruiters[1].invited .. " " .. recruiters[1].here))

	-- a member without KinFolk keeps what the log says too ; the join counts for the paths
	check(B.ns.History.Of("Brann Oakheart").ranks[1].by == "Tolen Ash" and B.ns.History.Of("Mira Vale").invitedBy == nil, "Brann's Dawnwatch keeps the log, and has no KinFolk to read")
	sim.logEvent(GUILD, "join", "Tolen Ash", nil, nil, 45 * DAY)
	B.ns.History.ReadLog()
	local joined, from = B.ns.History.FirstJoined("Tolen Ash")
	check(from == "log" and math.abs(joined - (sim.server - 45 * DAY)) < 3 * DAY, "a join from the log", tostring(from))
	check(select(1, B.ns.Paths.JoinedAt("Tolen Ash")) <= joined, "and Paths count it")

	-- an officer giving many the same change at once : a batch, said so on the record
	for _, who in ipairs({ "Brann Oakheart", "Pell One", "Pell Two", "Pell Three", "Pell Four" }) do sim.logEvent(GUILD, "demote", "Song Sky", who, "Initiate", DAY) end
	sim.logEvent(GUILD, "demote", "Song Sky", "Tolen Ash", "Initiate", 4 * DAY)
	sim.logEvent(GUILD, "demote", "Tolen Ash", "Pell Five", "Initiate", DAY)
	A.ns.History.ReadLog()
	check(A.ns.History.Together("Brann Oakheart", A.ns.History.Of("Brann Oakheart").ranks[1]) == 4
		and A.ns.History.Together("Tolen Ash", A.ns.History.Of("Tolen Ash").ranks[1]) == 0, "five demoted together by Song Sky (not the one by Tolen Ash), one alone")
	A:slash("/dw promotions")
	Pick(sim, A, "Brann Oakheart")
	check(RecordText(sim, A):find("demoted to Initiate by Song Sky, with 4 others at once.", 1, true), "the record says the demotion was one of five", RecordText(sim, A))
	Pick(sim, A, "Tolen Ash")
	check(RecordText(sim, A):find("demoted to Initiate by Song Sky.", 1, true), "and a demotion alone as it was")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

scenario("promotions, record: when they joined and who invited them, their ranks and who gave them, who they brought in, what they did lately; Import from KinFolk on the page; Guild History lists it all", function(sim, check)
	sim.rankNames = CRIMSON
	local kin = KinFolkMore(sim)
	sim.addons["Song Sky"] = { kinfolk = kin }
	sim.logEvent(GUILD, "invite", "Song Sky", "Ash Newcomer", nil, 5 * 3600)
	sim.logEvent(GUILD, "join", "Ash Newcomer", nil, nil, 5 * 3600 - 120)
	local A, B, C, D = Guild(sim, 4)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8, [D] = 9 })
	sim.advance(60)

	A:slash("/dw promotions")
	check(A:sees("invited by Song"), "the list says who brought a member in")
	check(A:button("Import from KinFolk") ~= nil and A:sees("KinFolk's record on this computer is read here."), "KinFolk here and not imported : the page offers it")
	Pick(sim, A, "Mira Vale")
	local text = RecordText(sim, A)
	check(text:find("IN THE GUILD", 1, true) and text:find("Invited by Tolen Ash, ", 1, true) and text:find("RANKS", 1, true), "Mira's record : who invited her", text)
	check(text:find("promoted to Guardsman by Song Sky.", 1, true) and text:find("demoted to Initiate (who did it is not known).", 1, true), "her rank changes, and who gave them")
	check(text:find("LAST 30 DAYS", 1, true) and text:find("Nothing seen yet.", 1, true) and text:find("ABOUT THEM", 1, true), "the last thirty days, nothing seen yet, and more about her")
	check(A:sees("IN THE GUILD"), "the record's first lines are on screen")

	-- what members do, as Song Sky's computer sees it
	local call = B.ns.Rally.Call(Draft(B))
	sim.advance(3)
	check(C.ns.Rally.Respond(call, true), "Mira rides to Brann's call")
	local wish = B.ns.Requests.Ask({ item = "Mithril Spurs", target = "Mira Vale" })
	sim.advance(3)
	C.ns.Requests.Take(wish, true)
	sim.advance(3)
	check(A.ns.History.Deeds("Mira Vale", 30).craft == nil, "a craft taken on is not counted before the asker says it is done")
	B.ns.Requests.Done(wish)
	local outing = B.ns.Outings.Post({ type = "E", when = sim.server + 7200, title = "Deadmines" })
	sim.advance(3)
	C.ns.Outings.SignUp(outing, "Y", "H")
	C.ns.Board.Post("N", "Selling Mithril Spurs", "")
	sim.advance(5)
	local deeds, total = A.ns.History.Deeds("Mira Vale", 30)
	check(deeds.ride == 1 and deeds.craft == 1 and deeds.event == 1 and deeds.post == 1 and total == 4, "a ride, a craft made, a sign-up and a post, each once", total)
	check(A.ns.History.Deeds("Brann Oakheart", 30).call == 1 and A.ns.History.Deeds("Brann Oakheart", 30).host == 1, "Brann called, and put up an event")
	local again = A.ns.History.Deeds("Mira Vale", 30)
	A.ns.History.ReadLog()
	sim.advance(30)
	check(A.ns.History.Deeds("Mira Vale", 30).ride == again.ride, "seen again, counted once")
	A:slash("/dw promotions")
	Pick(sim, A, "Mira Vale")
	local seen = A.ns.History.DeedWords("Mira Vale", 30)
	check(#seen == 4 and seen[1] == "rode to a call for backup", "in words, in order", table.concat(seen, "; "))
	text = RecordText(sim, A)
	check(text:find("Rode to a call for backup. Made a craft someone asked for. Signed up for a guild event. Posted on the board.", 1, true)
		and not text:find("Nothing seen yet.", 1, true), "the record has what she did", text)

	-- who a member brought in
	Pick(sim, A, "Tolen Ash")
	check(RecordText(sim, A):find("Brought in 2 members, 1 still here: Mira Vale, Old Friend.", 1, true), "Tolen brought in Mira, still here, and Old Friend, gone", RecordText(sim, A))

	-- the import, from the page
	A:click("Import from KinFolk")
	check(A:said("Imported 3 members: 3 join dates, 2 inviters"), "imported from Promotions")
	check(A:button("Import KinFolk Again") ~= nil and not A:sees("KinFolk's record on this computer is read here."), "then it offers to import again, and says no more")

	-- Guild History
	A:slash("/dw guildhistory")
	check(A.ns.Hub.Current() == "guildhistory", "/dw guildhistory opens the page")
	check(A:sees("Song Sky invited Ash Newcomer.") and A:sees("Ash Newcomer joined the guild."), "joins and invitations, in words")
	A:type("history-search", "Old Friend")
	check(A:sees("Song Sky removed Old Friend from the guild.") and not A:sees("Ash Newcomer joined"), "found by name, with who removed him")
	A:type("history-search", "")
	check(A:sees("Song Sky: 2 invited, 1 still here") and A:sees("Tolen Ash: 2 invited, 1 still here"), "who brings members in, and how many stay")
	local row = RowOf(sim, A, function(item) return item.event and item.event.who == "Mira Vale" end)
	if row and row._scripts and row._scripts.OnClick then row._scripts.OnClick(row, "LeftButton") end
	A:click("Their Record")
	check(A.ns.Hub.Current() == "promotions" and RecordText(sim, A):find("Invited by Tolen Ash, ", 1, true), "Their Record opens Mira's record on Promotions")
	A:slash("/dw joins")
	check(A.ns.Hub.Current() == "guildhistory", "/dw joins too")
	B:slash("/dw guildhistory")
	check(B.ns.Hub.Current() ~= "guildhistory", "members have no Guild History page")
	-- updated with /reload : the new file is not loaded ; the page still opens and says to start the game again
	A.ns.History = nil
	A:slash("/dw promotions")
	Pick(sim, A, "Mira Vale")
	check(RecordText(sim, A):find("close the game and start it again", 1, true) and A:sees("Mira Vale"), "without History.lua the record says to restart")
	local missing = table.concat(A.ns.Commands.Missing(), " ")
	check(missing:find("History", 1, true) ~= nil, "and History is among the parts missing", missing)
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

scenario("paths, KinFolk import 0.36.0: who invited each member and who gave their latest ranks go to the guild; an officer without KinFolk sees them; a member's forged one changes nothing", function(sim, check)
	sim.rankNames = CRIMSON
	local kin = KinFolkMore(sim)
	sim.addons["Song Sky"] = { kinfolk = kin }
	local A, B, C, D = Guild(sim, 4)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 8, [D] = 1 })
	sim.advance(60)
	local list = A.ns.Bridges.KinFolkMembers()
	local mira
	for _, item in ipairs(list) do
		if item.name == "Mira Vale" then mira = item end
	end
	check(mira.invitedBy == "Tolen Ash" and #mira.changes == 1 and mira.changes[1].by == "Song Sky", "read : her inviter, and the one change an officer is named for")
	local summary = A.ns.Paths.ImportKinFolk()
	sim.advance(10)
	check(summary and summary.invited == 2, "two inviters sent", summary and summary.invited)
	local shared = D.ns.Paths.KinOf("Mira Vale")
	check(shared.invitedBy == "Tolen Ash" and shared.changes[1].to == "Guardsman" and shared.changes[1].up and shared.changes[1].by == "Song Sky", "an officer without KinFolk has them")
	local seen = D.ns.History.Of("Mira Vale")
	check(seen.invitedBy == "Tolen Ash" and seen.ranks[1] and seen.ranks[1].by == "Song Sky", "and his record of her shows them")
	check(D.ns.Paths.KinOf("Brann Oakheart").invitedBy == "Song Sky" and D.ns.Paths.KinOf("Tolen Ash").invitedBy == nil, "each member's own")
	-- what 0.34 and 0.35 read of it is unchanged : the eight parts of each member's line
	local held = D.ns.Paths.kin:Get("kin1")
	check(held and #held.fields.members == 3, "the members' lines as before")
	-- a member's forged import is not taken
	local P = B.ns.Protocol
	C:hear("Brann Oakheart", P.Encode("PK", { id = "kin1", rev = held.rev + 50, status = "O", part = 1, total = 1,
		body = "t=" .. B.ns.Util.Base36(sim.server) .. ";n=1;m=Mira Vale:::::::;x=Mira Vale:Brann Oakheart:" }))
	sim.advance(3)
	check(C.ns.Paths.KinOf("Mira Vale").invitedBy == "Tolen Ash", "a member cannot say who invited whom")
	D:slash("/dw promotions")
	check(D.ns.Hub.Current() == "promotions" and D:button("Import from KinFolk") == nil and D:button("Import KinFolk Again") == nil, "an officer without KinFolk has no import button")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "no errors", table.concat(A.errors, " / "))
end)

-- The rank's record on the Paths page (0.40.0), every line of it whether or not it fits.
local function RankRecord(sim, client)
	for _, widget in ipairs(client.widgets) do
		local items = rawget(widget, "items")
		if type(items) == "table" and items[1] and items[1].still and sim.visible(widget) then
			local lines = {}
			for _, item in ipairs(items) do lines[#lines + 1] = item.text end
			return table.concat(lines, " ")
		end
	end
	return ""
end

local function ClickRank(sim, client, name)
	local row = RowOf(sim, client, function(item) return item.name == name and item.key ~= nil and item.steps ~= nil end)
	if row then row:Click() end
	sim.advance(1)
	return row ~= nil
end

scenario("paths 0.40.0: a click on a rank shows all of it; only the next rank on your path can be asked for; where a rank leads to two the member picks one and the officers see which; a branch officers add later", function(sim, check)
	sim.rankNames = CRIMSON
	local A, B, C, D = Guild(sim, 4)
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 7, [D] = 8 })

	-- the page opens on the member's own rank
	B:slash("/dw paths")
	check(B:sees("You are Initiate.") and B:sees("TO GUARDSMAN") and B:button("Ask for Guardsman") and B:button("Ask for Guardsman"):IsEnabled(),
		"the page opens on the member's own rank: their path, and the ask for the next rank")
	check(RankRecord(sim, B):find("HELD BY " .. #B.ns.Paths.Holders("Initiate"), 1, true) and RankRecord(sim, B):find("Brann Oakheart", 1, true),
		"with who holds it", RankRecord(sim, B))

	-- a rank three steps up : all of it, and no asking for it
	check(ClickRank(sim, B, "Crimson Templar"), "a click on a rank")
	local text = RankRecord(sim, B)
	check(B:sees("Crimson Templar") and B:sees("3 ranks up your path: Guardsman comes first."), "shows it, and where it stands for the member")
	check(text:find("Raid-ready PvE member", 1, true) and text:find("YOUR WAY THERE", 1, true) and text:find("Initiate > Guardsman > Crimson Guard > Crimson Templar", 1, true)
		and text:find("From Crimson Guard: raid ready.", 1, true) and text:find("WHERE IT LEADS", 1, true), "what it means, the way there, what its step asks, where it leads", text)
	check(B:button("Ask for Crimson Templar") and not B:button("Ask for Crimson Templar"):IsEnabled(), "a rank past the next cannot be asked for")
	local id, why = B.ns.Paths.Ask("", "Crimson Templar")
	check(id == nil and why:find("only for the next rank on your path: Guardsman comes before Crimson Templar", 1, true), "nor by any other way", tostring(why))
	id, why = B.ns.Paths.Ask("", "Highlord")
	check(id == nil and why:find("appointed by the guild's leaders", 1, true), "an appointed rank is nobody's to ask for", tostring(why))
	id, why = B.ns.Paths.Ask("", "Initiate")
	check(id == nil and why == "You are Initiate already.", "nor their own", tostring(why))
	ClickRank(sim, B, "Inquisitor")
	check(B:sees("Appointed by the guild's leaders") and RankRecord(sim, B):find("No step on the guild's paths leads here", 1, true), "an appointed rank says so")

	-- the next rank : what it asks of them, and the ask
	ClickRank(sim, B, "Guardsman")
	check(B:sees("Your next rank.") and RankRecord(sim, B):find("WHAT IT ASKS OF YOU", 1, true) and RankRecord(sim, B):find("Two weeks in the guild:", 1, true),
		"the next rank: what it asks of them, met or not", RankRecord(sim, B))
	B:click("Ask for Guardsman")
	sim.advance(5)
	check(B:sees("Your request for Guardsman is with the officers"), "the member asks for it")
	local asked = PromotionRequest(A, "Brann Oakheart")
	check(asked and asked.to == "Guardsman" and A.ns.Paths.Asked(asked) == "Guardsman", "the request names the rank on the officer's computer too")

	-- a rank that leads to two : the member picks one
	C:slash("/dw paths")
	local mine = RankRecord(sim, C)
	check(C:sees("You are Crimson Guard.") and mine:find("TO CRIMSON TEMPLAR", 1, true) and mine:find("TO DAWN RIDER", 1, true)
		and mine:find("click the one you want", 1, true), "a rank that leads to two shows both", mine)
	check(C:button("Ask for a Promotion") and not C:button("Ask for a Promotion"):IsEnabled(), "and nothing is asked before the member picks")
	local can, reason = C.ns.Paths.CanAsk()
	check(not can and reason:find("Crimson Guard leads to Crimson Templar or Dawn Rider", 1, true), "asking without a rank says which two", tostring(reason))
	ClickRank(sim, C, "Dawn Rider")
	check(C:sees("One of your 2 next ranks: you choose which to ask for.") and RankRecord(sim, C):find("PvP as their main interest", 1, true),
		"each of the two shows what it asks of them", RankRecord(sim, C))
	C:type("paths-note", "PvP is my thing")
	C:click("Ask for Dawn Rider")
	sim.advance(5)
	check(C:sees("Your request for Dawn Rider is with the officers"), "the member asks for Dawn Rider")

	-- the officers see which
	A:slash("/dw promotions")
	sim.advance(1)
	local row = RowOf(sim, A, function(item) return item.name == "Mira Vale" end)
	if row then row:Click() end
	sim.advance(1)
	check(A:sees("Asked for Dawn Rider") and A:sees("PvP is my thing") and A:button("Promote to Dawn Rider"), "the officer sees the rank asked for, and Promote names it")
	A:slash("/dw paths")
	ClickRank(sim, A, "Dawn Rider")
	check(RankRecord(sim, A):find("FOR OFFICERS", 1, true) and RankRecord(sim, A):find("Asked for it: Mira Vale.", 1, true), "on the members' page an officer sees who asked for a rank", RankRecord(sim, A))
	check(A.ns.Paths.Asked({ rank = "Initiate", to = "Crimson Guard" }) == nil and A.ns.Paths.Asked({ rank = "Initiate", to = "guardsman" }) == "Guardsman",
		"a request naming a rank past the next names nothing")

	-- a branch the officers add before the game has the rank : Guardsman to Crimson Guard or Vigil Keeper (an invented name)
	local fields = { meanings = {}, steps = {} }
	for _, pair in ipairs(A.ns.Paths.DEFAULT.meanings) do fields.meanings[#fields.meanings + 1] = { pair[1], pair[2] } end
	for _, step in ipairs(A.ns.Paths.DEFAULT.steps) do fields.steps[#fields.steps + 1] = { step[1], step[2], step[3] } end
	fields.meanings[#fields.meanings + 1] = { "Vigil Keeper", "An invented rank: one the game does not have yet." }
	fields.steps[#fields.steps + 1] = { "Guardsman", "Vigil Keeper", "I" }
	check(A.ns.Paths.SaveRules(fields), "an officer adds Guardsman > Vigil Keeper")
	sim.advance(5)
	check(#D.ns.Paths.StepsFrom("Guardsman") == 1 and D.ns.Paths.CanAsk(), "while the game has no Vigil Keeper, Guardsman still leads to one rank")
	sim.rankNames = { [0] = "Highlord", [1] = "DawnBringer", [2] = "Crimson Marshal", [3] = "Inquisitor", [4] = "Dawn Rider",
		[5] = "Crimson Templar", [6] = "Crimson Guard", [7] = "Vigil Keeper", [8] = "Guardsman", [9] = "Initiate" }
	for _, client in ipairs({ A, B, C, D }) do client:fire("GUILD_RANKS_UPDATE") end
	Ranks(sim, { [A] = 0, [B] = 9, [C] = 6, [D] = 8 })
	can, reason = D.ns.Paths.CanAsk()
	check(not can and reason:find("Guardsman leads to Crimson Guard or Vigil Keeper", 1, true), "once the game has it, a Guardsman picks one", tostring(reason))
	D:slash("/dw paths")
	ClickRank(sim, D, "Vigil Keeper")
	check(D:sees("One of your 2 next ranks") and D:button("Ask for Vigil Keeper") and D:button("Ask for Vigil Keeper"):IsEnabled(), "Vigil Keeper is a next rank to ask for")
	D:click("Ask for Vigil Keeper")
	sim.advance(5)
	check(A.ns.Paths.Asked(PromotionRequest(A, "Tolen Ash")) == "Vigil Keeper", "and the officers see Vigil Keeper asked for")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "no errors", table.concat(A.errors, " / ") .. table.concat(B.errors, " / ") .. table.concat(C.errors, " / ") .. table.concat(D.errors, " / "))
end)
