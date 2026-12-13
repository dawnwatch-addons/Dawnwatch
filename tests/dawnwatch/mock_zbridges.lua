-- Stand-ins for three other addons, as far as Dawnwatch touches them. They answer the way those addons' own
-- files say they do (OpenMap's API.lua ; the saved data of TrueSpy 1.5.7 and KinFolk 0.18.21), not the way the
-- addons themselves would. (Named to load last.)
--
--   sim.addons["First Last"] = {
--     openmap = { stitched = true, art = 3000, rects = { [uiMapID] = { u0, v0, u1, v1 } }, broken = true },
--     truespy = { kos = { [name] = { reason, added } }, history = { [name] = { wins, losses } }, noCommand = true },
--     kinfolk = { guild = "Guild Name", crafters = { [key] = { name, professions = { [prof] = { skill, recipes = {...} } } } } },
--       with community = true : KinFolk 0.18.30's layout (KinFolkDB.community), which also holds
--       bankLayout = { at, by, tabs = { [n] = { tab, name, slots = { [slot] = { l = link, c = count } } } } },
--       bankStock = { at, by, items = { [name] = { id, c } } }, bankRequests = { [id] = { id, by, item, itemID, amount, reason, state, at } }
--       and (0.34.0, KinFolk 0.18.36's layout as seen in the user's guild's data) the officers' records in `guilds` :
--       members = { [lower-case name] = { name, joined, joinSource, firstSeen, ranks = { { from, to, at, kind } },
--       contacted = { by, at } } }, tasks = { [id] = { id, auto = "follow", link = { k, key, n }, done = { at, by, missed } } } ;
--       and in `community` the path's ticks : pathAuto = { [key] = { [step] = { at, s } } }, pathSet = { [key] = { [step] = { o, at, by } } }
--   }
-- Set it before the client is made, or change it and reload the client.
--   what the stand-ins note : openmap.glided = { u, v }, openmap.toggle (the menu switch Dawnwatch added),
--   openmap.callbacks[event] (call it as fn(event, ...)), truespy.opened (times its window was asked for)
local sim = ...

sim.addons = {}
local REALM = "Azeroth Forever"

sim.extend(function(client, env)
	env.GetRealmName = env.GetRealmName or function() return REALM end
	local has = sim.addons[client.name]
	if not has then return end

	local om = has.openmap
	if om then
		om.callbacks = {}
		local function Rect(map) return type(map) == "number" and om.rects and om.rects[map] or nil end
		env.OpenMapAPI = {
			major = 1, version = 4,
			IsStitched = function() return om.stitched == true and client.worldMap:IsShown() end,
			WorldFromMap = function(map, x, y)
				if om.broken then error("OpenMap is having a bad day") end
				local rect = Rect(map)
				if not rect or type(x) ~= "number" or type(y) ~= "number" then return end
				return rect[1] + x * (rect[3] - rect[1]), rect[2] + y * (rect[4] - rect[2])
			end,
			MapFromWorld = function(map, u, v)
				local rect = Rect(map)
				if not rect or type(u) ~= "number" or type(v) ~= "number" then return end
				return (u - rect[1]) / (rect[3] - rect[1]), (v - rect[2]) / (rect[4] - rect[2])
			end,
			ArtTopLevel = function() return om.art end,
			ShowWorld = function(u, v)
				if not (om.stitched and client.worldMap:IsShown()) then return false end
				om.glided = { u, v }
				return true
			end,
			RegisterCallback = function(owner, event, fn)
				assert(type(owner) == "string" and type(event) == "string" and type(fn) == "function", "RegisterCallback(owner, event, fn)")
				om.callbacks[event] = fn
			end,
			RegisterMenuToggle = function(owner, spec)
				assert(type(owner) == "string" and type(spec) == "table" and type(spec.id) == "string" and type(spec.label) == "string"
					and type(spec.get) == "function" and type(spec.set) == "function", "RegisterMenuToggle(owner, { id, label, get, set })")
				om.toggle = spec
			end,
		}
	end

	local spy = has.truespy
	if spy then
		env.TrueSpyDB = spy.malformed and { realms = "not a table" } or { enabled = true, realms = { [REALM] = { kos = spy.kos or {}, history = spy.history or {}, deaths = {}, ignore = spy.ignore or {} } } }
		if not spy.noCommand then
			env.SlashCmdList["TRUESPY"] = function(text)
				spy.opened = (spy.opened or 0) + 1
				spy.said = text
			end
		end
	end

	local kin = has.kinfolk
	if kin then
		local key = (kin.guild or client.guild or "?") .. "@" .. REALM
		if kin.malformed then
			env.KinFolkDB = { guilds = 5 }
		elseif kin.community then
			-- KinFolk 0.18.30 : what guildmates told it is in `community` ; `guilds` holds the guild's setup only
			env.KinFolkDB = { schemaVersion = 9, guilds = { [key] = { setup = {}, members = kin.members, tasks = kin.tasks } }, community = { [key] = {
				crafters = kin.crafters or {}, bankLayout = kin.bankLayout, bankStock = kin.bankStock, bankRequests = kin.bankRequests or {},
				pathAuto = kin.pathAuto, pathSet = kin.pathSet,
			} } }
		else
			env.KinFolkDB = { schemaVersion = 9, guilds = { [key] = { setup = {}, crafters = kin.crafters or {} } } }
		end
	end
end)
