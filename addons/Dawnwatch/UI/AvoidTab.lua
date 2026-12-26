-- Dawnwatch: the Avoid List page (Members section, 0.46.0 ; Features\Avoid.lua has what it shows). The players and
-- guilds of the player's own side the officers ask the guild to avoid : everyone reads it, officers write it.
local ADDON, ns = ...

local Config, U, Kit = ns.Config, ns.Util, ns.Kit
local Avoid = ns.Avoid

local page, search, show, warn, sound, list, count, member, kind, name, reason, put, remove
local classOf                    -- the class of the player a menu opened the page for : { name, class }

local function Row(row)
	row.name = Kit.Text(row, 12, "text")
	row.name:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.name:SetWidth(210)
	row.kind = Kit.Text(row, 11, "dim")
	row.kind:SetPoint("LEFT", row, "LEFT", 224, 0)
	row.kind:SetWidth(50)
	row.why = Kit.Text(row, 12, "text")
	row.why:SetPoint("LEFT", row, "LEFT", 280, 0)
	row.why:SetPoint("RIGHT", row, "RIGHT", -210, 0)
	row.by = Kit.Text(row, 11, "dim", "RIGHT")
	row.by:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.by:SetWidth(196)
end

local function Fill(row, item)
	local entry = item.entry
	row.name:SetText(entry.kind == "g" and ("<" .. entry.name .. ">") or U.ClassText(entry.class, entry.name))
	row.kind:SetText(entry.kind == "g" and "Guild" or "Player")
	row.why:SetText(entry.reason)
	row.by:SetText(entry.by .. ", " .. U.Since(ns.Now() - entry.at))
	Kit.Tip(row, entry.name, function()
		return { entry.reason ~= "" and entry.reason or "No reason given.", { "Put on the list by " .. entry.by .. " on " .. date("%d %b %Y", entry.at) .. ".", "dim" } }
	end)
end

-- What the buttons may do for what is typed.
local function Buttons()
	local typed = Avoid.Find(kind:Get(), U.Clean(name:GetText(), 40))
	put:SetLabel(typed and "Save Reason" or "Add to List")
	put:SetOn(U.Trim(name:GetText()) ~= "")
	remove:SetOn(typed ~= nil)
end

