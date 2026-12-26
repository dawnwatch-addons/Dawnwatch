-- Dawnwatch: the Guild Info page (0.32.0), Officers section : what the game itself shows the whole guild, changed
-- from Dawnwatch (the user, 2026-12-11 : "need somewhere for officers to change the MOTD, news, etc that are
-- integrated in the default game").
--   * The message of the day : typed here, set by the game's own /gmotd. Addon code may not set it in this build
--     (C_GuildInfo.SetMOTD is restricted), and since 0.40.0 no macro runs it either (/gmotd is not one of the game's
--     secure slash commands : UI\GameButton.lua) : the window gives the /gmotd line to copy and send in chat.
--   * The guild's information : the game lets no addon and no slash command change it. Dawnwatch shows it, keeps a
--     draft to work on, copies it out and opens the game's guild window, where it is pasted in. Since 0.40.2 that
--     button presses the game's own guild micro button (UI\GameButton.lua, Overlay) : until 0.40.1 Dawnwatch called
--     ToggleGuildFrame itself, so the window ran as Dawnwatch's, and the game could then refuse its own Invite
--     Members (Core\Compat.lua, GuildWindowButton). In a fight the click says to press Shift+J.
--   * The guild's news : the game's own list ; a piece of it pinned to the top, or taken off, as the game's news
--     menu does (GuildNewsSetSticky), when the player's rank may set the message of the day.
local ADDON, ns = ...

local U, Kit, Compat = ns.Util, ns.Kit, ns.Compat
local C = Kit.C

local GuildInfo = ns.Part("GuildInfoTab")

local MOTD_LETTERS, INFO_LETTERS = 128, 500

local page, motdNow, motdBox, motdSet, infoNow, draft, count, copy, openGame, openSecure, news, pin, newsNote
local sentMotd -- what the player last set, until the game shows it
local shownMotd -- and what the game then showed

local function CanSee()
	return ns.Officers.Am() or Compat.CanEditMOTD() == true or Compat.CanEditGuildInfo() == true
end

local function Typed()
	return U.Clean(motdBox and motdBox:GetText() or "", MOTD_LETTERS)
end

local function NewsItems()
	local list = Compat.GuildNews()
	if not list then return nil end
	local items = {}
	for _, item in ipairs(list) do
		item.key = item.index
		items[#items + 1] = item
	end
	return items
end

local function NewsRow(row)
	row.pin = row:CreateTexture(nil, "OVERLAY")
	row.pin:SetSize(13, 11)
	row.pin:SetPoint("TOPLEFT", row, "TOPLEFT", 5, -6)
	row.text = Kit.Text(row, 11, "text")
	row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -4)
	row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.text:SetWordWrap(false)
	row.date = Kit.Text(row, 10, "dim")
	row.date:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -19)
	Kit.Tip(row, "Guild news", function(self)
		local item = self.item
		if not item then return "" end
		return { item.text, { item.sticky and "Pinned to the top of the game's guild news." or "", "gold" } }
	end)
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function NewsFill(row, item)
	row.text:SetText(item.text)
	row.date:SetText((item.day and item.month and MONTHS[item.month]) and (item.day .. " " .. MONTHS[item.month]) or "")
	row.pin:SetShown(item.sticky)
	-- the game's own mark for pinned news (Blizzard_FrameXML\GuildUtil.lua, icon_table.news)
	if item.sticky and Kit.Image(row.pin, "Interface\\GuildFrame\\GuildFrame") then
		row.pin:SetTexCoord(0.41406250, 0.42675781, 0.96875000, 0.99023438)
	end
end

local function PickedNews()
	local chosen = news and news:Selected()
	return chosen
end

local function Draw()
	if not page then return end
	-- the message of the day
	local now = Compat.GuildMOTD()
	motdNow:SetText(now and ("\"" .. now .. "\"") or "The guild has no message of the day.")
	Kit.Colour(motdNow, now and "text" or "dim")
	local canMotd = Compat.CanEditMOTD()
	-- an empty box sets nothing (clearing the message is rare : /gmotd alone in chat does it)
	motdSet:SetOn(canMotd ~= false and ns.Guild() ~= nil and Typed() ~= "")
	motdSet.dwWhy = canMotd == false and "Your rank cannot set the message of the day (the guild's rank settings in the game)."
		or (Typed() == "" and "Type the new message first, or Edit Current." or nil)

	-- the guild's information
	local info = Compat.GuildInfoText()
	infoNow:SetText(info and info ~= "" and info or "The guild's information is empty, or the game has not sent it yet.")
	Kit.Colour(infoNow, info and info ~= "" and "text" or "dim")
	local letters = #(draft:GetText() or "")
	count:SetText(letters .. " / " .. INFO_LETTERS .. " letters" .. (letters > INFO_LETTERS and ": the game keeps the first " .. INFO_LETTERS or ""))
	Kit.Colour(count, letters > INFO_LETTERS and "bad" or "dim")
	if openSecure then openSecure:Aim(Compat.GuildWindowButton(), "window") end

	-- the news
	local items = NewsItems()
	news:SetItems(items or {}, items and "No guild news yet." or "This client keeps no guild news.")
	local picked = PickedNews()
	local canPin = Compat.CanPinNews() and Compat.CanEditMOTD() == true
	pin:SetShown(items ~= nil)
	pin:SetOn(picked ~= nil and canPin)
	pin:SetLabel(picked and picked.sticky and "Unpin" or "Pin to the Top")
	newsNote:SetText(not items and "" or (canPin and "Pinned news stays at the top of the game's guild news for everyone."
		or "Pinning is for ranks that may set the message of the day."))
