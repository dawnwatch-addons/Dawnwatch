-- Dawnwatch: small helpers with no knowledge of the client. Everything here is plain Lua 5.1.
local ADDON, ns = ...

local U = {}
ns.Util = U

-- Lua's own classes for "space", "control", "letter" and its upper and lower case follow the computer's
-- language setting in this game, and under some settings they claim bytes that are the middle of a letter
-- of several bytes (the second byte of "a grave", say). So none of them is used on text : spaces, control
-- codes and capitals are named byte by byte here, and only the plain ones.
U.CONTROL = "[%z\1-\31\127]"

function U.Trim(text)
	return (tostring(text or ""):gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""))
end

-- Split on a single plain character. Empty fields are kept : "a^^b" gives three.
function U.Split(text, sep)
	local out, from = {}, 1
	while true do
		local at = text:find(sep, from, true)
		if not at then
			out[#out + 1] = text:sub(from)
			return out
		end
		out[#out + 1] = text:sub(from, at - 1)
		from = at + 1
	end
end

function U.Clamp(value, low, high)
	if value < low then return low end
	if value > high then return high end
	return value
end

-- Is that word this realm's name, as the game tacks it on after a hyphen (spaces taken out) ?
function U.IsRealm(word)
	if type(word) ~= "string" or word == "" then return false end
	if not U.realm and type(GetRealmName) == "function" then
		local ok, realm = pcall(GetRealmName)
		if ok and type(realm) == "string" and realm ~= "" then U.realm = realm end
	end
	if not U.realm then return false end
	return word == U.realm or word == (U.realm:gsub(" ", ""))
end

-- A name as the guild knows it : "First Last". A character of this game has a first name and a surname, and
-- the game writes the two in more than one way : with a space ("First Last", in chat and on nameplates), or
-- with a hyphen where another client would put the realm ("First-Last"). A realm tacked on is dropped
-- ("First Last-Realm", "First-Realm"). All of them come out the same on both ends, so that owner and sender
-- always compare equal. (Until 0.10.2 everything after the first hyphen was dropped, and Compat read only the
-- first of UnitName's two values : hostile players and the player were known by first name alone.)
function U.Name(raw)
	if type(raw) ~= "string" then return nil end
	local name = raw
	local head, tail = raw:match("^([^%-]*)%-(.*)$")
	if head then
		if head:find(" ", 1, true) or U.IsRealm(tail) then
			name = head
		else
			local second = tail:match("^([^%-]*)") or tail
			name = second ~= "" and (head .. " " .. second) or head
		end
	end
	name = U.Trim(name)
	if name == "" then return nil end
	return name
end

-- The two values UnitName gives, as one name : first name and surname joined, a realm left out.
function U.Joined(first, second)
	if type(first) ~= "string" or first == "" then return nil end
	if type(second) == "string" and second ~= "" and not first:find(" ", 1, true) and not first:find("-", 1, true) and not U.IsRealm(second) then
		first = first .. " " .. second
	end
	return U.Name(first)
end

-- The first word of a name, for greeting someone.
function U.FirstName(name)
	return (tostring(name or ""):match("^([^ ]+)")) or ""
end

-- Cut a text to at most `count` letters without splitting a letter of several bytes.
function U.Letters(text, count)
	local bytes, letters, at = #text, 0, 1
	while at <= bytes do
		if letters == count then return text:sub(1, at - 1) end
		local byte = text:byte(at)
		local size = 1
		if byte >= 240 then size = 4 elseif byte >= 224 then size = 3 elseif byte >= 192 then size = 2 end
		at = at + size
		letters = letters + 1
	end
	return text
end

-- The same, by bytes.
function U.Bytes(text, count)
	if #text <= count then return text end
	local at = count
	while at > 0 do
		local byte = text:byte(at + 1)
		if not byte or byte < 128 or byte >= 192 then break end -- at + 1 starts a letter, so 1..at is whole
		at = at - 1
	end
	return text:sub(1, at)
end

-- Text that came from another client, or that a player typed for others : nothing that the game would read
-- as a colour, a link or a picture may stay in it, and no line breaks.
function U.Clean(text, letters)
	text = tostring(text or ""):gsub("|", ""):gsub(U.CONTROL, " ")
	text = U.Trim(text:gsub(" +", " "))
	if letters then text = U.Letters(text, letters) end
	return text
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

function U.Base36(number)
	number = math.floor(tonumber(number) or 0)
	if number <= 0 then return "0" end
	local out = ""
	while number > 0 do
		local digit = number % 36
		out = DIGITS:sub(digit + 1, digit + 1) .. out
		number = (number - digit) / 36
	end
	return out
end

function U.FromBase36(text)
	if type(text) ~= "string" or text == "" or #text > 10 or text:find("[^0-9a-z]") then return nil end
	local number = 0
	for at = 1, #text do
		number = number * 36 + DIGITS:find(text:sub(at, at), 1, true) - 1
	end
	return number
end

-- A short fingerprint of a set of numbers, the same whatever their order. Two arithmetic sums, no bit library.
function U.Fingerprint(numbers)
	local sorted = {}
	for index, value in ipairs(numbers) do sorted[index] = value end
	table.sort(sorted)
	local a, b = 1, 0
	for _, value in ipairs(sorted) do
		a = (a + value % 65521 + 7) % 65521
		b = (b + a) % 65521
	end
	return U.Base36(b * 65521 + a)
end

function U.Count(map)
	local count = 0
	for _ in pairs(map) do count = count + 1 end
	return count
end

function U.Keys(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	return keys
end

function U.Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for key, inner in pairs(value) do out[key] = U.Copy(inner) end
	return out
end

-- "just now", "45 s", "12 min", "2 h 5 min", "3 d"
function U.Ago(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	if seconds < 5 then return "just now" end
	if seconds < 90 then return seconds .. " s" end
	local minutes = math.floor(seconds / 60)
	if minutes < 90 then return minutes .. " min" end
	local hours = math.floor(minutes / 60)
	if hours < 36 then
		local rest = minutes - hours * 60
		if rest == 0 or hours >= 10 then return hours .. " h" end
		return hours .. " h " .. rest .. " min"
	end
	return math.floor(hours / 24) .. " d"
end

-- For a sentence : "just now", "45 s ago"
function U.Since(seconds)
	local text = U.Ago(seconds)
	if text == "just now" then return text end
	return text .. " ago"
end

-- A number out of a text, for fingerprints.
function U.TextNumber(text)
	local total = 7
	for at = 1, #text do total = (total * 31 + text:byte(at)) % 2147483629 end
	return total
end

-- A length of time to come : "14 min", "50 s"
function U.Span(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	if seconds < 90 then return seconds .. " s" end
	local minutes = math.floor((seconds + 30) / 60)
	if minutes < 90 then return minutes .. " min" end
	return math.floor(minutes / 60) .. " h"
end

-- A map position as players say it : 0.4523 -> "45.2"
function U.Coord(value)
	return string.format("%.1f", (tonumber(value) or 0) * 100)
end

-- Lower case for comparing what is typed with what is stored, on this machine only (never sent).
-- The number and the name inside an item link, or inside text that holds one. nil when there is none.
function U.ItemLink(text)
	if type(text) ~= "string" then return nil end
	local id = tonumber(text:match("|Hitem:(%d+)"))
	if not id then return nil end
	return id, text:match("|h%[(.-)%]|h")
end

function U.Fold(text)
	return (tostring(text or ""):gsub("[A-Z]", function(letter) return string.char(letter:byte() + 32) end))
end

function U.Contains(haystack, needle)
	return U.Fold(haystack):find(U.Fold(needle), 1, true) ~= nil
end

local CLASS_NAMES = {
	WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
local CLASS_COLOURS = {
	WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473", ROGUE = "fff569", PRIEST = "ffffff",
	SHAMAN = "0070de", MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a",
}
U.CLASSES = CLASS_NAMES

function U.ClassName(token)
	return CLASS_NAMES[token or ""] or nil
end

-- "|cffRRGGBBtext|r" in the class's colour, or the text as it is.
function U.ClassText(token, text)
	local colour = CLASS_COLOURS[token or ""]
	if not colour then return text end
	return "|cff" .. colour .. text .. "|r"
end
