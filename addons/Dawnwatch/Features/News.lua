-- Dawnwatch: guild news. Who reached a level, who joined, who left, whose rank changed : gathered on this
-- computer from what the game shows this client, kept per guild, never sent to anyone. Two guildmates may
-- well hold different news ; each has what their own client saw.
--
-- Where it comes from :
--   the roster    each read of the game's roster is compared with the one before. The first read of a session
--                 only says how things stand. A level that changed is one piece of news with the new level,
--                 however far it moved. When many members are missing at once the roster was only partly
--                 loaded, and nothing is made of that read.
--   the chat      the game's own lines "... has joined the guild", read with the client's own sentences, in
--                 whatever language they are.
--   the guild log the game's own log of joins, leaves and rank changes, where this client has it. It is to the
--                 hour and no finer, so what it tells is matched loosely against what is known already.
-- The same thing about the same member is kept once, whichever of the three told it first.
local ADDON, ns = ...

local U, Compat, Store = ns.Util, ns.Compat, ns.Store

local News = ns.Part("News")

News.KEPT = 300           -- pieces of news kept per guild
News.SAME = 2 * 3600      -- the same thing about the same member within this long is one piece of news
News.DOUBT = 120          -- a roster that looks partly loaded for this long, over three reads, is how things are
News.LOG_ASK_GAP = 300    -- the game's guild log is asked for at most this often

local KINDS = { level = true, join = true, leave = true, rank = true }
local LOG_KINDS = { join = "join", quit = "leave", remove = "leave", promote = "rank", demote = "rank" }

local entries             -- the guild's saved list, newest first : { at, kind, who, level, detail, class, down, up, cheered }
local before              -- name -> { level, rank, rankIndex, class } at the last roster read ; nil until the first
local doubt               -- { since, reads } while the roster looks partly loaded
local readers             -- the game's sentences, each as something that reads the names back out of a line
local lastAsk = -1000

local function Sound(entry)
	if not (type(entry) == "table" and type(entry.at) == "number" and KINDS[entry.kind] and type(entry.who) == "string" and entry.who ~= "") then return false end
	if entry.kind == "level" and not (type(entry.level) == "number" and entry.level >= 1 and entry.level <= 200) then return false end
	if entry.detail ~= nil and type(entry.detail) ~= "string" then return false end
	if entry.kind == "rank" and (entry.detail == nil or entry.detail == "") then return false end
	return true
end

-- What a piece of news says after the member's name : "reached level 30".
function News.Text(entry)
	if entry.kind == "level" then
		return (entry.down and "is now level " or "reached level ") .. entry.level
	elseif entry.kind == "join" then
		return "joined the guild"
	elseif entry.kind == "anniversary" then
		return ns.Paths.MonthsText(entry.months) .. " in the guild today"
	elseif entry.kind == "leave" then
		return entry.detail == "removed" and "was removed from the guild" or "left the guild"
	end
	if entry.up == true then return "was promoted to " .. entry.detail end
	if entry.up == false then return "was demoted to " .. entry.detail end
	return "is now " .. entry.detail
end

-- Newest first. filter : "level" (level-ups), "people" (joins and leaves), anything else for all of it.
function News.List(filter)
	local out = {}
	for _, entry in ipairs(entries or {}) do
		if (filter ~= "level" and filter ~= "people") or (filter == "level" and entry.kind == "level")
			or (filter == "people" and (entry.kind == "join" or entry.kind == "leave")) then
			out[#out + 1] = entry
		end
	end
	return out
end

-- The earliest join this computer's news holds for a member (0.34.0 : the paths' time in the guild), or nil.
function News.Joined(name)
	local wanted, best = U.Fold(name or ""), nil
	for _, entry in ipairs(entries or {}) do
		if entry.kind == "join" and U.Fold(entry.who) == wanted and (not best or entry.at < best) then best = entry.at end
	end
	return best
end

