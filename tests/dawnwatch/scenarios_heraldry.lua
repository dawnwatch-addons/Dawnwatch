scenario("crimson hall: top-wrapped ribbons, safe hit targets and compact option", function(sim, check)
	local A = sim.client("Lira Moss", { guild = "Lantern Company", class = "MAGE" })
	A.ns.Store.Set("christmas", "off")
	sim.advance(40)
	A:slash("/dw home")
	local hub = A.env.DawnwatchHub
	local rail = hub.dwHallStandards
	local left, right, side, page = sim.rect(rail[1]), sim.rect(rail[2]), sim.rect(hub.side), sim.rect(hub.dwHallBorder)
	check(#rail == 2 and sim.visible(rail[1]) and sim.visible(rail[2]), "both standards draw in the default hall")
	check(left[3] < side[1] and right[1] > page[3], "standards clear sidebar labels and content", left[3] .. "/" .. side[1] .. " " .. right[1] .. "/" .. page[3])
	local seam, header, rally = sim.rect(hub.dwHallSeam), sim.rect(hub.header), sim.rect(hub.rally)
	check(math.abs(left[4] - header[4]) <= 2 and math.abs(right[4] - header[4]) <= 2,
		"both ribbons start at the header's upper edge, not beneath it")
	check(seam[1] < left[3] and seam[3] > right[1] and seam[4] <= left[4] and seam[4] > left[4] - 6,
		"the continuous top seam joins both shoulder wraps")
	check(rail[1]:GetHeight() == 445 and rail[2]:GetHeight() == 445 and left[2] > side[2] + 48,
		"long flowing ribbons still clear the footer")
	check(right[1] > rally[3], "the right ribbon clears Rally for Backup")
	local title, gotoRect = sim.rect(hub.under), sim.rect(hub.goTo)
	check(title[3] <= gotoRect[1] and title[1] > left[3], "banner title clears ribbon and search controls")
	-- 0.39.1 (the user: "the guild logo is no longer inside of the circle", "the banners on the side look a little
	-- stretched") : the crest stays in the game's round portrait in the window's corner, as in every style, and the
	-- guild's name starts right of it ; the standards show only their cloth's 44 of 64 columns, at the shape drawn
	-- (44 x 512)
	local portrait = hub.PortraitContainer.portrait
	check(sim.visible(portrait) and tostring(portrait:GetTexture()):find("\\Media\\portrait", 1, true)
		and title[1] > sim.rect(portrait)[3], "0.39.1: the guild's crest stays in the round portrait in the corner, the name right of it")
	local drawn = A.ns.Heraldry.STANDARD_WIDTH / 512
	for index, flag in ipairs(rail) do
		local coords = rawget(flag, "_coords") or {}
		local l, r = coords[1] or 0, coords[2] or 1
		local columns = math.abs(r - l) * 64
		check(math.abs(columns - A.ns.Heraldry.STANDARD_WIDTH) < 0.01 and math.min(l, r) == 0
			and math.abs(flag:GetWidth() / flag:GetHeight() / drawn - 1) < 0.03 and (index == 1) == (l < r),
			"0.39.1: standard " .. index .. " shows its cloth at the shape drawn, the right one mirrored", columns)
	end
	local outer = hub.dwHallBorder
	A:slash("/dw forming")
	check(A.ns.Hub.Current() == "forming" and hub.dwHallBorder == outer and A:sees("Post a group"), "one ornament frame works without replacing each interior page")
	A:screen(1024, 720)
	local _, scale, width, height = A.ns.Hub.Fit()
	check(scale * width <= 1025 and scale * height <= 721, "ornate mode fits a smaller viewport")
	A:slash("/dw roster")
	check(A:sees("Online only") and A:sees("All ranks"), "roster controls remain available")
	A.ns.Store.Set("heraldry", false)
	A:reload()
	A:slash("/dw roster")
	local compact = A.env.DawnwatchHub
	check(not rawget(compact, "dwHallStandards") and not rawget(compact, "dwHallBorder"), "compact returns the classic frame")
	check(compact:GetWidth() == 980 and A:sees("Online only"), "compact returns the old width and keeps views working", compact:GetWidth())
end)
