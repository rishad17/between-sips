extends OverlayPanel
## Customer Journal: everyone who has visited, what they like, how close you
## are, and the parts of their story they have shared so far (including the
## notes left by your choices).

const THEME_NAMES := {
	"love": "Love", "career": "Career", "midlife": "Midlife", "loneliness": "Loneliness",
	"friendship": "Friendship", "family": "Family", "dreams": "Dreams", "growth": "Growth",
	"happiness": "Happiness", "nostalgia": "Nostalgia",
}


func _setup() -> void:
	title = "Journal"


func open() -> void:
	_rebuild_tabs()
	super.open()


func _rebuild_tabs() -> void:
	var previous := current_tab
	clear_tabs()
	add_tab("suzene", Protagonist.get_display_name())
	for id in _met_ids():
		add_tab(id, CustomerDB.get_profile(id).get("short_name", id))
	# Keep the previously selected guest if they are still listed.
	if not previous.is_empty() and (previous in _met_ids() or previous == "suzene"):
		current_tab = previous
		for button in _tabs.get_children():
			(button as Button).button_pressed = button.get_meta("tab_id", "") == previous


func _met_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in CustomerDB.get_ids():
		if int(CustomerDB.get_relationship(id).visits) > 0 or StoryDB.get_completed_count(id) > 0:
			ids.append(id)
	return ids


func _refresh() -> void:
	var met := _met_ids()
	subtitle = "%d of %d regulars met" % [met.size(), CustomerDB.get_ids().size()]
	_subtitle_label.text = subtitle
	if current_tab == "suzene":
		_build_suzene_page()
		return
	if met.is_empty() or current_tab.is_empty():
		var empty := make_label("The journal is still blank. Serve your first guests - their stories will gather here, one cup at a time.", &"PaperMuted", true)
		body.add_child(empty)
		return
	_build_page(current_tab)


func _build_page(id: String) -> void:
	var profile := CustomerDB.get_profile(id)
	var relationship := CustomerDB.get_relationship(id)

	# --- Header: portrait and details ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	body.add_child(header)
	header.add_child(_portrait(profile))

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	info.add_child(make_label("%s, %d" % [profile.get("name", id), int(profile.get("age", 0))], &"PaperHeader"))
	info.add_child(make_label(profile.get("personality", ""), &"PaperLabel", true))

	var hearts_row := HBoxContainer.new()
	hearts_row.add_theme_constant_override("separation", 4)
	hearts_row.add_child(make_label("%s  ·  Friendship" % CustomerDB.get_bond_name(id), &"PaperMuted"))
	var hearts := clampi(roundi(float(relationship.friendship) / 2.0), 0, 5)  # Friendship 0..10 -> 0..5 hearts.
	for i in 5:
		var heart := make_icon(HudIcon.Icon.HEART, UITheme.ROSE, 22)
		if i >= hearts:
			heart.modulate = Color(0.55, 0.45, 0.4, 0.3)
		hearts_row.add_child(heart)
	info.add_child(hearts_row)

	var visits := int(relationship.visits)
	var last_day := int(relationship.last_visit_day)
	var visit_text := "%d visit%s" % [visits, "" if visits == 1 else "s"]
	if last_day > 0:
		visit_text += "  ·  last seen on day %d" % last_day
	info.add_child(make_label(visit_text, &"PaperMuted"))
	info.add_child(make_label("Usually orders: %s" % _usual_order(id, relationship), &"PaperLabel", true))

	# --- Story chapters ---
	body.add_child(_separator())
	body.add_child(make_label("Their story", &"PaperSection"))
	var chapters := StoryDB.get_chapters(id)
	var completed := StoryDB.get_completed_count(id)
	if chapters.is_empty():  # Visiting couples have no chapters.
		var partner_id := str(profile.get("couple", {}).get("partner", ""))
		var partner_name := str(CustomerDB.get_profile(partner_id).get("short_name", "")) if not partner_id.is_empty() else ""
		var note := "No story to tell. They come for the coffee, the rain and %s." % (partner_name if not partner_name.is_empty() else "the quiet")
		body.add_child(make_label(note, &"PaperMuted"))
	for i in chapters.size():
		var chapter: Dictionary = chapters[i]
		if i < completed:
			body.add_child(_chapter_card(i, chapter))
		elif i == completed:
			var hint := "Keep welcoming %s - they'll open up a little more on another visit." % profile.get("short_name", id)
			if not StoryDB.get_available_chapter(id).is_empty():
				hint = "%s has something to share. Serve them, then look for the rosy chat bubble." % profile.get("short_name", id)
			body.add_child(_locked_card(i, hint))
		else:
			body.add_child(_locked_card(i, ""))


