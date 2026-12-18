-- Dawnwatch: the Versions page (0.18.2), for officers with developer mode on (Settings). Which Dawnwatch every
-- guildmate runs, how many run each version, and the guild's word on the version on CurseForge, with the address
-- to update from and a message of the day (Features\Versions.lua). Since 0.40.1 that word comes by itself too, from
-- guildmates' copies packed for a release.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local page, list, counts, never, mine, version, link, motd, status

local function Say(text, colour)
	status:SetText(text or "")
	Kit.Colour(status, colour or "dim")
end

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.name:SetWidth(170)
	row.ver = Kit.Text(row, 12, "text")
	row.ver:SetPoint("LEFT", row, "LEFT", 180, 0)
	row.ver:SetWidth(90)
	row.seen = Kit.Text(row, 10, "dim", "RIGHT")
	row.seen:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.seen:SetWidth(150)
end

local function Fill(row, item)
	local entry = item.entry
	row.name:SetText(U.ClassText(entry.class, entry.name) .. (entry.online and "" or " |cff888888(off)|r"))
	row.ver:SetText(entry.ver and ((entry.behind and "|cff9a2a12" or "") .. entry.ver .. (entry.behind and "  old|r" or "")) or "|cff888888none heard|r")
	row.seen:SetText(entry.name == ns.Me() and "you" or (entry.seen and ("heard " .. U.Since(ns.Now() - entry.seen)) or ""))
end

