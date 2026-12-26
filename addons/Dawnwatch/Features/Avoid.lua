-- Dawnwatch: the guild's avoid list (0.46.0). Players and guilds of the player's own side that the officers ask the
-- guild to stay away from, and the warning when one of them is in the player's group or invites the player.
--
-- Asked for on 2026-12-25 : "add a guildwide avoid list for officers to mark same faction as 'avoid this character, or
-- avoid this guild' and look at how sktools does it with the sounds and warning". The addon SKTools was read for what
-- it does ; none of its code or wording is here. Its list is one player's own ; this one is the guild's.
--
--   * An entry is a sheet (Features\Sheets.lua) only officers write : player or guild, the name, a reason, the class
--     when known, who put it there and when. Every guildmate's Dawnwatch keeps the list and warns by it. Like all that
--     Dawnwatch sends it is readable by the whole guild.
--   * A player goes by first name and surname, a guild by its name ; capitals do not matter.
--   * The warning : a window (UI\AvoidWarning.lua), a line in chat and a sound of its own kind (Settings, Sounds), once
--     for each person as long as they stay in the group. Never in a battleground. In a fight nothing pops up and names
--     may be hidden : the group is looked at when the fight ends. An invitation in a fight : the line and the sound at
--     once, the window afterwards while the invitation may still stand.
--   * A member's guild is only known while they are in sight, so a group with an unknown guild is looked at again
--     every few seconds as long as the list holds a guild. For the same reason an invitation from afar is only caught
--     by the player's name.
--   * The officer who has just put someone on the list is not warned about them.
--
-- What it keeps : the guild's "sheet_avoid" ; DawnwatchCharDB.avoid.seen = { [folded name] = true }, who of the group
-- was warned about (so a /reload does not warn again).
local ADDON, ns = ...

local Config, U, Sheets, Compat, Store = ns.Config, ns.Util, ns.Sheets, ns.Compat, ns.Store

local Avoid = ns.Part("Avoid")

local INVITE_STANDS = 60      -- an invitation that came in a fight : its window is shown up to this long after
local INVITE_KNOWN = 180      -- warned about at the invitation : not again when they are in the group within this long
local LOOK_AGAIN = 10

local index                   -- "p:sneaky rat" -> entry, made when first asked for after a change
local here = {}               -- the listed ones in the group now
local hushed, invited = {}, {}
local waiting, again, planned = false, false, false
local owed                    -- { hits, at } : an invitation's window, after the fight

local function Key(kind, name) return kind .. ":" .. U.Fold(name) end

local book = Sheets.New({
	name = "avoid", kind = "AV", scope = "W",
	editor = function(name) return ns.Officers.IsOfficer(name) end,
	encode = function(fields)
		return Sheets.Pack({ { "k", fields.kind }, { "n", fields.name }, { "r", fields.reason }, { "c", fields.class }, { "b", fields.by }, { "d", fields.at } })
	end,
	decode = function(text)
		local raw = Sheets.Unpack(text)
		local fields = { kind = Sheets.Text(raw.k, 1), name = Sheets.Text(raw.n, 40), reason = Sheets.Text(raw.r, Config.AVOID_REASON),
			class = Sheets.Text(raw.c, 10), by = Sheets.Text(raw.b, 40), at = Sheets.Num(raw.d, 0, nil, 0) }
		if (fields.kind ~= "p" and fields.kind ~= "g") or fields.name == "" then return nil end
		if not U.CLASSES[fields.class] then fields.class = nil end
		return fields
	end,
	keep = 180 * 86400,
	-- one who holds nothing gets the whole list in one answer, not its newest thirty
	answers = Config.AVOID_MAX,
})
Avoid.book = book

------------------------------------------------------------------------------------------------------------
-- Reading

