-- Pictures for 0.45.0 : the Consumables page for a few specs, and Uniforms with its model (the mock draws no model).
local J = folk[1]
J.ns.Hub.Close()
for _, spec in ipairs({ "fury-warrior", "combat-rogue", "frost-mage" }) do
	J.ns.Guide.Choose(spec)
	J:slash("/dw consumables")
	sim.advance(1)
	shot("consumables-" .. spec, J, "DawnwatchHub")
end
J:slash("/dw uniforms")
sim.advance(1)
shot("uniforms", J, "DawnwatchHub")
J.ns.Hub.Close()
