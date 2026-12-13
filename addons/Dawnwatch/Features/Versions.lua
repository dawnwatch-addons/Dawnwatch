-- Dawnwatch: versions (0.18.2). Asked for on 2026-11-24 : "a dev mode in settings that allows officers and up to
-- view what version of dawnwatch everyone is running. and also ... a motd to dawnwatch that checks version and asks
-- people to update if the curseforge version is newer than their installed version".
--
--   * Everyone's version : every Dawnwatch since the first has told its version in its hello (Features\Roster.lua),
--     so the list holds old ones too. Ask Everyone sends a hello that asks for one back.
--   * The version on CurseForge : an addon cannot reach the internet, so an officer says which version is up there
--     (and the page's address, and a message of the day) and Dawnwatch tells the guild (message DV, an officer's
--     newest word wins, repeated by officers to whoever logs in later). Every Dawnwatch older than that says so at
--     login, in chat and on Home, with the address to update from ; the message of the day is printed with it.
--     Only versions that have this file can say it : an older one does not know the message.
local ADDON, ns = ...

local Config, U, P, Comms, Store = ns.Config, ns.Util, ns.Protocol, ns.Comms, ns.Store

local Versions = ns.Part("Versions")

P.Define("DV", { { "rev", P.Int(1), P.REQUIRED }, { "version", P.Word(16, true), P.REQUIRED }, { "link", P.Text(90) }, { "motd", P.Text(160) } })

local release = { rev = 0 }      -- the guild's : { rev, version, link, motd, by, at }
local told = {}                  -- what the player was told this session : version, motd
local repeatAt, heardAt = nil, nil
Versions.rejected = {}

-- "0.18.10" against "0.18.9" : -1, 0 or 1, part by part as numbers ; what follows a dash counts only on a tie.
function Versions.Compare(a, b)
	a, b = tostring(a or ""), tostring(b or "")
	local mainA, restA = a:match("^([%d%.]*)(.*)$")
	local mainB, restB = b:match("^([%d%.]*)(.*)$")
	local partsA, partsB = U.Split(mainA ~= "" and mainA or "0", "."), U.Split(mainB ~= "" and mainB or "0", ".")
	for index = 1, math.max(#partsA, #partsB) do
		local x, y = tonumber(partsA[index]) or 0, tonumber(partsB[index]) or 0
		if x ~= y then return x < y and -1 or 1 end
	end
	if restA == restB then return 0 end
	if restA == "" then return 1 end -- a release is newer than its own test build ("0.18.2-beta")
	if restB == "" then return -1 end
	return restA < restB and -1 or 1
end

function Versions.Release()
	return release
end

-- Is the player's Dawnwatch older than the one on CurseForge ? the version there, when it is.
function Versions.Behind()
	if release.version and Versions.Compare(ns.VERSION, release.version) < 0 then return release.version end
	return nil
end

-- May the player see everyone's versions : an officer with developer mode on.
function Versions.Shown()
	return Store.Setting("devMode") == true and ns.Officers.Am()
end

------------------------------------------------------------------------------------------------------------
-- The guild's word on the version : from officers only

local function Announce(prio)
	if not release.version then return false end
	return Comms.Send("DV", { rev = release.rev, version = release.version, link = release.link or "", motd = release.motd or "" }, { prio = prio or 2, key = "DV" })
end

-- What the player is told at login and when the word changes : that they are behind, and the message of the day.
function Versions.Tell()
	local behind = Versions.Behind()
	if behind and told.version ~= behind then
		told.version = behind
		ns.Notify("updates", "|cffff6a5aYour Dawnwatch is out of date:|r you have " .. ns.VERSION .. ", " .. behind .. " is on CurseForge. Update it"
			.. ((release.link or "") ~= "" and (" from " .. release.link) or " in the CurseForge app") .. ", then restart the game.")
		ns.Fire("VERSION_BEHIND", behind)
	end
	if (release.motd or "") ~= "" and told.motd ~= release.motd then
		told.motd = release.motd
		ns.Notify("updates", "|cffc9a24bMessage of the day:|r " .. release.motd)
	end
end

-- An officer's word : the version on CurseForge, its address, a message of the day. Returns true, or false and why.
function Versions.Set(values)
	if not ns.Officers.Am() then return false, "Only officers say which version is on CurseForge." end
	local version = U.Trim(values.version or "")
	if not version:find("^%d+%.%d+[%.%w%-]*$") or #version > 16 then return false, "Type a version like 0.18.2." end
	local was = U.Copy(release)
	release.rev = math.max(Store.NextRev("release"), (release.rev or 0) + 1)
	release.version, release.link, release.motd = version, U.Clean(values.link or "", 90), U.Clean(values.motd or "", 160)
	release.by, release.at = ns.Me(), ns.Now()
	local sent, why = Announce(2)
	if not sent then
		for key in pairs(release) do release[key] = was[key] end
		return false, "It could not be sent: " .. tostring(why) .. "."
	end
	ns.Fire("RELEASE_CHANGED")
	Versions.Tell()
	return true
end

Comms.On("DV", function(data, sender)
	if not ns.Officers.IsOfficer(sender) then
		Versions.rejected["not an officer"] = (Versions.rejected["not an officer"] or 0) + 1
		return
	end
	heardAt = ns.Uptime()
	if data.rev > ns.Now() + 300 then return end
	if data.rev <= (release.rev or 0) then return end
	release.rev, release.version, release.link, release.motd, release.by, release.at = data.rev, data.version, data.link or "", data.motd or "", sender, ns.Now()
	ns.Fire("RELEASE_CHANGED")
	Versions.Tell()
end)

-- Someone who logged in asks (scope X) : an officer who holds the word repeats it, unless another did meanwhile.
Comms.On("Q", function(data)
	if not data.scope:find("X", 1, true) or not release.version or not ns.Officers.Am() then return end
	local now = ns.Uptime()
	if repeatAt and now - repeatAt < Config.SYNC_REPLY_FLOOR then return end
	repeatAt = now
	ns.After(ns.Random(2, 8), function()
		if heardAt and heardAt >= now then return end
		Announce(3)
	end)
end)

------------------------------------------------------------------------------------------------------------
-- Everyone's version, for officers

-- The guild's members with what is known of their Dawnwatch : { { name, class, online, ver (nil : none heard),
-- seen, behind }, ... }, those behind first, then by version, then by name.
function Versions.List()
	local newest = release.version or ns.VERSION
	local out = {}
	for _, member in ipairs(ns.Roster.List()) do
		local profile = ns.Roster.Profile(member.name)
		local ver = profile and profile.ver ~= "" and profile.ver or nil
		if member.name == ns.Me() then ver = ns.VERSION end
		out[#out + 1] = { name = member.name, class = member.class, online = member.online, level = member.level, ver = ver,
			seen = profile and profile.seen, behind = ver ~= nil and Versions.Compare(ver, newest) < 0 }
	end
	table.sort(out, function(a, b)
		if (a.ver ~= nil) ~= (b.ver ~= nil) then return a.ver ~= nil end
		if a.behind ~= b.behind then return a.behind end
		if a.ver and b.ver and a.ver ~= b.ver then return Versions.Compare(a.ver, b.ver) < 0 end
		return a.name < b.name
	end)
	return out
