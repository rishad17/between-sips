extends Control
## Visual-novel style dialogue box: speaker name tag, character portrait,
## typewriter text and choice buttons.
##
## Simple use:   $DialogueBox.play("Mika", ["Hello!", "It's raining again..."])
## Story use:    $DialogueBox.play_entries([{"speaker": "Mika", "text": "...", "profile": {...}}, ...])
##               var index = await $DialogueBox.ask(["Option A", "Option B"])
## Entry keys: speaker (name; "" for none), text, profile (customer profile for
## the portrait, optional), expression (portrait expression, e.g. "happy"),
## narrator (true = italic narration, no name tag), voice (true = a voice from a
## memory, e.g. Suzanne's parents: shown in warm quotes, no portrait).
## set_memory_mode(true) tints the screen a warm sepia for flashbacks.
## The portrait is a CharacterPortrait: an illustrated bust standing at the
## left of the box (art in res://assets/characters/<id>/portrait_*.png).
##
## Click, Space or Enter: finish the current line, then go to the next.
## Visual-novel comforts:
##   Log button (or mouse wheel up): the conversation history of this session.
##   Auto button: lines advance by themselves (speed from Settings).
##   Text speed: Settings (Slow / Normal / Fast / Instant).
##   show_heart("Mika"): a small heart when a choice brings someone closer.

signal finished
signal choice_made(index: int)
signal lines_done  ## keep_open mode: all lines shown, box still open.

const HISTORY_LIMIT := 200
## Portrait area (canvas 800×1000 shown at 0.6), placed left of and behind the box.
const PORTRAIT_SIZE := Vector2(480, 600)
const PORTRAIT_POSITION := Vector2(-340, -368)

@onready var _name_tag: PanelContainer = %NameTag
@onready var _name_label: Label = %NameLabel
@onready var _text: RichTextLabel = %Text
@onready var _continue_hint: Control = %ContinueHint

var _entries: Array = []
var _index := -1
var _typing: Tween
var _time := 0.0
var _choosing := false
var _keep_open := false
var _portrait: CharacterPortrait
var _choices: VBoxContainer
var _options: Array = []
var _waiting := false  ## keep_open mode: all lines shown, waiting for the story to continue.

## Every line shown this session: {"speaker": String, "text": String, "choice": bool}
var history: Array[Dictionary] = []
var auto_mode := false
var _auto_timer := -1.0
var _auto_button: Button
var _log_panel: Control
var _log_list: VBoxContainer
var _log_scroll: ScrollContainer
var _heart: Label
var _memory_tint: ColorRect
var _close_tween: Tween  ## The fade-out after close(); cancelled if a new conversation starts.


func _ready() -> void:
	hide()
	_build_portrait()
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	_choices.hide()
	add_child(_choices)
	_build_footer_buttons()
	_build_log_panel()
	_build_heart()
	_memory_tint = ColorRect.new()
	_memory_tint.top_level = true
	_memory_tint.position = Vector2.ZERO
	_memory_tint.size = Vector2(1920, 1080)
	_memory_tint.color = Color(0.45, 0.3, 0.16, 0.0)
	_memory_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_memory_tint)
	move_child(_memory_tint, 0)  # Behind the portrait and the text panel.
	_apply_phone_scale()


## On a phone the 1920x1080 screen is shrunk to a third of its size, so the
## dialogue text gets too small to read. Make the whole box (portrait, text,
## choices) bigger there, grown from the portrait's bottom-left corner so it
## stays on screen. PCs are unchanged.
const PHONE_DIALOGUE_SCALE := 1.25

func _apply_phone_scale() -> void:
	if not (Settings.is_phone() or "--phone-ui" in OS.get_cmdline_user_args()):
		return
	pivot_offset = Vector2(PORTRAIT_POSITION.x, size.y)
	scale = Vector2.ONE * PHONE_DIALOGUE_SCALE


