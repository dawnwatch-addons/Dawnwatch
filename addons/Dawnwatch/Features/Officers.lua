-- Dawnwatch: officers. Who counts as one, and the two things only they can do in this version : post a
-- notice to the guild, and write the guild's profile (motto, about, a link).
--
-- Permissions, as they stand :
--   * Rank comes from the game's own guild roster, which no addon can alter. An officer is the Guild Master
--     (rank position 0) or anyone within `officerRank` positions below. It goes by position, not by the
--     rank's name, so renaming a rank changes nothing.
--   * `officerRank` is 1 (the Guild Master and the rank below) until the Guild Master sets it. That setting
--     is only taken from a sender the roster shows at position 0.
--   * A notice or a profile change is only taken from a sender the roster shows as an officer. A client that
--     has no roster entry for a sender takes nothing from them, and asks the game for a fresh roster.
--   * Everything here travels on the guild's addon channel, which every member's client can read : nothing
--     private belongs in a notice or the profile. (Officer-only records need another road, and are not built.)
local ADDON, ns = ...

local Config, U, P, Comms, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store

local Officers = ns.Part("Officers")

local DEFAULT_RANK = 1
local config = {}         -- the guild's : { rev, officerRank, pollsBy = "A" | "O", by }
local profile = {}        -- the guild's : { rev, motto, about, link, by }
local resent = {}
Officers.rejected = {}

local function Reject(reason)
	Officers.rejected[reason] = (Officers.rejected[reason] or 0) + 1
end

-- The Guild Master sets who is an officer and who may start polls.
P.Define("GO", { { "rev", P.Int(1), P.REQUIRED }, { "officerRank", P.Int(0, 9), P.REQUIRED }, { "pollsBy", P.Enum("A", "A", "O") } })
-- Officers write the guild's profile.
P.Define("GP", { { "rev", P.Int(1), P.REQUIRED }, { "motto", P.Text(60) }, { "about", P.Text(160) }, { "link", P.Text(80) } })

------------------------------------------------------------------------------------------------------------
-- Who is who

function Officers.RankOf(name)
	local member = ns.Roster.Get(name)
	return member and member.rankIndex or nil
end

function Officers.Threshold()
	return tonumber(config.officerRank) or DEFAULT_RANK
end

function Officers.IsMaster(name)
	return Officers.RankOf(name) == 0
end

function Officers.IsOfficer(name)
	local rank = Officers.RankOf(name)
	return rank ~= nil and rank <= Officers.Threshold()
end

function Officers.Am()
	local me = ns.Me()
	return me ~= nil and Officers.IsOfficer(me)
end

function Officers.AmMaster()
	local me = ns.Me()
	return me ~= nil and Officers.IsMaster(me)
end

