extends OverlayPanel
## Save / Load screen with the autosave and three manual slots.
## Set `mode` to "save" or "load" before calling open().
## Saving over a used slot asks for a second click to confirm.

signal slot_loaded(slot: int)

var mode := "load"
var _confirm_slot := -1


func _init() -> void:
	panel_size = Vector2(1040, 720)


func open_mode(new_mode: String) -> void:
	mode = new_mode
	_confirm_slot = -1
	title = "Save Game" if mode == "save" else "Load Game"
	if _title_label != null:
		_title_label.text = title
	open()


func _refresh() -> void:
	_subtitle_label.text = "Choose a slot for your café." if mode == "save" else "Pick up where you left off."
	_subtitle_label.visible = true
	for slot in SaveManager.MANUAL_SLOTS + 1:
		body.add_child(_slot_row(slot))
	body.add_child(make_label("The autosave is written each morning, every two in-game hours and when you leave the café.", &"PaperMuted", true))


func _slot_row(slot: int) -> PanelContainer:
	var info := SaveManager.get_slot_info(slot)
	var exists: bool = info.get("exists", false)
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCard" if exists else &"PaperCardLocked"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)

	row.add_child(make_icon(HudIcon.Icon.BOOK if slot != SaveManager.AUTOSAVE_SLOT else HudIcon.Icon.CLOCK, UITheme.BROWN_SOFT, 34))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	text.add_child(make_label(SaveManager.get_slot_name(slot), &"PaperSection"))
	if exists:
		text.add_child(make_label("Day %d  ·  $%d  ·  %d guests served  ·  %d stories" % [
			info.day, info.money, info.served, info.stories], &"PaperLabel"))
		text.add_child(make_label("Saved %s" % info.saved_at, &"PaperMuted"))
	else:
		text.add_child(make_label("Empty", &"PaperMuted"))

	var button: Button
	if mode == "save":
		if slot == SaveManager.AUTOSAVE_SLOT:
			return card  # The autosave is written by the game itself.
		var label := "Save here"
		if exists:
			label = "Click again to overwrite" if _confirm_slot == slot else "Overwrite"
		button = make_button(label, _on_save.bind(slot, exists), 260)
	else:
		button = make_button("Load", _on_load.bind(slot), 200)
		button.disabled = not exists
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	return card


func _on_save(slot: int, exists: bool) -> void:
	if exists and _confirm_slot != slot:
		_confirm_slot = slot
		refresh()
		return
	_confirm_slot = -1
	if SaveManager.save_to_slot(slot):
		AudioManager.play_sfx("story_chime")
	refresh()


func _on_load(slot: int) -> void:
	if not SaveManager.load_slot(slot):
		return
	close()
	slot_loaded.emit(slot)
