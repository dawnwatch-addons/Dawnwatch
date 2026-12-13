-- Local uniform catalogue and copyable links. No saved data, communications, equipment changes or purchases.
local ADDON, ns = ...
local Data = ns.UniformData
local Uniforms = {}
ns.Uniforms = Uniforms

local WEB_SLOTS = {
	{ 1, "head" }, { 3, "shoulder" }, { 15, "back" }, { 5, "chest" }, { 4, "shirt" }, { 19, "tabard" },
	{ 9, "wrist" }, { 10, "hands" }, { 6, "waist" }, { 7, "legs" }, { 8, "feet" },
}
local SLOT_NAMES = { [1] = "Head", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [4] = "Shirt",
	[19] = "Tabard", [9] = "Wrist", [10] = "Hands", [6] = "Waist", [7] = "Legs", [8] = "Feet" }
local ARMOR = { MAGE = "cloth", PRIEST = "cloth", WARLOCK = "cloth", ROGUE = "leather", DRUID = "leather",
	HUNTER = "mail", SHAMAN = "mail", PALADIN = "plate", WARRIOR = "plate" }

function Uniforms.List() return Data.sets end
function Uniforms.Get(key)
	for _, set in ipairs(Data.sets) do if set.key == key then return set end end
end
function Uniforms.Default(class) return ARMOR[class] or "cloth" end
function Uniforms.Item(id) return Data.items[tonumber(id)] end
function Uniforms.Slot(slot) return SLOT_NAMES[slot] or "Item" end

function Uniforms.Items(key)
	local set, items = Uniforms.Get(key), {}
	if not set then return items end
	for _, id in ipairs(set.items) do if Data.items[id] then items[#items + 1] = Data.items[id] end end
	return items
end

function Uniforms.InPreview(item, class)
	return item ~= nil and (not item.class or item.class == class)
end

function Uniforms.ModelItems(key, class)
	local items = {}
	for _, item in ipairs(Uniforms.Items(key)) do
		if Uniforms.InPreview(item, class) then items[item.slot] = item.id end
	end
	return items
end

function Uniforms.ItemLink(id)
	local item = Uniforms.Item(id)
	if not item then return nil end
	if ns.Kit and type(ns.Kit.ItemLink) == "function" then return ns.Kit.ItemLink(item.id, item.name) end
	return "|Hitem:" .. item.id .. "|h[" .. item.name .. "]|h"
end

function Uniforms.ItemURL(id)
	local item = Uniforms.Item(id)
	return item and item.url or nil
end

-- Verified against Efficient Games' own wowfOutfit.href implementation. These query values are appearance IDs.
-- The viewer lets the recipient choose race/sex without needing a login. It may display a generic guild tabard.
function Uniforms.DressingURL(key, class)
	local set = Uniforms.Get(key)
	if not set then return nil end
	local appearances = {}
	for _, item in ipairs(Uniforms.Items(key)) do
		if Uniforms.InPreview(item, class) then appearances[item.slot] = item.appearance end
	end
	local query = { "armor=" .. set.key }
	for _, slot in ipairs(WEB_SLOTS) do
		local id = appearances[slot[1]]
		if id then query[#query + 1] = slot[2] .. "=" .. id end
	end
	return "https://efficient.games/wowf/transmogs/new?" .. table.concat(query, "&")
end

function Uniforms.ItemInfo(item)
	if not item then return "" end
	local level = item.level > 0 and ("Level " .. item.level) or "No listed level requirement"
	return Uniforms.Slot(item.slot) .. " / " .. item.armor .. " / " .. level .. " / " .. item.binding
		.. (item.class and " / Rogue only (optional)" or "")
end

function Uniforms.Export(key, class)
	local set = Uniforms.Get(key)
	if not set then return nil end
	local lines = {
		"Crimson Dawn Uniform: " .. set.title .. " (" .. set.armor .. ")",
		set.text, "", "Dress-up link:", Uniforms.DressingURL(key, class), "",
		Data.rules, "", "Items and acquisition:",
	}
	for _, item in ipairs(Uniforms.Items(key)) do
		lines[#lines + 1] = Uniforms.Slot(item.slot) .. ": " .. item.name .. " [item " .. item.id .. "]"
		lines[#lines + 1] = "  " .. Uniforms.ItemInfo(item)
		lines[#lines + 1] = "  " .. item.source .. " [" .. item.evidence .. "]"
		if item.note then lines[#lines + 1] = "  " .. item.note end
		lines[#lines + 1] = "  " .. item.url
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = Data.credit
	return table.concat(lines, "\n")
end
