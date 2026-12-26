-- Scenarios for the look of the windows (0.11.0) and for whole names. Joined to scenarios.lua by run.py, so
-- `scenario`, `Guild` and `GUILD` are that file's. The templates are mock_art.lua's.

local SECTIONS = { "home", "rally", "watch", "guild", "news", "nearby", "profile", "chat", "artisans", "plan", "requests", "coverage", "bank",
	"events", "reserves", "loot", "signups", "board", "polls", "camps", "settings", "automatic" }

local function Tour(client)
	for _, key in ipairs(SECTIONS) do client:slash("/dw " .. key) end
	client:slash("/dw rally")
	client:slash("/dw camp")
	client:slash("/dw test")
end

local function Made(client, look)
	local count = 0
	for _, widget in ipairs(client.widgets) do
		if rawget(widget, "dwLook") == look then count = count + 1 end
	end
	return count
end

scenario("look: the windows are made of the game's own parts, and of plain colour where a client lacks them", function(sim, check)
	local A, B = Guild(sim, 2)
	Tour(A)
	local Kit = A.ns.Kit
	check(A.env.DawnwatchHub.dwNative == true and A.env.DawnwatchDraft.dwNative == true and A.env.DawnwatchCamp.dwNative == true, "the hub and the two forms are the game's own windows")
	check(A.env.DawnwatchHub._template == "PortraitFrameTemplate" and A.env.DawnwatchHub.PortraitContainer.portrait._texture:find("Media\\portrait", 1, true) ~= nil,
		"the hub's round portrait holds the crest")
	check(A.env.DawnwatchHub.TitleContainer.TitleText._text == "Dawnwatch" and A.env.DawnwatchDraft.TitleContainer.TitleText._text ~= "", "the title bars say what the windows are")
	check(A.env.DawnwatchHub.Bg._SetVertexColor ~= nil, "the stone under it has Crimson Dawn's cast")
	local buttons, natives, checks, edits = 0, 0, 0, 0
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "button" then
			buttons = buttons + 1
			if widget._template == "UIPanelButtonTemplate" then natives = natives + 1 end
		end
		if widget._template == "UICheckButtonTemplate" then checks = checks + 1 end
		if widget._template == "InputBoxTemplate" or widget._template == "SearchBoxTemplate" then edits = edits + 1 end
	end
	check(buttons > 60 and natives == buttons, "every button is the game's red button", natives .. " of " .. buttons)
	check(checks > 20 and edits > 15, "tick boxes and edit boxes are the game's own", checks .. " " .. edits)
	check(Made(A, "paper") == 0 and Made(A, "card") == 0 and Made(A, "well") >= 10 and Made(A, "plate") >= 10,
		"as installed (0.20.1) pages lie on the game's dark stone : no parchment, lists are the game's wells and panels its plates",
		Made(A, "paper") .. " " .. Made(A, "card") .. " " .. Made(A, "well") .. " " .. Made(A, "plate"))
	check(next(Kit.missing) == nil, "and no part was refused")
	A:slash("/dw diag")
	check(A:said("Windows: the game's own parts"), "the self-check says what the windows are made of")
	check(A:button("X") ~= nil, "the game's close button answers to X")
	A.ns.Hub.Open("settings")
	local line = A:button("Show the banner")
	line.dwBox:Click()
	check(A.ns.Store.Setting("banner") == false and line:Get() == false, "a click on the game's tick box turns it")
	line:Click()
	check(A.ns.Store.Setting("banner") == true and line.dwBox._checked == true, "and so does a click on its words")
	check(A:button("Never  v") ~= nil and A:button("Never  v").dwLabel._text == "Never", "a choice with the game's arrow shows no letter for one")
	A.env.DawnwatchCamp.dwClose:Click()
	A.env.DawnwatchDraft.dwClose:Click()
	A.env.DawnwatchHub.dwClose:Click()
	check(not A.ns.Hub.IsOpen() and not A.ns.RallyDraft.IsOpen(), "and closes its window")

	-- a client that knows none of the templates : every part is refused once, made plain, and everything works
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.noTemplates = true
	Tour(C)
	check(C.env.DawnwatchHub.dwNative == false and C.ns.Hub.IsOpen() and C.ns.Kit.missing.PortraitFrameTemplate and C.ns.Kit.missing.UIPanelButtonTemplate,
		"a client without the game's templates gets plain windows")
	check(C:button("X") ~= nil and C:sees("Dawnwatch"), "with a title and a close button of Dawnwatch's own")
	C:slash("/dw settings")
	C:click("Show the banner")
	check(C.ns.Store.Setting("banner") == false, "a plain tick box turns as the game's does")
	C:slash("/dw diag")
	check(C:said("this client refused: ") and C:said("PortraitFrameTemplate"), "the self-check names what was refused")

	-- a client without the game's images : colour stands in
	local D = sim.client("Tolen Ash", { guild = GUILD })
	sim.advance(30)
	D.noArt = true
	Tour(D)
	local glow
	for _, widget in ipairs(D.widgets) do
		if rawget(widget, "dwLook") == "nav" and rawget(widget, "dwGlow") then glow = widget.dwGlow end
	end
	check(glow ~= nil and glow._texture == nil and glow._SetColorTexture ~= nil, "where the client lacks an image of the game's, a colour stands in")
	D:slash("/dw settings")
	check(D:button("Never  v") ~= nil and D:button("Never  v").dwLabel._text == "Never  v", "a choice without the game's arrow shows the letter v for one")

	-- the plain style is gone (0.20.1, the user: "disable the 'plain' theme completely and make the dark theme be the
	-- default") : one saved before reads as Dark stone, and the game's parts are asked for
	local E = sim.client("Edda Stone", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, settings = { look = "plain" } } } })
	sim.advance(30)
	check(E.ns.Store.Setting("look") == "stone", "a plain style saved before 0.20.1 is Dark stone now", E.ns.Store.Setting("look"))
	Tour(E)
	check(E.env.DawnwatchHub.dwNative == true and Made(E, "paper") == 0, "in the game's own parts, on dark stone")
	E:slash("/dw diag")
	check(E:said("Windows: the game's own parts, dark stone"), "and the self-check says so")
	-- one saved after the move by an older copy (which still offered it) : Dark stone too
	local G = sim.client("Garth", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, settings = { look = "plain", lookStoneOnce = true } } } })
	sim.advance(30)
	check(G.ns.Store.Setting("look") == "stone", "a plain style saved by an older copy after the move is Dark stone too", G.ns.Store.Setting("look"))
	-- Parchment, as it was installed before 0.20.1, is moved to Dark stone once ; chosen again, it is kept
	local F = sim.client("Finn Alder", { guild = GUILD, saved = { DawnwatchDB = { schema = 1, settings = { look = "game", banner = false } } } })
	sim.advance(30)
	check(F.ns.Store.Setting("look") == "stone" and F.ns.Store.Setting("banner") == false, "a saved Parchment is moved to Dark stone once, and nothing else of the settings is touched")
	F.ns.Store.Set("look", "game")
	F:reload()
	sim.advance(5)
	check(F.ns.Store.Setting("look") == "game", "Parchment chosen afterwards stays after a reload")
	-- the Look page : Dark stone first, Parchment, and no plain
	A:slash("/dw look")
	A:click("Dark stone  v")
	check(A:button("Parchment") ~= nil and A:button("Plain") == nil, "Settings, Look offers Dark stone and Parchment, and no plain style")
	A:click("Parchment")
	check(A.ns.Store.Setting("look") == "game" and A:said("The window style changes at your next /reload."), "choosing one says when it takes hold")
	-- the tab of a page that shares its section's name leads to that page (it led nowhere until 0.10.2)
	local function Tab(client, label)
		for _, widget in ipairs(client.widgets) do
			if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget.dwLabel._text == label then return widget end
		end
	end
	B:slash("/dw automatic")
	check(B.ns.Hub.Current() == "automatic" and Tab(B, "General") ~= nil, "(on the Automatic page, with a tab for General, called Settings before 0.28.0)")
	Tab(B, "General"):Click()
	check(B.ns.Hub.Current() == "settings", "the General tab leads from Automatic back to the first page of Settings", B.ns.Hub.Current())
	B:slash("/dw polls")
	Tab(B, "Board"):Click()
	check(B.ns.Hub.Current() == "board", "and the Board tab from Polls back to the Board", B.ns.Hub.Current())
	B:slash("/dw polls")
	B:slash("/dw home")
	local side
	for _, widget in ipairs(B.widgets) do
		if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget.dwLabel._text == "Guild" then side = widget end
	end
	side:Click()
	check(B.ns.Hub.Current() == "polls", "the sidebar still leads to the page of a section last looked at", B.ns.Hub.Current())
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #D.errors == 0 and #E.errors == 0 and #F.errors == 0 and #G.errors == 0, "none of it raised an error")
end)

