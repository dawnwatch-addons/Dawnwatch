-- What the loot pages (0.37.0) need of the client beyond mock_soft.lua and mock_gargul.lua : the game's loot lines in
-- chat (CHAT_MSG_LOOT), worded with the client's own globals, a dungeon to stand in, a boss's death. A stand-in : the
-- wordings are the game's English ones (GlobalStrings' LOOT_ITEM ...), the order of the lines as the game prints them
-- (each choice as it is made, then every roll and who won, then the winner's "receives loot"). (Named to load after
-- mock_gargul.lua, whose GetInstanceInfo it wraps.)
--
--   client.dungeon = "The Deadmines"      the client is inside that dungeon (GetInstanceInfo : "party") ; raidZone a raid
--   client.lootSpam = false               the game's option : no line for each roll, the winner's roll in the "won" line
--   client.env.LOOT_ITEM_SELF = "..."     the client's own wording (another language) ; nil : the client has none
--   sim.lootRoll(clients, item, rolls, winner)   item = { id, "Name", quality } ; rolls = { { "Whole Name", "n"|"g"|"d"|"p",
--                                         roll }, ... } ; winner nil : everyone passed
--   sim.lootGot(clients, name, item, count)   "Name receives loot: [item]." ("You receive loot: ..." on Name's own)
--   sim.bossDies(clients, name)           ENCOUNTER_END, a kill
--   sim.lootLink(item)                    the item's link
local sim = ...

local ENGLISH = {
	LOOT_ITEM = "%s receives loot: %s.", LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d.", LOOT_ITEM_SELF = "You receive loot: %s.",
	LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d.", LOOT_ROLL_WON = "%s won: %s", LOOT_ROLL_YOU_WON = "You won: %s",
	LOOT_ROLL_ALL_PASSED = "Everyone passed on: %s",
	LOOT_ROLL_NEED = "%s has selected Need for: %s", LOOT_ROLL_GREED = "%s has selected Greed for: %s",
	LOOT_ROLL_DISENCHANT = "%s has selected Disenchant for: %s", LOOT_ROLL_NEED_SELF = "You have selected Need for: %s",
	LOOT_ROLL_GREED_SELF = "You have selected Greed for: %s", LOOT_ROLL_DISENCHANT_SELF = "You have selected Disenchant for: %s",
	LOOT_ROLL_PASSED = "%s passed on: %s", LOOT_ROLL_PASSED_SELF = "You passed on: %s",
	LOOT_ROLL_PASSED_AUTO = "%s automatically passed on: %s because he cannot loot that item.",
	LOOT_ROLL_PASSED_SELF_AUTO = "You automatically passed on: %s because you cannot loot that item.",
	LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s", LOOT_ROLL_ROLLED_GREED = "Greed Roll - %d for %s by %s",
	LOOT_ROLL_ROLLED_DE = "Disenchant Roll - %d for %s by %s",
	LOOT_ROLL_WON_NO_SPAM_NEED = "%1$s won: %3$s |cff818181(Need - %2$d)|r", LOOT_ROLL_WON_NO_SPAM_GREED = "%1$s won: %3$s |cff818181(Greed - %2$d)|r",
	LOOT_ROLL_WON_NO_SPAM_DE = "%1$s won: %3$s |cff818181(Disenchant - %2$d)|r",
	LOOT_ROLL_YOU_WON_NO_SPAM_NEED = "You won: %2$s |cff818181(Need - %1$d)|r", LOOT_ROLL_YOU_WON_NO_SPAM_GREED = "You won: %2$s |cff818181(Greed - %1$d)|r",
	LOOT_ROLL_YOU_WON_NO_SPAM_DE = "You won: %2$s |cff818181(Disenchant - %1$d)|r",
	YOU = "You",
}
sim.LOOT_WORDING = ENGLISH

-- string.format with the game's "%2$s" (Lua 5.1's has none)
local function Format(wording, ...)
	local args, count = { ... }, 0
	return (wording:gsub("%%(%d?)%$?([sd])", function(number)
		count = count + 1
		return tostring(args[number ~= "" and tonumber(number) or count])
	end))
