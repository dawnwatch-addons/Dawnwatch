-- Dawnwatch: the KOS List page (Rally section, 0.46.0) : every enemy on the guild's kill-on-sight lists, the player's
-- own and guildmates' (Spy.AllKos), one line each with everyone who marked them. Asked for on 2026-12-25 : "is there a
-- place where we can see all kos marked by the guild?" There was none : Watch only shows whom the player has seen.
local ADDON, ns = ...

local Config, U, Kit, Geo = ns.Config, ns.Util, ns.Kit, ns.Geo

local page, search, show, order, count, list, mark, why, guildName, guildWhy, markGuild

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.name:SetWidth(220)
	row.by = Kit.Text(row, 12, "text")
	row.by:SetPoint("LEFT", row, "LEFT", 236, 0)
	row.by:SetWidth(190)
	row.why = Kit.Text(row, 11, "dim")
	row.why:SetPoint("LEFT", row, "LEFT", 432, 0)
	row.why:SetPoint("RIGHT", row, "RIGHT", -112, 0)
	row.at = Kit.Text(row, 11, "dim", "RIGHT")
	row.at:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.at:SetWidth(100)
end

local function By(entry)
	local first = entry.marks[1].by == ns.Me() and "you" or entry.marks[1].by
	return #entry.marks == 1 and first or (first .. " and " .. (#entry.marks - 1) .. " more")
end

