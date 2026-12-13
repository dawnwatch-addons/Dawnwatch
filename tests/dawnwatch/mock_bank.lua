-- The guild bank at a vault. A stand-in : it answers the way the game's own bank window uses these functions
-- (Blizzard_GuildBankUI.lua), not the way the game does.
--
--   sim.vault = { { name = "Supplies", slots = { [1] = { 858, "Lesser Healing Potion", 5 }, ... } },
--                 { name = "Officers", officers = true, slots = {...} } }     -- officers : only rank 0 and 1 may view
--   client:openBank() / client:closeBank()
--   client.bankDeaf = { [tab] = true }    the game does not answer when that tab is asked for
--   client.bankHidden = true              the game hides the counts
--   client.bankAsked                      the tabs asked for, in order
-- A tab's slots are given only after the tab was asked for during this visit, as in the game.
local sim = ...

sim.vault = {}

sim.extend(function(client, env)
	local function MayView(tab)
		local def = sim.vault[tab]
		return def ~= nil and (not def.officers or (client.rankIndex or 3) <= 1)
	end
	local function Slot(tab, slot)
		local def = sim.vault[tab]
		if not client.bankOpen or not def or not MayView(tab) or not (client.bankGot and client.bankGot[tab]) then return nil end
		return def.slots[slot]
	end
	env.GetNumGuildBankTabs = function() return client.bankOpen and #sim.vault or 0 end
	env.GetGuildBankTabInfo = function(tab)
		local def = sim.vault[tab]
		if not def or not client.bankOpen then return nil end
		return def.name, 134400, MayView(tab), MayView(tab), 0, 0
	end
	env.QueryGuildBankTab = function(tab)
		client.bankAsked = client.bankAsked or {}
		table.insert(client.bankAsked, tab)
		if not client.bankOpen or not sim.vault[tab] or (client.bankDeaf and client.bankDeaf[tab]) then return end
		client.bankGot = client.bankGot or {}
		client.bankGot[tab] = true
		client:fire("GUILDBANKBAGSLOTS_CHANGED")
	end
	env.GetGuildBankItemLink = function(tab, slot)
		local held = Slot(tab, slot)
		if not held then return nil end
		return "|cffffffff|Hitem:" .. held[1] .. "::::::::60:::::|h[" .. held[2] .. "]|h|r"
	end
	env.GetGuildBankItemInfo = function(tab, slot)
		local held = Slot(tab, slot)
		if not held then return nil end
		return 134400, client.bankHidden and sim.secret("number") or held[3], false, false, 1
	end
	client.openBank = function(self)
		self.bankOpen, self.bankGot, self.bankAsked = true, {}, {}
		self:fire("GUILDBANKFRAME_OPENED")
	end
	client.closeBank = function(self)
		self.bankOpen = false
		self:fire("GUILDBANKFRAME_CLOSED")
	end
end)
