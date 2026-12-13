-- Scenarios for 0.18.0 : the window on any screen (its grip, the zoom, the text size, fitting the screen).
-- Joined to scenarios.lua by run.py.

-- The lists (Kit.List) a client shows now, on the page with that key.
local Visible -- sim.visible, set by the scenario
local function ListsOn(client, key)
	local out = {}
	for _, widget in ipairs(client.widgets) do
		if rawget(widget, "dwRowHeight") and Visible(widget) then
			local frame = widget
			while frame and rawget(frame, "dwPage") == nil do frame = frame._parent end
			if frame and frame.dwPage == key then out[#out + 1] = widget end
		end
	end
	return out
end

local function Near(a, b) return math.abs(a - b) < 0.01 end

scenario("window: the grip makes the hub bigger, every page follows, and it never leaves the screen", function(sim, check)
	Visible = sim.visible
	local A, B = Guild(sim, 2)
	sim.advance(30)
	A:slash("/dw roster")
	local hub = A.env.DawnwatchHub
	local Hub = A.ns.Hub
	local W0, H0 = Hub.MIN_WIDTH, Hub.MIN_HEIGHT
	check(Near(hub:GetWidth(), W0) and Near(hub:GetHeight(), H0), "the window starts at the size every page was laid out for", hub:GetWidth() .. " x " .. hub:GetHeight())
	check(hub.dwGrip ~= nil and hub._resizable and hub._bounds[1] == W0 and hub._bounds[2] == H0, "it has a grip, and is never made smaller than that")
	local roster = ListsOn(A, "roster")[1]
	local rowsBefore, listWidth, listHeight = #roster.rows, roster:GetWidth(), roster:GetHeight()

	A:resize(hub, W0 + 300, H0 + 220)
	check(Near(hub:GetWidth(), W0 + 300) and Near(hub:GetHeight(), H0 + 220), "dragged bigger", hub:GetWidth() .. " x " .. hub:GetHeight())
	check(A.ns.Store.db.hub.w == W0 + 300 and A.ns.Store.db.hub.h == H0 + 220, "and the size is kept")
	local pageW, pageH = Hub.PageSize()
	check(Near(pageW, Hub.PAGE_WIDTH + 300) and Near(pageH, Hub.PAGE_HEIGHT + 220), "the page has the room", pageW .. " x " .. pageH)
	check(Near(roster:GetHeight(), listHeight + 220) and #roster.rows >= rowsBefore + 9, "the roster shows more members", #roster.rows .. " rows, were " .. rowsBefore)
	check(Near(roster:GetWidth(), listWidth), "its columns stay as they were")
	local visibleRows = 0
	for _, row in ipairs(roster.rows) do if row:GetWidth() > 0 then visibleRows = visibleRows + 1 end end
	check(visibleRows == #roster.rows, "every row made has its width")
	check(Near(hub.bandWidth, W0 + 300 - 2 * hub.dwInset + 2), "the band is as wide as the window", tostring(hub.bandWidth))
	local part = (hub.bandHeight / hub.bandWidth) * 1024 / 128
	check(hub.banner._coords[2] == 1 and Near(hub.banner._coords[4] - hub.banner._coords[3], part), "and Theramore is drawn across it, larger, not stretched", table.concat(hub.banner._coords, " "))

	-- a page first opened at the bigger size is laid out to it as well
	A:slash("/dw news")
	local news = ListsOn(A, "news")[1]
	check(news and Near(news:GetHeight(), Hub.PAGE_HEIGHT + 220 - 30) and Near(news:GetWidth(), Hub.PAGE_WIDTH + 300), "News, opened now, fills the page", news and (news:GetWidth() .. " x " .. news:GetHeight()))
	A:slash("/dw home")
	local columns = ListsOn(A, "home")
	check(#columns == 3 and Near(columns[1]:GetWidth(), math.floor((pageW - 16) / 3)) and Near(columns[1]:GetHeight(), pageH - 106 - 40), "Home's three columns share the width", #columns > 0 and (columns[1]:GetWidth() .. " x " .. columns[1]:GetHeight()) or "none")
	for _, key in ipairs({ "board", "plan", "crafters", "coverage", "muster", "chat", "watch", "events" }) do
		A:slash("/dw " .. key)
		check(A.ns.Hub.Current() == (key == "crafters" and "artisans" or key), key .. " opens at the bigger size")
	end
	check(#A.errors == 0, "no page raised an error at the bigger size", A.errors[1])

	-- never smaller than the first size
	A:resize(hub, 400, 300)
	check(Near(hub:GetWidth(), W0) and Near(hub:GetHeight(), H0), "the grip stops at the first size")

	-- zoom : Ctrl and the mouse wheel on the grip, a step at a time
	A.ctrl = true
	A:wheel(hub.dwGrip, 1)
	A.ctrl = false
	check(Near(A.ns.Store.Setting("scale"), 1.05) and Near(hub:GetScale(), 1.05), "Ctrl and the wheel zoom in", tostring(A.ns.Store.Setting("scale")))
	A:wheel(hub.dwGrip, 1)
	check(Near(A.ns.Store.Setting("scale"), 1.05), "the wheel alone does nothing there")
	A:slash("/dw look")
	check(A:button("105%  v") ~= nil, "the Look page shows the zoom chosen with the wheel")

	-- a small screen (1024 x 768, as at 4:3), and a zoom the screen has no room for
	A:screen(1024, 768)
	A:click("105%  v")
	A:click("150%")
	check(Near(A.ns.Store.Setting("scale"), 1.5), "150% chosen")
	local fit = math.min(1024 / W0, 768 / H0)
	check(Near(hub:GetScale(), fit) and Hub.fitted ~= nil, "shown only as large as the screen allows", tostring(hub:GetScale()))
	check(A:sees("Shown at " .. math.floor(fit * 100 + 0.5) .. "%"), "and the Look page says so")
	-- a window made big on a big screen is made smaller before the zoom gives way
	A:click("150%  v")
	A:click("100%")
	A:screen(1920, 1080)
	A:resize(hub, 1800, 1000)
	check(Near(hub:GetWidth(), 1800) and Near(hub:GetHeight(), 1000), "on a big screen the window may be big")
	A:screen(1280, 720)
	check(Near(hub:GetScale(), 1) and Near(hub:GetWidth(), 1280) and Near(hub:GetHeight(), 720), "a smaller screen : the window is made to fit, the zoom stays", hub:GetWidth() .. " x " .. hub:GetHeight() .. " at " .. hub:GetScale())
	check(Near(hub._bounds[3], 1280) and Near(hub._bounds[4], 720), "and the grip stops at the screen's edges")
	A:screen(1600, 900)

	-- the text size : every text at once
	local footer = hub.footer
	local _, before = footer:GetFont()
	A:slash("/dw text largest")
	local _, after = footer:GetFont()
	check(after == before + 2, "Largest : two points more, without a reload", before .. " -> " .. after)
	check(A:button("Largest  v") ~= nil, "the Look page shows it")
	A:slash("/dw activity")
	local heading
	for _, widget in ipairs(A.widgets) do
		if widget._kind == "FontString" and widget._text == "GUILDMATES ONLINE, BY DAY AND HOUR (YOUR CLOCK)" then heading = widget end
	end
	-- a heading is 11 on dark stone, the default since 0.20.1 (13, the game's title letters, on parchment)
	check(heading and select(2, heading:GetFont()) == 13, "a page first opened afterwards has the larger letters too", heading and select(2, heading:GetFont()))
	A:slash("/dw look")
	local box = A:box("banner-name")
	check(select(2, box:GetFont()) == 14, "boxes to type in follow too")
	A:click("Largest  v")
	A:click("Smaller")
	check(select(2, footer:GetFont()) == before - 1, "and smaller")
	A:slash("/dw text normal")
	check(select(2, footer:GetFont()) == before, "and back")

	-- kept across a reload ; Reset Window puts it all back
	A:resize(hub, W0 + 100, H0 + 50)
	A:reload()
	sim.advance(30)
	A:slash("/dw")
	hub = A.env.DawnwatchHub
	check(Near(hub:GetWidth(), W0 + 100) and Near(hub:GetHeight(), H0 + 50), "the size is there after a reload", hub:GetWidth() .. " x " .. hub:GetHeight())
	A:slash("/dw look")
	A:click("Reset Window")
	check(Near(hub:GetWidth(), W0) and Near(hub:GetHeight(), H0) and Near(hub:GetScale(), 1) and A.ns.Store.db.hub.w == nil, "Reset Window : first size, 100%")
	check(#A.errors == 0 and #B.errors == 0, "none of it raised an error", A.errors[1])
end)
