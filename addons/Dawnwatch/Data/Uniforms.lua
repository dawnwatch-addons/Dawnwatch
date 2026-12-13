-- Crimson Dawn uniform proposals. Item data: https://foreverdb.net (2026-12-12).
-- Appearance IDs and outfit URL format: https://efficient.games/wowf/transmogs/new.
-- An appearance ID is NOT an item ID. Keep both: the game uses item IDs, the web viewer uses appearance IDs.
-- These are cosmetic proposals, not class/rank requirements or claims that an appearance is already unlocked.
local ADDON, ns = ...

local Data = { checked = "2026-12-12", items = {}, sets = {} }
ns.UniformData = Data

local function Item(id, name, slot, appearance, armor, level, binding, source, evidence, extra)
	local item = {
		id = id, name = name, slot = slot, appearance = appearance, armor = armor,
		level = level, binding = binding, source = source, evidence = evidence,
		url = "https://foreverdb.net/item/" .. id,
	}
	for key, value in pairs(extra or {}) do item[key] = value end
	Data.items[id] = item
	return item
end

local CLIENT, SEEN = "Forever client", "Seen in Forever"
local TAILOR = "Ask a tailor to craft it, or check the auction house."

-- Shared accents. A real guild tabard uses the wearer's guild design; the web viewer can show a generic tabard.
Item(5976, "Guild Tabard", 19, 65067, "Tabard", 0, "Unbound",
	"Rebecca Laughlin in Stormwind, Lyesa Steelbrow in Ironforge, or Shalumon in Darnassus. Wear Crimson Dawn's own guild design.", SEEN,
	{ note = "The web preview may show a generic tabard. The actual guild crest comes from the game." })
Item(6796, "Red Swashbuckler's Shirt", 4, 65375, "Shirt", 0, "Unbound", TAILOR, CLIENT)
Item(7056, "Crimson Silk Cloak", 15, 65436, "Back", 31, "BoE", TAILOR, CLIENT)

-- Cloth: a red ceremonial robe with matching crimson silk trim.
Item(7059, "Crimson Silk Shoulders", 3, 65439, "Cloth", 33, "BoE", TAILOR, CLIENT)
Item(7063, "Crimson Silk Robe", 5, 65443, "Cloth", 36, "BoE", TAILOR, CLIENT)
Item(7055, "Crimson Silk Belt", 6, 65435, "Cloth", 30, "BoE", TAILOR, CLIENT)
Item(7062, "Crimson Silk Pantaloons", 7, 65442, "Cloth", 34, "BoE", TAILOR, CLIENT)
Item(7064, "Crimson Silk Gloves", 10, 65444, "Cloth", 37, "BoE", TAILOR, CLIENT)
Item(2583, "Woolen Boots", 8, 63985, "Cloth", 14, "BoE", TAILOR, CLIENT)

-- Leather: dark scouting leathers, red shirt/cape, and the guild's own colors.
Item(4252, "Dark Leather Shoulders", 3, 64653, "Leather", 23, "BoE",
	"Ask a leatherworker to craft them, or check the auction house.", CLIENT)
Item(10399, "Blackened Defias Armor", 5, 66389, "Leather", 17, "BoP",
	"Edwin VanCleef in the Deadmines.", SEEN)
Item(10400, "Blackened Defias Leggings", 7, 66390, "Leather", 14, "BoP",
	"Defias Overseers and Defias Taskmasters in the Deadmines.", SEEN)
Item(10401, "Blackened Defias Gloves", 10, 65490, "Leather", 14, "BoE",
	"Defias Overseers and Defias Taskmasters in the Deadmines; also tradable.", SEEN)
Item(10402, "Blackened Defias Boots", 8, 66391, "Leather", 15, "BoP",
	"Defias Strip Miners in the Deadmines.", SEEN)
Item(10403, "Blackened Defias Belt", 6, 65069, "Leather", 17, "BoP",
	"Captain Greenskin in the Deadmines.", SEEN)
Item(7997, "Red Defias Mask", 1, 65685, "Leather", 0, "BoP",
	"Defias Trappers, Smugglers, Looters and Pillagers; other Defias sources also recorded.", SEEN,
	{ class = "ROGUE", optional = true, note = "Optional, Rogue only. Omitted from other classes' set previews and outfit links." })

-- Mail: the Scarlet Crusade's recognizable chain set, with Herod's helm and shoulder.
Item(7719, "Raging Berserker's Helm", 1, 65624, "Mail", 37, "BoP",
	"Herod in Scarlet Monastery.", SEEN)
Item(7718, "Herod's Shoulder", 3, 65623, "Mail", 37, "BoP",
	"Herod in Scarlet Monastery.", SEEN)
Item(10328, "Scarlet Chestpiece", 5, 66355, "Mail", 34, "BoE",
	"Scarlet Champions in Scarlet Monastery; also tradable.", SEEN)
