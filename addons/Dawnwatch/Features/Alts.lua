-- Dawnwatch: automatic alt linking (0.42.0). The user, 2026-12-19 : "automatic alt tracking/linking (if they have
-- dawnwatch and it is detected that they are an alt in the same guild)".
--
-- Dawnwatch's saved data for the account (DawnwatchDB) is the same file for every character of one WoW account : each
-- character that runs Dawnwatch writes itself there (name, guild, class, level, when). When another of the account's
-- characters is in the same guild, Dawnwatch asks once : link them as one player, with the main the player picks
-- (suggested : the one with the most time played, else the highest level) ; not now ; or never for those characters.
-- Nothing is linked or told without that yes.
--
-- A link is made the way a hand claim is (My Profile, "I am an alt of ...") : each alt says it of itself, on its own
-- next login, and the guild hears it with that alt's profile while "Share my profile" is on. Nobody's Dawnwatch says
-- it of another character, so no account is ever named or sent : only the claim, as before. Where a character already
-- claims another main by hand, the player chooses which stands.
--
-- Only characters on the same account (the file) are found ; alts elsewhere are still claimed by hand. The account's
-- own characters are never prospects for recruiting.
local ADDON, ns = ...

local U, Compat, Store = ns.Util, ns.Compat, ns.Store

local Alts = ns.Part("Alts")

Alts.KEEP_DAYS = 180     -- a character not seen for this long is forgotten
Alts.ASK_DELAY = 12      -- seconds after the roster is known before asking (not in a fight)

-- Every character of the account that ran Dawnwatch : { [name] = { guild, class, level, seen, played } }
local function Characters() return Store.AccountPart("characters") end

-- The account's choices for the guild : { main = name, answers = { [name] = "yes" | "never" } } (kept with the guild's
-- data in the account's file)
local function Family()
	local family = Store.GuildPart("family")
	if not family then return nil end
	if type(family.answers) ~= "table" then family.answers = {} end
	return family
end

-- The character's own : { auto = the main the link set (so that unlinking takes back only that), snoozed = session }
local function Own() return Store.CharPart("alts") end

-- Is that one of the account's own characters ?
function Alts.IsMine(name)
	if type(name) ~= "string" then return false end
	if name == ns.Me() then return true end
	return Characters()[name] ~= nil
end

-- Write the character itself into the account's list ; forget those not seen for long.
function Alts.Record()
	local me = ns.Me()
	if not me then return end
	local list, now = Characters(), ns.Now()
	local entry = type(list[me]) == "table" and list[me] or {}
	entry.guild, entry.class, entry.level, entry.seen = ns.Guild(), ns.MyClass(), Compat.Level(), now
	list[me] = entry
	for name, other in pairs(list) do
		if type(other) ~= "table" or now - (tonumber(other.seen) or 0) > Alts.KEEP_DAYS * 86400 then list[name] = nil end
	end
end

-- Time played, kept for suggesting the main (0.43.0 tells it when the game does)
function Alts.SetPlayed(seconds)
	local entry = Characters()[ns.Me() or ""]
	if type(entry) == "table" and type(seconds) == "number" then entry.played = seconds end
end

-- The account's other characters in this guild that are still in its roster : { { name, class, level, played,
-- answer } }, by name.
function Alts.Others()
	local out, guild, family = {}, ns.Guild(), Family()
	if not guild or not family then return out end
	for name, entry in pairs(Characters()) do
		if name ~= ns.Me() and type(entry) == "table" and entry.guild == guild and ns.Roster.Get(name) then
			local member = ns.Roster.Get(name)
			out[#out + 1] = { name = name, class = entry.class or member.class, level = member.level or entry.level, played = entry.played,
				answer = family.answers[name] }
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- Those not yet answered for (neither linked nor "never").
function Alts.Undecided()
	local out, family = {}, Family()
	if not family or family.answers[ns.Me() or ""] == "never" then return out end
	for _, other in ipairs(Alts.Others()) do
		if not other.answer then out[#out + 1] = other end
	end
	return out
end

-- The family's main, while it stands (the character itself, or one of the account's others in the guild).
function Alts.Main()
	local family = Family()
	local main = family and family.main
	if type(main) ~= "string" then return nil end
	if main == ns.Me() then return main end
	for _, other in ipairs(Alts.Others()) do
		if other.name == main then return main end
	end
	return nil
end

-- Is this character linked into the family ?
function Alts.Linked(name)
	local family = Family()
	name = name or ns.Me()
	return family ~= nil and family.main ~= nil and (family.main == name or family.answers[name] == "yes")
end

-- The main to suggest among the character and the others : the most time played, else the highest level, else the
-- character itself.
function Alts.Suggested(others)
	local me = Characters()[ns.Me() or ""] or {}
	local best = { name = ns.Me(), played = me.played, level = Compat.Level() or me.level or 0 }
	for _, other in ipairs(others or Alts.Others()) do
		local better
		if other.played and best.played then better = other.played > best.played
		elseif other.played or best.played then better = other.played ~= nil
		else better = (other.level or 0) > (best.level or 0) end
		if better then best = other end
	end
	return best.name
