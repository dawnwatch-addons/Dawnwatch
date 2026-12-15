-- Small, immediate guild groups. No calendar, reservations, chat spam or
-- automatic invites: the owner decides who to invite through the game.
local _, ns = ...
local U, P = ns.Util, ns.Protocol
local Forming = ns.Part("Forming")
Forming.LIFE = 30 * 60
Forming.TYPES = { Q = "Questing", D = "Dungeons / pre-BiS", V = "World PvP", R = "RP / social" }
Forming.ROLES = { A = "Any role", T = "Tank", H = "Healer", D = "Damage" }

local book = ns.Ledger.New({
	name = "forming", kind = "FG", scope = "U",
	fields = {
		{ "activity", P.Enum(nil, "Q", "D", "V", "R"), P.REQUIRED },
		{ "need", P.Enum(nil, "A", "T", "H", "D"), P.REQUIRED },
		{ "seats", P.Int(1, 9), P.REQUIRED },
		{ "title", P.Text(40), P.REQUIRED },
		{ "where", P.Text(30), P.REQUIRED },
	},
	closed = { "X" }, life = Forming.LIFE, keep = 3600, maxOwn = 1,
	answer = { kind = "FJ", fields = { { "wants", P.Flag }, { "role", P.Enum("A", "A", "T", "H", "D") } } },
})

function Forming.Get(id) return book:Get(id) end
function Forming.Mine(record) return book:IsMine(record) end
function Forming.MyRequest(record) return book:MyAnswer(record) end

function Forming.Open(record)
	if not record or not book:IsOpen(record) then return false end
	local owner = ns.Roster.Get(record.owner)
	return not owner or owner.online == true
end

function Forming.List(activity, role, query)
	return book:List(function(record)
		return Forming.Open(record)
			and (not activity or activity == "" or record.activity == activity)
			and (not role or role == "" or record.need == "A" or record.need == role)
			and (not query or query == "" or U.Contains(record.title, query) or U.Contains(record.where, query) or U.Contains(record.owner, query))
	end)
end

local function Seats(n)
	n = tonumber(n)
	return n and n >= 1 and n <= 9 and n == math.floor(n) and n or nil
end

function Forming.Post(title, where, activity, need, seats)
	title, where = U.Clean(title or "", 40), U.Clean(where or "", 30)
	if title == "" or where == "" then return nil, "Enter an activity and a meeting place." end
	seats = Seats(seats)
	if not seats or not Forming.TYPES[activity] or not Forming.ROLES[need] then return nil, "Choose an activity, a role and 1 to 9 open spots." end
	return book:Create({ title = title, where = where, activity = activity, need = need, seats = seats })
end

function Forming.SetSpots(id, count)
	local record, seats = book:Get(id), Seats(count)
	if not Forming.Open(record) or not book:IsMine(record) then return false, "Only the leader of an open group can change spots." end
	if not seats then return false, "Pick 1 to 9 spots or close the post if full." end
	return book:Change(id, { seats = seats })
end

function Forming.Close(id)
	local record = book:Get(id)
	if not record or not book:IsOpen(record) then return false, "This listing is already closed or expired." end
	return book:Close(id, "X")
end

function Forming.Request(id, role, wants)
	local record = book:Get(id)
	if not Forming.Open(record) then return false, "That group is not forming anymore." end
	local previous = book:MyAnswer(record)
	if wants then
		if not Forming.ROLES[role] then return false, "Pick the role you can bring." end
		if record.need ~= "A" and record.need ~= role then return false, "That group is looking for " .. Forming.ROLES[record.need] .. "." end
		if previous and previous.wants and previous.role == role then return false, "You already requested to join." end
	elseif not (previous and previous.wants) then
		return false, "You do not have an active request here."
	end
	return book:Answer(id, { wants = wants and true or false, role = wants and role or "A" })
end

function Forming.Requests(record)
	local out = {}
	if not Forming.Open(record) or not book:IsMine(record) then return out end
	for _, answer in ipairs(book:Answers(record)) do
		if answer.wants and Forming.ROLES[answer.role] and (record.need == "A" or answer.role == record.need) then
			out[#out + 1] = answer
		end
	end
	return out
end

function Forming.Invite(id, who)
	local record = book:Get(id)
	if not Forming.Open(record) or not book:IsMine(record) then return false, "Only the leader of an open group can invite." end
	for _, answer in ipairs(Forming.Requests(record)) do
		if answer.who == who then return ns.Roster.Invite(who) end
	end
	return false, "That member does not have an active request."
end
