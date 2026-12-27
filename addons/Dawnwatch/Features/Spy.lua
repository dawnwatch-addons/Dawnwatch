-- Dawnwatch: the watch for hostile players near the player, and what is made of it : how dangerous each one
-- is, who is on a kill-on-sight list, a sound and a line when one comes near, fights won and lost, and what
-- the group and the guild see.
--
-- Asked for on 2026-11-22 : "take all of the features from truespy", with more say over the sounds. The addon
-- TrueSpy was read for what it does ; none of its code or wording is here.
--
-- What this client allows (docs\FINDINGS.md), and so what this can be :
--   * the combat log is closed to addons. An enemy is known when they are the target, the focus, under the
--     mouse, or have a nameplate in view ; nothing is known of a stealthed player, of a spell an enemy casts,
--     or of who struck whom. So there is no stealth alarm here, no enemy cooldowns, no crowd-control tracking
--     and no kill feed, whatever an addon of this kind shows on another client.
--   * a win is counted when a hostile player the player attacked lies dead as their target ; a loss when the
--     game's death recap gives them the killing blow (Features\Watch.lua).
--
-- What it keeps :
--   DawnwatchDB.kos      { [name] = { reason, at, class, id } }    the player's own kill-on-sight list (id : its
--                                                                    entry in the guild's shared list, if told)
--   DawnwatchDB.kosGuilds { [folded guild name] = { name, reason, at, id } }   whole guilds marked (0.48.0 ; the user,
--                                                                    2026-12-26 : "we need ability to add KOS to a whole guild")
--   DawnwatchDB.ignored  { [name] = true }                          never announced
--   the guild's "kosguild" ledger                                   guildmates' marks on whole guilds
--   the guild's "kos" ledger                                        guildmates' entries, each its writer's own
-- Wins sit beside the losses in the watch list's entries (Features\Watch.lua : `wins`, `deaths`).
--
-- What goes out, and what does not : a sighting goes to the group and the guild over Dawnwatch's own channel
-- (a switch), never into chat. A line in party or guild chat for a kill-on-sight sighting is its own switch,
-- off as installed, because it is a chat line nobody clicked for.
local ADDON, ns = ...

local Config, U, Store, Compat, Geo, P, Comms = ns.Config, ns.Util, ns.Store, ns.Compat, ns.Geo, ns.Protocol, ns.Comms

local Spy = ns.Part("Spy")

local kos, ignored = {}, {}
local kosGuilds = {}      -- folded guild name -> { name, reason, at, id } : whole guilds the player marked (0.48.0)
local alertedKos = {}     -- name -> true : they were on a list when last announced
local alerted = {}        -- name -> game time they were last announced
local told = {}           -- name -> game time they were last told to group or guild
local heard = {}          -- name -> what someone else saw : { name, class, level, kos, by, source, at, map, x, y }
local won = {}            -- name -> game time of the last win counted against them
local toldAt = -1000
local snoozeTill = 0
Spy.session = { contacts = 0, wins = 0, told = 0, heard = 0 }

-- A sighting, as it travels : who, what they are, where the one who saw them stood.
P.Define("W", {
	{ "name", P.Text(28), P.REQUIRED }, { "class", P.Class }, { "level", P.Int(0, 99) }, { "kos", P.Flag },
	{ "map", P.Int(1, 999999), P.REQUIRED }, { "x", P.Coord, P.REQUIRED }, { "y", P.Coord, P.REQUIRED },
	{ "guild", P.Text(40) },   -- (0.48.0) last : an older Dawnwatch does not look for it
})

-- The guild's shared kill-on-sight entries : each is its writer's own (Features\Ledger.lua).
local book = ns.Ledger.New({
	name = "kos", kind = "KS", scope = "S",
	fields = { { "name", P.Text(28), P.REQUIRED }, { "reason", P.Text(Config.KOS_REASON) }, { "class", P.Class } },
	closed = { "X" },
	life = 30 * 24 * 3600, keep = 3600, maxOwn = Config.KOS_SHARED,
})
Spy.book = book

-- (0.48.0) Whole guilds. A ledger of its own : an older Dawnwatch would take a guild in the other one for a player.
local guildBook = ns.Ledger.New({
	name = "kosguild", kind = "KG", scope = "S",
	fields = { { "name", P.Text(40), P.REQUIRED }, { "reason", P.Text(Config.KOS_REASON) } },
	closed = { "X" },
	life = Config.KOS_GUILD_LIFE, keep = 3600, maxOwn = Config.KOS_GUILDS,
})
Spy.guildBook = guildBook

------------------------------------------------------------------------------------------------------------
-- Kill on sight

