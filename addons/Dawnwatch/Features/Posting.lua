-- Dawnwatch: posting the guild's ads (0.19.0, the user: "I want it to be easy to post messages to General, Trade,
-- Looking For Guild, etc."). For officers ; since 0.40.0 (the user : "any person with the ability to invite to guild
-- gets access to post recruiting messages, but only officers can add/remove/edit them") also for every member whose
-- rank may invite to the guild (the game's CanGuildInvite), who posts the officers' ads as they are.
--
--   * The texts : up to five ads, the whisper to a potential member and the whisper to a new one. One sheet
--     (Features\Sheets.lua) that officers write and all of them keep, so an ad written once is everyone's.
--   * The channels : whichever public channels the player has joined, as the game lists them (General, Trade,
--     LookingForGroup, a realm's own ...). Their names differ by zone and realm, so none is assumed.
--   * Post : one chat line in that channel, from the player's click, said by the player. When the game will not
--     take it from an addon, it waits in the game's chat box for Enter. Those who post tell each other where an ad
--     went (`RP`), so that nobody posts in Trade a minute after another : Post asks twice then.
local ADDON, ns = ...

local Config, U, P, Comms, Store, Compat, Sheets = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store, ns.Compat, ns.Sheets

local Posting = ns.Part("Posting")

local TITLE_LETTERS, TEXT_BYTES = 30, 255

-- A poster's word that an ad went into a channel : the channel's name, the ad's number. Who and when are the
-- sender and the moment it arrives.
P.Define("RP", { { "chan", P.Text(40), P.REQUIRED }, { "ad", P.Int(0, 9, 0) } })

------------------------------------------------------------------------------------------------------------
-- The texts

local DEFAULT = {
	ads = { { "Recruiting", "{guild} is recruiting players of every level: levelling, dungeons, raids and world PvP together. Whisper me to join or to ask anything." } },
	pitch = "Hi {name}! I'm an officer of {guild}. We're recruiting and you're not in a guild yet: would you like an invite, or to hear more first?",
	welcome = "Welcome to {guild}, {name}! Ask any of us when you need a hand.",
}

local function Bytes(text) return U.Bytes(U.Clean(text or ""), TEXT_BYTES) end

local function Encode(fields)
	local ads = {}
	for index, ad in ipairs(fields.ads) do ads[index] = P.Esc(ad[1]) .. ":" .. P.Esc(ad[2]) end
	return Sheets.Pack({ { "a", table.concat(ads, ","), true }, { "p", fields.pitch }, { "w", fields.welcome } })
end

local function Decode(text)
	local raw = Sheets.Unpack(text)
	local ads = {}
	if type(raw.a) == "string" and raw.a ~= "" then
		for _, item in ipairs(U.Split(raw.a, ",")) do
			local title, body = item:match("^([^:]*):([^:]*)$")
			if not title or #ads >= Config.ADS_MOST then return nil end
			body = U.Bytes(U.Clean(P.Unesc(body)), TEXT_BYTES)
			if body == "" then return nil end
			ads[#ads + 1] = { U.Clean(P.Unesc(title), TITLE_LETTERS), body }
		end
	end
	return { ads = ads, pitch = Bytes(raw.p and P.Unesc(raw.p) or ""), welcome = Bytes(raw.w and P.Unesc(raw.w) or "") }
end

local book = Sheets.New({
	name = "recruittexts", kind = "RT", scope = "G", word = true, keep = 30 * 86400,
	editor = function(name) return ns.Officers.IsOfficer(name) end,
	encode = Encode, decode = Decode,
})
Posting.book = book

-- The texts as the officers keep them ; Dawnwatch's own until an officer writes any. The second value : whether
-- they are still Dawnwatch's own.
function Posting.Texts()
	local sheet = book:Get("texts")
	if sheet then
		local fields = sheet.fields
		return { ads = fields.ads, pitch = fields.pitch ~= "" and fields.pitch or DEFAULT.pitch, welcome = fields.welcome ~= "" and fields.welcome or DEFAULT.welcome }, false
	end
	return U.Copy(DEFAULT), true
end

function Posting.Am()
	return ns.Officers.IsOfficer(ns.Me() or "")
end

-- May the player post the guild's ads (0.40.0) : an officer, or a member whose rank may invite to the guild. Only
-- officers write, change and remove them (Posting.Am).
function Posting.CanPost()
	if not ns.Guild() then return false end
	return Posting.Am() or Compat.CanInvite() == true
end

local function Write(change)
	if not Posting.Am() then return false, "Only officers change the guild's ads." end
	local fields = U.Copy((Posting.Texts()))
	local why = change(fields)
	if why then return false, why end
	local done, problem = book:Write("texts", fields)
	return done ~= nil, problem
end

-- index nil : a new ad at the end.
function Posting.SaveAd(index, title, text)
	title, text = U.Clean(title or "", TITLE_LETTERS), U.Clean(text or "")
	if text == "" then return false, "Type the ad first." end
	if #text > TEXT_BYTES then return false, "A chat line holds " .. TEXT_BYTES .. " letters at most; this ad has " .. #text .. "." end
	return Write(function(fields)
		if title == "" then title = "Ad " .. (index or (#fields.ads + 1)) end
		if index and fields.ads[index] then
			fields.ads[index] = { title, text }
		else
			if #fields.ads >= Config.ADS_MOST then return Config.ADS_MOST .. " ads is the most: change or remove one." end
			fields.ads[#fields.ads + 1] = { title, text }
		end
	end)
end

function Posting.RemoveAd(index)
	return Write(function(fields)
		if not fields.ads[index] then return "That ad is gone." end
		table.remove(fields.ads, index)
	end)
end

-- Ad `index` one place up (delta -1) or down (1) the list, for every officer.
function Posting.MoveAd(index, delta)
	return Write(function(fields)
		local other = index + delta
		if not fields.ads[index] then return "That ad is gone." end
		if not fields.ads[other] then return delta < 0 and "It is the first already." or "It is the last already." end
		fields.ads[index], fields.ads[other] = fields.ads[other], fields.ads[index]
	end)
end

-- which : "pitch" (to a potential member) or "welcome" (to a new member) ; "" puts Dawnwatch's own back.
function Posting.SaveText(which, text)
	if which ~= "pitch" and which ~= "welcome" then return false, "No such text." end
	text = U.Clean(text or "")
	if #text > TEXT_BYTES then return false, "A whisper holds " .. TEXT_BYTES .. " letters at most; this one has " .. #text .. "." end
	return Write(function(fields) fields[which] = text end)
end

-- {name} : the first name of whom it is for ; {guild} : the guild's name. mark : what stands for the name when
-- nobody's is known yet (a text shown as it will read, while it is written).
function Posting.Fill(text, name, mark)
	local function Plainly(value) return (tostring(value or ""):gsub("%%", "%%%%")) end
	text = tostring(text or ""):gsub("{guild}", Plainly(ns.Guild() or "the guild"))
	text = text:gsub("{name}", Plainly(mark or (name and U.FirstName(name)) or "there"))
	return text
end

-- How long a text will be once it is said, the guild's name filled in. named : a whisper's, its {name} counted as
-- long as a first name can be (12 letters).
function Posting.Length(text, named)
	return #Posting.Fill(U.Clean(text or ""), nil, named and "nnnnnnnnnnnn" or nil)
end
Posting.TEXT_BYTES = TEXT_BYTES

------------------------------------------------------------------------------------------------------------
-- Where ads went : channel name -> { by, at } (the guild's, kept a day)

local posts               -- saved, per guild
local drafted             -- { text, chan, ad, at } : a line waiting in the game's chat box for the player's Enter

local function Record(chan, by, ad)
	if not posts then return end
	posts[chan] = { by = by, at = ns.Now(), ad = ad }
	-- the oldest go first beyond the limit
	local names = {}
	for name in pairs(posts) do names[#names + 1] = name end
	if #names > Config.POSTS_KEPT then
		table.sort(names, function(a, b) return posts[a].at < posts[b].at end)
		for index = 1, #names - Config.POSTS_KEPT do posts[names[index]] = nil end
	end
	ns.Fire("POSTING_CHANGED")
end

-- The guild's last post in a channel : { by, at, ad } or nil.
function Posting.Last(chan)
	local last = posts and posts[chan]
	if last and ns.Now() - last.at < 86400 then return last end
	return nil
end

-- The channels the player is in, each with the guild's last post there.
function Posting.Channels()
	local list = Compat.Channels()
	for _, channel in ipairs(list) do channel.last = Posting.Last(channel.name) end
	return list
end

-- The ad as it will be said : nil and why when it cannot be.
function Posting.Line(index)
	local ad = (Posting.Texts()).ads[index or 0]
	if not ad then return nil, "Choose an ad first." end
	local line = Posting.Fill(ad[2])
	if #line > TEXT_BYTES then return nil, "With the guild's name filled in, this ad is " .. #line .. " letters: a chat line holds " .. TEXT_BYTES .. "." end
	return line
end

-- Say ad `index` in channel `number`. From the player's click only. force : post although the guild posted there
-- a short while ago. Returns "sent" / "drafted" and a sentence ; or nil, why ("recent" : ask again), a sentence.
function Posting.Post(index, number, force)
	if not Posting.CanPost() then return nil, "officer", "Only officers and the ranks that may invite to the guild post its ads." end
	local line, problem = Posting.Line(index)
	if not line then return nil, "ad", problem end
	local channel
	for _, one in ipairs(Compat.Channels()) do
		if one.number == number then channel = one end
	end
	if not channel then return nil, "channel", "You are not in that channel any more. Refresh the list." end
	if not channel.active then return nil, "channel", channel.name .. " is not open here: Trade, for one, only works in a city." end
	local last = Posting.Last(channel.name)
	if last and not force and ns.Now() - last.at < Config.POST_GAP then
		return nil, "recent", (last.by == ns.Me() and "You" or last.by) .. " posted in " .. channel.name .. " " .. U.Since(ns.Now() - last.at) .. ". Click again to post anyway."
	end
	local how = Compat.SendChannelChat(line, number)
	if how == "sent" then
		Record(channel.name, ns.Me(), index)
		Comms.Send("RP", { chan = channel.name, ad = index }, { prio = 2, key = "RP:" .. channel.name })
		return "sent", "Posted in " .. channel.name .. "."
	end
	if Compat.DraftChannelChat(line, number) then
		drafted = { text = line, chan = channel.name, ad = index, at = ns.Uptime() }
		return "drafted", how == "held" and "The game holds addons' chat back just now: the ad waits in your chat box. Press Enter to post it."
			or "The game would not take the line from an addon: it waits in your chat box. Press Enter to post it."
	end
	return nil, "failed", "The chat box would not open. Copy the ad into " .. channel.name .. " by hand."
end

-- The player's own line heard in a channel : an ad sent from the chat box after all.
local function Heard(text, sender, _, _, _, _, _, number, baseName)
	if not drafted or Compat.IsSecret(text) or Compat.IsSecret(sender) or type(text) ~= "string" or type(sender) ~= "string" then return end
	if U.Name(sender) ~= ns.Me() or text ~= drafted.text or ns.Uptime() - drafted.at > 600 then return end
	local chan = drafted.chan
	local ad = drafted.ad
	drafted = nil
	Record(chan, ns.Me(), ad)
	Comms.Send("RP", { chan = chan, ad = ad }, { prio = 2, key = "RP:" .. chan })
end

-- A post the game refused a moment after taking it : the line goes to the chat box instead.
ns.Listen("CHAT_SEND_REFUSED", function(text, channel)
	if channel ~= "CHANNEL" or type(text) ~= "string" then return end
	ns.Print("The game did not post the ad. Paste it into the channel by hand: " .. text)
end)

-- 0.40.0 : from any guildmate in the roster (who posts is the rank's setting, which only each player's own game says)
Comms.On("RP", function(data, sender)
	if not ns.Officers.IsOfficer(sender) and not ns.Roster.Get(sender) then return end
	Record(data.chan, sender, data.ad)
end)

------------------------------------------------------------------------------------------------------------

local function Bind()
	posts = Store.GuildPart("posting")
	if posts then
		local now = ns.Now()
		for chan, last in pairs(posts) do
			if type(chan) ~= "string" or type(last) ~= "table" or type(last.at) ~= "number" or type(last.by) ~= "string" or now - last.at > 86400 then posts[chan] = nil end
		end
	end
	ns.Fire("POSTING_CHANGED")
end

function Posting.Describe()
	local channels = Compat.Channels()
	local names = {}
	for _, channel in ipairs(channels) do names[#names + 1] = channel.number .. ". " .. channel.name .. (channel.active and "" or " (closed here)") end
	local texts, own = Posting.Texts()
	return #channels .. " channels joined (" .. (#names > 0 and table.concat(names, ", ") or "none") .. "); " .. #texts.ads .. " ads" .. (own and ", Dawnwatch's own" or ", the officers'")
end

function Posting.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.OnEvent("CHAT_MSG_CHANNEL", Heard)
	-- the channels the player is in change as they travel
	for _, event in ipairs({ "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE", "ZONE_CHANGED_NEW_AREA" }) do
		ns.OnEvent(event, function() ns.Fire("POSTING_CHANGED") end)
	end
	ns.Listen("RECRUITTEXTS_CHANGED", function() ns.Fire("POSTING_CHANGED") end)
end
