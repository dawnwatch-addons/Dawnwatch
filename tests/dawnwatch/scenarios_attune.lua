-- Scenarios for 0.18.1 : every guildmate's attunements, told by their own Dawnwatch (with Attune), or worked out
-- from the quests they have done (without it). Joined to scenarios.lua by run.py. The steps and words below are
-- shaped like Attune's own (Attune_Data.steps, AttuneLang), made up for the test.

local function AttuneWith(client, toons)
	client.env.AttuneLang = { RAIDS = "Raids", KEYS = "Keys", DUNGEONS = "Dungeons", MISC = "Misc",
		Q1_7848 = "Attunement to the Core", I_18412 = "Core Fragment", Q1_4182 = "Dragonkin Menace", Q1_4183 = "The True Masters",
		N1_9999 = "Lord of the Spire", Q1_6502 = "Drakefire Amulet" }
	client.env.Attune_Data = {
		attunes = {
			{ ID = "520", NAME = "Molten Core", SHORT = "MC", GROUP = "Raids", FACTION = "Both", ICON = "Interface\\Icons\\spell_fire_lavaspawn" },
			{ ID = "530", NAME = "Onyxia's Lair", SHORT = "Ony", GROUP = "Raids", FACTION = "Alliance", ICON = "Interface\\Icons\\inv_misc_head_dragon_01" },
		},
		steps = {
			{ ID_ATTUNE = "520", ID = "10", TYPE = "Level", STEP = "Reach level 55", LOCATION = "", ID_WOWHEAD = "55", STAGE = "1" },
			{ ID_ATTUNE = "520", ID = "20", TYPE = "Pick Up", STEP = "", LOCATION = "Blackrock Mountain", ID_WOWHEAD = "7848", STAGE = "2" },
			{ ID_ATTUNE = "520", ID = "25", TYPE = "Spacer", STEP = "", LOCATION = "", ID_WOWHEAD = "0", STAGE = "2" },
			{ ID_ATTUNE = "520", ID = "30", TYPE = "Item", STEP = "", LOCATION = "Blackrock Depths", ID_WOWHEAD = "18412", STAGE = "3" },
			{ ID_ATTUNE = "520", ID = "40", TYPE = "Turn In", STEP = "", LOCATION = "Blackrock Mountain", ID_WOWHEAD = "7848", STAGE = "4" },
			{ ID_ATTUNE = "520", ID = "50", TYPE = "End", STEP = "Attuned", LOCATION = "", ID_WOWHEAD = "0", STAGE = "5" },
			{ ID_ATTUNE = "530", ID = "10", TYPE = "Level", STEP = "Reach level 50", LOCATION = "", ID_WOWHEAD = "50", STAGE = "1" },
			{ ID_ATTUNE = "530", ID = "20", TYPE = "Quest", STEP = "", LOCATION = "Burning Steppes", ID_WOWHEAD = "4182", STAGE = "2" },
			{ ID_ATTUNE = "530", ID = "30", TYPE = "Quest", STEP = "", LOCATION = "Stormwind", ID_WOWHEAD = "4183", STAGE = "3" },
			{ ID_ATTUNE = "530", ID = "35", TYPE = "Quest", STEP = "", LOCATION = "Stormwind", ID_WOWHEAD = "4184", STAGE = "3", FOLLOW = "30" },
			{ ID_ATTUNE = "530", ID = "40", TYPE = "Kill", STEP = "", LOCATION = "Upper Blackrock Spire", ID_WOWHEAD = "9999", STAGE = "4" },
			{ ID_ATTUNE = "530", ID = "50", TYPE = "Turn In", STEP = "", LOCATION = "Dustwallow Marsh", ID_WOWHEAD = "6502", STAGE = "5" },
			{ ID_ATTUNE = "530", ID = "60", TYPE = "End", STEP = "Attuned", LOCATION = "", ID_WOWHEAD = "0", STAGE = "6" },
		},
	}
	client.env.Attune_DB = { toons = toons }
end

local function Quests(client, done)
	client.env.C_QuestLog = client.env.C_QuestLog or {}
	client.env.C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
end