Item(10329, "Scarlet Belt", 6, 66356, "Mail", 32, "BoE",
	"Scarlet Myrmidons and Scarlet Defenders in Scarlet Monastery; also tradable.", SEEN)
Item(10330, "Scarlet Leggings", 7, 64854, "Mail", 39, "BoP",
	"Scarlet Commander Mograine in Scarlet Monastery. The Herod listing is still Classic fallback data.", SEEN)
Item(10331, "Scarlet Gauntlets", 10, 66357, "Mail", 33, "BoE",
	"Scarlet Centurions in Scarlet Monastery; also tradable.", SEEN)
Item(10332, "Scarlet Boots", 8, 66358, "Mail", 30, "BoE",
	"Scarlet Defenders in Scarlet Monastery; also tradable.", SEEN)
Item(10333, "Scarlet Wristguards", 9, 66359, "Mail", 31, "BoE",
	"Scarlet Protectors and Scarlet Guardsmen in Scarlet Monastery; also tradable.", SEEN)

-- Plate: a warm red/brown metal ensemble. Most recorded drops below have been seen in Forever.
-- Chestpiece existence/market availability is confirmed; its farming locations are explicitly not confirmed.
Item(14948, "Bloodforged Chestpiece", 5, 67445, "Plate", 46, "BoE",
	"Trade or auction house (observed in Forever). Farming locations are unconfirmed; world-drop and Princess Theradras listings are Classic fallback.",
	"Forever market; farming unconfirmed", { fallback = true })
Item(14949, "Bloodforged Gauntlets", 10, 67446, "Plate", 42, "BoE",
	"Recorded drops include Sandfury Blood Drinkers and Sandfury Witch Doctors; also tradable.", SEEN)
Item(14950, "Bloodforged Belt", 6, 67447, "Plate", 41, "BoE",
	"Recorded drops include Deeprot Tanglers and Sandfury Blood Drinkers; also tradable.", SEEN)
Item(14951, "Bloodforged Sabatons", 8, 67448, "Plate", 42, "BoE",
	"Recorded drops include Deep Striders and Surf Gliders; also tradable.", SEEN)
Item(14952, "Bloodforged Helmet", 1, 66385, "Plate", 45, "BoE",
	"Recorded drops include Bloodpetal Lashers, Gorishi Wasps and Landslide; also tradable.", SEEN)
Item(14953, "Bloodforged Legplates", 7, 67449, "Plate", 44, "BoE",
	"Recorded drops include Noxxion and Centipaar Wasps; also tradable.", SEEN)
Item(14955, "Bloodforged Shoulder Pads", 3, 67450, "Plate", 42, "BoE",
	"Recorded drops include Sandfury Witch Doctors and Deeprot Stompers; also tradable.", SEEN)
Item(14956, "Bloodforged Bindings", 9, 67451, "Plate", 40, "BoE",
	"Recorded drops include Constrictor Vines and Zukk'ash Stingers; also tradable.", SEEN)

Data.sets = {
	{
		key = "cloth", title = "Crimson Dawn Vestments", armor = "Cloth", level = 37,
		text = "Crimson silk robes for a Scarlet-inspired ceremonial look. Wear the guild tabard; leave the head uncovered.",
		items = { 7059, 7056, 7063, 5976, 7064, 7055, 7062, 2583 },
	},
	{
		key = "leather", title = "Crimson Dawn Scout", armor = "Leather", level = 31,
		text = "Dark scouting leathers with a red shirt and cape. Core armor needs level 23; the cape needs 31. The optional mask is Rogue-only.",
		items = { 7997, 4252, 7056, 10399, 6796, 5976, 10401, 10403, 10400, 10402 },
	},
	{
		key = "mail", title = "Scarlet Vanguard", armor = "Mail", level = 39,
		text = "Scarlet chain, Herod's shoulder and a red cape. This is mail: a plate wearer needs the plate outfit for a plate transmog.",
		items = { 7719, 7718, 7056, 10328, 5976, 10333, 10331, 10329, 10330, 10332 },
	},
	{
		key = "plate", title = "Bloodforged Vanguard", armor = "Plate", level = 46,
		text = "Red-brown plate, crimson cape and guild colors. The chest can be traded; its farming locations still need Forever confirmation.",
		items = { 14952, 14955, 7056, 14948, 5976, 14956, 14949, 14950, 14953, 14951 },
	},
}

Data.rules = "Cosmetic proposals: use unlocked appearances on the same armor type. Previewing never equips items or buys a transmog. The guild tabard may look generic in the web viewer."
Data.credit = "Item data: ForeverDB (https://foreverdb.net). Outfit viewer: Efficient Games (https://efficient.games). Checked " .. Data.checked .. "."
