-- Dawnwatch: wishlists (0.18.0). Each character keeps up to ten items it wants most from raids, in order. The list
-- is told to the guild (like gear : by the character itself, when it logs in, when it changes, and when someone
-- new says hello), and the loot master sees at a drop whose list holds it and how high.
local ADDON, ns = ...

local U, P, Comms, Compat, Store = ns.Util, ns.Protocol, ns.Comms, ns.Compat, ns.Store

local Wishlist = ns.Part("Wishlist")

Wishlist.MAX = 10
local lists = {}          -- the guild's : name -> { items = { id, ... }, at }
local planned = false

P.Define("WL", { { "items", P.Body(120) } })

local function Own()
	local own = Store.CharPart("wishlist")
	if type(own.items) ~= "table" then own.items = {} end
	return own.items
end

function Wishlist.Mine()
	return Own()
end

local function Tell()
	planned = false
	if not ns.Guild() then return end
	local out = {}
	for index, id in ipairs(Own()) do out[index] = U.Base36(id) end
	-- never marked unique : two empty lists read the same, and a guildmate's would be taken for the player's echo
	Comms.Send("WL", { items = table.concat(out, ",") }, { prio = 3, key = "WL" })
end

function Wishlist.TellSoon(delay)
	if planned then return end
	planned = true
	ns.After(delay or 5, Tell)
end

Comms.On("WL", function(data, sender)
	local items = {}
	for _, word in ipairs(U.Split(data.items or "", ",")) do
		local id = U.FromBase36(word)
		if word ~= "" and (not id or id < 1 or id > 99999999) then return end
		if id and #items < Wishlist.MAX then items[#items + 1] = id end
	end
	lists[sender] = { items = items, at = ns.Now() }
	ns.Fire("WISHLIST_CHANGED", sender)
end)

------------------------------------------------------------------------------------------------------------
-- The player's own list

function Wishlist.Add(item)
	local id = tonumber(item) or Compat.ItemId(item)
	if not id or id < 1 then return false, "That is not an item: shift-click one into the box, or type its whole name." end
	local own = Own()
	for _, have in ipairs(own) do
		if have == id then return false, "It is on your list already." end
	end
	if #own >= Wishlist.MAX then return false, "Your list holds " .. Wishlist.MAX .. " items. Take one off first." end
	own[#own + 1] = id
	ns.Fire("WISHLIST_CHANGED", ns.Me())
	Wishlist.TellSoon(2)
	return true
end

function Wishlist.Remove(id)
	local own = Own()
	for index = #own, 1, -1 do
		if own[index] == id then table.remove(own, index) end
	end
	ns.Fire("WISHLIST_CHANGED", ns.Me())
	Wishlist.TellSoon(2)
end

-- Move an item up (-1) or down (+1).
function Wishlist.Move(id, step)
	local own = Own()
	for index, have in ipairs(own) do
		if have == id then
			local to = index + step
			if to >= 1 and to <= #own then
				own[index], own[to] = own[to], own[index]
				ns.Fire("WISHLIST_CHANGED", ns.Me())
				Wishlist.TellSoon(2)
			end
			return
		end
	end
end

function Wishlist.Has(id)
	for index, have in ipairs(Own()) do
		if have == id then return index end
	end
	return nil
end

------------------------------------------------------------------------------------------------------------
-- The guild's

-- Whose list holds the item, and where : { { name, place }, ... } best place first. The player's own counts.
function Wishlist.Wanting(id)
	local out = {}
	local function Look(name, items)
		for index, have in ipairs(items) do
			if have == id then out[#out + 1] = { name = name, place = index } end
		end
	end
	for name, entry in pairs(lists) do
		if name ~= ns.Me() then Look(name, entry.items) end
	end
	if ns.Me() then Look(ns.Me(), Own()) end
	table.sort(out, function(a, b)
		if a.place ~= b.place then return a.place < b.place end
		return a.name < b.name
	end)
	return out
end

function Wishlist.Of(name)
	if name == ns.Me() then return Own() end
	return lists[name] and lists[name].items or {}
end

function Wishlist.Describe()
	return #Own() .. " items on your wishlist; " .. U.Count(lists) .. " guildmates' lists known"
end

local function Bind()
	local guild = Store.Guild()
	if not guild then
		lists = {}
		return
	end
	if type(guild.wishlists) ~= "table" then guild.wishlists = {} end
	lists = guild.wishlists
	for name, entry in pairs(lists) do
		if type(name) ~= "string" or type(entry) ~= "table" or type(entry.items) ~= "table" then lists[name] = nil end
	end
end

function Wishlist.Ready()
	Bind()
	ns.Listen("GUILD_CHANGED", Bind)
	ns.Listen("HELLO_SENT", function() Wishlist.TellSoon(5) end)
	Wishlist.TellSoon(8)
end
