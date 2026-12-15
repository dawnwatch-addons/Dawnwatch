-- Local, read-only projection of the native Group Finder's latest visible results.
-- No protected searches, duplicate guild broadcasts, or saved native snapshots.
local _, ns = ...
local U, Compat = ns.Util, ns.Compat
local Native = ns.Part("NativeGroups")
local CATEGORIES = { [2] = "D", [114] = "I", [116] = "Q", [118] = "V", [120] = "C" }
Native.TYPES = { I = "Raids", C = "Custom" }

local function CurrentMember(raw)
	-- Accept local realm suffixes, but not first-name guesses or a name from a
	-- different realm that U.Name would otherwise normalise to a guildmate.
	local first, tail = raw:match("^([^%-]+)%-(.+)$")
	if tail then
		local surname, realm = tail:match("^([^%-]+)%-(.+)$")
		if realm and not U.IsRealm(realm) then return nil end
		if first:find(" ", 1, true) and not U.IsRealm(tail) then return nil end
	end
	local name = U.Name(raw)
	local m = name and ns.Roster.Get(name)
	if m and m.name == name then return name end
end

function Native.List(activity, role, query)
	local out, seen = {}, {}
	if not ns.Guild() or not Compat.GroupFinderStatus() then return out end
	-- Blizzard's posted roles describe players, not always what's still needed.
	if role and role ~= "" then return out end
	local function Add(id)
		local row = Compat.GroupFinderEntry(id)
		if not row then return end
		local name = CurrentMember(row.owner)
		if not name or (id ~= nil and name == ns.Me()) then return end
		row.owner, row.id = name, id and ("lfg:" .. id) or "lfg:mine"
		if seen[row.id] then return end
		seen[row.id] = true
		row.activity = CATEGORIES[row.category]
		if row.seats == 0 or (activity and activity ~= "" and activity ~= row.activity) then return end
		if query and query ~= "" and not U.Contains(row.title, query) and not U.Contains(name, query) then return end
		out[#out + 1] = row
	end
	local results = Compat.GroupFinderResults()
	if results then
		for i = 1, math.min(300, #results) do
			local id = Compat.Plain(results[i])
			if type(id) == "number" and id > 0 and id == math.floor(id) then Add(id) end
		end
	end
	Add(nil)
	return out
end

function Native.Find(key)
	for _, entry in ipairs(Native.List()) do
		if entry.id == key then return entry end
	end
end

for _, event in ipairs({ "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED",
	"LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_SEARCH_FAILED" }) do
	ns.OnEvent(event, function() ns.Fire("NATIVE_GROUPS_CHANGED") end)
end
ns.Listen("GUILD_CHANGED", function() ns.Fire("NATIVE_GROUPS_CHANGED") end)
