-- Dawnwatch: the wire format of guild messages, version 1. Pure text in, tables out, and back ; this file
-- knows nothing of the client, so tests\dawnwatch runs it as it is.
--
--   message  = version "^" kind "^" field "^" field ...        at most 255 bytes
--   version  = "1"            anything else under the prefix is not ours (or newer) and is dropped whole
--   kind     = one or two capital letters, listed in KINDS below
--   field    = a whole number, a flag (0 / 1), one of a fixed set of words, or text
--   text     = the letters as typed, with % ^ | , ; : = * + ~ and control codes written as %XX
--
-- Who a message is from is never read from the message : the game names the sender, and an id carries its
-- owner's name, so "only the caller may close a call" is a comparison of two things the sender cannot forge.
--
--   id       = owner ":" time36 ":" nonce36          e.g.  Ayla Brightwood:t2k9xa:3
--
-- A field that is missing at the end of a message takes its default, and fields after the last known one are
-- ignored, so a later version may add fields without breaking this one. A change that this version must not
-- read wrongly raises the version number instead.
local ADDON, ns = ...

local U = ns.Util

local P = {}
ns.Protocol = P

P.VERSION = 1
P.MAX = 255
local SEP = "^"

------------------------------------------------------------------------------------------------------------
-- Text

local function Esc(text)
	return (tostring(text):gsub("[%%%^|,;:=%*%+~%z\1-\31\127]", function(char)
		return string.format("%%%02X", char:byte())
	end))
end

local function Unesc(text)
	return (text:gsub("%%(%x%x)", function(hex)
		return string.char(tonumber(hex, 16))
	end))
end

P.Esc, P.Unesc = Esc, Unesc

------------------------------------------------------------------------------------------------------------
-- Ids

function P.MakeId(owner, moment, nonce)
	return Esc(owner) .. ":" .. U.Base36(moment) .. ":" .. U.Base36(nonce)
end

-- owner, time, nonce of an id ; nothing when it is not one.
function P.ParseId(id)
	if type(id) ~= "string" or #id > 72 or id:find("[%^|%z\1-\31\127]") then return nil end
	local owner, moment, nonce = id:match("^([^:]+):([0-9a-z]+):([0-9a-z]+)$")
	if not owner then return nil end
	local name = Unesc(owner)
	-- one spelling per id : the name must be a clean one, written the one way Esc writes it
	if U.Name(name) ~= name or U.Clean(name) ~= name or Esc(name) ~= owner then return nil end
	local at, count = U.FromBase36(moment), U.FromBase36(nonce)
	if not at or not count then return nil end
	return name, at, count
end

function P.OwnerOf(id)
	return (P.ParseId(id))
end

------------------------------------------------------------------------------------------------------------
-- Kinds of field. Each has enc(value) -> text or nil, dec(text) -> value or nil, and a default.

local function Int(low, high, default)
	low, high = low or 0, high or 9999999999
	return {
		default = default,
		enc = function(value)
			if type(value) ~= "number" or value ~= value then return nil end
			value = math.floor(value + 0.5)
			if value < low or value > high then return nil end
			return string.format("%.0f", value)
		end,
		dec = function(text)
			if #text > 12 or not text:find("^%d+$") then return nil end
			local value = tonumber(text)
			if value < low or value > high then return nil end
			return value
		end,
	}
end

-- A place on a map, 0 to 1, sent as 0 to 10000.
local Coord = {
	enc = function(value)
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then return nil end
		return string.format("%.0f", math.floor(value * 10000 + 0.5))
	end,
	dec = function(text)
		if #text > 5 or not text:find("^%d+$") then return nil end
		local value = tonumber(text)
		if value > 10000 then return nil end
		return value / 10000
	end,
}

local Flag = {
	default = false,
	enc = function(value) return value and "1" or "0" end,
	dec = function(text)
		if text == "1" then return true end
		if text == "0" then return false end
		return nil
	end,
}

local function Enum(default, ...)
	local allowed = {}
	for _, word in ipairs({ ... }) do allowed[word] = true end
	return {
		default = default,
		enc = function(value) return allowed[value] and value or nil end,
		dec = function(text) return allowed[text] and text or nil end,
	}
end

local function Text(letters)
	return {
		default = "", shrink = true,
		enc = function(value) return Esc(U.Clean(value, letters)) end,
		dec = function(text)
			if text:find("[|%z\1-\31\127]") then return nil end
			return U.Clean(Unesc(text), letters)
		end,
	}
end

-- Letters and digits only : a fingerprint, a token, a version.
local function Word(length, dots)
	local pattern = dots and "^[0-9A-Za-z%.%-]*$" or "^[0-9A-Za-z]*$"
	local function check(text)
		if type(text) ~= "string" or #text > length or not text:find(pattern) then return nil end
		return text
	end
	return { default = "", enc = check, dec = check }
