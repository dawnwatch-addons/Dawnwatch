-- Dawnwatch: the kill-on-sight board (0.44.0). Who in the guild kills the enemies on its kill-on-sight lists, for
-- points.
--
-- Asked for on 2026-12-23 : "I want a scoreboard of people who kill kos marks, this can probably be abused, but maybe
-- we can make the points worth less for people who mark their own kos".
--
-- What counts : a fight won (Features\Spy.lua : a hostile player the player attacked lies dead as their target)
-- against someone on a kill-on-sight list, the player's own or a guildmate's. Each guildmate who fought them and saw
-- them fall scores, as everyone in a fight gets the kill ; the combat log is closed here, so nobody can know who
-- struck the last blow.
--   * on a guildmate's list : Config.KOS_POINTS ;
--   * only on the killer's own list (or TrueSpy's on their computer, or an alt's of theirs) : Config.KOS_POINTS_OWN.
--     Marking someone and killing them is worth a third, so nobody gains much by marking to score ;
--   * the same enemy scores for a player (all of a WoW account's characters together) once in Config.KOS_SCORE_GAP,
--     so a friend of the other side who lies down again and again is no farm.
--
-- What travels : one record per player, their own (Features\Ledger.lua, kind KB) : kills, how many of them were on
-- their own marks, and the last kill (whom, on whose mark, when). Points are worked out from the counts by every
-- copy alike. Like every shared figure in Dawnwatch, a player's count is their own Dawnwatch's word : a record is
-- only taken from its writer, and one whose own kills outnumber its kills is refused.
--
-- What it keeps : the guild's "kosboard" ledger, and per guild (account-wide, so alts share it) the moment each
-- enemy last scored : DawnwatchDB.guilds[guild].kosscore = { [enemy] = realm time }.
local ADDON, ns = ...

local Config, U, P, Store = ns.Config, ns.Util, ns.Protocol, ns.Store

local KosBoard = ns.Part("KosBoard")

local scored               -- enemy -> realm time they last scored for this account
local MOST = 1000000

local book = ns.Ledger.New({
	name = "kosboard", kind = "KB", scope = "A",
	fields = { { "kills", P.Int(0, MOST, 0) }, { "own", P.Int(0, MOST, 0) }, { "last", P.Text(28) }, { "lastBy", P.Text(28) },
		{ "lastAt", P.Int(0) } },
	closed = { "X" },
	-- a player's tally is never done with : it stays open as long as there is a guild to show it to
	life = 365 * 86400, keep = 0, maxOwn = 1,
	alive = function() return true end,
	accept = function(sender, data)
		if (data.own or 0) > (data.kills or 0) then return false, "more own kills than kills" end
		if (data.lastAt or 0) > ns.Now() + 180 then return false, "a kill dated ahead" end
		return true
	end,
})
KosBoard.book = book

------------------------------------------------------------------------------------------------------------
-- Points

function KosBoard.Points(kills, own)
	kills, own = tonumber(kills) or 0, tonumber(own) or 0
	own = math.min(own, kills)
	return (kills - own) * Config.KOS_POINTS + own * Config.KOS_POINTS_OWN
end

-- The player a character belongs to : its main, by its own word (My Profile, or the alt link), else itself.
local function Player(name)
	return ns.Roster.MainOf(name) or name
end

-- Is that name the player, or one of the player's characters ?
local function Mine(name)
	local me = ns.Me()
	if not me or not name then return false end
	if name == me or ns.Alts.IsMine(name) then return true end
	return Player(name) == Player(me)
end
KosBoard.IsMine = Mine

-- Who put this enemy on a kill-on-sight list, as this computer knows it : { { by, at }, ... }, the earliest first.
-- The player's own list and TrueSpy's count as the player's.
function KosBoard.Marks(enemy)
	local out, me = {}, ns.Me()
	local own = Store.db and type(Store.db.kos) == "table" and Store.db.kos[enemy]
	if own then out[#out + 1] = { by = me, at = tonumber(own.at) or 0 } end
	if ns.Guild() then
		for _, record in ipairs(ns.Spy.book:List()) do
			if record.name == enemy and ns.Spy.book:IsOpen(record) then out[#out + 1] = { by = record.owner, at = record.created or 0 } end
		end
	end
	-- (0.48.0) someone of a marked guild counts as if they were marked themselves
	for _, mark in ipairs(ns.Spy.GuildMarks(ns.Spy.GuildOf(enemy))) do out[#out + 1] = mark end
	if #out == 0 then
		local spy = ns.Bridges.SpyRecord(enemy)
		if spy and spy.kos then out[#out + 1] = { by = me, at = 0 } end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return tostring(a.by) < tostring(b.by)
	end)
	return out
end

-- What killing this enemy is worth to the player now : points ; whose mark it counts on (nil : the player's own) ;
-- why it scores nothing when it does not ("not marked", "again") ; and on an own mark, which of the player's
-- characters made it.
function KosBoard.Worth(enemy)
	local marks = KosBoard.Marks(enemy)
	if #marks == 0 then return 0, nil, "not marked" end
	local marker
	for _, mark in ipairs(marks) do
		if not Mine(mark.by) then
			marker = mark.by
			break
		end
	end
	local last = scored and scored[enemy]
	if last and ns.Now() - last < Config.KOS_SCORE_GAP then return 0, marker, "again" end
	if marker then return Config.KOS_POINTS, marker end
	return Config.KOS_POINTS_OWN, nil, nil, marks[1].by
end

------------------------------------------------------------------------------------------------------------
-- The player's own record

function KosBoard.MyRecord()
	local me = ns.Me()
	local best
	for _, record in pairs(book.records) do
		if record.owner == me and record.status == "O" and (not best or record.rev > best.rev) then best = record end
	end
	return best
end

-- The player's tally : kills, of them on own marks, points.
function KosBoard.Tally()
	local record = KosBoard.MyRecord()
	local kills, own = record and record.kills or 0, record and record.own or 0
	return kills, own, KosBoard.Points(kills, own)
end

local function Plural(count, one, many)
	return count .. " " .. (count == 1 and one or many)
end

-- A win against someone on a list : it scores, the guild is told, the player is told.
local function Won(entry)
	if not ns.Guild() or type(entry) ~= "table" or type(entry.name) ~= "string" then return end
	local enemy = entry.name
	local points, marker, why, ownBy = KosBoard.Worth(enemy)
	if why == "not marked" then return end
	if why == "again" then
		ns.Notify("enemies", "Kill on sight: " .. enemy .. " scored for you less than " .. math.floor(Config.KOS_SCORE_GAP / 60)
			.. " minutes ago, so this kill scores nothing.")
		return
	end
	local record = KosBoard.MyRecord()
	local values = { kills = (record and record.kills or 0) + 1, own = (record and record.own or 0) + (marker and 0 or 1),
		last = enemy, lastBy = marker or "", lastAt = ns.Now() }
	local ok, why2
	if record then
		ok, why2 = book:Change(record.id, values)
	else
		ok, why2 = book:Create(values)
	end
	if not ok then
		ns.Notify("enemies", "Kill on sight: " .. enemy .. " is down, but the board could not be told: " .. tostring(why2))
		return
	end
	scored[enemy] = ns.Now()
	local total = KosBoard.Points(values.kills, values.own)
	if marker then
		ns.Notify("enemies", "|cff7ad178Kill on sight:|r " .. enemy .. ", on " .. marker .. "'s list: " .. Plural(points, "point", "points")
			.. " (" .. total .. " in all).")
	else
		local whose = (ownBy and ownBy ~= ns.Me()) and ("your alt " .. ownBy .. "'s list") or "your own list"
		ns.Notify("enemies", "|cff7ad178Kill on sight:|r " .. enemy .. ", on " .. whose .. ": " .. Plural(points, "point", "points")
			.. " (" .. total .. " in all). On a guildmate's list they are worth " .. Config.KOS_POINTS .. ".")
	end
	ns.Fire("KOSBOARD_SCORED", enemy, points)
end

------------------------------------------------------------------------------------------------------------
-- The board

-- Every player with a kill, the most points first :
-- { { name (the main), class, points, kills, own, last, lastBy, lastAt, lastName (who of them), names = { characters },
--     me = true for the player's own line }, ... }
function KosBoard.Board()
	local me = ns.Me()
	local known = me and ns.Roster.Get(me) ~= nil   -- the roster has been read : those who left the guild drop off
	local byOwner = {}
	for _, record in pairs(book.records) do
		if record.status == "O" and not record.hidden and (record.kills or 0) > 0 and (not known or ns.Roster.Get(record.owner)) then
			local had = byOwner[record.owner]
			-- two records of one owner (saved data lost and started again) : the one worth more stands
			if not had or KosBoard.Points(record.kills, record.own) > KosBoard.Points(had.kills, had.own) then byOwner[record.owner] = record end
		end
	end
	local players = {}
	for owner, record in pairs(byOwner) do
		local main = Player(owner)
		local line = players[main]
		if not line then
			local member = ns.Roster.Get(main)
			line = { name = main, class = member and member.class, kills = 0, own = 0, names = {}, lastAt = -1 }
			players[main] = line
		end
		line.kills = line.kills + (record.kills or 0)
		line.own = line.own + math.min(record.own or 0, record.kills or 0)
		line.names[#line.names + 1] = owner
		if (record.lastAt or 0) > line.lastAt then
			line.last, line.lastBy, line.lastAt, line.lastName = record.last, record.lastBy, record.lastAt or 0, owner
		end
		if me and Mine(owner) then line.me = true end
	end
	local out = {}
	for _, line in pairs(players) do
		line.points = KosBoard.Points(line.kills, line.own)
		table.sort(line.names)
		if not line.class then
			local member = ns.Roster.Get(line.lastName or line.name)
			line.class = member and member.class
		end
		out[#out + 1] = line
	end
	table.sort(out, function(a, b)
		if a.points ~= b.points then return a.points > b.points end
		if a.kills ~= b.kills then return a.kills > b.kills end
		return a.name < b.name
	end)
	for index, line in ipairs(out) do line.rank = index end
	return out
end

-- For /dw diag.
function KosBoard.Describe()
	local kills, own, points = KosBoard.Tally()
	local records, recent = 0, 0
	for enemy in pairs(scored or {}) do recent = recent + 1 end
	for _ in pairs(book.records) do records = records + 1 end
	return "yours " .. kills .. " kills (" .. own .. " own), " .. points .. " points; " .. #KosBoard.Board() .. " players on the board from "
		.. records .. " records; " .. recent .. " enemies waiting out the hour"
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local part = Store.GuildPart("kosscore")
	scored = {}
	if not part then return end
	local now = ns.Now()
	for enemy, at in pairs(part) do
		if type(enemy) ~= "string" or type(at) ~= "number" or now - at > Config.KOS_SCORE_GAP or at > now + 180 then part[enemy] = nil end
	end
	scored = part
end

function KosBoard.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("SPY_WIN", function(entry) ns.Safely(Won, entry) end)
	-- (0.46.0) the player's own record beside every hello : a guildmate who was away when the kill was made asked only at
	-- their own login, and never heard of it when the killer was away then
	ns.Listen("HELLO_SENT", function()
		ns.After(6, function()
			local record = KosBoard.MyRecord()
			if record and ns.Guild() then book:Announce(record, 3) end
		end)
	end)
	-- a guildmate's kill, heard as it happens, is said once
	ns.Listen("KOSBOARD_CHANGED", function(id, what)
		if what ~= "new" and what ~= "changed" then return end
		local record = book:Get(id)
		if not record or book:IsMine(record) or not Store.Setting("kosBoardChat") then return end
		if not record.last or record.last == "" or ns.Now() - (record.lastAt or 0) > Config.KOS_NEWS then return end
		local on = (record.lastBy and record.lastBy ~= "") and (record.lastBy == ns.Me() and "your list" or (record.lastBy .. "'s list"))
			or "their own list"
		local points = (record.lastBy and record.lastBy ~= "") and Config.KOS_POINTS or Config.KOS_POINTS_OWN
		ns.Notify("enemies", "|cff88aaffGuild|r: " .. record.owner .. " killed " .. record.last .. " (kill on sight, " .. on .. "): "
			.. Plural(points, "point", "points") .. ".")
	end)
	ns.Every(300, function()
		local now = ns.Now()
		for enemy, at in pairs(scored or {}) do
			if now - at > Config.KOS_SCORE_GAP then scored[enemy] = nil end
		end
	end)
	-- the board is the first page of Hiscores (UI\KosBoardTab.lua)
	ns.Commands.Add("kosboard", function() ns.Fire("OPEN_KOSBOARD") end, "/dw kosboard - the kill-on-sight board: who kills the guild's marked enemies")
end