-- Today's guild anniversaries as pieces of news (0.34.0 ; Paths.Anniversaries) : made afresh each time and never
-- kept with the news ; a congratulation is kept a year and a bit, per member and number of months.
function News.Anniversaries()
	local out = {}
	if not ns.Paths then return out end
	local cheered = Store.GuildPart("anniversaries") or {}
	local parts = Compat.DateParts(ns.Now())
	local midnight = parts and Compat.MakeTime({ year = parts.year, month = parts.month, day = parts.day }) or ns.Now()
	for _, item in ipairs(ns.Paths.Anniversaries()) do
		out[#out + 1] = { at = midnight, kind = "anniversary", who = item.name, months = item.months, cheered = cheered[item.name .. "|" .. item.months] ~= nil or nil }
	end
	return out
end

-- Once a day, the day's anniversaries in one line (Settings, Chat Box: Guild news). Told when there are some.
local function TellAnniversaries()
	local book = Store.GuildPart("anniversaries")
	local parts = Compat.DateParts(ns.Now())
	if not book or not parts or ns.Uptime() < 60 then return end
	local today = parts.year .. "-" .. parts.month .. "-" .. parts.day
	if book.told == today then return end
	local list = ns.Paths and ns.Paths.Anniversaries() or {}
	if #list == 0 then return end
	book.told = today
	local names = {}
	for index, item in ipairs(list) do
		if index > 6 then
			names[#names] = names[#names] .. " and " .. (#list - 6) .. " more"
			break
		end
		names[#names + 1] = U.FirstName(item.name) .. " (" .. ns.Paths.MonthsText(item.months) .. ")"
	end
	ns.Notify("news", "Guild anniversaries today: " .. table.concat(names, ", ") .. ". Congratulate them on the News page: /dw news")
end

-- The piece of news already on the list that tells the same thing, if there is one.
-- live : it is happening now, so only the newest word on that member's coming and going counts (a join after a
-- leave is news, a second join is not). Otherwise it is from the log, and anything alike near its time counts.
local function Known(entry, slack, live)
	for _, old in ipairs(entries) do
		if old.who == entry.who then
			if entry.kind == "level" then
				if old.kind == "level" then return old.level == entry.level and old or nil end
			elseif entry.kind == "rank" then
				if old.kind == "rank" and old.detail == entry.detail and math.abs(old.at - entry.at) <= slack then return old end
			elseif old.kind == "join" or old.kind == "leave" then
				local alike = old.kind == entry.kind and math.abs(old.at - entry.at) <= slack
				if alike then return old end
				if live then return nil end
			end
		end
	end
	return nil
end

local function Add(entry, slack, live)
	local old = Known(entry, slack or News.SAME, live)
	if old then
		if entry.detail and not old.detail then old.detail = entry.detail end -- "left" turns out to be "was removed"
		return false
	end
	if #entries >= News.KEPT and entry.at <= entries[#entries].at then return false end
	local member = ns.Roster.Get(entry.who)
	if not entry.class and member then entry.class = member.class end
	local place = #entries + 1
	for index, other in ipairs(entries) do
		if entry.at >= other.at then
			place = index
			break
		end
	end
	table.insert(entries, place, entry)
	while #entries > News.KEPT do table.remove(entries) end
	return true
end

------------------------------------------------------------------------------------------------------------
-- The roster

local function Compare(list)
	if not entries then return end
	local now, count = {}, 0
	for _, member in ipairs(list) do
		now[member.name] = { level = member.level, rank = member.rank, rankIndex = member.rankIndex, class = member.class }
		count = count + 1
	end
	if not before then
		before, doubt = now, nil -- the first read of the session : how things stand, not news
		return
	end
	local gone, came, had = {}, {}, 0
	for name in pairs(before) do
		had = had + 1
		if not now[name] then gone[#gone + 1] = name end
	end
	for name in pairs(now) do
		if not before[name] then came[#came + 1] = name end
	end
	if #gone >= 2 and #gone > had / 4 then
		-- More than a quarter gone at once : the roster was only partly loaded. Nothing is made of this read,
		-- and the picture from before stays. Should it stay like this, it is how things are, taken without news.
		doubt = doubt or { since = ns.Uptime(), reads = 0 }
		doubt.reads = doubt.reads + 1
		if doubt.reads >= 3 and ns.Uptime() - doubt.since >= News.DOUBT then before, doubt = now, nil end
		return
	end
	doubt = nil
	if #came >= 2 and #came > count / 4 then
		before = now -- the other way round : the read before was the partial one
		return
	end

	local stamp, changed = ns.Now(), false
	for _, name in ipairs(gone) do
		if Add({ at = stamp, kind = "leave", who = name, class = before[name].class }, nil, true) then changed = true end
	end
	local joined = {}
	for _, name in ipairs(came) do
		if Add({ at = stamp, kind = "join", who = name, class = now[name].class }, nil, true) then
			changed = true
			joined[#joined + 1] = name
		end
	end
	for name, member in pairs(now) do
		local old = before[name]
		if old then
			if member.level < 1 then
				member.level = old.level -- the game did not say this time
			elseif old.level >= 1 and member.level ~= old.level then
				local entry = { at = stamp, kind = "level", who = name, level = member.level, class = member.class }
				if member.level < old.level then entry.down = true end
				if Add(entry, nil, true) then changed = true end
			end
			if member.rankIndex ~= old.rankIndex and member.rankIndex ~= 99 and old.rankIndex ~= 99 and member.rank ~= "" then
				local entry = { at = stamp, kind = "rank", who = name, detail = U.Clean(member.rank, 32), class = member.class, up = member.rankIndex < old.rankIndex }
				if entry.detail ~= "" and Add(entry, nil, true) then changed = true end
			end
		end
	end
	before = now
	if changed then ns.Fire("NEWS_CHANGED") end
	-- someone joined while this client looked (0.19.0 : Features\Welcome.lua offers to welcome them)
	for _, name in ipairs(joined) do ns.Fire("MEMBER_JOINED", name) end
end

------------------------------------------------------------------------------------------------------------
-- The game's own sentences in chat. A sentence is "%s has joined the guild." or, with the places numbered,
-- "%2$s ... %1$s" ; whatever stands between the places is looked for as it is, in the client's own language.

local function Reader(format)
	local plain, slots, piece, at, turn = {}, {}, "", 1, 0
	while at <= #format do
		local char = format:sub(at, at)
		if char ~= "%" then
			piece, at = piece .. char, at + 1
		else
			local number = format:match("^%%([0-9]+)%$s", at)
			local follows = format:sub(at + 1, at + 1)
			if number then
				at = at + #number + 3
			elseif follows == "s" then
				turn = turn + 1
				number, at = turn, at + 2
			elseif follows == "%" then
				piece, at = piece .. "%", at + 2
			else
				return nil -- a number or something else in it : not a sentence made of names
			end
			if number then
				plain[#plain + 1], piece = piece, ""
				slots[#slots + 1] = tonumber(number)
			end
		end
	end
	if #slots == 0 then return nil end
	for index = 2, #slots do
		if plain[index] == "" then return nil end -- two names with nothing between them cannot be told apart
	end
	local head, tail = plain[1], piece
	return function(line)
		if #line < #head + #tail or line:sub(1, #head) ~= head then return nil end
		if tail ~= "" and line:sub(-#tail) ~= tail then return nil end
		local out, from, last = {}, #head + 1, #line - #tail
		for index = 1, #slots do
			local to = last
			if index < #slots then
				local found = line:find(plain[index + 1], from, true)
				if not found or found + #plain[index + 1] - 1 > last then return nil end
				to = found - 1
			end
			if to < from then return nil end
			out[slots[index]] = line:sub(from, to)
			from = to + 1 + (index < #slots and #plain[index + 1] or 0)
		end
		return out
	end
end

-- A name out of a chat line : without the link or colour the game may have put round it.
local function Who(text)
	if type(text) ~= "string" then return nil end
	local inner = text:match("|h%[?([^|%]]+)%]?|h")
	return U.Name(U.Clean(inner or text, 48))
end

local SENTENCES = {
	{ "ERR_GUILD_JOIN_S", function(found) return { kind = "join", who = Who(found[1]) } end },
	{ "ERR_GUILD_LEAVE_S", function(found) return { kind = "leave", who = Who(found[1]) } end },
	{ "ERR_GUILD_REMOVE_SS", function(found) return { kind = "leave", who = Who(found[1]), detail = "removed" } end },
	{ "ERR_GUILD_PROMOTE_SSS", function(found) return { kind = "rank", who = Who(found[2]), detail = U.Clean(found[3] or "", 32), up = true } end },
	{ "ERR_GUILD_DEMOTE_SSS", function(found) return { kind = "rank", who = Who(found[2]), detail = U.Clean(found[3] or "", 32), up = false } end },
}

local function Readers()
	local out = {}
	for _, sentence in ipairs(SENTENCES) do
		local format = Compat.GameText(sentence[1])
		local read = format and Reader(format)
		if read then out[#out + 1] = { name = sentence[1], read = read, make = sentence[2] } end
	end
	return out
end

local function System(text)
	if not entries or Compat.IsSecret(text) or type(text) ~= "string" then return end
	for _, reader in ipairs(readers) do
		local found = reader.read(text)
		if found then
			local entry = reader.make(found)
			if entry.who and Sound({ at = 0, kind = entry.kind, who = entry.who, detail = entry.detail, level = 1 }) then
				entry.at = ns.Now()
				if Add(entry, nil, true) then
					ns.Fire("NEWS_CHANGED")
					if entry.kind == "join" then ns.Fire("MEMBER_JOINED", entry.who) end
				end
			end
			return
		end
	end
end

-- Which of the game's sentences this client has, for a self-check.
function News.Sentences()
	local names = {}
	for _, reader in ipairs(readers or {}) do names[#names + 1] = reader.name end
	return names
end

------------------------------------------------------------------------------------------------------------
-- The game's guild log

-- Take from the game's guild log what is not known yet. Returns how many pieces were added, or nil when this
-- client has no such log.
function News.ReadLog()
	if not entries then return 0 end
	local log = Compat.GuildLog()
	if not log then return nil end
	local now, added = ns.Now(), 0
	for _, event in ipairs(log) do
		local kind = LOG_KINDS[event.kind]
		local who = (event.kind == "join" or event.kind == "quit") and event.who or event.whom
		if kind and who then
			-- told to the hour : the middle of that hour is the best guess
			local entry = { at = now - event.ago - 1800, kind = kind, who = who }
			if event.kind == "remove" then entry.detail = "removed" end
			if kind == "rank" then entry.detail, entry.up = event.rank, event.kind == "promote" end
			-- months and years are rounder still : the older, the looser the match
			local slack = News.SAME + (event.months * 3 + event.years * 6) * 86400
			if Sound({ at = 0, kind = kind, who = who, detail = entry.detail, level = 1 }) and Add(entry, slack, false) then added = added + 1 end
		end
	end
	if added > 0 then ns.Fire("NEWS_CHANGED") end
	return added
end

-- Ask the game for its guild log, now and then ; it answers with GUILD_EVENT_LOG_UPDATE.
function News.AskLog()
	if not entries then return end
	local now = ns.Uptime()
	if now - lastAsk < News.LOG_ASK_GAP then return end
	lastAsk = now
	Compat.RequestGuildLog()
end

------------------------------------------------------------------------------------------------------------
-- Congratulations. One line in guild chat, from the player's own click, once for each level-up.

function News.CanCongratulate(entry)
	return type(entry) == "table" and (entry.kind == "level" and not entry.down or entry.kind == "anniversary") and not entry.cheered and entry.who ~= ns.Me()
end

-- What a congratulation says in guild chat.
function News.CheerLine(entry)
	if entry.kind == "anniversary" then return "Happy " .. ns.Paths.MonthsText(entry.months) .. " in the guild, " .. U.FirstName(entry.who) .. "!" end
	return "Congratulations on level " .. tostring(entry.level) .. ", " .. U.FirstName(entry.who) .. "!"
end

-- Returns what Chat.Send returned ("sent" or "drafted") and a sentence for the player, or nil and why not.
function News.Congratulate(entry)
	local anniversary = type(entry) == "table" and entry.kind == "anniversary" and type(entry.months) == "number"
	if not (type(entry) == "table" and (entry.kind == "level" and not entry.down or anniversary)) then return nil, "That is nothing to congratulate." end
	if entry.who == ns.Me() then return nil, anniversary and "That anniversary is your own." or "That level is your own." end
	if entry.cheered then return nil, "You have congratulated " .. U.FirstName(entry.who) .. " on that already." end
	local result, _, sentence = ns.Chat.Send(News.CheerLine(entry))
	if not result then return nil, sentence or "Nothing was sent." end
	entry.cheered = true -- also when the line waits in the game's chat box : it is the player's to send now
	if anniversary then
		local book = Store.GuildPart("anniversaries")
		if book then
			book[entry.who .. "|" .. entry.months] = ns.Now()
			for key, at in pairs(book) do
				if key ~= "told" and (type(at) ~= "number" or ns.Now() - at > 400 * 86400) then book[key] = nil end
			end
		end
	end
	ns.Fire("NEWS_CHANGED")
	return result, sentence or ("You congratulated " .. U.FirstName(entry.who) .. " in guild chat.")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local saved = Store.GuildPart("news")
	entries, before, doubt = nil, nil, nil
	if saved then
		local keys, kept = {}, {}
		for key in pairs(saved) do
			if type(key) == "number" then keys[#keys + 1] = key end
		end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local entry = saved[key]
			if Sound(entry) then
				kept[#kept + 1] = { at = entry.at, kind = entry.kind, who = entry.who, level = entry.kind == "level" and entry.level or nil,
					detail = entry.detail, class = U.CLASSES[entry.class or ""] and entry.class or nil, down = entry.down == true or nil,
					up = type(entry.up) == "boolean" and entry.up or nil, cheered = entry.cheered == true or nil, welcomed = entry.welcomed == true or nil, order = #kept }
			end
		end
		table.sort(kept, function(a, b)
			if a.at ~= b.at then return a.at > b.at end
			return a.order < b.order
		end)
		for key in pairs(saved) do saved[key] = nil end
		for index = 1, math.min(#kept, News.KEPT) do
			kept[index].order = nil
			saved[index] = kept[index]
		end
		entries = saved
	end
	ns.Fire("NEWS_CHANGED")
end

-- Roster reads begin before this part is told the guild is known : the list is bound at the first of them.
ns.Listen("ROSTER_READ", function(list)
	if not entries then Bind() end
	Compare(list)
end)

function News.Ready()
	if not entries then Bind() end
	readers = Readers()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.OnEvent("CHAT_MSG_SYSTEM", System)
	ns.OnEvent("GUILD_EVENT_LOG_UPDATE", function() News.ReadLog() end)
	ns.Listen("ROSTER_CHANGED", TellAnniversaries)
	-- once after login, what the game's own log holds from the time this client was not looking
	ns.After(10, News.AskLog)
end