end

local Id = {
	enc = function(value) return P.ParseId(value) and value or nil end,
	dec = function(text) return P.ParseId(text) and text or nil end,
}

-- A list in a format of its own (see the list helpers below) : only its size and letters are checked here.
local function Body(length)
	local function check(text)
		if type(text) ~= "string" or #text > length or text:find("[%^|%z\1-\31\127]") then return nil end
		return text
	end
	return { default = "", enc = check, dec = check }
end

local Class = Enum("-", "-", "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID")

------------------------------------------------------------------------------------------------------------
-- The messages. { name, kind of field, required }. Fields after the last required one may be left out.

local REQUIRED = true

local KINDS = {
	-- Hello : I run Dawnwatch. `want` asks those who hear it to say hello back. The rest is the opt-in profile,
	-- and the professions. `main` (added after 0.6.0, so it stands last : a client without it reads the rest)
	-- names the roster member this character is an alt of, in the sender's own word. `svc` and `pvpmain` (0.32.0 :
	-- Inquisitor service, and PvP as the main interest, read by the guild's paths) stand after it for the same reason.
	-- `rel` (0.40.0, last for the same reason) : this copy came packed for a release, from GitHub or CurseForge.
	H = {
		{ "ver", Word(12, true), REQUIRED }, { "nonce", Word(8), REQUIRED }, { "want", Flag, REQUIRED },
		{ "role", Enum("-", "-", "T", "H", "D") }, { "pve", Flag }, { "pvp", Flag }, { "rp", Flag }, { "profs", Body(170) },
		{ "main", Text(40) }, { "svc", Flag }, { "pvpmain", Flag }, { "rel", Flag },
	},
	-- Sync : tell me what you own that is still alive. scope = letters of R (rallies), B (board), C (camps).
	Q = { { "scope", Word(16), REQUIRED }, { "id", Body(72) } },
	-- Reach check : q asks "does anyone hear me", a answers.
	P = { { "mode", Enum(nil, "q", "a"), REQUIRED }, { "token", Word(8), REQUIRED } },

	-- A rally call, in full, from its caller. status O open, S secured.
	R = {
		{ "id", Id, REQUIRED }, { "rev", Int(1), REQUIRED }, { "status", Enum(nil, "O", "S"), REQUIRED },
		{ "created", Int(1), REQUIRED }, { "ttl", Int(60, 7200), REQUIRED },
		{ "map", Int(1, 999999), REQUIRED }, { "x", Coord, REQUIRED }, { "y", Coord, REQUIRED },
		{ "dead", Flag }, { "count", Int(0, 40, 0) }, { "level", Int(0, 99, 0) }, { "class", Class },
		{ "enemy", Text(24) }, { "place", Text(28) }, { "note", Text(60) },
	},
	-- A response to a call, from the responder : riding 1 = Ride to Aid, 0 = Stand Down.
	-- `eta` (0.32.0) : the rider's rough time to the call in seconds, worked out from the distance when they set off ;
	-- missing (an older Dawnwatch, or no trustworthy distance) : not known.
	A = { { "id", Id, REQUIRED }, { "rev", Int(1), REQUIRED }, { "riding", Flag, REQUIRED }, { "eta", Int(1, 7200) } },
	-- "Your call reached me" : a few of these go back so the caller knows the call got through.
	K = { { "id", Id, REQUIRED } },

	-- Where I am (opt-in). map 0 = stop showing me.
	L = { { "map", Int(0, 999999), REQUIRED }, { "x", Coord }, { "y", Coord } },

	-- Artisans. AQ asks one crafter for a profession's recipes ; AR answers in parts ; AN tells new recipes.
	-- mode i = recipe numbers only, f = with name and materials, c = recipes written by hand.
	AQ = { { "target", Text(40), REQUIRED }, { "prof", Int(0, 999999), REQUIRED }, { "mode", Enum(nil, "i", "f"), REQUIRED }, { "have", Word(14) } },
	AR = {
		{ "prof", Int(0, 999999), REQUIRED }, { "pname", Text(28), REQUIRED }, { "skill", Int(0, 999), REQUIRED },
		{ "hash", Word(14), REQUIRED }, { "count", Int(0, 2000), REQUIRED }, { "part", Int(1, 200), REQUIRED },
		{ "total", Int(1, 200), REQUIRED }, { "mode", Enum(nil, "i", "f", "c"), REQUIRED }, { "body", Body(220) },
	},
	AN = {
		{ "prof", Int(1, 999999), REQUIRED }, { "pname", Text(28), REQUIRED }, { "skill", Int(0, 999), REQUIRED },
		{ "prev", Word(14), REQUIRED }, { "hash", Word(14), REQUIRED }, { "count", Int(0, 2000), REQUIRED }, { "body", Body(220) },
	},

	-- A post on the guild board, in full, from its author. status O open, C closed ; kind N note, C crafting
	-- request, G looking for group.
	B = {
		{ "id", Id, REQUIRED }, { "rev", Int(1), REQUIRED }, { "status", Enum(nil, "O", "C"), REQUIRED },
		{ "kind", Enum(nil, "N", "C", "G"), REQUIRED }, { "created", Int(1), REQUIRED },
		{ "title", Text(48) }, { "body", Text(160) },
	},
	-- A field camp, in full, from its owner. status O standing, P packed up. `how` (added in 0.10.0, so it
	-- stands last) says how the owner came to report it : L lit the fire, S sat down by a fire found burning.
	C = {
		{ "id", Id, REQUIRED }, { "rev", Int(1), REQUIRED }, { "status", Enum(nil, "O", "P"), REQUIRED },
		{ "map", Int(1, 999999), REQUIRED }, { "x", Coord, REQUIRED }, { "y", Coord, REQUIRED },
		{ "tier", Int(1, 9, 1) }, { "ready", Text(60) }, { "building", Text(60) }, { "how", Enum("-", "-", "L", "S") },
	},
}
P.KINDS = KINDS

