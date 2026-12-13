-- Scenarios for Dawnwatch. Each is { name, fn(sim, check) } ; run.py gives every one a fresh world.
-- A simulation : these show what the addon does with the mock's answers, not what the game answers.
local scenarios = {}
local function scenario(name, fn) scenarios[#scenarios + 1] = { name = name, fn = fn } end

local GUILD = "Crimson Dawn"

-- Three guildmates and the time it takes for hellos to go round.
local function Guild(sim, count)
	local names = { "Song Sky", "Brann Oakheart", "Mira Vale", "Tolen Ash" }
	local out = {}
	for index = 1, count or 3 do
		out[index] = sim.client(names[index], { guild = GUILD, class = ({ "DRUID", "WARRIOR", "PRIEST", "MAGE" })[index], x = 0.30 + index * 0.05, y = 0.40 })
	end
	sim.advance(40)
	return unpack(out)
end

local function Draft(client, extra)
	local site = client.ns.Geo.Here()
	local draft = { site = site, count = 0 }
	for key, value in pairs(extra or {}) do draft[key] = value end
	return draft
end

local function Count(map)
	local count = 0
	for _ in pairs(map) do count = count + 1 end
	return count
end

------------------------------------------------------------------------------------------------------------
-- The wire format

scenario("protocol: a rally call survives the wire, field by field", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD })
	local P = A.ns.Protocol
	local id = P.MakeId("Song Sky", 1800000000, 3)
	check(id == "Song Sky:" .. A.ns.Util.Base36(1800000000) .. ":3", "an id is owner, time and count", id)
	check(P.OwnerOf(id) == "Song Sky", "the owner can be read back from an id")
	local data = { id = id, rev = 1800000005, status = "O", created = 1800000000, ttl = 900, map = 1434, x = 0.4523, y = 0.6101,
		dead = true, count = 2, level = 42, class = "ROGUE", enemy = "Grukk", place = "Nesingwary's Expedition", note = "two rogues at the bridge" }
	local text = assert(P.Encode("R", data))
	check(#text <= 255, "the message fits the game's limit", #text)
	check(text:sub(1, 4) == "1^R^", "it starts with the version and the kind", text)
	local kind, back = P.Decode(text)
	check(kind == "R", "it reads back as a rally call", tostring(back))
	for key, value in pairs(data) do
		local same = back[key] == value or (type(value) == "number" and math.abs(back[key] - value) < 0.00006)
		check(same, "field " .. key .. " came back", tostring(back and back[key]))
	end
end)

