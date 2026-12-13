-- Scarlet-inspired uniform proposals in the existing Character section, using Dawnwatch's Kit and GearModel.
local ADDON, ns = ...
local Kit, Uniforms, Data = ns.Kit, ns.Uniforms, ns.UniformData
local page, content, choice, summary, list, details, model, export, exportTitle, exportBox
local itemButton, pageButton, selected, selectedItem

local function Class() return type(ns.MyClass) == "function" and ns.MyClass() or nil end

local function Copy(title, value)
	if not value then return end
	exportTitle:SetText(title .. " - Ctrl+C to copy")
	exportBox:SetText(value)
	content:Hide()
	export:Show()
	exportBox:Select()
end

local function Select(item)
	selectedItem = item and item.def or nil
	if not selectedItem then
		details:SetText("Choose an item to see its source and copy its item page.")
		itemButton:SetOn(false); pageButton:SetOn(false)
		return
	end
	local def = selectedItem
	details:SetText(def.source .. "\n" .. def.evidence .. (def.note and (". " .. def.note) or ""))
	itemButton:SetOn(true); pageButton:SetOn(true)
end

local function Row(row)
	Kit.Links(row, true)
	row.icon = Kit.Icon(row, 30)
	row.icon:SetPoint("LEFT", row, "LEFT", 5, 0)
	row.name = Kit.Text(row, 12, "goldHi")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -5)
	row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -5, -5)
	row.name:SetWordWrap(false)
	row.meta = Kit.Text(row, 10, "dim")
	row.meta:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -24)
	row.meta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -5, -24)
	row.meta:SetWordWrap(false)
end

local function Fill(row, item)
	local def = item.def
	row.icon:SetItem(def.id)
	row.icon:SetLink("item:" .. def.id, Uniforms.ItemLink(def.id))
	row.name:SetText(Uniforms.ItemLink(def.id) .. (def.optional and " (optional)" or ""))
	row.meta:SetText(Uniforms.ItemInfo(def))
	Kit.LinkTip(row, "item:" .. def.id, { def.source, def.evidence, def.note or "Shift-click to insert the item into your chat box." })
end

