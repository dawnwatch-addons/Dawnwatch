-- Dawnwatch: crafting requests. A guildmate asks for something to be made, of one crafter or of the whole
-- guild ; a crafter says "I'll make it" ; the asker marks it done. The rules of who may change what are the
-- ledger's (Features\Ledger.lua) : a request is its asker's, an answer is the crafter's own.
local ADDON, ns = ...

local Config, U, P, Store = ns.Config, ns.Util, ns.Protocol, ns.Store

local Requests = ns.Part("Requests")

Requests.MATS = { ["-"] = "", B = "I bring the materials", S = "Please supply the materials" }

local book = ns.Ledger.New({
	name = "requests", kind = "CR", scope = "T",
	fields = {
		{ "item", P.Text(48), P.REQUIRED },   -- what is wanted, as the asker wrote or picked it
		{ "amount", P.Int(1, 99, 1) },
		{ "recipe", P.Int(0, 99999999, 0) },  -- the recipe's number when it was picked from Artisans, else 0
		{ "mats", P.Enum("-", "-", "B", "S") },
		{ "target", P.Text(40) },             -- the crafter asked, or empty for anyone
		{ "note", P.Text(60) },
	},
	closed = { "D", "X" },                    -- done, cancelled
	life = 3 * 24 * 3600, keep = 24 * 3600, maxOwn = 5,
	answer = { kind = "CT", fields = { { "take", P.Flag, P.REQUIRED } } },
})
Requests.book = book

function Requests.Get(id) return book:Get(id) end
function Requests.IsMine(request) return book:IsMine(request) end
function Requests.IsOpen(request) return book:IsOpen(request) end

-- Is this request the player's business : asked of everyone, of the player, or by the player.
function Requests.Concerns(request)
	local me = ns.Me()
	return request.target == "" or request.target == me or request.owner == me
end

function Requests.List(withClosed)
	return book:List(Requests.Concerns, withClosed)
end

-- Who said they will make it, by name.
function Requests.Takers(request)
	local out = {}
	for _, answer in ipairs(book:Answers(request)) do
		if answer.take then out[#out + 1] = answer.who end
	end
	return out
end

function Requests.AmTaking(request)
	local mine = book:MyAnswer(request)
	return mine ~= nil and mine.take == true
end

-- Who in the guild can make it, from the Artisans catalog : { { name, online, skill, me }, ... }, online first.
function Requests.Makers(request)
	for _, entry in ipairs(ns.Artisans.Search(request.recipe > 0 and "" or request.item)) do
		if (request.recipe > 0 and entry.id == request.recipe) or (request.recipe == 0 and U.Fold(entry.name) == U.Fold(request.item)) then
			return ns.Artisans.Crafters(entry), entry
		end
	end
	return {}, nil
end

function Requests.CanMake(request)
	for _, maker in ipairs(Requests.Makers(request)) do
		if maker.me then return true end
	end
	return false
end

-- Requests waiting for the player : asked of the player, or makeable by the player and taken by nobody.
function Requests.Waiting()
	local count = 0
	for _, request in ipairs(book:List(Requests.Concerns)) do
		if not book:IsMine(request) and not Requests.AmTaking(request) then
			if request.target == ns.Me() or (#Requests.Takers(request) == 0 and Requests.CanMake(request)) then count = count + 1 end
		end
	end
	return count
end

-- (0.24.0) What the player can make, for the bell's reminder in a capital : open requests asked of the player, taken
-- by the player and not yet done, or that the player can make and nobody has taken. Never the player's own.
function Requests.ToMake()
	local out = {}
	for _, request in ipairs(book:List(Requests.Concerns)) do
		if not book:IsMine(request) and (request.target == ns.Me() or Requests.AmTaking(request)
			or (#Requests.Takers(request) == 0 and Requests.CanMake(request))) then
			out[#out + 1] = request
		end
	end
	return out
end

-- Ask. wish = { item, amount, recipe, mats, target, note }. Returns the request's id, or nil and why.
function Requests.Ask(wish)
	local item = U.Clean(wish.item or "", 48)
	if item == "" then return nil, "Say what you would like made." end
	local target = U.Clean(wish.target or "", 40)
	if target ~= "" then
		-- the name as the roster has it, whatever capitals were typed
		local found
		for _, member in ipairs(ns.Roster.List()) do
			if U.Fold(member.name) == U.Fold(target) then found = member.name end
		end
		if not found then return nil, "Nobody in the guild is called \"" .. target .. "\". Leave the crafter empty to ask everyone." end
		if found == ns.Me() then return nil, "That is you." end
		target = found
	end
	return book:Create({
		item = item, amount = U.Clamp(math.floor(tonumber(wish.amount) or 1), 1, 99), recipe = tonumber(wish.recipe) or 0,
		mats = Requests.MATS[wish.mats or ""] and wish.mats or "-", target = target, note = U.Clean(wish.note or "", 60),
	})
end

function Requests.Take(id, take)
	return book:Answer(id, { take = take and true or false })
end

function Requests.Done(id)
	return book:Close(id, "D")
end

function Requests.Cancel(id)
	return book:Close(id, "X")
end

-- "2 Mithril Spurs"
function Requests.Title(request)
	return (request.amount > 1 and (request.amount .. " ") or "") .. request.item
end

function Requests.Init()
	ns.Listen("REQUESTS_NEW", function(id)
		local request = book:Get(id)
		if not request or book:IsMine(request) or not Store.Setting("requestNotice") then return end
		if request.target == ns.Me() then
			ns.Notify("asks", request.owner .. " asks you to make " .. Requests.Title(request) .. ".  /dw requests")
		elseif request.target == "" and Requests.CanMake(request) then
			ns.Notify("asks", request.owner .. " asks the guild for " .. Requests.Title(request) .. ", which you can make.  /dw requests")
		end
	end)
	ns.Listen("REQUESTS_ANSWERED", function(id, who)
		local request = book:Get(id)
		local answer = request and request.answers[who]
		if not answer then return end
		ns.Notify("asks", who .. (answer.take and " will make your " or " can no longer make your ") .. Requests.Title(request) .. ".")
	end)
end
