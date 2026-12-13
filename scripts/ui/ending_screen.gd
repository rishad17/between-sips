class_name EndingScreen
extends CanvasLayer
## The ending of the main story (shown by cafe.gd after Suzanne's last-night
## scenes on day GameState.STORY_DAYS).
##
## The café fades to a warm dark, a short epilogue appears line by line (it
## mentions the main-story regulars whose stories were finished), then
## "The End" and three buttons:
##   Keep the café open  -> `closed` is emitted with "continue" (free play:
##                          the other regulars' stories start now)
##   Credits             -> the credits panel
##   Back to the title   -> `closed` with "title"
## The game is paused while it is open.

signal closed(choice: String)

const CREDITS_SCENE := preload("res://scenes/ui/credits_panel.tscn")
const LINE_DELAY := 2.2  ## Seconds between epilogue lines.

var _root: Control
var _lines: VBoxContainer
var _end_box: VBoxContainer
var _credits: Control
var _was_paused := false


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dark := ColorRect.new()
	dark.color = Color("120c09")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(1240, 0)
	column.add_theme_constant_override("separation", 26)
	center.add_child(column)

	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 18)
	column.add_child(_lines)

	_end_box = VBoxContainer.new()
	_end_box.add_theme_constant_override("separation", 14)
	_end_box.modulate.a = 0.0
	column.add_child(_end_box)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	_end_box.add_child(gap)
	var title := _label("Between Sips", "title", 76, UITheme.GOLD)
	_end_box.add_child(title)
	_end_box.add_child(_label("The End", "serif_italic", 30, UITheme.CREAM))
	_end_box.add_child(_label("Thank you for spending these five days with Suzanne.", "body", 20, UITheme.CREAM_MUTED))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	_end_box.add_child(buttons)
	var keep := OverlayPanel.make_button("Keep the café open", _finish.bind("continue"), 280)
	keep.theme_type_variation = &"ActionButton"
	buttons.add_child(keep)
	buttons.add_child(OverlayPanel.make_button("Credits", _show_credits, 160))
	buttons.add_child(OverlayPanel.make_button("Back to the title", _finish.bind("title"), 240))
	_end_box.add_child(_label("Keep playing to hear the other regulars' stories - they have been waiting to talk.", "body", 17, UITheme.CREAM_MUTED))

	_credits = CREDITS_SCENE.instantiate()
	_credits.hide()
	_root.add_child(_credits)
	AudioManager.wire_buttons(_root)
	_root.hide()


func is_open() -> bool:
	return _root.visible


## Plays the epilogue. `instant` shows everything at once (for screenshots).
func open(instant: bool = false) -> void:
	if _root.visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	for child in _lines.get_children():
		child.queue_free()
	_root.show()
	_root.modulate.a = 0.0
	_end_box.modulate.a = 0.0
	AudioManager.play_music("memory", 3.0)
	await create_tween().tween_property(_root, "modulate:a", 1.0, 0.1 if instant else 1.6).finished
	for text in epilogue_lines():
		var line := _label(text, "serif_italic", 26, UITheme.CREAM_TEXT)
		_lines.add_child(line)
		if instant:
			continue
		line.modulate.a = 0.0
		create_tween().tween_property(line, "modulate:a", 1.0, 1.2)
		await get_tree().create_timer(LINE_DELAY).timeout
	create_tween().tween_property(_end_box, "modulate:a", 1.0, 0.1 if instant else 1.4)


## The epilogue: a few fixed lines plus one for each finished main story.
static func epilogue_lines() -> Array[String]:
	var lines: Array[String] = ["The rain eased a little after midnight."]
	var finished := func(id: String) -> bool:
		return StoryDB.get_completed_count(id) >= StoryDB.get_chapters(id).size() and not StoryDB.get_chapters(id).is_empty()
	if finished.call("walter"):
		lines.append("Walter still comes at two. These days he drinks his one cup while it's hot.")
	if finished.call("mika"):
		lines.append("Mika's painting hangs where the lamps can reach it.")
	if finished.call("theo"):
		lines.append("Theo orders his own drink now, and sometimes stays for a second.")
	lines.append("Suzanne left one lamp on - not for anyone in particular. Just because the café looks kind that way.")
	lines.append("Tomorrow she'll open the door, and she won't need to take a breath first.")
	return lines


func _finish(choice: String) -> void:
	_root.hide()
	get_tree().paused = _was_paused
	closed.emit(choice)


func _show_credits() -> void:
	_credits.open()


func _label(text: String, font_kind: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UITheme.font(font_kind))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
