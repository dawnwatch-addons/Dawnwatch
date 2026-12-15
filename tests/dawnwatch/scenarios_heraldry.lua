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
	check(hub.header.dwHallCrest:GetWidth() >= 50, "header uses the readable Crimson Dawn crest")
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