-- The guild's ranks by position, as the roster shows them : { { index, name }, ... } (only ranks someone holds).
function Officers.Ranks()
	local seen, out = {}, {}
	for _, member in ipairs(ns.Roster.List()) do
		if member.rankIndex and member.rankIndex < 99 and not seen[member.rankIndex] then
			seen[member.rankIndex] = true
			out[#out + 1] = { index = member.rankIndex, name = member.rank ~= "" and member.rank or ("Rank " .. member.rankIndex) }
		end
	end
	table.sort(out, function(a, b) return a.index < b.index end)
	return out
end

-- "the Guild Master and Officer" : who the officers are, in words.
function Officers.Describe()
	local names = {}
	for _, rank in ipairs(Officers.Ranks()) do
		if rank.index <= Officers.Threshold() then names[#names + 1] = rank.name end
	end
	if #names == 0 then return "the Guild Master and the " .. Officers.Threshold() .. " ranks below" end
	return table.concat(names, ", ")
end

function Officers.PollsBy()
	return config.pollsBy == "O" and "O" or "A"
end

function Officers.MayStartPoll(name)
	return Officers.PollsBy() == "A" or Officers.IsOfficer(name or ns.Me() or "")
end

------------------------------------------------------------------------------------------------------------
-- The Guild Master's settings

local function AnnounceConfig(prio)
	return Comms.Send("GO", { rev = config.rev, officerRank = Officers.Threshold(), pollsBy = Officers.PollsBy() }, { prio = prio or 2, key = "GO" })
end

-- Only the Guild Master. values = { officerRank, pollsBy }
function Officers.Configure(values)
	if not Officers.AmMaster() then return false, "Only the Guild Master can change who is an officer." end
	local before = { config.rev, config.officerRank, config.pollsBy }
	config.officerRank = U.Clamp(math.floor(tonumber(values.officerRank) or Officers.Threshold()), 0, 9)
	config.pollsBy = values.pollsBy == "O" and "O" or (values.pollsBy == "A" and "A" or Officers.PollsBy())
	config.rev, config.by = Store.NextRev("guildconfig"), ns.Me()
	local sent, why = AnnounceConfig()
	if not sent then
		config.rev, config.officerRank, config.pollsBy = before[1], before[2], before[3]
		return false, "It could not be sent: " .. tostring(why) .. "."
	end
	ns.Fire("OFFICERS_CHANGED")
	return true
end

Comms.On("GO", function(data, sender)
	local rank = Officers.RankOf(sender)
	if rank == nil then
		ns.Roster.Ask()
		return Reject("sender not in the roster")
	end
	if rank ~= 0 then return Reject("not the Guild Master") end
	if data.rev > ns.Now() + 180 then return Reject("dated ahead") end
	if config.rev and data.rev <= config.rev then return Reject("not newer") end
	config.rev, config.officerRank, config.pollsBy, config.by = data.rev, data.officerRank, data.pollsBy, sender
	ns.Fire("OFFICERS_CHANGED")
end)

------------------------------------------------------------------------------------------------------------
-- The guild's profile

function Officers.Profile()
	return profile
end

local function AnnounceProfile(prio)
	return Comms.Send("GP", { rev = profile.rev, motto = profile.motto or "", about = profile.about or "", link = profile.link or "" }, { prio = prio or 2, key = "GP" })
end

-- Any officer. values = { motto, about, link }
function Officers.WriteProfile(values)
	if not Officers.Am() then return false, "Only officers can write the guild's profile." end
	local before = { profile.rev, profile.motto, profile.about, profile.link, profile.by }
	profile.motto, profile.about, profile.link = U.Clean(values.motto or "", 60), U.Clean(values.about or "", 160), U.Clean(values.link or "", 80)
	profile.rev, profile.by = Store.NextRev("guildprofile"), ns.Me()
	local sent, why = AnnounceProfile()
	if not sent then
		profile.rev, profile.motto, profile.about, profile.link, profile.by = before[1], before[2], before[3], before[4], before[5]
		return false, "It could not be sent: " .. tostring(why) .. "."
	end
	ns.Fire("OFFICERS_CHANGED")
	return true
end

Comms.On("GP", function(data, sender)
	if Officers.RankOf(sender) == nil then
		ns.Roster.Ask()
		return Reject("sender not in the roster")
	end
	if not Officers.IsOfficer(sender) then return Reject("not an officer") end
	if data.rev > ns.Now() + 180 then return Reject("dated ahead") end
	if profile.rev and data.rev <= profile.rev then return Reject("not newer") end
	profile.rev, profile.motto, profile.about, profile.link, profile.by = data.rev, data.motto, data.about, data.link, sender
	ns.Fire("OFFICERS_CHANGED")
end)

-- A newcomer asks : the Guild Master repeats the settings, any officer repeats the profile.
Comms.On("Q", function(data)
	if not data.scope:find("O", 1, true) then return end
	local now = ns.Uptime()
	if resent.at and now - resent.at < Config.SYNC_REPLY_FLOOR * 3 then return end
	resent.at = now
	ns.After(ns.Random(2, 14), function()
		if config.rev and Officers.AmMaster() then AnnounceConfig(3) end
		if profile.rev and Officers.Am() then AnnounceProfile(3) end
	end)
end)

------------------------------------------------------------------------------------------------------------
-- Notices : a short word from the officers to the whole guild, shown first on the Board and on Home.

local notices = ns.Ledger.New({
	name = "notices", kind = "NO", scope = "N",
	fields = { { "title", P.Text(48), P.REQUIRED }, { "body", P.Text(160) } },
	closed = { "C" },
	life = 14 * 24 * 3600, keep = 24 * 3600, maxOwn = 3,
	accept = function(sender)
		if Officers.RankOf(sender) == nil then
			ns.Roster.Ask()
			return false, "sender not in the roster"
		end
		if not Officers.IsOfficer(sender) then return false, "not an officer" end
		return true
	end,
})
Officers.notices = notices

-- Notices still standing, newest first. One whose writer is no longer an officer is not shown.
function Officers.Notices()
	return notices:List(function(notice) return Officers.IsOfficer(notice.owner) end)
end

function Officers.PostNotice(title, body)
	if not Officers.Am() then return nil, "Only officers can post a notice." end
	title, body = U.Clean(title or "", 48), U.Clean(body or "", 160)
	if title == "" then return nil, "Give the notice a title." end
	return notices:Create({ title = title, body = body })
end

function Officers.WithdrawNotice(id)
	return notices:Close(id, "C")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local saved = Store.GuildPart("officers") or {}
	if type(saved.config) ~= "table" then saved.config = {} end
	if type(saved.profile) ~= "table" then saved.profile = {} end
	config, profile = saved.config, saved.profile
	if type(config.rev) ~= "number" or type(config.officerRank) ~= "number" then
		for key in pairs(config) do config[key] = nil end
	end
	if type(profile.rev) ~= "number" then
		for key in pairs(profile) do profile[key] = nil end
	end
	for _, key in ipairs({ "motto", "about", "link" }) do
		if profile.rev and type(profile[key]) ~= "string" then profile[key] = "" end
	end
end

function Officers.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("ROSTER_CHANGED", function() ns.Fire("OFFICERS_CHANGED") end)
	ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX) + 4, function()
		Comms.Send("Q", { scope = "O" }, { prio = 3, key = "Q:officers" })
	end)
end
