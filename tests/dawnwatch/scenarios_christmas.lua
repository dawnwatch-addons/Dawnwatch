-- Scenarios for the Christmas look (0.21.0, UI\Christmas.lua). Joined to scenarios.lua by run.py, so `scenario`,
-- `Guild` and `GUILD` are that file's. A client's calendar is put on a day with client.today (mock_zzchristmas.lua);
-- the mock's own day is 15 January, out of season.

local ART = { "swag", "side", "bow", "baubles", "bulb", "glow", "holly", "hat", "gifts", "flake", "star" }

-- Every visible texture of the look, by its file's short name : { swag = { texture, ... }, ... }. What falls is
-- listed as `snow` too : the flakes and stars on the snow's own frame (the side strands' small lights use the
-- flake's picture, on the garland's frame). The snow's frame comes second.
local function Drawn(client, sim)
	local out, snowFrame = {}, nil
	for _, widget in ipairs(client.widgets) do
		local file = rawget(widget, "_texture")
		if type(file) == "string" and file:find("Media\\xmas_star", 1, true) then snowFrame = widget._parent end
	end
	for _, widget in ipairs(client.widgets) do
		local file = rawget(widget, "_texture")
		local name = type(file) == "string" and file:match("Media\\xmas_(%a+)$")
		if name and sim.visible(widget) then
			out[name] = out[name] or {}
			table.insert(out[name], widget)
			if widget._parent == snowFrame then
				out.snow = out.snow or {}
				table.insert(out.snow, widget)
			end
		end
	end
	return out, snowFrame
end

-- The New Year's pictures that show : { swag = 5, hat = 1, ... }.
local function NewYear(client, sim)
	local out = {}
	for _, widget in ipairs(client.widgets) do
		local file = rawget(widget, "_texture")
		local name = type(file) == "string" and file:match("Media\\newyear_(%a+)$")
		if name and sim.visible(widget) then out[name] = (out[name] or 0) + 1 end
	end
	return out
end

local function Open(client, sim, day)
	client.today = day and { month = day[1], day = day[2] } or nil
	client.ns.Christmas.Refresh()
	client:slash("/dw home")
	sim.advance(3)
end

