-- Pictures of what 0.10.0 added : the Plan page with its farm list, the Automatic page, the note when a call went out
-- by itself, and a camp that reported itself. Runs last, in the made-up guild of preview.lua.
sim.items[4305] = "Bolt of Silk Cloth"
C.book.recipes[19703].out = 4305
C.book.recipes[19707] = { name = "Azure Silk Hood", mats = { { 4305, 2 }, { 2321, 2 } } }
C.book.recipes[19708] = { name = "Azure Silk Pants", mats = { { 4305, 4 }, { 2321, 3 } } }
C.book.open = true
C:fire("TRADE_SKILL_SHOW")
sim.advance(3)
C:fire("TRADE_SKILL_CLOSE")
if C:button("Not Now") then C:click("Not Now") end

local Plan = C.ns.Plan
Plan.Add(C.ns.Artisans.Search("Azure Silk Hood")[1], 3)
Plan.Add(C.ns.Artisans.Search("Woolen Cape")[1], 2)
Plan.Add(C.ns.Artisans.Search("Heavy Mithril Gauntlet")[1], 1)
C.bags[4306], C.bags[2321], C.bags[2592], C.banked[2321] = 9, 3, 4, 1
C:loot(4306, 0)
sim.advance(1)
C:moveTo(1434, 0.33, 0.52)
C:loot(4306, 4)
sim.advance(1)
C:moveTo(1431, 0.40, 0.40)
C:loot(4306, 2)
sim.advance(1)
-- an Auctionator with prices and shopping lists (its interface for other addons, as far as Dawnwatch asks it)
C.env.Auctionator = { API = { v1 = {
	GetAuctionPriceByItemID = function(_, item) return ({ [4306] = 1450, [2321] = 95 })[item] end,
	GetAuctionAgeByItemID = function() return 1 end,
	ConvertToSearchString = function(_, term) return term.searchString end,
	CreateShoppingList = function() end,
} } }
C.ns.Store.Set("useAuctionator", true)
C:slash("/dw plan")
sim.advance(1)
shot("plan", C, "DawnwatchHub,DawnwatchFarm")
shot("farm-list", C, "DawnwatchFarm")
C:type("plan-search", "silk")
shot("plan-search", C, "DawnwatchHub")
C:type("plan-search", "")
C:slash("/dw automatic")
sim.advance(1)
shot("automatic", C, "DawnwatchHub")
C.ns.Hub.Close()

-- killed twice by the same player : the call went out by itself, and the player is told
D:moveTo(1434, 0.52, 0.47, "Venture Co. Base Camp")
for round = 1, 2 do
	D:unit("nameplate1", { name = "Morga Flayer", class = "WARLOCK", level = 43, hostile = true, faction = "Horde", aims = true })
	D.combat = true
	D:fire("PLAYER_REGEN_DISABLED")
	D:fire("UNIT_COMBAT", "player", "WOUND", "", 140, 1)
	D:die()
	D.combat = false
	D:fire("PLAYER_REGEN_ENABLED")
	sim.advance(2)
	D:plateGone("nameplate1")
	if round == 1 then
		D:release(0.9, 0.1)
		D:revive()
		D:moveTo(1434, 0.52, 0.47)
		sim.advance(60)
	end
end
shot("offer-called", D, "DawnwatchOffer")
if D:button("OK") then D:click("OK") end
if D.ns.Rally.Mine() then D.ns.Rally.Secure(D.ns.Rally.Mine().id) end
D:release(0.9, 0.1)
D:revive()
sim.advance(2)

-- a fire a guildmate sat down by
folk[8]:moveTo(1434, 0.61, 0.29, "Kurzen's Compound")
folk[8]:sit(true)
sim.advance(3)
A:slash("/dw camps")
sim.advance(1)
shot("camps-spotted", A, "DawnwatchHub")
