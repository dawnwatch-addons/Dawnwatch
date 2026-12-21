-- Pictures for 0.41.0 : My Gear for a level 22 warrior with levelling gear on (a weak chest, an empty head), a pair of
-- leggings in the bags and a quest reward in the log ; then the chest slot picked. Items from Data\Levelling.lua, with
-- invented names.
local J = folk[10]
J.level, J.me.level = 22, 22
local data = J.ns.Compat.BigData("LEVELLING")
local ids = {}
for id in pairs(data.ITEMS) do ids[#ids + 1] = id end
table.sort(ids)
local function Pick(test)
	for _, id in ipairs(ids) do
		local row = data.ITEMS[id]
		if math.floor(row[6] / 1) % 2 == 1 and row[7] ~= 2 and row[5] ~= 4 and test(row) then return id end
	end
end
local words = { "Ridge", "Stone", "Ember", "Dusk", "Iron", "Bramble", "Hollow", "Thorn", "Raven", "Gale" }
local kinds = { HEAD = "Helm", NECK = "Pendant", SHOULDER = "Spaulders", BACK = "Cloak", CHEST = "Hauberk", WRIST = "Bracers", HANDS = "Gauntlets",
	WAIST = "Girdle", LEGS = "Leggings", FEET = "Boots", FINGER = "Band", TRINKET = "Charm", ONEHAND = "Sword", MAINHAND = "Mace", OFFHAND = "Buckler",
	TWOHAND = "Greataxe", RANGED = "Longbow" }
for index, id in ipairs(ids) do
	local row = data.ITEMS[id]
	sim.items[id] = sim.items[id] or (words[index % #words + 1] .. " " .. (kinds[row[1]] or "Piece"))
end
local chest = Pick(function(row) return row[1] == "CHEST" and row[2] <= 6 end)
local legs = Pick(function(row) return row[1] == "LEGS" and row[2] >= 18 and row[2] <= 21 end)
local feet = Pick(function(row) return row[1] == "FEET" and row[2] >= 18 and row[2] <= 21 end)
local axe = Pick(function(row) return row[1] == "TWOHAND" and row[2] >= 14 and row[2] <= 17 end)
local wrist = Pick(function(row) return row[1] == "WRIST" and row[2] >= 15 and row[2] <= 19 end)
local hands = Pick(function(row) return row[1] == "HANDS" and row[2] >= 16 and row[2] <= 20 end)
sim.ilvl = sim.ilvl or {}
sim.ilvl[chest], sim.ilvl[axe], sim.ilvl[wrist], sim.ilvl[hands] = 9, 20, 22, 23
J.equipped = { [5] = chest .. ":0:0:0:0:0:0", [16] = axe .. ":0:0:0:0:0:0", [9] = wrist .. ":0:0:0:0:0:0", [10] = hands .. ":0:0:0:0:0:0" }
J.bagLinks = { [0] = { [2] = legs .. ":0:0:0:0:0:0" } }
J.bags[legs] = 1
J.quests = { { id = 166, title = "The Defias Brotherhood", choices = { feet } } }
J:fire("PLAYER_EQUIPMENT_CHANGED")
sim.advance(2)
J.ns.Hub.Open("mygear")
sim.advance(1)
shot("mygear", J, "DawnwatchHub")
for _, widget in ipairs(J.widgets) do
	local item = rawget(widget, "item")
	if type(item) == "table" and item.key == 5 and item.slotRow and widget._scripts.OnClick then
		widget._scripts.OnClick(widget, "LeftButton")
		break
	end
end
sim.advance(1)
shot("mygear-chest", J, "DawnwatchHub")
J.ns.Hub.Close()
