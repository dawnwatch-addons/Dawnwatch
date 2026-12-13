-- Pictures of the Crafters page's Show unlearned (0.30.0). Runs after preview.lua. The recipes are the game's own,
-- from Data\Recipes.lua ; the people are made up.

A:slash("/dw artisans")
sim.advance(1)
A:click("Show unlearned")
A:type("recipe-search", "thorium")
shot("recipes-search", A, "DawnwatchHub")
A:type("recipe-search", "")
for _, widget in ipairs(A.widgets) do
	local item = widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item")
	if item and item.kind == "prof" and item.prof == "Engineering" then
		widget:Click()
		break
	end
end
sim.layout(A)
shot("recipes-browse", A, "DawnwatchHub")
A:click("Every Recipe")
shot("recipes-every", A, "DawnwatchHub")
-- a recipe nobody has, on the plan
A:type("recipe-search", "thorium")
for _, widget in ipairs(A.widgets) do
	local item = widget._kind == "Button" and sim.visible(widget) and rawget(widget, "item")
	if item and item.kind == "recipe" and item.entry.unlearned then
		for _, button in ipairs(widget.buttons) do
			if sim.visible(button) and button:GetLabel() == "Add to Plan" then button:Click() end
		end
		break
	end
end
A:slash("/dw plan")
sim.advance(1)
shot("recipes-plan", A, "DawnwatchHub")
A:slash("/dw artisans")
A:click("Show unlearned") -- unticked : Engineering, nobody's, goes from the filter by itself
