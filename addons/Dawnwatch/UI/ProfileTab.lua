-- Dawnwatch: the My Profile page. What the player tells the guild of this character : preferred role, what
-- they enjoy, and which member this character is an alt of ; the switch that shares it ; and, in plain words,
-- exactly what guildmates see. Nothing here is told while the switch is off.
local ADDON, ns = ...

local Config, U, Kit, Store = ns.Config, ns.Util, ns.Kit, ns.Store
local C = Kit.C

local LEFT_WIDTH = 400

local page, who, role, pve, pvp, rp, svc, pvpmain, mainBox, mainLine, shareProfile, summary

-- The lines of "what guildmates see", as it stands now.
local function Summary()
	local mine = Store.Char().profile
	local lines = { "That this character runs Dawnwatch " .. ns.VERSION .. "." }
	if Store.Setting("shareProfile") then
		local roleName = ns.Roster.ROLES[mine.role or ""]
		lines[#lines + 1] = roleName and ("Preferred role: " .. roleName .. ".") or "Preferred role: not said."
		local likes = {}
		if mine.pve then likes[#likes + 1] = "PvE" end
		if mine.pvp then likes[#likes + 1] = mine.pvpmain and "PvP, as my main interest" or "PvP" end
		if mine.rp then likes[#likes + 1] = "RP" end
		if mine.svc then likes[#likes + 1] = "Inquisitor service" end
		lines[#lines + 1] = #likes > 0 and ("Enjoys: " .. table.concat(likes, ", ") .. ".") or "Enjoys: nothing ticked."
		local told = ns.Roster.Profile(ns.Me())
		local main = told and told.main
		if not main then
			lines[#lines + 1] = "Main or alt: not said, so this character stands for itself."
		elseif not ns.Roster.Get(main) then
			lines[#lines + 1] = "An alt of " .. main .. ", who is not in the roster: guildmates' rosters do not show it."
		else
			local top = ns.Roster.MainOf(ns.Me())
			lines[#lines + 1] = top and ("An alt of " .. top .. ": listed with that character in their rosters.")
				or ("An alt of " .. main .. ", who names this character as a main in turn: neither counts.")
		end
	else
		lines[#lines + 1] = "No role, nothing you enjoy and no main: your profile is not shared."
	end
	local own, words = ns.Artisans.Own(), {}
	for _, prof in ipairs(own) do words[#words + 1] = prof.name .. " " .. prof.skill end
	if not Store.Setting("shareRecipes") then
		lines[#lines + 1] = "No professions and no recipes: sharing them is off (Settings, Sharing)."
	elseif #words > 0 then
		lines[#lines + 1] = "Professions: " .. table.concat(words, ", ") .. ", with the recipes read from your book (Settings, Sharing)."
	else
		lines[#lines + 1] = "Professions: none read yet. Open your profession book and they are told (Settings, Sharing)."
	end
	lines[#lines + 1] = Store.Setting("shareLocation") and "Where you are, while you live, on your zone map (Nearby)." or "Not where you are: location sharing is off (Nearby)."
	lines[#lines + 1] = "Never: your Watch list, or the notes you write about members."
	return lines
end

local function Draw()
	local mine = Store.Char().profile
	local me = ns.Me() or "?"
	local member = ns.Roster.Get(me)
	local class = member and member.class or ns.MyClass()
	who:SetText(U.ClassText(class, me) .. ((member and member.level > 0) and ("|cffa89c8c, level " .. member.level .. " " .. (U.ClassName(class) or "") .. "|r") or ""))
	role:Set(ns.Roster.ROLES[mine.role or ""] and mine.role or "-")
	pve:Set(mine.pve)
	pvp:Set(mine.pvp)
	rp:Set(mine.rp)
	svc:Set(mine.svc)
	pvpmain:Set(mine.pvp and mine.pvpmain)
	shareProfile:Set(Store.Setting("shareProfile"))

	-- the box shows the saved main when it holds nothing ; what the player is typing is left alone
	local saved = type(mine.main) == "string" and mine.main or ""
	if U.Trim(mainBox:GetText()) == "" and saved ~= "" and not mainBox:HasFocus() then mainBox:SetText(saved) end
	local typed = U.Trim(mainBox:GetText())
	local found = ns.Roster.Find(typed)
	if typed == "" then
		mainLine:SetText("Empty: this character is a main, or says nothing.")
		Kit.Colour(mainLine, "dim")
	elseif not ns.Guild() then
		mainLine:SetText("You are not in a guild: there is no roster to find a main in.")
		Kit.Colour(mainLine, "warn")
	elseif not found then
		mainLine:SetText("No match: nobody in the roster is called that. Nothing is declared.")
		Kit.Colour(mainLine, "warn")
	elseif found.name == me then
		mainLine:SetText("That is this character. Leave the box empty on your main.")
		Kit.Colour(mainLine, "warn")
	else
		mainLine:SetText("Matched: " .. found.name .. ((found.level > 0 or U.ClassName(found.class)) and (" (" .. (U.ClassName(found.class) or "level") .. (found.level > 0 and (" " .. found.level) or "") .. ")") or "") .. ".")
		Kit.Colour(mainLine, "good")
	end
	summary:SetText(table.concat(Summary(), "\n\n"))
end

local function Changed()
	local mine = Store.Char().profile
	mine.role, mine.pve, mine.pvp, mine.rp, mine.svc = role:Get(), pve:Get(), pvp:Get(), rp:Get(), svc:Get()
	-- PvP as the main interest is PvP too ; no PvP, no main interest in it
	mine.pvpmain = mine.pvp and pvpmain:Get() or false
	ns.Roster.ProfileChanged()
	Draw()
end

local function PvpFirst(value)
	if value then pvp:Set(true) end
	Changed()
end

-- The name typed must be a roster member's, whatever its capitals ; it is saved as the roster spells it.
-- Anything else declares nothing.
local function MainTyped(text, typed)
	if not typed then return end
	local found = ns.Roster.Find(text)
	Store.Char().profile.main = (found and found.name ~= ns.Me()) and found.name or nil
	ns.Roster.ProfileChanged()
	Draw()
end

local function Build(frame)
	page = frame
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT

	local about = Kit.Heading(page, "About this character")
	about:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -3)
	about:SetWidth(LEFT_WIDTH)
	who = Kit.Text(page, 14, "goldHi")
	who:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -22)
	who:SetWidth(LEFT_WIDTH)

	local roleLabel = Kit.Text(page, 12, "text")
	roleLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -58)
	roleLabel:SetWidth(120)
	roleLabel:SetText("Preferred role")
	role = Kit.Choice(page, 130, { { "-", "Not said" }, { "T", "Tank" }, { "H", "Healer" }, { "D", "Damage" } }, Changed)
	role:SetPoint("TOPLEFT", page, "TOPLEFT", 130, -54)
	local likeLabel = Kit.Text(page, 12, "text")
	likeLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -92)
	likeLabel:SetWidth(120)
	likeLabel:SetText("I enjoy")
	pve = Kit.Check(page, "PvE", Changed)
	pve:SetPoint("TOPLEFT", page, "TOPLEFT", 130, -90)
	pvp = Kit.Check(page, "PvP", Changed)
	pvp:SetPoint("LEFT", pve, "RIGHT", 16, 0)
	rp = Kit.Check(page, "RP", Changed)
	rp:SetPoint("LEFT", pvp, "RIGHT", 16, 0)
	svc = Kit.Check(page, "Inquisitor service", Changed)
	svc:SetPoint("TOPLEFT", page, "TOPLEFT", 130, -134)
	Kit.Tip(svc, "Inquisitor service", "You would like to help run the guild: recruiting, events, ceremonies and records. It changes no rank.")
	pvpmain = Kit.Check(page, "PvP is my main interest", PvpFirst)
	pvpmain:SetPoint("TOPLEFT", page, "TOPLEFT", 130, -112)
	Kit.Tip(pvpmain, "PvP is my main interest", "Ticks PvP as well. The guild's paths read it: a PvP rank may ask for it (Guild, Paths & Promotions). It changes no rank.")

	local mainLabel = Kit.Text(page, 12, "text")
	mainLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -160)
	mainLabel:SetWidth(LEFT_WIDTH)
	mainLabel:SetText("This character is an alt of")
	mainBox = Kit.Edit(page, 260, 22, "profile-main", "your main's name, as the roster shows it", 40)
	mainBox:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -180)
	mainBox.dwOnChange = MainTyped
	-- 0.42.0 : the account's other characters in the guild, found by Dawnwatch, linked with a click
	local family = Kit.Button(page, "Your Characters", 120, 22, "plain")
	family:SetPoint("LEFT", mainBox, "RIGHT", 8, 0)
	family:SetScript("OnClick", function() ns.Fire("ALTS_ASK", true) end)
	Kit.Tip(family, "Your Characters", "Your other characters in this guild that have run Dawnwatch on this account: link them as one player (a main and its alts) without typing, or unlink them.")
	Kit.Tip(mainBox, "Alt of", "Type the name of your main as the guild roster shows it; capitals do not matter. Leave it empty on your main. Guildmates then see your characters together.")
	mainLine = Kit.Text(page, 11, "dim")
	mainLine:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -208)
	mainLine:SetWidth(LEFT_WIDTH)
	local mainHint = Kit.Text(page, 11, "dim")
	mainHint:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -226)
	mainHint:SetWidth(LEFT_WIDTH)
	mainHint:SetHeight(42)
	mainHint:SetWordWrap(true)
	mainHint:SetJustifyV("TOP")
	mainHint:SetText("Only you can say it of this character, and it counts while the main is in the guild. Say it on each alt; say nothing on the main.")

	local rule = page:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -276)
	rule:SetSize(LEFT_WIDTH, 1)
	Kit.Paint(rule, C.goldDim)
	shareProfile = Kit.Check(page, "Share my profile with the guild", function(value)
		Store.Set("shareProfile", value)
		Draw()
	end)
	shareProfile:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -290)
	Kit.Tip(shareProfile, "Share my profile", "Off unless you turn it on: role, what you enjoy and your main then show in guildmates' rosters.")
	local shareHint = Kit.Text(page, 11, "dim")
	shareHint:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -318)
	shareHint:SetWidth(LEFT_WIDTH)
	shareHint:SetHeight(56)
	shareHint:SetWordWrap(true)
	shareHint:SetJustifyV("TOP")
	shareHint:SetText("Off unless you turn it on. It travels with the short hello Dawnwatch sends after you log in, and again a little after you change something here. Turn it off and the next hello takes it back.")

	local right = Kit.Panel(page, C.panel)
	right:SetSize(width - LEFT_WIDTH - 20, height)
	right:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT_WIDTH + 20, 0)
	local inner = width - LEFT_WIDTH - 20 - 20
	local seen = Kit.Heading(right, "What guildmates see")
	seen:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
	seen:SetWidth(inner)
	summary = Kit.Text(right, 12, "text")
	summary:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -30)
	summary:SetWidth(inner)
	summary:SetHeight(height - 44)
	summary:SetWordWrap(true)
	summary:SetJustifyV("TOP")
end

ns.Hub.AddTab({ key = "profile", title = "My Profile", section = "character", order = 7, build = Build, refresh = function()
	ns.Roster.Ask()
	Draw()
end })
ns.Listen("ROSTER_CHANGED", function() ns.Hub.Refresh("profile") end)
ns.Listen("ARTISANS_CHANGED", function() ns.Hub.Refresh("profile") end)
ns.Listen("SETTING_CHANGED", function(key)
	if key == "shareProfile" or key == "shareRecipes" or key == "shareLocation" then ns.Hub.Refresh("profile") end
end)
