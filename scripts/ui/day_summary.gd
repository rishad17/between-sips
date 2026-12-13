extends OverlayPanel
## End-of-day summary, shown after closing time once the last guest has left.
## Opens with Suzanne's journal entry for the day (written by SuzeneStory from
## what happened), then today's numbers, guests, stories and a gentle reminder
## about low stock. Closing it opens the café for the next day.


func _init() -> void:
	title = "Closing Time"
	panel_size = Vector2(1040, 700)
	close_text = "Open tomorrow"


func _refresh() -> void:
	var log := GameState.day_log
	subtitle = "%s  ·  Day %d  ·  %s" % [GameState.get_date_string(), GameState.day, GameState.get_weather_name()]
	_subtitle_label.text = subtitle
	_subtitle_label.visible = true

	body.add_child(_diary_card(SuzeneStory.write_diary()))
	if CafeEvents.is_special_day():
		body.add_child(make_label("Special day  ·  %s" % CafeEvents.today.get("title", ""), &"PaperSection"))

	# Four small stat cards.
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	body.add_child(stats)
	var reputation_change := GameState.reputation - float(log.get("reputation_start", GameState.reputation))
	stats.add_child(_stat_card(HudIcon.Icon.CUP, "Guests served", str(GameState.served_today)))
	stats.add_child(_stat_card(HudIcon.Icon.COIN, "Earned today", "$%d" % GameState.earned_today))
	stats.add_child(_stat_card(HudIcon.Icon.HEART, "Tips", "$%d" % int(log.get("tips", 0))))
	stats.add_child(_stat_card(HudIcon.Icon.STAR, "Reputation", "%.1f  (%s%.2f)" % [
		GameState.reputation, "+" if reputation_change >= 0.0 else "", reputation_change]))

	var guests: Array = log.get("guests", [])
	body.add_child(make_label("Who stopped by", &"PaperSection"))
	if guests.is_empty():
		body.add_child(make_label("A quiet day. Sometimes the café just needs to breathe.", &"PaperLabel", true))
	else:
		body.add_child(make_label(", ".join(PackedStringArray(guests)), &"PaperLabel", true))

	var stories: Array = log.get("stories", [])
	body.add_child(make_label("Stories shared", &"PaperSection"))
	if stories.is_empty():
		body.add_child(make_label("No new stories today. Friendships grow a little with every visit.", &"PaperMuted", true))
	else:
		for story in stories:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(make_icon(HudIcon.Icon.JOURNAL, UITheme.BROWN_SOFT, 22))
			row.add_child(make_label(str(story), &"PaperLabel", true))
			body.add_child(row)

	var low: Array[String] = []
	for ingredient_id in Inventory.sum_ingredients(_menu_ids()).keys():
		if Inventory.is_low(ingredient_id):
			low.append(RecipeDB.get_ingredient_name(ingredient_id))
	body.add_child(make_label("For tomorrow", &"PaperSection"))
	if low.is_empty():
		body.add_child(make_label("The shelves are well stocked. Rest easy.", &"PaperMuted", true))
	else:
		body.add_child(make_label("Running low on: %s. You can restock from the Inventory shelf." % ", ".join(PackedStringArray(low)), &"PaperLabel", true))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	body.add_child(spacer)
	var last_day := GameState.day + 1 == GameState.STORY_DAYS and not StoryDB.has_flag(StoryDB.ENDING_FLAG)
	var next := make_button("Open the café for the last day" if last_day else "Open the café for Day %d" % (GameState.day + 1), close, 360)
	next.theme_type_variation = &"ActionButton"
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(next)


## Suzanne's handwritten-style journal entry for today.
func _diary_card(entry: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(make_icon(HudIcon.Icon.JOURNAL, UITheme.BROWN_SOFT, 20))
	head.add_child(make_label("Suzanne's journal", &"PaperMuted"))
	box.add_child(head)
	var text := make_label(str(entry.get("text", "")), &"PaperLabel", true)
	text.add_theme_font_override("font", UITheme.font("serif_italic"))
	box.add_child(text)
	return card


func _menu_ids() -> Array:
	var ids := []
	for recipe in RecipeDB.get_menu():
		ids.append(recipe.id)
	return ids


func _stat_card(icon: int, caption: String, value: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(make_icon(icon, UITheme.GOLD if icon != HudIcon.Icon.HEART else Color.WHITE, 24))
	top.add_child(make_label(caption, &"PaperMuted"))
	box.add_child(top)
	box.add_child(make_label(value, &"PaperSection"))
	return card
