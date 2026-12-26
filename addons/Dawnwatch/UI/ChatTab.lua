-- Dawnwatch: the Guild Chat page. What was said, oldest at the top and newest at the bottom, each line with
-- its time and its sender in class colour, long lines wrapped. The mouse wheel goes back ; new lines keep
-- the view at the bottom unless the player has scrolled up, and then a small marker counts them.
-- The box at the bottom says a line on Enter. A click on a sender's name drafts a whisper.
--
-- A line is one text that wraps by itself, so the lines are stacked from the bottom up, each sitting on the
-- one below, and as many are shown as the page has room for.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local ROWS = 90           -- more lines than ever fit, in the tallest window
local GAP, PAD, STEP = 3, 8, 3
local GREY, GOLD = "|cff8a8078", "|cffc9a24b"
local HINT = "Enter says it in guild chat. Click a name to whisper, an item to see it. The mouse wheel goes back."

local page, view, rows, empty, input, status, marker, measure, track
local room = 0            -- the height the lines have
local offset, unseen = 0, 0   -- lines below the bottom edge of the view ; how many of those arrived since
local top                 -- the oldest line on screen, by its place in the list

local function Stamp(at)
	local day = Compat.DateText("%Y%m%d", at)
	if day and day == Compat.DateText("%Y%m%d", ns.Now()) then return Compat.DateText("%H:%M", at) or "" end
	return Compat.DateText("%d %b %H:%M", at) or ""
end

local function Width(text)
	measure:SetText(text)
	local width = measure:GetStringWidth()
	return type(width) == "number" and width or 0
end

local function Layout()
	local lines = ns.Chat.Lines()
	local total = #lines
	offset = math.max(0, math.min(offset, total - 1))
	unseen = math.min(unseen, offset)
	local used, full = 0, false
	top = nil
	for slot = 1, ROWS do
		local row, index = rows[slot], total - offset - slot + 1
		local line = not full and lines[index] or nil
		if line then
			local member = ns.Roster.Get(line.who)
			local stamp = Stamp(line.at)
			local name = member and U.ClassText(member.class, line.who) or (GOLD .. line.who .. "|r")
			row.text:SetText(GREY .. stamp .. "|r " .. name .. (line.discord and (" " .. GREY .. "(Discord)|r") or "") .. ": " .. line.text)
			local height = row.text:GetStringHeight()
			height = type(height) == "number" and height > 0 and height or 12
			if slot > 1 and used + GAP + height > room then
				full, line = true, nil
			else
				used = used + (slot > 1 and GAP or 0) + height
				top = index
				row.text:Show()
				-- the name is the first thing after the time, on the first line : a button lies over it
				if line.who ~= ns.Me() and not line.discord then
					row.who.dwWho = line.who
					row.who:SetSize(math.max(Width(line.who), 10), 14)
					row.who:ClearAllPoints()
					row.who:SetPoint("TOPLEFT", row.text, "TOPLEFT", Width(stamp .. " "), 1)
					Kit.Tip(row.who, line.who, "Click to draft a whisper.")
					row.who:Show()
				else
					row.who:Hide()
				end
			end
		end
		if not line then
			row.text:Hide()
			row.who:Hide()
		end
	end
	-- where the view is in the whole of it, as a bar at the right
	local shown = top and (total - offset - top + 1) or 0
	if total > shown and shown > 0 then
		local span = room
		local size = math.max(14, span * shown / total)
		track:SetHeight(size)
		track:ClearAllPoints()
		track:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -2, PAD + (span - size) * offset / (total - shown))
		track:Show()
	else
		track:Hide()
	end
end

local function Draw()
	if not view then return end
	Layout()
	local count = #ns.Chat.Lines()
	empty:SetText(ns.Guild() and "Nothing said yet.\n\nGuild chat shows here as it comes in while you are online, and is still here after a reload."
		or "You are not in a guild.")
	empty:SetShown(count == 0)
	marker:SetLabel(unseen .. " new")
	marker:SetShown(unseen > 0)
end

local function Say(sentence, colour)
	status:SetText(sentence or HINT)
	Kit.Colour(status, sentence and colour or "dim")
end

local function Submit()
	local result, why, sentence = ns.Chat.Send(input:GetText())
	if result then
		input:SetText("")
		offset, unseen = 0, 0 -- what the player just said belongs in view
	end
	-- the box keeps the keyboard for the next line ; not when the game's own chat box has taken it, and an
	-- empty Enter lets go of it, as in the game's chat
	if result == "sent" or (not result and why ~= "empty") then input:SetFocus() end
	if result or why ~= "empty" then Say(sentence, result and "warn" or "bad") end
	Draw()
end