local function Draw()
	if not page then return end
	local find, items = U.Trim(search:GetText()), {}
	local all = Avoid.List()
	for _, entry in ipairs(all) do
		if (show:Get() == "" or show:Get() == entry.kind) and (find == "" or U.Contains(entry.name .. " " .. entry.reason .. " " .. entry.by, find)) then
			items[#items + 1] = { key = entry.key, entry = entry }
		end
	end
	list:SetItems(items, #all > 0 and "Nothing on the list fits." or (ns.Guild() and "Nobody is on the guild's avoid list." or "You are not in a guild."))
	count:SetText(#items == #all and (#all .. (#all == 1 and " entry" or " entries")) or (#items .. " of " .. #all))
	warn:Set(ns.Store.Setting("avoidWarn") == true)
	sound:Set(ns.Store.Setting("sndOn_avoid") == true)
	local officer = ns.Officers.Am()
	member:SetShown(not officer)
	for _, widget in ipairs({ kind, name, reason, put, remove }) do widget:SetShown(officer) end
	Buttons()
end

local function Pick(which, who, why)
	kind:Set(which)
	name:SetText(who)
	reason:SetText(why or "")
	Buttons()
end

local function Put()
	local who = U.Clean(name:GetText(), 40)
	local class = classOf and U.Fold(classOf.name) == U.Fold(who) and classOf.class or nil
	local id, what = Avoid.Put(kind:Get(), who, reason:GetText(), class)
	if not id then return ns.Print(what) end
	ns.Print(who .. (what == "added" and " is on the guild's avoid list." or ": the reason is saved."))
	name:SetText("")
	reason:SetText("")
	name:ClearFocus()
	reason:ClearFocus()
	list:Select(nil)
	Draw()
end

local function Build(frame)
	page = frame
	local width = ns.Hub.PAGE_WIDTH
	search = Kit.Edit(frame, 190, 22, "avoid-search", "find a name or a reason", 40)
	search:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, 0)
	search.dwOnChange = Draw
	show = Kit.Choice(frame, 156, { { "", "Players and guilds" }, { "p", "Players" }, { "g", "Guilds" } }, Draw)
	show:SetPoint("LEFT", search, "RIGHT", 8, 0)
	count = Kit.Text(frame, 11, "dim")
	count:SetPoint("LEFT", show, "RIGHT", 10, 0)
	count:SetWidth(90)
	local test = Kit.Button(frame, "Test", 56, 22, "plain")
	test:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	test.dwSays = "Test the avoid warning"
	test:SetScript("OnClick", function()
		local played, why = Avoid.Test()
		if not played then ns.Print("The sound did not play: " .. tostring(why) .. ".") end
	end)
	Kit.Tip(test, "Test", "Shows a made-up warning on this computer only, and plays its sound. Choose another sound under Settings, Sounds.")
	sound = Kit.Check(frame, "With a sound", function(on) ns.Store.Set("sndOn_avoid", on and true or false) end)
	sound:SetPoint("RIGHT", test, "LEFT", -6, 0)
	Kit.Tip(sound, "With a sound", "The warning's sound. Which one it is: Settings, Sounds.")
	warn = Kit.Check(frame, "Warn me", function(on) ns.Store.Set("avoidWarn", on and true or false) end)
	warn:SetPoint("RIGHT", sound, "LEFT", -6, 0)
	Kit.Tip(warn, "Warn me", "A window, a chat line and a sound when someone on this list, or from a guild on it, is in your group or invites you, and a line in their tooltip. "
		.. "Nothing pops up in a fight or a battleground. A guild is only known for players near you.")

	for _, head in ipairs({ { "Name", 8 }, { "Kind", 224 }, { "Why", 280 } }) do
		local text = Kit.Heading(frame, head[1])
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", head[2] + 4, -32)
	end
	list = Kit.List(frame, width, 300, 24, Row, Fill)
	Kit.Stretch(list, frame, 0, 48, 0, 36)
	list.onSelect = function(item) if ns.Officers.Am() then Pick(item.entry.kind, item.entry.name, item.entry.reason) end end

	member = Kit.Text(frame, 11, "dim")
	member:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 8)
	member:SetWidth(width - 10)
	member:SetText("The officers keep this list. Tell one of them who belongs on it, and why.")
	kind = Kit.Choice(frame, 84, { { "p", "Player" }, { "g", "Guild" } }, Buttons)
	kind:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 4)
	name = Kit.Edit(frame, 180, 22, "avoid-name", "name (player: first and last)", 40)
	name:SetPoint("LEFT", kind, "RIGHT", 10, 0)
	name.dwOnChange = Buttons
	remove = Kit.Button(frame, "Remove", 80, 24, "danger")
	remove:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 3)
	remove:SetScript("OnClick", function()
		local ok, why = Avoid.Remove(kind:Get(), U.Clean(name:GetText(), 40))
		if not ok then return ns.Print(why) end
		Pick(kind:Get(), "", "")
		Draw()
	end)
	Kit.Tip(remove, "Remove", "Takes the name in the box off the list, for the whole guild.")
	put = Kit.Button(frame, "Add to List", 110, 24, "gold")
	put:SetPoint("RIGHT", remove, "LEFT", -6, 0)
	put:SetScript("OnClick", Put)
	Kit.Tip(put, "Add to the guild's avoid list", "Every guildmate's Dawnwatch gets the name and the reason, and warns them. The whole guild can read both.")
	reason = Kit.Edit(frame, 250, 22, "avoid-reason", "why (the whole guild reads this)", Config.AVOID_REASON)
	reason:SetPoint("LEFT", name, "RIGHT", 10, 0)
	reason:SetPoint("RIGHT", put, "LEFT", -8, 0)
	reason.dwOnEnter = Put
end

ns.Hub.AddTab({ key = "avoid", title = "Avoid List", section = "rally", order = 4, build = Build, refresh = Draw,
	about = "Players and guilds of your own side the officers ask you to avoid, with why, and the warning when one is in your group." })

for _, signal in ipairs({ "AVOID_CHANGED", "OFFICERS_CHANGED", "SETTING_CHANGED" }) do
	ns.Listen(signal, function() ns.Hub.Refresh("avoid") end)
end
ns.Listen("OPEN_AVOID", function(which, who, class)
	ns.Hub.Open("avoid")
	if not page or not which then return end
	local had = Avoid.Find(which, who)
	classOf = { name = who, class = class }
	list:Select(had and had.key)
	Pick(which, who, had and had.reason)
	if not had then reason:SetFocus() end
end)
