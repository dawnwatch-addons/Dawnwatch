-- Dawnwatch: every number and name worth changing, in one place.
-- Times are seconds. Nothing here is saved; what a player changes lives in DawnwatchDB.settings (Core\Store.lua).
local ADDON, ns = ...

ns.ADDON = ADDON
ns.VERSION = "0.48.1"
-- 0.40.1 : false in the workspace. tools\dawnwatch_package.py --release (the release workflow) writes true into the
-- zip that goes to GitHub and CurseForge, so a copy from there can tell guildmates so (Features\Versions.lua).
ns.RELEASED = false

ns.Config = {
	GUILD_NAME = "Crimson Dawn",
	GARRISON = "Theramore Garrison",
	MOTTO = "The dawn holds the line.",
	-- A player's own picture for the band at the top of the hub (Settings, Look) : a file name typed alone is
	-- looked for in this folder, a folder of its own so that updating Dawnwatch does not delete it.
	BANNER_FOLDER = "Interface\\AddOns\\DawnwatchBanner\\",
	SHOPPING_LIST = "Dawnwatch plan", -- the Auctionator shopping list the Plan page makes

	-- Rally calls -----------------------------------------------------------------------------------------
	-- How long an open call lives after the caller's last update. This is the default ; a caller may pick
	-- another length in Settings, and the length travels with the call, so every guildmate agrees on it.
	RALLY_LIFETIME = 15 * 60,
	RALLY_LIFETIME_MIN = 2 * 60,
	RALLY_LIFETIME_MAX = 60 * 60,
	RALLY_LIFETIME_CHOICES = { 5 * 60, 10 * 60, 15 * 60, 30 * 60, 60 * 60 },
	RALLY_HISTORY = 30 * 60,      -- a secured or expired call stays on the Muster board this long
	RALLY_COOLDOWN = 20,          -- between two announcements by the same caller
	RALLY_ALERT_FRESH = 120,      -- a call older than this when it arrives is listed without the banner and sound
	RALLY_ALERT_SHOWN = 45,       -- the banner stays this long unless clicked
	RALLY_FUTURE_SLACK = 180,     -- a call dated further ahead than this is refused (clocks differ a little)
	RALLY_CONFIRM_WINDOW = 6,     -- the Send button stays armed this long
	RALLY_HEARD_CAP = 5,          -- at most this many "heard you" receipts go out for one call
	DEATH_OFFER_SHOWN = 40,       -- the offer after a death stays this long
	DEATH_SITE_KEPT = 30 * 60,    -- the place of a death is remembered this long
	ENEMY_RECENT = 180,           -- hostile players seen this recently are offered in the draft
	NEAR_WINDOW = 20,             -- a hostile player targeted or pointed at this recently counts as near
	NEAR_PEAK = 90,               -- the most enemies counted at once is remembered this long (a death empties the view)
	REPEAT_WINDOW = 15 * 60,      -- two deaths this close together, the same hostile player on the player at both : "killed twice"
	REPEAT_NAMES = 8,             -- at most this many names are kept of those who were on the player at a death
	CALLED_SHOWN = 20,            -- the note that a call went out by itself stays this long
	FOLLOW_GAP = 30,              -- an open call's enemy count is brought up to date at most this often
	SECURE_QUIET = 180,           -- no enemy seen for this long : the caller is asked whether the area is secured
	SECURE_OFFER_SHOWN = 120,     -- that question stays this long (it is asked once a call)

	-- The watch for hostile players -------------------------------------------------------------------------
	SPY_REALERT = 60,             -- the same enemy is announced again no sooner than this
	SPY_NEAR = 45,                -- seen this recently : still listed as near (one with a nameplate in view always is)
	SPY_GREY = 9,                 -- this many levels below the player : no threat, no alert
	SPY_TELL_GAP = 5,             -- between two sightings told to group or guild
	SPY_TELL_SAME = 120,          -- the same enemy is told again no sooner than this
	SPY_HEARD_KEPT = 300,         -- a sighting told by someone else is listed this long
	SPY_WIN_LOOK = 0.3,           -- in a fight, how often the target is looked at for having fallen
	SPY_WIN_GAP = 120,            -- one win against the same enemy at most this often
	SNOOZE = 15 * 60,             -- how long "quiet for a while" lasts
	-- (0.24.0) the capitals with a bank, by this build's map numbers (UiMap) : where the crafter's reminder comes
	CAPITALS = { [1453] = "Stormwind City", [1454] = "Orgrimmar", [1455] = "Ironforge", [1456] = "Thunder Bluff",
		[1457] = "Darnassus", [1458] = "Undercity" },
	REMIND_GAP = 30 * 60,         -- the crafter's reminder is not said again within this long, unless a request is new
	INVITE_LIFE = 3 * 86400,      -- an invite request (0.25.1) stays open this long unless the player joins first
	PROMOTION_LIFE = 14 * 86400,  -- a promotion request (0.32.0) stays open this long unless answered or the member rises
	PROMOTION_KEEP = 30 * 86400,  -- and an answered or lapsed one is kept this long after
	PROMOTION_PAUSE = 300,        -- after an officer's answer, a member asks again no sooner than this
	PROMOTE_WAIT = 20,            -- after Promote, the roster is given this long to show the new rank (then : unconfirmed)
	PROMOTE_WATCH = 120,          -- and is watched this much longer, without asking the game again
	ETA_WALK = 7,                 -- yards a second on foot (0.32.0's rough time to a call)
	ETA_MOUNT = 11.2,             -- on a riding mount ; a faster mount the player is on counts as itself
	ETA_MOUNT_LEVEL = 40,         -- from this level a rider is taken to have a mount
	BUSY_STALE = 15 * 60,         -- a window that never said it closed counts as closed after this long
	THREAT_CAUTION = 35, THREAT_SERIOUS = 55, THREAT_DEADLY = 75,
	KOS_MAX = 300,                -- names on the player's own kill-on-sight list
	KOS_SHARED = 25,              -- of which this many, the newest, are told to the guild
	KOS_REASON = 48,
	KOS_GUILDS = 10,              -- whole guilds one player may mark kill on sight, all of them told to the guild (0.48.0)
	KOS_GUILD_LIFE = 90 * 86400,  -- a guildmate's mark on a guild lasts this long ; one on a player 30 days
	-- 0.44.0, the kill-on-sight board (the user, 2026-12-23 : "this can probably be abused, but maybe we can make the
	-- points worth less for people who mark their own kos")
	KOS_POINTS = 3,               -- a kill of someone a guildmate put on the kill-on-sight list
	KOS_POINTS_OWN = 1,           -- of someone only the killer (or one of their alts) put there : marking to score pays little
	KOS_SCORE_GAP = 3600,         -- the same enemy scores for a player once in this long, so a willing victim is no farm
	AVOID_MAX = 150,              -- entries on the guild's avoid list (0.46.0)
	AVOID_REASON = 80,
	KOS_NEWS = 120,               -- a guildmate's kill heard within this long of it is said in chat ; older ones arrive quietly
	SCANNER_ROWS = 8, SCANNER_WIDTH = 236,
	-- Neutral places, where the watch and the calls that go out by themselves rest : the list a player starts
	-- with (theirs to change on the Places page of Settings). Names as an English client writes them.
	SAFE_PLACES = { "Booty Bay", "Ratchet", "Gadgetzan", "Everlook", "Steamwheedle Port", "Mudsprocket", "Nighthaven",
		"Cenarion Hold", "Light's Hope Chapel", "Thorium Point" },
	SAFE_PLACES_MAX = 40,
	SOUNDS_OWN_MAX = 12,          -- sound files of the player's own

	-- Guild messaging -------------------------------------------------------------------------------------
	PREFIX = "Dawnwatch",
	SEND_GAP = 1.05,              -- one message a second is the pace this client delivers reliably
	THROTTLE_WAIT = 3,
	HELD_RETRY = 2,
	DUPLICATE_WINDOW = 3,
	INBOUND_BURST = 30,           -- messages one sender may send at once before the rest are dropped
	INBOUND_PER_SECOND = 2,
	HELLO_DELAY_MIN = 6, HELLO_DELAY_MAX = 14,
	-- (0.24.1) the guild bank : after login a client asks once for fresher tabs (BANK_HELLO after the hello) ; one that
	-- hears a guildmate hold newer tabs asks within BANK_BEHIND_MIN..MAX seconds, unless someone as far behind asked
	BANK_HELLO = 10, BANK_BEHIND_MIN = 2, BANK_BEHIND_MAX = 12, BANK_BEHIND_FLOOR = 30,
	HELLO_REPLY_MIN = 2, HELLO_REPLY_MAX = 15,
	HELLO_REPLY_FLOOR = 30,       -- answer a hello at most this often
	SYNC_REPLY_MIN = 0.5, SYNC_REPLY_MAX = 4,
	SYNC_REPLY_FLOOR = 8,         -- re-announce the same thing at most this often
	PENDING_KEPT = 60,            -- a response to a call not yet heard of waits this long for the call

	-- Roster ----------------------------------------------------------------------------------------------
	NOTE_LETTERS = 80,            -- a private note about a guildmate is at most this long
	MAIN_BYTES = 48,              -- a main's name longer than this is not told : it must fit the hello whole

	-- Locations (opt-in) ----------------------------------------------------------------------------------
	LOCATION_CHECK = 5,
	LOCATION_MOVING = 20,         -- while moving, at most one position this often
	LOCATION_HEARTBEAT = 60,      -- standing still, one position this often
	LOCATION_TTL = 120,           -- a position older than this is gone
	LOCATION_MOVED = 0.004,       -- of the map's width : less than this is standing still

	-- Watch -----------------------------------------------------------------------------------------------
	WATCH_KEPT = 14 * 24 * 3600,
	WATCH_MAX = 200,
	ENCOUNTER_QUIET = 8,          -- after leaving combat, the same encounter goes on if combat resumes this soon

	-- Artisans --------------------------------------------------------------------------------------------
	SCAN_DELAY = 0.6,
	ARTISAN_ANSWER_FLOOR = 180,   -- the same profession is sent again at most this often
	ARTISAN_REQUEST_GAP = 3,      -- between two requests for recipes
	ARTISAN_DELTA_DELAY = 20,     -- new recipes are gathered this long before they are told
	ARTISAN_MAX_RECIPES = 900,
	ARTISAN_MODE = "f",           -- ask crafters for names and materials (f) or recipe numbers only (i)
	ARTISAN_DELTA_MAX = 6,        -- more new recipes than this are not told one by one (nor more than fit a message)
	LOCKPICKING = 633, PICK_LOCK = 1804,   -- the rogue's skill line and spell (classic's numbers)
	-- Auction prices (Features\Prices.lua)
	PRICE_ASK_DELAY = 2,          -- seconds gathering what a page wants before one question goes out
	PRICE_ASK_MAX = 12,           -- items in one question
	PRICE_ASK_AGAIN = 10 * 60,    -- an item is not asked about again sooner
	PRICE_KEEP_DAYS = 30,         -- a price heard is forgotten after this many days
	PRICE_KEEP_MAX = 3000,
	MASTER_SKILL = 300,           -- a profession at this skill makes a master (the top of this game's skills)
	MAX_LEVEL = 60,
	-- 0.43.1 (the user, 2026-12-22 : "lets disabel add member button and invite buttons sicne they are broken, and then
	-- maybe state that you must do /ginvite 'name'") : Add Member and every Invite button are off ; each place says to
	-- type /ginvite Name. true brings the Add a Member window (0.40.2's click invite) back once it works in the game.
	CLICK_INVITE = false,
	CUSTOM_PROFESSION = 999999,   -- the number recipes written by hand travel under
	CUSTOM_MAX = 40,

	-- Board -----------------------------------------------------------------------------------------------
	BOARD_POST_TTL = 7 * 24 * 3600,
	BOARD_CLOSED_KEPT = 24 * 3600,
	BOARD_MAX_OWN = 6,

	-- Field camps -----------------------------------------------------------------------------------------
	CAMP_TTL = 30 * 60,           -- a camp is gone this long after its last update
	CAMP_RANGE_YARDS = 1000,
	-- The names of the camp tiers : the grades of this game's own campfires, and one above them for a camp the
	-- guild builds up. Rename or add freely : only the number travels.
	CAMP_TIERS = { "Campfire", "Journeyman Campfire", "Expert Campfire", "War Camp" },
	-- How a cast that builds a camp is known : by its spell number, or by its name on an English client.
	-- fire = the tier of the fire it lights ; thing = what it adds to "what is ready".
	-- Leads only (another addon's list of spell names, docs\FINDINGS.md) : /dw diag prints what was really cast.
	CAMP_CASTS = {
		[818] = { fire = 1 }, [1307227] = { fire = 1 }, [1307252] = { fire = 2 }, [1307237] = { fire = 3 },
		[1307230] = { thing = "tent" }, [1307229] = { thing = "chair" },
	},
	CAMP_CAST_NAMES = {
		["Basic Campfire"] = { fire = 1 }, ["Bright Campfire"] = { fire = 1 }, ["Journeyman Campfire"] = { fire = 2 },
		["Expert Campfire"] = { fire = 3 }, ["Camp Tent"] = { thing = "tent" }, ["Camp Chair"] = { thing = "chair" },
	},
	-- What else this game lets a player put down at a camp (an iron oven, an anvil, a loom ...), by the spell that
	-- puts it down, and the word the camp's "ready" gives it. Asked for on 2026-11-23 ("automatically update the
	-- campfire if a guild member with dawnwatch puts something down, example, 'iron oven'"). The numbers are those
	-- of the tent and the chair above (13071xx to 13073xx) ; leads only, from ForeverAuras' list of spell names.
	CAMP_THINGS = {
		[1307172] = "alchemy lab", [1307174] = "workbench", [1307175] = "anvil", [1307176] = "arcane forge",
		[1307223] = "salvager", [1307226] = "iron oven", [1307234] = "lute", [1307239] = "banner",
		[1307240] = "banner", [1307242] = "fermenter", [1307243] = "field guide", [1307244] = "first aid kit",
		[1307245] = "fish bowl", [1307246] = "fishing hut", [1307247] = "fishing rack", [1307248] = "greenhouse",
		[1307251] = "incense", [1307254] = "lodestone", [1307255] = "loom", [1307257] = "feast",
		[1307259] = "mana well", [1307261] = "forge", [1307264] = "foundry", [1307265] = "plague lab",
		[1307266] = "reagent bot", [1307385] = "repair bot", [1307386] = "rock garden", [1307387] = "seed hybridizer",
		[1307391] = "sewing machine", [1307392] = "sharpening wheel", [1307393] = "spinning wheel", [1307395] = "tanning rack",
		[1307396] = "toxin study", [1307397] = "trapper's bench",
	},
	-- the same by name, on an English client, for a number not listed
	CAMP_THING_NAMES = {
		["Alchemy Laboratory"] = "alchemy lab", ["Anarchist's Workbench"] = "workbench", ["Anvil"] = "anvil",
		["Arcane Forge"] = "arcane forge", ["Arcane Salvager"] = "salvager", ["Iron Oven"] = "iron oven",
		["Enchanted Lute"] = "lute", ["Faction Banner"] = "banner", ["Fermenter"] = "fermenter",
		["Field Guide"] = "field guide", ["First Aid Kit"] = "first aid kit", ["Fish Bowl"] = "fish bowl",
		["Fishing Hut"] = "fishing hut", ["Fishing Rack"] = "fishing rack", ["Greenhouse"] = "greenhouse",
		["Incense Candle"] = "incense", ["Lodestone"] = "lodestone", ["Loom"] = "loom",
		["Cookie's Feast"] = "feast", ["Mana Well"] = "mana well", ["Master Forge"] = "forge",
		["Molten Foundry"] = "foundry", ["Plague Doctor's Laboratory"] = "plague lab", ["Reagent Bot"] = "reagent bot",
		["Repair Bot"] = "repair bot", ["Rock Garden"] = "rock garden", ["Seed Hybridizer"] = "seed hybridizer",
		["Sewing Machine"] = "sewing machine", ["Sharpening Wheel"] = "sharpening wheel", ["Spinning Wheel"] = "spinning wheel",
		["Tanning Rack"] = "tanning rack", ["Toxin Study"] = "toxin study", ["Trapper's Workbench"] = "trapper's bench",
	},
	-- Spells of the same names that light nothing : the Cooking recipes that make the kits ; and the recipes that
	-- make the things (AtlasLootClassic_Crafting's list names them as recipes).
	CAMP_NOT_CASTS = {
		[1229737] = true, [1283400] = true, [1291341] = true,
		[1263078] = true, [1263083] = true, [1263041] = true, [1263082] = true, [1263056] = true, [1263067] = true,
		[1230643] = true, [1229504] = true, [1263425] = true, [1263005] = true, [1230117] = true, [1230161] = true,
		[1263080] = true, [1262978] = true, [1230564] = true, [1263073] = true, [1263071] = true, [1263001] = true,
		[1230656] = true, [1263034] = true, [1262975] = true, [1263079] = true, [1230171] = true, [1263032] = true,
		[1263031] = true, [1262996] = true, [1229432] = true,
	},
	-- Sitting by a campfire puts a one-minute countdown on the player ("Welcoming Campfire") : a fire burns here.
	CAMP_SIT_AURAS = { 1229739 },
	CAMP_SAME_YARDS = 40,         -- a fire this close to a standing camp is that camp's fire
	CAMP_SAME_MAP = 0.012,        -- the same, in map widths, where yards cannot be trusted
	CAMP_REFRESH = 5 * 60,        -- while its owner sits by it, a camp is renewed this often
	CAMP_LEFT_YARDS = 150,        -- further than this from the camp is away from it
	CAMP_LEFT_MAP = 0.04,
	CAMP_LEFT_AFTER = 180,        -- away this long : a camp that was reported by itself is packed up by itself

	-- The plan (recipes to make) and its farm list -----------------------------------------------------------
	PLAN_MAX = 30,                -- recipes on a plan
	PLAN_WANTS_MAX = 30,          -- materials added by hand
	PLAN_DEPTH = 6,               -- how deep materials the player can make are broken down
	FARM_ROWS = 8,                -- lines of the farm list on screen
	FOUND_ZONES = 3,              -- zones named for "found before in"

	-- Recruiting (0.19.0) -----------------------------------------------------------------------------------
	ADS_MOST = 5,                 -- ads the officers keep
	POST_GAP = 15 * 60,           -- an ad posted in a channel this recently (by any officer) : Post asks twice
	POSTS_KEPT = 30,              -- channels whose last post is remembered
	WHO_GAP = 5,                  -- seconds between two /who scans of Dawnwatch's
	WHO_WAIT = 8,                 -- a scan the server has not answered after this long is given up
	PROSPECTS_MOST = 200,         -- potential members kept at most (one short line each)
	PROSPECTS_DAYS = 21,          -- one not seen again for this many days is forgotten
	WELCOME_RECENT = 10,          -- joins of this session kept for their Welcome links
	WELCOME_DAYS = 3,             -- News offers Welcome for a join this recent
	WELCOME_LINE = "Welcome to {guild}, {name}!",   -- said in guild chat when the player has written none of their own

	-- Window ----------------------------------------------------------------------------------------------
	HUB_WIDTH = 820, HUB_HEIGHT = 622,   -- the page's side ; the sidebar is added to the width
	SCALES = { 0.7, 0.85, 1.0, 1.15, 1.3, 1.5 },
}

ns.Config.CLASS_THEMES = {
	{"druid", "Druid", {.92, .57, .26}},
	{"hunter", "Hunter", {.54, .71, .32}},
	{"mage", "Mage", {.38, .76, .88}},
	{"paladin", "Paladin", {.91, .69, .34}},
	{"priest", "Priest", {.83, .87, .98}},
	{"rogue", "Rogue", {.735, .663, .862}},
	{"shaman", "Shaman", {.35, .53, .94}},
	{"warlock", "Warlock", {.77, .46, .74}},
	{"warrior", "Warrior", {.88, .47, .30}},
}
ns.Config.CLASS_THEME_BY_STYLE = {}
for _, theme in ipairs(ns.Config.CLASS_THEMES) do
	ns.Config.CLASS_THEME_BY_STYLE[theme[1]] = theme
end

-- What a player can change. Core\Store.lua fills in whatever is missing from the saved settings.
ns.DefaultSettings = {
	sound = true,                 -- sounds at all (each kind has its own switch on the Sounds page)
	soundChannel = "Master",      -- Master is heard with sound effects off ; SFX and Dialog follow those sliders
	soundFiles = {},              -- sound files of the player's own : { { name, file }, ... }
	snd_call = "raidwarning", snd_aid = "readycheck", snd_secured = "questdone",
	snd_contact = "pvpqueue", snd_kos = "alarm3", snd_deadly = "alarm2", snd_avoid = "raidwarning",
	sndOn_call = true, sndOn_aid = true, sndOn_secured = true, sndOn_contact = true, sndOn_kos = true, sndOn_deadly = true, sndOn_avoid = true,
	sndFrom_me = true,            -- a sound for enemies the player sees themselves
	sndFrom_group = true,         -- for enemies their party or raid reports
	sndFrom_guild = false,        -- for enemies the guild reports (in the player's own zone)
	speech = false,               -- say alerts aloud with the game's voice
	speechContact = "{class} nearby", speechKos = "Kill on sight, {name}",
	spy = true,                   -- watch for hostile players near : the list, the sounds
	spyChat = false,              -- a chat line for each enemy that comes near (one on a kill-on-sight list always gets one)
	spyKosOnly = false,           -- announce only those on a kill-on-sight list
	spyGrey = true,               -- no announcement for enemies far below the player's level
	spyQuietRest = true,          -- none in cities and inns
	spyQuietInstance = true,      -- none in instances and battlegrounds
	spyQuietTaxi = true,          -- none while the player rides a flight path
	spyQuietUnflagged = false,    -- none while the player's own PvP flag is down
	spyTell = true,               -- tell group and guild who the player sees (over Dawnwatch, not chat)
	spyHearGroup = true,          -- take what the party or raid sees
	spyHearGuild = true,          -- take what the guild sees
	spyHeardChat = true,          -- a chat line for what they see
	kosShare = true,              -- the newest of the player's kill-on-sight list is told to the guild
	kosGuild = true,              -- guildmates' kill-on-sight entries count as kill on sight here too
	kosAuto = true,               -- killed twice by the same player : they go on the list
	kosSayGroup = false,          -- say in party or raid chat when one of them is seen (a chat line by itself : opt-in)
	kosSayGuild = false,          -- the same in guild chat
	kosBoardChat = true,          -- a guildmate's kill-on-sight kill is said in chat (0.44.0)
	avoidWarn = true,             -- warn when someone on the guild's avoid list is in the group or invites (0.46.0)
	spyOffBattleground = true,    -- the watch rests in battlegrounds and arenas : no list, no sound, nothing told
	spyOffNeutral = true,         -- and in neutral places : the player's list of them, and sanctuaries
	rallyOffSafe = true,          -- no call goes out by itself there, and a death there counts towards none
	safePlaces = {},              -- the neutral places (filled from Config.SAFE_PLACES the first time)
	scanner = "near",             -- the small list of enemies near : always / near (while there are any) / hand (only when opened)
	scannerLock = false,
	scannerClick = "target",      -- a click on a name in the watch window : target / attack (target and attack) / page (the Watch page)
	scannerText = "normal",       -- its text size : small / normal / large
	scannerSort = "threat",       -- its order : threat / newest / level / name
	scannerBack = "solid",        -- its background : solid / faint / none
	scannerFit = true,            -- it shrinks to the names listed (off : it keeps the height it was dragged to)
	scannerPip = true,            -- its columns : the threat mark, the level, the class (or who reported), how long ago
	scannerLevel = true,
	scannerClass = true,
	scannerAge = false,
	banner = true,                -- the banner of an incoming call
	chatLine = true,              -- the chat line of an incoming call
	nativeWaypoint = true,        -- Show on Map also sets the game's own map pin
	rallyLifetime = ns.Config.RALLY_LIFETIME,
	deathAsk = "never",           -- ask whether to call after a death : never / seen (only when hostile players were seen) / always
	shareLocation = false,        -- opt-in
	shareProfile = false,         -- opt-in
	sharePlayed = false,          -- opt-in (0.43.0) : levelling times by time played, beside the hello
	shareRecipes = true,          -- recipes read from the player's own profession book are told to the guild
	requestNotice = true,         -- a chat line when a crafting request is asked of the player, or is one the player can make
	eventNotice = true,           -- a chat line when a guildmate posts an event
	pollNotice = true,            -- a chat line when a guildmate starts a poll
	bankNotice = true,            -- for officers : a chat line when a guildmate asks the bank for something
	useGargul = true,             -- (0.31.0) write down what Gargul hands out in the guild's raids, for the loot history
	shareLoot = true,             -- (0.37.0) send the rare and better items found in dungeons and raids to the guild's loot history
	-- where each kind of line nobody asked for goes (0.23.0, Settings, Chat Box) : "main" (the main chat tab), "off", or
	-- the name of a chat tab ; one whose tab is not open goes to the main tab (Core.lua, ns.Chatbox)
	chatCalls = "main", chatEnemies = "main", chatAsks = "main", chatNews = "main", chatOwn = "main", chatUpdates = "main",
	-- (0.24.0, Settings, Notices) a call that comes while the player is busy : no banner, no warning, the bell has it
	quietInstance = true, quietBattleground = true, quietAuction = true, quietMail = true, quietBank = true,
	quietTrade = true, quietCombat = false,
	quietLater = true,            -- when a moment that passes is over, the call's banner shows if the call is still open
	bell = true,                  -- the notice bell beside the minimap
	bellSound = true,             -- a soft click when something comes to the bell
	remindCity = true,            -- requests the player can make : the bell says so on arriving in a capital with a bank
	remindBank = true,            -- ... and when the player opens their bank
	remindVault = true,           -- bank requests waiting, for officers and bankers : at the guild vault or in a capital
	remindPromotions = true,      -- promotion requests (0.32.0), for officers : on the bell when one comes
	remindInvites = true,         -- invite requests (0.25.1), for whoever's rank can invite : on the bell when one comes
	mapPins = true,               -- Dawnwatch's pins on the world map (off : only a place asked to be shown)
	useTrueSpy = true,            -- read TrueSpy's kill-on-sight list and records, when TrueSpy is there
	useKinFolk = true,            -- read the recipes KinFolk knows of guildmates, when KinFolk is there
	useAttune = true,             -- read who is attuned to what from Attune, when Attune is there
	useBagnon = true,             -- count the bank (and the player's other characters) as Bagnon last saw them
	useAuctionator = true,        -- read auction prices from Auctionator
	shareGear = true,             -- tell the guild what the player wears (Features\Gear.lua)
	shareAttune = true,           -- tell the guild what Attune knows of the player's attunements (or, without Attune, the attunement quests done)
	achieveNotice = true,         -- a chat line when a guildmate earns an achievement while the player is online
	sharePrices = true,           -- ask other Dawnwatch users of the same server type for fresher prices, and answer them
	campAuto = "auto",            -- lighting a campfire : auto (report it), ask (open the report), off
	campSpot = true,              -- sitting down by a fire nobody has reported puts it on the guild's map
	campLeave = true,             -- a camp reported by itself is packed up when its owner walks away
	rallyCount = true,            -- the draft counts the enemies in view and picks the one aiming at the player
	rallyRepeat = true,           -- killed twice by the same hostile player : the call goes out by itself
	rallyFollow = true,           -- an open call's enemy count follows what is seen
	secureOffer = true,           -- ask whether the area is secured when no enemy has been seen for a while
	rallyChat = false,            -- a call is also said in guild chat (for guildmates without Dawnwatch)
	rallyQuick = false,           -- Send needs one click, not two
	farmTracker = true,           -- the farm list on screen while something is still missing
	farmNotice = true,            -- a chat line and a sound when a material is complete
	campRangeGate = true,         -- show camps only within CAMP_RANGE_YARDS (needs the world conversion)
	minimapButton = true,         -- the button on the minimap's rim
	christmas = "snow",           -- the Christmas look round the hub, 1 December to 6 January (UI\Christmas.lua) : snow (falling
	                              -- snow and Santa's sleigh), flakes (snow only), sleigh (sleigh only), still (neither) or off ;
	                              -- from 27 December the New Year look, its confetti and fireworks by the same choice
	heraldry = true,              -- Crimson Hall: top-wrapped ribbons and shared page trim
	look = "stone",               -- the windows, made of the game's own frames and buttons : stone (Dark stone, the pages
	                              -- on the game's dark stone) or game (Parchment, the pages on its parchment). The plain
	                              -- style (flat colour) was taken out in 0.20.1 ; a saved "plain" reads as stone
	lookStoneOnce = true,         -- the one move of every saved style to Dark stone (0.20.1) is made (Store.Load)
	bannerArt = "dawn",           -- the band at the top of the hub : dawn (window style default), theramore (Theramore at dawn),
	                              -- sun (the old crimson sunrise), plain (no picture), own (the player's own picture, bannerFile)
	bannerFile = "",              -- the player's own picture : a file (see Config.BANNER_FOLDER) or a game file's number
	bannerShape = 8,              -- its width over its height (8 : 1024 x 128) ; 0 : stretched over the band
	bannerShift = 0.5,            -- which part of a picture taller than the band shows : 0 its top, 1 its bottom
	bannerShade = 0,              -- how much darker the picture is drawn, 0 to 0.8, so that the names stand out
	bannerNames = {},             -- the names over the band, per guild : { [guild] = { name, place } } (Hub.Names)
	scale = 1.0,                  -- the hub's zoom (Look : Window size ; Ctrl and the wheel on its grip)
	textSize = 0,                 -- every Dawnwatch text : -1 smaller, 0 as made, 1 larger, 2 largest
	devMode = false,              -- officers : the Versions page (everyone's version, the version on CurseForge)
	welcomeOffer = true,          -- a chat line with a Welcome link when someone joins the guild (nothing is said without the click)
	welcomeText = "",             -- the player's own welcome line ; "" : Config.WELCOME_LINE
	prospects = false,            -- officers : keep guildless players a /who shows as potential members
	prospectLevel = 10,           -- the lowest level kept
	prospectZone = "",            -- what Scan asks for : "" every zone in turn, "here" the zone the player is in
	keyOpen = "J",                -- the key that opens Dawnwatch ("" : none) ; a temporary binding, never saved in the game's
	keyGuild = "SHIFT-J",         -- the key that opens the game's guild window ("" : none)
	lastTab = "home",
}
