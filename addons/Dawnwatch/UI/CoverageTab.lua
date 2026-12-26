-- Dawnwatch: the Coverage page (Crafting section). The guild's professions on the left ; on the right, for the
-- one picked (or for all), a list chosen with the box above it : recipes one crafter alone makes, recipes nobody
-- has learned yet, requests no known crafter can fill.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit
local C = Kit.C

local page, profs, view, rows, detail, action, foot

local VIEWS = {
	{ "thin", "Made by one crafter only" },
	{ "missing", "Learned by nobody yet (from your own books)" },
	{ "unmet", "Asked for, no crafter known" },
}

local function ProfRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
	row.name:SetWidth(170)
	row.count = Kit.Text(row, 10, "dim", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
	row.count:SetWidth(100)
	row.best = Kit.Text(row, 10, "dim")
	row.best:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -21)
	row.best:SetWidth(180)
	row.thin = Kit.Text(row, 10, "gold", "RIGHT")
	row.thin:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -21)
	row.thin:SetWidth(96)
end

local function ProfFill(row, item)
	local prof = item.prof
	if not prof then
		row.name:SetText("All professions")
		row.count:SetText(item.recipes .. (item.recipes == 1 and " recipe" or " recipes"))
		row.best:SetText(item.crafters .. (item.crafters == 1 and " crafter shares recipes" or " crafters share recipes"))
		row.thin:SetText(item.thin > 0 and (item.thin .. " by one only") or "")
		return
	end
	row.name:SetText(prof.name)
	row.count:SetText(prof.recipes .. (prof.recipes == 1 and " recipe" or " recipes"))
	local best = prof.crafters[1]
	row.best:SetText(#prof.crafters .. (#prof.crafters == 1 and " crafter" or " crafters") .. (best and (", best " .. U.FirstName(best.name) .. " " .. best.skill) or ""))
	row.thin:SetText(prof.thin > 0 and (prof.thin .. " by one only") or "")
end

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.name:SetWidth(270)
	row.note = Kit.Text(row, 10, "dim", "RIGHT")
	row.note:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.note:SetWidth(180)
end

local function Fill(row, item)
	row.name:SetText(item.title)
	row.note:SetText(item.note or "")
	Kit.Colour(row.note, item.colour or "dim")
end

local function Draw()
	-- the professions
	local list = ns.Coverage.Professions()
	local total, recipes, thin = ns.Coverage.Summary()
	local _, crafters = ns.Artisans.Totals()
	local items = { { key = "", recipes = recipes, thin = thin, crafters = crafters } }
	for _, prof in ipairs(list) do items[#items + 1] = { key = prof.name, prof = prof } end
	profs:SetItems(items)
	if not profs:Selected() then profs:Select("") end
	local chosen = profs:Selected().key

	-- the list on the right
	local which, lines, empty = view:Get(), {}, ""
	if which == "thin" then
		for _, recipe in ipairs(ns.Coverage.Thin(chosen)) do
			lines[#lines + 1] = { key = "r" .. tostring(recipe.id or (recipe.prof .. ":" .. recipe.name)), title = recipe.name, note = recipe.who .. (recipe.online and "" or " (offline)"),
				colour = recipe.online and "good" or "dim", recipe = recipe }
		end
		empty = total == 0 and "No recipes are known yet.\n\nRecipes come in as guildmates open their profession books with Dawnwatch running."
			or "Every known recipe here has at least two crafters."
	elseif which == "missing" then
		for _, recipe in ipairs(ns.Coverage.Missing(chosen)) do
			lines[#lines + 1] = { key = "m" .. recipe.id, title = recipe.name, note = recipe.prof, missing = recipe }
		end
		empty = "Nothing to list.\n\nThis list comes from your own profession books: open one, and the recipes it lists as not yet learned are checked against what the guild's crafters know."
	else
		for _, request in ipairs(ns.Coverage.Unmet()) do
			lines[#lines + 1] = { key = "q" .. request.id, title = ns.Requests.Title(request), note = "asked by " .. request.owner, colour = "gold", request = request }
		end
		empty = "Every open request has a crafter who can make it."
	end
	rows:SetItems(lines, empty)
	if not rows:Selected() and lines[1] then rows:Select(lines[1].key) end

	local picked = rows:Selected()
	action:SetShown(picked ~= nil and not picked.missing)
	if not picked then
		detail:SetText("")
	elseif picked.recipe then
		detail:SetText("Only " .. picked.recipe.who .. " makes " .. picked.recipe.name .. " (" .. picked.recipe.prof .. " " .. picked.recipe.skill .. "). If they leave, the guild loses it.")
		action:SetLabel("Show in Crafters")
	elseif picked.missing then
		detail:SetText(picked.missing.name .. " is in your " .. picked.missing.prof .. " book as not learned, and no crafter Dawnwatch knows of has it.")
	else
		detail:SetText(picked.request.owner .. " asked for " .. ns.Requests.Title(picked.request) .. " " .. U.Since(ns.Now() - picked.request.created) .. ". No crafter with that recipe is known.")
		action:SetLabel("Open Requests")
	end
	foot:SetText("Counted from guildmates who run Dawnwatch and share their recipes: " .. crafters .. (crafters == 1 and " crafter" or " crafters") .. " so far.")
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	profs = Kit.List(page, 300, height, 38, ProfRow, ProfFill)
	profs:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	profs.onSelect = function()
		rows.selected, rows.offset = nil, 0
		Draw()
	end

	local left, wide = 308, width - 308
	view = Kit.Choice(page, 330, VIEWS, function()
		rows.selected, rows.offset = nil, 0
		Draw()
	end)
	view:SetPoint("TOPLEFT", page, "TOPLEFT", left, 0)
	rows = Kit.List(page, wide, height - 28 - 96, 22, Row, Fill)
	rows:SetPoint("TOPLEFT", page, "TOPLEFT", left, -28)
	rows.onSelect = Draw

	local under = Kit.Panel(page, C.panel)
	under:SetSize(wide, 90)
	under:SetPoint("TOPLEFT", page, "TOPLEFT", left, -(height - 90))
	detail = Kit.Text(under, 11, "text")
	detail:SetPoint("TOPLEFT", under, "TOPLEFT", 10, -8)
	detail:SetWidth(wide - 170)
	detail:SetHeight(44)
	detail:SetWordWrap(true)
	detail:SetJustifyV("TOP")
	action = Kit.Button(under, "Show in Crafters", 140, 26, "gold")
	action:SetPoint("TOPRIGHT", under, "TOPRIGHT", -10, -10)
	action:SetScript("OnClick", function()
		local picked = rows:Selected()
		if not picked then return end
		if picked.recipe then ns.Fire("OPEN_ARTISANS", picked.recipe.name) else ns.Hub.Open("requests") end
	end)
	foot = Kit.Text(under, 10, "dim")
	foot:SetPoint("BOTTOMLEFT", under, "BOTTOMLEFT", 10, 8)
	foot:SetWidth(wide - 20)
	-- a bigger window : longer lists ; the panel under them keeps to the page's bottom
	ns.Hub.Grow(profs, page, 0, 0, 300, height, false, true)
	ns.Hub.Grow(rows, page, left, 28, wide, height - 28 - 96, true, true)
	under:ClearAllPoints()
	under:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", left, 0)
	under:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
end

ns.Hub.AddTab({ key = "coverage", title = "Coverage", section = "crafting", order = 4, build = Build, refresh = function()
	ns.Artisans.RequestStale() -- as on Artisans : out-of-date lists are asked for when someone looks
	Draw()
end })
for _, signal in ipairs({ "ARTISANS_CHANGED", "ARTISANS_SCANNED", "ROSTER_CHANGED", "REQUESTS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("coverage") end)
end
