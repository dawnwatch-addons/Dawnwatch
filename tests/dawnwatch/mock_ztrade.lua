-- The trade window between two players, as Features\Trades.lua reads it. A stand-in : the events are the ones the
-- client's TradeInfoDocumentation.lua lists ; that the game empties the window and closes it before it says "Trade
-- complete" is the harder of the two orders, not one seen in game.
--
--   sim.openTrade(a, b)          a trade window between two clients (b may be { name = "Whole Name" }, who runs nothing)
--   sim.offer(a, items)          what a puts in it (item = { id, "Name", quality }) ; both accepts are taken back
--   sim.accept(a)                a clicks Trade ; when both did, the trade is done
--   sim.closeTrade(a)            the window closes without a trade
local sim = ...

local function Both(a, action)
	local b = a.trade.with
	action(a, b)
	action(b, a)
end

local function Fire(client, ...)
	if client.fire then client:fire(...) end
end

function sim.openTrade(a, b)
	a.trade, b.trade = { with = b, items = {} }, { with = a, items = {} }
	Both(a, function(client) Fire(client, "TRADE_SHOW") end)
end

local function TellAccepts(a)
	Both(a, function(client, other) Fire(client, "TRADE_ACCEPT_UPDATE", client.trade.ok and 1 or 0, other.trade.ok and 1 or 0) end)
end

function sim.offer(a, items)
	for _, item in ipairs(items) do sim.items[item[1]] = item[2] end
	a.trade.items = items
	Both(a, function(client) client.trade.ok = false end)
	TellAccepts(a)
end

function sim.closeTrade(a)
	local b = a.trade.with
	a.trade, b.trade = nil, nil
	Fire(a, "TRADE_CLOSED")
	Fire(b, "TRADE_CLOSED")
end

function sim.accept(a)
	local b = a.trade.with
	a.trade.ok = true
	TellAccepts(a)
	if not b.trade.ok then return end
	a.trade.items, b.trade.items = {}, {}
	TellAccepts(a)
	sim.closeTrade(a)
	for _, client in ipairs({ a, b }) do
		if client.fire then client:fire("UI_INFO_MESSAGE", 230, client.env.ERR_TRADE_COMPLETE) end
	end
end

sim.extend(function(client, env)
	env.ERR_TRADE_COMPLETE = "Trade complete."
	local inner = env.UnitName
	env.UnitName = function(token)
		if token == "NPC" then
			if not client.trade then return nil end
			local first, second = client.trade.with.name:match("^(%S+) (.+)$")
			return first or client.trade.with.name, second
		end
		return inner(token)
	end
	local function Link(side, slot)
		local item = side and side.items[slot]
		return item and sim.lootLink(item) or nil
	end
	env.GetTradePlayerItemLink = function(slot) return Link(client.trade, slot) end
	env.GetTradeTargetItemLink = function(slot) return Link(client.trade and client.trade.with.trade, slot) end
end)