## True while a conversation is running (not while the box is fading out).
func _enter_tree() -> void:
	if not visibility_changed.is_connected(_hold_clock_while_visible):
		visibility_changed.connect(_hold_clock_while_visible)


## Time stands still while a conversation is on screen.
func _hold_clock_while_visible() -> void:
	GameState.hold_clock("dialogue", is_visible_in_tree())


func _exit_tree() -> void:
	GameState.hold_clock("dialogue", false)


func is_open() -> bool:
	return visible and not _is_closing()


## Plays lines spoken by one speaker (or narration when speaker is "").
## Pass the customer profile to show their portrait, with an expression.
func play(speaker: String, lines: Array, profile: Dictionary = {}, expression: String = "neutral") -> void:
	var entries := []
	for line in lines:
		entries.append({"speaker": speaker, "text": line, "profile": profile, "expression": expression})
	play_entries(entries)


## keep_open = true: after the last line, emit lines_done and stay open
## (used by stories to show choices or the next part). Call close() when done.
func play_entries(entries: Array, keep_open: bool = false) -> void:
	_entries = entries
	_keep_open = keep_open
	_waiting = false
	_index = -1
	_appear()
	_show_next_line()


## Shows choice buttons and waits for the player to pick one. Returns its index.
## The last line stays visible above the choices.
func ask(options: Array) -> int:
	if not visible or _is_closing():
		_cancel_close()
		show()
		modulate.a = 1.0
	_choosing = true
	_waiting = false
	_options = options
	for child in _choices.get_children():
		child.queue_free()
	var widest := 0.0
	for i in options.size():
		var button := Button.new()
		button.text = options[i]
		button.theme_type_variation = &"ActionButton"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(620, 54)
		button.add_theme_font_size_override("font_size", 21)
		button.pressed.connect(_on_choice.bind(i))
		_choices.add_child(button)
		widest = maxf(widest, button.get_combined_minimum_size().x)
	AudioManager.wire_buttons(_choices)
	_choices.reset_size()
	var height := options.size() * 54 + (options.size() - 1) * 10
	_choices.position = Vector2((size.x - maxf(widest, 620.0)) * 0.5 + 60, -height - 26)
	_choices.show()
	_choices.modulate.a = 0.0
	create_tween().tween_property(_choices, "modulate:a", 1.0, 0.2)
	var index: int = await choice_made
	return index


func advance() -> void:
	if _choosing:
		return
	if _typing != null and _typing.is_running():
		_typing.kill()
		_text.visible_ratio = 1.0
	else:
		_show_next_line()


func close() -> void:
	_choosing = false
	_waiting = false
	if is_log_open():
		_log_panel.hide()
	_choices.hide()
	_cancel_close()
	_close_tween = create_tween()
	_close_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	_close_tween.tween_callback(hide)
	finished.emit()


## Shows the box (fading in), also when it is still fading out from the last
## conversation: that fade must not hide the new one.
func _appear() -> void:
	var was_closing := _is_closing()
	_cancel_close()
	if not visible or was_closing:
		show()
		if not was_closing:
			modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _is_closing() -> bool:
	return _close_tween != null and _close_tween.is_valid() and _close_tween.is_running()


func _cancel_close() -> void:
	if _close_tween != null and _close_tween.is_valid():
		_close_tween.kill()
	_close_tween = null


func _show_next_line() -> void:
	_index += 1
	if _index >= _entries.size():
		if _keep_open:
			_index = _entries.size() - 1
			if not _waiting:
				_waiting = true
				lines_done.emit()
		else:
			close()
		return
	var entry: Dictionary = _entries[_index]
	var narrator: bool = entry.get("narrator", false)
	var speaker: String = entry.get("speaker", "")
	_name_label.text = speaker
	_name_tag.visible = not speaker.is_empty() and not narrator
	if narrator:
		_text.text = "[i][color=#e6d4b8]%s[/color][/i]" % entry.text
	elif entry.get("voice", false):
		_text.text = "[color=#f6dcae]\u201c%s\u201d[/color]" % entry.text
	else:
		_text.text = entry.text
	_set_portrait(entry.get("profile", {}), entry.get("expression", ""))
	_remember(speaker if not narrator else "", entry.text, false)
	_auto_timer = -1.0
	var cps := Settings.get_text_cps()
	if cps <= 0.0:
		_typing = null
		_text.visible_ratio = 1.0
		return
	_text.visible_ratio = 0.0
	var duration := maxf(0.2, _text.get_parsed_text().length() / cps)
	_typing = create_tween()
	_typing.tween_property(_text, "visible_ratio", 1.0, duration)


