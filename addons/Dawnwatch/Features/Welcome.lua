-- Dawnwatch: welcoming new members (0.19.0, the user: "I'd like it to be easy to welcome new members for all users
-- of dawnwatch, (optionally)"). For everyone, with a switch (Settings, Automatic).
--
-- When Dawnwatch sees someone join (the game's own line in chat, or the roster), it prints a line with a link,
-- Welcome Them : one click says the player's welcome in guild chat. The same is a button on Guild, News. An
-- officer's line also has Whisper the Guild's Welcome : the officers' welcome whisper (Recruiting, Post) in a
-- whisper to the newcomer, sent with Enter. Nothing is said without the click, and nothing pops up : a line in
-- chat is all, in a fight too.
local ADDON, ns = ...

local Config, U, Store, Compat = ns.Config, ns.Util, ns.Store, ns.Compat

local Welcome = ns.Part("Welcome")

local recent, count = {}, 0     -- handle -> { name, at } : this session's joins, for their links
local greeted = {}              -- name -> true : welcomed from this computer this session

local function Fill(text, name)
	local function Plainly(value) return (tostring(value or ""):gsub("%%", "%%%%")) end
	text = tostring(text or ""):gsub("{guild}", Plainly(ns.Guild() or "the guild"))
	return (text:gsub("{name}", Plainly(U.FirstName(name or ""))))
end

-- The line said for `name` : the player's own, or Dawnwatch's.
function Welcome.Line(name)
	local text = U.Clean(Store.Setting("welcomeText") or "", 200)
	if text == "" then text = Config.WELCOME_LINE end
	return Fill(text, name)
end

-- The newest piece of news of that member's joining.
local function Joining(name)
	for _, entry in ipairs(ns.News.List("people")) do
		if entry.kind == "join" and entry.who == name then return entry end
	end
	return nil
end

-- May this piece of news be welcomed (a join, not the player's own, recent, not done yet) ?
function Welcome.Can(entry)
	return type(entry) == "table" and entry.kind == "join" and entry.who ~= ns.Me() and not entry.welcomed and not greeted[entry.who]
		and ns.Now() - (entry.at or 0) < Config.WELCOME_DAYS * 86400
end

function Welcome.Done(name)
	local entry = Joining(name or "")
	return greeted[name or ""] == true or (entry ~= nil and entry.welcomed == true)
end

-- Say the welcome in guild chat. From the player's click only. Returns what Chat.Send did ("sent" or "drafted") and
-- a sentence, or nil and why not.
function Welcome.Greet(name)
	if type(name) ~= "string" or name == "" then return nil, "Nobody to welcome." end
	if name == ns.Me() then return nil, "That is you." end
	if Welcome.Done(name) then return nil, "You have welcomed " .. U.FirstName(name) .. " already." end
	local result, _, sentence = ns.Chat.Send(Welcome.Line(name))
	if not result then return nil, sentence or "Nothing was sent." end
	greeted[name] = true -- also when the line waits in the chat box : it is the player's to send now
	local entry = Joining(name)
	if entry then entry.welcomed = true end
	ns.Fire("NEWS_CHANGED")
	return result, sentence or ("You welcomed " .. U.FirstName(name) .. " in guild chat.")
end

-- Officers : the guild's welcome whisper, in a whisper to them (sent with Enter).
function Welcome.Whisper(name)
	if not ns.Officers.Am() then return false, "The guild's welcome whisper is for officers." end
	if not ns.Posting then return false, "Restart the game to finish updating Dawnwatch." end
	local text = ns.Posting.Fill(ns.Posting.Texts().welcome, name)
	local member = ns.Roster.Get(name)
	if not Compat.DraftWhisper(member and member.raw or name, text) then return false, "Could not open a whisper. Type /w " .. name end
	return true, "The welcome whisper to " .. name .. " is in your chat box: press Enter to send it."
end

------------------------------------------------------------------------------------------------------------
-- The line in chat when someone joins

local function Link(action, handle, label)
	return "|Haddon:" .. ADDON .. ":" .. action .. ":" .. handle .. "|h|cffefcf75[" .. label .. "]|r|h"
end

local function Joined(name)
	if type(name) ~= "string" or name == "" or name == ns.Me() then return end
	count = count + 1
	recent[count] = { name = name, at = ns.Now() }
	recent[count - Config.WELCOME_RECENT] = nil
	if not Store.Setting("welcomeOffer") then return end
	local member = ns.Roster.Get(name)
	local line = U.ClassText(member and member.class, name) .. " joined the guild. " .. Link("welcome", count, "Welcome Them")
	if ns.Officers.Am() then line = line .. " " .. Link("welcomew", count, "Whisper the Guild's Welcome") end
	ns.Notify("news", line)
end

local function OnLink(_, link)
	if type(link) ~= "string" then return end
	local action, handle = link:match("^addon:" .. ADDON .. ":(welcomew?):(%d+)")
	if not action then return end
	local join = recent[tonumber(handle)]
	if not join then return ns.Print("That line is too old: welcome them from Members, News.") end
	local _, sentence
	if action == "welcome" then _, sentence = Welcome.Greet(join.name) else _, sentence = Welcome.Whisper(join.name) end
	if sentence then ns.Print(sentence) end
end

function Welcome.Login()
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", OnLink, Welcome)
	end
end

function Welcome.Ready()
	ns.Listen("MEMBER_JOINED", Joined)
end
