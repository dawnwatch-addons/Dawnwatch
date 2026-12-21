-- Dawnwatch: saved data. Two files : DawnwatchDB (the account : settings, and per guild what was heard from
-- guildmates) and DawnwatchCharDB (the character : own profile, own recipes, the watch list, the last death).
-- Every other part reads and writes through the tables this hands out ; none touches the globals.
--
-- Layout, schema 1 :
--   DawnwatchDB     = { schema = 1, settings = {...}, hub = { x, y }, guilds = { [guild name] = {
--                         rallies = {}, profiles = {}, artisans = {}, board = {}, camps = {},
--                         notes = { [member] = "the player's own note, never sent" } } }, diag = {...} }
--   DawnwatchCharDB = { schema = 1, me = "name as the realm sends it", profile = {..., main = "alt of"}, recipes = {}, custom = {},
--                         watch = { players = {}, deaths = {} }, death = {...}, revs = {...},
--                         plan = { crafts = {}, wants = {}, found = {}, breakdown } (Features\Plan.lua) }
-- Parts added later keep their own corner of these two (Store.GuildPart, Store.CharPart) ; DawnwatchDB.told
-- holds what the player has been told once ("camps report themselves").
local ADDON, ns = ...

local Store = {}
ns.Store = Store

Store.SCHEMA = 1

-- One step per schema number : MIGRATE[n] turns schema n into n + 1. Nothing to do yet.
local MIGRATE = {}
local CHAR_MIGRATE = {}

local function Fill(target, defaults)
	for key, value in pairs(defaults) do
		if target[key] == nil then
			target[key] = ns.Util.Copy(value)
		elseif type(value) == "table" and type(target[key]) == "table" then
			Fill(target[key], value)
		end
	end
end

-- Data saved by something older than schema 1 (a prototype) has no schema number. Its meaning is not known
-- here, so it is neither read nor thrown away : it is set aside under `legacy`, once.
local function Adopt(saved, steps)
	if type(saved) ~= "table" then return { schema = Store.SCHEMA } end
	if saved.schema == nil then
		if next(saved) == nil then return { schema = Store.SCHEMA } end
		return { schema = Store.SCHEMA, legacy = saved }
	end
	local schema = tonumber(saved.schema) or 0
	while schema < Store.SCHEMA do
		local step = steps[schema]
		if step then step(saved) end
		schema = schema + 1
	end
	if schema > Store.SCHEMA then saved.newer = saved.schema end -- written by a later version : left as it is
	saved.schema = math.max(schema, Store.SCHEMA)
	return saved
end

function Store.Load()
	DawnwatchDB = Adopt(DawnwatchDB, MIGRATE)
	DawnwatchCharDB = Adopt(DawnwatchCharDB, CHAR_MIGRATE)
	local db, char = DawnwatchDB, DawnwatchCharDB

	-- 0.20.1 (the user: "disable the 'plain' theme completely and make the dark theme be the default") : every style
	-- saved before, Parchment as installed or Plain, becomes Dark stone once ; Parchment can be chosen again on the
	-- Look page, and is kept from then on
	if type(db.settings) == "table" and db.settings.look ~= nil and db.settings.lookStoneOnce == nil
		and db.settings.look ~= "class" and not ns.Config.CLASS_THEME_BY_STYLE[db.settings.look] then
		db.settings.look = "stone"
	end
	Fill(db, { settings = ns.DefaultSettings, hub = {}, guilds = {}, diag = {} })
	if db.settings.look ~= "game" and db.settings.look ~= "class" and not ns.Config.CLASS_THEME_BY_STYLE[db.settings.look] then db.settings.look = "stone" end
	db.settings.lookStoneOnce = true
	Fill(char, { profile = { role = "-", pve = false, pvp = false, rp = false }, recipes = {}, custom = {},
		watch = { players = {}, deaths = {} }, revs = {} })

	-- 0.31.0 (the user, 2026-12-11) : the raid tools went (Gargul hands out loot, Discord plans raids) ; what they kept
	-- is dropped once : reserve sheets, loot rolls, Discord lists, point journals, teams, nights, lineups, loot rules
	if not db.raidToolsGone then
		for _, guild in pairs(db.guilds) do
			if type(guild) == "table" then
				for _, key in ipairs({ "reserves", "loot", "signups", "journal", "sheet_teams", "sheet_nights", "sheet_lineups", "sheet_lootrules" }) do guild[key] = nil end
			end
		end
		db.settings.reserveNotice, db.settings.lootJoin = nil, nil
		db.raidToolsGone = true
	end
	char.lootmaster = nil

	-- a setting of the wrong kind (a hand-edited file) goes back to its default
	for key, value in pairs(ns.DefaultSettings) do
		if type(db.settings[key]) ~= type(value) then db.settings[key] = value end
	end
	local config = ns.Config
	db.settings.rallyLifetime = ns.Util.Clamp(db.settings.rallyLifetime, config.RALLY_LIFETIME_MIN, config.RALLY_LIFETIME_MAX)
	Store.db, Store.char = db, char
end

function Store.Settings()
	return Store.db.settings
end

function Store.Setting(key)
	return Store.db.settings[key]
end

function Store.Set(key, value)
	Store.db.settings[key] = value
	ns.Fire("SETTING_CHANGED", key, value)
end

-- What was heard from guildmates, kept per guild so that characters in two guilds do not mix them.
-- nil when the character has no guild.
function Store.Guild()
	local name = ns.Guild()
	if not name or not Store.db then return nil end
	local guilds = Store.db.guilds
	if type(guilds[name]) ~= "table" then guilds[name] = {} end
	local guild = guilds[name]
	for _, key in ipairs({ "rallies", "profiles", "artisans", "board", "camps" }) do
		if type(guild[key]) ~= "table" then guild[key] = {} end
	end
	return guild
end

-- One part of the account's own data, made if it is not there : Store.AccountPart("characters") (0.42.0 : every
-- character of the account that ran Dawnwatch). Never sent anywhere.
function Store.AccountPart(key)
	if type(Store.db[key]) ~= "table" then Store.db[key] = {} end
	return Store.db[key]
end

-- One part of the guild's data, made if it is not there : Store.GuildPart("polls"). nil without a guild.
function Store.GuildPart(key)
	local guild = Store.Guild()
	if not guild then return nil end
	if type(guild[key]) ~= "table" then guild[key] = {} end
	return guild[key]
end

function Store.Char()
	return Store.char
end

-- The same for the character's own data.
function Store.CharPart(key)
	if type(Store.char[key]) ~= "table" then Store.char[key] = {} end
	return Store.char[key]
end

-- A number that only ever grows, for telling a newer message from an older one. It follows the realm's
-- clock, so it stays ahead even when this file is lost ; and it never repeats within a second.
function Store.NextRev(key)
	local revs = Store.char.revs
	local rev = math.max((tonumber(revs[key]) or 0) + 1, ns.Now())
	revs[key] = rev
	return rev
end