-- Every entry once : { id, kind = "p" | "g", name, reason, class, by, at }, players and guilds, newest first. Two
-- officers may have written the same name at once : the earlier one is shown.
function Avoid.List(kind)
	local byKey, out = {}, {}
	for _, sheet in ipairs(book:List()) do
		local fields = sheet.fields
		local key = Key(fields.kind, fields.name)
		local had = byKey[key]
		if not had or fields.at < had.at or (fields.at == had.at and sheet.id < had.id) then
			byKey[key] = { id = sheet.id, key = key, kind = fields.kind, name = fields.name, reason = fields.reason, class = fields.class, by = fields.by, at = fields.at }
		end
	end
	for _, entry in pairs(byKey) do
		if not kind or entry.kind == kind then out[#out + 1] = entry end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

function Avoid.Find(kind, name)
	if type(name) ~= "string" or name == "" then return nil end
	if not index then
		index = {}
		for _, entry in ipairs(Avoid.List()) do index[entry.key] = entry end
	end
	return index[Key(kind, name)]
end

-- What the list says of someone : { name, class, guild, player = entry, guildEntry = entry }, or nil.
function Avoid.Match(name, guild, class)
	local player, theirs = Avoid.Find("p", name), Avoid.Find("g", guild)
	if not player and not theirs then return nil end
	return { name = name, class = class or (player and player.class), guild = guild, player = player, guildEntry = theirs }
end

-- "Ninja looter" ; for a listed guild "their guild: steals nodes" ; "" without a reason.
function Avoid.Why(hit)
	local parts = {}
	if hit.player and hit.player.reason ~= "" then parts[#parts + 1] = hit.player.reason end
	if hit.guildEntry then parts[#parts + 1] = "their guild" .. (hit.guildEntry.reason ~= "" and (": " .. hit.guildEntry.reason) or " is on the list") end
	return table.concat(parts, "; ")
end

function Avoid.Who(hit)
	return U.ClassText(hit.class, hit.name) .. (hit.guildEntry and (" |cff40ff40<" .. hit.guild .. ">|r") or "")
end

-- The listed ones in the group, as last looked.
function Avoid.Here() return here end

------------------------------------------------------------------------------------------------------------
-- Writing (officers)

-- Put a player ("p") or a guild ("g") on the list, or give the entry a new reason. Returns its id and "added" or
-- "changed", or nil and why.
function Avoid.Put(kind, name, reason, class)
	if not ns.Officers.Am() then return nil, "Only officers change the guild's avoid list." end
	name, reason = U.Clean(name or "", 40), U.Clean(reason or "", Config.AVOID_REASON)
	if kind == "p" then
		name = U.Name(name) or ""
		if name == "" or not name:find(" ", 1, true) then return nil, "Give the player's first name and surname." end
		if U.Fold(name) == U.Fold(ns.Me() or "") then return nil, "That is you." end
	else
		kind = "g"
		if name == "" then return nil, "Give the guild's name." end
		if U.Fold(name) == U.Fold(ns.Guild() or "") then return nil, "That is your own guild." end
	end
	local had = Avoid.Find(kind, name)
	if not had and #Avoid.List() >= Config.AVOID_MAX then return nil, "The list is full (" .. Config.AVOID_MAX .. " entries)." end
	if had and had.reason == reason then return nil, had.name .. " is on the list already." end
	hushed[Key(kind, name)] = true
	local id, why = book:Write(had and had.id, { kind = kind, name = had and had.name or name, reason = reason, class = class or (had and had.class),
		by = had and had.by or ns.Me(), at = had and had.at or ns.Now() })
	if not id then
		hushed[Key(kind, name)] = nil
		return nil, why
	end
	return id, had and "changed" or "added"
end

-- Take a name off : every sheet that holds it.
function Avoid.Remove(kind, name)
	if not ns.Officers.Am() then return false, "Only officers change the guild's avoid list." end
	local key, gone = Key(kind, name), false
	for _, sheet in ipairs(book:List()) do
		if Key(sheet.fields.kind, sheet.fields.name) == key then
			local ok, why = book:Delete(sheet.id)
			if not ok then return false, why end
			gone = true
		end
	end
	if not gone then return false, "That name is not on the list." end
	hushed[key] = nil
	return true
end

------------------------------------------------------------------------------------------------------------
-- The warning

local function Say(hit, words)
	local why = Avoid.Why(hit)
	ns.Notify("enemies", "|cffff6a5aAvoid list:|r " .. Avoid.Who(hit) .. " " .. words .. (why ~= "" and (" (" .. why .. ")") or "") .. ".")
end

local function Seen()
	local part = Store.CharPart("avoid")
	if type(part.seen) ~= "table" then part.seen = {} end
	return part.seen
end

-- Look at the group : warn about the listed ones who were not there before.
function Avoid.Check()
	planned = false
	if not Store.Setting("avoidWarn") or Compat.InBattleground() then
		here, again, waiting = {}, false, false
		return ns.Fire("AVOID_GROUP", here)
	end
	if Compat.InCombat() then
		waiting = true
		return
	end
	waiting = false
	local seen, units = Seen(), Compat.GroupUnits()
	if #units == 0 then
		for name in pairs(seen) do seen[name] = nil end
		here, again = {}, false
		return ns.Fire("AVOID_GROUP", here)
	end
	local guilds = #Avoid.List("g") > 0
	local present, whole, found, fresh = {}, true, {}, {}
	again = false
	for _, unit in ipairs(units) do
		local member, unread = Compat.GroupMember(unit)
		if unread then
			whole, again = false, true
		elseif member then
			local name = U.Fold(member.name)
			present[name] = true
			if guilds and not member.guild then again = true end
			local hit = Avoid.Match(member.name, member.guild, member.class)
			if hit then
				found[#found + 1] = hit
				if not seen[name] then
					seen[name] = true
					local own = (hit.player and hushed[hit.player.key]) or (hit.guildEntry and hushed[hit.guildEntry.key])
					local known = invited[name] and ns.Uptime() - invited[name] <= INVITE_KNOWN
					invited[name] = nil
					if not own and not known then fresh[#fresh + 1] = hit end
				end
			end
		end
	end
	-- someone left : only a group read whole says so
	if whole then
		for name in pairs(seen) do
			if not present[name] then seen[name] = nil end
		end
	end
	for key in pairs(hushed) do hushed[key] = nil end
	here, owed = found, nil
	if #fresh > 0 then
		for _, hit in ipairs(fresh) do Say(hit, "is in your group") end
		ns.Sounds.Play("avoid")
		ns.Fire("AVOID_WARN", found, "group")
	end
	ns.Fire("AVOID_GROUP", here)
end

local function CheckSoon(delay)
	if planned then return end
	planned = true
	ns.After(delay or 0.5, Avoid.Check)
end

local function Invited(name, _, _, _, _, _, _, guid)
	if not Store.Setting("avoidWarn") then return end
	name = Compat.Plain(name)
	name = type(name) == "string" and U.Name(name) or nil
	if not name or name == ns.Me() then return end
	local class, guild = Compat.ByGUID(guid)
	local hit = Avoid.Match(name, guild, class)
	if not hit then return end
	Say(hit, "invites you to a group")
	ns.Sounds.Play("avoid")
	invited[U.Fold(name)] = ns.Uptime()
	if Compat.InCombat() then owed = { hits = { hit }, at = ns.Uptime() } else ns.Fire("AVOID_WARN", { hit }, "invite") end
end

local function FightOver()
	local late = owed
	owed = nil
	if late and ns.Uptime() - late.at <= INVITE_STANDS and not Compat.InGroup() then ns.Fire("AVOID_WARN", late.hits, "invite") end
	if waiting then CheckSoon() end
end

-- A made-up warning, to see and hear what it is like (the page's Test button).
function Avoid.Test()
	ns.Fire("AVOID_WARN", { { name = "Sneaky Rat", class = "ROGUE", player = { reason = "a made-up example" } } }, "test")
	return ns.Sounds.Test("avoid")
end

------------------------------------------------------------------------------------------------------------
-- The game's right-click menus (officers) and unit tooltips (everyone)

local function OpenAt(kind, name, class)
	ns.Fire("OPEN_AVOID", kind, name, class)
end

-- Who a menu is about : name, class, guild ; nil for the player, a creature, or someone of the other side.
local function MenuFor(context)
	local unit = Compat.Plain(context.unit)
	if type(unit) == "string" then
		local member = Compat.Friend(unit)
		if not member then return nil end
		return member.name, member.class, member.guild
	end
	local first, second = Compat.Plain(context.name), Compat.Plain(context.surname) or Compat.Plain(context.server)
	local name = type(first) == "string" and U.Joined(first, second) or nil
	if name == ns.Me() then return nil end
	return name
end

local function FillMenu(root, context)
	if type(context) ~= "table" or not ns.Officers.Am() then return end
	local name, class, guild = MenuFor(context)
	if not name then return end
	root:CreateDivider()
	root:CreateTitle("Dawnwatch")
	root:CreateButton(Avoid.Find("p", name) and "On the Guild's Avoid List" or "Avoid This Player...", function() OpenAt("p", name, class) end)
	if guild and guild ~= ns.Guild() then
		root:CreateButton(Avoid.Find("g", guild) and "Guild Is on the Avoid List" or "Avoid This Guild...", function() OpenAt("g", guild) end)
	end
end

local function FillTooltip(tooltip, unit)
	if not Store.Setting("avoidWarn") then return end
	local member = Compat.Friend(unit)
	local hit = member and Avoid.Match(member.name, member.guild, member.class)
	if not hit then return end
	local why = Avoid.Why(hit)
	tooltip:AddLine("On the guild's avoid list" .. (why ~= "" and (": " .. why) or ""), 1, 0.42, 0.35, true)
end

------------------------------------------------------------------------------------------------------------

-- For /dw diag.
function Avoid.Describe()
	return #Avoid.List("p") .. " players and " .. #Avoid.List("g") .. " guilds listed; warnings " .. (Store.Setting("avoidWarn") and "on" or "off")
		.. "; in your group now: " .. #here .. "; menus " .. (Avoid.menus and "yes" or "no") .. ", tooltips " .. (Avoid.tooltips and "yes" or "no")
end

ns.Listen(book.signal, function()
	index = nil
	if Store.db then CheckSoon() end
end)

function Avoid.Login()
	ns.OnEvent("GROUP_ROSTER_UPDATE", function() CheckSoon() end)
	ns.OnEvent("PLAYER_GUILD_UPDATE", function() if again then CheckSoon() end end)
	ns.OnEvent("PLAYER_ENTERING_WORLD", function() CheckSoon(2) end)
	ns.OnEvent("PARTY_INVITE_REQUEST", Invited)
	ns.OnEvent("PARTY_INVITE_CANCEL", function()
		owed = nil
		ns.Fire("AVOID_INVITE_GONE")
	end)
	ns.OnEvent("PLAYER_REGEN_ENABLED", FightOver)
	ns.Listen("SETTING_CHANGED", function(key) if key == "avoidWarn" then CheckSoon() end end)
	ns.Every(LOOK_AGAIN, function() if again and not waiting then Avoid.Check() end end)
	Avoid.menus = Compat.OnUnitMenu(FillMenu)
	Avoid.tooltips = Compat.OnUnitTooltip(FillTooltip)
	ns.Commands.Add("avoid", function(rest)
		if U.Trim(rest or "") == "" then return ns.Fire("OPEN_AVOID") end
		-- as with /dw kos, a name is two words, so the reason comes after a colon
		local name, reason = rest:match("^([^:]*):?%s*(.*)$")
		local id, what = Avoid.Put("p", name, reason)
		ns.Print(id and (U.Trim(name) .. " is on the guild's avoid list.") or (what .. "  /dw avoid Name Surname: the reason"))
	end, "/dw avoid - the guild's avoid list; officers: /dw avoid <name>: <reason> puts a player of your own side on it")
	CheckSoon(4)
end
