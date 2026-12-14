-- Dawnwatch: bridges to other addons. Each is used when it is there and never needed : Dawnwatch runs the same
-- without any of them. Everything read from another addon is checked, and a call into one is made so that an
-- error over there cannot become an error here.
--
--   OpenMap   has an interface for other addons (OpenMapAPI, its API.lua). Dawnwatch asks it where a place lies
--             on its stitched world map, so that pins show over all of it ; glides the map to a place shown ;
--             and puts one switch into OpenMap's own menu.
--   TrueSpy   has no interface for other addons. Dawnwatch reads, and never writes, what TrueSpy keeps of an
--             enemy in its saved data : whether they are on the kill-on-sight list and the wins and losses.
--   KinFolk   has no interface for other addons. Dawnwatch reads, and never writes, the recipes KinFolk has
--             learned of guildmates, so that Artisans also names crafters who run KinFolk and not Dawnwatch ; and
--             (0.20.0) its guild bank : the vault slot by slot, its list of what the bank holds, and its bank
--             requests, shown on the Bank pages beside Dawnwatch's own.
--             What is read stays on this computer : it is never sent on Dawnwatch's channel.
--   Bagnon    its BagBrother part keeps every character's bags and bank in its saved data (BrotherBags).
--             Dawnwatch reads, and never writes, it : the bank as last seen, and what the player's other
--             characters carry. Stays on this computer.
--   Attune    has no interface for other addons. Dawnwatch reads, and never writes, what Attune keeps of each
--             character it knows (Attune_DB.toons : the player's own and the guildmates its survey heard) and
--             its list of attunements (Attune_Data.attunes). Stays on this computer.
--   Auctionator  has an interface for other addons (Auctionator.API.v1) : an item's lowest buyout as last
--             seen, and how many days ago. Its prices are what Dawnwatch tells other users who ask
--             (Features\Prices.lua), and nothing else of it. The Plan page also puts what the player is short
--             of on a shopping list of Dawnwatch's own name, when the player clicks for it.
--
-- The two that are only read can change their saved data's layout in any version. What is read here was seen in
-- TrueSpy 1.5.7 and KinFolk 0.18.21 and 0.18.30 (which moved what guildmates told it from `guilds` to `community`) ;
-- where the layout is not as expected, the bridge finds nothing, quietly.
local ADDON, ns = ...

local Config, U, Compat, Store = ns.Config, ns.Util, ns.Compat, ns.Store
local Try, Plain = Compat.Try, Compat.Plain

local Bridges = ns.Part("Bridges")

local function Global(name)
	local value = rawget(_G, name)
	if Compat.IsSecret(value) then return nil end
	return value
end

local function Loaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then return Plain(Try(C_AddOns.IsAddOnLoaded, name)) == true end
	return false
end

------------------------------------------------------------------------------------------------------------
-- OpenMap

local function OpenMap()
	local api = Global("OpenMapAPI")
	if type(api) ~= "table" or api.major ~= 1 or type(api.IsStitched) ~= "function" then return nil end
	return api
end

function Bridges.HasOpenMap()
	return OpenMap() ~= nil
end

-- Is the world map showing OpenMap's stitched world now ?
function Bridges.Stitched()
	local api = OpenMap()
	return api ~= nil and Plain(Try(api.IsStitched)) == true
end

-- Where a place lies on the canvas of the map on screen, as OpenMap draws it : x, y in the rectangle of the map
-- underneath (0..1, and beyond it : the stitched view shows past that map). nil when OpenMap's map is not up,
-- or does not hold the place.
function Bridges.StitchedPoint(site, viewed)
	local api = OpenMap()
	if not api or type(viewed) ~= "number" or not Bridges.Stitched() then return nil end
	local u, v = Try(api.WorldFromMap, site.map, site.x, site.y)
	if type(u) ~= "number" or type(v) ~= "number" then return nil end
	local x, y = Try(api.MapFromWorld, viewed, u, v)
	if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then return nil end
	return x, y
end

-- The frame level OpenMap's art reaches on the canvas ; a pin must stand above it to be seen. nil without it.
function Bridges.ArtLevel()
	local api = OpenMap()
	if not api or not Bridges.Stitched() then return nil end
	local level = tonumber(Plain(Try(api.ArtTopLevel)))
	if level and level > 0 and level < 9000 then return level end
	return nil
end

-- Glide OpenMap's map to a place. false when its map is not up or does not hold the place.
function Bridges.GlideTo(site)
	local api = OpenMap()
	if not api or not Bridges.Stitched() then return false end
	local u, v = Try(api.WorldFromMap, site.map, site.x, site.y)
	if type(u) ~= "number" or type(v) ~= "number" then return false end
	return Plain(Try(api.ShowWorld, u, v)) == true
end

local function HookOpenMap()
	local api = OpenMap()
	if not api or Bridges.openMapHooked then return end
	Bridges.openMapHooked = true
	local function Again() ns.Fire("PINS_CHANGED") end
	if type(api.RegisterCallback) == "function" then
		pcall(api.RegisterCallback, "Dawnwatch", "OpenMap_StitchedChanged", Again)
		pcall(api.RegisterCallback, "Dawnwatch", "OpenMap_ViewChanged", Again)
	end
	if type(api.RegisterMenuToggle) == "function" then
		pcall(api.RegisterMenuToggle, "Dawnwatch", {
			id = "pins", label = "Dawnwatch: calls, camps and guildmates", icon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon",
			get = function() return Store.Setting("mapPins") ~= false end,
			set = function(on) Store.Set("mapPins", on and true or false) end,
		})
	end
end

------------------------------------------------------------------------------------------------------------
-- TrueSpy (read only)

local function SpyRealm()
	if Store.Setting("useTrueSpy") == false then return nil end
	local db = Global("TrueSpyDB")
	if type(db) ~= "table" or type(db.realms) ~= "table" then return nil end
	local realm = Plain(Try(GetRealmName))
	local data = type(realm) == "string" and db.realms[realm] or nil
	if type(data) ~= "table" then return nil end
	return data
end

function Bridges.HasTrueSpy()
	return type(Global("TrueSpyDB")) == "table" or Loaded("TrueSpy")
end

-- What TrueSpy keeps of an enemy, by the name as Dawnwatch has it : { kos, reason, wins, losses }, or nil when
-- TrueSpy is not there or knows nothing of them.
function Bridges.SpyRecord(name)
	local data = SpyRealm()
	if not data or type(name) ~= "string" or name == "" then return nil end
	local kos = type(data.kos) == "table" and data.kos[name] or nil
	local past = type(data.history) == "table" and data.history[name] or nil
	if type(kos) ~= "table" then kos = nil end
	if type(past) ~= "table" then past = nil end
	if not kos and not past then return nil end
	local wins, losses = past and tonumber(past.wins) or 0, past and tonumber(past.losses) or 0
	if not kos and wins == 0 and losses == 0 then return nil end
	return { kos = kos ~= nil, reason = kos and type(kos.reason) == "string" and U.Clean(kos.reason, 60) or "", wins = wins or 0, losses = losses or 0 }
end

-- Everything TrueSpy keeps for this realm that Dawnwatch can take over, checked : { kos = { [name] = { reason,
-- added } }, ignored = { name, ... }, records = { [name] = { wins, losses } } }, or nil. For the import.
function Bridges.SpyLists()
	local data = SpyRealm()
	if not data then return nil end
	local out = { kos = {}, ignored = {}, records = {} }
	for name, entry in pairs(type(data.kos) == "table" and data.kos or {}) do
		name = type(name) == "string" and U.Name(U.Clean(name, 40)) or nil
		if name and type(entry) == "table" then
			out.kos[name] = { reason = type(entry.reason) == "string" and U.Clean(entry.reason, 48) or "", added = tonumber(entry.added) }
		end
	end
	for name, on in pairs(type(data.ignore) == "table" and data.ignore or {}) do
		name = type(name) == "string" and U.Name(U.Clean(name, 40)) or nil
		if name and on then out.ignored[#out.ignored + 1] = name end
	end
	for name, past in pairs(type(data.history) == "table" and data.history or {}) do
		name = type(name) == "string" and U.Name(U.Clean(name, 40)) or nil
		local wins, losses = type(past) == "table" and tonumber(past.wins) or 0, type(past) == "table" and tonumber(past.losses) or 0
		if name and (wins > 0 or losses > 0) then out.records[name] = { wins = math.floor(wins), losses = math.floor(losses) } end
	end
	return out
end

function Bridges.IsKos(name)
	local record = Bridges.SpyRecord(name)
	return record ~= nil and record.kos
end

-- "TrueSpy: kill on sight (camped the bridge). You won 2, lost 5." ; nil when there is nothing to say.
function Bridges.SpyText(name)
	local record = Bridges.SpyRecord(name)
	if not record then return nil end
	local parts = {}
	if record.kos then parts[#parts + 1] = "kill on sight" .. (record.reason ~= "" and (" (" .. record.reason .. ")") or "") end
	if record.wins > 0 or record.losses > 0 then parts[#parts + 1] = "you won " .. record.wins .. ", lost " .. record.losses end
	return "TrueSpy: " .. table.concat(parts, "; ") .. "."
end

-- Open TrueSpy's own window, the way its slash command does. Only ever from a click.
function Bridges.OpenTrueSpy()
	local run = type(SlashCmdList) == "table" and SlashCmdList["TRUESPY"] or nil
	if type(run) ~= "function" then return false end
	return (pcall(run, ""))
end

------------------------------------------------------------------------------------------------------------
-- KinFolk (read only)

local kin = { at = -1000, list = {}, mark = "" }

-- The table KinFolk keeps for the player's guild, in one of its own tables (`which`) : it names it
-- "Guild Name@Realm".
local function KinTable(which)
	if Store.Setting("useKinFolk") == false then return nil end
	local db, guild = Global("KinFolkDB"), ns.Guild()
	if type(db) ~= "table" or type(db[which]) ~= "table" or not guild then return nil end
	local realm = Plain(Try(GetRealmName))
	local exact = type(realm) == "string" and db[which][guild .. "@" .. realm] or nil
	if type(exact) == "table" then return exact end
	local found, count = nil, 0
	for key, data in pairs(db[which]) do
		if type(key) == "string" and type(data) == "table" and key:sub(1, #guild + 1) == guild .. "@" then found, count = data, count + 1 end
	end
	if count == 1 then return found end
	return nil
end

-- Where KinFolk keeps what guildmates told it (recipes, the bank) : `community` since about 0.18.30 (seen in
-- 0.18.30), `guilds` before (seen in 0.18.21).
local function KinGuild()
	local shared = KinTable("community")
	if shared and (type(shared.crafters) == "table" or type(shared.bankRequests) == "table") then return shared end
	return KinTable("guilds")
end

function Bridges.HasKinFolk()
	return type(Global("KinFolkDB")) == "table" or Loaded("KinFolk")
end

-- What KinFolk knows of guildmates' recipes : { { name, prof, skill, recipes = { "Recipe Name", ... } }, ... }.
-- Read at most once in a while ; names and texts are cleaned as anything from outside is.
function Bridges.KinFolkCrafters()
	local now = ns.Uptime()
	if now - kin.at < 60 then return kin.list end
	kin.at = now
	local out, total = {}, 0
	local guild = KinGuild()
	local crafters = guild and guild.crafters
	if type(crafters) == "table" then
		for _, crafter in pairs(crafters) do
			local name = type(crafter) == "table" and type(crafter.name) == "string" and U.Name(U.Clean(crafter.name, 40)) or nil
			if name and type(crafter.professions) == "table" and #out < 400 then
				for prof, entry in pairs(crafter.professions) do
					if type(prof) == "string" and type(entry) == "table" and type(entry.recipes) == "table" then
						local recipes = {}
						for _, recipe in ipairs(entry.recipes) do
							if type(recipe) == "string" and #recipes < 600 then
								local clean = U.Clean(recipe, 48)
								if clean ~= "" then recipes[#recipes + 1] = clean end
							end
						end
						if #recipes > 0 then
							out[#out + 1] = { name = name, prof = U.Clean(prof, 24), skill = tonumber(entry.skill) or 0, recipes = recipes }
							total = total + #recipes
						end
					end
				end
			end
		end
	end
	local mark = #out .. ":" .. total
	if mark ~= kin.mark then
		kin.mark, kin.list = mark, out
		ns.Fire("BRIDGES_CHANGED", "KinFolk")
	else
		kin.list = out
	end
	return kin.list
end

-- Has what KinFolk knows changed since it was last asked for ? (Artisans builds its index again when it has.)
function Bridges.KinFolkMark()
	Bridges.KinFolkCrafters()
	return kin.mark
end

-- KinFolk's guild bank (0.20.0 ; its layout as seen in KinFolk 0.18.30), read only and kept on this computer :
--   bankLayout   { at, by, tabs = { [n] = { tab, name, slots = { [slot] = { l = link, c = count } } } } } : the vault
--                slot by slot, as the last of the guild's bankers or officers with KinFolk read it
--   bankStock    { at, by, items = { [item name] = { id, c } } } : the list of what it holds, which KinFolk shares
--                with everyone
--   bankRequests { [id] = { id, by, item, itemID, amount, reason, state, at, decidedAt, decider, note } }, state
--                waiting, approved, declined, given or cancelled
-- Returns { layout = { at, by, tabs = { [n] = { name, slots = { [slot] = { item, count, link } }, items } } } or nil,
--           stock = { at, by, items = { [item] = count }, names = { [item] = name } } or nil,
--           requests = { { id, by, item, itemId, amount, reason, state, at, decided, decider, note }, ... } (oldest
--           first) }. Read at most every half minute ; whatever is not as expected is passed over.
local kinBank = { at = -1000, data = { requests = {} }, mark = "" }
local KIN_STATES = { waiting = true, approved = true, declined = true, given = true, cancelled = true }

-- An item's number and its link ("item:2840:..."), from a link or an item string.
local function KinItem(value)
	if type(value) ~= "string" or Compat.IsSecret(value) then return nil end
	local link = value:match("|H(item:[%d:%-]+)|h") or value:match("^(item:[%d:%-]+)")
	local item = link and tonumber(link:match("^item:(%d+)"))
	if not item or item < 1 then return nil end
	return item, link
end

local function Stamp(value)
	value = tonumber(value)
	return value and value > 0 and value < 4e9 and math.floor(value) or nil
end

local function Who(value)
	if type(value) ~= "string" or Compat.IsSecret(value) then return nil end
	local name = U.Name(U.Clean(value, 40))
	return name ~= "" and name or nil
end

local function Words(value, letters)
	if type(value) ~= "string" or Compat.IsSecret(value) then return "" end
	return U.Clean(value, letters)
end

local function KinLayout(layout)
	if type(layout) ~= "table" or type(layout.tabs) ~= "table" or not Stamp(layout.at) then return nil end
	local tabs = {}
	for key, tab in pairs(layout.tabs) do
		local number = type(tab) == "table" and tonumber(tab.tab or key) or nil
		if number and number >= 1 and number <= 8 and number == math.floor(number) and type(tab.slots) == "table" then
			local slots, items, sound = {}, {}, true
			for slot, held in pairs(tab.slots) do
				local item, link = KinItem(type(held) == "table" and held.l or nil)
				local count = type(held) == "table" and tonumber(held.c) or nil
				if type(slot) ~= "number" or slot < 1 or slot > 98 or not item or not count or count < 1 then
					sound = false
					break
				end
				count = math.floor(count)
				slots[slot] = { item = item, count = count, link = link }
				items[item] = (items[item] or 0) + count
			end
			if sound then tabs[number] = { name = Words(tab.name, 16), slots = slots, items = items } end
		end
	end
	if not next(tabs) then return nil end
	return { at = Stamp(layout.at), by = Who(layout.by) or "", tabs = tabs }
end

local function KinStock(stock)
	if type(stock) ~= "table" or type(stock.items) ~= "table" or not Stamp(stock.at) then return nil end
	local items, names = {}, {}
	for name, entry in pairs(stock.items) do
		local item = type(entry) == "table" and tonumber(entry.id) or nil
		local count = type(entry) == "table" and tonumber(entry.c) or nil
		if item and item >= 1 and count and count >= 1 and type(name) == "string" then
			item = math.floor(item)
			items[item] = (items[item] or 0) + math.floor(count)
			names[item] = Words(name, 48)
		end
	end
	if not next(items) then return nil end
	return { at = Stamp(stock.at), by = Who(stock.by) or "", items = items, names = names }
end

local function KinRequests(requests)
	local out = {}
	if type(requests) ~= "table" then return out end
	for key, request in pairs(requests) do
		if type(request) == "table" and #out < 200 then
			local by, at, item, amount = Who(request.by), Stamp(request.at), Words(request.item, 48), tonumber(request.amount)
			if by and at and item ~= "" and amount and KIN_STATES[request.state] then
				out[#out + 1] = {
					id = Words(tostring(request.id or key), 60), by = by, item = item, itemId = math.max(0, math.floor(tonumber(request.itemID) or 0)),
					amount = U.Clamp(math.floor(amount), 1, 9999), reason = Words(request.reason, 100), state = request.state, at = at,
					decided = Stamp(request.decidedAt), decider = Who(request.decider) or "", note = Words(request.note, 100),
				}
			end
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.id < b.id
	end)
	return out
end

function Bridges.KinFolkBank()
	local now = ns.Uptime()
	if now - kinBank.at < 30 then return kinBank.data end
	kinBank.at = now
	local guild = KinGuild()
	local out = { requests = {} }
	if guild then
		out.layout, out.stock, out.requests = KinLayout(guild.bankLayout), KinStock(guild.bankStock), KinRequests(guild.bankRequests)
	end
	local states = {}
	for _, request in ipairs(out.requests) do states[#states + 1] = request.id .. "=" .. request.state end
	local mark = (out.layout and (out.layout.at .. ":" .. U.Count(out.layout.tabs)) or "-") .. "|" .. (out.stock and out.stock.at or "-") .. "|" .. table.concat(states, ",")
	kinBank.data = out
	if mark ~= kinBank.mark then
		kinBank.mark = mark
		ns.Fire("BRIDGES_CHANGED", "KinFolkBank")
	end
	return out
end

------------------------------------------------------------------------------------------------------------
-- Bagnon (its BagBrother part). Seen in Bagnon 12.1.12 :
--   BrotherBags[realm][character][bag] = { items = { [slot] = "item" | "item;count" | "item:...;count" } }
-- On this game BagBrother keeps every character under the realm "forever", named "First Last" as Dawnwatch
-- names them ; elsewhere under the realm's name. Bags 0 to 4 are the bags ; -1, -3 and above 4 the bank.
-- A key ending in * is a guild's bank, which is the Bank page's business, not counted here.

local stored = { at = -1000, others = {} }

local function BagRealm()
	if Store.Setting("useBagnon") == false then return nil end
	local data = Global("BrotherBags")
	if type(data) ~= "table" then return nil end
	if type(data.forever) == "table" then return data.forever end
	local realm = Plain(Try(GetNormalizedRealmName)) or Plain(Try(GetRealmName))
	return type(realm) == "string" and type(data[realm]) == "table" and data[realm] or nil
end

local function Tally(record, into)
	local bagCount = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")) or tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
	for bag, data in pairs(record) do
		if type(bag) == "number" and type(data) == "table" and type(data.items) == "table" then
			local where = (bag == -1 or bag == -3 or bag > bagCount) and into.bank or into.bags
			for _, entry in pairs(data.items) do
				if type(entry) == "string" then
					local item = tonumber(entry:match("^(%d+)"))
					if item then where[item] = (where[item] or 0) + U.Clamp(tonumber(entry:match(";(%d+)$")) or 1, 1, 100000) end
				end
			end
		end
	end
end

-- Worked out at most every few seconds : this character's bags and bank, and the others' together.
local function Stored()
	local now = ns.Uptime()
	if now - stored.at < 5 then return stored end
	stored.at, stored.mine, stored.others, stored.characters = now, nil, {}, 0
	local realm, me = BagRealm(), ns.Me()
	if realm and me then
		for owner, record in pairs(realm) do
			if type(owner) == "string" and type(record) == "table" and not owner:find("%*$") then
				local tally = { bags = {}, bank = {} }
				Tally(record, tally)
				if owner == me then
					stored.mine = tally
				else
					stored.characters = stored.characters + 1
					for _, part in ipairs({ tally.bags, tally.bank }) do
						for item, count in pairs(part) do stored.others[item] = (stored.others[item] or 0) + count end
					end
				end
			end
		end
	end
	return stored
end

-- What KinFolk recorded of the guild's members (0.34.0, for the paths ; read as KinFolk 0.18.36 keeps it, the user's
-- guild's own data looked at for its layout only). An officer's KinFolk holds the most : the member records and the
-- officers' follow-ups (`guilds`, officers' copies) and the path's ticks every member's KinFolk shares (`community`).
-- Only those in Dawnwatch's roster now, matched by whole name whatever the capitals :
--   { { name, joined, how, rank, rankAt, welcomedAt, welcomedBy, ticks = { [letter] = at } }, ... }, or nil and why.
--   how      g the game's guild log, t a date an officer typed, s KinFolk saw them come, f they were already there
--            when KinFolk first looked (joined is then the latest they can have come)
--   rank     the rank the member holds now, and since when (their last change of rank to it), when KinFolk saw it
--   welcomed an officer's "Say hello" follow-up done, or the member marked contacted ; the first of them
--   ticks    KinFolk's own path steps (Bridges.KIN_STEPS), with an officer's change to one (on or off) over it
Bridges.KIN_STEPS = { event = "E", trial = "T", raid = "R", regular = "G", ev2 = "V", raid3 = "N", prof300 = "P", bank3 = "B",
	needs = "C", goals = "O" }
local KIN_HOW = { game = "g", typed = "t", seen = "s" }

function Bridges.KinFolkMembers()
	if Store.Setting("useKinFolk") == false then return nil, "Reading KinFolk is off (Settings: KinFolk, read what it knows of the guild)." end
	if type(Global("KinFolkDB")) ~= "table" then return nil, "KinFolk is not loaded: enable it in the game's addon list, log in, then import." end
	local officers, shared = KinTable("guilds"), KinTable("community")
	local records = type(officers) == "table" and type(officers.members) == "table" and officers.members or nil
	if not records then return nil, "KinFolk has no member records of this guild here (an officer's KinFolk keeps them)." end
	local auto = type(shared) == "table" and type(shared.pathAuto) == "table" and shared.pathAuto or {}
	local set = type(shared) == "table" and type(shared.pathSet) == "table" and shared.pathSet or {}
	local roster = {}
	for _, member in ipairs(ns.Roster.List()) do roster[U.Fold(member.name)] = member end
	if not next(roster) then return nil, "The guild's roster is not read yet: open the Members page, then try again." end
	local now = ns.Now()
	local function When(value)
		value = tonumber(Plain(value))
		if value and value > 1000000000 and value <= now + 86400 then return math.floor(value) end
		return nil
	end
	local function Name(text) return type(text) == "string" and U.Clean(text, 48) ~= "" and U.Clean(text, 48) or nil end
	-- the officers' follow-ups : the first "Say hello" done for each member, not one KinFolk closed as missed
	local hellos = {}
	for _, task in pairs(type(officers.tasks) == "table" and officers.tasks or {}) do
		if type(task) == "table" and task.auto == "follow" and type(task.link) == "table" and type(task.link.key) == "string"
			and type(task.done) == "table" and not task.done.missed then
			local at, key = When(task.done.at), U.Fold(task.link.key)
			if at and (not hellos[key] or at < hellos[key].at) then
				hellos[key] = { at = at, by = task.done.by ~= "KinFolk" and Name(task.done.by) or nil }
			end
		end
	end
	local out = {}
	for key, record in pairs(records) do
		local member = type(key) == "string" and type(record) == "table" and roster[U.Fold(type(record.name) == "string" and record.name or key)]
		if member then
			local item = { name = member.name, ticks = {}, changes = {} }
			local steps = type(auto[key]) == "table" and auto[key] or {}
			local fromLog = type(steps.join) == "table" and When(steps.join.at) or nil
			local joined = When(record.joined)
			if joined and record.joinSource == "typed" then
				item.joined, item.how = joined, "t"
			elseif joined or fromLog then
				item.joined = math.min(joined or fromLog, fromLog or joined)
				item.how = KIN_HOW[record.joinSource] or "g"
			elseif When(record.firstSeen) then
				item.joined, item.how = When(record.firstSeen), "f"
			end
			-- the rank they hold now, since their last move to it
			if type(record.ranks) == "table" then
				local best
				for _, change in ipairs(record.ranks) do
					local at = type(change) == "table" and When(change.at)
					if at and type(change.to) == "string" and U.Fold(change.to) == U.Fold(member.rank or "") and (not best or at > best) then best = at end
				end
				if best then item.rank, item.rankAt = member.rank, best end
				-- 0.36.0 : the latest changes an officer is named for, newest first, to share
				local named = {}
				for _, change in ipairs(record.ranks) do
					local at = type(change) == "table" and When(change.at)
					if at and type(change.to) == "string" and Name(change.by) and #named < 60 then
						named[#named + 1] = { at = at, up = change.kind ~= "demote", to = U.Clean(change.to, 32), by = Name(change.by) }
					end
				end
				table.sort(named, function(a, b) return a.at > b.at end)
				for index = 1, math.min(3, #named) do item.changes[index] = named[index] end
			end
			item.invitedBy = Name(record.invitedBy)
			local contacted = type(record.contacted) == "table" and When(record.contacted.at)
			local hello = hellos[U.Fold(key)]
			if contacted and (not hello or contacted <= hello.at) then
				item.welcomedAt, item.welcomedBy = contacted, Name(record.contacted.by)
			elseif hello then
				item.welcomedAt, item.welcomedBy = hello.at, hello.by
			end
			for step, letter in pairs(Bridges.KIN_STEPS) do
				local tick = type(steps[step]) == "table" and When(steps[step].at) or nil
				local changed = type(set[key]) == "table" and type(set[key][step]) == "table" and set[key][step]
				if changed and changed.o == 0 then
					tick = nil
				elseif changed and changed.o == 1 then
					tick = When(changed.at) or tick
				end
				if tick then item.ticks[letter] = tick end
			end
			if item.joined or item.welcomedAt or item.rankAt or next(item.ticks) or item.invitedBy or #item.changes > 0 then out[#out + 1] = item end
		end
	end
	table.sort(out, function(a, b) return U.Fold(a.name) < U.Fold(b.name) end)
	return out
end

-- Everything KinFolk recorded of who came and went (0.36.0, for the guild's history : Features\History.lua), former
-- members too, read as KinFolk 0.18.36 keeps it in an officer's copy :
--   { { name, joined, joinHow ("g" the game's log, "s" KinFolk saw them come, "t" an officer typed it), invitedBy,
--       ranks = { { at, to, up, by }, ... }, left = { at, how = "q" | "r", by } }, ... }, or nil when there is none.
-- KinFolk does not keep when an invitation was made, only who made it.
function Bridges.KinFolkHistory()
	if Store.Setting("useKinFolk") == false or type(Global("KinFolkDB")) ~= "table" then return nil end
	local officers = KinTable("guilds")
	local records = type(officers) == "table" and type(officers.members) == "table" and officers.members or nil
	if not records then return nil end
	local now = ns.Now()
	local function When(value)
		value = tonumber(Plain(value))
		if value and value > 1000000000 and value <= now + 86400 then return math.floor(value) end
		return nil
	end
	local function Name(text)
		if type(text) ~= "string" then return nil end
		local name = U.Name(U.Clean(text, 48))
		return name ~= "" and name or nil
	end
	local out = {}
	for key, record in pairs(records) do
		local name = type(record) == "table" and Name(type(record.name) == "string" and record.name or (type(key) == "string" and key or nil))
		if name and #out < 3000 then
			local item = { name = name, ranks = {} }
			local joined = When(record.joined)
			if joined then item.joined, item.joinHow = joined, KIN_HOW[record.joinSource] or "g" end
			item.invitedBy = Name(record.invitedBy)
			if type(record.ranks) == "table" then
				for _, change in ipairs(record.ranks) do
					local at = type(change) == "table" and When(change.at)
					local to = at and type(change.to) == "string" and U.Clean(change.to, 32) or ""
					if at and to ~= "" and #item.ranks < 40 then
						item.ranks[#item.ranks + 1] = { at = at, to = to, up = change.kind ~= "demote", by = Name(change.by) }
					end
				end
			end
			local left = When(record.left)
			if left then item.left = { at = left, how = record.leftHow == "removed" and "r" or "q", by = Name(record.leftBy) } end
			out[#out + 1] = item
		end
	end
	return out
end

function Bridges.HasBagnon()
	return type(Global("BrotherBags")) == "table" or Loaded("Bagnon") or Loaded("BagBrother")
end

-- What Bagnon last saw of an item : { bank = in this character's bank, others = on the player's other
-- characters, bags and banks }. nil when Bagnon knows nothing of this character.
function Bridges.BagnonCount(item)
	local counts = Stored()
	if not counts.mine then return nil end
	return { bank = counts.mine.bank[item] or 0, others = counts.others[item] or 0 }
end

-- Forget the counts worked out : Bagnon has saved again (the bank closed).
function Bridges.BagnonAgain()
	stored.at = -1000
end

------------------------------------------------------------------------------------------------------------
-- Attune. Seen in Attune 16001-45 :
--   Attune_DB.toons["First Last"] = { name, class, level, guild, attuned = { ["160"] = percent, ... }, owner = 1 the player's own }
--   Attune_Data.attunes = { { ID = "160", NAME, SHORT, GROUP = AttuneLang["RAIDS"] ..., FACTION, ICON }, ... }
-- On this game Attune names a character "First Last", as Dawnwatch does.

function Bridges.HasAttune()
	return type(Global("Attune_DB")) == "table" or Loaded("Attune")
end

-- Attune's list and steps are its data files, the same all session : each is read once (0.29.1 ; until then on
-- every call, up to two thousand times for one look at the Attunements page), and again only when Attune's tables
-- are other ones. What is returned is shared : read it, never change it.
local attuneRead = {}

-- The attunements Attune tracks : { { id, name, short, group = "raids" | "keys" | "dungeons" | "misc" | "other",
-- faction, icon }, ... } in Attune's order.
function Bridges.AttuneList()
	local data, lang = Global("Attune_Data"), Global("AttuneLang")
	if Store.Setting("useAttune") == false or type(data) ~= "table" or type(data.attunes) ~= "table" then return {} end
	if attuneRead.list and attuneRead.listFrom == data.attunes and attuneRead.listLang == lang then return attuneRead.list end
	local groups = {}
	if type(lang) == "table" then
		for _, key in ipairs({ "RAIDS", "KEYS", "DUNGEONS", "MISC" }) do
			local ok, word = pcall(function() return lang[key] end)
			if ok and type(word) == "string" then groups[word] = string.lower(key) end
		end
	end
	local out = {}
	for _, def in ipairs(data.attunes) do
		if type(def) == "table" and (type(def.ID) == "string" or type(def.ID) == "number") and type(def.NAME) == "string" and #out < 300 then
			out[#out + 1] = { id = tostring(def.ID), name = U.Clean(def.NAME, 40), short = type(def.SHORT) == "string" and U.Clean(def.SHORT, 12) or "",
				group = groups[def.GROUP] or "other", faction = type(def.FACTION) == "string" and def.FACTION or nil,
				icon = type(def.ICON) == "string" and def.ICON or nil }
		end
	end
	attuneRead.list, attuneRead.listFrom, attuneRead.listLang = out, data.attunes, lang
	return out
end

-- What Attune knows of characters : { ["First Last"] = { attuned = { [id] = percent }, guild, own } }.
function Bridges.AttuneToons()
	local db = Global("Attune_DB")
	local out = {}
	if Store.Setting("useAttune") == false or type(db) ~= "table" or type(db.toons) ~= "table" then return out end
	for key, toon in pairs(db.toons) do
		if type(key) == "string" and type(toon) == "table" and type(toon.attuned) == "table" then
			local name = U.Name(U.Clean(type(toon.name) == "string" and toon.name or key, 40))
			if name then
				local attuned = {}
				for id, pct in pairs(toon.attuned) do
					pct = tonumber(pct)
					if pct then attuned[tostring(id)] = U.Clamp(math.floor(pct), 0, 100) end
				end
				-- the steps Attune marks as next, "attunement-step" (0.18.1) : the first of each attunement
				local next = {}
				if type(toon.next) == "table" then
					for stepKey in pairs(toon.next) do
						local aid, sid = tostring(stepKey):match("^(%d+)%-(%d+)$")
						if aid and (not next[aid] or tonumber(sid) < next[aid]) then next[aid] = tonumber(sid) end
					end
				end
				out[name] = { attuned = attuned, guild = type(toon.guild) == "string" and toon.guild or "", own = toon.owner == 1,
					next = next, survey = tonumber(toon.survey) or 0 }
			end
		end
	end
	return out
end

-- Attune's steps of each attunement, as it counts them (no spacers, no steps that only follow another) :
-- { [attunement id] = { { key = "aid-sid", sid, type, ref (a quest, item, npc or level number), stage, text,
-- place }, ... } } in order. Seen in Attune 16001-45 : Attune_Data.steps = { { ID_ATTUNE, ID, TYPE, STEP,
-- LOCATION, ID_WOWHEAD, FOLLOWS, STAGE, FOLLOW }, ... }.
function Bridges.AttuneSteps()
	local data = Global("Attune_Data")
	local out = {}
	if Store.Setting("useAttune") == false or type(data) ~= "table" or type(data.steps) ~= "table" then return out end
	if attuneRead.steps and attuneRead.stepsFrom == data.steps then return attuneRead.steps end
	local count = 0
	for _, step in ipairs(data.steps) do
		count = count + 1
		if count > 6000 then break end
		if type(step) == "table" and step.TYPE ~= "Spacer" and not step.FOLLOW and step.ID_ATTUNE and step.ID then
			local aid, sid = tostring(step.ID_ATTUNE), tonumber(step.ID)
			if sid then
				out[aid] = out[aid] or {}
				table.insert(out[aid], { key = aid .. "-" .. sid, sid = sid, type = type(step.TYPE) == "string" and step.TYPE or "",
					ref = tonumber(step.ID_WOWHEAD) or 0, stage = tonumber(step.STAGE) or 0,
					text = type(step.STEP) == "string" and U.Clean(step.STEP, 80) or "", place = type(step.LOCATION) == "string" and U.Clean(step.LOCATION, 40) or "" })
			end
		end
	end
	for _, steps in pairs(out) do
		table.sort(steps, function(a, b)
			if a.stage ~= b.stage then return a.stage < b.stage end
			return a.sid < b.sid
		end)
	end
	attuneRead.steps, attuneRead.stepsFrom = out, data.steps
	return out
end

-- One of Attune's own words (a quest's name "Q1_7848", an npc's "N1_9196", an item's "I_18412", a step's kind),
-- or nil. Attune's word table may raise on a word it lacks : asked in a pcall.
function Bridges.AttuneWord(key)
	local lang = Global("AttuneLang")
	if type(lang) ~= "table" then return nil end
	local ok, word = pcall(function() return lang[key] end)
	if ok and type(word) == "string" and word ~= "" and word ~= key then return U.Clean(word, 60) end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Auctionator : its interface for other addons, seen in Auctionator 352 (Source\API\v1).

local function Auctionator()
	if Store.Setting("useAuctionator") == false then return nil end
	local addon = Global("Auctionator")
	local api = type(addon) == "table" and type(addon.API) == "table" and addon.API.v1
	return type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" and api or nil
end

function Bridges.HasAuctionator()
	return Auctionator() ~= nil
end

-- The player's own Auctionator's price of an item : copper, and the day it was seen (days since 1970). A price
-- whose age Auctionator does not tell (unseen for over 21 days) counts as 22 days old. nil without one.
function Bridges.AuctionPrice(item)
	local api = Auctionator()
	if not api or type(item) ~= "number" then return nil end
	local ok, price = pcall(api.GetAuctionPriceByItemID, ADDON, item)
	price = ok and Plain(price) or nil
	if type(price) ~= "number" or price <= 0 then return nil end
	local age
	if type(api.GetAuctionAgeByItemID) == "function" then
		local fine, days = pcall(api.GetAuctionAgeByItemID, ADDON, item)
		age = fine and Plain(days) or nil
	end
	age = (type(age) == "number" and age >= 0) and math.floor(age) or 22
	return math.floor(price), math.floor(ns.Now() / 86400) - age
end

-- Auctionator's shopping lists, through the same interface (its ShoppingLists.lua) : a list made under a name
-- replaces one of that name, and at the auction house Auctionator starts searching it at once.
local function Shopper()
	local api = Auctionator()
	if api and type(api.CreateShoppingList) == "function" and type(api.ConvertToSearchString) == "function" then return api end
	return nil
end

function Bridges.CanShop()
	return Shopper() ~= nil
end

-- Put things on Dawnwatch's shopping list in Auctionator (Config.SHOPPING_LIST). things = { { name, count }, ... },
-- searched by their exact name. `keep` : what the list holds already stays, but for an item named again, whose
-- line is replaced. Returns how many lines the list has, or nil and why not.
function Bridges.Shop(things, keep)
	local api = Shopper()
	if not api then return nil, "Auctionator is not here, or too old to take a shopping list." end
	local lines, at = {}, {}
	local function Put(name, line)
		local key = U.Fold(name)
		if at[key] then
			lines[at[key]] = line
		else
			lines[#lines + 1] = line
			at[key] = #lines
		end
	end
	if keep and type(api.GetShoppingListItems) == "function" then
		-- a list not made yet is an error over there : nothing to keep
		local ok, old = pcall(api.GetShoppingListItems, ADDON, Config.SHOPPING_LIST)
		if ok and type(old) == "table" then
			for _, line in ipairs(old) do
				if type(line) == "string" and not Compat.IsSecret(line) then
					local fine, term = false, nil
					if type(api.ConvertFromSearchString) == "function" then fine, term = pcall(api.ConvertFromSearchString, ADDON, line) end
					Put(fine and type(term) == "table" and type(term.searchString) == "string" and term.searchString or line, line)
				end
			end
		end
	end
	for _, thing in ipairs(things) do
		if type(thing.name) == "string" and thing.name ~= "" then
			local ok, line = pcall(api.ConvertToSearchString, ADDON, { searchString = thing.name, isExact = true, quantity = math.max(1, math.floor(tonumber(thing.count) or 1)) })
			if ok and type(line) == "string" then Put(thing.name, line) end
		end
	end
	if #lines == 0 then return nil, "Nothing to put on the list." end
	local ok = pcall(api.CreateShoppingList, ADDON, Config.SHOPPING_LIST, lines)
	if not ok then return nil, "Auctionator did not take the list." end
	return #lines
end

------------------------------------------------------------------------------------------------------------

-- One line for /dw diag.
function Bridges.Describe()
	local parts = {}
	local api = OpenMap()
	parts[#parts + 1] = "OpenMap " .. (api and ("interface " .. tostring(api.major) .. "." .. tostring(api.version) .. (Bridges.Stitched() and ", its map is up" or "")) or "not found")
	local spy = SpyRealm()
	parts[#parts + 1] = "TrueSpy " .. (spy and (U.Count(type(spy.kos) == "table" and spy.kos or {}) .. " on its kill-on-sight list") or (Bridges.HasTrueSpy() and "found, nothing readable" or "not found"))
	local crafters = Bridges.KinFolkCrafters()
	local bank = Bridges.KinFolkBank()
	parts[#parts + 1] = "KinFolk " .. (KinGuild() and (#crafters .. " profession lists read"
		.. ", its bank " .. (bank.layout and (U.Count(bank.layout.tabs) .. " tabs slot by slot") or (bank.stock and (U.Count(bank.stock.items) .. " kinds of item listed") or "unread"))
		.. ", " .. #bank.requests .. " bank requests") or (Bridges.HasKinFolk() and "found, nothing readable for this guild" or "not found"))
	local bagged = Stored()
	parts[#parts + 1] = "Bagnon " .. (bagged.mine and ("this character's bank read, and " .. bagged.characters .. " other characters") or (Bridges.HasBagnon() and "found, nothing saved of this character" or "not found"))
	parts[#parts + 1] = "Auctionator " .. (Bridges.HasAuctionator() and ("its prices read" .. (Bridges.CanShop() and ", its shopping lists open" or "")) or "not found")
	local toons = 0
	for _ in pairs(Bridges.AttuneToons()) do toons = toons + 1 end
	parts[#parts + 1] = "Attune " .. (#Bridges.AttuneList() > 0 and (toons .. " characters read") or (Bridges.HasAttune() and "found, nothing readable" or "not found"))
	return table.concat(parts, "; ")
end

function Bridges.Login()
	HookOpenMap()
	ns.OnEvent("ADDON_LOADED", function() HookOpenMap() end)
	ns.Listen("SETTING_CHANGED", function(key)
		if key == "mapPins" then ns.Fire("PINS_CHANGED") end
		if key == "useKinFolk" then
			kin.at, kinBank.at = -1000, -1000
			Bridges.KinFolkCrafters()
			Bridges.KinFolkBank()
			ns.Fire("BRIDGES_CHANGED", "KinFolk")
		end
		if key == "useTrueSpy" then ns.Fire("BRIDGES_CHANGED", "TrueSpy") end
		if key == "useAttune" then ns.Fire("BRIDGES_CHANGED", "Attune") end
		if key == "useBagnon" or key == "useAuctionator" then
			stored.at = -1000
			ns.Fire("BRIDGES_CHANGED", key == "useBagnon" and "Bagnon" or "Auctionator")
		end
	end)
	ns.Listen("GUILD_CHANGED", function() kin.at, kinBank.at = -1000, -1000 end)
end
