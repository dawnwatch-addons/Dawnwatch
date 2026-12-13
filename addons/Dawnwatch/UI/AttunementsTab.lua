-- Dawnwatch: the Attunements page (Raids section). Three ways to look (Features\Attunements.lua) :
--   By attunement : each raid and key, who is attuned, who is on the way and how far ;
--   By member     : the guild's members, and the one picked attunement by attunement with their next step ;
--   Table         : members down, attunements across, how far each has come.
-- Progress comes from the guildmate's own Dawnwatch (with Attune), from Attune's guild survey, or from the quests
-- they have done.
local ADDON, ns = ...

local Config, U, Kit, Store, Compat = ns.Config, ns.Util, ns.Kit, ns.Store, ns.Compat
local C = Kit.C

local page, view, which, who, summary, share
local list, members, card, bars, nextText, cardTitle, cardSub, heads, table_
local MOST_COLUMNS = 16      -- attunements across the table
local BAR_ROWS = 12          -- and down a member's card

local SHOW = {
	raids = { raids = true, keys = true, misc = true },
	dungeons = { dungeons = true },
	all = nil,
}

local function Coloured(name)
	local member = ns.Roster.Get(name)
	return member and U.ClassText(member.class, name) or name
end

-- The members the "who" choice keeps.
local function Keep()
	local pick = who:Get()
	return function(member)
		if pick == "all" then return true end
		if pick == "max" then return (member.level or 0) >= 55 end
		if pick == "known" then return ns.Attunements.Of(member.name) ~= nil end
		return true
	end
end

------------------------------------------------------------------------------------------------------------
-- By attunement

local function Row(row)
	row.icon = Kit.Icon(row, 30)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.title = Kit.Title(Kit.Text(row, 14, "goldHi"), 14)
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -4)
	row.title:SetWidth(230)
	row.text = Kit.Text(row, 11, "dim")
	row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -22)
	row.text:SetWidth(230)
	row.count = Kit.Text(row, 18, "goldHi", "RIGHT")
	row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.count:SetWidth(50)
	row.who = Kit.Text(row, 11, "text")
	row.who:SetPoint("LEFT", row, "LEFT", 280, 0)
	row.who:SetPoint("RIGHT", row, "RIGHT", -64, 0)
	row.who:SetWordWrap(true)
	row.who:SetHeight(38)
end