local function Draw()
	if not page then return end
	local items = {}
	for _, entry in ipairs(ns.Versions.List()) do items[#items + 1] = { key = entry.name, entry = entry } end
	list:SetItems(items, "Nobody in the guild roster yet.")
	local byVersion, none = ns.Versions.Counts()
	local release = ns.Versions.Release()
	local newest, by, fromCopy = ns.Versions.Newest()
	local rows = {}
	for index = 1, math.min(#byVersion, 7) do
		local entry = byVersion[index]
		local behind = newest and ns.Versions.Compare(entry.ver, newest) < 0
		rows[#rows + 1] = { label = entry.ver, value = entry.count, colour = behind and { 0.62, 0.10, 0.08 } or { 0.20, 0.55, 0.20 } }
	end
	counts:SetData(rows)
	never:SetText(none .. " never heard: no Dawnwatch, or not on since it came (Ask Everyone asks those online).")
	-- 0.40.1 : the newest of the officers' word and the released copies heard (Features\Versions.lua)
	local whose = fromCopy and ((by == ns.Me() and "your copy" or ((by or "a guildmate") .. "'s copy")) .. " from there")
		or ("said by " .. (by or "an officer"))
	mine:SetText("You run " .. ns.VERSION .. (ns.RELEASED and " from CurseForge" or ", not from CurseForge") .. ". "
		.. (newest and ("On CurseForge: " .. newest .. ", " .. whose .. ".") or "Nobody has said which version is on CurseForge yet."))
	if not version:HasFocus() and version:GetText() == "" then version:SetText(release.version or ns.VERSION) end
	if not link:HasFocus() and link:GetText() == "" then link:SetText(release.link or "") end
	if not motd:HasFocus() and motd:GetText() == "" then motd:SetText(release.motd or "") end
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local heads = { { "Guildmate", 8 }, { "Dawnwatch", 182 } }
	for _, head in ipairs(heads) do
		local text = Kit.Heading(frame, head[1])
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", head[2], -2)
	end
	list = Kit.List(frame, 440, height - 18, 22, Row, Fill)
	ns.Hub.Grow(list, frame, 0, 18, 440, height - 18, false, true)
	list.menuTitle = function(item) return item.entry.name end
	list.onMenu = function(item, entries)
		local entry = item.entry
		if entry.name == ns.Me() then return end
		local release = ns.Versions.Release()
		entries[#entries + 1] = { text = "Whisper: Please Update", disabled = not entry.online or not entry.behind, func = function()
			ns.Roster.Whisper(entry.name, "Your Dawnwatch is " .. entry.ver .. "; " .. (ns.Versions.Newest() or ns.VERSION) .. " is out" .. ((release.link or "") ~= "" and (": " .. release.link) or " on CurseForge") .. ". Restart the game after updating.")
		end }
		entries[#entries + 1] = { text = "Whisper", disabled = not entry.online, func = function() ns.Roster.Whisper(entry.name, "") end }
	end

	local right = Kit.Panel(frame, C.panel)
	right:SetSize(width - 448, height)
	ns.Hub.Grow(right, frame, 448, 0, width - 448, height, true, true)
	local inner = width - 448 - 20
	local head = Kit.Heading(right, "How many run each version")
	head:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	counts = Kit.Bars(right, inner, 18, 7, 80)
	counts:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
	counts:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -28)
	never = Kit.Text(right, 10, "dim")
	never:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -156)
	never:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -156)
	never:SetHeight(26)
	never:SetWordWrap(true)
	local ask = Kit.Button(right, "Ask Everyone Now", 150, 22, "plain")
	ask:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -184)
	ask:SetScript("OnClick", function()
		ns.Versions.AskAll()
		Say("Asked. Guildmates online with Dawnwatch answer within half a minute.", "good")
	end)
	Kit.Tip(ask, "Ask everyone", "Sends your hello and asks for one back: every guildmate online with Dawnwatch answers with their version.")

	local releaseHead = Kit.Heading(right, "On CurseForge")
	releaseHead:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -218)
	mine = Kit.Text(right, 11, "text")
	mine:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -236)
	mine:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -236)
	mine:SetHeight(28)
	mine:SetWordWrap(true)
	mine:SetJustifyV("TOP")
	local function Field(label, y, tag, hint, letters)
		local text = Kit.Text(right, 11, "dim")
		text:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y - 4)
		text:SetText(label)
		local box = Kit.Edit(right, inner - 70, 20, tag, hint, letters)
		box:SetPoint("TOPLEFT", right, "TOPLEFT", 80, y)
		return box
	end
	version = Field("Version", -268, "release-version", "e.g. 0.18.2", 16)
	link = Field("Address", -292, "release-link", "the CurseForge page, to copy", 90)
	motd = Field("Message", -316, "release-motd", "message of the day (optional)", 160)
	local tell = Kit.Button(right, "Tell the Guild", 130, 24, "gold")
	tell:SetPoint("TOPLEFT", right, "TOPLEFT", 80, -342)
	tell:SetScript("OnClick", function()
		version:ClearFocus()
		link:ClearFocus()
		motd:ClearFocus()
		local ok, why = ns.Versions.Set({ version = version:GetText(), link = link:GetText(), motd = motd:GetText() })
		Say(ok and "Told. Everyone with Dawnwatch older than that is asked to update when they log in." or why, ok and "good" or "bad")
	end)
	Kit.Tip(tell, "Tell the guild", "Type a version's number here to say it is on CurseForge. Every Dawnwatch older than it (from 0.18.2 on) says so at login, in chat and on Home, with the address; the message of the day is printed with it. Officers repeat it to whoever logs in later. Since 0.40.1 this happens by itself: a guildmate's copy from CurseForge tells its version, and an officer's Dawnwatch passes it on.")
	status = Kit.Text(right, 11, "dim")
	status:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 10, 8)
	status:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -10, 8)
	status:SetHeight(30)
	status:SetWordWrap(true)
	Say("Only versions from 0.18.2 on show the update notice; older ones still tell their version here.")
end

ns.Hub.AddTab({ key = "versions", title = "Versions", section = "officers", order = 2, build = Build, refresh = Draw,
	visible = function() return ns.Versions.Shown() end })
for _, signal in ipairs({ "ROSTER_CHANGED", "RELEASE_CHANGED", "OFFICERS_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("versions") end)
end
ns.Listen("SETTING_CHANGED", function(key)
	if key == "devMode" then ns.Hub.Refresh() end
end)
