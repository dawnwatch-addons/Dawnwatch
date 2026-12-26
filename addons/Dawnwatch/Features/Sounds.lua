-- Dawnwatch: sounds. Every sound Dawnwatch makes is one of a few kinds. For each kind the player says whether
-- it sounds and what it sounds like ; for sightings of enemies, also whose count : their own, their group's,
-- the guild's. And one switch stills them all.
--
-- What a kind may sound like :
--   * one of the game's own sounds, by the name this build gives it (SOUNDKIT) ;
--   * a sound file the player names themselves (a path under Interface\, as the game takes it), or a sound
--     another addon has registered with LibSharedMedia, by its name there ;
--   * nothing.
-- Whether a given sound of the game's is in this client's data cannot be read from its interface files : the
-- Sounds page has a Test button for each, and says so when the game reports that it played nothing.
local ADDON, ns = ...

local Config, U, Store = ns.Config, ns.Util, ns.Store

local Sounds = ns.Part("Sounds")

-- kind : key, what the Sounds page calls it, its sound as installed, whether the three sources apply to it
Sounds.KINDS = {
	{ key = "call", title = "A guildmate calls for backup", sound = "raidwarning" },
	{ key = "aid", title = "Someone rides to my call", sound = "readycheck" },
	{ key = "secured", title = "A call is secured; a material is complete", sound = "questdone" },
	{ key = "contact", title = "A hostile player comes near", sound = "pvpqueue", sourced = true },
	{ key = "kos", title = "Someone on a kill-on-sight list comes near", sound = "alarm3", sourced = true },
	{ key = "deadly", title = "A deadly enemy comes near", sound = "alarm2", sourced = true },
	{ key = "avoid", title = "Someone the guild avoids is in my group", sound = "raidwarning" },
}
local kindOf = {}
for _, kind in ipairs(Sounds.KINDS) do kindOf[kind.key] = kind end

Sounds.SOURCES = {
	{ key = "me", title = "Enemies I see myself" },
	{ key = "group", title = "Enemies my party or raid reports" },
	{ key = "guild", title = "Enemies my guild reports" },
}

