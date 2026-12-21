-- Pictures for 0.43.0 : the Speedruns page, fastest to 40 with four guildmates' shared times (invented) and the
-- player's own line, then Levelling now.
local J = folk[10]
local now = J.ns.Now()
local part = J.ns.Store.GuildPart("speedruns")
part.runs = part.runs or {}
local made = {
	["Brann Oakheart"] = { 44, 3600 * 70, { [1] = 0, [10] = 3600 * 3, [20] = 3600 * 14, [30] = 3600 * 31, [40] = 3600 * 55 } },
	["Mira Vale"] = { 39, 3600 * 60, { [12] = 3600 * 5, [20] = 3600 * 12, [30] = 3600 * 30 } },
	["Edda Stone"] = { 46, 3600 * 80, { [1] = 0, [10] = 3600 * 2.6, [20] = 3600 * 12.5, [30] = 3600 * 28, [40] = 3600 * 49 } },
	["Garth Rowan"] = { 43, 3600 * 66, { [33] = 3600 * 37, [40] = 3600 * 58 } },
}
for name, run in pairs(made) do part.runs[name] = { level = run[1], total = run[2], splits = run[3], born = run[3][1] and now - 86400 * 20 or nil, at = now } end
J.ns.Speedrun.Ready()
J.ns.Hub.Open("speedruns")
sim.advance(1)
for _, widget in ipairs(J.widgets) do
	if rawget(widget, "dwValue") == "to60" and widget.Set then widget:Set("to40") end
end
J.ns.Hub.Refresh("speedruns")
sim.advance(1)
shot("speedruns", J, "DawnwatchHub")
J.ns.Hub.Close()