local function Fill(row, item)
	local entry = item.entry
	row.name:SetText(entry.guild and ("|cffff6a5a<" .. entry.name .. ">|r  |cff8a8078whole guild|r") or U.ClassText(entry.class, entry.name) .. (U.ClassName(entry.class) and ("  |cff8a8078" .. U.ClassName(entry.class) .. "|r") or ""))
	row.by:SetText(By(entry))
	row.why:SetText(entry.reason)
	row.at:SetText(U.Since(ns.Now() - entry.at))
	Kit.Tip(row, entry.name, function()
		local lines = {}
		for index, one in ipairs(entry.marks) do
			if index > 8 then
				lines[#lines + 1] = { "and " .. (#entry.marks - 8) .. " more", "dim" }
				break
			end
			lines[#lines + 1] = (one.by == ns.Me() and "You" or one.by) .. ", " .. U.Since(ns.Now() - one.at) .. (one.reason ~= "" and (": " .. one.reason) or "")
		end
		if entry.guild then
			lines[#lines + 1] = { "Everyone in this guild counts as kill on sight. You have seen " .. entry.seen .. " of them.", "dim" }
			return lines
		end
		local theirs = ns.Spy.GuildOf(entry.name)
		if theirs then lines[#lines + 1] = "Guild: <" .. theirs .. ">" end
		local seen = ns.Watch.Get(entry.name)
		if seen and seen.last then
			lines[#lines + 1] = { "You last saw them " .. U.Since(ns.Now() - seen.last) .. (seen.map and (" at " .. Geo.Describe({ map = seen.map, x = seen.x, y = seen.y })) or "")
				.. ". Won " .. (seen.wins or 0) .. ", lost " .. (seen.deaths or 0) .. ".", "dim" }
		end
		return lines
	end)
end

local function Buttons()
	local picked = list:Selected()
	mark:SetOn(picked ~= nil)
	mark:SetLabel(picked and picked.entry.mine and "Off My List" or "Add to My List")
	why:SetShown(picked ~= nil and not picked.entry.mine)
end

local function Draw()
	if not page then return end
	local all, items, find = {}, {}, U.Trim(search:GetText())
	if show:Get() ~= "g" then for _, entry in ipairs(ns.Spy.AllKos()) do all[#all + 1] = entry end end
	if show:Get() ~= "p" then for _, entry in ipairs(ns.Spy.AllKosGuilds()) do all[#all + 1] = entry end end
	table.sort(all, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	for _, entry in ipairs(all) do
		local words = entry.name .. " " .. (U.ClassName(entry.class) or "")
		for _, one in ipairs(entry.marks) do words = words .. " " .. one.by .. " " .. one.reason end
		if (order:Get() ~= "mine" or entry.mine) and (find == "" or U.Contains(words, find)) then items[#items + 1] = { key = (entry.guild and "g:" or "p:") .. entry.name, entry = entry } end
	end
	if order:Get() == "marks" then
		table.sort(items, function(a, b)
			if #a.entry.marks ~= #b.entry.marks then return #a.entry.marks > #b.entry.marks end
			return a.entry.name < b.entry.name
		end)
	elseif order:Get() == "name" then
		table.sort(items, function(a, b) return a.entry.name < b.entry.name end)
	end
	list:SetItems(items, #all > 0 and "Nobody on the list fits." or show:Get() == "g" and "No guild is marked kill on sight.\n\nType its name below, or right-click one of theirs." or "Nobody is marked kill on sight.\n\nPick an enemy on the Watch page, or type /dw kos Name Surname: reason")
	count:SetText(#items == #all and (#all .. " marked") or (#items .. " of " .. #all))
	Buttons()
end

local function Build(frame)
	page = frame
	search = Kit.Edit(frame, 190, 22, "kos-search", "find a name or a reason", 40)
	search:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, 0)
	search.dwOnChange = Draw
	show = Kit.Choice(frame, 156, { { "", "Players and guilds" }, { "p", "Players" }, { "g", "Guilds" } }, Draw)
	show:SetPoint("LEFT", search, "RIGHT", 8, 0)
	order = Kit.Choice(frame, 150, { { "new", "Newest first" }, { "marks", "Most marked first" }, { "name", "By name" }, { "mine", "Only my marks" } }, Draw)
	order:SetPoint("LEFT", show, "RIGHT", 8, 0)
	count = Kit.Text(frame, 11, "dim")
	count:SetPoint("LEFT", order, "RIGHT", 10, 0)
	count:SetWidth(90)
	local board = Kit.Button(frame, "KOS Leaderboard", 130, 22, "plain")
	board:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	board:SetScript("OnClick", function() ns.Fire("OPEN_KOSBOARD") end)
	for _, head in ipairs({ { "Enemy", 8 }, { "Marked by", 236 }, { "Why", 432 } }) do
		local text = Kit.Heading(frame, head[1])
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", head[2] + 4, -32)
	end
	list = Kit.List(frame, ns.Hub.PAGE_WIDTH, 300, 24, Row, Fill)
	Kit.Stretch(list, frame, 0, 48, 0, 66)
	list.onSelect = Buttons
	local note = Kit.Text(frame, 11, "dim")
	note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 40)
	note:SetWidth(470)
	note:SetText("Everyone shares their newest " .. Config.KOS_SHARED .. " marks; a guildmate's mark lasts 30 days, on a guild 90.")
	mark = Kit.Button(frame, "Add to My List", 116, 24, "plain")
	mark:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 35)
	mark:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		local entry = picked.entry
		if entry.mine then
			if entry.guild then ns.Spy.UnkosGuild(entry.name) else ns.Spy.Unkos(entry.name) end
		else
			local ok, problem = (entry.guild and ns.Spy.KosGuild or ns.Spy.Kos)(entry.name, why:GetText())
			if not ok then return ns.Print(problem) end
			why:SetText("")
			why:ClearFocus()
		end
	end)
	Kit.Tip(mark, "My kill-on-sight list", "Puts the enemy or the guild on your own list too, or takes them off it. Guildmates' marks are theirs to remove.")
	why = Kit.Edit(frame, 190, 22, "kos-list-reason", "why (optional)", Config.KOS_REASON)
	why:SetPoint("RIGHT", mark, "LEFT", -8, 0)
	-- a whole guild (0.48.0)
	local whole = Kit.Text(frame, 12, "gold")
	whole:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 9)
	whole:SetWidth(134)
	whole:SetText("Mark a whole guild:")
	guildName = Kit.Edit(frame, 200, 22, "kos-guild", "the guild's name", 40)
	guildName:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 142, 4)
	guildWhy = Kit.Edit(frame, 220, 22, "kos-guild-reason", "why (optional)", Config.KOS_REASON)
	guildWhy:SetPoint("LEFT", guildName, "RIGHT", 8, 0)
	local function Mark()
		local ok, problem = ns.Spy.KosGuild(guildName:GetText(), guildWhy:GetText())
		if not ok then return ns.Print(problem) end
		for _, box in ipairs({ guildName, guildWhy }) do
			box:SetText("")
			box:ClearFocus()
		end
	end
	guildName.dwOnEnter, guildWhy.dwOnEnter = Mark, Mark
	markGuild = Kit.Button(frame, "Mark Guild", 116, 24, "crimson")
	markGuild:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 3)
	markGuild:SetScript("OnClick", Mark)
	Kit.Tip(markGuild, "Mark a whole guild", "Everyone in it counts as kill on sight for you, and for guildmates who count others' marks: the sound, the line in chat, and points on the board. "
		.. "Up to " .. Config.KOS_GUILDS .. " guilds. An enemy's guild is known once they have been in sight.  /dw kosguild <guild>: <reason>")
end

ns.Hub.AddTab({ key = "koslist", title = "KOS List", section = "rally", order = 3, build = Build, refresh = Draw,
	about = "Every enemy the guild has marked kill on sight: who marked them, why and when." })

for _, signal in ipairs({ "KOS_CHANGED", "WATCH_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("koslist") end)
end
