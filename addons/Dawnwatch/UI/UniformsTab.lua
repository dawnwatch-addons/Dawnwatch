-- Original Crimson Dawn wardrobe: item-source notes and copyable external dressing rooms.
-- 0.45.0 (the user, 2026-12-24 : "there's a problem with the uniform 3d preview. it's not working") : each uniform is
-- tried on the player's own character here, in the game (UI\GearModel.lua) ; the page only had the links before.
local _, ns = ...
local Kit = ns.Kit
local base = "https://efficient.games/wowf/transmogs/new?"
local GUILD_TABARD = 5976
-- { armour, name, link, where the pieces come from, the pieces tried on = { [slot] = item number } }
local looks = {
	{ "Plate", "Crimson Templar", "race=1&sex=male&armor=plate&shoulder=66267&chest=66662&waist=66378&legs=66667&feet=65870", {
		"Runic Plate Shoulders (12610), Thorium Armor (12405), Thorium Belt (12406), Thorium Leggings (12414), Thorium Boots (12409): Blacksmithing or Auction House.",
		"Optional shield: Aegis of the Scarlet Commander (7726), Scarlet Commander Mograine in Scarlet Monastery Cathedral.",
		"Some dressing-room pieces show a different item name for the same model.",
	}, { [3] = 12610, [5] = 12405, [6] = 12406, [7] = 12414, [8] = 12409 } },
	{ "Mail", "Crimson Guard", "race=1&sex=male&armor=mail&shoulder=65623&chest=66355&wrist=66359&hands=66357&waist=66356&legs=64854&feet=66358", {
		"Herod's Shoulder (7718) and Scarlet Leggings (10330): Herod, Scarlet Monastery Armory.",
		"Scarlet Chestpiece, Gauntlets, Belt, Boots and Wristguards: Scarlet Champion, Centurion, Myrmidon, Soldier and Guardsman respectively, in Scarlet Monastery. Check the Auction House for tradeable pieces.",
	}, { [3] = 7718, [5] = 10328, [9] = 10333, [10] = 10331, [6] = 10329, [7] = 10330, [8] = 10332 } },
	{ "Leather", "Dawn Rider", "race=3&sex=male&armor=leather&head=65685&chest=66389&hands=65490&waist=65069&legs=66390&feet=66391", {
		"Red Defias Mask (7997) is rogue-only, from Defias in Westfall. Same-model option for other leather wearers: Defias Enforcer's Mask (287019), Alcaz Prison trash or Auction House.",
		"Blackened Defias Armor and Belt: Edwin VanCleef and Captain Greenskin in the Deadmines.",
		"Blackened Defias Gloves and Leggings: Defias Overseer / Taskmaster. Boots: Defias Strip Miners. All in the Deadmines.",
	}, { [1] = 287019, [5] = 10399, [10] = 10401, [6] = 10403, [7] = 10400, [8] = 10402 } },
	{ "Cloth", "Dawn Chaplain", "race=1&sex=male&armor=cloth&head=65625&chest=65443&waist=65435&hands=66148&feet=66167", {
		"Whitemane's Chapeau (7720): High Inquisitor Whitemane, Scarlet Monastery Cathedral.",
		"Crimson Silk Robe (7063), Belt (7055), optional Shoulders (7059), Red Mageweave Gloves (10018) and Cindercloth Boots (10044): Tailoring or Auction House.",
	}, { [1] = 7720, [5] = 7063, [6] = 7055, [10] = 10018, [8] = 10044 } },
	{ "Leather", "Theramore Harbor Marshal", "https://www.wowhead.com/transmog-set=159/glyphed-garb-recolor", {
		"Dress leather for docks and ceremonies. Wear the Crimson Dawn tabard and leave the helm hidden.",
		"Swashbuckler's Breastplate (10182), Shoulderpads (10189), Leggings (10188), Gloves (10186), Belt (10190) and Boots (10183): check the Auction House. The full set requires level 53.",
		"Shoulderpads also drop from Black Wyrmkin and Spirestone Reavers. Red Swashbuckler's Shirt (6796): Tailoring or Auction House.",
	}, { [3] = 10189, [5] = 10182, [4] = 6796, [10] = 10186, [6] = 10190, [7] = 10188, [8] = 10183 } },
}
local MODEL_WIDTH = 330
local view, shown

-- The uniform on the player's own character, the guild's tabard over it.
local function Wear()
	local row = looks[shown or 1]
	if not (view and row) then return end
	local worn = { [19] = GUILD_TABARD }
	for slot, id in pairs(row[5]) do worn[slot] = id end
	view:Wear("uniform:" .. row[2], worn, row[2] .. ", on your own character")
end

local function Label(frame, width, size, color, above, gap)
	local line = Kit.Text(frame, size, color)
	line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
	line:SetWidth(width)
	line:SetWordWrap(true)
	return line
end

local function Build(frame)
	local width = ns.Hub.PAGE_WIDTH - MODEL_WIDTH - 28
	view = ns.GearModel.Make(frame, MODEL_WIDTH, ns.Hub.PAGE_HEIGHT)
	ns.Hub.Grow(view.frame, frame, ns.Hub.PAGE_WIDTH - MODEL_WIDTH, 0, MODEL_WIDTH, ns.Hub.PAGE_HEIGHT, true, true)

	local url, linkHint, pendingLink
	local title, items
	local function Show(i)
		local row = looks[i]
		if not row then return end
		shown = i
		title:SetText(row[2] .. " · " .. row[1])
		items:SetText(table.concat(row[4], "\n\n"))
		local reference = row[3]:sub(1, 8) == "https://"
		pendingLink = reference and row[3] or (base .. row[3])
		linkHint:SetText(reference and "On the web: a model of the same look. Copy the link into your browser."
			or "On the web: the same look in a dressing room. Copy the link into your browser.")
		url:ClearFocus()
		url:Hide()
		Wear()
	end
	local options = {}
	for _, i in ipairs({1, 2, 3, 5, 4}) do
		local row = looks[i]
		options[#options + 1] = { i, row[1] == "Leather" and (row[1] .. ": " .. row[2]) or row[1] }
	end
	local choice = Kit.Choice(frame, 258, options, Show)
	choice:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -3)
	title = Label(frame, width, 19, "goldHi", choice, 14)
	items = Label(frame, width, 13, "text", title, 12)
	local tabard = Label(frame, width, 12, "dim", items, 18)
	tabard:SetText("Wear your guild's tabard with it: Rebecca Laughlin sells Guild Tabards in Stormwind (64.0, 77.3). These looks are optional.")
	linkHint = Label(frame, width, 12, "gold", tabard, 18)
	local button = Kit.Button(frame, "Select link to copy", 162, 24, "gold")
	button:SetPoint("TOPLEFT", linkHint, "BOTTOMLEFT", 0, -8)
	url = Kit.Edit(frame, width, 23, "uniform-url", "Uniform preview link", 400)
	url:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -8)
	url:Hide()
	button:SetScript("OnClick", function()
		url:SetText(pendingLink or "")
		url:Show()
		url:SetFocus()
		url:HighlightText()
	end)
	choice:Set(1)
	Show(1)
end
ns.Hub.AddTab({ key="uniforms", title="Uniforms", section="character", order=20, build=Build, refresh=Wear,
	about="Five optional Crimson Dawn uniforms on your own character in 3D, where each piece comes from, and links to share." })
