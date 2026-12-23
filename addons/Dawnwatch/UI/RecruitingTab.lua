-- Dawnwatch: the Post and Prospects pages (0.19.0), Recruiting section, for officers.
-- Post : the guild's texts on the left (its ads, then the officers' two whispers), written once and kept by every
-- officer. Since 0.19.1 the chosen one is edited in a box of several lines (the user: "one textbox line for a guild
-- message isnt a lot of room"), what was typed waits while another is chosen, and ads move up and down and copy.
-- On the right the channels the player is in, each with Post (one chat line, said by the player) and when the
-- guild last posted there.
-- Prospects : players without a guild that /who showed, zone by zone, one click per zone.
-- 0.40.0 : Post is also for every member whose rank may invite to the guild : they see the officers' ads as they are
-- and post them ; the whispers, and writing, changing, moving and removing ads, stay the officers'.
local ADDON, ns = ...

local U, Kit, Config, Store = ns.Util, ns.Kit, ns.Config, ns.Store
local C = Kit.C

local function Officer() return ns.Officers.Am() end
local function Poster() return ns.Posting.CanPost() end

------------------------------------------------------------------------------------------------------------
-- Post

local postPage, textList, titleLabel, titleBox, textBox, countText, markText, preview, reads, postStatus, chanList
local upButton, downButton, saveButton, undoButton, newButton, copyButton, removeButton, nameButton, guildButton
local editNote, readTitle, readText, readNote -- the officers' note ; what a poster who is no officer sees instead (0.40.0)
-- the text chosen on the left : an ad's number, "new" (an ad not saved yet), "pitch" or "welcome"
local picked = 1
-- what was typed and not saved, by the same keys : { title, text }. It waits while another text is chosen.
local drafts = {}

-- The officers' two whispers, after the ads on the list.
local WHISPERS = {
	pitch = { title = "Whisper: prospect", label = "Whisper to a potential member",
		hint = "What Whisper on Prospects says to a player without a guild. {name} is their first name.",
		tip = "Prospects' Whisper puts this in a whisper to them, sent when you press Enter. {name} is their first name." },
	welcome = { title = "Whisper: new member", label = "Whisper to a new member",
		hint = "What an officer whispers to someone who just joined. {name} is their first name.",
		tip = "When someone joins, officers get a Whisper the Guild's Welcome link in chat that puts this in a whisper to them. {name} is their first name." },
}
local WHISPER_KEYS = { "pitch", "welcome" }
local AD_HINT = "The ad: one chat line, said in the channel as you. {guild} is the guild's name. Enter saves it."

local function IsAd(key) return type(key) == "number" or key == "new" end

-- A text as it is saved : its title (a whisper's is its name) and its text ; nil when there is none.
local function Saved(key)
	local texts = ns.Posting.Texts()
	if type(key) == "number" then
		local ad = texts.ads[key]
		if ad then return ad[1], ad[2] end
	elseif key == "new" then
		if drafts.new then return "", "" end
	elseif WHISPERS[key] then
		return WHISPERS[key].label, texts[key]
	end
	return nil
end

-- As it is shown to edit : what was typed for it, or else what is saved.
local function Shown(key)
	local draft = drafts[key]
	if draft then return draft.title, draft.text end
	return Saved(key)
end

-- Typed and not saved yet ? (A new ad, once anything is written in it.)
local function Changed(key)
	local draft = key and drafts[key]
	if not draft then return false end
	if key == "new" then return U.Trim(draft.title) ~= "" or U.Trim(draft.text) ~= "" end
	return true
end

local function Say(text, colour)
	postStatus:SetText(text or "")
	Kit.Colour(postStatus, colour or "dim")
end

-- What the boxes hold becomes the chosen text's draft ; none when it is what is saved.
local function Keep()
	local title, text = Saved(picked)
	if text == nil then return end
	local typedTitle = WHISPERS[picked] and title or titleBox:GetText()
	local typedText = textBox:GetText()
	if picked ~= "new" and typedTitle == title and typedText == text then
		drafts[picked] = nil
	else
		drafts[picked] = { title = typedTitle, text = typedText }
	end
end

-- The chosen text into the boxes.
local function Load()
	local title, text = Shown(picked)
	titleBox:SetText(WHISPERS[picked] and "" or (title or ""))
	textBox:SetText(text or "")
end

local function DrawList()
	local texts = ns.Posting.Texts()
	local items = {}
	for index in ipairs(texts.ads) do items[#items + 1] = { key = index } end
	if Officer() then
		if drafts.new then items[#items + 1] = { key = "new" } end
		for _, key in ipairs(WHISPER_KEYS) do items[#items + 1] = { key = key } end
	end
	textList:SetItems(items, Officer() and "" or "The officers have written no ad yet.")
	textList:Select(picked)
end

-- The count, the line as it will read, whether it is saved, and which buttons do anything : as the boxes are now.
local function DrawState()
	local count = #(ns.Posting.Texts()).ads
	local whisper = WHISPERS[picked]
	local text = textBox:GetText() or ""
	local used, most = ns.Posting.Length(text, whisper ~= nil), ns.Posting.TEXT_BYTES
	countText:SetText(used .. " of " .. most)
	Kit.Colour(countText, used > most and "bad" or "dim")
	local clean = U.Clean(text)
	if clean == "" then
		preview:SetText(whisper and "Empty: Dawnwatch's own whisper is used." or "Nothing written yet.")
		Kit.Colour(preview, "dim")
	else
		preview:SetText(ns.Posting.Fill(clean, nil, whisper and "(their name)" or nil))
		Kit.Colour(preview, used > most and "bad" or "text")
	end
	if used > most then
		reads:SetText("Too long: a chat line holds " .. most .. " letters")
	else
		reads:SetText(whisper and "As the whisper will read" or "As it will read")
	end
	local changed = Changed(picked)
	markText:SetText(changed and "Not saved yet" or "")
	saveButton:SetOn(changed)
	undoButton:SetOn(changed)
	upButton:SetOn(type(picked) == "number" and picked > 1)
	downButton:SetOn(type(picked) == "number" and picked < count)
	newButton:SetOn(count < Config.ADS_MOST)
	copyButton:SetOn(type(picked) == "number" and count < Config.ADS_MOST and not Changed("new"))
	removeButton:SetOn(IsAd(picked))
	nameButton:SetOn(whisper ~= nil)
end

local function DrawPost()
	if not postPage then return end
	local texts, own = ns.Posting.Texts()
	local officer = Officer()
	-- 0.40.0 : one who may post but is no officer chooses among the ads only, and edits nothing
	if not officer and not (type(picked) == "number" and texts.ads[picked]) then picked = texts.ads[1] and 1 or nil end
	for _, widget in ipairs({ titleBox, textBox, countText, markText, guildButton, nameButton, saveButton, undoButton, newButton, copyButton,
		removeButton, upButton, downButton, editNote }) do widget:SetShown(officer) end
	for _, widget in ipairs({ readTitle, readText, readNote }) do widget:SetShown(not officer) end
	if not officer then
		titleLabel:SetText("")
		local title, text = Saved(picked)
		readTitle:SetText(title or "")
		readText:SetText(text and ns.Posting.Fill(U.Clean(text)) or "")
		preview:SetText(text and ns.Posting.Fill(U.Clean(text)) or "Nothing to post yet.")
		Kit.Colour(preview, text and "text" or "dim")
		reads:SetText("As it will read")
		DrawList()
		local rows = {}
		for _, channel in ipairs(ns.Posting.Channels()) do rows[#rows + 1] = { key = channel.number, channel = channel } end
		chanList:SetItems(rows, "You are in no public channel. Join one with /join General (or Trade in a city), then Refresh.")
		return
	end
	if picked == "new" and not drafts.new then picked = nil end
	if type(picked) == "number" and not texts.ads[picked] then picked = #texts.ads > 0 and #texts.ads or nil end
	if not picked then picked = texts.ads[1] and 1 or (drafts.new and "new") or "pitch" end
	local whisper = WHISPERS[picked]
	titleLabel:SetText(whisper and whisper.label or "Title")
	titleBox:SetShown(not whisper)
	textBox:SetHint(whisper and whisper.hint or AD_HINT)
	if not titleBox:HasFocus() and not textBox:HasFocus() then Load() end
	DrawList()
	DrawState()
	local rows = {}
	for _, channel in ipairs(ns.Posting.Channels()) do rows[#rows + 1] = { key = channel.number, channel = channel } end
	chanList:SetItems(rows, "You are in no public channel. Join one with /join General (or Trade in a city), then Refresh.")
	if own and (postStatus:GetText() or "") == "" then Say("These are Dawnwatch's own texts until an officer saves one: then every officer has the guild's.") end
end

local function Choose(key)
	titleBox:ClearFocus()
	textBox:ClearFocus()
	picked = key
	Say("")
	DrawPost()
end

-- Save the chosen text for every officer. True once it is saved (or was already).
local function Save()
	local key = picked
	titleBox:ClearFocus()
	textBox:ClearFocus()
	if not Changed(key) then
		if key == "new" then
			Say("Type the ad first.", "bad")
			return false
		end
		Say("It is saved as it is.")
		return true
	end
	local draft = drafts[key]
	local ok, why
	if WHISPERS[key] then
		ok, why = ns.Posting.SaveText(key, draft.text)
	else
		ok, why = ns.Posting.SaveAd(type(key) == "number" and key or nil, draft.title, draft.text)
	end
	if ok then
		drafts[key] = nil
		if key == "new" then picked = #(ns.Posting.Texts()).ads end
		Say("Saved for every officer.", "good")
	else
		Say(why, "bad")
	end
	DrawPost()
	return ok
end

local function Undo()
	titleBox:ClearFocus()
	textBox:ClearFocus()
	if picked == "new" then drafts.new = { title = "", text = "" } else drafts[picked] = nil end
	Say("Back to what is saved.")
	DrawPost()
end

-- The chosen ad one place up (-1) or down (1), for every officer ; what was typed in either goes with it.
local function Move(delta)
	if type(picked) ~= "number" then return end
	titleBox:ClearFocus()
	textBox:ClearFocus()
	local from = picked
	local ok, why = ns.Posting.MoveAd(from, delta)
	if ok then
		drafts[from], drafts[from + delta] = drafts[from + delta], drafts[from]
		picked = from + delta
		Say("Moved for every officer.", "good")
	else
		Say(why, "bad")
	end
	DrawPost()
end

local function New()
	if not drafts.new and #(ns.Posting.Texts()).ads >= Config.ADS_MOST then
		return Say(Config.ADS_MOST .. " ads is the most: change or remove one.", "bad")
	end
	drafts.new = drafts.new or { title = "", text = "" }
	Choose("new")
	textBox:SetFocus()
	Say("Write the new ad, then Save.")
end

-- A new ad that starts as a copy of the chosen one ; saved only when Save is clicked.
local function Copy()
	if type(picked) ~= "number" then return end
	if #(ns.Posting.Texts()).ads >= Config.ADS_MOST then
		return Say(Config.ADS_MOST .. " ads is the most: remove one first.", "bad")
	end
	if Changed("new") then
		Choose("new")
		return Say("One new ad at a time: Save this one, or Remove it.", "warn")
	end
	local title, text = Shown(picked)
	drafts.new = { title = U.Clean("Copy of " .. (title or ""), 30), text = text or "" }
	Choose("new")
	Say("A copy, not saved yet: change it, then Save.")
end

local function Remove()
	titleBox:ClearFocus()
	textBox:ClearFocus()
	if picked == "new" then
		drafts.new = nil
		picked = nil
		Say("The new ad is dropped.")
		return DrawPost()
	end
	if type(picked) ~= "number" then return end
	local index, count = picked, #(ns.Posting.Texts()).ads
	local ok, why = ns.Posting.RemoveAd(index)
	if ok then
		-- what was typed in the ads after it moves up with them
		for at = index, count - 1 do drafts[at] = drafts[at + 1] end
		drafts[count] = nil
		picked = math.min(index, count - 1)
		if picked < 1 then picked = nil end
	end
	Say(ok and "Removed for every officer." or why, ok and "good" or "bad")
	DrawPost()
end

-- {guild} or {name} where the cursor is.
local function Put(tag)
	textBox:Insert(tag)
	Keep()
	DrawList()
	DrawState()
end

local function TextRow(row)
	row.title = Kit.Text(row, 12, "gold")
	row.title:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.title:SetWidth(124)
	row.title:SetWordWrap(false)
	row.text = Kit.Text(row, 11, "dim")
	row.text:SetPoint("LEFT", row, "LEFT", 134, 0)
	row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.text:SetWordWrap(false)
end

local function TextFill(row, item)
	local key = item.key
	local whisper = WHISPERS[key]
	local title, text = Shown(key)
	if key == "new" and U.Trim(title or "") == "" then title = "New ad" end
	local changed = Changed(key)
	row.title:SetText((whisper and whisper.title or title or "") .. (changed and " *" or ""))
	Kit.Colour(row.title, changed and "warn" or (whisper and "text" or "gold"))
	row.text:SetText(text or "")
end

local function ChanRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
	row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -90, -3)
	row.sub = Kit.Text(row, 10, "dim")
	row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -19)
	row.sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -90, -19)
	row.post = Kit.Button(row, "Post", 76, 22, "gold")
	row.post:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.post:SetScript("OnClick", function(self)
		local channel = row.item and row.item.channel
		if not channel or not IsAd(picked) then return end
		local force = self.armed == channel.number
		self.armed = nil
		-- typed and not saved : saved first, so that what is posted is what every officer has
		local before = ""
		if Officer() and Changed(picked) then
			if not Save() then return end
			before = "Saved for every officer. "
		end
		if type(picked) ~= "number" then return end
		local result, why, sentence = ns.Posting.Post(picked, channel.number, force)
		if not result and why == "recent" then
			self.armed = channel.number
			self:SetLabel("Post Again?")
			ns.After(5, function()
				if self.armed == channel.number then
					self.armed = nil
					self:SetLabel("Post")
				end
			end)
			return Say(before .. sentence, "warn")
		end
		self:SetLabel("Post")
		if result then Say(before .. why, result == "sent" and "good" or "warn") else Say(before .. sentence, "bad") end
		DrawPost()
	end)
end

local function ChanFill(row, item)
	local channel = item.channel
	row.name:SetText(channel.number .. ". " .. channel.name)
	Kit.Colour(row.name, channel.active and "text" or "dim")
	local last = channel.last
	if not channel.active then
		row.sub:SetText("not open here")
	elseif last then
		row.sub:SetText("the guild posted here " .. U.Since(ns.Now() - last.at) .. ", " .. (last.by == ns.Me() and "you" or last.by))
	else
		row.sub:SetText("no ad of the guild's here today")
	end
	if row.post.armed ~= channel.number then
		row.post.armed = nil
		row.post:SetLabel("Post")
	end
	row.post:SetOn(channel.active and (type(picked) == "number" or Changed("new")))
	Kit.Tip(row.post, "Post in " .. channel.name, "Says the chosen ad in this channel, as you" .. (Officer() and "; typed and not saved, it is saved first" or "")
		.. ". When the guild posted here in the last " .. (Config.POST_GAP / 60) .. " minutes, it asks for a second click.")
end

local function BuildPost(frame)
	postPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local L, X = 380, 396
	local R = width - X

	-- the guild's texts
	local head = Kit.Heading(frame, "The guild's texts")
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	downButton = Kit.Button(frame, "Move Down", 84, 20, "plain")
	downButton:SetPoint("TOPRIGHT", frame, "TOPLEFT", L, 0)
	downButton:SetScript("OnClick", function() Move(1) end)
	Kit.Tip(downButton, "Move down", "The chosen ad one place down the list, for every officer.")
	upButton = Kit.Button(frame, "Move Up", 72, 20, "plain")
	upButton:SetPoint("RIGHT", downButton, "LEFT", -4, 0)
	upButton:SetScript("OnClick", function() Move(-1) end)
	Kit.Tip(upButton, "Move up", "The chosen ad one place up the list, for every officer.")
	textList = Kit.List(frame, L, 150, 20, TextRow, TextFill)
	textList:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -24)
	textList.onSelect = function(item) Choose(item.key) end
	textList.selectWord = function() return "Edit It" end
	textList.menuTitle = function(item)
		local title = Shown(item.key)
		return WHISPERS[item.key] and WHISPERS[item.key].label or (title ~= "" and title) or "New ad"
	end
	textList.onMenu = function(item, entries)
		if not Officer() then return end
		local key = item.key
		local count = #(ns.Posting.Texts()).ads
		if type(key) == "number" then
			entries[#entries + 1] = { text = "Move Up", disabled = key <= 1, func = function() Choose(key) Move(-1) end }
			entries[#entries + 1] = { text = "Move Down", disabled = key >= count, func = function() Choose(key) Move(1) end }
			entries[#entries + 1] = { text = "Copy", disabled = count >= Config.ADS_MOST or Changed("new"), func = function() Choose(key) Copy() end }
		end
		if Changed(key) then entries[#entries + 1] = { text = "Undo Changes", func = function() Choose(key) Undo() end } end
		if WHISPERS[key] then
			entries[#entries + 1] = { text = "Put Dawnwatch's Own Back", func = function()
				Choose(key)
				local ok, why = ns.Posting.SaveText(key, "")
				if ok then drafts[key] = nil end
				Say(ok and "Dawnwatch's own whisper is back, for every officer." or why, ok and "good" or "bad")
				DrawPost()
			end }
		end
	end

	-- the chosen one, to edit
	titleLabel = Kit.Text(frame, 12, "text")
	titleLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -186)
	titleLabel:SetWidth(250)
	titleBox = Kit.Edit(frame, 170, 22, "ad-title", "a short name", 30)
	titleBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 40, -182)
	titleBox:SetScript("OnTabPressed", function() textBox:SetFocus() end)
	countText = Kit.Text(frame, 11, "dim", "RIGHT")
	countText:SetPoint("TOPRIGHT", frame, "TOPLEFT", L, -186)
	countText:SetWidth(120)
	Kit.Tip(countText, "Letters", "How long it is once said, the guild's name filled in (and in a whisper, a name as long as a name can be). A chat line holds " .. ns.Posting.TEXT_BYTES .. ".")
	textBox = Kit.Lines(frame, L, 84, "ad-text", AD_HINT, 255)
	textBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -210)
	local function Changing(_, typed)
		if typed then
			Keep()
			DrawList()
		end
		DrawState()
	end
	textBox.dwOnChange, titleBox.dwOnChange = Changing, Changing
	textBox.dwOnEnter = function() Save() end
	titleBox.dwOnEnter = function() Save() end

	guildButton = Kit.Button(frame, "Insert {guild}", 104, 20, "plain")
	guildButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -300)
	guildButton:SetScript("OnClick", function() Put("{guild}") end)
	Kit.Tip(guildButton, "Insert {guild}", "Puts {guild} where the cursor is: the guild's name, when it is said.")
	nameButton = Kit.Button(frame, "Insert {name}", 104, 20, "plain")
	nameButton:SetPoint("LEFT", guildButton, "RIGHT", 6, 0)
	nameButton:SetScript("OnClick", function() Put("{name}") end)
	Kit.Tip(nameButton, "Insert {name}", "Puts {name} where the cursor is: the first name of whom the whisper is for. In the whispers only.")
	markText = Kit.Text(frame, 11, "warn", "RIGHT")
	markText:SetPoint("TOPRIGHT", frame, "TOPLEFT", L, -303)
	markText:SetWidth(150)

	saveButton = Kit.Button(frame, "Save", 60, 22, "gold")
	saveButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -328)
	saveButton:SetScript("OnClick", function() Save() end)
	Kit.Tip(saveButton, "Save", "Keeps the chosen text for every officer. Enter in the box does the same.")
	undoButton = Kit.Button(frame, "Undo", 60, 22, "plain")
	undoButton:SetPoint("LEFT", saveButton, "RIGHT", 6, 0)
	undoButton:SetScript("OnClick", Undo)
	Kit.Tip(undoButton, "Undo changes", "Back to the text as it is saved: what was typed since is dropped.")
	newButton = Kit.Button(frame, "New Ad", 70, 22, "plain")
	newButton:SetPoint("LEFT", undoButton, "RIGHT", 6, 0)
	newButton:SetScript("OnClick", New)
	Kit.Tip(newButton, "New ad", "Write another ad (" .. Config.ADS_MOST .. " at most). Every officer has it once you Save.")
	copyButton = Kit.Button(frame, "Copy", 56, 22, "plain")
	copyButton:SetPoint("LEFT", newButton, "RIGHT", 6, 0)
	copyButton:SetScript("OnClick", Copy)
	Kit.Tip(copyButton, "Copy the ad", "A new ad that starts as a copy of the chosen one: change it, then Save. One new ad at a time.")
	removeButton = Kit.Button(frame, "Remove", 100, 22, "danger")
	removeButton:SetPoint("LEFT", copyButton, "RIGHT", 6, 0)
	removeButton:SetScript("OnClick", function(self)
		if not IsAd(picked) then return end
		if not self.armed then
			self.armed = true
			self:SetLabel("Really Remove?")
			ns.After(5, function() self.armed = nil self:SetLabel("Remove") end)
			return
		end
		self.armed = nil
		self:SetLabel("Remove")
		Remove()
	end)
	Kit.Tip(removeButton, "Remove the ad", "For every officer. Click twice. A new ad not saved yet is just dropped.")

	editNote = Kit.Text(frame, 11, "dim")
	editNote:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -358)
	editNote:SetWidth(L)
	editNote:SetHeight(30)
	editNote:SetWordWrap(true)
	editNote:SetJustifyV("TOP")
	editNote:SetText("A text marked * has changes not saved yet: they wait while you choose another. What one officer saves, every officer has.")

	-- 0.40.0 : for one who may post but is no officer, the chosen ad as it stands
	readTitle = Kit.Text(frame, 12, "gold")
	readTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -186)
	readTitle:SetWidth(L)
	readTitle:SetWordWrap(false)
	readText = Kit.Text(frame, 12, "text")
	readText:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -208)
	readText:SetWidth(L)
	readText:SetHeight(100)
	readText:SetWordWrap(true)
	readText:SetJustifyV("TOP")
	readNote = Kit.Text(frame, 11, "dim")
	readNote:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -320)
	readNote:SetWidth(L)
	readNote:SetHeight(44)
	readNote:SetWordWrap(true)
	readNote:SetJustifyV("TOP")
	readNote:SetText("Your rank may invite to the guild, so you post the guild's ads: choose one, then Post in a channel on the right. Only officers write, change and remove them.")
	postStatus = Kit.Text(frame, 11, "dim")
	postStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 2)
	postStatus:SetWidth(L)
	postStatus:SetHeight(28)
	postStatus:SetWordWrap(true)
	postStatus:SetJustifyV("BOTTOM")

	-- the channels
	local where = Kit.Heading(frame, "Post the chosen ad in")
	where:SetPoint("TOPLEFT", frame, "TOPLEFT", X, 0)
	local refresh = Kit.Button(frame, "Refresh", 76, 20, "plain")
	refresh:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	refresh:SetScript("OnClick", function() DrawPost() end)
	Kit.Tip(refresh, "Refresh the channels", "The channels you are in change as you travel: Trade only in a city, General with each zone.")
	chanList = Kit.List(frame, R, height - 24 - 104, 36, ChanRow, ChanFill)
	chanList:SetPoint("TOPLEFT", frame, "TOPLEFT", X, -24)
	ns.Hub.Grow(chanList, frame, X, 24, R, height - 24 - 104, true, true)
	reads = Kit.Text(frame, 11, "gold")
	reads:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", X, 84)
	reads:SetText("As it will read")
	preview = Kit.Text(frame, 11, "text")
	preview:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", X, 36)
	preview:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 36)
	preview:SetHeight(44)
	preview:SetWordWrap(true)
	preview:SetJustifyV("TOP")
	local rules = Kit.Text(frame, 10, "dim")
	rules:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", X, 2)
	rules:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 2)
	rules:SetHeight(28)
	rules:SetWordWrap(true)
	rules:SetJustifyV("BOTTOM")
	rules:SetText("Each Post is one line in that channel, said by you. Everyone who posts sees where the guild posted, so nobody posts twice in a row.")
