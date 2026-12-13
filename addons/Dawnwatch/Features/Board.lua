-- Dawnwatch: the guild board. Short posts : a note, a crafting request, a call for a group.
--
-- Permissions, as they stand in this version : a post belongs to its author. Only the author can edit or
-- close it, and that is enforced the same way as for rally calls (the author's name is in the post's id, and
-- a post is only taken from the sender of that name). There is no officer moderation yet : anyone can hide a
-- post on their own screen, nobody can change or remove another's for the guild.
--
-- A post reaches the guildmates who are online when it is written, and anyone who logs in while its author
-- is online (the author's client repeats its open posts when asked). Posts are kept for a week.
local ADDON, ns = ...

local Config, U, P, Comms, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store

local Board = ns.Part("Board")

Board.KINDS = { N = "Note", C = "Crafting request", G = "Looking for group" }
Board.ORDER = { "N", "C", "G" }

local posts = {}          -- id -> { id, owner, rev, status = "O" | "C", kind, created, title, body, got, closedAt, hidden }
local resent = {}
Board.rejected = {}

local function Reject(reason)
	Board.rejected[reason] = (Board.rejected[reason] or 0) + 1
end

function Board.IsOpen(post, now)
	return post.status == "O" and (now or ns.Now()) - post.created < Config.BOARD_POST_TTL
end

function Board.IsMine(post)
	return post.owner == ns.Me()
end

function Board.Get(id)
	return posts[id]
end

-- Open posts first, newest first. filter : { kind = "C", mine = true, closed = true }
function Board.List(filter)
	filter = filter or {}
	local now, out = ns.Now(), {}
	for _, post in pairs(posts) do
		local open = Board.IsOpen(post, now)
		if (open or filter.closed) and not post.hidden and (not filter.kind or post.kind == filter.kind) and (not filter.mine or Board.IsMine(post)) then
			out[#out + 1] = post
		end
	end
	table.sort(out, function(a, b)
		local openA, openB = Board.IsOpen(a, now), Board.IsOpen(b, now)
		if openA ~= openB then return openA end
		if a.created ~= b.created then return a.created > b.created end
		return a.id < b.id
	end)
	return out
end

local function Announce(post, prio)
	return Comms.Send("B", { id = post.id, rev = post.rev, status = post.status, kind = post.kind, created = post.created,
		title = post.title, body = post.body }, { prio = prio or 2, key = "B:" .. post.id })
end

local function Changed(id)
	ns.Fire("BOARD_CHANGED", id)
end

local function MyOpenCount()
	local count = 0
	for _, post in pairs(posts) do
		if Board.IsMine(post) and Board.IsOpen(post) then count = count + 1 end
	end
	return count
end

function Board.Post(kind, title, body)
	local me = ns.Me()
	if not me or not ns.Guild() then return nil, "You are not in a guild." end
	if not Board.KINDS[kind] then return nil, "Choose what kind of post it is." end
	title, body = U.Clean(title, 48), U.Clean(body, 160)
	if title == "" then return nil, "Give the post a title." end
	if MyOpenCount() >= Config.BOARD_MAX_OWN then return nil, "You have " .. Config.BOARD_MAX_OWN .. " open posts. Close one first." end
	local now = ns.Now()
	local nonce = (tonumber(Store.Char().revs.nonce) or 0) + 1
	Store.Char().revs.nonce = nonce
	local post = { id = P.MakeId(me, now, nonce), owner = me, rev = Store.NextRev("board"), status = "O", kind = kind,
		created = now, title = title, body = body, got = now }
	local sent, why = Announce(post)
	if not sent then return nil, "The post could not be sent: " .. tostring(why) .. "." end
	posts[post.id] = post
	Changed(post.id)
	return post.id
end

function Board.Edit(id, title, body)
	local post = posts[id]
	if not post then return false, "That post is gone." end
	if not Board.IsMine(post) then return false, "Only the author can edit a post." end
	if not Board.IsOpen(post) then return false, "That post is closed." end
	title, body = U.Clean(title, 48), U.Clean(body, 160)
	if title == "" then return false, "Give the post a title." end
	post.title, post.body, post.rev = title, body, Store.NextRev("board")
	Announce(post)
	Changed(id)
	return true
end

function Board.Close(id)
	local post = posts[id]
	if not post then return false, "That post is gone." end
	if not Board.IsMine(post) then return false, "Only the author can close a post." end
	if post.status ~= "O" then return false, "That post is closed already." end
	post.status, post.closedAt, post.rev = "C", ns.Now(), Store.NextRev("board")
	Announce(post)
	Changed(id)
	return true
end

-- Hide someone's post on this screen only.
function Board.Hide(id)
	local post = posts[id]
	if not post then return false end
	post.hidden = true
	Changed(id)
	return true
end

Comms.On("B", function(data, sender)
	if P.OwnerOf(data.id) ~= sender then return Reject("not the author") end
	local now = ns.Now()
	if data.created > now + Config.RALLY_FUTURE_SLACK or data.rev > now + Config.RALLY_FUTURE_SLACK then return Reject("dated ahead") end
	if now - data.created > Config.BOARD_POST_TTL then return Reject("too old") end
	local post = posts[data.id]
	if post then
		if data.rev <= post.rev then return Reject("not newer") end
		if post.status == "C" and data.status == "O" then return Reject("already closed") end
	else
		post = { id = data.id, owner = sender, got = now }
		posts[data.id] = post
		if data.status == "O" then ns.Fire("BOARD_NEW", data.id) end
	end
	post.rev, post.status, post.kind, post.created, post.title, post.body = data.rev, data.status, data.kind, data.created, data.title, data.body
	if post.status == "C" and not post.closedAt then post.closedAt = now end
	Changed(post.id)
end)

Comms.On("Q", function(data)
	if not data.scope:find("B", 1, true) then return end
	local now = ns.Uptime()
	if resent.all and now - resent.all < Config.SYNC_REPLY_FLOOR * 4 then return end
	resent.all = now
	ns.After(ns.Random(2, 20), function()
		for _, post in pairs(posts) do
			if Board.IsMine(post) and Board.IsOpen(post) then Announce(post, 3) end
		end
	end)
end)

local function Prune()
	local now = ns.Now()
	for id, post in pairs(posts) do
		local gone = now - post.created > Config.BOARD_POST_TTL
			or (post.status == "C" and now - (post.closedAt or post.rev) > Config.BOARD_CLOSED_KEPT)
		if gone then posts[id] = nil end
	end
end

local function Bind()
	local guild = Store.Guild()
	posts = guild and guild.board or {}
	for id, post in pairs(posts) do
		local owner = P.OwnerOf(id)
		if not (type(post) == "table" and post.id == id and owner and post.owner == owner and type(post.rev) == "number"
			and type(post.created) == "number" and Board.KINDS[post.kind] and (post.status == "O" or post.status == "C")) then
			posts[id] = nil
		end
	end
	Prune()
end

function Board.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Every(300, Prune)
end