end

-- Link the character and these others as one player, `main` the main. Returns true, or nil and why.
function Alts.Link(main, names)
	local family = Family()
	if not family then return nil, "You are not in a guild." end
	local allowed = { [ns.Me()] = true }
	for _, other in ipairs(Alts.Others()) do allowed[other.name] = true end
	if not allowed[main or ""] then return nil, "The main must be this character or one of your others in the guild." end
	family.main = main
	family.answers[ns.Me()] = "yes"
	for _, name in ipairs(names or {}) do
		if allowed[name] then family.answers[name] = "yes" end
	end
	Alts.Apply()
	ns.Fire("ALTS_CHANGED")
	return true
end

-- Never ask about these again (from this account's characters in the guild).
function Alts.Never(names)
	local family = Family()
	if not family then return end
	for _, name in ipairs(names or {}) do family.answers[name] = "never" end
	ns.Fire("ALTS_CHANGED")
end

-- Undo the link : nobody is linked ; each character's claim the link set is taken back on its next login (this one's
-- now). Hand claims stay.
function Alts.Unlink()
	local family = Family()
	if not family then return end
	family.main = nil
	for name, answer in pairs(family.answers) do
		if answer == "yes" then family.answers[name] = nil end
	end
	Alts.Apply()
	ns.Fire("ALTS_CHANGED")
end

-- What the character's own claim should be, by the link : the main's name, false for none (a main), nil when the link
-- says nothing of it.
local function Wanted()
	if not Alts.Linked() then return nil end
	local main = Alts.Main()
	if not main then return nil end
	return main ~= ns.Me() and main or false
end

-- The character's hand claim and the link disagree : { hand, link } ; nil when they do not.
function Alts.Conflict()
	local char = Store.Char()
	local wanted = Wanted()
	if wanted == nil or not char then return nil end
	local hand = char.profile.main
	local own = Own()
	if hand == nil or hand == "" or hand == own.auto then return nil end
	if wanted == false or hand ~= wanted then return { hand = hand, link = wanted or nil } end
	return nil
end

-- The player chose : "link" (the link's main stands) or "hand" (their own claim stands ; this character leaves the
-- family's link).
function Alts.Resolve(which)
	local char, family = Store.Char(), Family()
	if not char or not family then return end
	if which == "link" then
		local wanted = Wanted()
		char.profile.main = wanted or nil
		Own().auto = wanted or nil
	elseif which == "hand" then
		family.answers[ns.Me()] = nil
		if family.main == ns.Me() then family.main = nil end
	end
	ns.Roster.ProfileChanged()
	ns.Fire("ALTS_CHANGED")
end

-- Make the character's claim what the link says : set it where it holds none, take back one the link had set and no
-- longer wants. A hand claim that differs is left for the player to choose (Alts.Conflict).
function Alts.Apply()
	local char = Store.Char()
	if not char then return end
	local own, hand, wanted = Own(), char.profile.main, Wanted()
	local changed = false
	if wanted then
		if hand == nil or hand == "" or hand == own.auto then
			if hand ~= wanted then
				char.profile.main, changed = wanted, true
				ns.Print("Linked: this character is an alt of " .. wanted .. ". The guild sees it while \"Share my profile\" is on (My Profile).")
			end
			own.auto = wanted
		end
	elseif own.auto and hand == own.auto then
		-- the link that set it is gone (or this character is the main now)
		char.profile.main, own.auto, changed = nil, nil, true
	end
	if wanted == false and own.auto then own.auto = nil end
	if changed then ns.Roster.ProfileChanged() end
end

-- Ask once a session, when there is something to ask and the player is not busy : the dialog (UI\AltsDialog.lua).
local asked
local function AskSoon()
	if asked or #Alts.Undecided() == 0 and not Alts.Conflict() then return end
	asked = true
	local function Try()
		if Compat.InCombat() then return ns.After(10, Try) end
		if #Alts.Undecided() > 0 or Alts.Conflict() then ns.Fire("ALTS_ASK") end
	end
	ns.After(Alts.ASK_DELAY, Try)
end

function Alts.Describe()
	local others, family = Alts.Others(), Family()
	local count = 0
	for _ in pairs(Characters()) do count = count + 1 end
	local main = Alts.Main()
	return "Alts: " .. count .. " of the account's characters known, " .. #others .. " others in this guild, " .. #Alts.Undecided() .. " not asked about"
		.. (main and ("; linked, main " .. main) or "; not linked") .. (Alts.Conflict() and "; a hand claim differs" or "")
		.. (family and family.answers[ns.Me() or ""] == "never" and "; never ask" or "")
end

function Alts.Ready()
	Alts.Record()
	Alts.Apply()
	ns.Listen("ROSTER_CHANGED", function()
		Alts.Apply()
		AskSoon()
	end)
	AskSoon()
end

function Alts.Login()
	ns.Commands.Add("alts", function() ns.Fire("ALTS_ASK", true) end,
		"/dw alts - your other characters in this guild: link them as one player (your main and its alts), or unlink them")
end