end

local function SetMotd()
	local text = Typed()
	if Compat.CanEditMOTD() == false then return ns.Print("Your rank cannot set the message of the day.") end
	if text == "" then return ns.Print("Type the new message of the day first.") end
	ns.GameButton.Open({
		title = "Message of the Day",
		draw = function()
			local view = { label = "Copy the Line", copy = "/gmotd " .. text }
			view.text = "The guild's new message of the day:\n\"" .. text .. "\""
				.. "\n\nThe game sets it only when you send this line in chat yourself: Copy the Line, press Ctrl+C, then "
				.. "paste it in chat with Ctrl+V and press Enter. The whole guild sees it."
			if shownMotd == text then
				view.status, view.colour = "Done: the game shows the new message.", "good"
			elseif sentMotd ~= nil then
				view.status = "Press Ctrl+C, then Enter. Open chat with Enter, paste with Ctrl+V and send it. Waiting for the new message to show..."
			end
			return view
		end,
		clicked = function()
			sentMotd, shownMotd = text, nil
			-- the player pastes and sends it in their own time : looked for ten minutes, then let go quietly
			ns.After(600, function()
				if sentMotd == text then
					sentMotd = nil
					ns.Fire("GUILD_TEXT_CHANGED")
				end
			end)
		end,
	})
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local left = math.floor(width * 0.56)
	local inner = left - 10

	local motdIcon = Kit.Icon(page, 22)
	motdIcon:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	motdIcon:SetIcon(Kit.GAME_ICON.motd)
	local head = Kit.Heading(page, "Message of the day")
	head:SetPoint("LEFT", motdIcon, "RIGHT", 6, 0)
	motdNow = Kit.Text(page, 12, "text")
	motdNow:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -28)
	motdNow:SetWidth(inner)
	motdNow:SetHeight(32)
	motdNow:SetWordWrap(true)
	motdNow:SetJustifyV("TOP")
	motdBox = Kit.Lines(page, inner, 44, "guildinfo-motd", "the new message of the day (" .. MOTD_LETTERS .. " letters)", MOTD_LETTERS)
	motdBox:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -62)
	motdBox.dwOnChange = function() Draw() end
	motdSet = Kit.Button(page, "Set Message of the Day", 180, 26, "gold")
	motdSet:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -112)
	motdSet:SetScript("OnClick", SetMotd)
	Kit.Tip(motdSet, "Set the message of the day", function()
		return (motdSet.dwWhy and (motdSet.dwWhy .. " ") or "") .. "Opens a window with the /gmotd line to copy: the game sets the message only when you send it in chat yourself. The whole guild sees it at once."
	end)
	local fill = Kit.Button(page, "Edit Current", 110, 26, "plain")
	fill:SetPoint("LEFT", motdSet, "RIGHT", 6, 0)
	fill:SetScript("OnClick", function()
		motdBox:SetText(Compat.GuildMOTD() or "")
		Draw()
	end)
	Kit.Tip(fill, "Edit the current message", "Puts the message of the day as it stands into the box, to change it.")

	local infoIcon = Kit.Icon(page, 22)
	infoIcon:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -150)
	infoIcon:SetIcon("Interface\\Icons\\INV_Misc_Book_09")
	local infoHead = Kit.Heading(page, "Guild information")
	infoHead:SetPoint("LEFT", infoIcon, "RIGHT", 6, 0)
	infoNow = Kit.Text(page, 11, "text")
	infoNow:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -178)
	infoNow:SetWidth(inner)
	infoNow:SetHeight(56)
	infoNow:SetWordWrap(true)
	infoNow:SetJustifyV("TOP")
	local draftHeight = math.max(80, height - 178 - 60 - 76)
	draft = Kit.Paste(page, inner, draftHeight, "guildinfo-draft", "A draft of the guild's information: write it here, then Copy, open the game's guild window and paste it in.")
	draft:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -238)
	draft.dwBox:HookScript("OnTextChanged", function() Draw() end)
	count = Kit.Text(page, 10, "dim")
	count:SetPoint("TOPLEFT", draft, "BOTTOMLEFT", 2, -4)
	local current = Kit.Button(page, "Start From Current", 140, 24, "plain")
	current:SetPoint("TOPLEFT", draft, "BOTTOMLEFT", 0, -20)
	current:SetScript("OnClick", function() draft:SetText(Compat.GuildInfoText() or "") end)
	copy = Kit.Button(page, "Copy", 70, 24, "plain")
	copy:SetPoint("LEFT", current, "RIGHT", 6, 0)
	copy:SetScript("OnClick", function()
		draft:Select()
		ns.Print("The draft is selected: press Ctrl+C, then paste it in the game's guild window.")
	end)
	Kit.Tip(copy, "Copy", "Selects the draft: press Ctrl+C. The game does not let an addon copy for you.")
	openGame = Kit.Button(page, "Open the Game's Guild Window", 210, 24, "gold")
	openGame:SetPoint("LEFT", copy, "RIGHT", 6, 0)
	openGame:SetScript("OnClick", function()
		-- only when the game's button is not laid over it : in a fight, or when this client gives none
		ns.Print((Compat.InCombat() and "In a fight Dawnwatch cannot press the game's buttons" or "The game's guild window cannot be opened from here")
			.. ": press Shift+J for it.")
	end)
	-- the press closes the hub when the window opened (UI\GameButton.lua, StepAside) ; else it says so
	openSecure = ns.GameButton.Overlay(openGame, function()
		if not Compat.GuildWindowShown() then ns.Print("The game did not open its guild window for Dawnwatch's button: press Shift+J for it.") end
	end)
	if openSecure then
		Kit.Tip(openSecure.button, "The game's guild window", "Opens it, as Shift+J does. There: the Info tab, then the guild information's Edit, paste over its text with Ctrl+V, and Accept. The game lets no addon change it, and has no slash command for it.")
	end
	Kit.Tip(openGame, "The game's guild window", "There: the Info tab, then the guild information's Edit, paste over its text with Ctrl+V, and Accept. The game lets no addon change it, and has no slash command for it.")
	local why = Kit.Text(page, 10, "dim")
	why:SetPoint("TOPLEFT", current, "BOTTOMLEFT", 2, -6)
	why:SetWidth(inner)
	why:SetText("The game keeps its guild information to itself: it is changed only in its own guild window.")

	-- the news, on the right
	local x = left + 10
	local newsIcon = Kit.Icon(page, 22)
	newsIcon:SetPoint("TOPLEFT", page, "TOPLEFT", x, 0)
	newsIcon:SetIcon(Kit.GAME_ICON.news)
	local newsHead = Kit.Heading(page, "The game's guild news")
	newsHead:SetPoint("LEFT", newsIcon, "RIGHT", 6, 0)
	news = Kit.List(page, width - x, height - 100, 34, NewsRow, NewsFill)
	news:SetPoint("TOPLEFT", page, "TOPLEFT", x, -28)
	news.onSelect = Draw
	ns.Hub.Grow(news, page, x, 28, width - x, height - 100, true, true)
	pin = Kit.Button(page, "Pin to the Top", 130, 26, "plain")
	pin:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, 34)
	pin:SetScript("OnClick", function()
		local item = PickedNews()
		if not item then return end
		if not Compat.PinNews(item.index, not item.sticky) then return ns.Print("This client did not pin it.") end
		Compat.AskGuildNews()
	end)
	Kit.Tip(pin, "Pin", "Pins the piece of news picked to the top of the game's guild news, or takes it off, as the game's own news menu does.")
	local refresh = Kit.Button(page, "Ask Again", 90, 26, "plain")
	refresh:SetPoint("LEFT", pin, "RIGHT", 6, 0)
	refresh:SetScript("OnClick", Compat.AskGuildNews)
	newsNote = Kit.Text(page, 10, "dim")
	newsNote:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, 6)
	newsNote:SetWidth(width - x)
	newsNote:SetHeight(24)
	newsNote:SetWordWrap(true)
	newsNote:SetJustifyV("TOP")
	Compat.AskGuildNews()
end

ns.Hub.AddTab({ key = "guildinfo", title = "Guild Info", section = "officers", order = 6, build = Build, refresh = Draw,
	about = "What the game shows the whole guild: set the message of the day, draft the guild information, pin the game's guild news.",
	visible = CanSee })

function GuildInfo.Login()
	ns.OnEvent("GUILD_MOTD", function()
		if sentMotd and (Compat.GuildMOTD() or "") == sentMotd then sentMotd, shownMotd = nil, sentMotd end
		ns.Fire("GUILD_TEXT_CHANGED")
	end)
	ns.OnEvent("GUILD_NEWS_UPDATE", function() ns.Fire("GUILD_TEXT_CHANGED") end)
	ns.Listen("GUILD_TEXT_CHANGED", function() ns.Hub.Refresh("guildinfo") end)
	for _, signal in ipairs({ "ROSTER_CHANGED", "OFFICERS_CHANGED" }) do
		ns.Listen(signal, function() ns.Hub.Refresh("guildinfo") end)
	end
	ns.Commands.Add("motd", function() ns.Hub.Open("guildinfo") end, "/dw motd - officers: set the guild's message of the day (Guild Info)")
end
