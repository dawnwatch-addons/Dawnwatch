-- What the automatic parts need of the client : the countdown a campfire puts on whoever sits by it, the
-- player's bags, a nameplate leaving the view. A stand-in : it answers the way other addons on this client use
-- these functions (docs\FINDINGS.md), not the way the game does.
--
--   client:sit(true | false)       the campfire's countdown appears on the player, or goes
--   client.aurasHidden = true      the game hides auras (it also does while client.combat is set)
--   client.noAuras = true          (before the client is made) this client has no way to ask for an aura
--   client.bags = { [item] = n }   what the player carries ; client.banked the same for the bank
--   client.bagsHidden = true       the game hides the counts
--   client:loot(item, n)           the bags gain n (lose, when n is negative) and the game says so
--   client:plateGone(token)        a nameplate leaves the view
local sim = ...

sim.extend(function(client, env)
	-- the game's own bit library, as far as Dawnwatch uses it
	env.bit = { band = function(a, b)
		local out, place = 0, 1
		while a > 0 and b > 0 do
			if a % 2 == 1 and b % 2 == 1 then out = out + place end
			a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
		end
		return out
	end }
	client.bags, client.banked = client.bags or {}, client.banked or {}
	if not client.noAuras then
		env.C_UnitAuras = {
			GetPlayerAuraBySpellID = function(spell)
				-- "the calls raise errors rather than lie" while auras are hidden
				if client.aurasHidden or client.combat then error("GetPlayerAuraBySpellID: auras are secret right now") end
				return client.auras and client.auras[spell] or nil
			end,
		}
		env.C_Secrets = { ShouldAurasBeSecret = function() return client.aurasHidden == true or client.combat == true end }
	end
	env.C_Item.GetItemCount = function(item, bank)
		assert(type(item) == "number", "GetItemCount: an item number expected")
		if client.bagsHidden then return sim.secret("number") end
		return (client.bags[item] or 0) + (bank and (client.banked[item] or 0) or 0)
	end
	env.C_Item.GetItemInfoInstant = function(text)
		-- by number : the client's own item data (its icon a number of another range than GetItemIconByID's)
		-- (0.25.0) sim.itemKinds[id] = { equip location, class, subclass } where a scenario needs them
		if type(text) == "number" then
			if not sim.items[text] then return nil end
			local kind = (sim.itemKinds or {})[text]
			return text, "Item", "Item", kind and kind[1] or "", 140000 + text, kind and kind[2] or 0, kind and kind[3] or 0
		end
		if type(text) ~= "string" then return nil end
		local linked = tonumber(text:match("|Hitem:(%d+)"))
		if linked then return linked end
		for id, name in pairs(sim.items) do
			if name == text then return id end
		end
		return nil
	end
	client.sit = function(self, sits)
		self.auras = self.auras or {}
		self.auras[1229739] = sits and { spellId = 1229739, auraInstanceID = 7, expirationTime = sim.uptime + 60 } or nil
		self:fire("UNIT_AURA", "player", { isFullUpdate = false })
	end
	client.loot = function(self, item, count)
		self.bags[item] = math.max(0, (self.bags[item] or 0) + count)
		self:fire("BAG_UPDATE_DELAYED")
	end
	client.plateGone = function(self, token)
		self.units[token], self.units[token .. "target"] = nil, nil
		self:fire("NAME_PLATE_UNIT_REMOVED", token)
	end
end)
