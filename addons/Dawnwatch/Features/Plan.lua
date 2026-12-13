-- Dawnwatch: the plan. Recipes the player means to make (or to have made), how many of each, and from that
-- what it takes : every material summed, what the player has already, what the guild bank holds, and what is
-- still missing. The missing ones are the farm list, and it follows the bags by itself.
--
-- Kept on the character and told to nobody. Asking the guild is a click : "Say in Guild Chat" on the page.
--
--   plan = { crafts = { { id, name, prof, count }, ... }, wants = { [item] = count }, breakdown = bool,
--            found = { [item] = { [map] = count } } }
--
-- Breaking down : a material the player can make themselves (one of their own recipes makes it) and has too
-- few of is replaced by what it takes, as deep as Config.PLAN_DEPTH. A material is never broken down into
-- something it is itself made into further up (essences turn into each other) : there it is asked for as it is.
--
-- "Have" is the bags and the bank together, as the game counts them ; away from the bank, where the game may not
-- count it, the bank as Bagnon last saw it (since 0.14.0). The guild bank is what Dawnwatch last heard of it
-- (the Bank page), and what the player's other characters carry is what Bagnon saw : both are shown beside,
-- never counted in. A material's price is the freshest one known (Features\Prices.lua).
--
-- Found before : when the bags gain a material of the farm list out in the world (no vendor, mail, bank, trade,
-- auction or profession window open), the zone is remembered with the number, so that the page can say where
-- the material turned up before.
local ADDON, ns = ...

local Config, U, Compat, Geo, Store = ns.Config, ns.Util, ns.Compat, ns.Geo, ns.Store

local Plan = ns.Part("Plan")

local plan = { crafts = {}, wants = {}, found = {}, breakdown = true }
local needs               -- the last reckoning ; nil when something changed
local held = {}           -- [item] = how many were in the bags at the last look
local done = {}           -- [item] = true told as complete, false still missing
local short = 0           -- how many materials were missing at the last look
local open = {}           -- windows through which things arrive that were not found : [kind] = true
local quietTill = 0

local function Clamp(value, low, high)
	return U.Clamp(math.floor(tonumber(value) or low), low, high)
end

------------------------------------------------------------------------------------------------------------
-- What it takes