func _on_choice(index: int) -> void:
	if not _choosing:
		return
	_choosing = false
	_choices.hide()
	AudioManager.play_sfx("ui_click")
	if index < _options.size():
		_remember("", str(_options[index]), true)
	choice_made.emit(index)


# --- Portrait --------------------------------------------------------------

func _build_portrait() -> void:
	_portrait = CharacterPortrait.new()
	_portrait.position = PORTRAIT_POSITION
	_portrait.size = PORTRAIT_SIZE
	add_child(_portrait)
	move_child(_portrait, 0)  # Behind the text panel, like a visual novel.
	_portrait.hide()


func _set_portrait(profile: Dictionary, expression: String) -> void:
	if profile.is_empty():
		if _portrait.visible:
			create_tween().tween_property(_portrait, "modulate:a", 0.0, 0.15).finished.connect(_portrait.hide)
		return
	_portrait.set_character(profile)
	_portrait.set_expression(expression if not expression.is_empty() else "neutral")
	if not _portrait.visible:
		_portrait.show()
		_portrait.modulate.a = 0.0
		_portrait.position = PORTRAIT_POSITION + Vector2(-24, 0)
		var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(_portrait, "modulate:a", 1.0, 0.3)
		tween.tween_property(_portrait, "position", PORTRAIT_POSITION, 0.35)
	else:
		_portrait.modulate.a = 1.0


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var done := (_typing == null or not _typing.is_running()) and not _choosing
	_portrait.talking = _typing != null and _typing.is_running()
	_continue_hint.modulate.a = (0.55 + 0.45 * sin(_time * 3.0)) if done else 0.0
	# Auto mode: wait a moment after each full line, then continue.
	if auto_mode and done and not _waiting and not is_log_open():
		if _auto_timer < 0.0:
			_auto_timer = Settings.auto_delay + _text.get_parsed_text().length() * 0.02
		else:
			_auto_timer -= delta
			if _auto_timer <= 0.0:
				_auto_timer = -1.0
				advance()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			advance()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			open_log()
			accept_event()


func _input(event: InputEvent) -> void:
	if is_log_open() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		close_log()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _choosing and not is_log_open() and event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


# --- History, auto mode and relationship hearts --------------------------------

func _remember(speaker: String, text: String, is_choice: bool) -> void:
	history.append({"speaker": speaker, "text": text, "choice": is_choice})
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


## Flashbacks: the café fades to a warm sepia behind the dialogue.
func set_memory_mode(enabled: bool) -> void:
	create_tween().tween_property(_memory_tint, "color:a", 0.42 if enabled else 0.0, 0.8)


func set_auto_mode(enabled: bool) -> void:
	auto_mode = enabled
	_auto_timer = -1.0
	if _auto_button != null:
		_auto_button.set_pressed_no_signal(enabled)
		_auto_button.text = "Auto: on" if enabled else "Auto"


func is_log_open() -> bool:
	return _log_panel != null and _log_panel.visible