local function Draw()
	if not page then return end
	local key = choice:Get() or Uniforms.Default(Class())
	local def = Uniforms.Get(key)
	if not def then return end
	summary:SetText(def.text)
	local rows = {}
	for _, item in ipairs(Uniforms.Items(key)) do rows[#rows + 1] = { key = item.id, def = item } end
	if selected ~= key then selected, selectedItem = key, nil end
	list:SetItems(rows, "No uniform items are listed.")
	local picked
	for _, row in ipairs(rows) do if selectedItem and row.key == selectedItem.id then picked = row end end
	picked = picked or rows[1]
	if picked then list:Select(picked.key) end
	Select(picked)
	if model and type(model.Wear) == "function" then
		local ok = pcall(model.Wear, model, key .. ":" .. (Class() or ""), Uniforms.ModelItems(key, Class()), "Uniform preview on your character")
		if not ok and model.caption then model.caption:SetText("3D preview is unavailable. Copy the outfit link to preview in a browser.") end
	end
end

local function Build(frame)
	content = CreateFrame("Frame", nil, frame)
	content:SetAllPoints(frame)
	page = content
	local width, height = ns.Hub.PAGE_WIDTH, ns.Hub.PAGE_HEIGHT
	local title = Kit.Text(page, 17, "goldHi")
	title:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -2)
	title:SetText("Crimson Dawn Uniforms")
	local options = {}
	for _, set in ipairs(Uniforms.List()) do options[#options + 1] = { set.key, set.armor .. " - " .. set.title } end
	choice = Kit.Choice(page, 340, options, function() Draw() end)
	choice:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30)
	choice:Set(Uniforms.Default(Class()))
	Kit.Tip(choice, "Scarlet-inspired guild uniforms", Data.rules)
	local instruction = Kit.Text(page, 10, "dim")
	instruction:SetPoint("LEFT", choice, "RIGHT", 12, 0)
	instruction:SetText("Appearance proposals; no rank restriction.")
	summary = Kit.Text(page, 11, "text")
	summary:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -61)
	summary:SetPoint("TOPRIGHT", page, "TOPRIGHT", -2, -61)
	summary:SetHeight(36); summary:SetWordWrap(true)

	local ok, made
	if ns.GearModel and type(ns.GearModel.Make) == "function" then ok, made = pcall(ns.GearModel.Make, page, 246, height - 116) end
	if ok and made and made.frame then
		model = made
	else
		model = { frame = Kit.Well(page) }
		model.frame:SetSize(246, height - 116)
		model.caption = Kit.Text(model.frame, 12, "dim")
		model.caption:SetPoint("TOPLEFT", model.frame, "TOPLEFT", 12, -12)
		model.caption:SetWidth(222); model.caption:SetWordWrap(true)
		model.caption:SetText("3D preview is unavailable. Copy the outfit link to preview in a browser.")
	end
	model.frame:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -104)
	ns.Hub.Grow(model.frame, page, 0, 104, 246, height - 116, false, true)

	local right, wide = 260, width - 260
	list = Kit.List(page, wide, height - 244, 46, Row, Fill)
	list:SetPoint("TOPLEFT", page, "TOPLEFT", right, -104)
	ns.Hub.Grow(list, page, right, 104, wide, height - 244, true, true)
	list.onSelect = Select
	details = Kit.Text(page, 11, "text")
	details:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", right + 2, 68)
	details:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -2, 68)
	details:SetHeight(64); details:SetWordWrap(true); details:SetJustifyV("TOP")

	itemButton = Kit.Button(page, "Item Details", 90, 24, "plain")
	itemButton:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", right, 38)
	itemButton:SetScript("OnClick", function()
		if selectedItem then Kit.OpenLink("item:" .. selectedItem.id, Uniforms.ItemLink(selectedItem.id), "LeftButton") end
	end)
	pageButton = Kit.Button(page, "Copy Item Page", 114, 24, "plain")
	pageButton:SetPoint("LEFT", itemButton, "RIGHT", 4, 0)
	pageButton:SetScript("OnClick", function()
		if selectedItem then Copy("ForeverDB item page", Uniforms.ItemURL(selectedItem.id)) end
	end)
	local outfitButton = Kit.Button(page, "Copy Outfit Link", 124, 24, "gold")
	outfitButton:SetPoint("LEFT", pageButton, "RIGHT", 4, 0)
	outfitButton:SetScript("OnClick", function() Copy("Dress-up link", Uniforms.DressingURL(selected, Class())) end)
	local allButton = Kit.Button(page, "Copy Item List", 110, 24, "plain")
	allButton:SetPoint("LEFT", outfitButton, "RIGHT", 4, 0)
	allButton:SetScript("OnClick", function() Copy("Uniform and sources", Uniforms.Export(selected, Class())) end)
	Kit.Tip(outfitButton, "Preview in a browser", "Copy this link, then open it in a browser. The viewer lets you change race and sex. Its tabard may be generic.")
	local credit = Kit.Text(page, 10, "dim")
	credit:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", right + 2, 0)
	credit:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -2, 0)
	credit:SetHeight(34); credit:SetWordWrap(true)
	credit:SetText("Item data: ForeverDB (foreverdb.net). Viewer: Efficient Games.\nPreview only; armor, level and appearance-unlock rules apply.")

	export = Kit.Panel(frame)
	export:SetPoint("TOPLEFT", page, "TOPLEFT", 70, -60)
	export:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 12)
	export:SetFrameLevel(page:GetFrameLevel() + 40)
	exportTitle = Kit.Text(export, 12, "goldHi")
	exportTitle:SetPoint("TOPLEFT", export, "TOPLEFT", 12, -12)
	local close = Kit.Button(export, "Close", 70, 22, "plain")
	close:SetPoint("TOPRIGHT", export, "TOPRIGHT", -8, -6)
	close:SetScript("OnClick", function() export:Hide(); content:Show() end)
	exportBox = Kit.Paste(export, width - 124, height - 126, "uniform-export", "")
	exportBox:SetPoint("TOPLEFT", export, "TOPLEFT", 10, -38)
	exportBox:SetPoint("BOTTOMRIGHT", export, "BOTTOMRIGHT", -10, 10)
	export:Hide()
end

ns.Hub.AddTab({ key = "uniforms", title = "Uniforms", section = "character", order = 6, build = Build, refresh = Draw,
	about = "Scarlet-inspired cloth, leather, mail and plate proposals, item sources, and dress-up links." })