local function Wheel(_, delta)
	if type(delta) ~= "number" or Compat.IsSecret(delta) then return end
	local steps = STEP * math.min(math.abs(delta), 100)
	if delta > 0 then
		-- back, a line at a time, and no further than the oldest line
		for _ = 1, steps do
			if not top or top <= 1 then break end
			offset = offset + 1
			Layout()
		end
	else
		offset = math.max(0, offset - steps)
	end
	Draw()
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	view = Kit.Panel(page, C.inset, C.goldDim)
	view:SetSize(width, height - 54)
	view:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	view.dwTag = "chat-view"
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", Wheel)
	-- the links in what was said : pointed at, the game's tooltip ; clicked, the item's own window (as in the game's
	-- chat) ; shift-clicked, into the chat line (0.18.5 ; the user : "let linked itemms be clicked on in guild chat")
	Kit.Links(view, true)
	room = height - 54 - 2 * PAD
	track = view:CreateTexture(nil, "ARTWORK")
	track:SetWidth(3)
	Kit.Paint(track, C.gold)
	track:Hide()
	measure = Kit.Text(view, 12, "text")
	measure:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
	measure:Hide()

	rows = {}
	for slot = 1, ROWS do
		local row = {}
		row.text = Kit.Text(view, 12, "text")
		row.text:SetWidth(width - 2 * PAD - 8)
		row.text:SetWordWrap(true)
		row.text:SetJustifyV("TOP")
		if slot == 1 then
			row.text:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", PAD, PAD)
		else
			row.text:SetPoint("BOTTOMLEFT", rows[slot - 1].text, "TOPLEFT", 0, GAP)
		end
		row.text:Hide()
		row.who = CreateFrame("Button", nil, view)
		row.who.dwLine = row.who:CreateTexture(nil, "ARTWORK")
		row.who.dwLine:SetPoint("BOTTOMLEFT", row.who, "BOTTOMLEFT", 0, 0)
		row.who.dwLine:SetPoint("BOTTOMRIGHT", row.who, "BOTTOMRIGHT", 0, 0)
		row.who.dwLine:SetHeight(1)
		Kit.Paint(row.who.dwLine, C.goldHi)
		row.who.dwLine:Hide()
		row.who:SetScript("OnEnter", function(self) self.dwLine:Show() end)
		row.who:SetScript("OnLeave", function(self) self.dwLine:Hide() end)
		row.who:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row.who:SetScript("OnClick", function(self, mouse)
			local who = self.dwWho
			if not who then return end
			if mouse ~= "RightButton" then return ns.Roster.Whisper(who, "") end
			local away = who == ns.Me() or not ns.Roster.IsOnline(who)
			Kit.Menu(who, {
				{ text = "Whisper", disabled = away, func = function() ns.Roster.Whisper(who, "") end },
				{ text = "Invite to Group", disabled = away, func = function()
					local ok, why = ns.Roster.Invite(who)
					if not ok then ns.Print(why) end
				end },
				{ text = "Their Recipes", func = function() ns.Fire("OPEN_ARTISANS", "", who) end },
			})
		end)
		row.who:Hide()
		rows[slot] = row
	end

	empty = Kit.Text(view, 12, "dim", "CENTER")
	empty:SetPoint("CENTER", view, "CENTER", 0, 0)
	empty:SetWidth(width - 80)
	empty:SetWordWrap(true)

	marker = Kit.Button(view, "", 74, 20, "gold")
	marker:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -12, 6)
	marker:SetScript("OnClick", function()
		offset, unseen = 0, 0
		Draw()
	end)
	Kit.Tip(marker, "New lines", "Said since you scrolled up. Click to go to the newest.")
	marker:Hide()

	status = Kit.Text(page, 11, "dim")
	status:SetPoint("TOPLEFT", view, "BOTTOMLEFT", 2, -5)
	status:SetWidth(width - 4)
	Say()

	input = Kit.Edit(page, width - 88, 24, "chat-input", "say something to the guild", ns.Chat.MAX_BYTES)
	input:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
	input.dwOnEnter = Submit
	local send = Kit.Button(page, "Send", 80, 24, "gold")
	send:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
	send:SetScript("OnClick", Submit)
	Kit.Tip(send, "Send", "Says your line in guild chat, the same as typing it after /g.")

	-- a bigger window : more lines in view, longer lines, a longer box to type in
	Kit.Stretch(view, page, 0, 0, 0, 54)
	input:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -88, 0)
	status:SetPoint("TOPRIGHT", view, "BOTTOMRIGHT", -2, -5)
	view:SetScript("OnSizeChanged", function()
		local wide, tall = Kit.Size(view)
		if wide <= 0 or tall <= 0 then return end
		room = tall - 2 * PAD
		for _, row in ipairs(rows) do row.text:SetWidth(wide - 2 * PAD - 8) end
		empty:SetWidth(math.max(60, wide - 80))
		Draw()
	end)
end

ns.Hub.AddTab({ key = "chat", title = "Guild Chat", section = "guild", order = 2, build = Build, refresh = Draw })

ns.Listen("CHAT_CHANGED", function(line)
	if not line then
		offset, unseen = 0, 0 -- another guild's chat, or the list was read anew
	elseif offset > 0 then
		offset, unseen = offset + 1, unseen + 1 -- the view stays on what the player is reading
	end
	ns.Hub.Refresh("chat")
end)
-- class colours come with the roster
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("chat") end)
ns.Listen("CHAT_REFUSED", function(text, sentence)
	if not input then return end
	if input:GetText() == "" then input:SetText(text) end
	Say(sentence, "bad")
end)
