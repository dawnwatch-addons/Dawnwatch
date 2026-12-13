local _, ns = ...
local presets = {
    { "candles", "Candles Out", 1429, "Elwynn Forest", 7, 10, "Goldshire", 42, 65, "Fargodeep Mine entrance", 39, 82, "Goldshire", 42, 65,
      "Clear three kobolds near the entrance. Let a recruit lead the return.", true },
    { "snowblind", "Snowblind Scout", 1426, "Dun Morogh", 8, 12, "Kharanos", 47, 52, "Frostmane Hold approach", 24, 51, "Outside Frostmane Hold", 26, 50,
      "Defeat three Frostmane trolls. Rotate the recruit scout each run.", true },
    { "pumpkin", "Pumpkin Watch", 1436, "Westfall", 10, 14, "Sentinel Hill", 56, 47, "Furlbrow's Pumpkin Farm", 53, 21, "Sentinel Hill", 56, 47,
      "Escort a supply runner, defeat one Defias group and one Harvest Watcher, and escort the runner back.", true },
    { "everstill", "The Everstill Detour", 1433, "Redridge Mountains", 16, 20, "Lakeshire", 29, 44, "North trail or lakeshore", 31, 36, "Lakeshire bridge", 31, 48,
      "The leader chooses a gnoll group north of town or murlocs along the shore. Record which leg you completed.", true },
    { "reeds", "Something in the Reeds", 1437, "Wetlands", 20, 24, "Menethil Harbor", 10, 60, "Bluegill camp", 18, 40, "Menethil Harbor", 10, 60,
      "Clear a small Bluegill murloc group. Send a scout ahead while the group escorts the newest recruit back.", true },
    { "solarsal", "The Solarsal Landing", 1444, "Feralas", 43, 49, "Feathermoon Stronghold", 31, 43, "Hatecrest shore", 27, 54, "Solarsal gazebo", 26, 52,
      "Clear a designated Hatecrest naga pack. The leader chooses the shoreline or the direct route through the ruins." },
    { "jaedenar", "The Last Light in Jaedenar", 1448, "Felwood", 48, 54, "Emerald Sanctuary", 51, 82, "Jaedenar entrance", 38, 59, "Outside Jaedenar", 40, 60,
      "Clear the entrance, then have the rear guard lead the extraction. Check that everyone reaches regroup." },
    { "centaur", "The Centaur Gauntlet", 1443, "Desolace", 35, 41, "Nijel's Point", 65, 10, "Valley of Spears", 33, 53, "Maraudon approach", 30, 61,
      "Clear two designated centaur groups while escorting a guildmate acting as courier." },
    { "broken-tide", "Broken Tide", 1447, "Azshara", 48, 55, "Talrendis Point", 12, 78, "Ruins of Eldarath", 37, 54, "Uphill from Eldarath", 35, 49,
      "Defeat a Spitelash patrol. The leader chooses a ridge approach or a beach approach." },
    { "giant", "Giant at the Crossing", 1452, "Winterspring", 57, 60, "Everlook", 61, 38, "Frostwhisper Gorge", 60, 73, "Gorge overlook", 61, 68,
      "Defeat one designated giant. Assign a scout, someone to handle extra creatures, and a retreat watcher." },
    { "hive-relay", "Hive Relay", 1451, "Silithus", 57, 60, "Cenarion Hold", 52, 38, "Hive'Regal entrance", 58, 77, "Outside Hive'Regal", 57, 74,
      "Clear the entrance pack, then rotate a scout into the hive while the group secures the exit. Regroup after the scout returns." },
    { "wyrmbog", "Wyrmbog Watch", 1445, "Dustwallow Marsh", 40, 46, "Theramore", 67, 50, "Wyrmbog outside Onyxia's Lair", 53, 76, "Wyrmbog regroup", 54, 73,
      "Defeat two designated dragonkin outside the lair. Regroup outside the approach." },
    { "chasm", "Into the Chasm", 1446, "Tanaris", 45, 50, "Gadgetzan", 52, 28, "Gaping Chasm hive", 55, 70, "Gaping Chasm entrance", 55, 67,
      "Clear a designated silithid pack in the hive and regroup at the entrance." },
    { "salt-flats", "Salt Flats Sweep", 1441, "Thousand Needles", 30, 36, "Mirage Raceway", 78, 77, "Shimmering Flats basilisk sweep", 82, 67, "Raceway regroup", 78, 77,
      "Clear designated basilisks. Cross the exposed flats together and regroup at the raceway." },
    { "crater", "Crater Detour", 1449, "Un'Goro Crater", 50, 56, "Marshal's Refuge", 45, 8, "Fire Plume Ridge or creature detour", 49, 45, "North of Fire Plume Ridge", 49, 37,
      "Defeat three fire elementals near the ridge. Choose the approach together and regroup at the north trail." },
}

-- Kill goals match readable NPC names or known creature IDs. The route notes
-- still describe rally, escort and regroup guidance for the group.
local combat = {
    candles = {{3, "Kobolds", {"kobold"}, {[40]=true, [476]=true}}},
    snowblind = {{3, "Frostmane trolls", {"frostmane"}}},
    pumpkin = {{2, "Defias", {"defias"}}, {1, "Harvest Watcher", {"harvest watcher"}}},
    everstill = {{3, "Gnolls or murlocs", {"gnoll", "murloc", "redridge", "shadowhide"}}},
    reeds = {{3, "Bluegill murlocs", {"bluegill"}}},
    solarsal = {{3, "Hatecrest naga", {"hatecrest"}}},
    jaedenar = {{3, "Jaedenar defenders", {"jaedenar"}}},
    centaur = {{6, "Centaur", {"magram", "gelkis", "kolkar", "maraudine", "centaur"}}},
    ["broken-tide"] = {{3, "Spitelash naga", {"spitelash"}}},
    giant = {{1, "Frostwhisper giant", {"frostwhisper", "frostmaul"}}},
    ["hive-relay"] = {{3, "Hive'Regal silithid", {"hive'regal", "silithid"}}},
    wyrmbog = {{2, "Wyrmbog dragonkin", {"wyrmkin", "wyrmcaller", "dragonspawn", "firemane"}}},
    chasm = {{3, "Gaping Chasm silithid", {"silithid", "centipaar"}}},
    ["salt-flats"] = {{3, "Saltstone basilisks", {"saltstone", "basilisk"}}},
    crater = {{3, "Fire Plume Ridge elementals", {"scorching elemental", "living blaze", "fire elemental"}}},
}

-- These coordinates are proposals. Publishing requires the officer to confirm them in Forever.
local list, byId = {}, {}
for i, row in ipairs(presets) do
    local route = { id = row[1], title = row[2], map = row[3], zone = row[4], minLevel = row[5], maxLevel = row[6],
        starter = row[17] == true, instructions = row[16], combat = combat[row[1]], stops = {} }
    for index = 1, 3 do
        local offset = 7 + (index - 1) * 3
        route.stops[index] = { title = row[offset], map = route.map, x = row[offset + 1] / 100, y = row[offset + 2] / 100 }
    end
    list[i], byId[route.id] = route, route
end
ns.PatrolPresets = { list = list, byId = byId }