-- A feature in a file of its own adds its messages here, with the same kinds of field :
--   P.Define("PL", { { "id", P.Id, P.REQUIRED }, { "rev", P.Int(1), P.REQUIRED }, { "question", P.Text(80) } })
-- A kind is one or two capital letters and can be defined once.
P.Int, P.Coord, P.Flag, P.Enum, P.Text, P.Word, P.Id, P.Body, P.Class, P.REQUIRED = Int, Coord, Flag, Enum, Text, Word, Id, Body, Class, REQUIRED

function P.Define(kind, spec)
	assert(type(kind) == "string" and kind:find("^[A-Z][A-Z]?$"), "a message kind is one or two capital letters")
	assert(KINDS[kind] == nil, "message kind " .. kind .. " is taken")
	KINDS[kind] = spec
end

------------------------------------------------------------------------------------------------------------
-- Writing and reading a message

-- data -> text. nil and a reason when a value does not fit its field.
function P.Encode(kind, data)
	local spec = KINDS[kind]
	if not spec then return nil, "unknown kind" end
	local parts, shrinkable = { tostring(P.VERSION), kind }, {}
	for index, field in ipairs(spec) do
		local name, form = field[1], field[2]
		local value = data[name]
		if value == nil then
			-- a field left out travels empty, and the reader puts its default there
			if field[3] == REQUIRED then return nil, "missing " .. name end
			parts[index + 2] = ""
		else
			local text = form.enc(value)
			if text == nil then return nil, "bad " .. name end
			parts[index + 2] = text
			if form.shrink then shrinkable[#shrinkable + 1] = index + 2 end
		end
	end
	-- trailing fields that say nothing are left off
	while #parts > 2 and parts[#parts] == "" and spec[#parts - 2][3] ~= REQUIRED do
		parts[#parts] = nil
	end
	local text = table.concat(parts, SEP)
	-- too long : the longest free text gives way, a letter at a time from its end
	local guard = 0
	while #text > P.MAX and guard < 400 do
		guard = guard + 1
		local longest
		for _, at in ipairs(shrinkable) do
			if parts[at] and #parts[at] > 0 and (not longest or #parts[at] > #parts[longest]) then longest = at end
		end
		if not longest then return nil, "too long" end
		local plain = Unesc(parts[longest])
		parts[longest] = Esc(U.Bytes(plain, math.max(0, #plain - math.max(1, math.floor((#text - P.MAX) / 3)))))
		text = table.concat(parts, SEP)
	end
	if #text > P.MAX then return nil, "too long" end
	return text
end

-- text -> kind, data. nil and a reason for anything that is not a well-formed message of this version.
function P.Decode(text)
	if type(text) ~= "string" or #text > P.MAX or #text < 3 then return nil, "size" end
	local parts = U.Split(text, SEP)
	local version = parts[1]
	if not version:find("^%d+$") or #version > 3 then return nil, "foreign" end
	if tonumber(version) ~= P.VERSION then
		return nil, tonumber(version) > P.VERSION and "newer" or "older"
	end
	local kind = parts[2]
	local spec = kind and KINDS[kind]
	if not spec then return nil, "unknown kind" end
	local data = {}
	for index, field in ipairs(spec) do
		local name, form, required = field[1], field[2], field[3]
		local raw = parts[index + 2]
		if raw == nil or (raw == "" and not required) then
			if required then return nil, "missing " .. name end
			data[name] = form.default
		else
			local value = form.dec(raw)
			if value == nil then return nil, "bad " .. name end
			data[name] = value
		end
	end
	return kind, data
end

-- How many bytes of body fit beside these fields.
function P.Room(kind, data, bodyField)
	local probe = {}
	for key, value in pairs(data) do probe[key] = value end
	probe[bodyField] = ""
	local text = P.Encode(kind, probe)
	if not text then return 0 end
	return P.MAX - #text - 1
end

------------------------------------------------------------------------------------------------------------
-- Lists inside a body

-- Professions in a hello : line:skill:count:fingerprint, ...
function P.EncodeProfs(list)
	local out = {}
	for index = 1, math.min(#list, 8) do
		local prof = list[index]
		out[#out + 1] = string.format("%s:%s:%s:%s", U.Base36(prof.id), U.Base36(prof.skill or 0), U.Base36(prof.count or 0), prof.hash or "0")
	end
	return table.concat(out, ",")
end

function P.DecodeProfs(body)
	local out = {}
	if body == "" then return out end
	for _, item in ipairs(U.Split(body, ",")) do
		local id, skill, count, hash = item:match("^([0-9a-z]+):([0-9a-z]+):([0-9a-z]+):([0-9A-Za-z]+)$")
		id, skill, count = U.FromBase36(id), U.FromBase36(skill), U.FromBase36(count)
		if not (id and skill and count) or id < 1 or id > 999999 or skill > 999 or count > 2000 or #hash > 14 then return nil end
		out[#out + 1] = { id = id, skill = skill, count = count, hash = hash }
		if #out > 8 then return nil end
	end
	return out
end

-- Recipe numbers : n36,n36,...
function P.DecodeIds(body)
	local out = {}
	if body == "" then return out end
	for _, word in ipairs(U.Split(body, ",")) do
		local id = U.FromBase36(word)
		if not id or id < 1 or id > 99999999 then return nil end
		out[#out + 1] = id
	end
	return out
end

-- One recipe with its name and materials : n36=name=item36*count+item36*count
function P.EncodeRecipe(recipe)
	local mats = {}
	for index = 1, math.min(#(recipe.mats or {}), 8) do
		local mat = recipe.mats[index]
		mats[#mats + 1] = U.Base36(mat.item) .. "*" .. U.Base36(mat.count)
	end
	return U.Base36(recipe.id) .. "=" .. Esc(U.Clean(recipe.name or "", 40)) .. "=" .. table.concat(mats, "+")
end

function P.DecodeRecipes(body)
	local out = {}
	if body == "" then return out end
	for _, item in ipairs(U.Split(body, ";")) do
		local id, name, matText = item:match("^([0-9a-z]+)=([^=]*)=([0-9a-z%*%+]*)$")
		id = U.FromBase36(id)
		if not id or id < 1 or id > 99999999 then return nil end
		local recipe = { id = id, name = U.Clean(Unesc(name), 40), mats = {} }
		if matText ~= "" then
			for _, pair in ipairs(U.Split(matText, "+")) do
				local item36, count36 = pair:match("^([0-9a-z]+)%*([0-9a-z]+)$")
				local itemID, count = U.FromBase36(item36), U.FromBase36(count36)
				if not (itemID and count) or itemID < 1 or itemID > 99999999 or count < 1 or count > 999 then return nil end
				recipe.mats[#recipe.mats + 1] = { item = itemID, count = count }
				if #recipe.mats > 8 then return nil end
			end
		end
		out[#out + 1] = recipe
	end
	return out
end

-- A recipe written by hand : key=name=profession=materials (all text)
function P.EncodeCustom(custom)
	return Esc(U.Clean(custom.key, 12)) .. "=" .. Esc(U.Clean(custom.name, 40)) .. "=" .. Esc(U.Clean(custom.prof or "", 20)) .. "=" .. Esc(U.Clean(custom.mats or "", 90))
end

function P.DecodeCustoms(body)
	local out = {}
	if body == "" then return out end
	for _, item in ipairs(U.Split(body, ";")) do
		local key, name, prof, mats = item:match("^([^=]+)=([^=]*)=([^=]*)=([^=]*)$")
		if not key then return nil end
		key, name = U.Clean(Unesc(key), 12), U.Clean(Unesc(name), 40)
		if key == "" or name == "" or key:find("[^0-9A-Za-z]") then return nil end
		out[#out + 1] = { key = key, name = name, prof = U.Clean(Unesc(prof), 20), mats = U.Clean(Unesc(mats), 90) }
	end
	return out
end
