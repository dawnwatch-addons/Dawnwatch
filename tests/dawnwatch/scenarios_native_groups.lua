scenario("native group finder: current guild only, filters, native ownership and fail-closed reads", function(sim, check)
	local A = sim.client("Marn Vale", { guild = "Crimson Dawn" })
	local B = sim.client("Bela Reed", { guild = "Crimson Dawn" })
	sim.client("Ellen Thorn", { guild = "Crimson Dawn" })
	sim.client("Sella Oak", { guild = "Other Guild" })
	sim.advance(38)
	local native, fixture = A.ns.NativeGroups, {
		[11] = { leaderName = "Bela Reed", activityIDs = { 1 }, numMembers = 3 },
		[12] = { leaderName = "Sella Oak", activityIDs = { 2 }, numMembers = 1 },
		[13] = { leaderName = "Ellen Thorn", activityIDs = { 2 }, numMembers = 4, isDelisted = true },
		[14] = { leaderName = "Bela Reed-ForeignRealm", activityIDs = { 2 }, numMembers = 3 },
		[15] = { leaderName = "Bela", activityIDs = { 2 }, numMembers = 3 },
		[16] = { leaderName = "Ellen Thorn", activityIDs = { 1 }, numMembers = 5 },
	}
	local ids, active, isParty, isLeader = { 11,12,13,14,15,16,11 }, nil, false, false
	local commands = 0
	local function stop() commands = commands + 1 end
	A.env.C_LFGList = {
		GetFilteredSearchResults = function() return #ids, ids end,
		GetSearchResultInfo = function(id) return fixture[id] end,
		GetActiveEntryInfo = function() return active end,
		GetActivityInfoTable = function(id)
			if id == 1 then return { fullName = "Darrow Keep", categoryID = 2, maxNumPlayers = 5 } end
			if id == 2 then return { fullName = "Barrow Deeps", categoryID = 114, maxNumPlayers = 10 } end
		end,
		Search = stop, CreateListing = stop, ApplyToGroup = stop, RemoveListing = stop,
	}
	A.env.IsInGroup = function() return isParty end
	A.env.UnitIsGroupLeader = function() return isLeader end
	local x = native.List()
	check(#x == 1 and x[1].owner == "Bela Reed" and x[1].seats == 2, "confirm roster, drop unknown, outsider, cross-realm, duplicate, full and delisted")
	check(#native.List("D", "", "darrow") == 1 and #native.List("", "", "reed") == 1, "search matches leader and activity")
	check(#native.List("I") == 0 and #native.List("", "H") == 0, "category mapping and unavailable requested role")
	A:slash("/dw forming")
	check(A:sees("Group Finder · Bela Reed") and A:sees("Darrow Keep"), "native row is labeled in Forming Now")
	check(not A:sees("Sella Oak") and not A:sees("Barrow Deeps"), "nonmatching native results never reach the window")
	for _, w in ipairs(A.widgets) do
		if w._kind == "Button" and sim.visible(w) and rawget(w, "item") and w.item.key == "lfg:11" then w:Click() break end
	end
	check(A:sees("Reply here") and not A:sees("Request to Join"), "native detail uses native-specific instructions, not DawnWatch requests")
	check(A:button("Whisper leader") ~= nil and #A.invites == 0, "native listing offers an explicit whisper with no auto-invite")
	check(#B.ns.NativeGroups.List() == 0, "no native redisclosure across clients")
	fixture[11].isDelisted = true
	check(not native.Find("lfg:11"), "delisting invalidates an action immediately")
	A.ns.Fire("NATIVE_GROUPS_CHANGED")
	check(not A:sees("Darrow Keep") and A:sees("Pick a group"), "results change removes selected delisted listing")
	active = { activityIDs = { 2 } }
	check(#native.List("I") == 1 and native.List("I")[1].own, "own native entry is visible without a pending search")
	isParty = true
	check(#native.List("I") == 0, "does not attribute another party leader's listing to self")
	isLeader = true
	check(#native.List("I") == 1, "party leader can see own listing")
	A.env.C_LFGList.GetFilteredSearchResults = function() error("not exposed on this client") end
	active = nil
	check(#native.List() == 0 and commands == 0, "API failure is safe and no search or write was called")
	A.env.C_LFGList = nil
	check(#native.List() == 0, "missing native API leaves guild board operational")
end)