local function Fill(row, item)
	local def, cover = item.def, item.cover
	row.icon:SetIcon(def.icon)
	Kit.Paint(row.icon.dwEdge, #cover.done > 0 and C.goldHi or { 0.06, 0.03, 0.02, 0.95 })
	row.title:SetText(def.name)
	row.text:SetText((ns.Attunements.GROUP_NAMES[def.group] or "") .. (def.short ~= "" and ("  -  " .. def.short) or ""))
	row.count:SetText(#cover.done .. "/" .. cover.known)
	local words = {}
	if #cover.done > 0 then
		local names = {}
		for index = 1, math.min(#cover.done, 10) do names[index] = Coloured(cover.done[index]) end
		words[#words + 1] = "Attuned: " .. table.concat(names, ", ") .. (#cover.done > 10 and (" and " .. (#cover.done - 10) .. " more") or "")
	end
	if #cover.going > 0 then
		local names = {}
		for index = 1, math.min(#cover.going, 6) do names[index] = Coloured(cover.going[index].name) .. " " .. cover.going[index].pct .. "%" end
		words[#words + 1] = "On the way: " .. table.concat(names, ", ") .. (#cover.going > 6 and (" and " .. (#cover.going - 6) .. " more") or "")
	end
	row.who:SetText(#words > 0 and table.concat(words, ".  ") or "|cff8a8078Nobody yet, as far as is known.|r")
	-- pointed at : everyone on the way, with their next step
	local lines = {}
	for index = 1, math.min(#cover.going, 12) do
		local entry = cover.going[index]
		local step = ns.Attunements.NextText(entry.name, def.id)
		lines[#lines + 1] = entry.name .. " " .. entry.pct .. "%" .. (step and (": " .. step) or "")
	end
	if #cover.none > 0 then lines[#lines + 1] = "Not started: " .. table.concat(cover.none, ", ", 1, math.min(#cover.none, 12)) .. (#cover.none > 12 and " ..." or "") end
	Kit.Tip(row, def.name, #lines > 0 and table.concat(lines, "\n") or nil)
end

------------------------------------------------------------------------------------------------------------
-- By member

local function MemberRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
	row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -54, -3)
	row.count = Kit.Text(row, 12, "goldHi", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -3)
	row.count:SetWidth(46)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -18)
	row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -18)
end

local SHORT_SOURCE = { own = "you, from Attune", dawnwatch = "from their Dawnwatch", attune = "from Attune's survey", quests = "from their quests" }

local function MemberFill(row, item)
	row.name:SetText(Coloured(item.member.name) .. " |cff888888" .. (item.member.level or "") .. "|r")
	row.count:SetText(item.info and (item.done .. "/" .. item.of) or "-")
	row.sub:SetText(item.info and SHORT_SOURCE[item.info.how] or "not known: no Dawnwatch or Attune seen")
end

local function DrawCard()
	local picked = members:Selected()
	local defs = ns.Attunements.List(SHOW[which:Get()])
	if not picked then
		cardTitle:SetText("Pick a member")
		cardSub:SetText("")
		bars:SetData({})
		nextText:SetText("")
		return
	end
	local info = picked.info
	cardTitle:SetText(Coloured(picked.member.name))
	cardSub:SetText(info and ("Known from " .. ns.Attunements.SOURCE[info.how] .. (info.at and info.how ~= "own" and (", " .. U.Since(ns.Now() - info.at)) or "") .. ".")
		or "Nothing is known: they have neither Dawnwatch nor Attune, or have not been on since.")
	local rows, steps = {}, {}
	for _, def in ipairs(defs) do
		if #rows >= BAR_ROWS then break end
		local pct = info and info.pct[def.id] or nil
		local step = info and ns.Attunements.NextText(picked.member.name, def.id)
		rows[#rows + 1] = { label = def.short ~= "" and def.short or def.name, value = pct or 0, text = pct and (pct .. "%") or "?",
			colour = pct and pct >= 100 and { 0.20, 0.55, 0.20 } or nil, tip = def.name .. (step and ("\nNext: " .. step) or (pct and pct >= 100 and "\nAttuned." or "")) }
		if pct and pct > 0 and pct < 100 and step then steps[#steps + 1] = (def.short ~= "" and def.short or def.name) .. " " .. pct .. "%: " .. step end
	end
	bars:SetData(rows, 100)
	nextText:SetText(#steps > 0 and ("|cff9a2a12Next steps|r\n" .. table.concat(steps, "\n", 1, math.min(#steps, 8))) or (info and "Nothing on the way." or ""))
end

------------------------------------------------------------------------------------------------------------
-- Table

local function TableRow(row)
	row.name = Kit.Text(row, 11, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.name:SetWidth(126)
	row.cells = {}
	for index = 1, MOST_COLUMNS do
		local cell = row:CreateTexture(nil, "ARTWORK")
		cell:SetHeight(14)
		local text = Kit.Text(row, 10, "text", "CENTER")
		row.cells[index] = { fill = cell, text = text }
	end
end

local function TableFill(row, item)
	row.name:SetText(Coloured(item.member.name))
	local wide = Kit.Size(row)
	local each = math.max(18, math.floor((wide - 134) / math.max(1, #item.defs)))
	for index, cell in ipairs(row.cells) do
		local def = item.defs[index]
		cell.fill:SetShown(def ~= nil)
		cell.text:SetShown(def ~= nil)
		if def then
			cell.fill:ClearAllPoints()
			cell.fill:SetPoint("LEFT", row, "LEFT", 132 + (index - 1) * each, 0)
			cell.fill:SetWidth(each - 3)
			cell.text:ClearAllPoints()
			cell.text:SetPoint("CENTER", cell.fill, "CENTER", 0, 0)
			cell.text:SetWidth(each - 3)
			local pct = item.info and item.info.pct[def.id] or nil
			if not pct then
				Kit.Paint(cell.fill, { 0.40, 0.30, 0.20, 0.08 })
				cell.text:SetText("")
			elseif pct >= 100 then
				Kit.Paint(cell.fill, { 0.20, 0.55, 0.20, 0.85 })
				cell.text:SetText("|cffffffffok|r")
			else
				local share = pct / 100
				Kit.Paint(cell.fill, { 0.95 - 0.20 * share, 0.80 - 0.35 * share, 0.40 - 0.30 * share, 0.25 + 0.55 * share })
				cell.text:SetText(pct > 0 and (pct .. "%") or "0")
			end
		end
	end
end

------------------------------------------------------------------------------------------------------------

local function Draw()
	if not page then return end
	ns.Attunements.Again()
	ns.Attunements.Ask()
	local mode = view:Get()
	list:SetShown(mode == "attunement")
	for _, widget in ipairs({ members, card }) do widget:SetShown(mode == "member") end
	table_:SetShown(mode == "table")
	for _, head in ipairs(heads) do head:SetShown(false) end -- (the table's own draw shows those it needs)
	share:Set(Store.Setting("shareAttune") ~= false)

	local keep = Keep()
	local defs = ns.Attunements.List(SHOW[which:Get()])
	local empty
	if Store.Setting("useAttune") == false and ns.Bridges.HasAttune() then
		empty = "Reading Attune is switched off (Settings, Other addons). What guildmates tell still shows here."
	elseif not ns.Attunements.FromAttune() then
		empty = "Attune is not installed here, and no guildmate has told their attunements yet.\n\nGuildmates who run Attune with Dawnwatch tell theirs: they show here once one of them is on. Install Attune to see your own."
	else
		empty = "Attune lists no attunements here."
	end
	local known, total = 0, 0
	for _, member in ipairs(ns.Roster.List()) do
		if keep(member) then
			total = total + 1
			if ns.Attunements.Of(member.name) then known = known + 1 end
		end
	end
	if mode == "attunement" then
		local items = {}
		for _, def in ipairs(defs) do items[#items + 1] = { key = def.id, def = def, cover = ns.Attunements.Coverage(def.id, keep), still = true } end
		list:SetItems(items, empty)
	else
		local rows = {}
		for _, member in ipairs(ns.Roster.List()) do
			if keep(member) then
				local info = ns.Attunements.Of(member.name)
				local done = 0
				for _, def in ipairs(defs) do
					if info and (info.pct[def.id] or 0) >= 100 then done = done + 1 end
				end
				rows[#rows + 1] = { key = member.name, member = member, info = info, done = done, of = #defs, defs = defs }
			end
		end
		table.sort(rows, function(a, b)
			if (a.info ~= nil) ~= (b.info ~= nil) then return a.info ~= nil end
			if a.done ~= b.done then return a.done > b.done end
			return a.member.name < b.member.name
		end)
		if mode == "member" then
			members:SetItems(rows, #defs > 0 and "Nobody here." or empty)
			if not members:Selected() and rows[1] then members:Select(rows[1].key) end
			DrawCard()
		else
			for index = 1, MOST_COLUMNS do
				local def = defs[index]
				heads[index]:SetShown(def ~= nil)
				if def then heads[index]:SetText(def.short ~= "" and def.short or U.Letters(def.name, 6)) end
			end
			local wide = Kit.Size(table_)
			local each = math.max(18, math.floor((wide - 10 - 134) / math.max(1, math.min(#defs, MOST_COLUMNS))))
			for index = 1, MOST_COLUMNS do
				heads[index]:ClearAllPoints()
				heads[index]:SetPoint("BOTTOMLEFT", table_, "TOPLEFT", 4 + 132 + (index - 1) * each, 2)
				heads[index]:SetWidth(each - 3)
			end
			table_:SetItems(rows, #defs > 0 and "Nobody here." or empty)
		end
	end
	if #defs > 0 and not ns.Attunements.FromAttune() then
		summary:SetText("Without Attune here: what " .. known .. " guildmates with Attune told. Install Attune to see your own progress too.")
	elseif #defs > 0 then
		summary:SetText("Known for " .. known .. " of " .. total .. " guildmates: from their own Dawnwatch, Attune's survey, or their quests.")
	else
		summary:SetText("")
	end
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heading = Kit.Title(Kit.Text(frame, 17, "goldHi"), 17)
	heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
	heading:SetText("Attunements")
	who = Kit.Choice(frame, 150, { { "all", "Everyone" }, { "max", "Level 55 and up" }, { "known", "Only those known" } }, function() Draw() end)
	who:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -2)
	Kit.Tip(who, "Whom", "Everyone, those of level 55 and up, only those whose attunements are known, or one raid team.")
	which = Kit.Choice(frame, 150, { { "raids", "Raids and keys" }, { "dungeons", "Dungeon quests" }, { "all", "Everything" } }, function() Draw() end)
	which:SetPoint("RIGHT", who, "LEFT", -6, 0)
	view = Kit.Choice(frame, 140, { { "attunement", "By attunement" }, { "member", "By member" }, { "table", "Table" } }, function() Draw() end)
	view:SetPoint("RIGHT", which, "LEFT", -6, 0)
	Kit.Tip(view, "How to look", "By attunement: who is attuned and who is on the way. By member: one member's every attunement and next step. Table: everyone against every attunement.")
	summary = Kit.Text(frame, 11, "dim")
	summary:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -26)
	summary:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -186, -26)
	share = Kit.Check(frame, "Share mine", function(value) Store.Set("shareAttune", value) end)
	share:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -80, -25)
	Kit.Tip(share, "Share my attunements", "Your Dawnwatch tells the guild what Attune knows of this character (or, without Attune, which attunement quests you have done), so guildmates see where you stand. A guildmate with neither Dawnwatch nor Attune cannot be seen.")

	list = Kit.List(frame, width, height - 44, 46, Row, Fill)
	ns.Hub.Grow(list, frame, 0, 44, width, height - 44, true, true)
	list.menuTitle = function(item) return item.def.name end
	list.onMenu = function(item, entries)
		for index = 1, math.min(#item.cover.going, 6) do
			local name = item.cover.going[index].name
			if name ~= ns.Me() then
				entries[#entries + 1] = { text = "Whisper " .. name .. " (" .. item.cover.going[index].pct .. "%)", disabled = not ns.Roster.IsOnline(name),
					func = function() ns.Roster.Whisper(name, "") end }
			end
		end
	end

	members = Kit.List(frame, 280, height - 44, 34, MemberRow, MemberFill)
	ns.Hub.Grow(members, frame, 0, 44, 280, height - 44, false, true)
	members.onSelect = function() DrawCard() end
	members.selectWord = function() return "Show Their Attunements" end
	members.menuTitle = function(item) return item.member.name end
	members.onMenu = function(item, entries)
		if item.member.name ~= ns.Me() then
			entries[#entries + 1] = { text = "Whisper", disabled = not item.member.online, func = function() ns.Roster.Whisper(item.member.name, "") end }
		end
	end
	card = Kit.Panel(frame, C.panel)
	card:SetSize(width - 288, height - 44)
	ns.Hub.Grow(card, frame, 288, 44, width - 288, height - 44, true, true)
	cardTitle = Kit.Title(Kit.Text(card, 16, "goldHi"), 16)
	cardTitle:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -9)
	cardSub = Kit.Text(card, 11, "dim")
	cardSub:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -30)
	cardSub:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -30)
	bars = Kit.Bars(card, width - 308, 16, BAR_ROWS, 90)
	bars:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -50)
	bars:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -50)
	nextText = Kit.Text(card, 11, "text")
	nextText:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 10, 10)
	nextText:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 10)
	nextText:SetHeight(110)
	nextText:SetWordWrap(true)
	nextText:SetJustifyV("BOTTOM")

	table_ = Kit.List(frame, width, height - 62, 20, TableRow, TableFill)
	ns.Hub.Grow(table_, frame, 0, 62, width, height - 62, true, true)
	table_.menuTitle = function(item) return item.member.name end
	table_.onMenu = function(item, entries)
		entries[#entries + 1] = { text = "Their Attunements", func = function()
			view:Set("member")
			members:Select(item.member.name)
			Draw()
		end }
	end
	table_.onResize = function() Draw() end
	heads = {}
	for index = 1, MOST_COLUMNS do
		heads[index] = Kit.Text(frame, 10, "gold", "CENTER")
		heads[index]:SetWordWrap(false)
	end
	members:Hide()
	card:Hide()
	table_:Hide()
end

ns.Hub.AddTab({ key = "attunements", title = "Attunements", section = "character", order = 3, build = Build, refresh = Draw })
for _, signal in ipairs({ "ROSTER_CHANGED", "BRIDGES_CHANGED", "ATTUNEMENTS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("attunements") end)
end
ns.Listen("SETTING_CHANGED", function(key)
	if key == "shareAttune" then
		ns.Hub.Refresh("attunements")
		if ns.Store.Setting("shareAttune") then ns.Attunements.TellSoon(2) end
	end
end)
