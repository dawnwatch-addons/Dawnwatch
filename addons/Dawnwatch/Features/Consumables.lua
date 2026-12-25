-- Dawnwatch: consumables (0.45.0). For a spec and a race, every kind of consumable a character can use (flask, an elixir
-- per stat, food, weapon oil or stone, potions...) with its items best first. The data : Dawnwatch_Data\Consumables.lua,
-- written by tools\dawnwatch_consumables.py, which says how the order is made. The spec and race shown are the Gear
-- Guide's (Features\Guide.lua), so both pages speak of the same character. Nothing here is told to the guild. The page is
-- UI\ConsumablesTab.lua.
local ADDON, ns = ...

local Compat = ns.Compat
local Guide = ns.Guide

local Consumables = ns.Part("Consumables")

local data
local function Data()
	data = data or Compat.BigData("CONSUMABLES") or {}
	return data
end

-- Is the data there ? (Asking loads it.) An older Dawnwatch_Data has none.
function Consumables.Loaded() return Data().SPECS ~= nil and Guide.Loaded() end

function Consumables.Made() return Data().MADE or "?", Data().BUILD or "?" end

-- The kinds in the page's order : { { key, group, label, about }, ... }.
function Consumables.Kinds() return Data().SLOTS or {} end

-- What an item gives, where it comes from, whether nothing confirms yet that the game has it.
function Consumables.Item(id)
	local entry = Data().ITEMS and Data().ITEMS[id]
	if not entry then return nil end
	return { id = id, gives = entry[1], source = entry[2], unsure = entry[3] == 1 }
end

-- Method.gg's guide for the spec : "pick" (its first choice), "named", or nil ; and when the guide was last updated.
function Consumables.Mark(key, id)
	local spec = Data().SPECS and Data().SPECS[key]
	if not spec then return nil end
	return spec.picks[id] and "pick" or (spec.named[id] and "named" or nil)
end

function Consumables.MethodDate(key)
	local spec = Data().SPECS and Data().SPECS[key]
	return spec and spec.method ~= "" and spec.method or nil
end

local function Rows(text)
	local rows = {}
	for part in tostring(text or ""):gmatch("[^,]+") do
		local id, score = part:match("^(%d+):?(%d*)$")
		if id then rows[#rows + 1] = { id = tonumber(id), score = tonumber(score) } end
	end
	return rows
end

-- The kinds a spec has, for a race : { { key, group, label, about, rows = { { id, score }, ... } }, ... }, each kind's
-- items best first. `score` : 100 is the best there ; nil where the order is a written one. The elixir kind whose
-- critical strike counts comes second : crit from two elixirs does not add up.
function Consumables.For(key, race)
	local spec = Data().SPECS and Data().SPECS[key]
	if not spec then return {}, nil end
	local own = spec.races[race or 0] or {}
	local out = {}
	for _, kind in ipairs(Consumables.Kinds()) do
		local rows = Rows(own[kind.key] or spec.slots[kind.key])
		if #rows > 0 then
			out[#out + 1] = { key = kind.key, group = kind.group, label = kind.label, about = kind.about, rows = rows }
		end
	end
	return out, own.crit or spec.crit
end

function Consumables.Describe()
	if not Consumables.Loaded() then return "Consumables: no data (Dawnwatch_Data is missing, turned off or older)" end
	local count = 0
	for _ in pairs(Data().ITEMS) do count = count + 1 end
	local key = Guide.Chosen()
	return "Consumables: " .. count .. " items, " .. #Consumables.Kinds() .. " kinds (data of " .. Consumables.Made() .. "); shown: "
		.. #(Consumables.For(key, Guide.Race(key))) .. " kinds for " .. tostring(key)
end
