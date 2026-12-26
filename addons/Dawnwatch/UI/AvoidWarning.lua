-- Dawnwatch: the warning that someone on the guild's avoid list is in the player's group, or invites them (0.46.0 ;
-- Features\Avoid.lua says when). A window of its own near the top of the screen, never shown in a fight ; an
-- invitation's lies lower, clear of the game's own Accept and Decline, and goes when the invitation does.
local ADDON, ns = ...

local Kit = ns.Kit
local C = Kit.C

local Warning = ns.Part("AvoidWarning")

local MOST = 6                                   -- names in the window ; more are counted
local PLACE = { group = -150, invite = -330, test = -150 }

local window, mode
local moved = {}                                 -- mode -> the player dragged it there this session

local function Build()
	window = Kit.Panel(UIParent, C.bg, C.goldHi, "DawnwatchAvoid")
	window:SetSize(440, 140)
	window:SetFrameStrata("DIALOG")
	window:SetFrameLevel(120)
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if mode then moved[mode] = true end
	end)
	window:Hide()
	local band = window:CreateTexture(nil, "BORDER")
	band:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -4)
	band:SetPoint("TOPRIGHT", window, "TOPRIGHT", -4, -4)
	band:SetHeight(28)
	Kit.Paint(band, C.crimson)
	window.title = Kit.Text(window, 15, "goldHi", "LEFT", "OUTLINE")
	window.title:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -10)
	window.title:SetText("Avoid list")
	window.head = Kit.Text(window, 13, "text")
	window.head:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -42)
	window.head:SetWidth(412)
	window.names = {}
	for index = 1, MOST + 1 do
		local line = Kit.Text(window, 12, "text")
		line:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -44 - index * 18)
		line:SetWidth(412)
		window.names[index] = line
	end
	local ok = Kit.Button(window, "OK", 90, 24, "gold")
	ok:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 12, 10)
	ok:SetScript("OnClick", function() window:Hide() end)
	local open = Kit.Button(window, "Open Avoid List", 140, 24, "plain")
	open:SetPoint("LEFT", ok, "RIGHT", 8, 0)
	open:SetScript("OnClick", function()
		window:Hide()
		ns.Fire("OPEN_AVOID")
	end)
end

function Warning.Show(hits, which)
	if #hits == 0 then return end
	if not window then Build() end
	if which ~= mode and not moved[which] then
		window:ClearAllPoints()
		window:SetPoint("TOP", UIParent, "TOP", 0, PLACE[which] or PLACE.group)
	end
	mode = which
	if which == "invite" then
		window.head:SetText("Someone your guild avoids invites you to a group:")
	elseif which == "test" then
		window.head:SetText("This is what a warning looks like:")
	else
		window.head:SetText(#hits == 1 and "Someone your guild avoids is in your group:" or "Players your guild avoids are in your group:")
	end
	local shown = math.min(#hits, MOST)
	for index, line in ipairs(window.names) do
		local hit = hits[index]
		if index <= shown then
			local why = ns.Avoid.Why(hit)
			line:SetText(ns.Avoid.Who(hit) .. (why ~= "" and ("  " .. why) or ""))
		elseif index == shown + 1 and #hits > shown then
			line:SetText("and " .. (#hits - shown) .. " more")
		else
			line:SetText("")
		end
	end
	window:SetHeight(100 + (shown + (#hits > shown and 1 or 0)) * 18)
	window:Show()
end

function Warning.Shown() return window ~= nil and window:IsShown() and mode or nil end

function Warning.Login()
	ns.Listen("AVOID_WARN", Warning.Show)
	ns.Listen("AVOID_INVITE_GONE", function() if Warning.Shown() == "invite" then window:Hide() end end)
	-- the last of them left the group
	ns.Listen("AVOID_GROUP", function(hits) if Warning.Shown() == "group" and #hits == 0 then window:Hide() end end)
end
