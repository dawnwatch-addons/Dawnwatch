-- Dawnwatch: polls. A guildmate asks a question with a few answers ; everyone votes once and may change
-- their vote ; everyone sees the totals ; the asker closes it. A poll is its asker's and a vote its voter's
-- (Features\Ledger.lua). In this version any guildmate may start a poll, two at a time.
local ADDON, ns = ...

local Config, U, P, Store = ns.Config, ns.Util, ns.Protocol, ns.Store

local Polls = ns.Part("Polls")

Polls.MAX_OPTIONS = 5

local book = ns.Ledger.New({
	name = "polls", kind = "PO", scope = "V",
	fields = {
		{ "question", P.Text(80), P.REQUIRED },
		{ "options", P.Body(170), P.REQUIRED },   -- the answers, each written as text is, joined by ";"
	},
	closed = { "C" },
	life = 7 * 24 * 3600, keep = 3 * 24 * 3600, maxOwn = 2,
	answer = { kind = "PV", fields = { { "choice", P.Int(1, 6), P.REQUIRED } } },
	ownerAnswers = true,
	accept = function(sender, data)
		local options = Polls.Split(data.options)
		if not options or #options < 2 then return false, "not a poll" end
		if not ns.Officers.MayStartPoll(sender) then return false, "polls are for officers here" end
		return true
	end,
})
Polls.book = book

-- The answers of a poll as a list, or nil when the text is not a list of two to six answers.
function Polls.Split(text)
	if type(text) ~= "string" or text == "" then return nil end
	local out = {}
	for _, part in ipairs(U.Split(text, ";")) do
		local option = U.Clean(P.Unesc(part), 30)
		if option == "" then return nil end
		out[#out + 1] = option
	end
	if #out < 2 or #out > 6 then return nil end
	return out
end

function Polls.Get(id) return book:Get(id) end
function Polls.IsMine(poll) return book:IsMine(poll) end
function Polls.IsOpen(poll) return book:IsOpen(poll) end
function Polls.List(withClosed) return book:List(nil, withClosed) end
function Polls.Options(poll) return Polls.Split(poll.options) or {} end

-- Votes per answer, how many voted, and the player's own choice.
function Polls.Tally(poll)
	local counts, total = {}, 0
	local options = Polls.Options(poll)
	for index = 1, #options do counts[index] = 0 end
	for _, vote in ipairs(book:Answers(poll)) do
		if counts[vote.choice] then
			counts[vote.choice] = counts[vote.choice] + 1
			total = total + 1
		end
	end
	local mine = book:MyAnswer(poll)
	return counts, total, mine and counts[mine.choice] and mine.choice or nil
end

-- Open polls the player has not voted in.
function Polls.Unvoted()
	local count = 0
	for _, poll in ipairs(book:List()) do
		if not book:MyAnswer(poll) then count = count + 1 end
	end
	return count
end

-- Start a poll. answers = a list of texts ; empty ones are left out. Returns its id, or nil and why.
function Polls.Start(question, answers)
	if not ns.Officers.MayStartPoll() then return nil, "In this guild only officers start polls." end
	question = U.Clean(question or "", 80)
	if question == "" then return nil, "Ask a question." end
	local parts, seen = {}, {}
	for _, answer in ipairs(answers or {}) do
		local option = U.Clean(answer, 30)
		if option ~= "" and not seen[U.Fold(option)] then
			seen[U.Fold(option)] = true
			parts[#parts + 1] = P.Esc(option)
		end
	end
	if #parts < 2 then return nil, "Give at least two different answers." end
	if #parts > Polls.MAX_OPTIONS then return nil, "At most " .. Polls.MAX_OPTIONS .. " answers." end
	if #table.concat(parts, ";") > 170 then return nil, "Those answers are too long together. Shorten them a little." end
	return book:Create({ question = question, options = table.concat(parts, ";") })
end

function Polls.Vote(id, choice)
	local poll = book:Get(id)
	if not poll then return false, "That poll is gone." end
	choice = math.floor(tonumber(choice) or 0)
	if choice < 1 or choice > #Polls.Options(poll) then return false, "That is not one of the answers." end
	return book:Answer(id, { choice = choice })
end

function Polls.Close(id)
	return book:Close(id, "C")
end

function Polls.Init()
	ns.Listen("POLLS_NEW", function(id)
		local poll = book:Get(id)
		if not poll or book:IsMine(poll) or not Store.Setting("pollNotice") then return end
		ns.Notify("asks", poll.owner .. " asks the guild: " .. poll.question .. "  /dw polls")
	end)
end
