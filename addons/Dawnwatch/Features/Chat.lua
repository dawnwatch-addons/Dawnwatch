-- Dawnwatch: guild chat, kept. The lines the game shows this client in guild chat while it is online, the
-- last few hundred per guild, saved on this computer so that they are still there after a reload ; and a way
-- to say a line from Dawnwatch's own page.
--
-- Reading : CHAT_MSG_GUILD. In a restricted moment the game hides the text and the sender of a chat line
-- from addons ; such a line can be neither stored nor shown and is left out (the game's own chat window has
-- it). Text is kept as the game delivered it, links and colours included, without control codes.
-- Saying : only ever from the player's own Enter key or click, one line per press. Where the game does not
-- take a line from an addon (it holds chat back, the function is missing, the call fails or is refused), the
-- line is put in the game's own chat box, set to guild chat, for the player to send with Enter there.
-- Nothing is queued, repeated or sent later.
local ADDON, ns = ...

local U, Compat, Store = ns.Util, ns.Compat, ns.Store

local Chat = ns.Part("Chat")

Chat.KEPT = 300           -- lines kept per guild
Chat.MAX_BYTES = 255      -- what the game takes as one chat line
Chat.LONGEST = 1200       -- a line as delivered, links written out, is never longer than this
Chat.skipped = 0          -- lines the game hid from addons this session

local lines               -- the guild's saved list, oldest first : { at, who, text, discord } ; nil without a guild
local refusedAt           -- game time the game last said no to a line it had seemed to take

local SENTENCES = {
	long = "That is too long for one chat line: the game takes 255 bytes, this is %d.",
	noguild = "You are not in a guild.",
	muted = "Your guild rank may not speak in guild chat.",
	held = "The game is holding chat back from addons right now. Your line is in the game's own chat box: press Enter there.",
	drafted = "The game did not take the line from Dawnwatch. It is in the game's own chat box: press Enter there.",
	failed = "The game did not take the line, and its own chat box would not open. Say it with /g.",
	refused = "The game refused your last line. Press Enter again and it goes through the game's own chat box.",
}

-- Control codes become spaces ; pipes stay, they are the game's own links and colours.
local function Tidy(text)
	return U.Trim((text:gsub(U.CONTROL, " ")))
end

-- A line as it may be kept. Text the game protects from addons comes as a code that means nothing after a
-- reload : a line carrying one is not kept.
local function Sound(line)
	return type(line) == "table" and type(line.at) == "number" and type(line.who) == "string" and line.who ~= ""
		and type(line.text) == "string" and line.text ~= "" and #line.text <= Chat.LONGEST
		and not line.text:find("|K", 1, true) and not line.who:find("|", 1, true)
end

function Chat.Lines()
	return lines or {}
end

local function Heard(text, sender, _, _, _, flags, ...)
	if not lines then return end
	if Compat.IsSecret(text) or Compat.IsSecret(sender) or type(text) ~= "string" or type(sender) ~= "string" then
		Chat.skipped = Chat.skipped + 1
		return
	end
	local line = { at = ns.Now(), who = U.Name(sender), text = Tidy(text) }
	-- a line written in the guild's Discord : the game itself shows the character last played, when it knows one
	if Compat.Plain(flags) == "DISCORD" then
		line.discord = true
		local info = select(12, ...)
		if type(info) == "table" and not Compat.IsSecret(info) then
			local name = info.lastOnlineName
			if type(name) == "string" and not Compat.IsSecret(name) and U.Name(name) then line.who = U.Name(name) end
		end
	end
	if #line.text > Chat.LONGEST then line.text = U.Clean(line.text, 400) end -- cut safely : no half a link is left
	if not Sound(line) then
		Chat.skipped = Chat.skipped + 1
		return
	end
	lines[#lines + 1] = line
	while #lines > Chat.KEPT do table.remove(lines, 1) end
	ns.Fire("CHAT_CHANGED", line)
end

-- Say a line in guild chat. Call it only from the player's own Enter key or click.
-- Returns "sent" ; or "drafted", why, a sentence (the line waits in the game's own chat box) ; or nil, why,
-- a sentence (nothing happened). why : "empty", "long", "noguild", "muted", "held", "missing", "error",
-- "blocked", "refused", "failed".
function Chat.Send(text)
	text = Tidy(tostring(text or ""))
	if text == "" then return nil, "empty" end
	if #text > Chat.MAX_BYTES then return nil, "long", SENTENCES.long:format(#text) end
	if not ns.Guild() then return nil, "noguild", SENTENCES.noguild end
	if not Compat.CanSpeakInGuild() then return nil, "muted", SENTENCES.muted end
	local how
	if refusedAt then
		-- The game said no to a line from this addon. It is not asked again before the next login or reload :
		-- every refusal can put the game's own "an addon was blocked" notice on the player's screen.
		how = "refused"
	else
		how = Compat.SendGuildChat(text)
		if how == "sent" then return "sent" end
		if how == "blocked" then refusedAt = ns.Uptime() end
	end
	if Compat.DraftGuildChat(text) then return "drafted", how, how == "held" and SENTENCES.held or SENTENCES.drafted end
	return nil, "failed", SENTENCES.failed
end

local function Bind()
	local saved = Store.GuildPart("chat")
	lines = nil
	if saved then
		-- whatever the file holds, in its order, as far as it is sound
		local keys, kept = {}, {}
		for key in pairs(saved) do
			if type(key) == "number" then keys[#keys + 1] = key end
		end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local line = saved[key]
			if Sound(line) then kept[#kept + 1] = { at = line.at, who = line.who, text = line.text, discord = line.discord == true or nil } end
		end
		for key in pairs(saved) do saved[key] = nil end
		for index = math.max(1, #kept - Chat.KEPT + 1), #kept do saved[#saved + 1] = kept[index] end
		lines = saved
	end
	ns.Fire("CHAT_CHANGED")
end

-- The game said no to a line a moment after seeming to take it : the player is told, and from then on lines go
-- through the game's own chat box.
ns.Listen("CHAT_SEND_REFUSED", function(text, channel)
	if channel and channel ~= "GUILD" then return end -- a line to the group : Features\Loot.lua sees to it
	refusedAt = ns.Uptime()
	ns.Print(SENTENCES.refused)
	ns.Fire("CHAT_REFUSED", text, SENTENCES.refused)
end)

function Chat.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.OnEvent("CHAT_MSG_GUILD", Heard)
end
