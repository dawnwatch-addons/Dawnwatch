-- Dawnwatch: every question put to the client goes through here, so that what this client has, lacks or
-- hides is dealt with in one file. Facts and where they come from are in docs\dawnwatch.md.
--
-- Three rules of this client that shape the file :
--   * a value can be "secret" : it may be passed on but not compared, joined, indexed or stored. Every
--     value read from a unit, a chat event or the map is tested before use, and a secret one counts as absent.
--   * the combat log is closed to addons, and asking for it pops a dialog. It is never asked for.
--   * asking for an event or a function the client does not have raises. Everything is looked up first.
local ADDON, ns = ...

local Compat = {}
ns.Compat = Compat

local U = ns.Util

function Compat.IsSecret(value)
	return type(issecretvalue) == "function" and issecretvalue(value) or false
end
local IsSecret = Compat.IsSecret

-- The value, or nil when it is secret.
function Compat.Plain(value)
	if IsSecret(value) then return nil end
	return value
end

-- Call something that may be missing or may raise. Returns what it returned, or nothing.
local function Results(ok, ...)
	if ok then return ... end
	return nil
end
function Compat.Try(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Results(pcall(fn, ...))
end
local Try = Compat.Try

-- The big tables (every recipe, the Gear Guide : about 4.8 MB once loaded) live in the load-on-demand addon
-- Dawnwatch_Data (0.31.0). It is loaded the first time a page needs one of them, so a player who never opens those
-- pages never holds them. Its files put their tables in the global DawnwatchData, which is taken into ns.Data and
-- cleared at once. nil when the addon is missing or disabled : every caller has a plain way without it.
Compat.DATA_ADDON = "Dawnwatch_Data"
local dataAsked = false
function Compat.BigData(key)
	ns.Data = ns.Data or {}
	if ns.Data[key] == nil and not dataAsked then
		dataAsked = true
		local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
		Try(load, Compat.DATA_ADDON)
		local handed = rawget(_G, "DawnwatchData")
		if type(handed) == "table" and not IsSecret(handed) then
			for name, value in pairs(handed) do
				if ns.Data[name] == nil then ns.Data[name] = value end
			end
		end
		DawnwatchData = nil
	end
	return ns.Data[key]
end

function Compat.Build()
	local version, build, _, interface = GetBuildInfo()
	return tostring(version), tostring(build), tonumber(interface) or 0
end

function Compat.InCombat()
	return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

function Compat.InInstance()
	local inside = Try(IsInInstance)
	return Compat.Plain(inside) == true
end

function Compat.IsDead()
	local dead = Try(UnitIsDeadOrGhost, "player")
	return Compat.Plain(dead) == true
end

------------------------------------------------------------------------------------------------------------
-- Guild messaging

function Compat.RegisterPrefix(prefix)
	if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return false, "missing" end
	local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix)
	if not ok then return false, "error" end
	-- older clients answer true / false, this one a number : 0 done, 1 already registered
	if result == true or result == 0 or result == 1 or result == nil then return true, result end
	return false, result
end

-- Is the game holding messages back right now ? The client's passing lockdown ("API security restrictions
-- regarding chat messaging are in effect", ChatInfoDocumentation.lua:293), and nothing else.
--
-- Until 0.12.0 this also asked C_ChatInfo.AreOutgoingAddonChatMessagesRestricted, which is another question :
-- whether addons may write chat on this realm at all ("controlled on a realm-by-realm basis (tournament realms
-- allow it)", :13 ; the game itself asks it once, to decide whether to load a part that speaks for the
-- player). On an ordinary realm the answer is "restricted", always : so Dawnwatch held every message it had
-- and never sent one. What the game does with an addon message is told by the send itself (SendGuild's answer).
function Compat.MessagingHeld()
	if not C_ChatInfo then return false end
	return Compat.Plain(Try(C_ChatInfo.InChatMessagingLockdown)) == true
end

-- May addons write chat lines on this realm ? false when the game says they are restricted (which says nothing
-- of addon messages) ; nil when the client does not say.
function Compat.ChatLinesAllowed()
	if not (C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted) then return nil end
	local restricted = Compat.Plain(Try(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted))
	if restricted == nil then return nil end
	return restricted ~= true
end

local RESULT = { [0] = "ok", [3] = "throttle", [8] = "throttle", [10] = "noguild", [11] = "held", [12] = "offline" }

-- Send one message to the guild. Returns "ok", "throttle", "held", "noguild" or "error", and the raw answer.
function Compat.SendGuild(prefix, text)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return "error", "missing" end
	local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, text, "GUILD")
	if not ok then return "error", result end
	if result == true or result == nil then return "ok", result end
	if result == false then return "error", result end
	return RESULT[result] or "error", result
end

-- Send one message to the player's party or raid. Returns the same words as SendGuild, or "nogroup".
function Compat.SendGroup(prefix, text)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return "error", "missing" end
	if Compat.Plain(Try(IsInGroup)) ~= true then return "nogroup" end
	local channel = Compat.Plain(Try(IsInRaid)) == true and "RAID" or "PARTY"
	local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, text, channel)
	if not ok then return "error", result end
	if result == true or result == nil then return "ok", result end
	if result == false then return "error", result end
	return RESULT[result] or "error", result
end

------------------------------------------------------------------------------------------------------------
-- Units. Only what the client lets an addon see : the target, the focus, what the mouse is over, and units
-- with a nameplate. A unit whose name is hidden is not recorded at all.

-- A unit's whole name, as this game writes it : first name and surname. UnitName hands the two back as two
-- values here (on every other client the second is the realm). A lead from the notes of an installed addon's
-- author, borne out by Dawnwatch's own saved data : two days of hostile players under one word each, while
-- guild chat named everyone by two (docs\FINDINGS.md, 2026-11-22). nil when the client hides the name.
function Compat.FullName(unit)
	local name, second = Try(UnitName, unit)
	if IsSecret(name) or type(name) ~= "string" then return nil end
	if IsSecret(second) then second = nil end
	return U.Joined(name, second)
end

-- The player's level, or nil.
function Compat.Level()
	local level = Compat.Plain(Try(UnitLevel, "player"))
	return type(level) == "number" and level > 0 and level or nil
end

-- A battleground or an arena ?
function Compat.InBattleground()
	local inside, kind = Try(IsInInstance)
	if Compat.Plain(inside) ~= true then return false end
	kind = Compat.Plain(kind)
	return kind == "pvp" or kind == "arena"
end

-- What the game calls the place the player stands in, for fighting other players : "sanctuary", "contested",
-- "friendly", "hostile" ... or nil when it does not say.
function Compat.ZoneKind()
	local ask = C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo
	local kind = Compat.Plain(Try(ask))
	return type(kind) == "string" and kind ~= "" and kind or nil
end