scenario("names: a character's whole name, however the game writes it", function(sim, check)
	local A, B = Guild(sim, 2)
	local U = A.ns.Util
	check(U.Name("Mira Vale") == "Mira Vale" and U.Name("Mira-Vale") == "Mira Vale" and U.Name("Mira Vale-Azeroth Forever") == "Mira Vale",
		"first name and surname are one name, joined by a space or a hyphen, with a realm or without")
	check(U.Name("Grukk-AzerothForever") == "Grukk" and U.Name("Grukk-Azeroth Forever") == "Grukk" and U.Name("Mira-Vale-AzerothForever") == "Mira Vale",
		"the realm after a hyphen is dropped, the surname is not")
	check(U.Name("Grukk") == "Grukk" and U.Name("") == nil and U.Name("-") == nil, "one word stays one word; nothing stays nothing")
	check(U.Joined("Grukk", "Bloodtusk") == "Grukk Bloodtusk" and U.Joined("Grukk", nil) == "Grukk" and U.Joined("Grukk", "Azeroth Forever") == "Grukk"
		and U.Joined("Mira Vale", "Azeroth Forever") == "Mira Vale", "the two values the game hands back for a unit are joined, a realm left out")

	-- a hostile player seen : under their whole name
	A:moveTo(1434, 0.45, 0.61)
	A:unit("target", { name = "Grukk", surname = "Bloodtusk", class = "ROGUE", level = 42, hostile = true, faction = "Horde" })
	sim.advance(1)
	check(A.ns.Watch.Get("Grukk Bloodtusk") ~= nil and A.ns.Watch.Get("Grukk") == nil, "a hostile player is kept under first name and surname")
	A:slash("/dw rally")
	check(A:button("Grukk Bloodtusk (Rogue 42)") ~= nil, "and offered so in the draft")
	A:click("Send to Guild")
	A:click("Confirm: Call the Guild")
	sim.advance(2)
	check(B.ns.Rally.List()[1].enemy == "Grukk Bloodtusk", "and named so in the call", B.ns.Rally.List()[1].enemy)
	A.ns.Rally.Secure(A.ns.Rally.Mine().id)

	-- an entry kept under the first name alone, from before 0.11.0, is taken over
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.ns.Store.Char().watch.players["Morg"] = { name = "Morg", first = 100, last = 200, seen = 7, deaths = 2, class = "WARRIOR", level = 40 }
	C.ns.Store.Char().watch.players["Zagra"] = { name = "Zagra", first = 100, last = 200, seen = 3, deaths = 0, class = "HUNTER", level = 42 }
	C:unit("target", { name = "Morg", surname = "Ironjaw", class = "WARRIOR", level = 41, hostile = true, faction = "Horde" })
	sim.advance(1)
	local entry = C.ns.Watch.Get("Morg Ironjaw")
	check(entry ~= nil and entry.seen == 8 and entry.deaths == 2 and C.ns.Watch.Get("Morg") == nil, "an entry of the first name alone is taken over by the whole name, with what was known", entry and entry.seen)
	C:unit("target", { name = "Zagra", surname = "Fellblade", class = "MAGE", level = 39, hostile = true, faction = "Horde" })
	sim.advance(1)
	check(C.ns.Watch.Get("Zagra") ~= nil and C.ns.Watch.Get("Zagra Fellblade").seen == 1, "but not by someone of another class who shares the first name")

	-- the recap names the whole name : the one seen is found exactly
	C:moveTo(1434, 0.45, 0.61)
	C.recap = { { sourceName = "Morg Ironjaw" } }
	C:unit("nameplate1", { name = "Morg", surname = "Ironjaw", class = "WARRIOR", level = 41, hostile = true, faction = "Horde" })
	C:die()
	sim.advance(2)
	check(C.ns.Watch.LastDeath().on[1] == "Morg Ironjaw" and C.ns.Watch.LastDeath().rc.listed == 1 and C.ns.Watch.Get("Morg Ironjaw").deaths == 3,
		"the death recap's name and the listed name are the same name now", C.ns.Watch.LastDeath().on[1])

	-- the player's own name
	local D = sim.client("Tolen Ash", { guild = GUILD, unitName = "Tolen", surname = "Ash" })
	check(D.ns.Me() == "Tolen Ash", "the player is known by first name and surname from the first moment", D.ns.Me())
	sim.advance(30)
	check(D.ns.Me() == "Tolen Ash" and D.ns.Store.Char().me == nil, "which is the name the guild channel gives them: nothing had to be learned from an echo", tostring(D.ns.Store.Char().me))
	check(#A.errors == 0 and #B.errors == 0 and #C.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("names: one character is one character - the first name alone, from before 0.11.0, does not stand beside the whole name", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, unitName = "Song", surname = "Sky" })
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	local G = sim.client("Garth", { guild = GUILD })
	sim.advance(45)
	check(A.ns.Me() == "Song Sky", "(the player is known by first name and surname)")
	sim.items[2449] = "Earthroot"
	A.book = { open = true, id = 171, name = "Alchemy", skill = 241, max = 300, recipes = { [2329] = { name = "Elixir of Lion's Strength", mats = { { 2449, 1 } } } } }
	A:fire("TRADE_SKILL_SHOW")
	sim.advance(3)
	A:fire("TRADE_SKILL_CLOSE")
	local guild = A.env.DawnwatchDB.guilds[GUILD]
	check(guild.artisans["Song Sky"] ~= nil and next(guild.artisans["Song Sky"].profs) ~= nil, "(their recipes stand in the guild's catalog under that name)")
	-- what 0.10.2 left on disk : the same recipes under the first name alone ; and a guildmate who really has one name
	local function Copy(value)
		if type(value) ~= "table" then return value end
		local out = {}
		for key, inner in pairs(value) do out[key] = Copy(inner) end
		return out
	end
	guild.artisans["Song"] = Copy(guild.artisans["Song Sky"])
	A:reload()
	sim.advance(45)
	guild = A.env.DawnwatchDB.guilds[GUILD]
	check(guild.artisans["Song"] == nil and guild.artisans["Song Sky"] ~= nil and next(guild.artisans["Song Sky"].profs) ~= nil,
		"the entry under the first name alone is gone; the player's recipes stand under their whole name")
	local crafters = 0
	for name, entry in pairs(guild.artisans) do
		if name:sub(1, 4) == "Song" and next(entry.profs) ~= nil then crafters = crafters + 1 end
	end
	check(crafters == 1, "one crafter of that name, not two", crafters)
	-- a guildmate who really bears that one name (offline, known from an earlier day) keeps their entry
	sim.extras[#sim.extras + 1] = { name = "Song", guild = GUILD, class = "MAGE" }
	guild.artisans["Song"] = Copy(guild.artisans["Song Sky"])
	A:reload()
	sim.advance(45)
	guild = A.env.DawnwatchDB.guilds[GUILD]
	check(A.ns.Roster.Get("Song") ~= nil and guild.artisans["Song"] ~= nil and next(guild.artisans["Song"].profs) ~= nil, "a guildmate who really bears that one name keeps their entry")
	sim.extras[#sim.extras] = nil

	-- a first name two guildmates share stands for neither
	sim.extras[#sim.extras + 1] = { name = "Mira Vale", guild = GUILD }
	sim.extras[#sim.extras + 1] = { name = "Mira Stone", guild = GUILD }
	B:fire("GUILD_ROSTER_UPDATE", false)
	sim.advance(2)
	check(B.ns.Roster.Get("Mira Stone") ~= nil and B.ns.Roster.Canon("Mira") == "Mira", "a first name two guildmates share is nobody's", B.ns.Roster.Canon("Mira"))

	-- should the channel ever name a sender by first name alone : still one character
	A.wire = "Song"
	A:moveTo(1434, 0.45, 0.61)
	local id = A.ns.Rally.Call({ site = A.ns.Geo.Here() })
	sim.advance(3)
	check(A.ns.Me() == "Song Sky" and A.ns.Store.Char().me == nil, "the player's own echo under their first name alone does not rename them")
	local call = B.ns.Rally.Get(id)
	check(call ~= nil and call.owner == "Song Sky", "and a guildmate takes the call as Song Sky's, whose it is", call and call.owner)
	check(A.ns.Rally.Mine() ~= nil and A.ns.Rally.IsMine(A.ns.Rally.Mine()), "the caller still owns it")
	check(B.ns.Roster.Canon("Song") == "Song Sky" and B.ns.Roster.Canon("Garth") == "Garth" and B.ns.Roster.Canon("Nobody") == "Nobody" and B.ns.Roster.Canon("Song Sky") == "Song Sky",
		"a first name is read as the one guildmate whose it is; a whole name, a one-name guildmate and a stranger stay as they are")
	check(#A.errors == 0 and #B.errors == 0 and #G.errors == 0, "none of it raised an error")
end)

scenario("messages: a realm that keeps addons out of chat still carries addon messages", function(sim, check)
	local A, B = Guild(sim, 2)
	check(A.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted() == true, "(as on an ordinary realm, addons' chat lines are restricted here)")
	check(not A.ns.Compat.MessagingHeld() and A.ns.Comms.held == false, "that is not \"messages held\"")
	A:moveTo(1434, 0.45, 0.61)
	local id = A.ns.Rally.Call({ site = A.ns.Geo.Here() })
	sim.advance(3)
	check(B.ns.Rally.Get(id) ~= nil and A.ns.Comms.stats.sent > 0 and A.ns.Comms.Waiting() == 0, "a call goes out and arrives", A.ns.Comms.stats.sent)
	A:slash("/dw diag")
	check(A:said("Messages held by the game now: no") and A:said("Chat lines from addons on this realm: restricted (this does not touch Dawnwatch's own messages)"),
		"the self-check tells the two apart")
	-- the client's passing lockdown still holds them
	A.lockdown = true
	A.ns.Rally.Secure(id)
	sim.advance(3)
	check(A.ns.Compat.MessagingHeld() and A.ns.Comms.Waiting() > 0 and B.ns.Rally.State(B.ns.Rally.Get(id)) == "open", "the game's passing lockdown still holds a message back")
	A.lockdown = false
	sim.advance(5)
	check(A.ns.Comms.Waiting() == 0 and B.ns.Rally.State(B.ns.Rally.Get(id)) == "secured", "and it goes out by itself afterwards")
	local T = sim.client("Mira Vale", { guild = GUILD })
	T.tournament = true
	sim.advance(30)
	T:slash("/dw diag")
	check(T:said("Chat lines from addons on this realm: allowed"), "on a realm that lets addons write chat, the self-check says so")
	check(#A.errors == 0 and #B.errors == 0 and #T.errors == 0, "none of it raised an error")
end)

-- Parchment chosen on the Look page (Dark stone is the default since 0.20.1) : it holds from the next reload.
local function Parchment(sim, client)
	client.ns.Store.Set("look", "game")
	client:reload()
	sim.advance(5)
end

scenario("look: pages on the game's parchment in dark ink, icons of the game's, Theramore in the banner", function(sim, check)
	local A, B = Guild(sim, 2)
	Parchment(sim, A)
	local Kit = A.ns.Kit
	A:slash("/dw crafters")
	local hub = A.env.DawnwatchHub
	-- the banner
	check(hub.banner ~= nil and hub.banner._texture:find("Media\\banner", 1, true) ~= nil, "the band at the top shows Theramore at dawn (Media\\banner)")
	-- the parchment
	local paper
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "paper" then paper = widget end
	end
	check(paper ~= nil and sim.visible(paper) and paper.dwArt._texture == Kit.ART.parchment, "the pages lie on the game's achievement parchment")
	local function Text(client, said)
		for _, widget in ipairs(client.widgets) do
			if widget._kind == "FontString" and widget._text == said and sim.visible(widget) then return widget end
		end
	end
	local heading = Text(A, "Who can make it?")
	check(heading ~= nil and heading.dwInk == true and heading._SetTextColor[1] < 0.4, "a text on a page is dark ink")
	local lists, cards = 0, 0
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "rows") and rawget(widget, "items") and sim.visible(widget) then
			lists = lists + 1
			if rawget(widget, "dwLook") == "card" then cards = cards + 1 end
		end
	end
	check(lists >= 1 and cards == lists, "a list on a page is a card of lighter parchment", cards .. " of " .. lists)
	local side = Text(A, "Crafting & Bank")
	check(side ~= nil and not side.dwInk and side._SetTextColor[1] > 0.6, "one in the sidebar stays light")
	check(Text(A, "Crimson Dawn  -  Theramore Garrison"):GetFont() == Kit.TITLE_FONT, "the guild's name is in the game's title letters")
	-- colours written into a text are made to read on parchment, keeping their hue
	check(Kit.Ink("|cffffffffPriest|r") == "|cff333333Priest|r" and Kit.Ink("no colour") == "no colour" and Kit.Ink("|cff2a190cdark|r") == "|cff2a190cdark|r",
		"a light colour written into a page's text is darkened, a dark one kept", Kit.Ink("|cffffffffPriest|r"))
	local r, g, b = Kit.Darker(0.41, 0.80, 0.94)
	check(b > g and g > r and 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.21, "light blue stays blue, only darker")
	-- and on a page as it is shown : guild chat, the sender's class colour darkened as ink
	A:slash("/dw chat")
	B:say("hello there")
	check(A:sees(Kit.Ink("|cffc79c6eBrann Oakheart|r: hello there")) and not A:sees("|cffc79c6eBrann Oakheart|r: hello there"),
		"a colour written into a page's text is darkened as it is shown")
	-- icons
	local nav
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "nav" and rawget(widget, "dwIcon") and widget.dwLabel._text == "Crafting & Bank" then nav = widget end
	end
	check(nav ~= nil and nav.dwIcon.dwArt._texture == "Interface\\Icons\\Trade_BlackSmithing", "the sidebar's sections have the game's icons")
	local icon = Kit.Icon(A.env.UIParent, 16)
	check(icon:SetIcon("Interface\\Icons\\Trade_Tailoring") and icon:SetItem(2589) and icon.dwArt._texture == A.env.C_Item.GetItemIconByID(2589)
		and icon:SetSpell(2963) and icon:SetClass("MAGE") and icon.dwArt._atlas == "classicon-mage", "an icon by file, by item, by spell, by class")
	check(Kit.ProfessionIcon("Tailoring") == "Interface\\Icons\\Trade_Tailoring" and Kit.ProfessionIcon("Basket Weaving") == "Interface\\Icons\\INV_Misc_Note_01",
		"each profession has its icon, and one nobody knows a note")
	-- a client without the game's images : colour stands in, nothing breaks
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	Parchment(sim, C)
	C.noArt = true
	C:slash("/dw crafters")
	local plain
	for _, widget in ipairs(C.widgets) do
		if rawget(widget, "dwLook") == "paper" then plain = widget end
	end
	local dark = C.ns.Kit.Icon(C.env.UIParent, 16)
	check(plain ~= nil and plain.dwArt._texture == nil and plain.dwArt._SetColorTexture ~= nil and dark:SetIcon("Interface\\Icons\\Trade_Tailoring") == false,
		"without the game's images the parchment is a colour, and an icon says it showed nothing of the game's", tostring(plain ~= nil) .. " " .. tostring(plain and plain.dwArt._texture) .. " " .. tostring(plain and plain.dwArt._SetColorTexture) .. " " .. tostring(dark:SetIcon("Interface\Icons\Trade_Tailoring")))
	-- dark stone, as installed (0.20.1) : light letters on the game's stone
	local D = sim.client("Tolen Ash", { guild = GUILD })
	sim.advance(30)
	D:slash("/dw crafters")
	local stone = false
	for _, widget in ipairs(D.widgets) do
		if rawget(widget, "dwLook") == "paper" then stone = true end
	end
	local light = Text(D, "Who can make it?")
	check(D.ns.Store.Setting("look") == "stone" and not stone and light ~= nil and not light.dwInk, "as installed, Dark stone : no parchment and no ink")
	check(#A.errors == 0 and #C.errors == 0 and #D.errors == 0, "none of it raised an error")
end)

scenario("menus: a right click on a line offers what can be done, on a section or the window where to go", function(sim, check)
	local A, B = Guild(sim, 2)
	sim.items[2840] = "Copper Bar"
	B.book = { open = true, id = 164, name = "Blacksmithing", skill = 110, max = 150, recipes = { [2662] = { name = "Copper Chain Pants", mats = { { 2840, 4 } } } } }
	B:fire("TRADE_SKILL_SHOW")
	sim.advance(45)
	A:slash("/dw crafters")
	sim.advance(20)
	local Kit = A.ns.Kit
	local function Row(text)
		for _, widget in ipairs(A.widgets) do
			if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") then
				for _, key in ipairs({ "title", "barTitle", "name" }) do
					local title = rawget(widget, key)
					if title and title._text and title._text:find(text, 1, true) and sim.visible(title) then return widget end
				end
			end
		end
	end
	-- a profession
	Row("Blacksmithing"):Click("RightButton")
	check(Kit.MenuOpen() == "Blacksmithing" and A:button("menu: Show Its Crafters") ~= nil and A:button("menu: Only Blacksmithing") ~= nil, "a profession's menu : show its crafters, only it")
	A:click("menu: Show Its Crafters")
	check(Kit.MenuOpen() == nil and Row("Brann Oakheart") ~= nil, "a line of the menu does its thing, and the menu closes")
	-- a crafter
	Row("Brann Oakheart"):Click("RightButton")
	check(Kit.MenuOpen() == "Brann Oakheart" and A:button("menu: What They Make") ~= nil and A:button("menu: Whisper") ~= nil and A:button("menu: Invite to Group") ~= nil
		and A:button("menu: Ask Them for Something") ~= nil, "a crafter's menu : what they make, whisper (their own button), invite, ask")
	A:click("menu: What They Make")
	check(A:sees("What Brann Oakheart makes"), "which leads to their list")
	-- a recipe
	Row("Copper Chain Pants"):Click("RightButton")
	check(Kit.MenuOpen() == "Copper Chain Pants" and A:button("menu: Request") ~= nil and A:button("menu: Request from Brann Oakheart") ~= nil
		and A:button("menu: Search for Copper Chain Pants") ~= nil, "a recipe's menu : its buttons, a request to each crafter by name, a search")
	A:click("menu: Request from Brann Oakheart")
	check(A.ns.Hub.Current() == "requests" and A:box("request-target"):GetText() == "Brann Oakheart" and A:box("request-item"):GetText() == "Copper Chain Pants", "a request to that crafter, filled in")
	-- a click elsewhere, or Escape, closes a menu
	A:slash("/dw crafters")
	A:click("Back")
	Row("Blacksmithing"):Click("RightButton")
	A.over = nil
	A:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	check(Kit.MenuOpen() == nil, "a click anywhere else closes the menu")
	-- the sidebar and the tabs : where to go
	local nav
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget.dwLabel._text == "Crafting & Bank" then nav = widget end
	end
	nav:Click("RightButton")
	check(Kit.MenuOpen() == "Crafting & Bank" and A:button("menu: Crafters") ~= nil and A:button("menu: Plan") ~= nil and A:button("menu: Coverage") ~= nil, "a section's menu lists its pages")
	A:click("menu: Plan")
	check(A.ns.Hub.Current() == "plan", "and goes to the one picked")
	local tab
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "dwLook") == "nav" and sim.visible(widget) and widget.dwLabel._text == "Coverage" then tab = widget end
	end
	tab:Click("RightButton")
	check(Kit.MenuOpen() == "Crafting & Bank" and A.ns.Hub.Current() == "plan", "a tab's right click lists the section's pages too, and goes nowhere by itself")
	A:click("menu: Coverage")
	check(A.ns.Hub.Current() == "coverage", "(to Coverage)")
	-- the window : every section
	local hub = A.env.DawnwatchHub
	hub._scripts.OnMouseUp(hub, "RightButton")
	check(Kit.MenuOpen() == "Go to" and A:button("menu: Home") ~= nil and A:button("menu: Settings") ~= nil and A:button("menu: Crafting Requests") ~= nil, "the window's menu : every section, and the pages of the one on screen")
	A:click("menu: Settings")
	check(A.ns.Hub.Current() == "settings", "(to Settings)")
	-- the roster : a member
	A:slash("/dw roster")
	sim.advance(2)
	Row("Brann Oakheart"):Click("RightButton")
	check(Kit.MenuOpen() == "Brann Oakheart" and A:button("menu: Show Their Card") ~= nil and A:button("menu: Their Recipes") ~= nil, "a member's menu on the roster")
	A:click("menu: Their Recipes")
	check(A.ns.Hub.Current() == "artisans" and A:sees("What Brann Oakheart makes"), "which opens what they make")
	-- a line with nothing of its own to offer : where to go from here
	A:click("Back")
	Row("PROFESSIONS"):Click("RightButton")
	check(Kit.MenuOpen() == "Crafting & Bank", "a heading offers the section's pages")
	A.ns.Kit.CloseMenu()
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error")
end)
