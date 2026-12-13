-- Dawnwatch: notices that wait on the bell, and knowing when the player is busy (0.24.0).
--
-- Asked on 2026-12-03 : "make the rally's supressed/quiet when in dungeons/battlegrounds, in middle of auction, etc.
-- (make it have a small little notificaiton icon next to minimap or something that they can right click to dismiss
-- or click to open the rally call. Let's also setup this toast/notificaiton icon popup when a crafter gets a request
-- and they get to a main city with a bank." Three things here :
--   Busy        whether the player is in the middle of something a call's banner and warning would interrupt
--               (UI\Alert.lua asks, and keeps the call quiet)
--   the list    notices that wait for a click on the bell (UI\Bell.lua) : added, opened, dismissed, or gone by
--               themselves (the part that added one takes it away)
--   reminders   requests the player can make, told by the bell on arriving in a capital with a bank or at the bank ;
--               bank requests waiting, for officers and bankers, at the guild vault or in a capital
-- Every event used here is in this build's documentation (docs\FINDINGS.md, "Dawnwatch 0.24.0").
local ADDON, ns = ...

local Config, U, Store, Compat = ns.Config, ns.Util, ns.Store, ns.Compat
local Try, Plain = Compat.Try, Compat.Plain

local Notices = ns.Part("Notices")

------------------------------------------------------------------------------------------------------------
-- Busy

-- What can keep the player busy, in the order it is named : each with its switch (Settings, Notices), and whether it
-- passes in minutes (then a call kept quiet shows its banner when it is over).
Notices.BUSY = {
	{ key = "battleground", setting = "quietBattleground", title = "In a battleground or arena" },
	{ key = "instance", setting = "quietInstance", title = "In a dungeon or raid" },
	{ key = "combat", setting = "quietCombat", title = "In combat", passes = true },
	{ key = "auction", setting = "quietAuction", title = "At the auction house", passes = true },
	{ key = "mail", setting = "quietMail", title = "At the mailbox", passes = true },
	{ key = "bank", setting = "quietBank", title = "At the bank or the guild vault", passes = true },
	{ key = "trade", setting = "quietTrade", title = "Trading, or at a vendor", passes = true },
}
local busyOf = {}
for _, busy in ipairs(Notices.BUSY) do busyOf[busy.key] = busy end

-- The game's windows, by the events that open and close them, and the busy each one is.
local WINDOWS = {
	{ "auction", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" },
	{ "mail", "MAIL_SHOW", "MAIL_CLOSED" },
	{ "bank", "BANKFRAME_OPENED", "BANKFRAME_CLOSED" },
	{ "bank", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED" },
	{ "trade", "TRADE_SHOW", "TRADE_CLOSED" },
	{ "trade", "MERCHANT_SHOW", "MERCHANT_CLOSED" },
}
-- The same windows as the interaction manager opens them (PLAYER_INTERACTION_MANAGER_FRAME_SHOW and _HIDE, with the
-- window's type) : this build's own mailbox and auction house open that way. By the names of the build's
-- Enum.PlayerInteractionType, with its numbers there (PlayerInteractionManagerConstantsDocumentation.lua).
local INTERACTIONS = {
	{ "trade", "TradePartner", 1 }, { "trade", "Merchant", 5 }, { "bank", "Banker", 8 }, { "bank", "GuildBanker", 10 },
	{ "mail", "MailInfo", 17 }, { "auction", "Auctioneer", 21 }, { "bank", "CharacterBanker", 67 }, { "bank", "AccountBanker", 68 },
}
local interactionOf = {}

local opened = {} -- [what opened a window : its event, or "interaction:" .. its type] = { key = the busy, at = ns.Uptime() } ;
                  -- a window that never said it closed is taken as closed after Config.BUSY_STALE

-- Is this busy true now, whatever its switch says ?
function Notices.Is(key)
	if key == "battleground" then return Compat.InBattleground() end
	if key == "instance" then return Compat.InInstance() and not Compat.InBattleground() end
	if key == "combat" then return Compat.InCombat() end
	for _, window in pairs(opened) do
		if window.key == key and ns.Uptime() - window.at < Config.BUSY_STALE then return true end
	end
	return false
end

-- What keeps the player busy now, of what they keep calls quiet for : its key and its words, or nil.
function Notices.Busy()
	for _, busy in ipairs(Notices.BUSY) do
		if Store.Setting(busy.setting) and Notices.Is(busy.key) then return busy.key, busy.title end
	end
	return nil
end

-- Does this busy pass in minutes (a window, a fight), rather than last (an instance) ?
function Notices.Passes(key)
	return busyOf[key] ~= nil and busyOf[key].passes == true
end

-- Nothing keeps the player busy any more : UI\Alert.lua shows the calls it kept quiet, if they are still open.
local function Free()
	if not Notices.Busy() then ns.Fire("NOTICES_FREE") end
end

------------------------------------------------------------------------------------------------------------
-- The list : { key, kind, text, at, open = function }, oldest first. Kept for the session only.

local list = {}

local function Find(key)
	for index, notice in ipairs(list) do
		if notice.key == key then return index end
	end
	return nil
end

-- Add one ; one with the same key is replaced, and counts as new. Returns whether it was added.
function Notices.Add(notice)
	if type(notice) ~= "table" or type(notice.key) ~= "string" or type(notice.text) ~= "string" then return false end
	local index = Find(notice.key)
	if index then table.remove(list, index) end
	notice.at = ns.Now()
	list[#list + 1] = notice
	ns.Fire("NOTICES_CHANGED", notice.key, true)
	return true
end

-- New words for one that is there (a count that changed), without making it new.
function Notices.Reword(key, text)
	local index = Find(key)
	if not index or type(text) ~= "string" or list[index].text == text then return false end
	list[index].text = text
	ns.Fire("NOTICES_CHANGED", key, false)
	return true
end

function Notices.Remove(key)
	local index = Find(key)
	if not index then return false end
	table.remove(list, index)
	ns.Fire("NOTICES_CHANGED", key, false)
	return true
end

function Notices.Get(key)
	local index = Find(key)
	return index and list[index] or nil
end

function Notices.Count() return #list end
function Notices.Newest() return list[#list] end

-- Newest first.
function Notices.List()
	local out = {}
	for index = #list, 1, -1 do out[#out + 1] = list[index] end
	return out
end

-- Open one (the newest, without a key) : it leaves the list, and what it stands for opens.
function Notices.Open(key)
	local notice = key and Notices.Get(key) or Notices.Newest()
	if not notice then return false end
	Notices.Remove(notice.key)
	if type(notice.open) == "function" then ns.Safely(notice.open) end
	return true
end

-- Dismiss one (the newest, without a key) : it leaves the list, and the part that added it is told.
function Notices.Dismiss(key)
	local notice = key and Notices.Get(key) or Notices.Newest()
	if not notice then return false end
	Notices.Remove(notice.key)
	if type(notice.dismiss) == "function" then ns.Safely(notice.dismiss) end
	return true
end

function Notices.DismissAll()
	while #list > 0 do Notices.Dismiss(list[#list].key) end
end

-- The soft click when something comes to the bell : never the warning, and only while the bell shows.
function Notices.Chime()
	if Store.Setting("bell") and Store.Setting("bellSound") then Compat.Sound("click") end
end

------------------------------------------------------------------------------------------------------------
-- Reminders

local here                -- the capital the player stands in (its map number), or nil
local told = {}           -- requests the crafter's reminder has named : [id] = true
local toldAt, vaultAt     -- when each reminder last spoke (ns.Uptime())

-- The capital with a bank the player stands in : its map number, or nil (Config.CAPITALS, by this build's UiMap).
function Notices.Capital()
	if not (C_Map and C_Map.GetBestMapForUnit) or Compat.InInstance() then return nil end
	local map = Plain(Try(C_Map.GetBestMapForUnit, "player"))
	return type(map) == "number" and Config.CAPITALS[map] and map or nil
end

local function Count(count, one, many) return count .. " " .. (count == 1 and one or many) end

local function CrafterWords(count) return Count(count, "request", "requests") .. " you can make" end
local function VaultWords(count) return Count(count, "bank request waits", "bank requests wait") .. " for an answer" end

-- On the bell ; with the bell switched off, a chat line instead (the Chat Box's "Requests and polls").
local function Tell(notice, page)
	if Store.Setting("bell") then
		Notices.Add(notice)
		Notices.Chime()
	else
		ns.Notify("asks", notice.text .. ".  /dw " .. page)
	end
end
Notices.Tell = Tell -- for the parts that keep their own reminders (Features\Invites.lua)

-- The requests the player can make, on the bell : not again within Config.REMIND_GAP unless one of them is new.
local function Crafter()
	local open = ns.Requests and ns.Requests.ToMake() or {}
	if #open == 0 then
		Notices.Remove("requests")
		return false
	end
	local new = false
	for _, request in ipairs(open) do
		if not told[request.id] then new = true end
	end
	if not new and toldAt and ns.Uptime() - toldAt < Config.REMIND_GAP then return false end
	for _, request in ipairs(open) do told[request.id] = true end
	toldAt = ns.Uptime()
	Tell({ key = "requests", kind = "requests", text = CrafterWords(#open), open = function() ns.Hub.Open("requests") end }, "requests")
	return true
end

-- For an officer or banker : bank requests nobody has answered, on the bell.
local function Vault()
	if not Store.Setting("remindVault") or not ns.Bank then return false end
	local count = ns.Bank.ToAnswer()
	if count == 0 then
		Notices.Remove("bankrequests")
		return false
	end
	if vaultAt and ns.Uptime() - vaultAt < Config.REMIND_GAP then return false end
	vaultAt = ns.Uptime()
	Tell({ key = "bankrequests", kind = "bank", text = VaultWords(count), open = function() ns.Hub.Open("bankrequests") end }, "bankrequests")
	return true
end

-- Has the player just come into a capital ?
local function Look()
	local now = Notices.Capital()
	if now and now ~= here then
		here = now
		if Store.Setting("remindCity") then Crafter() end
		Vault()
	end
	if not now then here = nil end
end
Notices.Look = Look

-- A notice of requests follows their count while it waits.
local function Recount()
	if Notices.Get("requests") and ns.Requests then
		local count = #ns.Requests.ToMake()
		if count == 0 then Notices.Remove("requests") else Notices.Reword("requests", CrafterWords(count)) end
	end
	if Notices.Get("bankrequests") and ns.Bank then
		local count = ns.Bank.ToAnswer()
		if count == 0 then Notices.Remove("bankrequests") else Notices.Reword("bankrequests", VaultWords(count)) end
	end
end

-- "busy: no ; in a capital: Stormwind City ; the bell: 2 waiting"
function Notices.Describe()
	local key, title = Notices.Busy()
	local capital = Notices.Capital()
	return "busy: " .. (key and string.lower(title) or "no") .. "; in a capital: " .. (capital and Config.CAPITALS[capital] or "no")
		.. "; the bell: " .. (#list == 0 and "nothing waits" or (#list .. " waiting")) .. (Store.Setting("bell") and "" or " (hidden)")
end

function Notices.Login()
	for _, window in ipairs(WINDOWS) do
		local busy, opening, closing = window[1], window[2], window[3]
		ns.OnEvent(opening, function() opened[opening] = { key = busy, at = ns.Uptime() } end)
		ns.OnEvent(closing, function()
			opened[opening] = nil
			Free()
		end)
	end
	local names = type(Enum) == "table" and type(Enum.PlayerInteractionType) == "table" and Enum.PlayerInteractionType or {}
	for _, interaction in ipairs(INTERACTIONS) do
		interactionOf[tonumber(names[interaction[2]]) or interaction[3]] = interaction[1]
	end
	ns.OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind)
		kind = Plain(kind)
		if interactionOf[kind] then opened["interaction:" .. kind] = { key = interactionOf[kind], at = ns.Uptime() } end
	end)
	ns.OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind)
		kind = Plain(kind)
		if kind == nil or not opened["interaction:" .. kind] then return end
		opened["interaction:" .. kind] = nil
		Free()
	end)
	ns.OnEvent("PLAYER_REGEN_ENABLED", Free)
	ns.OnEvent("PLAYER_ENTERING_WORLD", function()
		-- a loading screen closes every window
		for event in pairs(opened) do opened[event] = nil end
		Free()
		ns.After(2, Look)
	end)
	ns.OnEvent("ZONE_CHANGED_NEW_AREA", function() ns.After(1, Look) end)
	ns.OnEvent("BANKFRAME_OPENED", function()
		if Store.Setting("remindBank") then Crafter() end
	end)
	ns.OnEvent("GUILDBANKFRAME_OPENED", Vault)
	ns.Listen("REQUESTS_NEW", function()
		if here and Store.Setting("remindCity") then Crafter() end
	end)
	ns.Listen("REQUESTS_CHANGED", Recount)
	ns.Listen("BANKREQUESTS_CHANGED", Recount)
end

function Notices.Ready()
	ns.After(3, Look)
end