-- The names the game has for where the player stands, the smaller place first : "Booty Bay", "Stranglethorn Vale".
function Compat.PlaceNames()
	local out, seen = {}, {}
	for _, name in ipairs({ "GetSubZoneText", "GetMinimapZoneText", "GetRealZoneText", "GetZoneText" }) do
		local text = Compat.Plain(Try(_G[name]))
		if type(text) == "string" and text ~= "" and not seen[text] then
			seen[text] = true
			out[#out + 1] = text
		end
	end
	return out
end

-- Where an alert would be noise : a city or an inn, a flight path, the player's own PvP flag down.
function Compat.Resting()
	return Compat.Plain(Try(IsResting)) == true
end
function Compat.OnTaxi()
	return Compat.Plain(Try(UnitOnTaxi, "player")) == true
end
function Compat.Flagged()
	return Compat.Plain(Try(UnitIsPVP, "player")) == true
end

-- Is the unit a hostile player who lies dead ?
function Compat.DeadEnemy(unit)
	if not Compat.HostileUnit(unit) then return false end
	return Compat.Plain(Try(UnitIsDeadOrGhost, unit)) == true
end

-- A hostile player behind a unit token : { name, class, level, race } or nil.
function Compat.HostilePlayer(unit)
	if Compat.Plain(Try(UnitExists, unit)) ~= true then return nil end
	if Compat.Plain(Try(UnitIsPlayer, unit)) ~= true then return nil end
	if Compat.Plain(Try(UnitCanAttack, "player", unit)) ~= true then return nil end
	-- someone of the player's own side who can be attacked (a duel) is not an enemy of the guild
	local theirs, mine = Compat.Plain(Try(UnitFactionGroup, unit)), Compat.Plain(Try(UnitFactionGroup, "player"))
	if theirs and mine and theirs == mine then return nil end
	local name = Compat.FullName(unit)
	if not name then return nil end
	local found = { name = name }
	local _, token = Try(UnitClass, unit)
	if type(token) == "string" and not IsSecret(token) and U.CLASSES[token] then found.class = token end
	local level = Try(UnitLevel, unit)
	if type(level) == "number" and not IsSecret(level) and level > 0 and level < 100 then found.level = level end
	local race = Try(UnitRace, unit)
	if type(race) == "string" and not IsSecret(race) then found.race = race end
	-- (0.48.0) their guild : the client knows it only of those in sight, and may say it a moment after the name
	local guild = Compat.Plain((Try(GetGuildInfo, unit)))
	if type(guild) == "string" and guild ~= "" then found.guild = guild end
	return found
end

-- Is there a hostile player behind that token at all, named or not ? In a fight the game may hide a name and
-- still say this much, which is enough to count them.
function Compat.HostileUnit(unit)
	if Compat.Plain(Try(UnitExists, unit)) ~= true then return false end
	if Compat.Plain(Try(UnitIsPlayer, unit)) ~= true then return false end
	if Compat.Plain(Try(UnitCanAttack, "player", unit)) ~= true then return false end
	local theirs, mine = Compat.Plain(Try(UnitFactionGroup, unit)), Compat.Plain(Try(UnitFactionGroup, "player"))
	if theirs and mine and theirs == mine then return false end
	return true
end

-- Is that unit aiming at the player ? true, false, or nil when the client will not say.
function Compat.TargetsPlayer(unit)
	local theirs = unit .. "target"
	if Compat.Plain(Try(UnitExists, theirs)) ~= true then return false end
	local same = Try(UnitIsUnit, theirs, "player")
	if IsSecret(same) or same == nil then return nil end
	return same == true
end

-- The game's own death recap, when the client hands it to an addon : the last blows before the death, the
-- killing blow first (the game's own window marks the first event as the one that caused the death,
-- Blizzard_DeathRecap.lua:340). Returns a list of { name = the source's name, or nil when hidden ; kind =
-- "player", "pet" or "creature" when the client says what the source is, nil when it does not ; killing },
-- and the newest blow's time when readable. nil when there is nothing to read.
-- Seen on this client : source names are readable (the saved data of 30 deaths, 2026-11-22). What else an
-- event carries is not documented here (the structure is listed without fields), so the source's GUID and
-- its combat-log flags are used only when they are plainly there.
function Compat.DeathRecap()
	if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return nil end
	if Compat.Plain(Try(C_DeathRecap.HasRecapEvents)) ~= true then return nil end
	local events = Try(C_DeathRecap.GetRecapEvents)
	if type(events) ~= "table" or IsSecret(events) then return nil end
	local out, newest = {}, nil
	for index = 1, 12 do
		local event = events[index]
		if type(event) ~= "table" or IsSecret(event) then break end
		local blow = { killing = index == 1 }
		local name = event.sourceName
		if type(name) == "string" and not IsSecret(name) then blow.name = U.Name(name) end
		local guid = event.sourceGUID
		if type(guid) == "string" and not IsSecret(guid) then
			if guid:sub(1, 7) == "Player-" then blow.kind = "player"
			elseif guid:sub(1, 4) == "Pet-" then blow.kind = "pet"
			elseif guid:find("-", 1, true) then blow.kind = "creature" end
		end
		local flags = event.sourceFlags
		if not blow.kind and type(flags) == "number" and not IsSecret(flags) and type(bit) == "table" and bit.band then
			-- the combat log's flags for what a unit is : 0x400 a player, 0x1000 a pet, 0x2000 a guardian, 0x800 a creature
			if bit.band(flags, 0x400) ~= 0 then blow.kind = "player"
			elseif bit.band(flags, 0x3000) ~= 0 then blow.kind = "pet"
			elseif bit.band(flags, 0x800) ~= 0 then blow.kind = "creature" end
		end
		local stamp = event.timestamp
		if type(stamp) == "number" and not IsSecret(stamp) and (not newest or stamp > newest) then newest = stamp end
		out[#out + 1] = blow
	end
	if #out == 0 then return nil end
	return out, newest
end

------------------------------------------------------------------------------------------------------------
-- Names of things

function Compat.ItemName(itemID)
	if not (C_Item and C_Item.GetItemNameByID) then return nil end
	local name = Try(C_Item.GetItemNameByID, itemID)
	if type(name) == "string" and name ~= "" and not IsSecret(name) then return name end
	Try(C_Item.RequestLoadItemDataByID, itemID) -- the game fetches it ; GET_ITEM_INFO_RECEIVED says when
	return nil
end

-- The game's own link of an item ("|cff1eff00|Hitem:2840::...|h[Copper Bar]|h|r"), as the client makes it : one the
-- server takes in a chat line. nil (and the game asked to fetch it) when the client has not loaded the item yet.
function Compat.ItemLink(itemID)
	local get = C_Item and C_Item.GetItemInfo or GetItemInfo
	if type(get) ~= "function" or type(itemID) ~= "number" then return nil end
	local _, link = Try(get, itemID)
	if type(link) == "string" and not IsSecret(link) and link:find("|Hitem:", 1, true) and link:find("|h[", 1, true) then return link end
	Try(C_Item and C_Item.RequestLoadItemDataByID, itemID)
	return nil
end

function Compat.SpellName(spellID)
	if not (C_Spell and C_Spell.GetSpellName) then return nil end
	local name = Try(C_Spell.GetSpellName, spellID)
	if type(name) == "string" and name ~= "" and not IsSecret(name) then return name end
	return nil
end

-- Is that spell a recipe of the profession book that is open ? (Making a campfire kit is a cast of the same
-- name as lighting one.) true, or false when it is not or the client will not say.
function Compat.IsRecipe(spellID)
	if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo) then return false end
	local info = Try(C_TradeSkillUI.GetRecipeInfo, spellID)
	return type(info) == "table" and not IsSecret(info) and Compat.Plain(info.recipeID) == spellID
end

-- How many of an item the player has : in the bags, and with the bank counted in. nil when the client will
-- not say.
function Compat.ItemCount(itemID)
	local count = C_Item and C_Item.GetItemCount
	if type(count) ~= "function" then count = GetItemCount end
	if type(count) ~= "function" then return nil end
	local bags = Compat.Plain(Try(count, itemID, false, false, false, false))
	if type(bags) ~= "number" then return nil end
	local all = Compat.Plain(Try(count, itemID, true, false, true, false))
	if type(all) ~= "number" or all < bags then all = bags end
	return bags, all
end

-- The number of the item a link or a name stands for, when the client knows it without asking the realm.
function Compat.ItemId(text)
	local instant = C_Item and C_Item.GetItemInfoInstant
	if type(instant) ~= "function" then instant = GetItemInfoInstant end
	if type(instant) ~= "function" or type(text) ~= "string" or text == "" then return nil end
	local id = Compat.Plain(Try(instant, text))
	if type(id) == "number" and id > 0 then return id end
	return nil
end

-- Does one of these auras stand on the player ? true or false ; nil when the client hides auras right now
-- (it does in a fight) or has no way to ask.
function Compat.HasAura(spells)
	if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
		if not ok or IsSecret(secret) or secret == true then return nil end
	end
	for _, spell in ipairs(spells) do
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spell)
		if not ok or IsSecret(aura) then return nil end
		if aura ~= nil then return true end
	end
	return false
