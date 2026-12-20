-- Dawnwatch: the window that asks about the account's other characters in the guild (0.42.0 ; Features\Alts.lua). It
-- opens by itself once a session when there is something to ask (never in a fight), and with /dw alts or My Profile's
-- button. Link (with the main chosen), Not Now, Never ; once linked : Unlink. Where a hand claim and the link
-- disagree, the player chooses which stands.
local ADDON, ns = ...

local U, Kit = ns.Util, ns.Kit

local AltsDialog = ns.Part("AltsDialog")

local WINDOW = "DawnwatchAlts"
local WIDTH, HEIGHT = 460, 286

local window, intro, mainLabel, mainChoice, status, conflict, useLink, useHand, link, later, never, unlink

local function Words(other)
	local class = U.ClassName(other.class)
	local bits = {}
	if class then bits[#bits + 1] = class end
	if other.level and other.level > 0 then bits[#bits + 1] = tostring(other.level) end
	return U.ClassText(other.class, other.name) .. (#bits > 0 and (" (" .. table.concat(bits, " ") .. ")") or "")
end

local function List(names)
	if #names <= 1 then return names[1] or "" end
	return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

local function Draw()
	if not window or not window:IsShown() then return end
	local Alts = ns.Alts
	local others, undecided, main = Alts.Others(), Alts.Undecided(), Alts.Main()
	local guild = ns.Guild() or "your guild"
	local asking = #undecided > 0
	local words = {}
	for _, other in ipairs(asking and undecided or others) do words[#words + 1] = Words(other) end
	if #others == 0 then
		intro:SetText("Dawnwatch knows none of your other characters in " .. guild .. ". It learns each one the first time you log in on it with Dawnwatch.")
	elseif asking then
		intro:SetText("Dawnwatch found more of your characters in " .. guild .. ": " .. List(words) .. ".\n\nLink them as one player? Rosters then show "
			.. "your alts under your main. Each alt says so itself, with its profile, while \"Share my profile\" is on; your account is never named.")
	elseif main then
		local alts = {}
		for _, other in ipairs(others) do
			if other.name ~= main and Alts.Linked(other.name) then alts[#alts + 1] = other.name end
		end
		if main ~= ns.Me() then table.insert(alts, 1, ns.Me() .. " (this one)") end
		intro:SetText("Linked as one player in " .. guild .. ": " .. main .. (main == ns.Me() and " (this one)" or "") .. " is the main"
			.. (#alts > 0 and (", with " .. List(alts) .. " as alts.") or ".") .. "\n\nAn alt's own Dawnwatch says it of itself on its next login.")
	else
		intro:SetText("Your characters in " .. guild .. ": " .. List(words) .. ". They are not linked.")
	end
	-- the main to choose : this character or one of the others
	local options = { { ns.Me(), ns.Me() .. " (this one)" } }
	for _, other in ipairs(others) do options[#options + 1] = { other.name, other.name } end
	mainChoice:SetOptions(options)
	local chosen = mainChoice:Get()
	local valid = false
	for _, option in ipairs(options) do if option[1] == chosen then valid = true end end
	if not valid then mainChoice:Set(main or Alts.Suggested(others)) end
	local any = #others > 0
	mainLabel:SetShown(any)
	mainChoice:SetShown(any)
	link:SetShown(any)
	link:SetLabel(main and not asking and "Link Again" or "Link")
	later:SetLabel(asking and "Not Now" or "Close")
	never:SetShown(asking)
	unlink:SetShown(main ~= nil and not asking)
	-- a hand claim the link does not match
	local clash = Alts.Conflict()
	conflict:SetShown(clash ~= nil)
	useLink:SetShown(clash ~= nil)
	useHand:SetShown(clash ~= nil)
	if clash then
		conflict:SetText("This character says by hand (My Profile) it is an alt of " .. clash.hand .. "; the link makes it "
			.. (clash.link and ("an alt of " .. clash.link) or "the main") .. ". Which stands?")
	end
	status:SetText("")
end

local function Names(list)
	local out = {}
	for _, other in ipairs(list) do out[#out + 1] = other.name end
	return out
end

local function Build()
	window = Kit.Window(WINDOW, WIDTH, HEIGHT, "Your Characters", false)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	window:Hide()
	local top, left, inner = window.dwTop, 16, WIDTH - 32

	intro = Kit.Text(window, 12, "text")
	intro:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 10))
	intro:SetWidth(inner)
	intro:SetHeight(96)
	intro:SetWordWrap(true)
	intro:SetJustifyV("TOP")

	mainLabel = Kit.Text(window, 12, "gold")
	mainLabel:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 116))
	mainLabel:SetText("Your main:")
	mainChoice = Kit.Choice(window, 230, { { "", "" } }, function() end)
	mainChoice:SetPoint("TOPLEFT", window, "TOPLEFT", left + 90, -(top + 112))
	Kit.Tip(mainChoice, "Your main", "The character the others are alts of. Suggested: the one with the most time played (else the highest level).")

	conflict = Kit.Text(window, 11, "warn")
	conflict:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 144))
	conflict:SetWidth(inner)
	conflict:SetWordWrap(true)
	useLink = Kit.Button(window, "The Link", 96, 22, "plain")
	useLink:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(top + 178))
	useLink:SetScript("OnClick", function() ns.Alts.Resolve("link") Draw() end)
	Kit.Tip(useLink, "The Link", "This character becomes what the link says; its own claim is replaced.")
	useHand = Kit.Button(window, "My Own Claim", 110, 22, "plain")
	useHand:SetPoint("LEFT", useLink, "RIGHT", 6, 0)
	useHand:SetScript("OnClick", function() ns.Alts.Resolve("hand") Draw() end)
	Kit.Tip(useHand, "My Own Claim", "Keep what this character says in My Profile; it leaves the link.")

	status = Kit.Text(window, 11, "dim")
	status:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", left, 42)
	status:SetWidth(inner)

	link = Kit.Button(window, "Link", 90, 24, "gold")
	link:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", left, 12)
	link:SetScript("OnClick", function()
		local others = ns.Alts.Others()
		local undecided = ns.Alts.Undecided()
		local ok, why = ns.Alts.Link(mainChoice:Get(), Names(#undecided > 0 and undecided or others))
		if not ok then
			status:SetText(why)
			return
		end
		Draw()
	end)
	Kit.Tip(link, "Link", "Link this character and the others shown as one player, with the main chosen.")
	later = Kit.Button(window, "Not Now", 90, 24, "plain")
	later:SetPoint("LEFT", link, "RIGHT", 6, 0)
	later:SetScript("OnClick", function() window:Hide() end)
	Kit.Tip(later, "Not Now", "Ask again next time you log in.")
	never = Kit.Button(window, "Never", 80, 24, "plain")
	never:SetPoint("LEFT", later, "RIGHT", 6, 0)
	never:SetScript("OnClick", function()
		ns.Alts.Never(Names(ns.Alts.Undecided()))
		ns.Print("Dawnwatch will not ask about those characters again. /dw alts links them whenever you like.")
		window:Hide()
	end)
	Kit.Tip(never, "Never", "Do not ask about these characters again. /dw alts still links them.")
	unlink = Kit.Button(window, "Unlink", 80, 24, "danger")
	unlink:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -left, 12)
	unlink:SetScript("OnClick", function()
		ns.Alts.Unlink()
		ns.Print("Unlinked. Each alt takes back what the link said on its next login; claims made by hand stay.")
		Draw()
	end)
	Kit.Tip(unlink, "Unlink", "Your characters are no longer linked. Claims you made by hand in My Profile stay.")
end

function AltsDialog.Open()
	if not window then Build() end
	window:Show()
	Draw()
end

function AltsDialog.IsOpen() return window ~= nil and window:IsShown() end

function AltsDialog.Init()
	ns.Listen("ALTS_ASK", function() AltsDialog.Open() end)
	ns.Listen("ALTS_CHANGED", Draw)
	ns.Listen("ROSTER_CHANGED", Draw)
end