end

local COLOUR = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

local function Link(item)
	return "|cff" .. COLOUR[item[3] or 4] .. "|Hitem:" .. item[1] .. "::::::::60:::::|h[" .. item[2] .. "]|h|r"
end
sim.lootLink = Link

local function Say(client, text)
	client:fire("CHAT_MSG_LOOT", text, "", "", "", "", "", 0, 0, "", 0, client.lineID or 0, "", 0)
end

local function Line(client, name, ...)
	local wording = client.env[name]
	if type(wording) ~= "string" then wording = ENGLISH[name] end
	return Format(wording, ...)
end

local CHOSE = { n = { "LOOT_ROLL_NEED", "LOOT_ROLL_NEED_SELF" }, g = { "LOOT_ROLL_GREED", "LOOT_ROLL_GREED_SELF" },
	d = { "LOOT_ROLL_DISENCHANT", "LOOT_ROLL_DISENCHANT_SELF" }, p = { "LOOT_ROLL_PASSED", "LOOT_ROLL_PASSED_SELF" } }
local ROLLED = { n = "LOOT_ROLL_ROLLED_NEED", g = "LOOT_ROLL_ROLLED_GREED", d = "LOOT_ROLL_ROLLED_DE" }
local NO_SPAM = { n = "NEED", g = "GREED", d = "DE" }

function sim.lootRoll(clients, item, rolls, winner)
	sim.items[item[1]] = item[2]
	local link = Link(item)
	local won
	for _, roll in ipairs(rolls) do
		if roll[1] == winner then won = roll end
	end
	for _, client in ipairs(clients) do
		for _, roll in ipairs(rolls) do
			if roll[1] == client.name then Say(client, Line(client, CHOSE[roll[2]][2], link)) else Say(client, Line(client, CHOSE[roll[2]][1], roll[1], link)) end
		end
	end
	for _, client in ipairs(clients) do
		if client.lootSpam ~= false then
			for _, roll in ipairs(rolls) do
				if roll[2] ~= "p" then Say(client, Line(client, ROLLED[roll[2]], roll[3], link, roll[1])) end
			end
		end
		if not winner then
			Say(client, Line(client, "LOOT_ROLL_ALL_PASSED", link))
		elseif client.lootSpam == false then
			if winner == client.name then
				Say(client, Line(client, "LOOT_ROLL_YOU_WON_NO_SPAM_" .. NO_SPAM[won[2]], won[3], link))
			else
				Say(client, Line(client, "LOOT_ROLL_WON_NO_SPAM_" .. NO_SPAM[won[2]], winner, won[3], link))
			end
		elseif winner == client.name then
			Say(client, Line(client, "LOOT_ROLL_YOU_WON", link))
		else
			Say(client, Line(client, "LOOT_ROLL_WON", winner, link))
		end
		if winner then
			if winner == client.name then Say(client, Line(client, "LOOT_ITEM_SELF", link)) else Say(client, Line(client, "LOOT_ITEM", winner, link)) end
		end
	end
end

function sim.lootGot(clients, name, item, count)
	sim.items[item[1]] = item[2]
	local link = Link(item)
	for _, client in ipairs(clients) do
		local many = count and count > 1
		if name == client.name then
			Say(client, many and Line(client, "LOOT_ITEM_SELF_MULTIPLE", link, count) or Line(client, "LOOT_ITEM_SELF", link))
		else
			Say(client, many and Line(client, "LOOT_ITEM_MULTIPLE", name, link, count) or Line(client, "LOOT_ITEM", name, link))
		end
	end
end

function sim.bossDies(clients, name)
	for _, client in ipairs(clients) do client:fire("ENCOUNTER_END", 663, name, 1, 5, 1, {}) end
end

sim.extend(function(client, env)
	local inner = env.GetInstanceInfo
	env.GetInstanceInfo = function()
		if client.dungeon then return client.dungeon, "party", 1, "Normal", 5, 0, false, 36, 5 end
		return inner()
	end
	for name, wording in pairs(ENGLISH) do env[name] = wording end
end)