scenario("protocol: text is escaped, cleaned and cut ; nothing a chat frame would act on gets through", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD })
	local P = A.ns.Protocol
	local id = P.MakeId("Song Sky", 1800000000, 1)
	local base = { id = id, rev = 1800000001, status = "O", created = 1800000000, ttl = 900, map = 1434, x = 0.5, y = 0.5 }
	base.note = "a^b|cffff0000red|r,c;d:e=f*g+h~i%j\nk"
	local text = assert(P.Encode("R", base))
	check(not text:find("|", 1, true) and not text:find("\n", 1, true), "no pipe and no line break travel", text)
	local _, back = P.Decode(text)
	check(back.note == "a^bcffff0000redr,c;d:e=f*g+h~i%j k", "separators come back as typed, pipes are gone", back.note)

	base.note = string.rep("x", 300)
	base.enemy, base.place = string.rep("é", 80), string.rep("p", 80)
	text = assert(P.Encode("R", base))
	check(#text <= 255, "over-long text is cut to fit", #text)
	_, back = P.Decode(text)
	check(back ~= nil and #back.note <= 60, "the note is at most 60 letters", back and #back.note)
	check(back.enemy:gsub("é", "") == "", "a letter of two bytes is never cut in half", back.enemy)

	-- a forged message that hides its pipes as %7C : they are taken out after unescaping
	local sly = "1^R^" .. id .. "^1800000002^O^1800000000^900^1434^5000^5000^0^0^0^-^%7CHitem:1%7Ch[x]%7Ch^^%7Ccffff0000red"
	local _, cleaned = P.Decode(sly)
	check(cleaned ~= nil and not cleaned.enemy:find("|", 1, true) and not cleaned.note:find("|", 1, true), "pipes smuggled in as %7C do not survive", cleaned and cleaned.enemy)

	-- a forged message with a link in it : the pipe makes it malformed
	local forged = "1^R^" .. id .. "^1800000002^O^1800000000^900^1434^5000^5000^0^0^0^-^|Hitem:1|h[x]|h"
	check(P.Decode(forged) == nil, "a message carrying a raw link is refused")
end)

scenario("protocol: malformed, foreign and out-of-range messages are refused", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD })
	local P = A.ns.Protocol
	local id = P.MakeId("Song Sky", 1800000000, 1)
	local good = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^5000^5000"
	check(P.Decode(good) == "R", "the well-formed one is read")
	local bad = {
		["an empty message"] = "",
		["no kind"] = "1",
		["not ours : a prototype's or another addon's"] = "RALLY:Song:12:34",
		["a newer version"] = "2^R^" .. id .. "^1^O^1^900^1434^5000^5000",
		["an unknown kind"] = "1^ZZ^1^2",
		["a missing required field"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^5000",
		["x beyond the map"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^10001^5000",
		["a negative coordinate"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^-5^5000",
		["a coordinate that is not a number"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^abc^5000",
		["map 0"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^0^5000^5000",
		["a lifetime of a day"] = "1^R^" .. id .. "^1800000001^O^1800000000^86400^1434^5000^5000",
		["an unknown status"] = "1^R^" .. id .. "^1800000001^X^1800000000^900^1434^5000^5000",
		["an id without an owner"] = "1^R^:abc:1^1800000001^O^1800000000^900^1434^5000^5000",
		["an id with a realm tacked on"] = "1^R^Song Sky-Realm:abc:1^1800000001^O^1800000000^900^1434^5000^5000",
		["an unknown class"] = "1^R^" .. id .. "^1800000001^O^1800000000^900^1434^5000^5000^0^1^40^NINJA",
		["over 255 bytes"] = good .. "^0^0^0^-^" .. string.rep("a", 300),
		["a huge number"] = "1^R^" .. id .. "^99999999999999999999^O^1800000000^900^1434^5000^5000",
	}
	for label, text in pairs(bad) do
		local kind, why = P.Decode(text)
		check(kind == nil, "refused : " .. label, tostring(kind) .. " " .. tostring(why))
	end
	check(select(2, P.Decode("2^R^x")) == "newer", "a newer version is told apart from garbage")
	-- later versions may add fields at the end : this one ignores them
	check(P.Decode(good .. "^0^0^0^-^^^^something new^and more") == "R", "extra fields at the end are ignored")
	-- lists
	check(P.DecodeIds("a,b,zz")[3] == 36 * 35 + 35, "recipe numbers come as base 36")
	check(P.DecodeIds("a,,b") == nil and P.DecodeIds("A") == nil, "a broken list of numbers is refused whole")
	check(P.DecodeRecipes("a=Bolt=b*2+c*1;d=Shirt=")[2].name == "Shirt", "recipes with materials are read")
	check(P.DecodeRecipes("a=Bolt=b*0") == nil and P.DecodeRecipes("a=Bolt=b*2000") == nil, "a material count of 0 or 2000 is refused")
end)

scenario("coordinates: only places on a map are taken, and they are told as players say them", function(sim, check)
	local A = sim.client("Song Sky", { guild = GUILD, x = 0.4523, y = 0.6101 })
	local Geo = A.ns.Geo
	check(Geo.Valid(1434, 0, 1) and Geo.Valid(1434, 0.5, 0.5), "the corners and the middle are places")
	check(not Geo.Valid(1434, -0.01, 0.5) and not Geo.Valid(1434, 0.5, 1.01), "beyond the edge is not")
	check(not Geo.Valid(0, 0.5, 0.5) and not Geo.Valid(1.5, 0.5, 0.5) and not Geo.Valid("1434", 0.5, 0.5), "a map is a whole number from 1")
	check(not Geo.Valid(1434, 0 / 0, 0.5) and not Geo.Valid(1434, nil, 0.5), "not-a-number and nothing are not places")
	check(not Geo.Valid(1434, sim.secret("number"), 0.5), "a hidden number is not a place")
	local here = Geo.Here()
	check(here and here.map == 1434 and math.abs(here.x - 0.4523) < 1e-9, "the player's own position is read")
	check(Geo.Describe(here) == "Stranglethorn Vale 45.2, 61.0", "45.2, 61.0", Geo.Describe(here))
	check(Geo.MapName(99999) == "Map 99999" and not Geo.KnownMap(99999), "a map this client lacks has no name, only its number")
	A.instance = true
	check(Geo.Here() == nil, "inside an instance there is no position to send")
	A.instance = false
	A.hidePosition = true
	check(Geo.Here() == nil, "a position the game hides is no position")
	A.hidePosition = false
	-- distance
	local yards = Geo.Yards({ map = 1434, x = 0.5, y = 0.5 }, { map = 1434, x = 0.6, y = 0.5 })
	check(yards and math.abs(yards - 638) < 0.5, "a tenth of the map's width is 638 yards", yards)
	check(Geo.Yards({ map = 1434, x = 0.5, y = 0.5 }, { map = 1445, x = 0.5, y = 0.5 }) == nil, "no distance across continents")
	check(Geo.CheckConversion().ok == true, "the conversion checks out against the player's own position")
	A.widthLie = 1.4
	check(Geo.CheckConversion().ok == false, "a map width that disagrees makes the conversion untrusted", Geo.conversion.why)
	A.widthLie = nil
	A.noWorld = true
	check(Geo.CheckConversion().ok == false and not Geo.RangeTrusted(), "no conversion, no trusted range")
end)

------------------------------------------------------------------------------------------------------------
-- The rally, end to end

scenario("rally: call, show on map, ride to aid, stand down, area secured", function(sim, check)
	local A, B, C = Guild(sim)
	A:moveTo(1434, 0.4523, 0.6101, "Nesingwary's Expedition")
	local id = A.ns.Rally.Call(Draft(A, { enemy = { name = "Grukk", class = "ROGUE", level = 42 }, count = 2, note = "at the bridge" }))
	check(type(id) == "string", "the caller's call is made", tostring(id))
	sim.advance(1)
	local atB, atC = B.ns.Rally.Get(id), C.ns.Rally.Get(id)
	check(atB ~= nil and atC ~= nil, "both guildmates have the call")
	check(atB.owner == "Song Sky" and atB.map == 1434 and math.abs(atB.x - 0.4523) < 0.0001 and math.abs(atB.y - 0.6101) < 0.0001, "with the caller and the place")
	check(atB.enemy == "Grukk" and atB.class == "ROGUE" and atB.level == 42 and atB.count == 2, "and the enemy as told")
	check(B.ns.Rally.EnemyText(atB) == "Grukk (Rogue 42) +1", "the enemy reads Grukk (Rogue 42) +1", B.ns.Rally.EnemyText(atB))
	check(A.ns.Rally.Get(id).delivered == true, "the caller's own echo marks the call as gone out")

	-- B is in another zone : Show on Map opens the call's zone and pins the place
	B:moveTo(1431, 0.2, 0.2)
	local result = B.ns.Rally.Show(id)
	check(result.opened and B.worldMap:IsShown() and B.viewedMap == 1434, "Show on Map opens the map on the call's zone", B.viewedMap)
	local pin = B.ns.Pins.shown["rally:" .. id]
	check(pin ~= nil and math.abs(pin.x - 0.4523) < 0.0001 and math.abs(pin.y - 0.6101) < 0.0001, "Dawnwatch's own pin stands at the call's coordinates")
	check(result.waypoint and B.waypoint.uiMapID == 1434 and math.abs(B.waypoint.position.x - 0.4523) < 0.0001, "the game's waypoint is set there too")
	check(B.superTracked == true, "and tracked")

	check(B.ns.Rally.Respond(id, true), "B rides to aid")
	sim.advance(1.5)
	check(table.concat(A.ns.Rally.Riders(A.ns.Rally.Get(id)), ",") == "Brann Oakheart", "the caller sees who is coming", table.concat(A.ns.Rally.Riders(A.ns.Rally.Get(id)), ","))
	check(table.concat(C.ns.Rally.Riders(C.ns.Rally.Get(id)), ",") == "Brann Oakheart", "and so does everyone else")
	check(C.ns.Rally.Respond(id, true), "C rides too")
	sim.advance(1.5)
	check(#A.ns.Rally.Riders(A.ns.Rally.Get(id)) == 2, "two riders")
	check(B.ns.Rally.Respond(id, false), "B stands down")
	sim.advance(1.5)
	check(table.concat(A.ns.Rally.Riders(A.ns.Rally.Get(id)), ",") == "Mira Vale", "the caller sees B gone and C still riding")

	check(A.ns.Rally.Secure(id), "the caller marks the area secured")
	sim.advance(1.5)
	check(B.ns.Rally.State(B.ns.Rally.Get(id)) == "secured" and C.ns.Rally.State(C.ns.Rally.Get(id)) == "secured", "the call is closed for everyone")
	check(B.ns.Rally.Get(id) ~= nil, "and stays on the board as history")
	check(B.ns.Pins.shown["rally:" .. id] == nil, "its pin is gone from the map")
	local ok, why = C.ns.Rally.Respond(id, true)
	check(not ok, "nobody can ride to a secured call", why)
end)

scenario("rally: only the caller can secure, and nobody can speak for another", function(sim, check)
	local A, B, C = Guild(sim)
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(1)
	local ok, why = B.ns.Rally.Secure(id)
	check(not ok and why:find("Only the caller"), "a guildmate's Secure is refused on their own client", why)
	sim.advance(1)
	check(C.ns.Rally.State(C.ns.Rally.Get(id)) == "open", "and nothing went out")

	-- forged on the wire : B sends a "secured" for A's call
	local P = B.ns.Protocol
	local forged = P.Encode("R", { id = id, rev = sim.server + 50, status = "S", created = A.ns.Rally.Get(id).created, ttl = 900, map = 1434, x = 0.5, y = 0.5 })
	C:hear("Brann Oakheart", forged)
	A:hear("Brann Oakheart", forged)
	check(C.ns.Rally.State(C.ns.Rally.Get(id)) == "open", "a secured message from someone else changes nothing")
	check(C.ns.Rally.rejected["not the owner"] == 1, "it is counted as refused : not the owner")

	-- a forged call in another's name
	local fake = P.Encode("R", { id = P.MakeId("Mira Vale", sim.server, 9), rev = sim.server, status = "O", created = sim.server, ttl = 900, map = 1434, x = 0.1, y = 0.1 })
	A:hear("Brann Oakheart", fake)
	check(Count(A.ns.Rally.List()) == 1, "a call opened in another's name is not taken")

	-- a response is the sender's own : whatever is sent, it lands under the sender's name
	C:hear("Brann Oakheart", P.Encode("A", { id = id, rev = sim.server, riding = true }))
	local riders = C.ns.Rally.Riders(C.ns.Rally.Get(id))
	check(#riders == 1 and riders[1] == "Brann Oakheart", "a response counts for its sender and nobody else")
	-- the caller cannot be made to ride to their own call
	C:hear("Song Sky", P.Encode("A", { id = id, rev = sim.server, riding = true }))
	check(#C.ns.Rally.Riders(C.ns.Rally.Get(id)) == 1, "the caller does not answer their own call")
	-- a realm tacked onto the sender's name changes nothing
	local D = sim.client("Tolen Ash", { guild = GUILD, realm = "Theramore" })
	sim.advance(30)
	local second = D.ns.Rally.Call(Draft(D))
	sim.advance(1)
	check(A.ns.Rally.Get(second) ~= nil and A.ns.Rally.Get(second).owner == "Tolen Ash", "a sender named Name-Realm is known by the name")
end)

scenario("rally: repeats and late arrivals change nothing", function(sim, check)
	local A, B = Guild(sim, 2)
	local P = B.ns.Protocol
	local now = math.floor(sim.server)
	local id = P.MakeId("Song Sky", now, 77)
	local function R(rev, status, x) return P.Encode("R", { id = id, rev = rev, status = status, created = now, ttl = 900, map = 1434, x = x or 0.5, y = 0.5 }) end
	local incoming = 0
	B.ns.Listen("RALLY_INCOMING", function() incoming = incoming + 1 end)

	B:hear("Song Sky", R(now + 2, "O", 0.52))
	check(B.ns.Rally.Get(id).x == 0.52, "the second revision arrives first and is taken")
	B:hear("Song Sky", R(now + 1, "O", 0.51))
	check(B.ns.Rally.Get(id).x == 0.52, "the first revision, arriving late, is ignored")
	sim.advance(5)
	B:hear("Song Sky", R(now + 2, "O", 0.52))
	B:hear("Song Sky", R(now + 2, "O", 0.99))
	check(B.ns.Rally.Get(id).x == 0.52, "the same revision again is ignored, whatever it says")
	check(incoming == 1, "one alert for one call", incoming)

	-- secured is final
	B:hear("Song Sky", R(now + 10, "S"))
	check(B.ns.Rally.State(B.ns.Rally.Get(id)) == "secured", "secured")
	B:hear("Song Sky", R(now + 20, "O"))
	check(B.ns.Rally.State(B.ns.Rally.Get(id)) == "secured", "an open message after secured does not reopen the call")
	check(B.ns.Rally.rejected["already secured"] == 1, "it is counted as refused : already secured")

	-- delivered twice by the game
	sim.onDeliver = function() return "twice" end
	local own = A.ns.Rally.Call(Draft(A))
	sim.advance(1)
	sim.onDeliver = nil
	check(incoming == 2, "a call delivered twice alerts once", incoming)
	check(B.ns.Comms.stats.dropped["repeat"] ~= nil, "the exact repeat is dropped at the door")

	-- responses : newest wins, whatever the order
	local call = P.MakeId("Song Sky", now + 30, 78)
	A:hear("Brann Oakheart", P.Encode("A", { id = own, rev = now + 5, riding = false }))
	A:hear("Brann Oakheart", P.Encode("A", { id = own, rev = now + 4, riding = true }))
	check(#A.ns.Rally.Riders(A.ns.Rally.Get(own)) == 0, "a stand-down followed by an older ride-to-aid stays a stand-down")

	-- a response that arrives before its call waits for it
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C:hear("Brann Oakheart", P.Encode("A", { id = call, rev = now + 40, riding = true }))
	check(C.ns.Rally.Get(call) == nil, "no call yet")
	C:hear("Song Sky", P.Encode("R", { id = call, rev = now + 31, status = "O", created = now + 30, ttl = 900, map = 1434, x = 0.5, y = 0.5 }))
	check(#C.ns.Rally.Riders(C.ns.Rally.Get(call)) == 1, "the early response is applied when the call arrives")
end)

scenario("rally: calls expire by themselves, the same for everyone, and history is kept briefly", function(sim, check)
	local A, B = Guild(sim, 2)
	local Config = A.ns.Config
	check(A.ns.Store.Setting("rallyLifetime") == 900 and Config.RALLY_LIFETIME == 900, "an open call lives 15 minutes by default")
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(1)
	check(B.ns.Rally.Get(id).ttl == 900, "the lifetime travels with the call")
	local expiredA, expiredB = 0, 0
	A.ns.Listen("RALLY_EXPIRED", function() expiredA = expiredA + 1 end)
	B.ns.Listen("RALLY_EXPIRED", function() expiredB = expiredB + 1 end)
	sim.advance(890)
	check(A.ns.Rally.State(A.ns.Rally.Get(id)) == "open" and B.ns.Rally.State(B.ns.Rally.Get(id)) == "open", "open at 14 min 51 s")
	sim.advance(12)
	check(A.ns.Rally.State(A.ns.Rally.Get(id)) == "expired" and B.ns.Rally.State(B.ns.Rally.Get(id)) == "expired", "expired at 15 min 3 s, on both clients")
	check(expiredA == 1 and expiredB == 1, "each says so once", expiredA .. " " .. expiredB)
	check(not B.ns.Rally.Respond(id, true), "nobody rides to an expired call")
	check(not A.ns.Rally.Secure(id), "and it cannot be secured any more")
	sim.advance(Config.RALLY_HISTORY - 60)
	check(B.ns.Rally.Get(id) ~= nil, "still on the board as history after 29 minutes")
	sim.advance(120)
	check(A.ns.Rally.Get(id) == nil and B.ns.Rally.Get(id) == nil, "gone after the history time")

	-- the caller's own setting decides, within bounds
	A.ns.Store.Set("rallyLifetime", 300)
	local short = A.ns.Rally.Call(Draft(A))
	sim.advance(1)
	check(B.ns.Rally.Get(short).ttl == 300, "a caller who chose 5 minutes sends 5 minutes")
	sim.advance(302)
	check(B.ns.Rally.State(B.ns.Rally.Get(short)) == "expired", "and it expires after 5")

	-- an update keeps a call alive
	sim.advance(30)
	local third = A.ns.Rally.Call(Draft(A))
	sim.advance(200)
	check(A.ns.Rally.Call(Draft(A, { note = "still here" })) == third, "calling again while a call is open updates it")
	sim.advance(200)
	check(B.ns.Rally.State(B.ns.Rally.Get(third)) == "open" and B.ns.Rally.Get(third).note == "still here", "the update restarts the clock")

	-- dated ahead, or too old
	local P = B.ns.Protocol
	local now = math.floor(sim.server)
	B:hear("Song Sky", P.Encode("R", { id = P.MakeId("Song Sky", now + 4000, 1), rev = now + 4000, status = "O", created = now + 4000, ttl = 900, map = 1434, x = 0.5, y = 0.5 }))
	check(B.ns.Rally.rejected["dated ahead"] == 1, "a call dated an hour ahead is refused")
	B:hear("Song Sky", P.Encode("R", { id = P.MakeId("Song Sky", now - 9000, 1), rev = now - 9000, status = "O", created = now - 9000, ttl = 900, map = 1434, x = 0.5, y = 0.5 }))
	check(B.ns.Rally.rejected["too old"] == 1, "a call long past its history is refused")
end)

scenario("rally: a reload keeps active calls, and a late login gets them from the caller", function(sim, check)
	local A, B, C = Guild(sim)
	local id = A.ns.Rally.Call(Draft(A, { enemy = { name = "Grukk", class = "ROGUE", level = 42 } }))
	sim.advance(1)
	B.ns.Rally.Respond(id, true)
	sim.advance(2)

	-- the responder reloads
	B:reload()
	sim.advance(0.5)
	local call = B.ns.Rally.Get(id)
	check(call ~= nil and B.ns.Rally.State(call) == "open" and call.enemy == "Grukk", "the call is there after a reload")
	check(B.ns.Rally.AmRiding(call), "and so is the reloader's own answer")
	-- the caller reloads
	A:reload()
	sim.advance(0.5)
	check(A.ns.Rally.Mine() ~= nil and A.ns.Rally.Mine().id == id, "the caller still owns the open call after a reload")
	check(#A.ns.Rally.Riders(A.ns.Rally.Get(id)) == 1, "and still sees who is coming")
	check(A.ns.Rally.Secure(id), "and can still secure it : revisions go on from where they were")
	sim.advance(2)
	check(C.ns.Rally.State(C.ns.Rally.Get(id)) == "secured", "the others take the secure sent after the reload")

	-- a late login : D was not there when the call went out
	sim.advance(30)
	local second = A.ns.Rally.Call(Draft(A))
	sim.advance(1)
	C.ns.Rally.Respond(second, true)
	sim.advance(2)
	local before = #sim.log
	local D = sim.client("Tolen Ash", { guild = GUILD })
	check(D.ns.Rally.Get(second) == nil, "nothing yet at login")
	sim.advance(25)
	local late = D.ns.Rally.Get(second)
	check(late ~= nil and D.ns.Rally.State(late) == "open", "the caller's client repeats the open call to the newcomer")
	check(late and #D.ns.Rally.Riders(late) == 1, "and the rider repeats their answer")
	local alerts = 0
	for _, line in ipairs(D.chat) do if line:find("calls for backup", 1, true) then alerts = alerts + 1 end end
	check(D.ns.Rally.Get(id) == nil, "a call secured before the login is not dug up")

	-- several logins at once do not multiply the answers
	local repeatsBefore = 0
	for index = before + 1, #sim.log do if sim.log[index].text:find("^1%^R%^") then repeatsBefore = repeatsBefore + 1 end end
	check(repeatsBefore == 1, "one repeat of the call for one newcomer", repeatsBefore)
	local mark = #sim.log
	local P = A.ns.Protocol
	for _ = 1, 5 do A:hear("Mira Vale", P.Encode("Q", { scope = "RBC" })) sim.advance(0.3) A:hear("Brann Oakheart", P.Encode("Q", { scope = "RBC" })) end
	sim.advance(10)
	local repeats = 0
	for index = mark + 1, #sim.log do if sim.log[index].from == A and sim.log[index].text:find("^1%^R%^") then repeats = repeats + 1 end end
	check(repeats <= 1, "ten requests in three seconds get one repeat", repeats)
end)

scenario("rally: a character without a guild sends nothing and receives nothing", function(sim, check)
	local A, B = Guild(sim, 2)
	local X = sim.client("Lone Wolf", {})
	local Y = sim.client("Other Guildie", { guild = "Another Guild" })
	sim.advance(40)
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(2)
	check(B.ns.Rally.Get(id) ~= nil, "the guildmate has the call")
	check(X.ns.Rally.Get(id) == nil and #X.ns.Rally.List() == 0, "the character with no guild has nothing")
	check(Y.ns.Rally.Get(id) == nil and #Y.ns.Rally.List() == 0, "the character of another guild has nothing")
	local made, why = X.ns.Rally.Call(Draft(X))
	check(made == nil and why:find("not in a guild"), "without a guild no call can be made", why)
	check(#X.sent == 0, "and nothing was sent", #X.sent)
	-- even handed to it directly on another channel, it is not read
	X:fire("CHAT_MSG_ADDON", "Dawnwatch", sim.log[#sim.log].text, "WHISPER", "Song Sky", "", 0, 0, "", 0)
	B:fire("CHAT_MSG_ADDON", "Dawnwatch", "1^R^junk", "WHISPER", "Song Sky", "", 0, 0, "", 0)
	check(#X.ns.Rally.List() == 0, "a message on another channel is not read")
	check(B.ns.Comms.stats.dropped.channel == 1, "it is counted as dropped : channel")
	-- the group's channel carries sightings and nothing else : a call written there is nobody's call
	local calls = #B.ns.Rally.List()
	B:fire("CHAT_MSG_ADDON", "Dawnwatch", sim.log[#sim.log].text, "PARTY", "Mira Vale", "", 0, 0, "", 0)
	check(#B.ns.Rally.List() == calls and B.ns.Comms.stats.dropped.group == 1, "a call on the group's channel is not taken")
	-- hidden by the game
	B:fire("CHAT_MSG_ADDON", "Dawnwatch", sim.secret("string"), "GUILD", "Song Sky", "", 0, 0, "", 0)
	B:fire("CHAT_MSG_ADDON", "Dawnwatch", "1^Q^R", "GUILD", sim.secret("string"), "", 0, 0, "", 0)
	check(B.ns.Comms.stats.dropped.hidden == 2, "a message whose text or sender the game hides is dropped untouched")
end)

scenario("messaging: one message a second, calls first, and a held queue goes on by itself", function(sim, check)
	local A, B = Guild(sim, 2)
	local Comms = A.ns.Comms
	local start = #A.sent
	for index = 1, 6 do Comms.Send("L", { map = 1434, x = index / 10, y = 0.5 }) end
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(10)
	local gaps, firstCall = true, nil
	for index = start + 1, #A.sent do
		if index > start + 1 and A.sent[index].at - A.sent[index - 1].at < 1.0 then gaps = false end
		if A.sent[index].text:find("^1%^R%^") and not firstCall then firstCall = index - start end
	end
	check(#A.sent - start == 7, "all seven went out", #A.sent - start)
	check(gaps, "never two within a second")
	check(firstCall and firstCall <= 2, "the call jumped the queue", firstCall)

	-- held by the game (once what every book of shared sheets tells after login has gone : 0.19.0 added one)
	sim.advance(45)
	A.lockdown = true
	local held = 0
	A.ns.Listen("COMMS_HELD", function(state) held = held + (state and 1 or 0) end)
	A.ns.Rally.Secure(id)
	sim.advance(8)
	check(B.ns.Rally.State(B.ns.Rally.Get(id)) == "open", "while the game holds messages, the secure has not arrived")
	check(Comms.held == true and held == 1 and Comms.Waiting() == 1, "the queue knows it is held, and waits")
	A.lockdown = false
	sim.advance(4)
	check(B.ns.Rally.State(B.ns.Rally.Get(id)) == "secured", "it goes out by itself when the hold lifts")
	check(Comms.held == false, "and the queue knows")

	-- the send call itself answers "lockdown"
	A.resultLockdown = true
	sim.advance(30)
	local second = A.ns.Rally.Call(Draft(A))
	sim.advance(6)
	-- (since 0.18.0 the hourly activity count may wait in the queue too : the call is one of what waits)
	check(B.ns.Rally.Get(second) == nil and Comms.Waiting() >= 1, "an answer of lockdown from the game keeps the call waiting", Comms.Waiting())
	A.resultLockdown = false
	sim.advance(4)
	check(B.ns.Rally.Get(second) ~= nil, "and it is sent once the game allows")

	-- a flood from one sender
	local P = B.ns.Protocol
	for index = 1, 80 do B:hear("Mira Vale", P.Encode("L", { map = 1434, x = index / 100, y = 0.5 })) end
	check((B.ns.Comms.stats.dropped.flood or 0) >= 40, "a flood from one sender is cut off", B.ns.Comms.stats.dropped.flood)
end)

scenario("names: the realm's spelling of the player's own name is learned, and a call under the wrong one is reissued", function(sim, check)
	-- the client calls the player "Song" ; the realm sends "Song Sky"
	local A = sim.client("Song Sky", { guild = GUILD, unitName = "Song" })
	local B = sim.client("Brann Oakheart", { guild = GUILD })
	check(A.ns.Me() == "Song", "before anything came back, the client's own answer is all there is")
	local id = A.ns.Rally.Call(Draft(A))
	sim.advance(3)
	check(A.ns.Me() == "Song Sky", "the echo of the player's own call teaches the realm's spelling")
	local mine = A.ns.Rally.Mine()
	check(mine ~= nil and mine.owner == "Song Sky" and mine.id ~= id, "the call went out again under the right name")
	check(B.ns.Rally.Get(id) == nil and B.ns.Rally.Get(mine.id) ~= nil, "guildmates have the call under the right name only")
	check(A.ns.Rally.Secure(mine.id), "and the caller can secure it")
	sim.advance(2)
	check(B.ns.Rally.State(B.ns.Rally.Get(mine.id)) == "secured", "which the guild takes")
	A:reload()
	check(A.ns.Me() == "Song Sky", "the spelling is remembered across a reload")
end)


scenario("field paths: guild review, shared points, uniforms and class theme", function(sim, check)
	local A, B, C = Guild(sim)
	for _, client in ipairs({ A, B, C }) do
		local officers = client.ns.Officers
		officers.IsOfficer = function(name) return name == A.ns.Me() end
		officers.Am = function() return officers.IsOfficer(client.ns.Me()) end
	end
	local officer, member = A.ns.Patrols, B.ns.Patrols
	local site = A.ns.Geo.Here()
	local orders = { title = "Crimson farming", kind = "gold", map = site.map, x = site.x, y = site.y,
		target = 12, standing = 20, note = "Farm vendorable loot on the southern route." }
	check(not member.Create(orders), "members cannot publish field assignments")
	local id, reason = officer.Create(orders)
	check(id ~= nil, "an officer can publish a gold patrol", reason)
	sim.advance(65)
	local received = member.Get(id)
	check(received and received.kind == "gold" and received.target == 12, "the goal and kind reach a guildmate")
	check(member.Accept(id), "the guildmate accepts the assignment")
	check(not member.Submit(""), "gold reports require a completion note")
	check(member.Submit("Earned 12 gold from loot on the southern route."), "the guildmate reports their gold farm")
	check(#member.Leaderboard() == 0, "pending reports earn no points")
	sim.advance(65)
	local claim = officer.Claims(true)[1]
	check(claim and not claim.verified, "reported gold is explicitly unverified")
	if claim then
		check(officer.Decide(claim.id, true, "Reviewed"), "an officer approves the report")
		check(not officer.Decide(claim.id, true, "Duplicate"), "approval can only award once")
	end
	sim.advance(65)
	local winner = C.ns.Patrols.Leaderboard()[1]
	check(winner and winner.name == B.ns.Me() and winner.points == 5 and winner.crimson == 5 and winner.dawn == 0 and winner.rank == 1, "a low-level gold assignment awards five points even if an override was supplied")
	for _, tab in ipairs({ "patrols", "leaderboard", "fieldreviews", "uniforms" }) do
		check(A.ns.Hub.Open(tab) ~= false, "opens " .. tab)
	end
	check(A.ns.UniformData.items[5976] ~= nil, "the uniform catalogue includes the guild tabard")
	B.ns.Store.Set("look", "class")
	B:reload()
	check(B.ns.Kit.classTheme == "WARRIOR", "class style persists and uses the character's class")
end)


scenario("patrol presets: independent PvE routes and Overlord reports", function(sim, check)
	local A, B, C = Guild(sim)
	for _, client in ipairs({ A, B, C }) do
		local officers = client.ns.Officers
		officers.IsOfficer = function(name) return name == A.ns.Me() end
		officers.Am = function() return officers.IsOfficer(client.ns.Me()) end
	end
	local routes, patrol, member = A.ns.PatrolPresets, A.ns.Patrols, B.ns.Patrols
	local starterCount = 0
	for _, route in ipairs(routes.list) do
		if route.starter then starterCount = starterCount + 1 end
		check(#route.stops == 3 and route.instructions ~= nil, route.title .. " has three stops and orders")
	end
	check(#routes.list == 15 and starterCount == 5, "five starter and ten Kalimdor PvE presets")
	check(A.env.Overlord == nil, "the publishing client has no Overlord addon")
	local function Publish(key, confirmed)
		local route = routes.byId[key]
		local rally = route.stops[1]
		return patrol.Create({ preset = key, confirmed = confirmed, map = rally.map, x = rally.x, y = rally.y })
	end
	check(not Publish("solarsal", false), "unconfirmed draft cannot be published")
	for _, tier in ipairs({ {1,5}, {19,5}, {20,10}, {29,10}, {30,15}, {39,15}, {40,20}, {49,20},
		{50,25}, {54,25}, {55,30}, {60,30} }) do
		check(patrol.PointsForLevel(tier[1]) == tier[2], "correct reward tier at level " .. tier[1])
	end
	local rally = routes.byId.candles.stops[1]
	local high = patrol.Create({ kind = "gold", title = "High level farm", note = "Farm the ridge.",
		map = rally.map, x = rally.x, y = rally.y, minLevel = 55, standing = 1 })
	check(high and patrol.Get(high).standing == 30, "a high-level custom farm earns thirty points")
	local pvp = patrol.Create({ kind = "pvp", title = "Campaign", map = rally.map, x = rally.x, y = rally.y, standing = 22 })
	check(pvp and patrol.Get(pvp).standing == 22, "PvP campaign points remain officer-configured")
	local crimson, dawn = patrol.PointSplit(patrol.Get(pvp))
	check(crimson == 0 and dawn == 22, "honorable-kill-only campaigns award Dawn Points")
	crimson, dawn = patrol.PointSplit({ kind = "overlord", standing = 25 })
	check(crimson == 0 and dawn == 25, "Overlord-only patrols award Dawn Points")
	check(not patrol.Create({ kind = "pvp", mixed = true, title = "Missing PvE orders", map = rally.map,
		x = rally.x, y = rally.y }), "a custom mixed patrol requires PvE orders")
	local mixed = patrol.Create({ kind = "pvp", mixed = true, title = "Mixed campaign", map = rally.map,
		x = rally.x, y = rally.y, standing = 25, note = "Clear two creature groups before the PvP leg." })
	check(mixed ~= nil, "officers can publish a custom mixed patrol")
	check(not Publish("wyrmbog", false), "other route drafts also need confirmation")
	A:slash("/dw patrols")
	A:click("Start Patrol")
	check(A:button("Starter Patrols  v") ~= nil and A:button("Kalimdor PvE Patrols  v") ~= nil, "Start Patrol separates Starter Patrols from Kalimdor PvE Patrols")
	A:click("Starter Patrols  v")
	A:click("Candles Out")
	check(A:box("patrol-title"):GetText() == "Candles Out", "choosing a route fills the form")
	local function Run(key)
		local id, why = Publish(key, true)
		check(id ~= nil, "publish " .. key, why)
		if not id then return end
		sim.advance(75)
		local campaign = member.Get(id)
		check(campaign and campaign.preset == key and member.Accept(id), "guildmate receives and joins " .. key)
		local stops = member.Stops(campaign)
		check(#stops == 3 and campaign.kind == "pve" and campaign.objectiveId == "", "the route has three PvE stops and no Overlord objective")
		local expectedPoints = ({ candles = 5, solarsal = 20, jaedenar = 20 })[key]
		check(campaign.standing == expectedPoints, key .. " uses the preset tier even with a level one entry floor")
		B.openMapByGame(stops[1].map)
		local first = B.ns.Pins.shown["patrol:" .. id .. ":1"]
		check(first and first.label:sub(1, 1) == "1", "the joined route shows a numbered rally pin")
		if key == "candles" then check(first and first.label == "1/3", "the overlapping rally and regroup stops share a pin") end
		check(not member.Submit("No stop notes yet."), "an incomplete route cannot be submitted")
		for index in ipairs(stops) do
			check(member.SaveStop(index, "Completed stop " .. index .. ", group together."), "records stop " .. index)
		end
		check(member.Submit("Tour complete"), "member submits the route")
		sim.advance(75)
		local claim = patrol.Claims(true)[1]
		check(claim and claim.stopReports[2] == "Completed stop 2, group together.", "creature report reaches the officer")
		if claim then check(patrol.Decide(claim.id, true, "Verified the route."), "officer approves the complete route") end
		sim.advance(75)
	end
	Run("candles")
	local qualifying, starter = C.ns.Patrols.PromotionCredit(B.ns.Me())
	check(qualifying == 0 and starter == 1, "starter is participation but never Dawn Rider credit")
	Run("solarsal")
	Run("solarsal")
	check(C.ns.Patrols.PromotionCredit(B.ns.Me()) == 0, "Kalimdor PvE presets give no Overlord promotion credit")
	Run("jaedenar")
	local leader = C.ns.Patrols.Leaderboard()[1]
	check(leader and leader.points == 65 and leader.crimson == 65 and leader.dawn == 0,
		"all presets award Crimson Points")
	check(member.Get(mixed).mixed and member.Accept(mixed), "custom mixed orders travel to guildmates")
	check(not member.Submit(""), "mixed patrol reports must describe both legs")
	check(member.Submit("Cleared both creature packs and helped scout the PvP objective."), "member submits both legs for review")
	sim.advance(75)
	local mixedClaim = patrol.Claims(true)[1]
	check(mixedClaim and patrol.Decide(mixedClaim.id, true, "Verified both legs"), "officer approves the mixed task")
	sim.advance(75)
	local standings = C.ns.Patrols
	local personal = standings.Standing(B.ns.Me())
	check(personal.points == 90 and personal.crimson == 77 and personal.dawn == 13,
		"the odd mixed reward awards 12 Crimson and 13 Dawn")
	check(standings.Leaderboard("crimson")[1].crimson == 77 and standings.Leaderboard("dawn")[1].dawn == 13,
		"both leaderboard rankings expose their own totals")
	local saved = standings.decisions:Get(mixedClaim.id).fields
	check(saved.crimson == 12 and saved.dawn == 13, "the split is persisted with the approval")
	local encoded = standings.decisions.def.encode(saved)
	local restored = standings.decisions.def.decode(encoded)
	check(restored and restored.crimson == 12 and restored.dawn == 13, "the approval split survives the wire format")
	local older = standings.decisions:Get(mixedClaim.id).fields
	older.crimson, older.dawn = nil, nil
	check(standings.Standing(B.ns.Me()).dawn == 13, "older approvals derive their split from the assignment")
	older.crimson, older.dawn = 12, 13
	B:slash("/dw leaderboard")
	B:click("Total points  v")
	B:click("Dawn Points")
	check(B:button("Dawn Points  v") ~= nil, "members can switch the leaderboard to Dawn Points")
	B:slash("/dw overlordreport")
	check(B:button("Submit Overlord Report") ~= nil, "the standalone report opens from its command")
	check(not member.ReportOverlord("Arathi Highlands", "", "Captured with the guild."), "blank objective is refused")
	check(member.ReportOverlord("Arathi Highlands", "Stone Circle", "Helped capture and hold it with the guild."),
		"a member can report completed Overlord participation without the addon installed")
	check(not member.ReportOverlord("arathi highlands", "stone circle", "Captured with the guild."),
		"case variations cannot create a duplicate pending claim")
	check(member.ReportOverlord("Arathi Highlands", "Farm", "Helped secure the farm after the fight."),
		"another objective can be reported on the same day")
	sim.advance(75)
	check(standings.Standing(B.ns.Me()).dawn == 13, "pending reports do not award points")
	local reports = patrol.Claims(true)
	check(#reports == 2 and reports[1].standalone and reports[2].standalone, "officers receive both standalone reports")
	for _, report in ipairs(reports) do
		check(patrol.Decide(report.id, true, "Verified with the group."), "officer approves the Overlord report")
	end
	sim.advance(75)
	check(not member.ReportOverlord("Arathi Highlands", "Stone Circle", "Captured with the guild."),
		"an approved objective cannot pay twice on the same day")
	personal = standings.Standing(B.ns.Me())
	check(personal.crimson == 77 and personal.dawn == 63, "both approved objectives award 25 Dawn Points apiece")
	local state, message = C.ns.Paths.Check("O", B.ns.Me())
	check(state == "yes" and message == "2 of 2 Overlord objectives approved", "Paths counts distinct approved Overlord objectives")
	local route = routes.byId["hive-relay"]
	local legacy = patrol.Get(high)
	legacy.kind, legacy.preset, legacy.objectiveId, legacy.objectiveName = "overlord", route.id, "old-objective", "Old Objective"
	legacy.rallyMap, legacy.rallyX, legacy.rallyY = route.map, route.stops[1].x, route.stops[1].y
	legacy.created, legacy.expires = A.ns.Now(), A.ns.Now() + 3600
	local oldId = patrol.campaigns:Write(nil, legacy)
	check(oldId and patrol.Get(oldId).retired and not patrol.Get(oldId).active, "previously published Overlord presets are archived")
end)

return scenarios
