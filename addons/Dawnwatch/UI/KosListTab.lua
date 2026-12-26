-- Dawnwatch: the KOS List page (Rally section, 0.46.0) : every enemy on the guild's kill-on-sight lists, the player's
-- own and guildmates' (Spy.AllKos), one line each with everyone who marked them. Asked for on 2026-12-25 : "is there a
-- place where we can see all kos marked by the guild?" There was none : Watch only shows whom the player has seen.
local ADDON, ns = ...

local Config, U, Kit, Geo = ns.Config, ns.Util, ns.Kit, ns.Geo

local page, search, order, count, list, mark, why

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
	row.name:SetText(U.ClassText(entry.class, entry.name) .. (U.ClassName(entry.class) and ("  |cff8a8078" .. U.ClassName(entry.class) .. "|r") or ""))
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
	local all, items, find = ns.Spy.AllKos(), {}, U.Trim(search:GetText())
	for _, entry in ipairs(all) do
		local words = entry.name .. " " .. (U.ClassName(entry.class) or "")
		for _, one in ipairs(entry.marks) do words = words .. " " .. one.by .. " " .. one.reason end
		if (order:Get() ~= "mine" or entry.mine) and (find == "" or U.Contains(words, find)) then items[#items + 1] = { key = entry.name, entry = entry } end
	end
	if order:Get() == "marks" then
		table.sort(items, function(a, b)
			if #a.entry.marks ~= #b.entry.marks then return #a.entry.marks > #b.entry.marks end
			return a.entry.name < b.entry.name
		end)
	elseif order:Get() == "name" then
		table.sort(items, function(a, b) return a.entry.name < b.entry.name end)
	end
	list:SetItems(items, #all > 0 and "Nobody on the list fits." or "Nobody is marked kill on sight.\n\nPick an enemy on the Watch page, or type /dw kos Name Surname: reason")
	count:SetText(#items == #all and (#all .. " marked") or (#items .. " of " .. #all))
	Buttons()
end

local function Build(frame)
	page = frame
	search = Kit.Edit(frame, 230, 22, "kos-search", "find an enemy, a guildmate, a reason", 40)
	search:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, 0)
	search.dwOnChange = Draw
	order = Kit.Choice(frame, 150, { { "new", "Newest first" }, { "marks", "Most marked first" }, { "name", "By name" }, { "mine", "Only my marks" } }, Draw)
	order:SetPoint("LEFT", search, "RIGHT", 8, 0)
	count = Kit.Text(frame, 11, "dim")
	count:SetPoint("LEFT", order, "RIGHT", 10, 0)
	count:SetWidth(110)
	local board = Kit.Button(frame, "KOS Leaderboard", 130, 22, "plain")
	board:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	board:SetScript("OnClick", function() ns.Fire("OPEN_KOSBOARD") end)
	for _, head in ipairs({ { "Enemy", 8 }, { "Marked by", 236 }, { "Why", 432 } }) do
		local text = Kit.Heading(frame, head[1])
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", head[2] + 4, -32)
	end
	list = Kit.List(frame, ns.Hub.PAGE_WIDTH, 300, 24, Row, Fill)
	Kit.Stretch(list, frame, 0, 48, 0, 36)
	list.onSelect = Buttons
	local note = Kit.Text(frame, 11, "dim")
	note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 8)
	note:SetWidth(400)
	note:SetText("Everyone shares their newest " .. Config.KOS_SHARED .. " marks; a guildmate's mark lasts 30 days.")
	mark = Kit.Button(frame, "Add to My List", 116, 24, "plain")
	mark:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 3)
	mark:SetScript("OnClick", function()
		local picked = list:Selected()
		if not picked then return end
		if picked.entry.mine then
			ns.Spy.Unkos(picked.entry.name)
		else
			local ok, problem = ns.Spy.Kos(picked.entry.name, why:GetText())
			if not ok then return ns.Print(problem) end
			why:SetText("")
			why:ClearFocus()
		end
	end)
	Kit.Tip(mark, "My kill-on-sight list", "Puts the enemy on your own list too, or takes them off it. Guildmates' marks are theirs to remove.")
	why = Kit.Edit(frame, 190, 22, "kos-list-reason", "why (optional)", Config.KOS_REASON)
	why:SetPoint("RIGHT", mark, "LEFT", -8, 0)
end

ns.Hub.AddTab({ key = "koslist", title = "KOS List", section = "rally", order = 3, build = Build, refresh = Draw,
	about = "Every enemy the guild has marked kill on sight: who marked them, why and when." })

for _, signal in ipairs({ "KOS_CHANGED", "WATCH_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("koslist") end)
end