scenario("attune: without Attune on this computer, the guild's attunements still show, as guildmates with Attune told them", function(sim, check)
	local A, B, C = Guild(sim, 3)
	local me = A.ns.Me()
	AttuneWith(A, { [me] = { name = me, guild = GUILD, owner = 1, attuned = { ["520"] = 100, ["530"] = 50 }, next = { ["530-40"] = 1 }, survey = 5 } })
	-- C has no Attune at all
	C:slash("/dw attunements")
	check(C:sees("Attune is not installed here, and no guildmate has told their attunements yet."), "nothing told yet : the page says what it needs")
	A.ns.Attunements.TellSoon(1)
	sim.advance(15)
	local list = C.ns.Attunements.List()
	check(#list == 2 and not C.ns.Attunements.FromAttune(), "the attunements, named by a guildmate who has Attune", #list)
	local seen = C.ns.Attunements.Of(me)
	check(seen and seen.how == "dawnwatch" and seen.pct["520"] == 100 and seen.pct["530"] == 50 and seen.next["530"] == 40, "A's progress, and A's next step by number")
	check(C.ns.Attunements.NextText(me, "530") == "Kill Lord of the Spire (Upper Blackrock Spire)", "and A's next step, in the words A's Attune gave", C.ns.Attunements.NextText(me, "530"))
	C:slash("/dw attunements")
	check(C:sees("Molten Core") and C:sees("Onyxia's Lair") and C:sees("Without Attune here: what 1 guildmates with Attune told."), "the page lists them, and says where they come from")
	C:click("By attunement  v")
	C:click("By member")
	C:click("By member  v")
	C:click("Table")
	check(C:sees("ok") and C:sees("50%"), "the table too")
	check(#A.errors + #B.errors + #C.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1])
end)

scenario("attune: every guildmate's attunements, from their own Dawnwatch or their quests, by member and in a table", function(sim, check)
	local A, B, C, D = Guild(sim, 4)
	local me, brann = A.ns.Me(), B.ns.Me()
	-- A runs Attune : Molten Core done, Onyxia half way, the dragon to kill next
	AttuneWith(A, { [me] = { name = me, guild = GUILD, owner = 1, attuned = { ["520"] = 100, ["530"] = 50 }, next = { ["530-40"] = 1 }, survey = 5 } })
	-- B runs Attune, which knows nobody but B
	AttuneWith(B, { [brann] = { name = brann, guild = GUILD, owner = 1, attuned = { ["520"] = 40 }, next = { ["520-30"] = 1 } } })
	-- C and D run Dawnwatch without Attune : C turned in Attunement to the Core
	Quests(C, { [7848] = true })
	Quests(D, {})
	check(B.ns.Attunements.Of(me) == nil, "before : B's Attune knows nothing of A")
	A.ns.Attunements.TellSoon(1)
	B.ns.Attunements.TellSoon(1)
	sim.advance(10)
	local seen = B.ns.Attunements.Of(me)
	check(seen and seen.how == "dawnwatch" and seen.pct["520"] == 100 and seen.pct["530"] == 50, "A's own Dawnwatch told the guild what A's Attune knows")
	check(B.ns.Attunements.NextText(me, "530") == "Kill Lord of the Spire (Upper Blackrock Spire)", "with the next step, in Attune's own words", B.ns.Attunements.NextText(me, "530"))
	check(A.ns.Attunements.NextText(brann, "520") == "Get Core Fragment (Blackrock Depths)", "and the other way round", A.ns.Attunements.NextText(brann, "520"))
	-- B looks : the guild is asked, and those without Attune answer with their quests
	B:slash("/dw attunements")
	sim.advance(15)
	local mira = B.ns.Attunements.Of("Mira Vale")
	check(mira and mira.how == "quests" and mira.pct["520"] == 100, "Mira's Molten Core from her quests : the chain turned in, attuned", mira and mira.pct["520"])
	local tolen = B.ns.Attunements.Of("Tolen Ash")
	check(tolen and tolen.how == "quests" and (tolen.pct["520"] or 0) < 100 and tolen.next["520"] ~= nil, "Tolen known too, not attuned, with a next step")
	check(A.ns.Attunements.Of("Mira Vale") ~= nil, "everyone who heard the answers knows them, not only who asked")
	local sentAB = 0
	for _, message in ipairs(A.sent) do if message.text:find("^1%^AB%^") then sentAB = sentAB + 1 end end
	check(sentAB == 0, "a player whose own Attune knows them tells that, not their quests")
	local mc = B.ns.Attunements.Coverage("520")
	check(#mc.done == 2 and mc.known == 4 and mc.going[1] and mc.going[1].name == brann, "Molten Core : two attuned of four known, Brann on the way", #mc.done .. " " .. mc.known)
	check(B:sees("2/4") and B:sees("Known for 4 of 4"), "the page says so")
	-- by member : the one picked, attunement by attunement, with the next step
	B:click("By attunement  v")
	B:click("By member")
	local row
	for _, widget in ipairs(B.widgets) do
		if widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item") and widget.item.member and widget.item.member.name == me then row = widget end
	end
	row:Click()
	check(B:sees("Known from their own Dawnwatch and Attune") and B:sees("Ony 50%: Kill Lord of the Spire (Upper Blackrock Spire)"), "a member's card : where it is known from, and the next steps")
	-- the table : everyone against every attunement
	B:click("By member  v")
	B:click("Table")
	check(B:sees("MC") and B:sees("Ony") and B:sees("ok") and B:sees("50%"), "the table shows who is where")
	B:click("Everyone  v")
	B:click("Only those known")
	check(B.ns.Hub.Current() == "attunements", "narrowed to those known")
	-- sharing off : nothing told any more ; without Attune, no quests answered
	B:click("Share mine")
	check(B.ns.Store.Setting("shareAttune") == false, "the page's switch is the setting")
	B:click("Share mine")
	A.ns.Store.Set("shareAttune", false)
	local before = #A.sent
	A.ns.Attunements.TellSoon(1)
	sim.advance(5)
	local told = 0
	for index = before + 1, #A.sent do if A.sent[index].text:find("^1%^AU%^") then told = told + 1 end end
	check(told == 0, "sharing off : A's attunements are not told")
	A.ns.Store.Set("shareAttune", true)
	C.ns.Store.Set("shareAttune", false)
	sim.jump(601) -- (past the ten minutes a list is answered once in)
	before = #C.sent
	local beforeD = #D.sent
	B.ns.Attunements.Ask(true)
	sim.advance(15)
	local answered, answeredD = 0, 0
	for index = before + 1, #C.sent do if C.sent[index].text:find("^1%^AB%^") then answered = answered + 1 end end
	for index = beforeD + 1, #D.sent do if D.sent[index].text:find("^1%^AB%^") then answeredD = answeredD + 1 end end
	check(answered == 0 and answeredD == 1, "without Attune and with sharing off, no quests answered (a guildmate who shares answers again)", answered .. " / " .. answeredD)
	B:slash("/dw diag")
	check(B:said("guildmates known: 4 (1 from their Dawnwatch, 0 from Attune's survey, 2 from quests)"), "the self-check says where it is known from")
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1] or D.errors[1])
end)

scenario("attune: one look works each member out once : Attune's lists read once, progress kept for the moment and worked out again when it changes", function(sim, check)
	-- 0.29.1 : the page asked for every member on every row, and Attune's list was read again each time (half a
	-- second a look with a guild of 140, 17 of them known from their quests)
	local A, B, C, D = Guild(sim, 4)
	local me = A.ns.Me()
	AttuneWith(A, { [me] = { name = me, guild = GUILD, owner = 1, attuned = { ["520"] = 100 }, next = {}, survey = 5 } })
	Quests(C, { [7848] = true })
	Quests(D, {})
	A:slash("/dw attunements")
	sim.advance(15)
	local Bridges, Att = A.ns.Bridges, A.ns.Attunements
	check(#Bridges.AttuneList() == 2 and Bridges.AttuneList() == Bridges.AttuneList() and Bridges.AttuneSteps() == Bridges.AttuneSteps(), "Attune's list and steps are read once, not at every call")
	local tolen = Att.Of("Tolen Ash")
	check(tolen and tolen.how == "quests" and Att.Of("Tolen Ash") == tolen, "a member's progress is worked out once for the moment")
	-- a new level read from the roster at the same moment counts at once (Molten Core's level step), the window
	-- closed too (the open page draws again on a roster read, and that starts afresh by itself)
	A.ns.Hub.Close()
	tolen = Att.Of("Tolen Ash")
	local before = tolen and tolen.pct["520"] or -1
	D.level = 60
	A.ns.Roster.Refresh()
	local after = Att.Of("Tolen Ash")
	check(after and after ~= tolen and after.pct["520"] > before, "a new roster read works it out again : the level step counts now", before .. " -> " .. tostring(after and after.pct["520"]))
	sim.advance(2)
	check(Att.Of("Tolen Ash") ~= after, "and a moment later it is worked out again")
	-- Attune's tables replaced : read again
	local data = A.env.Attune_Data
	A.env.Attune_Data = { attunes = { data.attunes[1], data.attunes[2], { ID = "540", NAME = "Blackwing Lair", SHORT = "BWL", GROUP = "Raids", FACTION = "Both" } }, steps = data.steps }
	check(#Bridges.AttuneList() == 3 and Bridges.AttuneSteps() == Bridges.AttuneSteps(), "Attune's tables replaced : its list is read again", #Bridges.AttuneList())
	A:slash("/dw attunements")
	check(A:sees("Blackwing Lair"), "and the page shows it")
	A.env.Attune_Data = { attunes = data.attunes, steps = { data.steps[1], data.steps[2] } }
	check(#(Att.Steps("520")) == 2, "the steps too", #(Att.Steps("520")))
	check(#A.errors + #B.errors + #C.errors + #D.errors == 0, "none of it raised an error", A.errors[1] or B.errors[1] or C.errors[1] or D.errors[1])
end)