-- The game's own, by the names of this build's sound list and their numbers there (docs\FINDINGS.md).
local BUILT_IN = {
	{ "raidwarning", "Raid warning", "RAID_WARNING", 8959 },
	{ "readycheck", "Ready check", "READY_CHECK", 8960 },
	{ "alarm3", "Alarm, urgent", "ALARM_CLOCK_WARNING_3", 12889 },
	{ "alarm2", "Alarm", "ALARM_CLOCK_WARNING_2", 12867 },
	{ "alarm1", "Alarm, soft", "ALARM_CLOCK_WARNING_1", 18871 },
	{ "pvpqueue", "Battle horn", "PVP_THROUGH_QUEUE", 8459 },
	{ "pvpenter", "Battle chime", "PVP_ENTER_QUEUE", 8458 },
	{ "pvpupdate", "Honour gained", "IG_PVP_UPDATE", 4574 },
	{ "boss", "Boss warning", "RAID_BOSS_EMOTE_WARNING", 12197 },
	{ "invite", "Invitation", "IG_PLAYER_INVITE", 880 },
	{ "whisper", "Whisper", "TELL_MESSAGE", 3081 },
	{ "toast", "Friend online", "UI_BNET_TOAST", 18019 },
	{ "ping", "Map ping", "MAP_PING", 3175 },
	{ "questdone", "Quest complete", "IG_QUEST_LIST_COMPLETE", 878 },
	{ "popup", "Pop-up", "TUTORIAL_POPUP", 7355 },
	{ "click", "Click", "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
}

local function Kit(name, number)
	return type(SOUNDKIT) == "table" and tonumber(SOUNDKIT[name]) or number
end

local function Custom()
	local list = Store.Setting("soundFiles")
	return type(list) == "table" and list or {}
end

-- Every sound there is to choose from : { key, name, kit = number | file = path }, "none" last.
function Sounds.Choices()
	local out = {}
	for _, sound in ipairs(BUILT_IN) do
		if sound[1] ~= "click" then out[#out + 1] = { key = sound[1], name = sound[2], kit = Kit(sound[3], sound[4]) } end
	end
	for _, entry in ipairs(Custom()) do
		if type(entry) == "table" and type(entry.name) == "string" and type(entry.file) == "string" then
			out[#out + 1] = { key = "file:" .. entry.name, name = entry.name .. " (yours)", file = entry.file }
		end
	end
	out[#out + 1] = { key = "none", name = "No sound" }
	return out
end

function Sounds.Find(key)
	if key == "click" then return { key = "click", name = "Click", kit = Kit("IG_MAINMENU_OPTION_CHECKBOX_ON", 856) } end
	for _, choice in ipairs(Sounds.Choices()) do
		if choice.key == key then return choice end
	end
	return nil
end

-- Make one sound heard. Returns true when the game says it plays, false and why otherwise.
function Sounds.Sound(choice)
	if type(choice) ~= "table" then return false, "no such sound" end
	if choice.key == "none" then return false, "silent" end
	local channel = Store.Setting("soundChannel")
	local ok, played
	if choice.kit then
		if type(PlaySound) ~= "function" then return false, "the game has no PlaySound" end
		ok, played = pcall(PlaySound, choice.kit, channel)
	elseif choice.file then
		if type(PlaySoundFile) ~= "function" then return false, "the game has no PlaySoundFile" end
		ok, played = pcall(PlaySoundFile, choice.file, channel)
	else
		return false, "nothing to play"
	end
	Sounds.last = { key = choice.key, at = ns.Now(), played = ok and played ~= false and played ~= nil }
	if not ok then return false, "the game raised an error" end
	if played == false or played == nil then return false, "the game played nothing" end
	return true
end

-- What a kind sounds like now : the player's choice, or the one it came with when that choice is gone.
function Sounds.Of(kind)
	local def = kindOf[kind]
	if not def then return nil end
	return Sounds.Find(Store.Setting("snd_" .. kind)) or Sounds.Find(def.sound)
end

-- Is that kind heard now, from that source ("me", "group", "guild" ; nil for kinds that have none) ?
function Sounds.Heard(kind, source)
	local def = kindOf[kind]
	if not def then return false, "no such kind" end
	if not Store.Setting("sound") then return false, "sounds are off" end
	if Store.Setting("sndOn_" .. kind) == false then return false, "that kind is off" end
	if def.sourced and source and Store.Setting("sndFrom_" .. source) == false then return false, "that source is off" end
	return true
end

-- The sound of a kind, if the player wants it. Returns true when it sounded.
function Sounds.Play(kind, source)
	local heard, why = Sounds.Heard(kind, source)
	if not heard then return false, why end
	return Sounds.Sound(Sounds.Of(kind))
end

-- Whatever the switches say : the Test button.
function Sounds.Test(kind)
	return Sounds.Sound(Sounds.Of(kind))
end

-- A sound another addon registered with LibSharedMedia, by its name there : the file, or nil. (They are taken
-- by name and not listed : some players have hundreds, and a menu of them would not fit a screen.)
function Sounds.Shared(name)
	local lib = type(LibStub) == "table" and type(LibStub.GetLibrary) == "function" and LibStub:GetLibrary("LibSharedMedia-3.0", true) or nil
	if not (lib and type(lib.Fetch) == "function") then return nil end
	local ok, file = pcall(lib.Fetch, lib, "sound", name, true)
	if ok and (type(file) == "string" or type(file) == "number") then return file end
	return nil
end

-- A sound of the player's own choosing. `file` is a path the game takes ("Interface\AddOns\MySounds\horn.ogg"),
-- or the name of a sound another addon registered with LibSharedMedia.
function Sounds.AddFile(name, file)
	name, file = U.Clean(name or "", 24), U.Trim(tostring(file or ""))
	if name == "" then return false, "Give the sound a name." end
	if file == "" or #file > 200 then return false, "Give the path of a sound file, or the name of a shared sound." end
	local shared = Sounds.Shared(file)
	if shared then
		local list = Store.Setting("soundFiles")
		list = type(list) == "table" and list or {}
		for _, entry in ipairs(list) do
			if type(entry) == "table" and entry.name == name then return false, "You have a sound of that name already." end
		end
		if #list >= Config.SOUNDS_OWN_MAX then return false, "That is as many sounds of your own as Dawnwatch keeps." end
		list[#list + 1] = { name = name, file = shared }
		Store.Set("soundFiles", list)
		return true
	end
	local ending = file:sub(-4)
	local known = { [".ogg"] = true, [".OGG"] = true, [".mp3"] = true, [".MP3"] = true, [".wav"] = true, [".WAV"] = true }
	if not known[ending] then return false, "That is neither a .ogg, .mp3 or .wav file nor a shared sound's name." end
	local list = Custom()
	for _, entry in ipairs(list) do
		if type(entry) == "table" and entry.name == name then return false, "You have a sound of that name already." end
	end
	if #list >= Config.SOUNDS_OWN_MAX then return false, "That is as many sounds of your own as Dawnwatch keeps." end
	list[#list + 1] = { name = name, file = file }
	Store.Set("soundFiles", list)
	return true
end

function Sounds.RemoveFile(name)
	local list = Custom()
	for index, entry in ipairs(list) do
		if type(entry) == "table" and entry.name == name then
			table.remove(list, index)
			Store.Set("soundFiles", list)
			return true
		end
	end
	return false
end

-- Say a line aloud with the game's own voice, when the player chose that and the client can.
function Sounds.Speak(text)
	if not Store.Setting("speech") or not Store.Setting("sound") then return false, "off" end
	if not (C_VoiceChat and type(C_VoiceChat.SpeakText) == "function") then return false, "this client has no speech" end
	local voice = 0
	if type(C_VoiceChat.GetTtsVoices) == "function" then
		local ok, voices = pcall(C_VoiceChat.GetTtsVoices)
		if ok and type(voices) == "table" and type(voices[1]) == "table" and tonumber(voices[1].voiceID) then voice = tonumber(voices[1].voiceID) end
	end
	local ok = pcall(C_VoiceChat.SpeakText, voice, U.Clean(text, 80), 0, 100, false)
	Sounds.spoken = { text = text, at = ns.Now(), ok = ok }
	return ok
end