func open_log() -> void:
	for child in _log_list.get_children():
		child.queue_free()
	if history.is_empty():
		_log_list.add_child(_log_line("[i]Nothing has been said yet.[/i]"))
	for item in history:
		var text: String = item.text
		if item.choice:
			_log_list.add_child(_log_line("[color=#a8794f]>  %s[/color]" % text))
		elif str(item.speaker).is_empty():
			_log_list.add_child(_log_line("[i][color=#8a654a]%s[/color][/i]" % text))
		else:
			_log_list.add_child(_log_line("[b]%s[/b]   %s" % [item.speaker, text]))
	_log_panel.show()
	_log_panel.modulate.a = 0.0
	create_tween().tween_property(_log_panel, "modulate:a", 1.0, 0.15)
	AudioManager.play_sfx("ui_open")
	# Scroll to the newest line once the list has its size.
	await get_tree().process_frame
	await get_tree().process_frame
	_log_scroll.scroll_vertical = int(_log_scroll.get_v_scroll_bar().max_value)


func close_log() -> void:
	_log_panel.hide()
	AudioManager.play_sfx("ui_close")


## A small heart floats up from the name tag ("Mika  ♥ +").
func show_heart(person: String) -> void:
	_heart.text = "%s  \u2665 +" % person
	_heart.position = Vector2(_name_tag.position.x + _name_tag.size.x + 18, _name_tag.position.y + 6)
	_heart.modulate.a = 0.0
	_heart.show()
	var tween := create_tween()
	tween.tween_property(_heart, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(_heart, "position:y", _heart.position.y - 26, 1.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(_heart, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_heart.hide)
	AudioManager.play_sfx("chat_pop", 0.05)


func _build_footer_buttons() -> void:
	var footer: HBoxContainer = _continue_hint.get_parent()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var log_button := _small_button("Log", "Conversation log (mouse wheel up)")
	log_button.pressed.connect(open_log)
	row.add_child(log_button)
	_auto_button = _small_button("Auto", "Lines continue by themselves")
	_auto_button.toggle_mode = true
	_auto_button.toggled.connect(set_auto_mode)
	row.add_child(_auto_button)
	footer.add_child(row)
	footer.move_child(row, 0)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(spacer)
	footer.move_child(spacer, 1)


func _small_button(text: String, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(0.93, 0.85, 0.72, 0.7))
	button.add_theme_color_override("font_hover_color", Color(1, 0.93, 0.8))
	button.add_theme_color_override("font_pressed_color", Color("f1bd56"))
	return button


func _build_log_panel() -> void:
	_log_panel = Control.new()
	_log_panel.top_level = true  # Positioned on the whole screen, not inside the box.
	_log_panel.position = Vector2.ZERO
	_log_panel.size = Vector2(1920, 1080)
	_log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_log_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_log())
	_log_panel.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PaperPanel"
	panel.position = Vector2(400, 120)
	panel.size = Vector2(1120, 820)
	_log_panel.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Conversation log"
	title.theme_type_variation = &"PaperHeader"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "Close  (Esc)"
	close_button.theme_type_variation = &"PaperButton"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close_log)
	header.add_child(close_button)
	box.add_child(header)
	_log_scroll = ScrollContainer.new()
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_log_scroll)
	_log_list = VBoxContainer.new()
	_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_list.add_theme_constant_override("separation", 10)
	_log_scroll.add_child(_log_list)
	_log_panel.hide()


func _log_line(bbcode: String) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.text = bbcode
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("default_color", UITheme.BROWN)
	label.add_theme_font_override("normal_font", UITheme.font("body"))
	label.add_theme_font_override("bold_font", UITheme.font("body_bold"))
	label.add_theme_font_size_override("normal_font_size", 20)
	label.add_theme_font_size_override("bold_font_size", 20)
	label.add_theme_font_size_override("italics_font_size", 20)
	return label


func _build_heart() -> void:
	_heart = Label.new()
	_heart.add_theme_font_override("font", UITheme.font("body_bold"))
	_heart.add_theme_font_size_override("font_size", 22)
	_heart.add_theme_color_override("font_color", Color("f0a0a0"))
	_heart.add_theme_color_override("font_outline_color", Color(0.2, 0.08, 0.06, 0.8))
	_heart.add_theme_constant_override("outline_size", 6)
	_heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heart.hide()
	add_child(_heart)