scenario("christmas: in December the hub wears it, and it moves only while the window is open", function(sim, check)
	local A = Guild(sim, 1)
	Open(A, sim, { 12, 2 })
	local X, hub = A.ns.Christmas, A.env.DawnwatchHub
	check(X.On() and X.Snowing() and A.ns.Store.Setting("christmas") == "snow", "on in December, with falling snow, as installed")
	local flakes, falling, lights, glowing, swags = X.Counts()
	check(flakes == 204 and falling == 204, "the snow falls round the open window", flakes .. " made, " .. falling .. " falling")
	check(lights > 10 and glowing == lights, "every light glows", glowing .. " of " .. lights)
	check(swags >= 3 and swags % 2 == 1, "the garland hangs in an odd number of swags, so that one dips under the title", swags)
	local drawn = Drawn(A, sim)
	for _, name in ipairs(ART) do
		check(drawn[name] ~= nil, "it draws its " .. name .. ", a picture of Dawnwatch's own")
	end
	check(#drawn.gifts == 2 and #drawn.side == 2 and #drawn.holly == 2 and #drawn.hat == 1, "gifts at both bottom corners, a strand down each side, one hat")

	-- the hat sits on the crest, the garland over the window's edge, under the title and the close button
	local hat = drawn.hat[1]
	local deco = hat:GetParent()
	local crest, cap = sim.rect(hub.PortraitContainer.portrait), sim.rect(hat)
	local middle = (crest[1] + crest[3]) / 2
	check(cap[1] < middle and cap[3] > middle and cap[2] < crest[4] and cap[4] > crest[4], "the hat sits on the top of the crest")
	-- 0.39.1 (the user: "the logo with the santa hat is still out of place") : in Crimson Hall, the default, too, the
	-- crest it sits on is in the corner, where it shows
	check(rawget(hub, "dwHallStandards") ~= nil and sim.visible(hub.PortraitContainer.portrait),
		"0.39.1: in Crimson Hall the hat sits on the crest in the corner, and the crest shows")
	check(deco:GetFrameLevel() > hub.NineSlice:GetFrameLevel() and deco:GetFrameLevel() > hub.PortraitContainer:GetFrameLevel(),
		"the garland and the hat lie over the window's edge and the portrait")
	check(hub.dwClose:GetFrameLevel() > deco:GetFrameLevel() and hub.TitleContainer:GetFrameLevel() > deco:GetFrameLevel(),
		"the close button and the title stay above it")
	local _, snowFrame = Drawn(A, sim)
	check(snowFrame:GetFrameLevel() < hub.NineSlice:GetFrameLevel(), "the snow falls behind the window's edge")

	-- nothing of it takes the mouse : the close button and the window's title bar work under the garland
	check(not rawget(deco, "_mouse") and not rawget(snowFrame, "_mouse"), "no frame of it takes the mouse")
	local close = sim.rect(hub.dwClose)
	check(A:at((close[1] + close[3]) / 2, (close[2] + close[4]) / 2) == hub.dwClose, "the close button takes the mouse under the garland")
	local window = sim.rect(hub)
	check(A:at((window[1] + window[3]) / 2, window[4] - 12) == hub, "the title bar under the garland still drags the window")

	-- the garland runs between the portrait and the close button, end to end, its middle under the title's
	local left, right, total = math.huge, -math.huge, 0
	for _, swag in ipairs(drawn.swag) do
		local rect = sim.rect(swag)
		left, right, total = math.min(left, rect[1]), math.max(right, rect[3]), total + (rect[3] - rect[1])
	end
	check(left >= window[1] + 58 and right <= close[1] and math.abs(total - (right - left)) < 0.5,
		"the garland runs end to end from the portrait to the close button", (left - window[1]) .. " to " .. (right - window[1]))
	local title = (window[1] + 58 + window[3] - 24) / 2
	check(math.abs((left + right) / 2 - title) < 1, "its middle is under the title's middle")

	-- every light pulses slowly and never goes out : nothing flashes
	local slow, bounced = true, 0
	for _, group in ipairs(A.animationGroups) do
		if group._looping == "BOUNCE" then
			bounced = bounced + 1
			local fade = group._animations[1]
			if not (fade._duration >= 1.3 and fade._from >= 0.2 and fade._to <= 1 and fade._smoothing == "IN_OUT") then slow = false end
		end
	end
	check(bounced > 0 and slow, "each light brightens and softens over 1.3 seconds or more, and never goes out")

	-- closed : nothing moves ; open again : all of it
	A.ns.Hub.Close()
	local _, falling2, _, glowing2 = X.Counts()
	check(falling2 == 0 and glowing2 == 0, "with the window closed nothing moves", falling2 .. " falling, " .. glowing2 .. " glowing")
	A:slash("/dw home")
	sim.advance(3)
	local _, falling3, lights3, glowing3 = X.Counts()
	check(falling3 == 204 and glowing3 == lights3, "opened again, it all moves again")

	-- a flake's fall ends and a new one starts where the snow falls : round the window, never on it
	sim.loop(A)
	sim.loop(A)
	local width, height, inside, seen = hub:GetWidth(), hub:GetHeight(), 0, 0
	for _, flake in ipairs(Drawn(A, sim).snow or {}) do
		seen = seen + 1
		local spec = flake._points.CENTER
		local x, y = spec[2], spec[3]
		if spec[1] ~= hub or (x > 0 and x < width and y < 8 and y > -height + 2) then inside = inside + 1 end
	end
	check(seen == 204 and inside == 0, "every flake starts its new fall outside the window", inside .. " of " .. seen .. " start on it")
end)

scenario("christmas: from 1 December to 6 January only, and /dw christmas now shows it for a session", function(sim, check)
	local A = Guild(sim, 1)
	A:slash("/dw home")
	local X = A.ns.Christmas
	check(not X.InSeason() and X.Counts() == 0 and next((Drawn(A, sim))) == nil, "on 15 January nothing of it is made")
	check(X.Describe():find("waits for 1 December", 1, true) ~= nil, "it says when it comes")
	for _, day in ipairs({ { 11, 30, false }, { 12, 1, true }, { 12, 25, true }, { 12, 26, true }, { 12, 27, true }, { 12, 31, true }, { 1, 1, true }, { 1, 6, true }, { 1, 7, false }, { 7, 14, false } }) do
		Open(A, sim, day)
		local newyear = day[1] == 1 or day[2] >= 27
		local shown = Drawn(A, sim).hat ~= nil or NewYear(A, sim).hat ~= nil
		check(not shown or (NewYear(A, sim).hat ~= nil) == newyear, day[1] .. "/" .. day[2] .. " wears the hat of its own look")
		check(X.InSeason() == day[3] and shown == day[3], day[1] .. "/" .. day[2] .. (day[3] and " has it" or " has none of it"))
	end
	-- out of season, on asking
	Open(A, sim, { 7, 14 })
	A:slash("/dw christmas now")
	sim.advance(3)
	local _, falling = X.Counts()
	check(X.On() and falling > 0 and Drawn(A, sim).hat ~= nil, "/dw christmas now shows it in July")
	check(A:said("The Christmas look shows until you log out"), "and says for how long")
	A:reload()
	A:slash("/dw home")
	check(not A.ns.Christmas.On() and next((Drawn(A, sim))) == nil, "after a reload it waits for December again")
	A:slash("/dw christmas")
	A:slash("/dw christmas")
	check(A:said("It shows from 1 December to 6 January"), "turned on out of season, it says when it shows")
end)

scenario("christmas: the switch on the Look page and /dw christmas, kept across a reload", function(sim, check)
	local A = Guild(sim, 1)
	A.today = { month = 12, day = 2 }
	A:slash("/dw look")
	sim.advance(3)
	local X = A.ns.Christmas
	check(A:sees("Christmas look") and A:button("Snow and Santa's sleigh  v") ~= nil, "the Look page has the switch, snow and sleigh as installed")
	check(A:hover(A:button("Snow and Santa's sleigh  v")) ~= nil, "it says what it is when pointed at")
	local S = A.ns.Sleigh
	check(S.State().pending and not S.State().flying, "the sleigh waits for its first crossing")
	A:click("Snow and Santa's sleigh  v")
	A:click("Nothing falling or flying")
	sim.advance(3)
	local _, falling, lights, glowing = X.Counts()
	check(A.ns.Store.Setting("christmas") == "still" and falling == 0 and Drawn(A, sim).snow == nil, "nothing falling or flying: no flake falls or shows")
	check(Drawn(A, sim).hat ~= nil and lights > 0 and glowing == lights, "and the garland, its lights and the hat stay")
	sim.frames(40, 0.5)
	check(S.State().flown == 0 and not S.State().pending, "and no sleigh crosses")
	A:click("Nothing falling or flying  v")
	A:click("Santa's sleigh only")
	sim.advance(3)
	check(X.Flying() and not X.Snowing() and Drawn(A, sim).snow == nil and S.State().pending, "the sleigh only: no snow, the sleigh comes")
	sim.frames(31, 0.5)
	check(S.State().flown >= 1, "and within 30 seconds it crosses", S.State().flown)
	A:click("Santa's sleigh only  v")
	A:click("Falling snow only")
	sim.advance(3)
	local flown = S.State().flown
	check(X.Snowing() and not X.Flying() and Drawn(A, sim).snow ~= nil and not S.State().flying, "snow only: the snow falls, the sleigh lands at once")
	sim.frames(40, 0.5)
	check(S.State().flown == flown, "and comes no more")
	A:click("Falling snow only  v")
	A:click("Off")
	sim.advance(3)
	local _, falling2, _, glowing2 = X.Counts()
	check(next((Drawn(A, sim))) == nil and falling2 == 0 and glowing2 == 0, "off: none of it shows or moves")
	A:reload()
	A:slash("/dw home")
	sim.advance(3)
	X = A.ns.Christmas
	check(A.ns.Store.Setting("christmas") == "off" and next((Drawn(A, sim))) == nil, "still off after a reload")
	A:slash("/dw christmas")
	sim.advance(3)
	check(X.Chosen() == "snow" and Drawn(A, sim).snow ~= nil and A:said("The Christmas look is on, with falling snow and Santa's sleigh."),
		"/dw christmas turns it on again, with snow and the sleigh")
	A:slash("/dw christmas snow")
	check(X.Chosen() == "sleigh" and Drawn(A, sim).snow == nil and Drawn(A, sim).hat ~= nil and X.Flying(), "/dw christmas snow stops the snow and keeps the sleigh")
	A:slash("/dw christmas sleigh")
	check(X.Chosen() == "still" and not X.Flying(), "/dw christmas sleigh stops the sleigh")
	A:slash("/dw christmas snow")
	check(X.Chosen() == "flakes" and Drawn(A, sim).snow ~= nil and not X.Flying(), "the snow again, still without the sleigh")
	A:slash("/dw christmas sleigh")
	check(X.Chosen() == "snow" and X.Flying() and X.Snowing(), "and the sleigh again: everything")
	A:slash("/dw xmas off")
	check(X.Chosen() == "off" and next((Drawn(A, sim))) == nil, "/dw xmas off")
	local before = #A.chat
	A:slash("/dw christmas tinsel")
	check(X.Chosen() == "off" and #A.chat > before and A:said("/dw christmas  on, off, snow"), "a word it does not know changes nothing and says the words")
	A:slash("/dw diag")
	check(A:said("Christmas look: off (chosen on the Look page)"), "the self-check says what it does")
	A:slash("/dw christmas on")
	sim.advance(3)
	A:slash("/dw diag")
	check(A:said("Christmas look: on, with falling snow and Santa's sleigh; 204 of 204 flakes falling"), "and, on, what moves")
	check(A:said("the sleigh: ") and A:said("the game's reindeer and Great-father Winter are there"), "and how the sleigh stands")
	for _, old in ipairs({ "tinsel", "plain", "SNOW" }) do
		A.ns.Store.Set("christmas", old)
		check(X.Chosen() == "snow", "a saved value it does not know reads as snow and sleigh: " .. tostring(old))
	end
end)

scenario("christmas: the garland follows the window's width", function(sim, check)
	local A = Guild(sim, 1)
	Open(A, sim, { 12, 2 })
	local X, hub = A.ns.Christmas, A.env.DawnwatchHub
	local _, _, lights, _, swags = X.Counts()
	A:resize(hub, hub:GetWidth() + 520, hub:GetHeight() + 100)
	sim.advance(3)
	local _, _, lights2, glowing2, swags2 = X.Counts()
	check(swags2 > swags and swags2 % 2 == 1, "a wider window has more swags, still an odd number", swags .. " then " .. swags2)
	check(lights2 > lights and glowing2 == lights2, "and more lights, all glowing", glowing2 .. " of " .. lights2)
	local window, close = sim.rect(hub), sim.rect(hub.dwClose)
	local left, right, total = math.huge, -math.huge, 0
	for _, swag in ipairs(Drawn(A, sim).swag) do
		local rect = sim.rect(swag)
		left, right, total = math.min(left, rect[1]), math.max(right, rect[3]), total + (rect[3] - rect[1])
	end
	check(left >= window[1] + 58 and right <= close[1] and math.abs(total - (right - left)) < 0.5, "end to end from the portrait to the close button")
	local gift = sim.rect(Drawn(A, sim).gifts[1])
	check(math.abs(gift[2] - window[2]) < 0.5, "the gifts stay on the window's bottom line")
	A:resize(hub, A.ns.Hub.MIN_WIDTH, A.ns.Hub.MIN_HEIGHT)
	sim.advance(3)
	local _, _, lights3, glowing3, swags3 = X.Counts()
	check(swags3 == swags and lights3 == lights and glowing3 == lights, "narrowed again: the extra swags and lights are put away and stop",
		swags3 .. " swags, " .. glowing3 .. " of " .. lights3)
end)

scenario("christmas: a window made of plain parts wears it without a hat", function(sim, check)
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.noTemplates = true
	Open(C, sim, { 12, 24 })
	local drawn = Drawn(C, sim)
	check(C.env.DawnwatchHub.dwNative == false and drawn.swag ~= nil and drawn.hat == nil, "the garland and the rest, and no hat where there is no portrait")
	local _, falling = C.ns.Christmas.Counts()
	check(falling == 204, "the snow falls")
end)

-- Santa's sleigh (0.22.0, UI\Sleigh.lua) -----------------------------------------------------------------------

-- Runs the clock a frame at a time until the sleigh starts a crossing (or `limit` seconds pass) : the time it started.
local function NextCrossing(sim, S, limit)
	local flown, waited = S.State().flown, 0
	while S.State().flown == flown and waited < limit do
		sim.frames(0.1, 0.1)
		waited = waited + 0.1
	end
	if S.State().flown > flown then return sim.uptime end
end

-- The sleigh's place now : the scenes' middle, from the window's top-left corner.
local function Spot(S)
	local point = S.State().group._points.CENTER
	return point and point[2], point and point[3], point and point[1]
end

scenario("christmas: Santa's sleigh flies by every 10 to 30 seconds while the window is open", function(sim, check)
	local A = Guild(sim, 1)
	local opened = sim.uptime
	Open(A, sim, { 12, 2 })
	local X, S, hub = A.ns.Christmas, A.ns.Sleigh, A.env.DawnwatchHub
	local state = S.State()
	check(X.Flying() and state.made and state.pending and not state.flying, "with the look on, the sleigh waits for its first crossing")
	check(state.driver._display == 13369 and state.driver._scale == 1.5, "Great-father Winter is the game's own model, display 13369, half as big again")
	local deer = 0
	for _, actor in ipairs(state.deer) do
		if actor._display == 15903 and actor._scale == 1 then deer = deer + 1 end
	end
	check(#state.deer == 4 and deer == 4, "four of the game's reindeer pull it, display 15903")
	check(state.sleigh._texture:find("xmas_sleigh", 1, true) ~= nil and #state.reins == 2, "the sleigh and its reins are Dawnwatch's own pictures")
	check(state.behind._camera and state.behind._camera[1] == state.front._camera[1] and state.behind._fov == state.front._fov,
		"both scenes have the same camera")
	check(math.abs(state.behind:GetWidth() - state.behind:GetHeight()) < 0.01, "a square scene : a yard measures the same across and up")
	local _, snowFrame = Drawn(A, sim)
	local edge, deco = hub.NineSlice:GetFrameLevel(), Drawn(A, sim).swag[1]:GetParent()
	check(state.behind:GetFrameLevel() > edge and state.art:GetFrameLevel() > state.behind:GetFrameLevel()
		and state.front:GetFrameLevel() > state.art:GetFrameLevel() and deco:GetFrameLevel() > state.front:GetFrameLevel(),
		"over the window's edge, under the garland : Great-father Winter, the sleigh, the reindeer")
	check(snowFrame:GetFrameLevel() < edge, "and the snow still under the edge")

	-- the first crossing, between 10 and 30 seconds after the window opened
	-- Open() advances the simulator three seconds after opening; measure from the actual open.
	local first = NextCrossing(sim, S, 40)
	check(first and first - opened >= 9.9 and first - opened <= 30.1, "the first crossing starts 10 to 30 seconds after opening", first and (first - opened))
	state = S.State()
	check(state.flying and state.group:IsVisible() and state.group._scripts.OnUpdate ~= nil, "it shows, and moves each frame")
	for _, actor in ipairs(state.deer) do
		check(actor._animation == 5, "a reindeer runs")
	end
	check(state.driver._animation == 67, "Great-father Winter waves")
	local x, y, anchor = Spot(S)
	local width = hub:GetWidth()
	local rightward = state.rightward
	check(anchor == hub and ((rightward and x < -100) or (not rightward and x > width + 100)), "it comes in from outside the window", x)
	local sign = rightward and 1 or -1
	check(state.deer[1]._yaw == sign * math.pi / 2 and state.deer[3]._position[2] * sign > state.deer[1]._position[2] * sign
		and state.driver._position[2] * sign < state.deer[1]._position[2] * sign, "the reindeer face the way it flies, the lead pair ahead, the sleigh behind")
	-- where the game draws Great-father Winter (an actor's place times its scale, 16 window units a yard, the camera's
	-- eye 1.2 yards up) : over the seat in the sleigh's picture (29 to 49 of its 96 across, flying right), his feet
	-- hidden under its rim (31 of its 48 up)
	local seat = state.sleigh._points.BOTTOMLEFT
	local wide, from = state.sleigh:GetWidth(), seat and seat[2] or 0
	local seatFrom, seatTo = from + (rightward and 29 or 47) / 96 * wide, from + (rightward and 49 or 67) / 96 * wide
	local across = state.driver._position[2] * state.driver._scale * 16
	local feet = (state.driver._position[3] * state.driver._scale - 1.2) * 16
	check(seat and across >= seatFrom and across <= seatTo, "Great-father Winter is drawn over his seat in the sleigh",
		string.format("%.1f, the seat %.1f to %.1f", across, seatFrom, seatTo))
	check(seat and feet > seat[3] and feet < seat[3] + 31, "his feet hidden in the sleigh, under its rim", string.format("%.1f", feet))
	local coords = state.sleigh._coords
	check(coords and ((rightward and coords[1] < coords[2]) or (not rightward and coords[1] > coords[2])), "the sleigh's picture faces the same way")

	-- across, above the window, then gone
	local lowest, steps, onward = math.huge, 0, true
	local last = x
	while S.State().flying and steps < 200 do
		sim.frames(0.1, 0.1)
		steps = steps + 1
		if S.State().flying then
			local nx, ny = Spot(S)
			lowest = math.min(lowest, ny - 32)
			if (nx - last) * sign <= 0 then onward = false end
			last = nx
		end
	end
	check(not S.State().flying and not state.group:IsShown() and state.group._scripts.OnUpdate == nil, "it lands after crossing : hidden, nothing runs each frame")
	check(steps >= 70 and steps <= 80, "a crossing takes about 7.5 seconds", steps / 10)
	check(onward and (rightward and last > width + 100 or not rightward and last < -100), "it keeps going one way, out past the other side")
	check(lowest >= 4, "its lowest part stays above the window's top", lowest)
	check(state.driver._played >= 2, "Great-father Winter waves again as he passes the middle")

	-- then the other way, and every 10 to 30 seconds from one start to the next
	local starts, ways, turned = { first }, { rightward }, true
	for _ = 1, 4 do
		starts[#starts + 1] = NextCrossing(sim, S, 40)
		local now = S.State()
		ways[#ways + 1] = now.rightward
		local c = now.sleigh._coords
		if not (c and ((now.rightward and c[1] < c[2]) or (not now.rightward and c[1] > c[2]))) then turned = false end
	end
	local even, gaps = true, {}
	for index = 2, #starts do
		local gap = starts[index] and starts[index - 1] and starts[index] - starts[index - 1]
		gaps[#gaps + 1] = gap and string.format("%.1f", gap) or "none"
		if not gap or gap < 9.9 or gap > 30.2 then even = false end
	end
	check(even, "each crossing starts 10 to 30 seconds after the one before", table.concat(gaps, ", "))
	local alternate = true
	for index = 2, #ways do
		if ways[index] == ways[index - 1] then alternate = false end
	end
	check(alternate, "each crossing goes the other way from the one before")
	check(turned, "and the sleigh's picture faces the way it flies, both ways")

	-- nothing of it takes the mouse : the frame under it is the window's, or nothing
	local taken = {}
	for _, frame in ipairs({ state.group, state.behind, state.art, state.front }) do
		if rawget(frame, "_mouse") then taken[#taken + 1] = frame end
	end
	check(#taken == 0, "no frame of the sleigh takes the mouse")

	-- closed in the middle of a crossing : it lands at once and comes no more until the window opens
	if not S.State().flying then NextCrossing(sim, S, 40) end
	sim.frames(2, 0.1)
	A.ns.Hub.Close()
	local flown = S.State().flown
	check(not S.State().flying and not S.State().pending and not state.group:IsShown(), "closing the window lands it at once")
	sim.frames(70, 0.5)
	check(S.State().flown == flown, "and no crossing while it is closed")
	A:slash("/dw home")
	check(S.State().pending, "opened again, the next is on its way")
	check(NextCrossing(sim, S, 31) ~= nil, "and crosses within 30 seconds")
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("christmas: the sleigh waits for the game's models, and flies lower where the screen ends", function(sim, check)
	local A = Guild(sim, 1)
	A.slowModels = true
	Open(A, sim, { 12, 2 })
	local S = A.ns.Sleigh
	sim.frames(31, 0.5)
	check(S.State().flown == 0 and S.State().missed >= 1 and not S.State().group:IsShown(), "models not loaded yet : no empty sleigh crosses")
	A:slash("/dw diag")
	check(A:said("waiting for the game's reindeer (15903) and Great-father Winter (13369)"), "the self-check says what it waits for")
	sim.loadModels(A)
	check(NextCrossing(sim, S, 31) ~= nil, "loaded, it crosses at its next turn")

	-- a client without the reindeer : never a crossing, never an error
	local B = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	B.models = { [15903] = false }
	Open(B, sim, { 12, 20 })
	sim.frames(65, 0.5)
	check(B.ns.Sleigh.State().flown == 0 and B.ns.Sleigh.State().missed >= 2 and #B.errors == 0, "without the game's reindeer it stays home, quietly")

	-- little room above the window (it sits near the top of the screen) : the whole team stays on the screen
	sim.frames(20, 0.5)
	A.screenTop = 760
	local flew, highest = false, -math.huge
	if NextCrossing(sim, S, 40) then
		flew = true
		while S.State().flying do
			local _, y = Spot(S)
			highest = math.max(highest, y + 46)
			sim.frames(0.1, 0.1)
		end
	end
	check(flew and highest <= 60.5, "with 60 units above the window, the team's top stays within them", highest)
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("christmas: /dw christmas fly sends the sleigh across now", function(sim, check)
	local A = Guild(sim, 1)
	A.today = { month = 12, day = 24 }
	A.ns.Store.Set("christmas", "flakes")
	A.ns.Christmas.Refresh()
	local S = A.ns.Sleigh
	A:slash("/dw christmas fly")
	check(A.ns.Christmas.Chosen() == "snow" and A.env.DawnwatchHub:IsShown(), "with the sleigh left out, it is put back and the window opens")
	check(S.State().flying and A:said("Here comes Santa's sleigh."), "and the sleigh is crossing at once")
	A:slash("/dw christmas fly")
	check(A:said("Santa's sleigh is crossing now."), "asked again while it crosses, it says so")
	sim.frames(8, 0.1)
	check(not S.State().flying and S.State().pending, "it lands, and the next is on its way")
	A.today = { month = 7, day = 14 }
	A.ns.Christmas.Refresh()
	A:slash("/dw christmas fly")
	check(not S.State().flying and A:said("The Christmas look shows from 1 December to 6 January"), "out of season it says when")
	-- a window of plain parts : the sleigh flies all the same
	local C = sim.client("Mira Vale", { guild = GUILD })
	sim.advance(30)
	C.noTemplates = true
	Open(C, sim, { 12, 24 })
	C:slash("/dw christmas fly")
	sim.frames(8, 0.1)
	check(C.ns.Sleigh.State().flown == 1 and #C.errors == 0, "a window of plain parts has its sleigh too", table.concat(C.errors, " | "))
end)

-- The New Year look (UI\Christmas.lua, UI\Fireworks.lua) ---------------------------------------------------------

local SWAPPED = { "swag", "side", "baubles", "holly", "hat", "gifts", "flake", "star" }

scenario("newyear: from 27 December the same window is dressed for the New Year, without a reload", function(sim, check)
	local A = Guild(sim, 1)
	Open(A, sim, { 12, 26 })
	local X = A.ns.Christmas
	check(X.Theme() == "christmas" and Drawn(A, sim).hat ~= nil and next(NewYear(A, sim)) == nil, "26 December is still Christmas")
	local _, _, _, _, swags = X.Counts()
	A.ns.Hub.Close()
	A.today = { month = 12, day = 27 }
	A:slash("/dw home")
	sim.advance(3)
	check(X.Theme() == "newyear", "opened on the 27th it is the New Year's")
	local new, old = NewYear(A, sim), Drawn(A, sim)
	for _, name in ipairs(SWAPPED) do check(new[name] ~= nil, "its " .. name .. " is the New Year's") end
	check(old.hat == nil and old.gifts == nil and old.swag == nil and old.side == nil and old.star == nil, "nothing of Christmas is left on it")
	check(new.swag == swags and new.hat == 1 and new.gifts == 2 and old.bow ~= nil and old.bulb ~= nil, "in the same places, with the same bows and lights")
	local flakes, falling, lights, glowing = X.Counts()
	check(flakes == 204 and falling == 204 and glowing == lights, "the confetti falls and the lights glow")
	local tints = {}
	for _, widget in ipairs(A.widgets) do
		if rawget(widget, "_texture") and tostring(widget._texture):find("newyear_flake", 1, true) then
			local c = widget._SetVertexColor
			tints[c[1] .. "/" .. c[2] .. "/" .. c[3]] = true
		end
	end
	local colours = 0
	for _ in pairs(tints) do colours = colours + 1 end
	check(colours == 5, "the confetti has five colours", colours)
	sim.frames(35, 0.5)
	check(A.ns.Sleigh.State().flown == 0 and not A.ns.Sleigh.State().pending, "Santa stays home")
	-- a session that lasts into the next December
	A.ns.Hub.Close()
	A.today = { month = 12, day = 1 }
	A:slash("/dw home")
	check(Drawn(A, sim).hat ~= nil and next(NewYear(A, sim)) == nil and not A.ns.Fireworks.State().pending, "and back to Christmas on 1 December")
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("newyear: the game's own fireworks go up behind the window, a few at a time", function(sim, check)
	local A = Guild(sim, 1)
	Open(A, sim, { 12, 31 })
	local F, hub = A.ns.Fireworks, A.env.DawnwatchHub
	local known = {}
	for _, shell in ipairs(F.SHELLS) do known[shell[1]] = true end
	for _, file in ipairs({ 166165, 166166, 166167, 166168, 166169, 166170 }) do check(known[file], "one of the game's own fireworks: " .. file) end
	local width, height = hub:GetWidth(), hub:GetHeight()
	local seen, starts, models, bad, most, bursts, long = {}, {}, {}, {}, 0, {}, 0
	for _ = 1, 1200 do
		sim.frames(0.1, 0.1)
		local up = 0
		for index, pad in ipairs(F.State().pads) do
			if pad.up then
				up = up + 1
				if seen[index] ~= pad.age and (not seen[index] or pad.age < seen[index]) then
					starts[#starts + 1] = sim.uptime
					models[pad.actor._file] = true
					local point = pad.frame._points.CENTER
					local x, y = point[2], point[3] + 14
					if x > 0 and x < width and y < 8 and y > -height then bad[#bad + 1] = x .. "," .. y end
					if not known[pad.actor._file] then bad[#bad + 1] = "model " .. tostring(pad.actor._file) end
					-- it starts short of the middle and goes forward to it (an actor facing +y goes right)
					if math.abs(pad.actor._position[2] + 2.78 * (pad.actor._yaw > 0 and 1 or -1)) > 0.01 then bad[#bad + 1] = "start" end
					if pad.scene:GetFrameLevel() >= hub:GetFrameLevel() or pad.frame:GetFrameLevel() >= pad.scene:GetFrameLevel() then bad[#bad + 1] = "level" end
					if rawget(pad.scene, "_mouse") or rawget(pad.frame, "_mouse") then bad[#bad + 1] = "mouse" end
				end
				seen[index] = pad.age
				long = math.max(long, pad.age)
			else
				if pad.frame:IsShown() or pad.frame._scripts.OnUpdate then bad[#bad + 1] = "left behind" end
				seen[index] = nil
			end
		end
		most = math.max(most, up)
	end
	check(#bad == 0, "each bursts outside the window, behind it, and takes no mouse", table.concat(bad, " | "))
	check(#starts >= 15, "in two minutes many go up", #starts)
	local close, rest = math.huge, 0
	for index = 2, #starts do
		close, rest = math.min(close, starts[index] - starts[index - 1]), math.max(rest, starts[index] - starts[index - 1])
	end
	check(close >= 1.45, "never two bursts together: at least a second and a half apart", close)
	check(rest >= 9.8 and rest <= 25.3, "with a rest of 10 to 25 seconds between volleys", rest)
	check(most >= 2 and most <= 4, "at most four in the air", most)
	check(long < 4.5, "each is put away before its model bursts a second time", long)
	local kinds = 0
	for _ in pairs(models) do kinds = kinds + 1 end
	check(kinds >= 4, "of many colours", kinds)

	-- closed in the middle of it
	A:slash("/dw newyear fire")
	sim.frames(1, 0.1)
	A.ns.Hub.Close()
	local up, fired = 0, F.State().fired
	for _, pad in ipairs(F.State().pads) do if pad.up or pad.frame:IsShown() then up = up + 1 end end
	check(up == 0 and not F.State().pending, "closing the window puts them all away")
	sim.frames(40, 0.5)
	check(F.State().fired == fired, "and none goes up while it is closed")
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("newyear: a client without the game's models sends up Dawnwatch's own bursts, and little room keeps them on the screen", function(sim, check)
	local A = Guild(sim, 1)
	A.models = {}
	for _, shell in ipairs(A.ns.Fireworks.SHELLS) do A.models[shell[1]] = false end
	A.screenTop = 760
	Open(A, sim, { 1, 1 })
	local F, hub = A.ns.Fireworks, A.env.DawnwatchHub
	local drawn, highest = false, -math.huge
	for _ = 1, 600 do
		sim.frames(0.1, 0.1)
		for _, pad in ipairs(F.State().pads) do
			if pad.up and pad.burst:IsShown() and pad.burst:GetAlpha() > 0.9 then drawn = true end
			if pad.up then highest = math.max(highest, pad.frame._points.CENTER[3] + 14) end
		end
	end
	check(drawn and F.State().alone == F.State().fired and F.State().fired > 3, "each burst is Dawnwatch's own, in full", F.State().alone .. " of " .. F.State().fired)
	check(highest <= 30.5, "with 60 units above the window none bursts off the screen", highest)
	A:slash("/dw diag")
	check(A:said("New Year look: on, with confetti and fireworks; 204 of 204 pieces of confetti falling") and A:said("without the game's own model"), "the self-check says so")
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)

scenario("newyear: it follows the choice made for Christmas, and has its own words", function(sim, check)
	local A = Guild(sim, 1)
	A.ns.Store.Set("christmas", "off")
	Open(A, sim, { 12, 31 })
	local X, F = A.ns.Christmas, A.ns.Fireworks
	sim.frames(35, 0.5)
	check(next(NewYear(A, sim)) == nil and F.State().fired == 0, "whoever turned Christmas off gets no New Year either")
	A:slash("/dw newyear")
	check(X.Chosen() == "snow" and A:said("The New Year look is on, with confetti and fireworks.") and NewYear(A, sim).hat == 1, "/dw newyear turns it on")
	A:slash("/dw newyear confetti")
	check(X.Chosen() == "sleigh" and NewYear(A, sim).flake == nil and F.State().pending, "fireworks without confetti")
	A:slash("/dw newyear fireworks")
	check(X.Chosen() == "still" and not F.State().pending, "neither")
	A:slash("/dw newyear fire")
	sim.advance(0.1)
	check(X.Chosen() == "sleigh" and F.State().fired == 1 and A:said("Happy New Year!"), "/dw newyear fire puts them back and sends some up")
	A:slash("/dw newyear sparkle")
	check(A:said("/dw newyear  on, off, confetti") and X.Chosen() == "sleigh", "a word it does not know changes nothing")
	A:slash("/dw look")
	check(A:sees("New Year look") and A:button("Fireworks only  v") ~= nil, "the Look page names it and its choices")
	A:click("Fireworks only  v")
	A:click("Confetti and fireworks")
	check(X.Chosen() == "snow", "and changes it")
	A.today = { month = 7, day = 14 }
	A:slash("/dw newyear fire")
	check(A:said("The New Year look shows from 27 December to 6 January"), "in July it says when it shows")
	A:slash("/dw newyear now")
	sim.advance(1)
	check(X.Theme() == "newyear" and NewYear(A, sim).hat == 1 and A:said("The New Year look shows until you log out"), "/dw newyear now shows it in July")
	A:slash("/dw christmas now")
	check(X.Theme() == "christmas" and Drawn(A, sim).hat ~= nil and NewYear(A, sim).hat == nil, "/dw christmas now the other")
	check(#A.errors == 0, "no error", table.concat(A.errors, " | "))
end)