end

-- How many run each version : { { ver, count }, ... } newest first, and how many were never heard.
function Versions.Counts()
	local by, none = {}, 0
	for _, entry in ipairs(Versions.List()) do
		if entry.ver then by[entry.ver] = (by[entry.ver] or 0) + 1 else none = none + 1 end
	end
	local out = {}
	for ver, count in pairs(by) do out[#out + 1] = { ver = ver, count = count } end
	table.sort(out, function(a, b) return Versions.Compare(a.ver, b.ver) > 0 end)
	return out, none
end

-- Ask everyone online for a hello back (their version with it).
function Versions.AskAll()
	return ns.Roster.Hello(true)
end

function Versions.Describe()
	local behind = Versions.Behind()
	return "this is " .. ns.VERSION .. (release.version and ("; " .. release.version .. " is on CurseForge, said by " .. (release.by or "an officer")) or "; no officer has said which version is on CurseForge")
		.. (behind and " (update!)" or "")
end

------------------------------------------------------------------------------------------------------------

local function Bind()
	local guild = Store.Guild()
	release = { rev = 0 }
	told = {}
	if not guild then return end
	if type(guild.release) ~= "table" then guild.release = {} end
	local saved = guild.release
	if type(saved.rev) == "number" and type(saved.version) == "string" and saved.version:find("^%d+%.%d+") then
		release = saved
	else
		guild.release = release
		return
	end
end

-- the saved table is the live one
local function Keep()
	local guild = Store.Guild()
	if guild then guild.release = release end
end

function Versions.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("RELEASE_CHANGED", Keep)
	-- what was known when the player last logged out, then what the officers say now
	ns.After(12, Versions.Tell)
	ns.After(ns.Random(Config.HELLO_DELAY_MIN, Config.HELLO_DELAY_MAX) + 3, function()
		Comms.Send("Q", { scope = "X" }, { prio = 3, key = "Q:release" })
	end)
end
