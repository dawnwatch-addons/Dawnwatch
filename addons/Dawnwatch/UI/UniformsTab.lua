-- Original Crimson Dawn wardrobe: item-source notes and copyable external dressing rooms.
local _, ns = ...
local Kit = ns.Kit
local base = "https://efficient.games/wowf/transmogs/new?"
local looks = {
	{ "Plate", "Crimson Templar", "race=1&sex=male&armor=plate&shoulder=66267&chest=66662&waist=66378&legs=66667&feet=65870", {
		"Runic Plate Shoulders (12610), Thorium Armor (12405), Thorium Belt (12406), Thorium Leggings (12414), Thorium Boots (12409): Blacksmithing or Auction House.",
		"Optional shield: Aegis of the Scarlet Commander (7726), Scarlet Commander Mograine in Scarlet Monastery Cathedral.",
		"Some dressing-room pieces show a different item name for the same model.",
	} },
	{ "Mail", "Crimson Guard", "race=1&sex=male&armor=mail&shoulder=65623&chest=66355&wrist=66359&hands=66357&waist=66356&legs=64854&feet=66358", {
		"Herod's Shoulder (7718) and Scarlet Leggings (10330): Herod, Scarlet Monastery Armory.",
		"Scarlet Chestpiece, Gauntlets, Belt, Boots and Wristguards: Scarlet Champion, Centurion, Myrmidon, Soldier and Guardsman respectively, in Scarlet Monastery. Check the Auction House for tradeable pieces.",
	} },
	{ "Leather", "Dawn Rider", "race=3&sex=male&armor=leather&head=65685&chest=66389&hands=65490&waist=65069&legs=66390&feet=66391", {
		"Red Defias Mask (7997) is rogue-only, from Defias in Westfall. Same-model option for other leather wearers: Defias Enforcer's Mask (287019), Alcaz Prison trash or Auction House.",
		"Blackened Defias Armor and Belt: Edwin VanCleef and Captain Greenskin in the Deadmines.",
		"Blackened Defias Gloves and Leggings: Defias Overseer / Taskmaster. Boots: Defias Strip Miners. All in the Deadmines.",
	} },
	{ "Cloth", "Dawn Chaplain", "race=1&sex=male&armor=cloth&head=65625&chest=65443&waist=65435&hands=66148&feet=66167", {
		"Whitemane's Chapeau (7720): High Inquisitor Whitemane, Scarlet Monastery Cathedral.",
		"Crimson Silk Robe (7063), Belt (7055), optional Shoulders (7059), Red Mageweave Gloves (10018) and Cindercloth Boots (10044): Tailoring or Auction House.",
	} },
	{ "Leather", "Theramore Harbor Marshal", "https://www.wowhead.com/transmog-set=159/glyphed-garb-recolor", {
		"Dress leather for docks and ceremonies. Wear the Crimson Dawn tabard and leave the helm hidden.",
		"Swashbuckler's Breastplate (10182), Shoulderpads (10189), Leggings (10188), Gloves (10186), Belt (10190) and Boots (10183): check the Auction House. The full set requires level 53.",
		"Shoulderpads also drop from Black Wyrmkin and Spirestone Reavers. Red Swashbuckler's Shirt (6796): Tailoring or Auction House.",
	} },
}
local function label(frame, text, x, y, width, size, color)
	local line = Kit.Text(frame, size, color)
	line:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
	line:SetWidth(width)
	line:SetWordWrap(true)
	line:SetText(text)
	return line
end
local function Build(frame)
	local width = ns.Hub.PAGE_WIDTH - 16
	local title = label(frame, "", 8, 38, width, 19, "goldHi")
	local items = label(frame, "", 8, 74, width, 13, "text")
	label(frame, "Wear your actual Crimson Dawn tabard. Rebecca Laughlin sells Guild Tabards in Stormwind (64.0, 77.3). Your guild crest won't show in the external preview. These looks are optional.", 8, 218, width, 12, "dim")
	local linkHint = label(frame, "", 8, 274, width, 12, "gold")
	local pendingLink
	local url = Kit.Edit(frame, width, 23, "uniform-url", "Uniform preview link", 400)
	url:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -324)
	url:Hide()
	local button = Kit.Button(frame, "Select link to copy", 162, 24, "gold")
	button:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -294)
	button:SetScript("OnClick", function()
		url:SetText(pendingLink or "")
		url:Show()
		url:SetFocus()
		url:HighlightText()
	end)
	local function Show(i)
		local row = looks[i]
		if not row then return end
		title:SetText(row[2] .. " · " .. row[1])
		items:SetText(table.concat(row[4], "\n\n"))
		local reference = row[3]:sub(1, 8) == "https://"
		pendingLink = reference and row[3] or (base .. row[3])
		linkHint:SetText(reference and "Copy the 3D model reference. It is not a saved Forever outfit."
			or "Copy this dressing-room link and paste it into your web browser.")
		url:ClearFocus()
		url:Hide()
	end
	local options = {}
	for _, i in ipairs({1, 2, 3, 5, 4}) do
		local row = looks[i]
		options[#options + 1] = { i, row[1] == "Leather" and (row[1] .. ": " .. row[2]) or row[1] }
	end
	local choice = Kit.Choice(frame, 258, options, Show)
	choice:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -3)
	choice:Set(1)
	Show(1)
end
ns.Hub.AddTab({ key="uniforms", title="Uniforms", section="character", order=20, build=Build,
	about="Five optional Crimson Dawn uniforms, item sources, and copyable preview links." })
