extends OverlayPanel
## Inventory: the café's ingredient shelves. Buy packs of ingredients here.
## Prices are gentle and nothing spoils - restocking is part of the routine,
## never a punishment.

var _message := ""


func _setup() -> void:
	title = "Pantry & Shelves"
	add_tab("needed", "On the menu")
	add_tab("all", "All ingredients")
	Inventory.stock_changed.connect(func(_id: String, _amount: int) -> void:
		if is_open():
			refresh()
	)


func _refresh() -> void:
	subtitle = "Ingredients are counted in servings. Nothing spoils, so stock up whenever you like."
	_subtitle_label.text = subtitle
	if not _message.is_empty():
		body.add_child(make_label(_message, &"PaperMuted", true))
		_message = ""

	var used_by := _recipes_using_each_ingredient()
	var shown := 0
	for id in RecipeDB.ingredients:
		var unlocked_users: Array = used_by.get(id, {}).get("unlocked", [])
		if current_tab == "needed" and unlocked_users.is_empty():
			continue
		body.add_child(_make_row(id, used_by.get(id, {})))
		shown += 1
	if shown == 0:
		body.add_child(make_label("No ingredients needed yet.", &"PaperMuted"))


func _make_row(id: String, users: Dictionary) -> Control:
	var unlocked_users: Array = users.get("unlocked", [])
	var locked_users: Array = users.get("locked", [])
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard" if not unlocked_users.is_empty() else &"PaperCardLocked"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)

	row.add_child(make_icon(HudIcon.Icon.BOX, UITheme.BROWN_SOFT, 30))

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(make_label(RecipeDB.get_ingredient_name(id), &"PaperSection"))
	var used_text := "Used in: " + ", ".join(unlocked_users) if not unlocked_users.is_empty() else "Not on the menu yet"
	if not locked_users.is_empty():
		used_text += "   (later: %s)" % ", ".join(locked_users)
	info.add_child(make_label(used_text, &"PaperMuted", true))

	var stock := Inventory.get_stock(id)
	var stock_box := VBoxContainer.new()
	stock_box.custom_minimum_size = Vector2(170, 0)
	stock_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stock_label := make_label("%d servings" % stock, &"PaperSection")
	stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stock_box.add_child(stock_label)
	var state := "Running low" if Inventory.is_low(id) and stock > 0 else ("Empty" if stock == 0 else "Well stocked")
	var state_label := make_label(state, &"PaperMuted")
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if stock == 0 and not unlocked_users.is_empty():
		state_label.add_theme_color_override("font_color", Color("b0533f"))
	stock_box.add_child(state_label)
	row.add_child(stock_box)

	var price := Inventory.get_pack_price(id)
	var buy := make_button("Buy %d  ·  $%d" % [Inventory.get_pack_size(id), price], _on_buy.bind(id), 190)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = GameState.money < price
	row.add_child(buy)
	return card


func _on_buy(id: String) -> void:
	if Inventory.buy_pack(id):
		_message = "Restocked %s (+%d servings)." % [RecipeDB.get_ingredient_name(id), Inventory.get_pack_size(id)]
		refresh()


## ingredient id -> {"unlocked": [recipe names], "locked": [recipe names]}
func _recipes_using_each_ingredient() -> Dictionary:
	var result := {}
	for recipe_id in RecipeDB.get_all_ids():
		var key := "unlocked" if RecipeDB.is_unlocked(recipe_id) else "locked"
		for ingredient_id in RecipeDB.get_ingredients(recipe_id):
			if not result.has(ingredient_id):
				result[ingredient_id] = {"unlocked": [], "locked": []}
			result[ingredient_id][key].append(RecipeDB.get_display_name(recipe_id))
	return result
