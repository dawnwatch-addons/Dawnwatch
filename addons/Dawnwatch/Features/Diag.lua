-- Dawnwatch: /dw diag. What this client has and allows, asked on the spot, so that nothing the addon depends
-- on is taken on trust. The report is printed, and kept in DawnwatchDB.diag so that it can be read from the
-- saved file after a /reload (docs\dawnwatch.md says what each line should read).
local ADDON, ns = ...

local Config, U, Compat, Geo, Store, Comms = ns.Config, ns.Util, ns.Compat, ns.Geo, ns.Store, ns.Comms

local Diag = ns.Part("Diag")

local function YesNo(value)
	return value and "yes" or "no"
end

local function Has(path)
	local value = _G
	for part in path:gmatch("[^%.]+") do
		if type(value) ~= "table" then return false end
		value = value[part]
	end
	return value ~= nil
end

local function Counts(map)
	local parts = {}
	for key, count in pairs(map) do parts[#parts + 1] = key .. " " .. count end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, ", ") or "none"
end

function Diag.Lines()
	local lines = {}
	local function Add(label, text) lines[#lines + 1] = label .. ": " .. tostring(text) end

	local version, build, interface = Compat.Build()
	Add("Dawnwatch", ns.VERSION .. ", protocol " .. ns.Protocol.VERSION)
	Add("Client", string.format("%s build %s, interface %d, project %s", version, build, interface, tostring(WOW_PROJECT_ID)))
	Add("Secret values on this client", YesNo(type(issecretvalue) == "function"))

	local client, second = Compat.Try(UnitName, "player")
	client, second = Compat.Plain(client), Compat.Plain(second)
	Add("You", tostring(ns.Me()) .. (client and client ~= ns.Me() and (" (the client says \"" .. tostring(client) .. "\""
		.. (type(second) == "string" and second ~= "" and (" and \"" .. second .. "\"") or "") .. ")") or ""))
	-- what the windows are made of : the game's own parts, and any the client refused
	local refused = {}
	for template in pairs(ns.Kit.missing) do refused[#refused + 1] = template end
	table.sort(refused)
	local ground = ns.Kit.paper == nil and "" or (ns.Kit.paper and ", pages on parchment" or ", dark stone")
	Add("Windows", (ns.Kit.built and ("the game's own parts" .. ground) or "none built yet this session")
		.. (#refused > 0 and ("; this client refused: " .. table.concat(refused, ", ")) or ""))
	Add("Band", ns.Hub.BannerState())
	if ns.Christmas then Add(ns.Christmas.Title(), ns.Christmas.Describe()) end
	Add("Chat lines", ns.Chatbox.Describe())
	Add("Notices", ns.Notices.Describe())
	if ns.Guide then Add("Guide", ns.Guide.Describe()) end
	if ns.Consumables then Add("Consumables", ns.Consumables.Describe()) end
	if ns.Upgrades then Add("My Gear", ns.Upgrades.Describe()) end
	if ns.Alts then Add("Alts", ns.Alts.Describe()) end
	if ns.Speedrun then Add("Speedruns", ns.Speedrun.Describe()) end
	if ns.KosBoard then Add("Kill-on-sight board", ns.KosBoard.Describe()) end
	if ns.Paths then Add("Paths", ns.Paths.Describe() .. (ns.GameButton and ("; the game's button: " .. (ns.GameButton.Secure() and "made" or (ns.GameButton.Frame() and "missing" or "not made yet"))) or "")) end
	if ns.Invites then Add("Invites", ns.Invites.Describe() .. (ns.InviteDialog and ("; the Add a Member window: " .. (ns.InviteDialog.Frame() and "made" or "not made yet") .. " (the /ginvite line to send)") or "")) end
	if ns.GameButton and ns.GameButton.Describe then Add("The game's buttons", ns.GameButton.Describe()) end
	local chosen, shown, wide, tall, screenWide, screenTall = ns.Hub.Fit()
	Add("Window size", math.floor(wide) .. " x " .. math.floor(tall) .. " at " .. math.floor(shown * 100 + 0.5) .. "%" .. (shown < chosen - 0.001 and (" (" .. math.floor(chosen * 100 + 0.5) .. "% chosen: the screen has no room)") or "")
		.. "; screen " .. (screenWide and (math.floor(screenWide) .. " x " .. math.floor(screenTall)) or "not known") .. "; text size " .. (ns.Kit.textDelta >= 0 and "+" or "") .. ns.Kit.textDelta)
	Add("Guild", ns.Guild() or "none: guild features are off")

	Add("Message prefix", (Comms.registered and "registered" or "REFUSED") .. " (answer " .. tostring(Comms.registerResult) .. ")")
	Add("Messages held by the game now", YesNo(Compat.MessagingHeld()) .. (Compat.InCombat() and " (in combat)" or " (out of combat)"))
	local chatAllowed = Compat.ChatLinesAllowed()
	Add("Chat lines from addons on this realm", chatAllowed == nil and "the client does not say" or (chatAllowed and "allowed" or "restricted (this does not touch Dawnwatch's own messages)"))
	local stats = Comms.stats
	Add("Messages", string.format("sent %d, received %d, taken %d, waiting %d", stats.sent, stats.received, stats.handled, Comms.Waiting()))
	Add("Messages dropped", Counts(stats.dropped))
	Add("Last proof a guildmate heard you", Comms.reach and (U.Since(ns.Now() - Comms.reach.at) .. " (" .. Comms.reach.by .. ")") or "none yet this session")
	Add("Events this client refused", Counts((function()
		local out = {}
		for event in pairs(ns.refusedEvents) do out[event] = 1 end
		return out
	end)()))

	Add("Combat log", "never asked for (closed to addons on this client)")
	Add("Death recap for addons", Has("C_DeathRecap.GetRecapEvents") and (ns.Watch.LastDeath() and (ns.Watch.LastDeath().recap and "readable at the last death" or "not readable at the last death") or "present, no death yet") or "absent")

	local here, why = Geo.Here()
	Add("Your position", here and Geo.Describe(here, true) .. " (map " .. here.map .. ")" or ("none (" .. tostring(why) .. ")"))
	if here then
		Add("Game waypoint on this map", YesNo(Geo.CanWaypoint(here.map)))
		local conversion = Geo.CheckConversion()
		if conversion and conversion.ok then
			Add("Distance in yards", string.format("verified (%.1f yards off your own position, map %.0f yards wide)", conversion.off or 0, conversion.width or 0))
		else
			Add("Distance in yards", "UNVERIFIED: " .. tostring(conversion and conversion.why or "not checked"))
		end
	end
	Add("World map for Dawnwatch pins", YesNo(WorldMapFrame ~= nil and WorldMapFrame.GetCanvas ~= nil) .. ", pins on it now " .. U.Count(ns.Pins.shown))
	Add("Map-pin chat links", YesNo(Has("C_Map.GetUserWaypointHyperlink")))
	Add("Whisper drafts", (Has("ChatFrameUtil.OpenChat") or Has("ChatFrame_OpenChat")) and "chat box can be opened" or "NO way to open the chat box")

	Add("Profession book", string.format("interface %s, full list %s, filtered list %s", YesNo(Has("C_TradeSkillUI.GetRecipeInfo")),
		YesNo(Has("C_TradeSkillUI.GetAllRecipeIDs")), YesNo(Has("C_TradeSkillUI.GetFilteredRecipeIDs"))))
	local scan = ns.Artisans.lastScan
	if scan then
		Add("Last profession read", scan.problem and ("nothing read: " .. scan.problem)
			or string.format("%s: %d found (%s list), %d new, %d kept in all, %d listed as not learned", scan.name or "?", scan.found or 0, scan.source or "?",
				scan.added or 0, scan.total or 0, scan.unlearned or 0))
	else
		Add("Last profession read", "none this session (open a profession book)")
	end
	local recipes, crafters = ns.Artisans.Totals()
	Add("Guild recipes known here", recipes .. " from " .. crafters .. " crafters")

	local total, online = ns.Roster.Counts()
	Add("Guild roster", total .. " members, " .. online .. " online, " .. ns.Roster.SharedCount() .. " sharing a location now")
	local open, closed = 0, 0
	for _, call in ipairs(ns.Rally.List()) do
		if ns.Rally.State(call) == "open" then open = open + 1 else closed = closed + 1 end
	end
	Add("Rally calls", open .. " open, " .. closed .. " closed; refused: " .. Counts(ns.Rally.rejected))
	Add("Guild rank", string.format("yours is position %s (%s); officers are %s", tostring(ns.Officers.RankOf(ns.Me()) or "not given"),
		ns.Officers.Am() and "an officer" or "not an officer", ns.Officers.Describe()))
	Add("Guild chat", string.format("say function %s, may speak %s, %d lines kept", YesNo(Has("C_ChatInfo.SendChatMessage")),
		YesNo(ns.Compat.CanSpeakInGuild()), #ns.Chat.Lines()))
	local sentences, log = ns.News.Sentences(), ns.Compat.GuildLog()
	Add("Guild news", string.format("%d pieces kept; the game's sentences found: %s; guild log %s", #ns.News.List(),
		#sentences > 0 and table.concat(sentences, ", ") or "none", log and (#log .. " entries") or "not on this client"))
	Add("Other addons", ns.Bridges.Describe())
	-- 0.19.0 : recruiting, welcoming, keys (each in a file of its own : missing until the game is restarted)
	if ns.Posting then Add("Channels", ns.Posting.Describe()) end
	if ns.Prospects then Add("Potential members", ns.Prospects.Describe()) end
	if ns.Welcome then Add("Welcome", (Store.Setting("welcomeOffer") and "a Welcome link when someone joins" or "off") .. "; the line: " .. ns.Welcome.Line("Newcomer")) end
	if ns.Keys then Add("Keys", ns.Keys.Describe()) end
	Add("Loot history", ns.LootLog and ns.LootLog.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Loot and rolls", ns.Drops and ns.Drops.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Loot traded", ns.Trades and ns.Trades.Describe() or "NOT LOADED: the game must be restarted after the update")
	local read = ns.Bank.lastRead
	Add("Guild bank", string.format("functions %s; %s", YesNo(Has("GetGuildBankItemLink") and Has("QueryGuildBankTab") and Has("GetNumGuildBankTabs")),
		read and (read.problem and ("nothing read: " .. read.problem) or (read.tabs .. " tabs read at the last visit, " .. read.changed .. " changed"))
		or "not opened this session (open the guild bank at a vault)"))
	local held, newest = ns.Bank.Held()
	Add("Guild bank held here", held == 0 and "nothing yet (it comes from a guildmate holding it, after you log in or open the Vault page)"
		or (held .. (held == 1 and " tab" or " tabs") .. ", the newest read " .. U.Since(ns.Now() - newest)))
	Add("Camp cast recognised", ns.Camps.castSeen and (tostring(ns.Camps.castSeen.name) .. " (spell " .. ns.Camps.castSeen.spell .. ")") or "not seen this session")
	-- every cast of the player's with "camp" or "tent" in its name, known here or not : the numbers to put in Config.lua
	local casts = {}
	for _, cast in ipairs(ns.Camps.castLog) do casts[#casts + 1] = cast.name .. " " .. cast.spell .. (cast.known and "" or " (NOT taken for a camp)") end
	Add("Camp casts seen", #casts > 0 and table.concat(casts, ", ") or "none this session (light a campfire)")
	local sits = Compat.HasAura(Config.CAMP_SIT_AURAS)
	Add("Sitting by a campfire", (sits == nil and "the client will not say right now (no aura function, or auras are hidden: in a fight they are)" or YesNo(sits))
		.. (ns.Camps.satSeen and ("; the countdown was last seen " .. U.Since(ns.Now() - ns.Camps.satSeen)) or "; the countdown was never seen this session"))
	Add("Camp range", ns.Camps.RangeNote())
	local near = ns.Watch.Near()
	Add("Enemies in view", near.now .. " now, " .. near.count .. " at most lately" .. (near.aimed and (", " .. near.aimed.name .. " aiming at you") or ""))
	-- what the "killed twice" call rests on : whether anyone was known to be on the player when they last died
	local death = ns.Watch.LastDeath()
	Add("Last death", death and (U.Since(ns.Now() - death.at) .. ", " .. (tonumber(death.count) or 0) .. " enemies about, "
		.. (type(death.on) == "table" and #death.on or 0) .. " known to be on you" .. (death.by and ", killer named" or "") .. (death.paired and ", counted as one of two" or "")
		.. (death.pve and "; by creatures, counts towards nothing" or "") .. (death.safe and "; in a place where calls rest, counts towards none" or "")) or "none remembered")
	-- what the game's death recap gave for it, in numbers : this is what "killed twice" rests on
	local rc = death and death.rc
	Add("Death recap of it", rc and (rc.n .. " blows: " .. rc.players .. " by players (" .. rc.listed .. " on your Watch list), " .. rc.creatures .. " by creatures, " .. rc.pets .. " by pets, "
		.. rc.hidden .. " hidden; killing blow by " .. tostring(rc.kb) .. "; the game says what a source is: " .. YesNo(rc.kinds == true) .. "; longest name " .. rc.words .. " word(s)"
		.. (rc.age and ("; newest blow " .. rc.age .. " s before the reading") or "")) or (death and "not readable, or the death is from before 0.10.2" or "no death remembered"))
	-- the watch for hostile players, and the last sound asked of the game
	if ns.Spy and ns.Sounds then
	local spy = ns.Spy.session
	local ownList, theirs = #ns.Spy.KosList(), #ns.Spy.GuildKos()
	Add("Watch for enemies", (Store.Setting("spy") and "on" or "off") .. ": " .. spy.contacts .. " announced or passed over this session, " .. spy.wins .. " fights won, "
		.. spy.told .. " sightings told, " .. spy.heard .. " heard; kill on sight: " .. ownList .. " of yours, " .. theirs .. " of guildmates', " .. #ns.Spy.AllKosGuilds() .. " whole guilds; guild known of " .. ns.Spy.GuildsKnown() .. " enemies on your Watch list"
		.. (ns.Spy.Snoozed() and "; quiet for a while" or ""))
	Add("Avoid list", ns.Avoid and ns.Avoid.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Lockpicking", ns.Artisans.LockLine())
	Add("Achievements", ns.Achievements and ns.Achievements.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Attunements", ns.Attunements and ns.Attunements.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Gear", ns.Gear and ns.Gear.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Prices", ns.Prices and ns.Prices.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Wishlist", ns.Wishlist and ns.Wishlist.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Recruits", ns.Recruits and ns.Recruits.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Activity", ns.Activity and ns.Activity.Describe() or "NOT LOADED: the game must be restarted after the update")
	Add("Versions", ns.Versions and ns.Versions.Describe() or "NOT LOADED: the game must be restarted after the update")
	local place, kind = ns.Spy.Place()
	Add("This place", (place and (place .. " (" .. kind .. ")") or "nothing special") .. "; the game calls it " .. tostring(Compat.ZoneKind()) .. " and names it " .. (table.concat(Compat.PlaceNames(), " / "))
		.. "; the watch " .. (ns.Spy.OffHere() and "rests" or "is awake") .. " here, calls by themselves " .. (ns.Spy.CallsOffHere() and "rest" or "go out"))
	local last = ns.Sounds.last
	Add("Sounds", (Store.Setting("sound") and "on" or "off") .. ", played as " .. tostring(Store.Setting("soundChannel"))
		.. (last and ("; last asked for: " .. tostring(last.key) .. ", " .. (last.played and "the game played it" or "THE GAME PLAYED NOTHING")) or "; none asked for yet")
		.. (C_VoiceChat and type(C_VoiceChat.SpeakText) == "function" and "; the game's voice is there" or "; no voice on this client"))
	else
		Add("Watch for enemies", "NOT LOADED: Dawnwatch was updated while the game ran. Close the game and start it again (/reload is not enough).")
	end
	local bags, all = Compat.ItemCount(6948)
	Add("Bag counts", bags and ("readable (a hearthstone: " .. bags .. " in bags, " .. tostring(all) .. " with the bank)") or "NOT readable: the plan cannot count what you have")
	local now = ns.Plan.Needs()
	Add("Plan", now.crafts .. " recipes, " .. #now.list .. " materials, " .. now.missing .. " still short")
	return lines
end

function Diag.Run(quiet)
	local lines = Diag.Lines()
	Store.db.diag = { at = ns.Now(), version = ns.VERSION, lines = lines }
	if not quiet then
		ns.Print("self-check (also saved; /reload writes it to disk):")
		for _, line in ipairs(lines) do ns.Print("  " .. line) end
	end
	-- the one thing that cannot be read off : does a guildmate hear this client ?
	if ns.Guild() then
		local asked = ns.Uptime()
		Comms.Ping()
		ns.After(12, function()
			local heard = Comms.reach and ns.Now() - Comms.reach.at <= 14
			local line = "Reach check: " .. (heard and ("answered by " .. Comms.reach.by .. " after " .. string.format("%.1f", ns.Uptime() - asked) .. " s or less")
				or "no guildmate with Dawnwatch answered within 12 s (nobody else online with it, or messages are not getting through)")
			if Store.db.diag and Store.db.diag.lines then table.insert(Store.db.diag.lines, line) end
			if not quiet then ns.Print("  " .. line) end
		end)
	end
	return lines
end