local function Have(item)
	local bags, all = Compat.ItemCount(item)
	bags, all = bags or 0, all or bags or 0
	-- away from the bank : what Bagnon last saw in it, when the game counts less (at the bank the game's count is live)
	if not open.bank then
		local saw = ns.Bridges and ns.Bridges.BagnonCount(item)
		if saw and bags + saw.bank > all then all = bags + saw.bank end
	end
	return bags, all
end

-- What the player has of an item, bags and bank : bags, both together.
function Plan.HaveCount(item)
	return Have(item)
end

-- "Westfall (34), Duskwood (12)" : where the material turned up before. nil when it never did.
function Plan.FoundText(item)
	local found = plan.found[item]
	if type(found) ~= "table" then return nil end
	local zones = {}
	for map, count in pairs(found) do zones[#zones + 1] = { map = map, count = count } end
	if #zones == 0 then return nil end
	table.sort(zones, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.map < b.map
	end)
	local words = {}
	for index = 1, math.min(#zones, Config.FOUND_ZONES) do words[#words + 1] = Geo.MapName(zones[index].map) .. " (" .. zones[index].count .. ")" end
	return table.concat(words, ", ")
end

-- The reckoning : { list = { { item, name, need, have, bags, bank, missing, made, maker, forText, found,
-- wanted }, ... }, missing = how many materials are short, unknown = recipes whose materials are not known,
-- crafts = recipes planned }. `made` : how many makings of the player's own recipe `maker` cover the rest.
function Plan.Needs()
	if needs then return needs end
	local need, why, order, unknown = {}, {}, {}, 0
	local function Ask(item, count, what)
		if not need[item] then
			need[item], why[item] = 0, {}
			order[#order + 1] = item
		end
		need[item] = need[item] + count
		if what then why[item][what] = true end
	end
	for _, craft in ipairs(plan.crafts) do
		local mats = ns.Artisans.RecipeMats(craft.id)
		if mats then
			for _, mat in ipairs(mats) do Ask(mat.item, mat.count * craft.count, craft.name) end
		else
			unknown = unknown + 1
		end
	end
	for item, count in pairs(plan.wants) do Ask(item, count) end

	local made, above = {}, {}
	if plan.breakdown then
		for _ = 1, Config.PLAN_DEPTH do
			local changed = false
			for index = 1, #order do -- what this round adds is looked at in the next
				local item = order[index]
				local maker = ns.Artisans.MakerOf(item)
				if maker then
					local _, have = Have(item)
					local lacking = need[item] - have
					local crafts = lacking > 0 and math.ceil(lacking / maker.yield) or 0
					local had = made[item] and made[item].crafts or 0
					if crafts > had then
						local loop = false
						for _, mat in ipairs(maker.mats) do
							if mat.item == item or (above[item] and above[item][mat.item]) then loop = true end
						end
						if not loop then
							for _, mat in ipairs(maker.mats) do
								Ask(mat.item, mat.count * (crafts - had), maker.name)
								above[mat.item] = above[mat.item] or {}
								above[mat.item][item] = true
								for ancestor in pairs(above[item] or {}) do above[mat.item][ancestor] = true end
							end
							made[item] = { maker = maker, crafts = crafts }
							changed = true
						end
					end
				end
			end
			if not changed then break end
		end
	end

	local list, missing = {}, 0
	for _, item in ipairs(order) do
		local bags, have = Have(item)
		local saw = ns.Bridges and ns.Bridges.BagnonCount(item)
		local row = { item = item, name = ns.Artisans.ItemName(item) or ("item " .. item), need = need[item], have = have, bags = bags,
			bank = ns.Bank.CountOf(item), wanted = plan.wants[item] ~= nil, found = Plan.FoundText(item),
			mine = have - bags, others = saw and saw.others or 0, price = ns.Prices and ns.Prices.Best(item) or nil }
		if made[item] then
			-- it will be made : what is missing is carried by its own materials
			row.made, row.maker, row.missing = made[item].crafts, made[item].maker.name, 0
		else
			row.missing = math.max(0, row.need - row.have)
		end
		local words = {}
		for what in pairs(why[item]) do words[#words + 1] = what end
		table.sort(words)
		row.forText = table.concat(words, ", ")
		if row.missing > 0 then missing = missing + 1 end
		list[#list + 1] = row
	end
	table.sort(list, function(a, b)
		local rankA = a.missing > 0 and 1 or (a.made and 2 or 3)
		local rankB = b.missing > 0 and 1 or (b.made and 2 or 3)
		if rankA ~= rankB then return rankA < rankB end
		if a.name ~= b.name then return a.name < b.name end
		return a.item < b.item
	end)
	needs = { list = list, missing = missing, unknown = unknown, crafts = #plan.crafts }
	return needs
end

-- What buying the rest would cost : copper for what has a price, and how many short materials have none.
function Plan.Cost()
	local copper, unpriced = 0, 0
	for _, row in ipairs(Plan.Needs().list) do
		if row.missing > 0 then
			if row.price then copper = copper + row.missing * row.price.p else unpriced = unpriced + 1 end
		end
	end
	return copper, unpriced
end

-- Auctionator's shopping list (Bridges.Shop). Without `item` : the list becomes what the plan is still short of,
-- each with how many. With one : that material is put on the list beside what it holds (how many the plan is
-- short of, or one). Returns how many lines the list has and how many were put on it, or nil and why not.
function Plan.Shop(item)
	local things, unnamed = {}, 0
	for _, row in ipairs(Plan.Needs().list) do
		if (item == nil and row.missing > 0) or row.item == item then
			local name = Compat.ItemName(row.item)
			if name then things[#things + 1] = { name = name, count = math.max(1, row.missing) } else unnamed = unnamed + 1 end
		end
	end
	if item ~= nil and #things == 0 and unnamed == 0 then
		local name = Compat.ItemName(item)
		if name then things[1] = { name = name, count = 1 } end
	end
	if #things == 0 then
		return nil, unnamed > 0 and "The game has not told Dawnwatch the name of that yet; try again in a moment." or "Nothing on your plan is short."
	end
	local lines, why = ns.Bridges.Shop(things, item ~= nil)
	if not lines then return nil, why end
	return lines, #things
end

-- The farm list : what is still to be gathered, most needed first ; then what was gathered already.
function Plan.Farm()
	local out = {}
	for _, row in ipairs(Plan.Needs().list) do
		if not row.made then out[#out + 1] = row end
	end
	return out
end

-- What is still missing as one line of guild chat. nil when nothing is.
function Plan.ChatText()
	local words = {}
	for _, row in ipairs(Plan.Needs().list) do
		if row.missing > 0 then words[#words + 1] = row.missing .. " " .. row.name end
	end
	if #words == 0 then return nil end
	local crafts = {}
	for _, craft in ipairs(plan.crafts) do crafts[#crafts + 1] = craft.name .. (craft.count > 1 and (" x" .. craft.count) or "") end
	local tail, more = ". Can anyone help?", ""
	local function Line() return "Looking for: " .. table.concat(words, ", ") .. more end
	while #Line() + #tail > 250 and #words > 1 do
		table.remove(words)
		more = " and more"
	end
	local text = Line()
	local what = #crafts > 0 and (" (for " .. table.concat(crafts, ", ") .. ")") or ""
	if #text + #what + #tail <= 250 then text = text .. what end
	return U.Bytes(U.Clean(text .. tail), 255)
end

------------------------------------------------------------------------------------------------------------
-- Looking at the bags

-- Reckon again. Told by the bags (`fromBags`) : what a material gained out in the world is noted with the
-- zone, and a material that is complete now and was not before is announced.
local function Look(fromBags)
	needs = nil
	local now = Plan.Needs()
	local here = Geo.Here()
	local quiet = next(open) ~= nil or ns.Uptime() < quietTill
	local noted, missing = false, 0
	for _, row in ipairs(now.list) do
		local before = held[row.item]
		if fromBags and before and row.bags > before and not quiet and here and not row.made then
			local found = plan.found[row.item]
			if type(found) ~= "table" then
				found = {}
				plan.found[row.item] = found
			end
			found[here.map] = (tonumber(found[here.map]) or 0) + (row.bags - before)
			noted = true
		end
		held[row.item] = row.bags
		if row.missing > 0 then
			missing = missing + 1
			done[row.item] = false
		elseif not row.made then
			-- news only when the bags brought it : taking a recipe off the plan completes nothing
			if fromBags and done[row.item] == false and Store.Setting("farmNotice") then
				ns.Notify("own", row.name .. ": " .. row.have .. " of " .. row.need .. ". That one is complete.")
			end
			done[row.item] = true
		end
	end
	if fromBags and short > 0 and missing == 0 and #now.list > 0 and Store.Setting("farmNotice") then
		ns.Notify("own", "Everything your plan takes is there. /dw plan")
		Compat.Sound("secured")
	end
	short = missing
	if noted then needs = nil end -- "found before in" has changed
	ns.Fire("PLAN_CHANGED")
end

local function Changed()
	Look(false)
end

------------------------------------------------------------------------------------------------------------
-- The plan itself

function Plan.Crafts()
	return plan.crafts
end

function Plan.CountOf(recipe)
	for _, craft in ipairs(plan.crafts) do
		if craft.id == recipe then return craft.count end
	end
	return 0
end

function Plan.Breakdown()
	return plan.breakdown ~= false
end

function Plan.SetBreakdown(on)
	plan.breakdown = on and true or false
	Changed()
end

-- Put a recipe on the plan, or add to its number. entry : one of Artisans.Search's.
function Plan.Add(entry, count)
	if type(entry) ~= "table" or entry.custom or type(entry.id) ~= "number" then
		return false, "Only a recipe read from a profession book can be planned: this one has no list of materials."
	end
	if not ns.Artisans.IsProfession(nil, entry.prof) then return false, entry.prof .. " are not a profession: they are not planned." end
	if not ns.Artisans.RecipeMats(entry.id) then
		return false, "What that recipe takes is not known here yet. Artisans, Refresh, asks its crafter for the list."
	end
	count = Clamp(count or 1, 1, 999)
	for _, craft in ipairs(plan.crafts) do
		if craft.id == entry.id then
			craft.count = math.min(999, craft.count + count)
			Changed()
			return true, craft.count
		end
	end
	if #plan.crafts >= Config.PLAN_MAX then return false, "A plan holds " .. Config.PLAN_MAX .. " recipes. Take one off first." end
	plan.crafts[#plan.crafts + 1] = { id = entry.id, name = U.Clean(entry.name or "", 40), prof = U.Clean(entry.prof or "", 28), count = count }
	Changed()
	return true, count
end

-- How many of a planned recipe ; 0 takes it off the plan.
function Plan.SetCount(recipe, count)
	count = Clamp(count, 0, 999)
	for index, craft in ipairs(plan.crafts) do
		if craft.id == recipe then
			if count == 0 then table.remove(plan.crafts, index) else craft.count = count end
			Changed()
			return true
		end
	end
	return false
end

-- A material asked for by hand, whatever it is for ; 0 takes it off.
function Plan.Want(item, count)
	if type(item) ~= "number" or item < 1 then return false, "That is not an item." end
	count = Clamp(count, 0, 9999)
	if count == 0 then
		plan.wants[item] = nil
	else
		if not plan.wants[item] and U.Count(plan.wants) >= Config.PLAN_WANTS_MAX then
			return false, "The list holds " .. Config.PLAN_WANTS_MAX .. " materials added by hand. Take one off first."
		end
		plan.wants[item] = count
	end
	Changed()
	return true
end

function Plan.Clear()
	plan.crafts, plan.wants = {}, {}
	done, short = {}, 0
	Changed()
end

-- Is there anything on it at all ?
function Plan.Any()
	return #plan.crafts > 0 or next(plan.wants) ~= nil
end

------------------------------------------------------------------------------------------------------------

function Plan.Init()
	plan = Store.CharPart("plan")
	if type(plan.crafts) ~= "table" then plan.crafts = {} end
	if type(plan.wants) ~= "table" then plan.wants = {} end
	if type(plan.found) ~= "table" then plan.found = {} end
	if plan.breakdown == nil then plan.breakdown = true end
	-- whatever the file holds, as far as it is sound
	local kept = {}
	for _, craft in ipairs(plan.crafts) do
		if type(craft) == "table" and type(craft.id) == "number" and type(craft.name) == "string" and tonumber(craft.count) and #kept < Config.PLAN_MAX
			and ns.Artisans.IsProfession(nil, craft.prof) then -- (0.18.7 : poisons planned before go)
			kept[#kept + 1] = { id = craft.id, name = craft.name, prof = type(craft.prof) == "string" and craft.prof or "", count = Clamp(craft.count, 1, 999) }
		end
	end
	plan.crafts = kept
	for item, count in pairs(plan.wants) do
		if type(item) ~= "number" or type(count) ~= "number" or count < 1 then plan.wants[item] = nil end
	end
	for item, zones in pairs(plan.found) do
		if type(item) ~= "number" or type(zones) ~= "table" then plan.found[item] = nil end
	end

	local planned = false
	ns.OnEvent("BAG_UPDATE_DELAYED", function()
		if planned or not Plan.Any() then return end
		planned = true
		ns.After(0.3, function()
			planned = false
			Look(true)
		end)
	end)
	-- things that arrive through one of these windows were bought, sent, taken out or made : not found
	-- (a window is only watched opening when its closing can be heard too : one that seemed to stay open for
	-- ever would stop every find from being noted)
	local function Window(kind, shown, hidden)
		local hears = ns.OnEvent(hidden, function()
			open[kind] = nil
			quietTill = ns.Uptime() + 2
		end)
		if hears then ns.OnEvent(shown, function() open[kind] = true end) end
	end
	Window("merchant", "MERCHANT_SHOW", "MERCHANT_CLOSED")
	Window("mail", "MAIL_SHOW", "MAIL_CLOSED")
	Window("bank", "BANKFRAME_OPENED", "BANKFRAME_CLOSED")
	Window("trade", "TRADE_SHOW", "TRADE_CLOSED")
	Window("auction", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED")
	Window("vault", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED")
	Window("book", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE")
end

function Plan.Login()
	Look(false)
	-- names, materials and what the player can make arrive late ; the guild bank is read now and then
	-- a fresher price, or Bagnon's saved bank : reckon again
	ns.Listen("PRICES_CHANGED", function()
		needs = nil
		ns.Fire("PLAN_CHANGED")
	end)
	ns.Listen("BRIDGES_CHANGED", function()
		if Plan.Any() then Look(false) end
	end)
	ns.OnEvent("BANKFRAME_CLOSED", function()
		-- Bagnon saves the bank as it closes : count from what it saved, a moment later
		ns.After(1, function()
			ns.Bridges.BagnonAgain()
			if Plan.Any() then Look(false) end
		end)
	end)
	for _, signal in ipairs({ "ARTISANS_CHANGED", "ARTISANS_SCANNED", "BANK_CHANGED" }) do
		ns.Listen(signal, function()
			if Plan.Any() then Look(false) end
		end)
	end
end
