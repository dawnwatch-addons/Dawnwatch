-- Dawnwatch: the Crafters page (key "artisans"). Who in the guild can make something.
--
-- Laid out after the way the KinFolk addon's crafting page reads (asked for on 2026-11-23 : "the crafting page
-- is a little confusing. let's copy kinfolks crafting page to make it a bit more readable") ; KinFolk was read
-- for how its page reads, and none of its code, wording or art is here. From the top :
--   * a heading that says what the page is for, and one line on how to use it ;
--   * the numbers at a glance (crafters, online, professions, recipes, requests waiting for the player) ;
--   * the player's own professions in the corner, so they can see what the guild gets from them ;
--   * the search, and one list under it :
--       nothing typed   the professions ; a click opens one onto a table of its crafters, and a click on a
--                       crafter shows what they make ;
--       something typed every recipe that matches, or that uses a material that matches, as a card : what it
--                       takes beside what the player has, then who makes it, each with Request and Whisper.
--   * Show unlearned (0.30.0 ; the user, 2026-12-05 : "every recipe shows when a checkbox is clicked 'show
--     unlearned' ... so that people can plan crafts even if the guild crafter is lacking") : every recipe of the
--     game's professions (Dawnwatch_Data\Recipes.lua), those nobody in the guild has learned too, with what they take and Add
--     to Plan ; a profession chosen lists all its recipes by the skill they are learned at.
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local SECONDARY = { ["Cooking"] = true, ["First Aid"] = true, ["Fishing"] = true, ["Lockpicking"] = true }
local ROW, MAX_CARDS, ALL_CARDS = 22, 40, 800   -- ALL_CARDS : a whole profession, Show unlearned
local GOOD, GREY, LINK = "|cff7ad178", "|cffa89c8c", "|cff71c5ff"

local page, search, profFilter, onlineOnly, unlearnedToo, list, status, back
local Draw                -- (below) : a row's button redraws the page
local tiles, ownTitle, ownHeads, ownList, ownEmpty
local form, formName, formProf, formMats
local opened = {}         -- profession -> true while its crafters show (this session)
local view                -- { crafter = name, prof = name or nil } : what one guildmate makes
local wanted              -- a search asked for from elsewhere (the Home page), put in the box when the page shows

------------------------------------------------------------------------------------------------------------
-- What a row says

-- "Takes 8 Mithril Bar (you have 3), 4 Silk Cloth" : what the player has enough of in green.
local function MatsText(entry)
	if entry.custom then return entry.matsText ~= "" and ("Takes " .. entry.matsText) or "Materials not written down." end
	if entry.id == Config.PICK_LOCK then return "Bring the locked box to them: they open it for you." end
	if not ns.Artisans.KnowsMats(entry) then
		return entry.unlearned and "Materials not known yet: open your own book of it once, or ask whoever learns it." or "Materials not known yet: ask the crafter."
	end
	local mats = ns.Artisans.Mats(entry)
	if #mats == 0 then return "No materials." end
	local parts, short, counted, cost, ids = {}, 0, true, 0, {}
	for _, mat in ipairs(mats) do
		local _, have = ns.Plan.HaveCount(mat.item)
		ids[#ids + 1] = mat.item
		local icon = Kit.ItemIcon(mat.item)
		local named = (icon and (Kit.Inline(icon, 14) .. " ") or "") .. Kit.ItemLink(mat.item, mat.name)
		local text = mat.count .. " " .. named
		if not have then
			counted = false
		elseif have >= mat.count then
			text = GOOD .. mat.count .. "|r " .. named
		else
			short = short + 1
			text = text .. GREY .. " (you have " .. have .. ")|r"
			local price = ns.Prices and ns.Prices.Best(mat.item)
			if price then cost = cost + (mat.count - have) * price.p end
		end
		parts[#parts + 1] = text
	end
	if ns.Prices then ns.Prices.Want(ids) end -- not loaded when the game was not restarted after the update
	return "Takes " .. table.concat(parts, ", ") .. ((counted and short == 0) and (GOOD .. "   you have it all|r") or "")
		.. (cost > 0 and (GREY .. "   about " .. ns.Prices.Money(cost) .. " to buy the rest|r") or "")
end

local function Plannable(entry)
	local mats = not entry.custom and type(entry.id) == "number" and ns.Artisans.RecipeMats(entry.id)
	return type(mats) == "table" and next(mats) ~= nil -- what takes nothing needs no plan (the rogue's Pick Lock)
end

local function AskFor(entry, target)
	ns.Fire("OPEN_REQUEST", { item = entry.name, recipe = (entry.custom or not entry.id) and 0 or entry.id, target = target or "" })
end

local function PlanIt(entry)
	local ok, count = ns.Plan.Add(entry, 1)
	ns.Print(ok and (entry.name .. " is on your plan" .. (count > 1 and (", " .. count .. " times") or "") .. ". /dw plan shows what it takes.") or count)
end

-- The buttons of a row, right to left : { label, width, style, tip title, tip body, action, on }.
local function Buttons(row, specs)
	for index, button in ipairs(row.buttons) do
		local spec = specs[index]
		button.act = nil
		if spec then
			button:SetLabel(spec[1])
			button:SetWidth(spec[2])
			button:SetStyle(spec[3] or "plain")
			button.act = spec[6]
			button:SetOn(spec[7] ~= false)
			Kit.Tip(button, spec[4], spec[5])
			button:Show()
		else
			button:Hide()
		end
	end
end

local function WhisperSpec(name, text, online)
	return { "Whisper", 76, "gold", "Whisper " .. name, online and "Opens the chat box with a message to them. Nothing is sent until you press Enter." or (name .. " is offline: a whisper would not reach them. Request leaves it for when they are next on."),
		function() ns.Roster.Whisper(name, text) end, online }
end

local function RequestSpec(entry, name)
	return { "Request", 76, "plain", "Ask " .. name, "Opens Requests with this recipe and " .. name .. " filled in. They see it when they are next on.", function() AskFor(entry, name) end }
end

------------------------------------------------------------------------------------------------------------
-- The rows

local function Row(row)
	Kit.Links(row) -- the names of items are links : the game's tooltip over them
	row.rule = row:CreateTexture(nil, "BORDER")
	row.rule:SetPoint("TOPLEFT", row, "TOPLEFT", 2, 1)
	row.rule:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, 1)
	row.rule:SetHeight(1)
	Kit.Paint(row.rule, { C.goldDim[1], C.goldDim[2], C.goldDim[3], 0.8 })
	-- a profession : a bar of the game's achievement book across the row, its icon and name on it
	row.bar = Kit.Bar(row)
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	row.bar:Hide()
	row.barMark = Kit.Text(row.bar, 13, "goldHi", "CENTER")
	row.barMark:SetPoint("LEFT", row.bar, "LEFT", 6, 0)
	row.barMark:SetWidth(12)
	row.barIcon = Kit.Icon(row.bar, ROW - 6)
	row.barIcon:SetPoint("LEFT", row.bar, "LEFT", 22, 0)
	row.barTitle = Kit.Title(Kit.Text(row.bar, 14, "goldHi"), 14)
	row.barTitle:SetPoint("LEFT", row.bar, "LEFT", 46, 0)
	row.barTitle:SetWidth(220)
	row.barSub = Kit.Text(row.bar, 11, "dim")
	row.barSub:SetPoint("LEFT", row.bar, "LEFT", 270, 0)
	row.barSub:SetWidth(460)
	-- a recipe's icon ; a crafter's light and class
	row.icon = Kit.Icon(row, ROW - 4)
	row.icon:SetPoint("LEFT", row, "LEFT", 3, 0)
	row.icon:Hide()
	row.lamp = Kit.Lamp(row, 12)
	-- a master of the profession : its icon in a ring of gold, after the name
	row.master = Kit.Icon(row, 13)
	Kit.Paint(row.master.dwEdge, C.goldHi)
	row.master:EnableMouse(true)
	row.master:Hide()
	row.class = Kit.Icon(row, 15)
	row.class:Hide()
	row.mark = Kit.Text(row, 14, "gold", "CENTER")
	row.mark:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.mark:SetWidth(14)
	row.dot = row.lamp
	row.title = Kit.Text(row, 13, "text")
	row.sub = Kit.Text(row, 11, "dim")
	row.skill = Kit.Text(row, 11, "text", "RIGHT")
	row.skill:SetPoint("LEFT", row, "LEFT", 222, 0)
	row.skill:SetWidth(56)
	row.count = Kit.Text(row, 11, "text")
	row.count:SetPoint("LEFT", row, "LEFT", 296, 0)
	row.count:SetWidth(100)
	row.state = Kit.Text(row, 11, "dim")
	row.state:SetPoint("LEFT", row, "LEFT", 400, 0)
	row.state:SetWidth(120)
	row.buttons = {}
	for index = 1, 3 do
		local button = Kit.Button(row, "", 76, 20, "plain")
		button:SetScript("OnClick", function(self) if self.act then self.act() end end)
		button:Hide()
		row.buttons[index] = button
	end
	row.buttons[1]:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	row.buttons[2]:SetPoint("RIGHT", row.buttons[1], "LEFT", -4, 0)
	row.buttons[3]:SetPoint("RIGHT", row.buttons[2], "LEFT", -4, 0)
end

local function Text(row, region, x, width, size, colour, text, title)
	region:ClearAllPoints()
	region:SetPoint("LEFT", row, "LEFT", x, 0)
	region:SetWidth(width)
	region:SetFont(title and Kit.TITLE_FONT or Kit.FONT, size, "")
	Kit.Colour(region, colour)
	region:SetText(text or "")
	region:Show()
end

-- A master's mark after a crafter's name : the profession's icon in a ring of gold.
local function Master(row, prof, skill, x, width)
	if not (ns.Achievements and ns.Achievements.IsMaster(skill)) then return end
	row.master:SetIcon(Kit.ProfessionIcon(prof))
	Kit.Paint(row.master.dwEdge, C.goldHi)
	Kit.Tip(row.master, ns.Achievements.Title(prof), prof .. " at " .. skill .. ".")
	row.master:ClearAllPoints()
	row.master:SetPoint("LEFT", row, "LEFT", x + math.min(row.title:GetStringWidth() + 4, width - 14), 0)
	row.master:Show()
end

local function Fill(row, item)
	local kind, width = item.kind, row:GetWidth()
	row.rule:SetShown(item.rule == true)
	for _, region in ipairs({ row.mark, row.lamp, row.title, row.sub, row.skill, row.count, row.state, row.bar, row.icon, row.class, row.master }) do region:Hide() end
	Buttons(row, {})
	if kind == "section" then
		Text(row, row.title, 4, width - 8, 13, "gold", string.upper(item.text), true)
	elseif kind == "prof" then
		row.bar:Show()
		row.barMark:SetText(item.open and "-" or "+")
		row.barIcon:SetIcon(Kit.ProfessionIcon(item.prof))
		row.barTitle:SetText(item.prof)
		row.barSub:SetText(item.text)
	elseif kind == "tablehead" then
		Text(row, row.title, 40, 170, 10, "dim", "Crafter")
		row.skill:SetText("Skill")
		row.count:SetText("Recipes")
		for _, region in ipairs({ row.skill, row.count }) do
			region:SetFont(Kit.FONT, 10, "")
			Kit.Colour(region, "dim")
			region:Show()
		end
	elseif kind == "who" then
		local who = item.who
		row.lamp:ClearAllPoints()
		row.lamp:SetPoint("LEFT", row, "LEFT", 22, 0)
		row.lamp:SetOn(who.online)
		row.lamp:Show()
		row.class:ClearAllPoints()
		row.class:SetPoint("LEFT", row, "LEFT", 38, 0)
		row.class:SetShown(who.class ~= nil and row.class:SetClass(who.class))
		Text(row, row.title, 58, 160, 12, "text", who.online and U.ClassText(who.class, who.name) or (GREY .. who.name .. "|r"))
		Master(row, item.prof, who.skill, 58, 160)
		row.skill:SetFont(Kit.FONT, 11, "")
		Kit.Colour(row.skill, "text")
		row.skill:SetText(who.skill > 0 and tostring(who.skill) or "-")
		row.skill:Show()
		row.count:SetFont(Kit.FONT, 11, "")
		row.count:SetText(who.lock and "opens lockboxes" or (LINK .. who.count .. (who.count == 1 and " recipe" or " recipes") .. "|r"))
		row.count:Show()
		row.state:SetText(who.me and "you" or (who.via and ("via " .. who.via)) or (who.online and "" or "offline"))
		row.state:Show()
		if not who.me then
			Buttons(row, { WhisperSpec(who.name, "Hello " .. U.FirstName(who.name) .. "! Have you a moment for some " .. item.prof .. "?", who.online) })
		end
	elseif kind == "recipe" then
		local entry = item.entry
		row.icon:Show()
		local link
		if type(entry.id) == "number" and not entry.custom then
			-- what it makes ; the recipe's own spell only when that is not known
			local made = ns.Artisans.OutputOf(entry.id)
			if made and row.icon:SetItem(made) then
				link = Kit.ItemLink(made, entry.name)
				row.icon:SetLink("item:" .. made, link)
			else
				row.icon:SetSpell(entry.id)
				link = Kit.SpellLink(entry.id, entry.name)
				row.icon:SetLink("spell:" .. entry.id, link)
			end
		else
			row.icon:SetIcon(Kit.ProfessionIcon(entry.prof))
			row.icon:SetLink(nil)
		end
		Text(row, row.title, 28, 276, 13, "goldHi", link or ("[" .. entry.name .. "]"))
		local specs = {}
		local own = entry.custom and entry.owner == ns.Me()
		if item.crafter then
			-- in one guildmate's list : ask them
			local who = item.crafter
			if not who.me then
				specs[#specs + 1] = WhisperSpec(who.name, ns.Artisans.WhisperText(entry, who.name), who.online)
				specs[#specs + 1] = RequestSpec(entry, who.name)
			end
		elseif own then
			specs[#specs + 1] = { "Remove", 76, "danger", "Remove", "Takes this recipe you wrote by hand off the guild's list.", function() ns.Artisans.RemoveCustom(entry.ckey) end }
		elseif ns.Guild() and not entry.unlearned then
			specs[#specs + 1] = { "Ask the Guild", 104, "plain", "Ask the guild", "Opens Requests with this recipe filled in, asked of everyone who makes it. Any of them can take it.", function() AskFor(entry, "") end }
		end
		if Plannable(entry) then
			specs[#specs + 1] = { "Add to Plan", 92, "plain", "Add to your plan", "One more of this on your plan. The Plan page adds up what your recipes take, what you have, and what is still to get.", function() PlanIt(entry) end }
		end
		Buttons(row, specs)
		local room = width - 310 - 8
		for index = 1, #specs do room = room - row.buttons[index]:GetWidth() - 4 end
		local words = { entry.prof }
		if item.skill then words[#words + 1] = "skill " .. (item.about and "~" or "") .. item.skill end
		if entry.unlearned then
			words[#words + 1] = "not learned in the guild"
		elseif not item.crafter and item.total then
			words[#words + 1] = item.online .. " of " .. item.total .. " online"
		end
		if entry.byMat then words[#words + 1] = "uses " .. entry.byMat end
		Text(row, row.sub, 310, math.max(40, room), 11, "dim", table.concat(words, ", "))
	elseif kind == "mats" then
		Text(row, row.sub, 28, width - 34, 11, "text", MatsText(item.entry))
	elseif kind == "crafter" then
		local who = item.who
		row.lamp:ClearAllPoints()
		row.lamp:SetPoint("LEFT", row, "LEFT", 30, 0)
		row.lamp:SetOn(who.online)
		row.lamp:Show()
		row.class:ClearAllPoints()
		row.class:SetPoint("LEFT", row, "LEFT", 46, 0)
		row.class:SetShown(who.class ~= nil and row.class:SetClass(who.class))
		Text(row, row.title, 66, 150, 12, "text", who.online and U.ClassText(who.class, who.name) or (GREY .. who.name .. "|r"))
		Master(row, item.entry.prof, who.skill, 66, 150)
		row.skill:SetFont(Kit.FONT, 11, "")
		Kit.Colour(row.skill, "dim")
		row.skill:SetText(who.skill > 0 and ("skill " .. who.skill) or "")
		row.skill:Show()
		row.count:SetText(who.me and "you" or (who.via and ("via " .. who.via)) or (who.online and "" or "offline"))
		row.count:SetFont(Kit.FONT, 11, "")
		Kit.Colour(row.count, "dim")
		row.count:Show()
		if not who.me then Buttons(row, { WhisperSpec(who.name, ns.Artisans.WhisperText(item.entry, who.name), who.online), RequestSpec(item.entry, who.name) }) end
	elseif kind == "view" then
		Text(row, row.title, 4, 330, 14, "goldHi", "What " .. item.name .. " makes")
		Text(row, row.sub, 340, width - 350, 11, "dim", item.text)
	elseif kind == "note" then
		Text(row, row.sub, 4, width - 8, 11, "dim", item.text)
	elseif kind == "every" then
		Text(row, row.sub, 40, width - 160, 11, "dim", item.text)
		Buttons(row, { { "Every Recipe", 104, "plain", "Every recipe of " .. item.prof, "Lists all " .. item.count .. " recipes of " .. item.prof .. " by the skill they are learned at, those nobody in the guild has learned too, with what they take.",
			function()
				profFilter:Set(item.prof)
				list.offset = 0
				Draw()
			end } })
	elseif kind == "nothing" then
		-- nobody has it listed : the guild can still be asked
		Text(row, row.title, 4, 300, 13, "goldHi", item.text)
		Text(row, row.sub, 310, width - 430, 11, "dim", "no crafter listed yet")
		if ns.Guild() then
			Buttons(row, { { "Ask the Guild", 104, "plain", "Ask the guild", "Opens Requests with what you typed, asked of everyone. A crafter who can make it can take it.",
				function() ns.Fire("OPEN_REQUEST", { item = item.text, recipe = 0, target = "" }) end } })
		end
	end
end

------------------------------------------------------------------------------------------------------------
-- The lines of the list

-- `all` : Show unlearned is ticked, and the row says the skill the recipe is learned at.
local function Card(lines, entry, crafter, all)
	local everyone = ns.Artisans.Crafters(entry)
	local online = 0
	for _, who in ipairs(everyone) do
		if who.online then online = online + 1 end
	end
	local skill, about
	if all and type(entry.id) == "number" then skill, about = ns.Artisans.SkillOf(entry.id) end
	lines[#lines + 1] = { kind = "recipe", entry = entry, crafter = crafter, online = online, total = #everyone, rule = #lines > 0, still = true,
		skill = skill, about = about }
	lines[#lines + 1] = { kind = "mats", entry = entry, still = true }
	if not crafter then
		for _, who in ipairs(everyone) do lines[#lines + 1] = { kind = "crafter", entry = entry, who = who, still = true } end
	end
end

-- A profession's every recipe, learned in the guild or not, by the skill they are learned at (Show unlearned).
local function Every(lines, prof)
	local found = ns.Artisans.Search("", { prof = prof, unlearned = true })
	local skill = {}
	for _, entry in ipairs(found) do skill[entry] = ns.Artisans.SkillOf(entry.id) or math.huge end -- (the list does not know it : last)
	table.sort(found, function(a, b)
		if skill[a] ~= skill[b] then return skill[a] < skill[b] end
		if a.name ~= b.name then return a.name < b.name end
		return tostring(a.key) < tostring(b.key)
	end)
	local learned = 0
	for _, entry in ipairs(found) do
		if not entry.unlearned then learned = learned + 1 end
	end
	lines[#lines + 1] = { kind = "section", text = "Every recipe of " .. prof .. ": " .. #found .. ", " .. learned .. " learned in the guild", still = true }
	for index = 1, math.min(#found, ALL_CARDS) do Card(lines, found[index], nil, true) end
	if #found > ALL_CARDS then
		lines[#lines + 1] = { kind = "note", text = "Showing " .. ALL_CARDS .. " of " .. #found .. ". Type in the search box to narrow it down.", still = true }
	end
end

-- Nothing typed : the professions, the open ones with their crafters. `all` (Show unlearned) : the professions
-- nobody in the guild has too, how many recipes each has, and a chosen one's every recipe.
local function Browse(lines, prof, online, all)
	local byProf = ns.Artisans.ByProfession()
	local counts = all and ns.Artisans.RecipeCounts() or {}
	local columns, names = { {}, {} }, {}
	for name in pairs(byProf) do names[name] = true end
	for name in pairs(counts) do names[name] = true end
	for name in pairs(names) do
		if not prof or name == prof then table.insert(columns[SECONDARY[name] and 2 or 1], name) end
	end
	table.sort(columns[1])
	table.sort(columns[2])
	for column, names in ipairs(columns) do
		if #names > 0 then lines[#lines + 1] = { kind = "section", text = column == 1 and "Professions" or "Secondary professions", still = true } end
		for _, name in ipairs(names) do
			local crafters, awake, masters = {}, 0, 0
			local rows = byProf[name] or {}
			for _, row in ipairs(rows) do
				local member = ns.Roster.Get(row.name)
				local who = { name = row.name, skill = row.skill, count = row.count, via = row.via, lock = row.lock, online = ns.Roster.IsOnline(row.name), me = row.name == ns.Me(),
					class = member and member.class or (row.name == ns.Me() and ns.MyClass() or nil) }
				if who.online then awake = awake + 1 end
				if ns.Achievements and ns.Achievements.IsMaster(who.skill) then masters = masters + 1 end
				if not online or who.online then crafters[#crafters + 1] = who end
			end
			table.sort(crafters, function(a, b)
				if a.online ~= b.online then return a.online end
				if a.skill ~= b.skill then return a.skill > b.skill end
				return a.name < b.name
			end)
			local open = opened[name] == true or prof == name
			local count = counts[name]
			local text = #rows == 0 and "no crafter in the guild"
				or (#rows .. (#rows == 1 and " crafter" or " crafters") .. ", " .. awake .. " online"
					.. (masters > 0 and (", " .. masters .. (masters == 1 and " master" or " masters")) or ""))
			if count then text = text .. "; " .. count.all .. " recipes, " .. (count.all - count.known) .. " not learned" end
			lines[#lines + 1] = { kind = "prof", prof = name, open = open, text = text }
			if open and #crafters > 0 then
				lines[#lines + 1] = { kind = "tablehead", still = true }
				for _, who in ipairs(crafters) do lines[#lines + 1] = { kind = "who", who = who, prof = name } end
			elseif open then
				lines[#lines + 1] = { kind = "note", text = #rows == 0 and "    Nobody in the guild has it yet." or "    Nobody who makes it is online.", still = true }
			end
			if open and count and prof ~= name then
				lines[#lines + 1] = { kind = "every", prof = name, count = count.all, still = true,
					text = count.all .. " recipes in all, " .. count.known .. " learned in the guild." }
			end
		end
	end
	if all and prof then Every(lines, prof) end
	return "No recipes yet.\n\nOpen your own profession book once and Dawnwatch reads your recipes. Guildmates' recipes arrive as they do the same."
end

-- Something typed : the recipes that match, as cards.
local function Found(lines, text, prof, online, all)
	local found = ns.Artisans.Search(text, { prof = prof, online = online, unlearned = all })
	for index = 1, math.min(#found, MAX_CARDS) do Card(lines, found[index], nil, all) end
	if #found > MAX_CARDS then
		lines[#lines + 1] = { kind = "note", text = "Showing " .. MAX_CARDS .. " of " .. #found .. " recipes. Type more to narrow it down.", still = true }
	end
	if #found == 0 then
		lines[#lines + 1] = { kind = "note", text = "Nothing matches. Try part of a recipe's name, or of a material's" .. ((prof or online) and ", or clear the filters" or "") .. ".", still = true }
		lines[#lines + 1] = { kind = "nothing", text = text, still = true }
	end
	return #found
end

-- One guildmate's list.
local function Theirs(lines, text, prof)
	local found = ns.Artisans.Search(text, { crafter = view.crafter, prof = view.prof or prof })
	local profs = {}
	for _, row in ipairs(ns.Artisans.ProfessionsOf(view.crafter)) do
		if not (view.prof or prof) or row.name == (view.prof or prof) then profs[#profs + 1] = row.name .. (row.skill > 0 and (" " .. row.skill) or "") end
	end
	lines[#lines + 1] = { kind = "view", name = view.crafter, still = true,
		text = (#profs > 0 and (table.concat(profs, ", ") .. ", ") or "") .. #found .. (#found == 1 and " recipe" or " recipes") .. (text ~= "" and " match" or "") }
	for index = 1, math.min(#found, MAX_CARDS) do
		local entry = found[index]
		local crafter
		for _, who in ipairs(ns.Artisans.Crafters(entry)) do
			if who.name == view.crafter then crafter = who end
		end
		Card(lines, entry, crafter or { name = view.crafter, skill = 0, online = ns.Roster.IsOnline(view.crafter), me = view.crafter == ns.Me() })
	end
	if #found > MAX_CARDS then
		lines[#lines + 1] = { kind = "note", text = "Showing " .. MAX_CARDS .. " of " .. #found .. ". Type in the search box to narrow it down.", still = true }
	end
	return #found
end

------------------------------------------------------------------------------------------------------------
-- The top of the page

local function DrawTop()
	local recipes, makers = ns.Artisans.Totals()
	local byProf, profs, awake, seen = ns.Artisans.ByProfession(), 0, 0, {}
	for _, rows in pairs(byProf) do
		profs = profs + 1
		for _, row in ipairs(rows) do
			if not seen[row.name] then
				seen[row.name] = true
				if row.name ~= ns.Me() and ns.Roster.IsOnline(row.name) then awake = awake + 1 end
			end
		end
	end
	local waiting = ns.Requests and ns.Requests.Waiting() or 0
	for index, value in ipairs({ makers, awake, profs, recipes, waiting }) do tiles[index].value:SetText(tostring(value)) end
	Kit.Colour(tiles[5].value, waiting > 0 and "warn" or "goldHi")

	local own = ns.Artisans.Own()
	ownTitle:SetText(Store.Setting("shareRecipes") and "YOUR PROFESSIONS" or "YOUR PROFESSIONS (NOT SHARED)")
	local items = {}
	for _, prof in ipairs(own) do items[#items + 1] = { key = prof.name, prof = prof } end
	ownList:SetItems(items, "")
	ownEmpty:SetShown(#own == 0)
	ownHeads:SetShown(#own > 0)
end

function Draw()
	if not list then return end
	DrawTop()
	local text = U.Trim(search:GetText())
	local prof = profFilter:Get()
	if prof == "" then prof = nil end
	local online = onlineOnly:Get()
	local all = unlearnedToo:Get() and not view
	local lines, empty = {}, ""
	if view then
		Theirs(lines, text, prof)
	elseif text ~= "" then
		Found(lines, text, prof, online, all)
	else
		empty = Browse(lines, prof, online, all)
		if #lines > 0 and not prof then
			lines[#lines + 1] = { kind = "note", still = true, text = all and "Click a profession to see who makes it and how many recipes it has; Every Recipe lists them all."
				or "Click a profession to see who makes it, and a crafter to see what they make." }
		end
	end
	list:SetItems(lines, empty)
	back:SetShown(view ~= nil)
	onlineOnly:SetShown(view == nil)
	unlearnedToo:SetShown(view == nil)

	local stale, fetching = ns.Artisans.StaleCount()
	local words = {}
	if fetching > 0 then words[#words + 1] = "Fetching " .. fetching .. " recipe lists from crafters." elseif stale > 0 then words[#words + 1] = stale .. " recipe lists out of date: Refresh fetches them." end
	local scan = ns.Artisans.lastScan
	if scan and scan.problem then words[#words + 1] = "Your last read: " .. scan.problem .. "." end
	status:SetText(table.concat(words, " "))

	local profs, chosen = { { "", "All professions" } }, profFilter:Get() == ""
	for _, name in ipairs(ns.Artisans.ProfessionNames(all)) do
		profs[#profs + 1] = { name, name }
		if name == profFilter:Get() then chosen = true end
	end
	profFilter:SetOptions(profs)
	-- a profession only Show unlearned lists, and it was unticked : back to every profession
	if not chosen and not view then
		profFilter:Set("")
		return Draw()
	end
end

local function Tile(label, tip, x, width, onClick)
	local tile = Kit.Panel(page, C.panel)
	tile:SetSize(width, 42)
	tile:SetPoint("TOPLEFT", page, "TOPLEFT", x, -42)
	tile.value = Kit.Text(tile, 17, "goldHi", "CENTER")
	tile.value:SetPoint("TOP", tile, "TOP", 0, -5)
	tile.value:SetWidth(width - 8)
	tile.label = Kit.Text(tile, 10, "dim", "CENTER")
	tile.label:SetPoint("BOTTOM", tile, "BOTTOM", 0, 6)
	tile.label:SetWidth(width - 8)
	tile.label:SetText(label)
	local hit = CreateFrame("Button", nil, tile)
	hit:SetAllPoints(tile)
	hit.dwSays = label
	if onClick then hit:SetScript("OnClick", onClick) end
	Kit.Tip(hit, label, tip)
	return tile
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local boxWidth = 236
	local left = width - boxWidth - 12

	local heading = Kit.Text(page, 17, "goldHi")
	heading:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -2)
	heading:SetText("Who can make it?")
	local hint = Kit.Text(page, 11, "dim")
	hint:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -24)
	hint:SetWidth(left)
	hint:SetText("Search for an item or a material, then Request it from a crafter or ask the whole guild.")

	-- the numbers at a glance
	local tileWidth = math.floor((left - 4 * 6) / 5)
	tiles = {
		Tile("Crafters", "Guildmates whose recipes are known here, you among them.", 0, tileWidth),
		Tile("Online now", "Of them, how many are online now (you not counted).", tileWidth + 6, tileWidth),
		Tile("Professions", "Professions someone in the guild has recipes for.", 2 * (tileWidth + 6), tileWidth),
		Tile("Recipes", "Different recipes known in the guild.", 3 * (tileWidth + 6), tileWidth),
		Tile("Requests for you", "Crafting requests you could take, or that were asked of you. Click to see them.", 4 * (tileWidth + 6), tileWidth,
			function() ns.Hub.Open("requests") end),
	}

	-- the player's own professions, in the corner
	local box = Kit.Panel(page, C.panel)
	box:SetSize(boxWidth, 84)
	box:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
	ownTitle = Kit.Text(box, 10, "gold")
	ownTitle:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -7)
	ownHeads = Kit.Text(box, 10, "dim", "RIGHT")
	ownHeads:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -7)
	ownHeads:SetText("Recipes    Skill")
	-- a list that scrolls with the mouse wheel (the maker : "the list of my professions should be scrollable") :
	-- a click shows that profession's crafters
	ownList = Kit.List(box, boxWidth - 8, 84 - 22, 15, function(row)
		row.icon = Kit.Icon(row, 13)
		row.icon:SetPoint("LEFT", row, "LEFT", 2, 0)
		row.name = Kit.Text(row, 11, "text")
		row.name:SetPoint("LEFT", row, "LEFT", 19, 0)
		row.name:SetWidth(boxWidth - 112)
		row.count = Kit.Text(row, 11, "text", "RIGHT")
		row.count:SetPoint("RIGHT", row, "RIGHT", -42, 0)
		row.count:SetWidth(40)
		row.skill = Kit.Text(row, 11, "text", "RIGHT")
		row.skill:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		row.skill:SetWidth(36)
	end, function(row, item)
		local prof = item.prof
		row.icon:SetIcon(Kit.ProfessionIcon(prof.name))
		row.name:SetText(prof.name .. (prof.full and "" or GREY .. " (partly read)|r"))
		row.count:SetText(tostring(prof.count))
		row.skill:SetText(tostring(prof.skill))
	end)
	ownList:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -19)
	ownList.dwTag = "own-professions"
	for _, edge in ipairs(ownList.dwEdges or {}) do edge:Hide() end -- a list lying in its box, without a box of its own
	if ownList.dwFill then ownList.dwFill:Hide() end
	ownList.selectWord = function() return "Show Its Crafters" end
	ownList.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "I No Longer Have It", func = function()
			if ns.Artisans.Forget(item.prof.name) then
				ns.Print(item.prof.name .. " is off your list of professions. Opening its book again reads it back.")
			end
		end }
	end
	ownList.onSelect = function(item)
		ownList.selected = nil
		view = nil
		search:SetText("")
		profFilter:Set(item.prof.name)
		opened[item.prof.name] = true
		list.offset = 0
		Draw()
	end
	ownEmpty = Kit.Text(box, 11, "dim")
	ownEmpty:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -22)
	ownEmpty:SetWidth(boxWidth - 16)
	ownEmpty:SetWordWrap(true)
	ownEmpty:SetText("None read yet. Open your profession book once, and Dawnwatch reads your recipes.")
	local boxTip = CreateFrame("Frame", nil, box)
	boxTip:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	boxTip:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
	boxTip:SetHeight(18) -- the title line : the list below takes its own clicks and the wheel
	boxTip:EnableMouse(true)
	Kit.Tip(boxTip, "Your professions", "What Dawnwatch read from your own profession book, and what guildmates who run it can find on this page. Open a profession again after learning new recipes, and they are read again. A profession you drop goes by itself once the game says so; or right-click it, I No Longer Have It. Settings has the switch for sharing them.")

	-- the search
	local y = -96
	search = Kit.Edit(page, 260, 24, "recipe-search", "an item, a recipe or a material", 40)
	search:SetPoint("TOPLEFT", page, "TOPLEFT", 2, y)
	search.dwOnChange = function()
		list.offset = 0
		Draw()
	end
	profFilter = Kit.Choice(page, 160, { { "", "All professions" } }, function()
		list.offset = 0
		Draw()
	end)
	profFilter:SetPoint("LEFT", search, "RIGHT", 10, 0)
	onlineOnly = Kit.Check(page, "Crafter online", function(on)
		if on then unlearnedToo:Set(false) end -- nobody makes an unlearned recipe : the two do not go together
		list.offset = 0
		Draw()
	end)
	onlineOnly:SetPoint("LEFT", profFilter, "RIGHT", 12, 0)
	Kit.Tip(onlineOnly, "Crafter online", "Only crafters who are online now, and only recipes one of them makes.")
	unlearnedToo = Kit.Check(page, "Show unlearned", function(on)
		if on then onlineOnly:Set(false) end
		list.offset = 0
		Draw()
	end)
	unlearnedToo:SetPoint("LEFT", onlineOnly, "RIGHT", 12, 0)
	Kit.Tip(unlearnedToo, "Show unlearned", "Every recipe of the game's professions, also those nobody in the guild has learned yet, with what they take: Add to Plan gathers the materials before someone learns it. Choose a profession to see all its recipes by the skill they are learned at (~ where that is not known: the skill a recipe turns yellow at, and it is learned at or below it). The list is AtlasLoot's for WoW Forever, the materials the game's own.")
	local refresh = Kit.Button(page, "Refresh", 80, 22, "plain")
	refresh:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, y - 1)
	refresh:SetScript("OnClick", function()
		local asked = ns.Artisans.RequestStale()
		ns.Print(asked > 0 and ("Asking crafters for " .. asked .. " recipe lists. They arrive over the next moments.") or "Nothing to fetch: your copy of every online crafter's list is current.")
		Draw()
	end)
	Kit.Tip(refresh, "Refresh", "Asks online crafters for the recipe lists your copy is behind on. This also happens by itself when you open this page.")
	back = Kit.Button(page, "Back", 80, 22, "crimson")
	back:SetPoint("RIGHT", refresh, "LEFT", -6, 0)
	back:SetScript("OnClick", function()
		view = nil
		list.offset = 0
		Draw()
	end)
	Kit.Tip(back, "Back", "Back to every crafter.")
	back:Hide()

	-- the list
	list = Kit.List(page, width, height - 126 - 30, ROW, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -126)
	ns.Hub.Grow(list, page, 0, 126, width, height - 126 - 30, true, true)
	list.onSelect = function(item)
		list.selected = nil
		if item.kind == "prof" then
			opened[item.prof] = not opened[item.prof] or nil
			Draw()
		elseif item.kind == "who" then
			view = { crafter = item.who.name, prof = item.prof }
			list.offset = 0
			Draw()
		end
	end
	-- a right click : what can be done with the line
	list.selectWord = function(item)
		if item.kind == "prof" then return item.open and "Close" or "Show Its Crafters" end
		if item.kind == "who" then return "What They Make" end
	end
	list.menuTitle = function(item)
		if item.kind == "prof" then return item.prof end
		if item.kind == "who" or item.kind == "crafter" then return item.who.name end
		if item.entry then return item.entry.name end
		return item.text
	end
	list.onMenu = function(item, entries)
		local function Them(name)
			entries[#entries + 1] = { text = "Invite to Group", disabled = name == ns.Me() or not ns.Roster.IsOnline(name), func = function()
				local ok, why = ns.Roster.Invite(name)
				if not ok then ns.Print(why) end
			end }
		end
		if item.kind == "prof" then
			entries[#entries + 1] = { text = "Only " .. item.prof, func = function()
				profFilter:Set(item.prof)
				opened[item.prof] = true
				Draw()
			end }
			entries[#entries + 1] = { text = "Only Who Is Online", checked = onlineOnly:Get(), func = function()
				onlineOnly:Set(not onlineOnly:Get())
				if onlineOnly:Get() then unlearnedToo:Set(false) end
				Draw()
			end }
		elseif item.kind == "who" then
			if not item.who.me then
				entries[#entries + 1] = { text = "Ask Them for Something", func = function() ns.Fire("OPEN_REQUEST", { item = "", recipe = 0, target = item.who.name }) end }
				Them(item.who.name)
			end
		elseif item.kind == "crafter" then
			table.insert(entries, 1, { text = "What They Make", func = function()
				view = { crafter = item.who.name }
				list.offset = 0
				Draw()
			end })
			if not item.who.me then Them(item.who.name) end
		elseif item.kind == "recipe" or item.kind == "mats" then
			local entry = item.entry
			-- each crafter by name, the online ones first
			local shown = 0
			for _, who in ipairs(ns.Artisans.Crafters(entry)) do
				if not who.me and shown < 6 then
					shown = shown + 1
					entries[#entries + 1] = { text = "Request from " .. who.name .. (who.online and "" or " (offline)"), func = function() AskFor(entry, who.name) end }
				end
			end
			if item.kind == "mats" then
				if ns.Guild() and not entry.unlearned then entries[#entries + 1] = { text = "Ask the Guild", func = function() AskFor(entry, "") end } end
				if Plannable(entry) then entries[#entries + 1] = { text = "Add to Plan", func = function() PlanIt(entry) end } end
			end
			entries[#entries + 1] = { text = "Search for " .. entry.name, func = function()
				view = nil
				search:SetText(entry.name)
			end }
		end
	end

	status = Kit.Text(page, 11, "dim")
	status:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 8)
	status:SetWidth(width - 160)

	-- a recipe written by hand
	local add = Kit.Button(page, "Add Custom Recipe", 140, 24, "plain")
	add:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 2)
	Kit.Tip(add, "Add a recipe by hand", "For something you can make that no profession book lists. Guildmates find it here like any other.")
	local inner = 420
	form = Kit.Panel(page, C.bg, C.gold)
	form:SetSize(inner + 20, 150)
	form:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 32)
	form:SetFrameLevel(page:GetFrameLevel() + 20)
	form:EnableMouse(true)
	form:Hide()
	local formHead = Kit.Heading(form, "A recipe written by hand")
	formHead:SetPoint("TOPLEFT", form, "TOPLEFT", 10, -10)
	formName = Kit.Edit(form, 250, 22, "custom-name", "what you can make", 40)
	formName:SetPoint("TOPLEFT", form, "TOPLEFT", 10, -30)
	formProf = Kit.Edit(form, 150, 22, "custom-prof", "profession", 20)
	formProf:SetPoint("LEFT", formName, "RIGHT", 8, 0)
	formMats = Kit.Edit(form, inner, 22, "custom-mats", "materials, for example: 4 Mithril Bar, 2 Core of Earth", 90)
	formMats:SetPoint("TOPLEFT", formName, "BOTTOMLEFT", 0, -8)
	local save = Kit.Button(form, "Add", 90, 24, "gold")
	save:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 10, 10)
	save:SetScript("OnClick", function()
		local ok, why = ns.Artisans.AddCustom(formName:GetText(), formProf:GetText(), formMats:GetText())
		if not ok then return ns.Print(why) end
		formName:SetText("")
		formMats:SetText("")
		form:Hide()
	end)
	local cancel = Kit.Button(form, "Cancel", 80, 24, "plain")
	cancel:SetPoint("LEFT", save, "RIGHT", 8, 0)
	cancel:SetScript("OnClick", function() form:Hide() end)
	local formHint = Kit.Text(form, 11, "dim")
	formHint:SetPoint("LEFT", cancel, "RIGHT", 12, 0)
	formHint:SetWidth(inner - 200)
	formHint:SetText("For things the profession book does not list.")
	add:SetScript("OnClick", function() form:SetShown(not form:IsShown()) end)
end

ns.Hub.AddTab({ key = "artisans", title = "Crafters", section = "crafting", order = 1, build = Build, refresh = function()
	ns.Artisans.RequestStale() -- only now, when someone looks, are out-of-date lists asked for
	if wanted then
		local text = wanted
		wanted = nil
		list.offset = 0
		search:SetText(text)
	end
	Draw()
end })
-- Open the page on a search, or (from a member's card in the Roster) on what one guildmate makes.
ns.Listen("OPEN_ARTISANS", function(text, crafter)
	wanted = text or ""
	view = crafter and { crafter = crafter } or nil
	ns.Hub.Open("artisans")
end)
ns.Listen("ARTISANS_CHANGED", function() ns.Hub.Refresh("artisans") end)
ns.Listen("BRIDGES_CHANGED", function() ns.Hub.Refresh("artisans") end)
ns.Listen("ARTISANS_SCANNED", function() ns.Hub.Refresh("artisans") end)
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("artisans") end)
ns.Listen("REQUESTS_CHANGED", function() ns.Hub.Refresh("artisans") end)
ns.Listen("PRICES_CHANGED", function() ns.Hub.Refresh("artisans") end)