-- Is that name on a kill-on-sight list ? true, the reason, and whose list : "you", a guildmate's name, or
-- "TrueSpy" (that addon's own list, when it is installed and the player lets Dawnwatch read it). Someone marked only
-- through their guild (0.48.0) : whose is "your guild mark" or the guildmate's name, and the guild comes fourth. So
-- "you" always means the name itself is on the player's list. `guild` : theirs, when the caller knows it.
function Spy.IsKos(name, guild)
	if type(name) ~= "string" then return false end
	local own = kos[name]
	if own then return true, own.reason or "", "you" end
	if Store.Setting("kosGuild") and ns.Guild() then
		for _, record in ipairs(book:List()) do
			if record.name == name and not book:IsMine(record) and book:IsOpen(record) then return true, record.reason or "", record.owner end
		end
	end
	local spy = ns.Bridges.SpyRecord(name)
	if spy and spy.kos then return true, spy.reason or "", "TrueSpy" end
	guild = guild or Spy.GuildOf(name)
	local mark = guild and Spy.GuildMark(guild)
	if mark then return true, mark.reason, mark.mine and "your guild mark" or mark.by, mark.name end
	return false
end

-- "12 of 40" : of how many enemies on the Watch list the game gave a guild, for /dw diag (it is not known whether this
-- client always tells an enemy's).
function Spy.GuildsKnown()
	local known, all = 0, ns.Watch.List()
	for _, entry in ipairs(all) do if entry.guild then known = known + 1 end end
	return known .. " of " .. #all
end

-- The guild of an enemy, as last seen by the player or told by whoever saw them ; nil when not known.
function Spy.GuildOf(name)
	local entry = ns.Watch.Get(name)
	if entry and entry.guild then return entry.guild end
	return heard[name] and heard[name].guild or nil
end

-- The mark on a guild that counts here : { name, reason, by, mine } ; the player's own first. nil when there is none.
function Spy.GuildMark(guild)
	if type(guild) ~= "string" or guild == "" then return nil end
	local key = U.Fold(guild)
	local own = kosGuilds[key]
	if own then return { name = own.name, reason = own.reason or "", by = ns.Me(), mine = true } end
	if Store.Setting("kosGuild") and ns.Guild() then
		for _, record in ipairs(guildBook:List()) do
			if U.Fold(record.name) == key and not guildBook:IsMine(record) and guildBook:IsOpen(record) then
				return { name = record.name, reason = record.reason or "", by = record.owner }
			end
		end
	end
	return nil
end

-- Whose list that is, in words, from what Spy.IsKos gave : "", ", on Brann Oakheart's list", ", <Black Hand> is on your list".
function Spy.Whose(whose, guild)
	if guild then return ", <" .. guild .. "> is on " .. (whose == "your guild mark" and "your" or (whose .. "'s")) .. " list" end
	return whose ~= "you" and (", on " .. tostring(whose) .. "'s list") or ""
end

function Spy.KosList()
	local out = {}
	for name, entry in pairs(kos) do out[#out + 1] = { name = name, reason = entry.reason or "", at = entry.at or 0, class = entry.class, shared = entry.id ~= nil } end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	return out
end

-- Guildmates' entries, newest first : { name, reason, class, owner, at }.
function Spy.GuildKos()
	local out = {}
	if not ns.Guild() then return out end
	for _, record in ipairs(book:List()) do
		if not book:IsMine(record) and book:IsOpen(record) then
			out[#out + 1] = { name = record.name, reason = record.reason or "", class = record.class, owner = record.owner, at = record.created }
		end
	end
	return out
end

-- (0.46.0) Everyone on the guild's lists and the player's own, once each, the newest mark first : { name, class, reason,
-- at (the newest mark), mine, marks = { { by, reason, at }, ... } newest first }.
function Spy.AllKos()
	local byName, out = {}, {}
	local function Mark(name, class, by, reason, at)
		local entry = byName[name]
		if not entry then
			entry = { name = name, reason = "", at = 0, marks = {} }
			byName[name] = entry
			out[#out + 1] = entry
		end
		entry.class = entry.class or (U.CLASSES[class or ""] and class) or nil
		entry.marks[#entry.marks + 1] = { by = by, reason = reason or "", at = at or 0 }
	end
	for name, own in pairs(kos) do
		Mark(name, own.class, ns.Me(), own.reason, own.at)
		byName[name].mine = true
	end
	for _, record in ipairs(Spy.GuildKos()) do Mark(record.name, record.class, record.owner, record.reason, record.at) end
	for _, entry in ipairs(out) do
		table.sort(entry.marks, function(a, b)
			if a.at ~= b.at then return a.at > b.at end
			return tostring(a.by) < tostring(b.by)
		end)
		entry.at = entry.marks[1].at
		for _, one in ipairs(entry.marks) do
			if entry.reason == "" then entry.reason = one.reason end
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	return out
end

-- Every mark on this guild, the earliest first : { { by, at }, ... } (Features\KosBoard.lua counts kills by them).
function Spy.GuildMarks(guild)
	local out = {}
	if type(guild) ~= "string" or guild == "" then return out end
	local key = U.Fold(guild)
	if kosGuilds[key] then out[1] = { by = ns.Me(), at = kosGuilds[key].at or 0 } end
	if ns.Guild() then
		for _, record in ipairs(guildBook:List()) do
			if U.Fold(record.name) == key and not guildBook:IsMine(record) and guildBook:IsOpen(record) then out[#out + 1] = { by = record.owner, at = record.created or 0 } end
		end
	end
	return out
end

-- Every marked guild once, as Spy.AllKos has the players : { name, guild = true, reason, at, mine, marks, seen (how many
-- of them the player has seen) }.
function Spy.AllKosGuilds()
	local byKey, out = {}, {}
	local function Mark(name, by, reason, at, mine)
		local key = U.Fold(name)
		local entry = byKey[key]
		if not entry then
			entry = { name = name, guild = true, reason = "", at = 0, marks = {}, seen = 0 }
			byKey[key] = entry
			out[#out + 1] = entry
		end
		entry.mine = entry.mine or mine
		entry.marks[#entry.marks + 1] = { by = by, reason = reason or "", at = at or 0 }
	end
	for _, own in pairs(kosGuilds) do Mark(own.name, ns.Me(), own.reason, own.at, true) end
	if ns.Guild() then
		for _, record in ipairs(guildBook:List()) do
			if not guildBook:IsMine(record) and guildBook:IsOpen(record) then Mark(record.name, record.owner, record.reason, record.created) end
		end
	end
	for _, entry in ipairs(out) do
		table.sort(entry.marks, function(a, b)
			if a.at ~= b.at then return a.at > b.at end
			return tostring(a.by) < tostring(b.by)
		end)
		entry.at = entry.marks[1].at
		for _, one in ipairs(entry.marks) do
			if entry.reason == "" then entry.reason = one.reason end
		end
	end
	for _, enemy in ipairs(ns.Watch.List()) do
		local entry = enemy.guild and byKey[U.Fold(enemy.guild)]
		if entry then entry.seen = entry.seen + 1 end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	return out
end

-- Mark a whole guild, or give the mark a new reason. Returns true, or false and why.
function Spy.KosGuild(name, reason)
	name = U.Clean((tostring(name or ""):gsub("[<>]", "")), 40)
	if name == "" then return false, "Which guild?" end
	local key = U.Fold(name)
	if key == U.Fold(ns.Guild() or "") then return false, "That is your own guild." end
	local was = kosGuilds[key]
	if not was and U.Count(kosGuilds) >= Config.KOS_GUILDS then return false, "You have marked " .. Config.KOS_GUILDS .. " guilds already. Take one off first." end
	reason = U.Clean(reason or (was and was.reason) or "", Config.KOS_REASON)
	local entry = { name = was and was.name or name, reason = reason, at = was and was.at or ns.Now(), id = was and was.id or nil }
	kosGuilds[key] = entry
	if was and was.id and was.reason ~= reason then guildBook:Change(was.id, { name = entry.name, reason = reason }) end
	if not entry.id and Store.Setting("kosShare") and ns.Guild() then entry.id = (guildBook:Create({ name = entry.name, reason = reason })) end
	ns.Print("The guild <" .. entry.name .. "> is on your kill-on-sight list" .. (reason ~= "" and (": " .. reason) or "") .. ".")
	ns.Fire("KOS_CHANGED")
	return true
end

function Spy.UnkosGuild(name)
	local key = U.Fold(U.Clean((tostring(name or ""):gsub("[<>]", "")), 40))
	local entry = kosGuilds[key]
	if not entry then return false end
	if entry.id then guildBook:Close(entry.id, "X") end
	kosGuilds[key] = nil
	ns.Print("The guild <" .. entry.name .. "> is off your kill-on-sight list.")
	ns.Fire("KOS_CHANGED")
	return true
end

-- The lines for a right-click menu on an enemy : { { text, func }, ... } ; one for their guild when it is known.
function Spy.GuildMenu(name)
	local guild = Spy.GuildOf(name)
	if not guild then return nil end
	local mark = Spy.GuildMark(guild)
	if mark and mark.mine then return { text = "Guild <" .. guild .. "> Off the List", func = function() Spy.UnkosGuild(guild) end } end
	return { text = "Kill on Sight: Guild <" .. guild .. ">", func = function()
		local ok, why = Spy.KosGuild(guild)
		if not ok then ns.Print(why) end
	end }
end

local function Share(name)
	local entry = kos[name]
	if not entry or entry.id or not Store.Setting("kosShare") or not ns.Guild() then return end
	local id = book:Create({ name = name, reason = entry.reason or "", class = entry.class })
	if id then entry.id = id end
end

-- Put a name on the player's own list. Returns true, or false and why.
function Spy.Kos(name, reason, quiet, auto)
	name = U.Name(U.Clean(name or "", 28))
	if not name then return false, "Whose name?" end
	if name == ns.Me() then return false, "That is you." end
	local known = ns.Watch.Get(name)
	local count = 0
	for _ in pairs(kos) do count = count + 1 end
	if not kos[name] and count >= Config.KOS_MAX then return false, "Your list is full (" .. Config.KOS_MAX .. " names)." end
	local was = kos[name]
	kos[name] = { reason = U.Clean(reason or (was and was.reason) or "", Config.KOS_REASON), at = was and was.at or ns.Now(),
		class = known and known.class or (was and was.class) or nil, id = was and was.id or nil }
	if was and was.id and was.reason ~= kos[name].reason then
		book:Change(was.id, { name = name, reason = kos[name].reason, class = kos[name].class })
	end
	Share(name)
	if not quiet then
		local line = name .. " is on your kill-on-sight list" .. (kos[name].reason ~= "" and (": " .. kos[name].reason) or "") .. "."
		-- put there by Dawnwatch (killed twice) : a notice of the watch ; put there by the player : the answer
		if auto then ns.Notify("enemies", line) else ns.Print(line) end
	end
	ns.Fire("KOS_CHANGED", name)
	return true
end

function Spy.Unkos(name)
	local entry = kos[name]
	if not entry then return false end
	if entry.id then book:Close(entry.id, "X") end
	kos[name] = nil
	ns.Print(name .. " is off your kill-on-sight list.")
	ns.Fire("KOS_CHANGED", name)
	return true
end

function Spy.IsIgnored(name)
	return ignored[name] == true
end

function Spy.Ignore(name, on)
	if type(name) ~= "string" or name == "" then return end
	ignored[name] = on and true or nil
	ns.Print(on and (name .. " is ignored: listed, never announced.") or (name .. " is announced again."))
	ns.Fire("KOS_CHANGED", name)
end

------------------------------------------------------------------------------------------------------------
-- How dangerous. 1 to 100, from what is known : how their level stands to the player's, whether they are on a
-- kill-on-sight list, and how the fights with them went.

function Spy.Threat(entry)
	local score = 25
	local mine, level = Compat.Level(), tonumber(entry.level)
	if not level or level <= 0 or not mine then
		score = score + 15 -- level hidden, or a skull : rather too wary than too easy
	else
		score = score + U.Clamp((level - mine) * 5, -25, 30)
	end
	if Spy.IsKos(entry.name) then score = score + 30 end
	score = score + math.min(24, (tonumber(entry.deaths) or 0) * 8) - math.min(15, (tonumber(entry.wins) or 0) * 5)
	return U.Clamp(math.floor(score), 1, 100)
end

-- "low", "caution", "serious" or "deadly", and its colour.
local RANK = {
	low = { 0.62, 0.62, 0.62 }, caution = { 1.00, 0.82, 0.20 }, serious = { 1.00, 0.52, 0.12 }, deadly = { 1.00, 0.20, 0.18 },
}
function Spy.Rank(score)
	local rank = score >= Config.THREAT_DEADLY and "deadly" or score >= Config.THREAT_SERIOUS and "serious" or score >= Config.THREAT_CAUTION and "caution" or "low"
	return rank, RANK[rank]
end

------------------------------------------------------------------------------------------------------------
-- Quiet : when nothing is announced though the watch goes on

function Spy.Snoozed()
	local left = snoozeTill - ns.Uptime()
	return left > 0 and math.ceil(left) or nil
end

-- Quiet for a while, or back on when it was quiet.
function Spy.Snooze(on)
	if on == nil then on = not Spy.Snoozed() end
	snoozeTill = on and (ns.Uptime() + Config.SNOOZE) or 0
	ns.Print(on and ("Quiet for " .. U.Span(Config.SNOOZE) .. ": no sound, line or spoken word for enemies near. /dw snooze ends it.") or "Enemies near are announced again.")
	ns.Fire("SPY_CHANGED")
end

-- Why an enemy is not announced right now, or nil when they are. A kill-on-sight name is announced wherever
-- the place alone would have kept things quiet.
function Spy.Quiet(entry, isKos)
	if ignored[entry.name] then return "ignored" end
	if Spy.Snoozed() then return "quiet for a while" end
	if Store.Setting("spyQuietTaxi") and Compat.OnTaxi() then return "on a flight path" end
	if Store.Setting("spyQuietUnflagged") and not Compat.Flagged() then return "your PvP flag is down" end
	if isKos then return nil end
	if Store.Setting("spyKosOnly") then return "only kill-on-sight names are announced" end
	if Store.Setting("spyQuietRest") and Compat.Resting() then return "in a city or an inn" end
	if Store.Setting("spyQuietInstance") and Compat.InInstance() then return "in an instance" end
	local mine, level = Compat.Level(), tonumber(entry.level)
	if Store.Setting("spyGrey") and mine and level and level > 0 and mine - level >= Config.SPY_GREY then return "far below your level" end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Where the watch rests, and the calls that go out by themselves (asked for on 2026-11-22 : "disabled during
-- battlegrounds/neutral areas such as ratchet, booty bay") : battlegrounds and arenas ; what the game calls a
-- sanctuary ; and the neutral towns on the player's own list, by the name the game gives the place. In a
-- neutral town the other side is just standing about, and in a battleground there are forty of them.
-- A call the player makes themselves with Rally for Backup always goes.

local function Places()
	local list = Store.Setting("safePlaces")
	return type(list) == "table" and list or {}
end

function Spy.SafePlaces()
	local out = {}
	for _, name in ipairs(Places()) do
		if type(name) == "string" then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

function Spy.IsSafePlace(name)
	local wanted = U.Fold(U.Trim(tostring(name or "")))
	if wanted == "" then return false end
	for _, place in ipairs(Places()) do
		if type(place) == "string" and U.Fold(place) == wanted then return true end
	end
	return false
end

function Spy.AddPlace(name)
	name = U.Clean(name or "", 40)
	if name == "" then return false, "Which place?" end
	if Spy.IsSafePlace(name) then return false, name .. " is on the list already." end
	local list = Places()
	if #list >= Config.SAFE_PLACES_MAX then return false, "That is as many places as the list holds." end
	list[#list + 1] = name
	Store.Set("safePlaces", list)
	ns.Fire("SPY_CHANGED")
	return true
end

function Spy.RemovePlace(name)
	local list, wanted = Places(), U.Fold(tostring(name or ""))
	for index, place in ipairs(list) do
		if type(place) == "string" and U.Fold(place) == wanted then
			table.remove(list, index)
			Store.Set("safePlaces", list)
			ns.Fire("SPY_CHANGED")
			return true
		end
	end
	return false
end

function Spy.ResetPlaces()
	local list = {}
	for index, name in ipairs(Config.SAFE_PLACES) do list[index] = name end
	Store.Set("safePlaces", list)
	ns.Fire("SPY_CHANGED")
end

-- What kind of place the player stands in, whatever the switches say : its name ("a battleground", "a
-- sanctuary", "Booty Bay") and "battleground" or "neutral" ; nil anywhere else.
function Spy.Place()
	if Compat.InBattleground() then return "a battleground", "battleground" end
	if Compat.ZoneKind() == "sanctuary" then return "a sanctuary", "neutral" end
	for _, name in ipairs(Compat.PlaceNames()) do
		if Spy.IsSafePlace(name) then return name, "neutral" end
	end
	return nil
end

-- Does the watch rest where the player stands ? The place, or nil.
function Spy.OffHere()
	local place, kind = Spy.Place()
	if not place then return nil end
	if Store.Setting(kind == "battleground" and "spyOffBattleground" or "spyOffNeutral") then return place end
	return nil
end

-- Do the calls that go out by themselves rest here ? The place, or nil.
function Spy.CallsOffHere()
	if not Store.Setting("rallyOffSafe") then return nil end
	return (Spy.Place())
end

------------------------------------------------------------------------------------------------------------
-- An enemy comes near

local function Described(entry)
	local detail = {}
	if U.ClassName(entry.class) then detail[#detail + 1] = U.ClassName(entry.class) end
	if tonumber(entry.level) and tonumber(entry.level) > 0 then detail[#detail + 1] = tostring(entry.level) end
	return entry.name .. (#detail > 0 and (" (" .. table.concat(detail, " ") .. ")") or "")
end
Spy.Described = Described

local function Spoken(phrase, entry)
	phrase = tostring(phrase or "")
	phrase = phrase:gsub("{name}", function() return U.FirstName(entry.name) end)
	phrase = phrase:gsub("{class}", function() return U.ClassName(entry.class) or "enemy" end)
	return phrase
end

-- Tell group and guild, over Dawnwatch's own channel. Not twice for the same enemy within two minutes, and
-- not more than one sighting every few seconds.
local function Tell(entry, isKos)
	if not Store.Setting("spyTell") then return end
	local now = ns.Uptime()
	if now - toldAt < Config.SPY_TELL_GAP or (told[entry.name] and now - told[entry.name] < Config.SPY_TELL_SAME) then return end
	local here = Geo.Here()
	if not here then return end
	local data = { name = entry.name, class = entry.class, level = tonumber(entry.level) or 0, kos = isKos and true or false, map = here.map, x = here.x, y = here.y, guild = entry.guild }
	local sent = false
	if ns.Guild() and Comms.Send("W", data, { prio = 3, key = "W:" .. entry.name }) then sent = true end
	if Compat.InGroup() and Comms.SendGroup("W", data) then sent = true end
	if sent then
		told[entry.name], toldAt = now, now
		Spy.session.told = Spy.session.told + 1
	end
end

local function Announce(entry, isKos, reason, whose, guild)
	local threat = Spy.Threat(entry)
	local rank = Spy.Rank(threat)
	local kind = isKos and "kos" or (rank == "deadly" and "deadly" or "contact")
	ns.Sounds.Play(kind, "me")
	if isKos or Store.Setting("spyChat") then
		if isKos then
			ns.Notify("enemies", "|cffff4a3aKill on sight:|r " .. Described(entry) .. " is near" .. (reason ~= "" and (" (" .. reason .. ")") or "")
				.. Spy.Whose(whose, guild) .. ".")
		else
			ns.Notify("enemies", "Enemy near: " .. Described(entry) .. ", threat " .. threat .. ".")
		end
	end
	ns.Sounds.Speak(Spoken(Store.Setting(isKos and "speechKos" or "speechContact"), entry))
	-- a line in chat for the group or the guild, only for those who switched that on
	-- (sent as it is or not at all : a line the game refuses is not left waiting in the player's chat box mid-fight)
	if isKos then
		local here = Geo.Here()
		local line = U.Bytes("Kill on sight: " .. Described(entry) .. (here and (" at " .. Geo.Describe(here, true)) or "") .. ".", 250)
		if Store.Setting("kosSayGroup") and Compat.InGroup() then Compat.SendGroupChat(line) end
		if Store.Setting("kosSayGuild") and ns.Guild() then Compat.SendGuildChat(line) end
	end
	ns.Fire("SPY_ALERT", entry, kind, threat)
end

local function Seen(entry, how, gap)
	if not Store.Setting("spy") then return end
	if Spy.OffHere() then return end
	local now = ns.Uptime()
	local fresh = not alerted[entry.name] or now - alerted[entry.name] >= Config.SPY_REALERT
	local isKos, reason, whose, guild = Spy.IsKos(entry.name, entry.guild)
	-- announced a moment ago as anyone else, and now their guild is known and on a list : that is said after all
	if not fresh and not (guild and not alertedKos[entry.name]) then return end
	alerted[entry.name], alertedKos[entry.name] = now, isKos or nil
	heard[entry.name] = nil -- seen with the player's own eyes now
	Spy.session.contacts = Spy.session.contacts + 1
	Tell(entry, isKos)
	if not Spy.Quiet(entry, isKos) then Announce(entry, isKos, reason or "", whose or "you", guild) end
	ns.Fire("SPY_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- What others see. From the guild's channel a guildmate's word ; from the group's, anyone's in the group.

local function Heard(data, sender, source)
	if not Store.Setting("spy") or not Store.Setting(source == "group" and "spyHearGroup" or "spyHearGuild") then return end
	if Spy.OffHere() then return end
	local name = U.Name(U.Clean(data.name or "", 28))
	if not name or name == ns.Me() or sender == ns.Me() then return end
	if not Geo.Valid(data.map, data.x, data.y) then return end
	local now, uptime = ns.Now(), ns.Uptime()
	-- what the player sees for themselves they need not be told
	local own = ns.Watch.Get(name)
	if own and now - (own.last or 0) <= Config.SPY_NEAR then return end
	local was = heard[name]
	local entry = { name = name, class = data.class, level = (tonumber(data.level) or 0) > 0 and tonumber(data.level) or nil, by = sender, source = source,
		at = now, map = data.map, x = data.x, y = data.y, guild = (data.guild or "") ~= "" and data.guild or nil }
	local mine = Spy.IsKos(name, entry.guild)
	entry.kos = mine or data.kos == true
	heard[name] = entry
	Spy.session.heard = Spy.session.heard + 1
	-- told again by someone else within a short while : the list is brought up to date, nothing more
	if was and uptime - (was.announced or -1000) < Config.SPY_TELL_SAME then
		entry.announced = was.announced
		return ns.Fire("SPY_CHANGED")
	end
	entry.announced = uptime
	if ignored[name] or Spy.Snoozed() or (Store.Setting("spyKosOnly") and not entry.kos) then return ns.Fire("SPY_CHANGED") end
	local here = Geo.Here()
	local sameZone = here ~= nil and here.map == data.map
	-- a sound only for what is in the player's own zone : the guild is everywhere
	if sameZone then ns.Sounds.Play(entry.kos and "kos" or "contact", source) end
	if Store.Setting("spyHeardChat") and (sameZone or entry.kos) then
		ns.Notify("enemies", (source == "group" and "|cff9a8cffGroup|r" or "|cff88aaffGuild|r") .. " (" .. sender .. "): " .. (entry.kos and "|cffff4a3akill on sight|r " or "")
			.. Described(entry) .. " seen at " .. Geo.Describe(entry, false) .. ".")
	end
	ns.Fire("SPY_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- Who is near : what the player sees, then what others told, the most dangerous first.
-- { { name, entry, threat, rank, colour, kos, ignored, told = by or nil, source, age } }

function Spy.Nearby()
	local now, out, seen = ns.Now(), {}, {}
	if Spy.OffHere() then return out, 0 end
	local near = ns.Watch.Near()
	local function Add(entry, toldBy, source, at)
		if seen[entry.name] then return end
		seen[entry.name] = true
		local threat = Spy.Threat(entry)
		local rank, colour = Spy.Rank(threat)
		out[#out + 1] = { name = entry.name, entry = entry, threat = threat, rank = rank, colour = colour, kos = Spy.IsKos(entry.name) or (toldBy and entry.kos) or false,
			ignored = ignored[entry.name] == true, told = toldBy, source = source, age = now - (at or now) }
	end
	for _, entry in ipairs(near.named) do Add(entry, nil, nil, entry.last) end
	for _, entry in ipairs(ns.Watch.Recent(Config.SPY_NEAR)) do Add(entry, nil, nil, entry.last) end
	for name, entry in pairs(heard) do
		if now - entry.at > Config.SPY_HEARD_KEPT then heard[name] = nil else Add(entry, entry.by, entry.source, entry.at) end
	end
	table.sort(out, function(a, b)
		if (a.told == nil) ~= (b.told == nil) then return a.told == nil end
		if a.kos ~= b.kos then return a.kos end
		if a.threat ~= b.threat then return a.threat > b.threat end
		return a.name < b.name
	end)
	return out, near.count
end

------------------------------------------------------------------------------------------------------------
-- Fights won : a hostile player the player attacked a moment ago lies dead as their target.

local function LookForWin()
	if not Store.Setting("spy") or not Compat.DeadEnemy("target") then return end
	local found = Compat.HostilePlayer("target")
	if not found or not ns.Watch.Fought(found.name, 30) then return end
	local now = ns.Uptime()
	if won[found.name] and now - won[found.name] < Config.SPY_WIN_GAP then return end
	won[found.name] = now
	local entry = ns.Watch.Ensure(found.name)
	entry.wins = (tonumber(entry.wins) or 0) + 1
	Spy.session.wins = Spy.session.wins + 1
	ns.Notify("enemies", "|cff7ad178Won|r against " .. Described(entry) .. ": " .. entry.wins .. " won, " .. (entry.deaths or 0) .. " lost.")
	ns.Fire("SPY_WIN", entry)
	ns.Fire("WATCH_CHANGED")
end

------------------------------------------------------------------------------------------------------------
-- TrueSpy's lists, taken over : its kill-on-sight names with their reasons, its ignored names, its record of
-- wins and losses. Nothing of Dawnwatch's own is overwritten ; TrueSpy's data is read, never changed.
-- Returns what came in : { kos, ignored, records }, or nil and why.

function Spy.ImportTrueSpy()
	local lists = ns.Bridges.SpyLists()
	if not lists then return nil, "TrueSpy's saved data is not there (it must be installed and enabled on this character), or reading it is switched off in Settings." end
	local counts = { kos = 0, ignored = 0, records = 0 }
	local names = {}
	for name in pairs(lists.kos) do names[#names + 1] = name end
	table.sort(names, function(a, b) return (lists.kos[a].added or 0) > (lists.kos[b].added or 0) end)
	for _, name in ipairs(names) do
		if not kos[name] and name ~= ns.Me() then
			local total = 0
			for _ in pairs(kos) do total = total + 1 end
			if total >= Config.KOS_MAX then break end
			kos[name] = { reason = lists.kos[name].reason, at = lists.kos[name].added or ns.Now() }
			counts.kos = counts.kos + 1
		end
	end
	for _, name in ipairs(lists.ignored) do
		if not ignored[name] then
			ignored[name] = true
			counts.ignored = counts.ignored + 1
		end
	end
	for name, record in pairs(lists.records) do
		local entry = ns.Watch.Get(name)
		if not entry or ((tonumber(entry.wins) or 0) == 0 and (tonumber(entry.deaths) or 0) == 0) then
			entry = ns.Watch.Ensure(name)
			if entry then
				entry.wins, entry.deaths = record.wins, record.losses
				counts.records = counts.records + 1
			end
		end
	end
	-- the newest of them are told to the guild, as the player's own entries are
	for index = 1, math.min(#names, Config.KOS_SHARED) do Share(names[index]) end
	ns.Fire("KOS_CHANGED")
	ns.Fire("WATCH_CHANGED")
	return counts
end

------------------------------------------------------------------------------------------------------------

function Spy.Init()
	local db = Store.db
	if type(db.kos) ~= "table" then db.kos = {} end
	if type(db.ignored) ~= "table" then db.ignored = {} end
	kos, ignored = db.kos, db.ignored
	if type(db.kosGuilds) ~= "table" then db.kosGuilds = {} end
	kosGuilds = db.kosGuilds
	for key, entry in pairs(kosGuilds) do
		if type(key) ~= "string" or type(entry) ~= "table" or type(entry.name) ~= "string" then
			kosGuilds[key] = nil
		else
			entry.reason = type(entry.reason) == "string" and U.Clean(entry.reason, Config.KOS_REASON) or ""
			entry.at = tonumber(entry.at) or 0
		end
	end
	for name, entry in pairs(kos) do
		if type(name) ~= "string" or type(entry) ~= "table" then
			kos[name] = nil
		else
			entry.reason = type(entry.reason) == "string" and U.Clean(entry.reason, Config.KOS_REASON) or ""
			entry.at = tonumber(entry.at) or 0
		end
	end
	for name, on in pairs(ignored) do
		if type(name) ~= "string" or on ~= true then ignored[name] = nil end
	end
	-- the neutral places : the list as installed, the first time ; the player's own from then on
	if not db.placesSet then
		db.placesSet = true
		local list = {}
		for index, name in ipairs(Config.SAFE_PLACES) do list[index] = name end
		db.settings.safePlaces = list
	end
	ns.Listen("ENEMY_SEEN", Seen)
	Comms.On("W", function(data, sender) Heard(data, sender, "guild") end)
	Comms.OnGroup("W", function(data, sender) Heard(data, sender, "group") end)
end

function Spy.Login()
	-- killed twice by the same player : they go on the list, for those who want that
	ns.Listen("PLAYER_HUNTED", function(name)
		if Store.Setting("kosAuto") and not kos[name] then Spy.Kos(name, "Killed me twice", false, true) end
	end)
	-- a guildmate's new entry is said once
	ns.Listen("KOS_CHANGED", function(id, what)
		if what ~= "new" or not Store.Setting("kosGuild") then return end
		local record = book:Get(id)
		if not record or book:IsMine(record) then return end
		ns.Notify("enemies", "|cff88aaffGuild|r: " .. record.owner .. " put " .. tostring(record.name) .. " on the kill-on-sight list" .. ((record.reason or "") ~= "" and (": " .. record.reason) or "") .. ".")
	end)
	ns.Listen(guildBook.signal, function(id, what)
		ns.Fire("KOS_CHANGED")
		if what ~= "new" or not Store.Setting("kosGuild") then return end
		local record = guildBook:Get(id)
		if not record or guildBook:IsMine(record) then return end
		ns.Notify("enemies", "|cff88aaffGuild|r: " .. record.owner .. " put the whole guild <" .. tostring(record.name) .. "> on the kill-on-sight list" .. ((record.reason or "") ~= "" and (": " .. record.reason) or "") .. ".")
	end)
	-- the game's own right-click menu on an enemy player
	Compat.OnUnitMenu(function(root, context)
		local unit = type(context) == "table" and Compat.Plain(context.unit)
		local found = type(unit) == "string" and Compat.HostilePlayer(unit)
		if not found then return end
		Spy.menus = true
		local own = kos[found.name] ~= nil
		root:CreateDivider()
		root:CreateTitle("Dawnwatch")
		root:CreateButton(own and "Off the Kill-on-Sight List" or "Kill on Sight", function() if own then Spy.Unkos(found.name) else Spy.Kos(found.name) end end)
		if found.guild then ns.Watch.Ensure(found.name).guild = found.guild end
		local line = Spy.GuildMenu(found.name)
		if line then root:CreateButton(line.text, line.func) end
	end)
	ns.Commands.Add("kosguild", function(rest)
		if U.Trim(rest or "") == "" then return ns.Hub.Open("koslist") end
		local name, reason = rest:match("^([^:]*):?%s*(.*)$")
		local ok, why = Spy.KosGuild(name, reason)
		if not ok then ns.Print(why .. "  /dw kosguild Guild Name: the reason") end
	end, "/dw kosguild <guild>: <reason> - put a whole enemy guild on your kill-on-sight list (/dw unkosguild <guild> takes it off)")
	ns.Commands.Add("unkosguild", function(rest)
		if not Spy.UnkosGuild(rest) then ns.Print("No guild of that name is on your list.") end
	end)
	ns.Commands.Add("kos", function(rest)
		if U.Trim(rest or "") == "" then return ns.Hub.Open("koslist") end
		-- a name may be two words, so the reason comes after a colon
		local name, reason = rest:match("^([^:]*):?%s*(.*)$")
		local ok, why = Spy.Kos(name, reason)
		if not ok then ns.Print(why .. "  /dw kos Name Surname: the reason") end
	end, "/dw kos - everyone the guild marked kill on sight; /dw kos <name>: <reason> - put a hostile player on your kill-on-sight list (/dw unkos <name> takes them off)")
	ns.Commands.Add("unkos", function(rest)
		local name = U.Name(U.Clean(rest, 28))
		if not name or not Spy.Unkos(name) then ns.Print("Nobody of that name is on your list.") end
	end)
	ns.Commands.Add("safe", function(rest)
		-- the place the player stands in goes on the list of neutral places, or comes off it
		local name = U.Clean(rest or "", 40)
		if name == "" then name = Compat.PlaceNames()[1] or "" end
		if name == "" then return ns.Print("The game names no place here. /dw safe <the place's name>") end
		if Spy.IsSafePlace(name) then
			Spy.RemovePlace(name)
			ns.Print(name .. " is off the list of neutral places: the watch is awake there.")
		else
			local ok, why = Spy.AddPlace(name)
			ns.Print(ok and (name .. " is a neutral place now: the watch rests there, and no call goes out by itself.") or why)
		end
	end, "/dw safe - the place you stand in becomes a neutral place where the watch rests, or stops being one")
	ns.Commands.Add("snooze", function() Spy.Snooze() end, "/dw snooze - quiet about enemies near for 15 minutes, or loud again")
	-- a win is looked for while a fight goes on, when it ends, and when the target changes : not all day long
	local looking = false
	local function Look()
		LookForWin()
		-- often : whoever takes a new target at once would leave a kill unseen (0.46.0 ; once a second before)
		if Compat.InCombat() then ns.After(Config.SPY_WIN_LOOK, Look) else looking = false end
	end
	ns.OnEvent("PLAYER_REGEN_DISABLED", function()
		if not looking then
			looking = true
			ns.After(Config.SPY_WIN_LOOK, Look)
		end
	end)
	ns.OnEvent("PLAYER_REGEN_ENABLED", LookForWin)
	ns.OnEvent("PLAYER_TARGET_CHANGED", LookForWin)
	ns.Every(20, function() ns.Fire("SPY_CHANGED") end)
end