## Suzanne's own page: how she is doing, the memories she has faced, and her
## nightly journal entries (newest first).
func _build_suzene_page() -> void:
	var profile := Protagonist.get_profile()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	body.add_child(header)
	header.add_child(_portrait(profile, "gentle_smile"))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	info.add_child(make_label("%s, %d" % [profile.get("name", "Suzanne"), int(profile.get("age", 24))], &"PaperHeader"))
	info.add_child(make_label("Owner of the café her parents dreamed of.", &"PaperMuted", true))
	info.add_child(make_label(SuzeneStory.get_stage_text(), &"PaperLabel", true))
	var memories_row := HBoxContainer.new()
	memories_row.add_theme_constant_override("separation", 4)
	memories_row.add_child(make_label("Memories faced", &"PaperMuted"))
	for i in SuzeneStory.MAX_STAGE:
		var heart := make_icon(HudIcon.Icon.HEART, UITheme.ROSE, 22)
		if i >= SuzeneStory.get_stage():
			heart.modulate = Color(0.55, 0.45, 0.4, 0.3)
		memories_row.add_child(heart)
	info.add_child(memories_row)

	body.add_child(_separator())
	body.add_child(make_label("Memories", &"PaperSection"))
	var memories := SuzeneStory.get_seen_memories()
	if memories.is_empty():
		body.add_child(make_label("Suzanne hasn't let herself remember yet. Maybe the photo on the wall, one day.", &"PaperMuted", true))
	for event in memories:
		var card := PanelContainer.new()
		card.theme_type_variation = &"PaperCard"
		var box := VBoxContainer.new()
		card.add_child(box)
		box.add_child(make_label(str(event.get("title", "")), &"PaperSection"))
		box.add_child(make_label(str(event.get("diary", "")), &"PaperLabel", true))
		body.add_child(card)

	body.add_child(_separator())
	body.add_child(make_label("Her journal", &"PaperSection"))
	if SuzeneStory.diary.is_empty():
		body.add_child(make_label("She writes a few lines every night after closing.", &"PaperMuted", true))
	for i in range(SuzeneStory.diary.size() - 1, -1, -1):
		var entry: Dictionary = SuzeneStory.diary[i]
		var card := PanelContainer.new()
		card.theme_type_variation = &"PaperCard"
		var box := VBoxContainer.new()
		card.add_child(box)
		box.add_child(make_label("Day %d  ·  %s  ·  %s" % [int(entry.get("day", 0)), entry.get("date", ""), entry.get("weather", "")], &"PaperMuted"))
		var text := make_label(str(entry.get("text", "")), &"PaperLabel", true)
		text.add_theme_font_override("font", UITheme.font("serif_italic"))
		box.add_child(text)
		body.add_child(card)


func _chapter_card(index: int, chapter: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var head := HBoxContainer.new()
	var title_label := make_label("Chapter %d  ·  %s" % [index + 1, chapter.get("title", "")], &"PaperSection")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	head.add_child(make_label(THEME_NAMES.get(chapter.get("theme", ""), ""), &"PaperMuted"))
	box.add_child(head)
	box.add_child(make_label(chapter.get("journal", ""), &"PaperLabel", true))
	for note in StoryDB.get_notes(chapter.get("id", "")):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(make_icon(HudIcon.Icon.HEART, UITheme.ROSE, 16))
		row.add_child(make_label(note, &"PaperMuted", true))
		box.add_child(row)
	return card


func _locked_card(index: int, hint: String) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCardLocked"
	var box := VBoxContainer.new()
	card.add_child(box)
	box.add_child(make_label("Chapter %d  ·  ???" % (index + 1), &"PaperSection"))
	if not hint.is_empty():
		box.add_child(make_label(hint, &"PaperMuted", true))
	return card


func _usual_order(id: String, relationship: Dictionary) -> String:
	var counts := {}
	for visit in relationship.get("history", []):
		for recipe_id in visit.get("items", []):
			counts[recipe_id] = int(counts.get(recipe_id, 0)) + 1
	if counts.is_empty():
		return "not sure yet"
	var ids := counts.keys()
	ids.sort_custom(func(a, b) -> bool: return counts[a] > counts[b])
	var names: Array[String] = []
	for recipe_id in ids.slice(0, 3):
		names.append(RecipeDB.get_display_name(recipe_id))
	return ", ".join(names)


func _portrait(profile: Dictionary, expression: String = "") -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PaperCard"
	frame.custom_minimum_size = Vector2(190, 210)
	var clip := Control.new()
	clip.clip_contents = true
	clip.custom_minimum_size = Vector2(160, 186)
	frame.add_child(clip)
	var portrait := CharacterPortrait.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.zoom = 1.7   # Head and shoulders.
	portrait.offset_y = 80.0
	clip.add_child(portrait)
	portrait.set_character(profile)
	if expression.is_empty():
		expression = "happy" if CustomerDB.get_relationship(str(profile.get("id", ""))).friendship >= 3.0 else "neutral"
	portrait.set_expression(expression)
	return frame


func _separator() -> Control:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(0.776, 0.639, 0.486, 0.4)
	return line