end

ns.Hub.AddTab({ key = "posting", title = "Post", section = "recruiting", order = 1, build = BuildPost, refresh = DrawPost,
	visible = Poster, tick = function()
		if chanList and (ns.Uptime() % 30) < 1 then DrawPost() end -- "12 min ago" moves on
	end })
for _, signal in ipairs({ "POSTING_CHANGED", "OFFICERS_CHANGED", "ROSTER_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("posting") end)
end

------------------------------------------------------------------------------------------------------------
-- Prospects

local whoPage, keepCheck, zoneChoice, levelChoice, scanButton, nextText, filterChoice, searchBox, whoList, whoStatus, countLine
local whoMessage          -- { text, colour, at } : what the last click did, until a scan answers after it

local LEVELS = { { 1, "level 1 up" }, { 10, "level 10 up" }, { 20, "level 20 up" }, { 30, "level 30 up" }, { 40, "level 40 up" }, { 50, "level 50 up" }, { 60, "level 60" } }

local function DrawStatus()
	if not whoStatus then return end
	local last, asking = ns.Prospects.last, ns.Prospects.Asking()
	local text, colour = "", "dim"
	if asking then
		text = "Asking who is in " .. asking .. "..."
	elseif whoMessage and (not last or whoMessage.at >= last.at) then
		text, colour = whoMessage.text, whoMessage.colour or "dim"
	elseif last then
		if last.unanswered then
			text, colour = last.zone .. ": the server did not answer. Scan again in a moment.", "warn"
		else
			text = last.zone .. ": " .. last.found .. " found, " .. last.guildless .. " without a guild, " .. last.new .. " new."
		end
	end
	whoStatus:SetText(text)
	Kit.Colour(whoStatus, colour)
end

local function Tell(text, colour)
	whoMessage = text and text ~= "" and { text = text, colour = colour, at = ns.Now() } or nil
	DrawStatus()
end

local function ScanLabel()
	local wait = ns.Prospects.Wait()
	if ns.Prospects.Asking() then return "Asking..." end
	if wait > 0 then return "Wait " .. wait .. " s" end
	return "Scan"
end

local function DrawWho()
	if not whoPage then return end
	keepCheck:Set(ns.Prospects.On())
	zoneChoice:Set(Store.Setting("prospectZone") == "here" and "here" or "")
	levelChoice:Set(tonumber(Store.Setting("prospectLevel")) or 10)
	local zone = ns.Prospects.NextZone()
	nextText:SetText("Next: " .. (zone or "no zone"))
	scanButton:SetLabel(ScanLabel())
	scanButton:SetOn(ns.Prospects.On() and not ns.Prospects.Asking() and ns.Prospects.Wait() == 0)
	local items = {}
	for _, entry in ipairs(ns.Prospects.List(filterChoice:Get(), U.Trim(searchBox:GetText()))) do items[#items + 1] = { key = entry.name, entry = entry } end
	local empty
	if not ns.Prospects.On() then
		empty = "Switch on Keep Potential Members, then Scan. Each click asks /who about one zone and keeps the players there without a guild. Nothing runs by itself."
	elseif ns.Prospects.Count() == 0 then
		empty = "Nobody kept yet. Scan asks /who about the next zone; a /who of your own is read too."
	else
		empty = "Nobody here: try another filter."
	end
	whoList:SetItems(items, empty)
	countLine:SetText(ns.Prospects.Count() .. " kept of " .. Config.PROSPECTS_MOST .. " at most; forgotten after " .. Config.PROSPECTS_DAYS .. " days unseen")
	DrawStatus()
end

local function WhoRow(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.name:SetWidth(200)
	row.zone = Kit.Text(row, 11, "text")
	row.zone:SetPoint("LEFT", row, "LEFT", 210, 0)
	row.zone:SetWidth(160)
	row.seen = Kit.Text(row, 10, "dim")
	row.seen:SetPoint("LEFT", row, "LEFT", 374, 0)
	row.seen:SetPoint("RIGHT", row, "RIGHT", -222, 0)
	row.hide = Kit.Button(row, "Hide", 50, 20, "plain")
	row.hide:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.recruit = Kit.Button(row, "Add Recruit", 90, 20, "plain")
	row.recruit:SetPoint("RIGHT", row.hide, "LEFT", -4, 0)
	row.whisper = Kit.Button(row, "Whisper", 70, 20, "gold")
	row.whisper:SetPoint("RIGHT", row.recruit, "LEFT", -4, 0)
	local function Act(fn)
		return function()
			local entry = row.item and row.item.entry
			if not entry then return end
			local ok, why = fn(entry.name)
			if why then Tell(why, ok and "good" or "bad") end
			DrawWho()
		end
	end
	row.whisper:SetScript("OnClick", Act(ns.Prospects.Whisper))
	row.recruit:SetScript("OnClick", Act(ns.Prospects.Recruit))
	row.hide:SetScript("OnClick", Act(function(name)
		local entry = ns.Prospects.Get(name)
		local ok, why = ns.Prospects.Mark(name, entry and entry.state == "N" and "" or "N")
		return ok, ok and (entry and entry.state == "N" and (name .. " is back on the list.") or (name .. " is hidden: Not interested.")) or why
	end))
	Kit.Tip(row.whisper, "Whisper", "Puts the officers' whisper to a potential member (Post page) in a whisper to them. Sent when you press Enter.")
	Kit.Tip(row.recruit, "Add to Recruits", "A recruit record for them, with their class, level and where /who found them.")
end

local function WhoFill(row, item)
	local entry = item.entry
	row.name:SetText(U.ClassText(entry.class, entry.name) .. "  |cff888888" .. entry.level .. "|r")
	row.zone:SetText(entry.zone)
	row.seen:SetText(U.Since(ns.Now() - entry.last) .. (entry.times > 1 and (", " .. entry.times .. " times") or "") .. (entry.state ~= "" and (" - " .. ns.Prospects.STATES[entry.state]) or ""))
	row.hide:SetLabel(entry.state == "N" and "Show" or "Hide")
	Kit.Tip(row.hide, entry.state == "N" and "Show again" or "Not interested", entry.state == "N" and "Back on the list of potential members." or "Hidden from the list, and kept so a scan does not bring them back as new.")
end

local function BuildWho(frame)
	whoPage = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	keepCheck = Kit.Check(frame, "Keep potential members", function(value)
		Store.Set("prospects", value)
		Tell(value and "On: Scan asks /who about one zone a click." or "Off: /who answers are not read.", "dim")
	end)
	keepCheck:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	Kit.Tip(keepCheck, "Keep potential members", "On: the players without a guild in a /who answer are kept here, " .. Config.PROSPECTS_MOST .. " at most, each as one short line, forgotten after "
		.. Config.PROSPECTS_DAYS .. " days unseen. Off: nothing is read. Kept on this computer only.")
	zoneChoice = Kit.Choice(frame, 170, { { "", "Every zone in turn" }, { "here", "The zone I am in" } }, function(value) Store.Set("prospectZone", value) end)
	zoneChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 200, 0)
	Kit.Tip(zoneChoice, "Which zone", "Every zone in turn: each Scan asks about the next one (< and > move on or back). The zone I am in: always yours.")
	local back = Kit.Button(frame, "<", 24, 22, "plain")
	back:SetPoint("LEFT", zoneChoice, "RIGHT", 4, 0)
	back:SetScript("OnClick", function() ns.Prospects.Step(-1) end)
	Kit.Tip(back, "The zone before", "Scan asks about the zone before this one next.")
	local on = Kit.Button(frame, ">", 24, 22, "plain")
	on:SetPoint("LEFT", back, "RIGHT", 2, 0)
	on:SetScript("OnClick", function() ns.Prospects.Step(1) end)
	Kit.Tip(on, "The zone after", "Skips this zone.")
	nextText = Kit.Text(frame, 11, "dim")
	nextText:SetPoint("LEFT", on, "RIGHT", 6, 0)
	nextText:SetWidth(170)
	levelChoice = Kit.Choice(frame, 110, LEVELS, function(value) Store.Set("prospectLevel", value) end)
	levelChoice:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -110, 0)
	Kit.Tip(levelChoice, "From which level", "Players below it are not asked about or kept.")
	scanButton = Kit.Button(frame, "Scan", 104, 22, "gold")
	scanButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	scanButton:SetScript("OnClick", function()
		local ok, why = ns.Prospects.Scan()
		-- asked : the answer's own line takes over when it comes
		if ok then whoMessage = nil else Tell(why, "bad") end
		DrawWho()
	end)
	Kit.Tip(scanButton, "Scan", "Asks /who about the next zone, once. The game takes a /who only from a click, and the server answers one at a time.")

	filterChoice = Kit.Choice(frame, 170, { { "new", "New" }, { "C", "Whispered" }, { "R", "Have a recruit record" }, { "N", "Not interested" }, { "all", "All but not interested" } },
		function() DrawWho() end)
	filterChoice:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -28)
	filterChoice:Set("all")
	searchBox = Kit.Edit(frame, 200, 22, "prospect-search", "search names and zones", 30)
	searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 180, -28)
	searchBox.dwOnChange = function() DrawWho() end
	countLine = Kit.Text(frame, 11, "dim", "RIGHT")
	countLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -32)
	countLine:SetWidth(width - 400)

	whoList = Kit.List(frame, width, height - 56 - 30, 26, WhoRow, WhoFill)
	whoList:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -56)
	ns.Hub.Grow(whoList, frame, 0, 56, width, height - 56 - 30, true, true)
	whoList.menuTitle = function(item) return item.entry.name end
	whoList.onMenu = function(item, entries)
		local name = item.entry.name
		entries[#entries + 1] = { text = ns.Config.CLICK_INVITE and "Invite to the Guild" or "How to Invite", func = function() ns.InviteDialog.Open(name) end }
		if item.entry.state ~= "" then entries[#entries + 1] = { text = "Mark as New", func = function() ns.Prospects.Mark(name, "") end } end
		entries[#entries + 1] = { text = "Forget Them", func = function() ns.Prospects.Forget(name) end }
	end

	whoStatus = Kit.Text(frame, 11, "dim")
	whoStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 6)
	whoStatus:SetWidth(width - 140)
	local clear = Kit.Button(frame, "Clear History", 120, 22, "danger")
	clear:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 2)
	clear:SetScript("OnClick", function(self)
		if not self.armed then
			self.armed = true
			self:SetLabel("Really Clear?")
			ns.After(5, function() self.armed = nil self:SetLabel("Clear History") end)
			return
		end
		self.armed = nil
		self:SetLabel("Clear History")
		local ok, why = ns.Prospects.Clear()
		Tell(ok and "The list is empty." or why, ok and "good" or "bad")
	end)
	Kit.Tip(clear, "Clear the history", "Forgets every potential member on this computer. Click twice.")
end

ns.Hub.AddTab({ key = "prospects", title = "Prospects", section = "recruiting", order = 2, build = BuildWho, refresh = DrawWho,
	visible = Officer, tick = function()
		if scanButton and scanButton:IsVisible() then
			scanButton:SetLabel(ScanLabel())
			scanButton:SetOn(ns.Prospects.On() and not ns.Prospects.Asking() and ns.Prospects.Wait() == 0)
		end
	end })
for _, signal in ipairs({ "PROSPECTS_CHANGED", "OFFICERS_CHANGED", "ROSTER_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("prospects") end)
end
