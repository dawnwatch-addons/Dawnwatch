-- Dawnwatch: coverage. What the guild's crafters cover between them, and where it is thin.
--
-- Nothing here is sent or saved : it is all read off what Artisans and Requests already hold.
--   * professions : how many crafters, the best of them, how many recipes between them.
--   * thin : recipes exactly one guildmate can make.
--   * missing : recipes the player's own profession books list as not learned, and that nobody else is known to
--     have learned either. The game shows a character only the books of its own professions, so this list is
--     the player's own view ; a crafter of another profession sees another list.
--   * unmet : open requests for something no known crafter makes.
-- "Known" always means : known to Dawnwatch, from guildmates who run it and share their recipes.
local ADDON, ns = ...

local U = ns.Util

local Coverage = ns.Part("Coverage")

-- Every recipe of the catalog, bar the hand-written ones.
local function Entries()
	local out = {}
	for _, entry in ipairs(ns.Artisans.Search("")) do
		if not entry.custom then out[#out + 1] = entry end
	end
	return out
end

-- { { name, recipes, thin, crafters = { { name, skill, online }, ... } best first }, ... } by name.
function Coverage.Professions()
	local byName, out = {}, {}
	for _, entry in ipairs(Entries()) do
		local prof = byName[entry.prof]
		if not prof then
			prof = { name = entry.prof, recipes = 0, thin = 0, seen = {}, crafters = {} }
			byName[entry.prof] = prof
			out[#out + 1] = prof
		end
		prof.recipes = prof.recipes + 1
		if #entry.crafters == 1 then prof.thin = prof.thin + 1 end
		for _, crafter in ipairs(entry.crafters) do
			if not prof.seen[crafter.name] then
				prof.seen[crafter.name] = true
				prof.crafters[#prof.crafters + 1] = { name = crafter.name, skill = crafter.skill or 0, online = ns.Roster.IsOnline(crafter.name) }
			end
		end
	end
	for _, prof in ipairs(out) do
		prof.seen = nil
		table.sort(prof.crafters, function(a, b)
			if a.skill ~= b.skill then return a.skill > b.skill end
			return a.name < b.name
		end)
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- Recipes one guildmate alone can make : { { id, name, prof, who, skill, online }, ... }. prof : a name, or nil for all.
function Coverage.Thin(prof)
	local out = {}
	for _, entry in ipairs(Entries()) do
		if #entry.crafters == 1 and (not prof or prof == "" or entry.prof == prof) then
			local only = entry.crafters[1]
			out[#out + 1] = { id = entry.id, name = entry.name, prof = entry.prof, who = only.name, skill = only.skill or 0, online = ns.Roster.IsOnline(only.name) }
		end
	end
	return out
end

-- Recipes of the player's own books that nobody known has learned : { { id, name, prof }, ... } by name.
function Coverage.Missing(prof)
	-- known by its number, or by its name where only the name is known (a recipe KinFolk told of)
	local known, named = {}, {}
	for _, entry in ipairs(Entries()) do
		if entry.id then known[entry.id] = true else named[U.Fold(entry.name)] = true end
	end
	local out = {}
	for _, recipe in ipairs(ns.Artisans.Unlearned()) do
		if not known[recipe.id] and not named[U.Fold(recipe.name)] and (not prof or prof == "" or recipe.prof == prof) then out[#out + 1] = recipe end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return out
end

-- Open requests no known crafter can fill : { request, ... }, as Requests lists them.
function Coverage.Unmet()
	local out = {}
	for _, request in ipairs(ns.Requests.List()) do
		if #ns.Requests.Makers(request) == 0 then out[#out + 1] = request end
	end
	return out
end

-- One line for Home and the page's foot : "4 professions, 212 recipes, 9 made by one crafter only".
function Coverage.Summary()
	local profs, recipes, thin = Coverage.Professions(), 0, 0
	for _, prof in ipairs(profs) do recipes, thin = recipes + prof.recipes, thin + prof.thin end
	return #profs, recipes, thin
end