end

------------------------------------------------------------------------------------------------------------
-- Chat. A whisper is only ever drafted : the chat box opens with the text in it, and the player sends it.
-- Names here are "First Last", so the target is set on the box itself ; written as "/w First Last ..." the
-- game would whisper to "First".

local function ActiveBox()
	if ChatFrameUtil and ChatFrameUtil.GetActiveWindow then return ChatFrameUtil.GetActiveWindow() end
	if type(ChatEdit_GetActiveWindow) == "function" then return ChatEdit_GetActiveWindow() end
	return nil
end

function Compat.DraftWhisper(name, text)
	if type(name) ~= "string" or name == "" then return false end
	text = tostring(text or "")
	local choose = ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend or ChatEdit_ChooseBoxForSend
	local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
	local box = Try(choose)
	if not (box and box.SetTellTarget and box.SetChatType and type(open) == "function") then
		-- no way to set the target : leave the text for the player to send
		if type(open) == "function" and not name:find(" ", 1, true) then
			open("/w " .. name .. " " .. text)
			return true
		end
		return false
	end
	local function Aim()
		box:SetTellTarget(name)
		box:SetChatType("WHISPER")
		if box.UpdateHeader then box:UpdateHeader() end
	end
	Aim()
	if box ~= ActiveBox() then open("") end
	Aim()
	-- the game fills the box in a moment after it opens, which would wipe text put there now
	ns.After(0.1, function()
		if not box:IsShown() then return end
		Aim()
		box:SetText(text)
		if box.SetCursorPosition then box:SetCursorPosition(#text) end
	end)
	return true
end

-- Open the game's chat box with a line in it (a slash command such as /ginvite) for the player to send with Enter.
-- Nothing is sent. false when the game has no way.
function Compat.DraftLine(text)
	local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
	if type(open) ~= "function" then return false end
	return (pcall(open, tostring(text or "")))
end

-- What the player's target is, when it is a player : name, class token, level ; nil otherwise.
function Compat.TargetPlayer()
	if Compat.Plain(Try(UnitIsPlayer, "target")) ~= true then return nil end
	local name = Compat.FullName("target")
	if not name then return nil end
	local _, class = Try(UnitClass, "target")
	local level = tonumber(Compat.Plain(Try(UnitLevel, "target")))
	return name, Compat.Plain(class), level
end

------------------------------------------------------------------------------------------------------------
-- Guild chat. A line is said only from the player's own key press or click, the way the game's own chat box
-- says it : C_ChatInfo.SendChatMessage(text, "GUILD"). The call returns nothing, so a line the game refuses
-- shows in one of three ways : the game says beforehand that chat is held back, the call raises, or the game
-- tells of a blocked action while the call runs. Each of them is an answer here, never a silent loss.

local saying, refused = false, false
local lastSaid            -- { text, at, channel } : the line last handed to the game, should it say no a moment later

local function ActionRefused(addon, what)
	if IsSecret(addon) or addon ~= ADDON then return end
	if saying then
		refused = true
	elseif lastSaid and GetTime() - lastSaid.at < 2 and (IsSecret(what) or type(what) ~= "string" or what:find("SendChatMessage", 1, true)) then
		local text, channel = lastSaid.text, lastSaid.channel
		lastSaid = nil
		ns.Fire("CHAT_SEND_REFUSED", text, channel)
	end
end
ns.OnEvent("ADDON_ACTION_BLOCKED", ActionRefused)
ns.OnEvent("ADDON_ACTION_FORBIDDEN", ActionRefused)

-- May the player speak in guild chat ? false only when the game plainly says no.
function Compat.CanSpeakInGuild()
	if not (C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat) then return true end
	return Compat.Plain(Try(C_GuildInfo.CanSpeakInGuildChat)) ~= false
end

-- Say one line in guild chat. Returns "sent", or why the game did not take it : "held" (it holds chat back
-- from addons right now), "missing", "error" or "blocked".
local function Say(text, channel, target)
	if C_ChatInfo and Compat.Plain(Try(C_ChatInfo.InChatMessagingLockdown)) == true then return "held" end
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	if type(send) ~= "function" then return "missing" end
	saying, refused = true, false
	local ok
	if target ~= nil then ok = pcall(send, text, channel, nil, target) else ok = pcall(send, text, channel) end
	saying = false
	if not ok then return "error" end
	if refused then return "blocked" end
	lastSaid = { text = text, at = GetTime(), channel = channel }
	return "sent"
end

-- A line in a public channel the player has joined (General, Trade ...), by its number : the way the game's own
-- /2 sends it, C_ChatInfo.SendChatMessage(text, "CHANNEL", language, number) (SlashCommands.lua:1119-1122).
-- From the player's click only. The same answers as Say.
function Compat.SendChannelChat(text, number)
	return Say(text, "CHANNEL", number)
end

function Compat.SendGuildChat(text)
	return Say(text, "GUILD")
end

-- The same to the player's own group : raid chat in a raid, party chat in a party. "nogroup" outside one.
function Compat.SendGroupChat(text)
	local channel = Compat.InRaid() and "RAID" or (Compat.InGroup() and "PARTY" or nil)
	if not channel then return "nogroup" end
	return Say(text, channel)
end

-- The game's own chat box, opened on guild chat with the text in it : the player sends it with Enter there.
-- For a line the game would not take from an addon. Returns whether the box is open.
local function Draft(text, kind, slash, target)
	text = tostring(text or "")
	local choose = ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend or ChatEdit_ChooseBoxForSend
	local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
	if type(open) ~= "function" then return false end
	local box = Try(choose)
	if not (box and box.SetChatType and box.IsShown and box.SetText) or (target ~= nil and not box.SetChannelTarget) then
		-- no way to set the channel on the box : the game's own slash command does it
		Try(open, slash .. text)
		return ActiveBox() ~= nil
	end
	local function Aim()
		box:SetChatType(kind)
		-- a channel is aimed at by its number, as the game's own box does (ChatFrameEditBox.lua:40)
		if target ~= nil then box:SetChannelTarget(target) end
		if box.UpdateHeader then box:UpdateHeader() end
	end
	Aim()
	if box ~= ActiveBox() then Try(open, "") end
	if not box:IsShown() then return false end
	Aim()
	-- the game fills the box in a moment after it opens, which would wipe text put there now
	ns.After(0.1, function()
		if not box:IsShown() then return end
		Aim()
		box:SetText(text)
		if box.SetCursorPosition then box:SetCursorPosition(#text) end
	end)
	return true
end

function Compat.DraftGuildChat(text)
	return Draft(text, "GUILD", "/g ")
end

-- The same for the player's group.
function Compat.DraftGroupChat(text)
	if Compat.InRaid() then return Draft(text, "RAID", "/raid ") end
	return Draft(text, "PARTY", "/p ")
end

-- The same for a public channel, by its number.
function Compat.DraftChannelChat(text, number)
	return Draft(text, "CHANNEL", "/" .. tostring(number) .. " ", number)
end

------------------------------------------------------------------------------------------------------------
-- Public channels (0.19.0) : the ones the player has joined, as the game's own channel list reads them
-- (GetNumDisplayChannels / GetChannelDisplayInfo, Blizzard_Channels\Mainline\ChannelList.lua:59 : name, header,
-- collapsed, number, count, active, category). Headers and channels without a number are left out ; so are the
-- communities' streams, which are not posted to like a channel. The older GetChannelList is the fallback.
-- { { number = 2, name = "Trade - City", active = true, world = true }, ... } by number.

function Compat.Channels()
	local out, seen = {}, {}
	local function Add(number, name, active, category)
		number, name = tonumber(Compat.Plain(number)), Compat.Plain(name)
		if not number or number < 1 or seen[number] or type(name) ~= "string" or name == "" then return end
		if name:find("^Community:") then return end
		seen[number] = true
		out[#out + 1] = { number = number, name = U.Clean(name, 40), active = Compat.Plain(active) ~= false,
			world = Compat.Plain(category) == "CHANNEL_CATEGORY_WORLD" }
	end
	local count = tonumber(Compat.Plain(Try(GetNumDisplayChannels)))
	if count and type(GetChannelDisplayInfo) == "function" then
		for index = 1, math.min(count, 60) do
			local name, header, _, number, _, active, category = Try(GetChannelDisplayInfo, index)
			if Compat.Plain(header) ~= true then Add(number, name, active, category) end
		end
	end
	if #out == 0 and type(GetChannelList) == "function" then
		local list = { Try(GetChannelList) }
		-- number, name, disabled, number, name, disabled ... ; on older clients pairs without the third
		local step = type(list[3]) == "boolean" and 3 or 2
		for at = 1, #list, step do
			local active = true
			if step == 3 then active = not list[at + 2] end
			Add(list[at], list[at + 1], active, nil)
		end
	end
	table.sort(out, function(a, b) return a.number < b.number end)
	return out
end

------------------------------------------------------------------------------------------------------------
-- /who (0.19.0). C_FriendList.SendWho(text, origin) asks the server ; the answer is WHO_LIST_UPDATE, read with
-- GetNumWhoResults / GetWhoInfo (fullName, fullGuildName, level, classStr, area, filename : the class's token)
-- (FriendListDocumentation.lua:171-342, :685-698). SendWho carries HasRestrictions : asked from a click only.
-- With SetWhoToUi(true) every answer comes as that event ; otherwise a short one is printed in chat instead.
-- A realm may turn the list off (Enum.GameRule.IngameWhoListDisabled, SlashCommands.lua:1107).

-- "ok", "rule" (this realm's rules turn /who off) or "missing".
function Compat.WhoState()
	local friends = C_FriendList
	if not (friends and friends.SendWho and friends.GetNumWhoResults and friends.GetWhoInfo) then return "missing" end
	local rule = Enum and Enum.GameRule and Enum.GameRule.IngameWhoListDisabled
	if rule and C_GameRules and C_GameRules.IsGameRuleActive and Compat.Plain(Try(C_GameRules.IsGameRuleActive, rule)) == true then return "rule" end
	return "ok"
end

-- The game's own windows that show who-lists : this client's is a tab of the group finder (LFGParentFrame,
-- Blizzard_FriendsFrame\Camelot\FriendsFrame.lua:1357), and it opens itself when an answer arrives
-- (Blizzard_GroupFinder_VanillaStyle\Mainline\WhoList.lua:257-276).
local WHO_PANELS = { "LFGParentFrame", "FriendsFrame" }

local function Shown(name)
	local frame = _G[name]
	return type(frame) == "table" and type(frame.IsShown) == "function" and Compat.Plain(Try(frame.IsShown, frame)) == true
end

-- Which of them are open now, to close afterwards only what an answer to Dawnwatch opened.
function Compat.WhoPanels()
	local open = {}
	for _, name in ipairs(WHO_PANELS) do open[name] = Shown(name) end
	return open
end

-- Close what was not open before (out of a fight : the game refuses addons its panels in one).
function Compat.CloseWhoPanels(before)
	if InCombatLockdown() then return end
	for _, name in ipairs(WHO_PANELS) do
		if before and before[name] == false and Shown(name) then
			if type(HideUIPanel) == "function" then Try(HideUIPanel, _G[name]) else Try(_G[name].Hide, _G[name]) end
		end
	end
end

-- Ask. Returns whether the call was taken.
function Compat.AskWho(text)
	if Compat.WhoState() ~= "ok" then return false end
	Try(C_FriendList.SetWhoToUi, true)
	local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social or 1
	return (pcall(C_FriendList.SendWho, text, origin))
end

-- Answers go back to chat, the game's way, unless one of its who windows is open (it asks for them itself).
function Compat.WhoToChat()
	if not (C_FriendList and C_FriendList.SetWhoToUi) then return end
	for _, name in ipairs(WHO_PANELS) do
		if Shown(name) then return end
	end
	Try(C_FriendList.SetWhoToUi, false)
end

-- The last answer : { { name, guild, level, class, zone }, ... } ; what is hidden is left out.
function Compat.WhoResults()
	local out = {}
	if not (C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo) then return out end
	local count = tonumber(Compat.Plain(Try(C_FriendList.GetNumWhoResults)))
	for index = 1, math.min(count or 0, 60) do
		local info = Try(C_FriendList.GetWhoInfo, index)
		if type(info) == "table" and not IsSecret(info) then
			local name, guild = Compat.Plain(info.fullName), Compat.Plain(info.fullGuildName)
			if type(name) == "string" and name ~= "" and (guild == nil or type(guild) == "string") then
				local class = Compat.Plain(info.filename)
				out[#out + 1] = { name = U.Name(name), guild = guild or "", level = tonumber(Compat.Plain(info.level)) or 0,
					class = type(class) == "string" and class or "", zone = U.Clean(Compat.Plain(info.area) or "", 32) }
			end
		end
	end
	return out
end

-- The highest level a character can reach on this client.
function Compat.MaxLevel()
	local level = tonumber(Compat.Plain(Try(GetMaxPlayerLevel)))
	return level and level > 0 and level or 60
end

-- The zones of the player's world, by name, as the game's own who window lists them for its zone filter
-- (C_Map.GetMapChildrenInfo, WhoList.lua:437-483) ; nil when the client will not say.
function Compat.ZoneNames()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and C_Map.GetMapChildrenInfo) then return nil end
	local map = Compat.Plain(Try(C_Map.GetBestMapForUnit, "player"))
	local types = Enum and Enum.UIMapType or {}
	local WORLD, ZONE = types.World or 1, types.Zone or 3
	local top, steps = nil, 0
	while type(map) == "number" and steps < 8 do
		local info = Try(C_Map.GetMapInfo, map)
		if type(info) ~= "table" or IsSecret(info) then break end
		top = map
		if Compat.Plain(info.mapType) == WORLD or not Compat.Plain(info.parentMapID) or Compat.Plain(info.parentMapID) == 0 then break end
		map, steps = Compat.Plain(info.parentMapID), steps + 1
	end
	if not top then return nil end
	local children = Try(C_Map.GetMapChildrenInfo, top, ZONE, true)
	if type(children) ~= "table" or IsSecret(children) then return nil end
	local names, seen = {}, {}
	for _, child in ipairs(children) do
		local name = type(child) == "table" and Compat.Plain(child.name)
		if type(name) == "string" and name ~= "" and not seen[name] then
			seen[name] = true
			names[#names + 1] = U.Clean(name, 32)
		end
	end
	table.sort(names)
	return #names > 0 and names or nil
end

------------------------------------------------------------------------------------------------------------
-- Keys (0.19.0). Override bindings : kept by the game only until logout, never written into the player's own key
-- bindings, given back by ClearOverrideBindings (the game's own gamepad code sets them the same way,
-- Blizzard_GamepadSharedUtility\InputBindingStack\InputButtonBinding.lua:28). The game takes no binding in a fight.
-- list : { { key = "J", button = "FrameName" } or { key = "SHIFT-J", action = "TOGGLEGUILDTAB" }, ... }
-- Returns "set", "combat" or "missing".
function Compat.SetKeys(owner, list)
	if InCombatLockdown() then return "combat" end
	if type(ClearOverrideBindings) ~= "function" or type(SetOverrideBinding) ~= "function" or type(SetOverrideBindingClick) ~= "function" then return "missing" end
	Try(ClearOverrideBindings, owner)
	for _, entry in ipairs(list) do
		if entry.button then
			Try(SetOverrideBindingClick, owner, true, entry.key, entry.button, "LeftButton")
		else
			Try(SetOverrideBinding, owner, true, entry.key, entry.action)
		end
	end
	return "set"
end

-- What a key does now, the override counted ("CLICK Name:LeftButton", "TOGGLEGUILDTAB") ; nil when nothing.
function Compat.KeyAction(key)
	local action = Compat.Plain(Try(GetBindingAction, key, true))
	if type(action) ~= "string" or action == "" then return nil end
	return action
end

-- A time of day or a date by the computer's clock : Compat.DateText("%H:%M", at). nil when the client will not say.
function Compat.DateText(format, at)
	local text = Try(date, format, at)
	if type(text) == "string" and not IsSecret(text) then return text end
	return nil
end

-- A moment's parts on this computer's clock : { year, month, day, hour, min, wday (1 Sunday) }, or nil.
function Compat.DateParts(at)
	local parts = Try(date, "*t", at)
	if type(parts) == "table" and not IsSecret(parts) and type(parts.year) == "number" then return parts end
	return nil
end

-- And back : the moment those parts name (time{} reads them on this computer's clock), or nil.
function Compat.MakeTime(parts)
	local at = Try(time, { year = parts.year, month = parts.month, day = parts.day, hour = parts.hour or 0, min = parts.min or 0, sec = 0 })
	if type(at) == "number" and not IsSecret(at) then return at end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- Sound

local SOUNDS = { rally = "RAID_WARNING", aid = "READY_CHECK", secured = "IG_QUEST_LIST_COMPLETE", click = "IG_MAINMENU_OPTION_CHECKBOX_ON" }
local FALLBACK = { rally = 8959, aid = 8960, secured = 878, click = 856 }

-- The kinds the player has a say over go through Features\Sounds.lua : whether, and what they sound like.
local CHOSEN = { rally = "call", aid = "aid", secured = "secured" }

function Compat.Sound(kind)
	if CHOSEN[kind] and ns.Sounds then return ns.Sounds.Play(CHOSEN[kind]) end
	if type(PlaySound) ~= "function" then return end
	local id = type(SOUNDKIT) == "table" and SOUNDKIT[SOUNDS[kind] or ""] or FALLBACK[kind]
	if id then pcall(PlaySound, id, "Master") end
end

------------------------------------------------------------------------------------------------------------
-- The guild roster, as the game holds it : a list of { name, raw, rank, rankIndex, level, zone, online, class,
-- note, officerNote, away }. nil while the game has not loaded it.
--   note         the public note ; "" when there is none or the game hides it
--   officerNote  only when the game says this character may read officer notes ; nil otherwise
--   away         hours since an offline member was last online ; nil when online or when the game does not say

-- May this character read officer notes ? The game's own guild window asks the same before it shows one.
function Compat.CanViewOfficerNote()
	local ask = C_GuildInfo and C_GuildInfo.CanViewOfficerNote
	if type(ask) ~= "function" then ask = CanViewOfficerNote end
	return Compat.Plain(Try(ask)) == true
end

-- A note as the roster gives it : plain text, with nothing in it a chat frame would act on.
local function Note(text)
	if type(text) ~= "string" or IsSecret(text) then return "" end
	return U.Clean(text, 80)
end

-- The game tells the time since someone was last online as four numbers : years, months, days, hours. Any of
-- them may be missing. One that is hidden, or is no sound number, and the answer counts as not given.
local AWAY_HOURS = { 365 * 24, 30 * 24, 24, 1 }
local function Away(...)
	local total, told = 0, false
	for index = 1, 4 do
		local value = select(index, ...)
		if IsSecret(value) then return nil end
		if value ~= nil then
			if type(value) ~= "number" or value ~= value or value < 0 or value > 1000 then return nil end
			total, told = total + value * AWAY_HOURS[index], true
		end
	end
	if not told then return nil end
	return total
end

function Compat.Roster()
	if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return nil end
	local count = Try(GetNumGuildMembers)
	if type(count) ~= "number" or IsSecret(count) or count <= 0 then return nil end
	local canOfficer = Compat.CanViewOfficerNote()
	local lastOnline = type(GetGuildRosterLastOnline) == "function" and GetGuildRosterLastOnline or nil
	local out = {}
	for index = 1, math.min(count, 1000) do
		local name, rank, rankIndex, level, _, zone, note, officerNote, online, _, class = Try(GetGuildRosterInfo, index)
		if type(name) == "string" and not IsSecret(name) then
			local key = U.Name(name)
			if key then
				local member = {
					name = key, raw = name,
					rank = type(rank) == "string" and not IsSecret(rank) and rank or "",
					rankIndex = type(rankIndex) == "number" and not IsSecret(rankIndex) and rankIndex or 99,
					level = type(level) == "number" and not IsSecret(level) and level or 0,
					zone = type(zone) == "string" and not IsSecret(zone) and zone or "",
					online = Compat.Plain(online) == true,
					class = type(class) == "string" and not IsSecret(class) and class or nil,
					note = Note(note),
				}
				if canOfficer then member.officerNote = Note(officerNote) end
				-- asked with the same position, in the same pass : positions shift when the roster changes
				if not member.online and lastOnline then member.away = Away(Try(lastOnline, index)) end
				out[#out + 1] = member
			end
		end
	end
	return out
end

-- Invite a player to the player's own group. Only ever called from a click. false when this client has no
-- way to do it, or raises.
function Compat.Invite(name)
	if type(name) ~= "string" or IsSecret(name) or name == "" then return false end
	local invite = C_PartyInfo and C_PartyInfo.InviteUnit
	if type(invite) ~= "function" then invite = InviteUnit end
	if type(invite) ~= "function" then return false end
	return (pcall(invite, name))
end

-- May the player's rank invite to the guild ? true, false, or nil when the client will not say. The game's own menu
-- asks the same before it offers an invite (Blizzard_UnitPopup\WoWHack\UnitPopupButtons.lua:157-158). Dawnwatch never
-- calls the invite itself : UI\InviteDialog.lua.
function Compat.CanInvite()
	if type(CanGuildInvite) ~= "function" then return nil end
	local can = Compat.Plain(Try(CanGuildInvite))
	if can == true or can == 1 then return true end
	if can == false then return false end
	return nil
end

-- The game's own names for a guild invite (0.40.0) : online players it knows of who are in no guild of the
-- player's, as its own Add Member box suggests them (C_AutoComplete.GetAutoCompleteResults with the flags of
-- AUTOCOMPLETE_LIST.GUILD_INVITE : Blizzard_AutoComplete\AutoComplete.lua:39-42, 97 ; the box,
-- Blizzard_StaticPopup_Game\Mainline\GameDialogDefs.lua:936-943). Those starting with `text` ; at most `count` ;
-- {} when the game will not say. Reading names is open to addon code ; only inviting is not.
function Compat.InviteNames(text, count)
	text = tostring(text or "")
	local api = type(C_AutoComplete) == "table" and C_AutoComplete.GetAutoCompleteResults or nil
	if type(api) ~= "function" or text == "" then return {} end
	local include, exclude
	local list = type(AUTOCOMPLETE_LIST) == "table" and AUTOCOMPLETE_LIST.GUILD_INVITE or nil
	if type(list) == "table" then include, exclude = list.include, list.exclude end
	if type(include) ~= "number" or type(exclude) ~= "number" then
		local flags = type(Enum) == "table" and Enum.AutoCompleteEntryFlag or nil
		if type(flags) ~= "table" or type(flags.Online) ~= "number" or type(bit) ~= "table" then return {} end
		include, exclude = flags.Online, bit.bor(flags.InGuild or 0, flags.Bnet or 0)
	end
	local results = Compat.Plain(Try(api, text, count or 6, #text, true, include, exclude))
	local out = {}
	if type(results) ~= "table" then return out end
	for _, result in ipairs(results) do
		local name = type(result) == "table" and Compat.Plain(result.name) or nil
		local bnet = type(result) == "table" and Compat.Plain(result.bnetID) or nil
		if type(name) == "string" and name ~= "" and (bnet == nil or bnet == 0) then out[#out + 1] = name end
	end
	return out
end

-- The game's line when a guild invite was sent : ERR_GUILD_INVITE_S ("You have invited %s to join your guild."),
-- as a pattern whose capture is the name ; nil when the client has no such line.
function Compat.InvitedPattern()
	local line = type(ERR_GUILD_INVITE_S) == "string" and ERR_GUILD_INVITE_S or nil
	if not line or not line:find("%s", 1, true) then return nil end
	local before, after = line:match("^(.-)%%s(.*)$")
	local function Escape(text) return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
	return "^" .. Escape(before) .. "(.-)" .. Escape(after) .. "$"
end

-- The guild's message of the day, or nil when there is none or the game hides it.
function Compat.GuildMOTD()
	if type(GetGuildRosterMOTD) ~= "function" then return nil end
	local text = Try(GetGuildRosterMOTD)
	if type(text) ~= "string" or IsSecret(text) then return nil end
	text = U.Clean(text, 240)
	if text == "" then return nil end
	return text
end

function Compat.RequestRoster()
	if C_GuildInfo and C_GuildInfo.GuildRoster then
		Try(C_GuildInfo.GuildRoster)
	elseif type(GuildRoster) == "function" then
		Try(GuildRoster)
	end
end

------------------------------------------------------------------------------------------------------------
-- The guild's ranks and what the game lets the player change (0.32.0). Changing a rank, the message of the day and
-- the guild's information is refused to addon code here : C_GuildInfo.SetMOTD, SetInfoText, SetNote and
-- SetGuildRankOrder are marked HasRestrictions in this build's documentation
-- (Blizzard_APIDocumentationGenerated\GuildInfoDocumentation.lua:345-398), and C_GuildInfo.Invite, which is not, is
-- refused all the same (0.25.1). What the game does run is its own slash command in a macro the player clicks :
-- /gpromote (a secure slash command, Blizzard_ChatFrameBase\Shared\SlashCommands.lua:778-784) and /gmotd (1094-1096).
-- Dawnwatch never calls any of them itself : UI\GameButton.lua. The guild's information has no slash command.

local Plain = Compat.Plain

-- The guild's ranks by position, 0 the Guild Master : { [0] = "Highlord", [1] = ..., n = count }, or nil when the
-- game will not say (then the ranks someone holds, from the roster, stand in : Officers.Ranks).
function Compat.RankNames()
	if type(GuildControlGetNumRanks) ~= "function" or type(GuildControlGetRankName) ~= "function" then return nil end
	local count = Plain(Try(GuildControlGetNumRanks))
	if type(count) ~= "number" or count < 1 or count > 20 then return nil end
	local out = { n = count }
	for index = 1, count do
		local name = Try(GuildControlGetRankName, index)
		if type(name) ~= "string" or IsSecret(name) then return nil end
		out[index - 1] = U.Clean(name, 32)
	end
	return out
end

local function Yes(ask)
	if type(ask) ~= "function" then return nil end
	local can = Plain(Try(ask))
	if can == true or can == 1 then return true end
	if can == false or can == 0 then return false end
	return nil
end

-- May the player's rank promote, set the message of the day, change the guild's information ? true, false, or nil
-- when the client will not say. The game's own guild window asks the same (Blizzard_Communities\GuildRoster.lua:53,
-- GuildInfo.lua:48-57).
function Compat.CanPromote() return Yes(CanGuildPromote) end
function Compat.CanEditMOTD() return Yes(CanEditMOTD) end
function Compat.CanEditGuildInfo() return Yes(CanEditGuildInfo) end

-- The guild's information text (the game's guild window, Info), or nil when there is none or the game hides it.
function Compat.GuildInfoText()
	local read = C_GuildInfo and C_GuildInfo.GetInfoText
	if type(read) ~= "function" then read = GetGuildInfoText end
	if type(read) ~= "function" then return nil end
	local text = Try(read)
	if type(text) ~= "string" or IsSecret(text) then return nil end
	return U.Clean(text, 500)
end

-- The game's own guild news, where this client has it : { { index, sticky, who, what, day, month, year }, ... }
-- (headers left out), or nil when the client has none. QueryGuildNews asks the server ; GUILD_NEWS_UPDATE follows.
function Compat.AskGuildNews()
	if type(QueryGuildNews) == "function" then Try(QueryGuildNews) end
end

-- The kinds of news, as the game numbers them (Blizzard_FrameXML\GuildUtil.lua:1-11) : loot carries an item link.
local NEWS_LOOT = { [3] = true, [4] = true, [5] = true, [8] = true }
local NEWS_WORDS = { [0] = "%s", [1] = "%s earned %s", [2] = "%s defeated %s", [3] = "%s looted %s", [4] = "%s crafted %s",
	[5] = "%s bought %s", [6] = "The guild reached a level", [7] = "%s founded the guild", [8] = "%s looted %s", [9] = "%s: %s" }

-- One piece of news in words : the game's own sentence (GUILD_NEWS_FORMAT<kind>) where it has one, else Dawnwatch's.
local function NewsLine(kind, who, what)
	local format = _G["GUILD_NEWS_FORMAT" .. tostring(kind)]
	if type(format) ~= "string" or IsSecret(format) then format = NEWS_WORDS[kind] or "%s: %s" end
	local ok, text = pcall(string.format, format, who, what)
	if not ok then text = who .. ": " .. what end
	return U.Clean(text, 160)
end

function Compat.GuildNews()
	local read = C_GuildInfo and C_GuildInfo.GetGuildNewsInfo
	if type(GetNumGuildNews) ~= "function" or type(read) ~= "function" then return nil end
	local count = Plain(Try(GetNumGuildNews))
	if type(count) ~= "number" then return nil end
	local out = {}
	for index = 1, math.min(count, 100) do
		local info = Try(read, index)
		if type(info) == "table" and not IsSecret(info) and Plain(info.isHeader) ~= true then
			local kind, who, what = Plain(info.newsType), Plain(info.whoText), Plain(info.whatText)
			who = type(who) == "string" and U.Clean(who, 48) or "Someone"
			local link, shown
			if type(what) == "string" then
				-- an item's link is kept whole for its tooltip ; the words show its name in brackets
				local id, name = U.ItemLink(what)
				if NEWS_LOOT[kind] and id then link, shown = what, "[" .. U.Clean(name or ("item " .. id), 60) .. "]" else shown = U.Clean(what, 80) end
			else
				shown = ""
			end
			local day, month = Plain(info.day), Plain(info.month)
			out[#out + 1] = { index = index, sticky = Plain(info.isSticky) == true, kind = kind, who = who, what = shown, link = link,
				day = type(day) == "number" and day + 1 or nil, month = type(month) == "number" and month + 1 or nil, -- the game counts both from 0
				text = kind == 0 and shown or NewsLine(kind, who, shown) }
		end
	end
	return out
end

-- Pin a piece of the game's guild news to its top, or take it off (the game's own news menu does this :
-- Blizzard_Communities\GuildNews.lua:265-273). false when this client has no way to.
function Compat.PinNews(index, pinned)
	if type(GuildNewsSetSticky) ~= "function" then return false end
	return (pcall(GuildNewsSetSticky, index, pinned and 1 or 0))
end

function Compat.CanPinNews() return type(GuildNewsSetSticky) == "function" end

-- 0.40.2 : the game's own guild window, and its Add Member box, for Dawnwatch's secure button to press its buttons
-- (UI\GameButton.lua, Overlay). Dawnwatch never opens the window from its own code (until 0.40.1 Guild Info did, with
-- ToggleGuildFrame) : what an addon's call shows runs as the addon's, and the window's own Invite Members would then
-- be refused too.
--
-- The game's guild micro button, which opens its guild window as Shift+J does (Blizzard_MicroMenu\Mainline\
-- MainMenuBarMicroButtons.lua:1317-1325, ToggleGuildFrame) ; nil when this client has none, or it is off.
function Compat.GuildWindowButton()
	local button = GuildMicroButton
	if type(button) ~= "table" or type(button.IsEnabled) ~= "function" then return nil end
	local ok, on = pcall(button.IsEnabled, button)
	if not ok or not on then return nil end
	return button
end

-- Whether the game's guild window is open. It opens in the game's middle layer (no strata of its own :
-- Blizzard_Communities\CommunitiesFrame.xml:303), below the hub's HIGH, so an open hub may hide it.
function Compat.GuildWindowShown()
	local frame = CommunitiesFrame
	if type(frame) ~= "table" or type(frame.IsVisible) ~= "function" then return false end
	local ok, shown = pcall(frame.IsVisible, frame)
	return ok and shown and true or false
end

-- The guild micro button in words, for the self-check : what a secure "click" needs of it (SECURE_ACTIONS.click,
-- Blizzard_FrameXML\SecureTemplates.lua:557-564).
function Compat.GuildWindowButtonFacts()
	local button = GuildMicroButton
	if type(button) ~= "table" then return "the game's guild button: none on this client" end
	local function Ask(method, ...)
		if type(button[method]) ~= "function" then return "not known" end
		local ok, answer = pcall(button[method], button, ...)
		if not ok then return "not known" end
		return answer and "yes" or "no"
	end
	local scripted = "not known"
	if Enum and Enum.ForbiddenAspect and Enum.ForbiddenAspect.ScriptedInput then
		scripted = Ask("HasAnyForbiddenAspects", Enum.ForbiddenAspect.ScriptedInput)
	end
	return "the game's guild button: shown " .. Ask("IsVisible") .. ", on " .. Ask("IsEnabled") .. ", held back "
		.. Ask("HasAccessConstraints") .. ", scripted clicks refused " .. scripted .. "; the guild window "
		.. (Compat.GuildWindowShown() and "open" or "closed")
end

-- The guild window's own Invite Members button (Blizzard_Communities\CommunitiesFrame.xml:582,
-- CommunitiesInvitationFrame.lua:111-117), when the window is open on the guild and the button is on ; else nil and
-- why : "closed" (the window is not open), "other" (it shows another community), "off" (the game turned the button
-- off : the rank may not invite, or the guild is full : CommunitiesFrame.lua:1520-1540), "missing" (no such window).
function Compat.GuildInviteButton()
	local frame = CommunitiesFrame
	if type(frame) ~= "table" or type(frame.InviteButton) ~= "table" or type(frame.GetSelectedClubId) ~= "function" then return nil, "missing" end
	if not frame:IsVisible() then return nil, "closed" end
	local ok, chosen = pcall(frame.GetSelectedClubId, frame)
	local guild
	if C_Club and type(C_Club.GetGuildClubId) == "function" then
		local found, id = pcall(C_Club.GetGuildClubId)
		if found then guild = id end
	end
	if not ok or chosen == nil or guild == nil or IsSecret(chosen) or IsSecret(guild) or chosen ~= guild then return nil, "other" end
	if not frame.InviteButton:IsEnabled() then return nil, "off" end
	return frame.InviteButton
end

-- The name box of the game's own Add Member box, when it is open (ADD_GUILDMEMBER, or ADD_GUILDMEMBER_WITH_FINDER_LINK
-- when the guild has a Guild Finder listing : Blizzard_FrameXMLUtil\CommunitiesUtil.lua:240-251) ; nil when it is not.
-- The game fills it so itself, when a player's name is Shift-clicked in chat (Blizzard_UIPanels_Game\Mainline\
-- ItemRefHandlers.lua:24-28). Writing into it leaves its Accept the game's : the box's OnTextChanged, run by that
-- writing, writes nothing the Accept reads (Blizzard_StaticPopup\SharedTemplates.lua:69-79, AutoComplete.lua's
-- AutoCompleteEditBox_OnTextChanged), and the Accept takes the name from the box itself (GameDialogDefs.lua:945).
function Compat.GuildInviteBox()
	if type(StaticPopup_Visible) ~= "function" then return nil end
	for _, which in ipairs({ "ADD_GUILDMEMBER", "ADD_GUILDMEMBER_WITH_FINDER_LINK" }) do
		local ok, name, dialog = pcall(StaticPopup_Visible, which)
		if ok and type(name) == "string" then
			local box
			if type(dialog) == "table" and type(dialog.GetEditBox) == "function" then
				local found, edit = pcall(dialog.GetEditBox, dialog)
				if found then box = edit end
			end
			box = box or _G[name .. "EditBox"]
			if type(box) == "table" and type(box.SetText) == "function" then return box end
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- The game's own guild log (who joined, left, was removed or changed rank), where this client has it. It
-- tells how long ago a thing happened in years, months, days and hours, to the hour and no finer.
-- A list of { kind = "join" | "quit" | "remove" | "promote" | "demote" | "invite", who, whom, rank,
-- ago = seconds, months, years } ; nil when the client has no such log.

local function LogName(value)
	if type(value) ~= "string" or IsSecret(value) then return nil end
	return U.Name(U.Clean(value, 48))
end

local function LogSpan(value)
	if type(value) ~= "number" or IsSecret(value) or value < 0 or value > 100000 then return 0 end
	return math.floor(value)
end

function Compat.GuildLog()
	if type(GetNumGuildEvents) ~= "function" or type(GetGuildEventInfo) ~= "function" then return nil end
	local count = Try(GetNumGuildEvents)
	if type(count) ~= "number" or IsSecret(count) then return nil end
	local out = {}
	for index = 1, math.min(count, 500) do
		local kind, who, whom, rank, years, months, days, hours = Try(GetGuildEventInfo, index)
		if type(kind) == "string" and not IsSecret(kind) then
			years, months, days, hours = LogSpan(years), LogSpan(months), LogSpan(days), LogSpan(hours)
			out[#out + 1] = { kind = kind, who = LogName(who), whom = LogName(whom),
				rank = type(rank) == "string" and not IsSecret(rank) and U.Clean(rank, 32) or nil,
				ago = ((years * 365 + months * 30 + days) * 24 + hours) * 3600, months = months, years = years }
		end
	end
	return out
end

-- Ask the game for its guild log ; GUILD_EVENT_LOG_UPDATE says when it is there. false when it cannot be asked.
function Compat.RequestGuildLog()
	if type(QueryGuildEventLog) ~= "function" then return false end
	Try(QueryGuildEventLog)
	return true
end

-- One of the game's own sentences by its global name ("ERR_GUILD_JOIN_S"), in the client's language.
-- nil when this client has none by that name.
function Compat.GameText(name)
	local text = _G[name]
	if type(text) ~= "string" or IsSecret(text) or text == "" then return nil end
	return text
end

------------------------------------------------------------------------------------------------------------
-- The player's group. Read only. (What the raid tools needed of the group, its loot and the trade window went with
-- them in 0.31.0 : attic\dawnwatch-0.30-raid-tools.)

function Compat.InRaid()
	return Compat.Plain(Try(IsInRaid)) == true
end

function Compat.InGroup()
	return Compat.Plain(Try(IsInGroup)) == true
end

-- (0.25.0) The unit of a member of the player's group ("raid7", "party2", "player"), when they are online and close
-- enough for the game to draw them (UnitIsVisible) ; else nil. A model can then show them as they are.
function Compat.UnitInSight(name)
	if not name then return nil end
	local unit
	if Compat.FullName("player") == name then
		unit = "player"
	elseif Compat.InRaid() then
		local count = tonumber(Compat.Plain(Try(GetNumGroupMembers))) or 0
		for index = 1, math.min(count, 40) do
			if U.Name(Compat.Plain((Try(GetRaidRosterInfo, index)))) == name then unit = "raid" .. index end
		end
	elseif Compat.InGroup() then
		for index = 1, 4 do
			if Compat.FullName("party" .. index) == name then unit = "party" .. index end
		end
	end
	if not unit then return nil end
	if unit ~= "player" and (Compat.Plain(Try(UnitIsConnected, unit)) ~= true or Compat.Plain(Try(UnitIsVisible, unit)) ~= true) then return nil end
	return unit
end

-- The trade window, only read : who it is with (the game's unit "NPC" while it is open), and the links of what lies in it,
-- the player's six slots and the other's (the seventh is the one that is not traded).
function Compat.TradePartner()
	return Compat.FullName("NPC")
end

function Compat.TradeLinks()
	local gave, got = {}, {}
	for slot = 1, 6 do
		gave[#gave + 1] = Compat.Plain(Try(GetTradePlayerItemLink, slot))
		got[#got + 1] = Compat.Plain(Try(GetTradeTargetItemLink, slot))
	end
	return gave, got
end

------------------------------------------------------------------------------------------------------------
-- WoW Forever's native Group Finder. Only read what Blizzard's browse panel
-- has already received. Never initiate a search, listing, invitation or application.
function Compat.GroupFinderStatus()
	local api = C_LFGList
	if not api or type(api.GetSearchResultInfo) ~= "function"
		or type(api.GetFilteredSearchResults) ~= "function" then return false end
	return Compat.Plain(Try(api.IsPremadeGroupFinderEnabled)) ~= false
end

function Compat.GroupFinderResults()
	if not Compat.GroupFinderStatus() then return nil end
	local _, result = Try(C_LFGList.GetFilteredSearchResults)
	result = Compat.Plain(result)
	return type(result) == "table" and result or nil
end

function Compat.GroupFinderEntry(id)
	if not Compat.GroupFinderStatus() then return nil end
	local result
	if id == nil then
		-- GetActiveEntryInfo can also reflect a party leader's listing.
		if Compat.Plain(Try(IsInGroup)) == true and Compat.Plain(Try(UnitIsGroupLeader, "player")) ~= true then return nil end
		result = Compat.Plain(Try(C_LFGList.GetActiveEntryInfo))
	else
		result = Compat.Plain(Try(C_LFGList.GetSearchResultInfo, id))
	end
	if type(result) ~= "table" or IsSecret(result.isDelisted) or result.isDelisted == true then return nil end
	local owner = Compat.Plain(result.leaderName)
	if id == nil then owner = ns.Me() end
	if type(owner) ~= "string" or owner == "" then return nil end
	local activities = Compat.Plain(result.activityIDs)
	if type(activities) ~= "table" then return nil end
	local labels, cat, cap, knownCap = {}, nil, nil, true
	for i = 1, math.min(#activities, 20) do
		local key = Compat.Plain(activities[i])
		local info = type(key) == "number" and Compat.Plain(Try(C_LFGList.GetActivityInfoTable, key))
		if type(info) == "table" then
			local full = Compat.Plain(info.fullName)
			local label = type(full) == "string" and U.Clean(full, 52)
			if label and label ~= "" then labels[#labels + 1] = label end
			local c = Compat.Plain(info.categoryID)
			if i == 1 then cat = c elseif c ~= cat then cat = false end
			local max = Compat.Plain(info.maxNumPlayers)
			if type(max) ~= "number" or max < 2 or (cap and max ~= cap) then knownCap = false else cap = max end
		else
			cat, knownCap = false, false
		end
	end
	if #labels == 0 then return nil end
	local n = Compat.Plain(result.numMembers)
	local seats = id ~= nil and knownCap and cap and type(n) == "number" and n > 0 and math.max(0, cap - n) or nil
	return { owner = owner, title = labels[1], where = labels[1], category = cat,
		count = #labels, seats = seats, own = id == nil }
end

------------------------------------------------------------------------------------------------------------
-- (0.46.0) The player's group, someone's guild, and the game's right-click menus and unit tooltips, for the guild's
-- avoid list (Features\Avoid.lua).

-- The group's unit tokens, whoever stands behind them : raid1.. or party1..party4 ; none without a group.
function Compat.GroupUnits()
	local out = {}
	if Compat.Plain(Try(IsInRaid)) == true then
		local count = tonumber(Compat.Plain((Try(GetNumGroupMembers)))) or 0
		for index = 1, math.min(count, 40) do out[index] = "raid" .. index end
	elseif Compat.InGroup() then
		for index = 1, 4 do out[index] = "party" .. index end
	end
	return out
end

local function Described(unit)
	local name = Compat.FullName(unit)
	if not name or name == UNKNOWNOBJECT or name == UNKNOWN then return nil end
	local _, class = Try(UnitClass, unit)
	class = Compat.Plain(class)
	-- the client knows it only of those in sight
	local guild = Compat.Plain((Try(GetGuildInfo, unit)))
	return { name = name, class = U.CLASSES[class or ""] and class or nil, guild = type(guild) == "string" and guild ~= "" and guild or nil }
end

-- A member of the group : { name, class, guild (nil when none, or not in sight) }. nil for an empty place and for the
-- player ; nil, true for someone whose name the client does not give yet.
function Compat.GroupMember(unit)
	if Compat.Plain(Try(UnitExists, unit)) ~= true or Compat.Plain(Try(UnitIsUnit, unit, "player")) == true then return nil end
	local member = Described(unit)
	if not member then return nil, true end
	return member
end

-- The same of any unit that is another player of the player's own side ; nil for everyone and everything else.
function Compat.Friend(unit)
	if Compat.Plain(Try(UnitExists, unit)) ~= true or Compat.Plain(Try(UnitIsPlayer, unit)) ~= true then return nil end
	if Compat.Plain(Try(UnitIsUnit, unit, "player")) == true then return nil end
	local theirs, mine = Compat.Plain((Try(UnitFactionGroup, unit))), Compat.Plain((Try(UnitFactionGroup, "player")))
	if not theirs or theirs ~= mine then return nil end
	return Described(unit)
end

-- Someone's class and guild by their GUID : the guild only while they are in sight.
function Compat.ByGUID(guid)
	guid = Compat.Plain(guid)
	if type(guid) ~= "string" then return nil end
	local class, guild
	if type(UnitTokenFromGUID) == "function" then
		local unit = Compat.Plain((Try(UnitTokenFromGUID, guid)))
		local who = type(unit) == "string" and Described(unit)
		if who then class, guild = who.class, who.guild end
	end
	if not class and type(GetPlayerInfoByGUID) == "function" then
		local _, token = Try(GetPlayerInfoByGUID, guid)
		token = Compat.Plain(token)
		if U.CLASSES[token or ""] then class = token end
	end
	return class, guild
end

-- Lines of Dawnwatch's own in the right-click menus of other players : fill(root, context) each time one opens. Not
-- while the game is played with a controller : its menu code walks the entries itself, and an addon's among them
-- taints it. Returns whether the client has such menus.
local UNIT_MENUS = { "PLAYER", "ENEMY_PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FRIEND", "CHAT_ROSTER", "COMMUNITIES_WOW_MEMBER" }
function Compat.OnUnitMenu(fill)
	if type(Menu) ~= "table" or type(Menu.ModifyMenu) ~= "function" then return false end
	local ready = false      -- the game may run the function at once, for a menu opened before
	for _, which in ipairs(UNIT_MENUS) do
		pcall(Menu.ModifyMenu, "MENU_UNIT_" .. which, function(_, root, context)
			if not ready then return end
			if type(InputUtil) == "table" and Compat.Plain(Try(InputUtil.IsGamepadUIEnabled)) == true then return end
			ns.Safely(fill, root, context)
		end)
	end
	ready = true
	return true
end

-- Lines of Dawnwatch's own in the tooltip of a unit : fill(tooltip, unit). Returns whether the client can.
function Compat.OnUnitTooltip(fill)
	local kinds = type(Enum) == "table" and Enum.TooltipDataType
	if type(TooltipDataProcessor) ~= "table" or type(TooltipDataProcessor.AddTooltipPostCall) ~= "function" or not (kinds and kinds.Unit) then return false end
	return (pcall(TooltipDataProcessor.AddTooltipPostCall, kinds.Unit, function(tooltip)
		if tooltip ~= GameTooltip or type(tooltip.GetUnit) ~= "function" then return end
		local _, unit = Try(tooltip.GetUnit, tooltip)
		unit = Compat.Plain(unit)
		if type(unit) == "string" then ns.Safely(fill, tooltip, unit) end
	end))
end
