extends OverlayPanel
## Recipe Book: every drink and dish, what it needs, how it is made, and
## unlocking new recipes with the café's savings.

const PREVIEW_SCALE := 0.42

var _message := ""


func _setup() -> void:
	title = "Recipe Book"
	add_tab("drink", "Drinks")
	add_tab("food", "Food")
	add_tab("family", "Family")
	RecipeDB.recipe_unlocked.connect(func(_id: String) -> void:
		if is_open():
			refresh()
	)


func _refresh() -> void:
	var unlocked := 0
	for id in RecipeDB.get_all_ids():
		if RecipeDB.is_unlocked(id):
			unlocked += 1
	subtitle = "%d of %d recipes on the menu  ·  New recipes bring new guests' favourites to the table" % [unlocked, RecipeDB.get_all_ids().size()]
	_subtitle_label.text = subtitle
	if not _message.is_empty():
		body.add_child(make_label(_message, &"PaperMuted", true))
		_message = ""
	if current_tab == "family":
		body.add_child(make_label("Mum and Dad's recipe book. Its pages open as Suzanne finds the courage to read them - they can't be bought.", &"PaperMuted", true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for id in RecipeDB.get_all_ids():
		var recipe := RecipeDB.get_recipe(id)
		var family: bool = recipe.get("family", false)
		if (current_tab == "family" and family) or (not family and recipe.get("category", "") == current_tab):
			grid.add_child(_make_card(recipe))


func _make_card(recipe: Dictionary) -> Control:
	var id: String = recipe.id
	var unlocked := RecipeDB.is_unlocked(id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard" if unlocked else &"PaperCardLocked"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	# A small drawing of the finished item.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(400, 300) * PREVIEW_SCALE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var preview := CupPreview.new()
	preview.size = Vector2(400, 300)
	preview.scale = Vector2.ONE * PREVIEW_SCALE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.show_recipe(recipe, 1.0, true)
	preview.sparkles = false
	if not unlocked:
		preview.modulate = Color(0.75, 0.7, 0.66, 0.65)
	holder.add_child(preview)
	row.add_child(holder)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var name_row := HBoxContainer.new()
	var name_label := make_label(recipe.get("name", id), &"PaperSection")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	name_row.add_child(make_label("$%d" % int(recipe.get("price", 0)), &"PaperSection"))
	info.add_child(name_row)

	var hidden_page: bool = recipe.get("family", false) and not unlocked
	if hidden_page:
		name_label.text = "A folded page"
	var description := make_label("Mum's handwriting, or Dad's? Suzanne isn't ready to look yet." if hidden_page else recipe.get("description", ""), &"PaperMuted", true)
	info.add_child(description)

	if hidden_page:
		info.add_child(make_label("A page Suzanne hasn't read yet...", &"PaperLabel", true))
		return card
	var needs: Array[String] = []
	var ingredients := RecipeDB.get_ingredients(id)
	for ingredient_id in ingredients:
		needs.append(RecipeDB.get_ingredient_name(ingredient_id))
	var step_count: int = recipe.get("steps", []).size()
	var details := "Uses %s  ·  %d steps" % [", ".join(needs), step_count]
	var weather: Array = recipe.get("weather_favorite", [])
	if not weather.is_empty():
		var names: Array[String] = []
		for key in weather:
			names.append(str(key).replace("_", " "))
		details += "  ·  Loved on %s days" % "/".join(names)
	# Preparation tips for the mini-games.
	if recipe.has("steep_minutes"):
		details += "  ·  Steep %.1f min" % float(recipe.steep_minutes)
	if "latte_art" in recipe.get("steps", []):
		details += "  ·  Latte art: %s" % recipe.get("visual", {}).get("art_pattern", "heart")
	info.add_child(make_label(details, &"PaperLabel", true))

	if unlocked:
		var servings := Inventory.servings_available(id)
		var stock_text := "Shelves can make %d more" % servings if servings > 0 else "Out of ingredients - restock in Inventory"
		var stock := make_label(stock_text, &"PaperMuted")
		if servings == 0:
			stock.add_theme_color_override("font_color", Color("b0533f"))
		info.add_child(stock)
	else:
		var cost := RecipeDB.get_unlock_cost(id)
		var buy := make_button("Learn this recipe  ·  $%d" % cost, _on_unlock.bind(id))
		buy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		buy.disabled = GameState.money < cost
		if buy.disabled:
			buy.tooltip_text = "Save up a little more - $%d needed." % cost
		info.add_child(buy)
	return card


func _on_unlock(id: String) -> void:
	if RecipeDB.unlock(id):
		AudioManager.play_sfx("coins")
		var missing := Inventory.get_missing(id)
		_message = "You learned the %s! It's on the menu now." % RecipeDB.get_display_name(id)
		if not missing.is_empty():
			_message += " Pick up %s from the Inventory shelf so guests can order it." % ", ".join(missing)
		refresh()
