class_name OverlayPanel
extends CanvasLayer
## Base class for full-screen cream panels (Recipe Book, Inventory, Journal...).
##
## Builds the shared frame in code: a dim background, a centered paper panel
## with a title, optional tabs, the player's money, a Close button and a
## scrollable body. Subclasses set `title`, call add_tab() in _setup() and
## fill `body` in _refresh().
##
## While a panel is open the game is paused (the café clock stops), so the
## player can browse at their own pace.

signal closed

var title := "Panel"
var subtitle := ""
var panel_size := Vector2(1280, 840)
var pauses_game := true
## Text of the top-right button (it calls close()).
var close_text := "Close  (Esc)"
var current_tab := ""

var body: VBoxContainer   ## Fill this in _refresh().
var _root: Control
var _panel: PanelContainer
var _tabs: HBoxContainer
var _tab_group := ButtonGroup.new()
var _money_label: Label
var _subtitle_label: Label
var _title_label: Label
var _scroll: ScrollContainer
var _was_paused := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_frame()
	_setup()
	_title_label.text = title
	_root.hide()
	GameState.money_changed.connect(func(_m: int) -> void: _update_money())


## Override: add tabs, connect signals.
func _setup() -> void:
	pass


## Override: rebuild the contents of `body` (called on open and tab change).
func _refresh() -> void:
	pass


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible:
		return
	if pauses_game:
		_was_paused = get_tree().paused
		get_tree().paused = true
	_root.show()
	_root.modulate.a = 0.0
	_panel.scale = Vector2(0.97, 0.97)
	_panel.pivot_offset = panel_size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(_root, "modulate:a", 1.0, 0.18)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx("ui_open")
	refresh()


func close() -> void:
	if not _root.visible:
		return
	_root.hide()
	if pauses_game:
		get_tree().paused = _was_paused
	AudioManager.play_sfx("ui_close")
	closed.emit()


## Rebuilds the body, keeping the scroll position.
func refresh() -> void:
	var scroll := _scroll.scroll_vertical
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	_subtitle_label.text = subtitle
	_subtitle_label.visible = not subtitle.is_empty()
	_update_money()
	_refresh()
	AudioManager.wire_buttons(body)
	await get_tree().process_frame
	_scroll.scroll_vertical = scroll


func add_tab(id: String, label: String) -> void:
	var button := Button.new()
	button.text = label
	button.toggle_mode = true
	button.button_group = _tab_group
	button.set_meta("tab_id", id)
	button.theme_type_variation = &"PaperButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(130, 0)
	button.pressed.connect(func() -> void:
		current_tab = id
		_scroll.scroll_vertical = 0
		refresh()
	)
	_tabs.add_child(button)
	if current_tab.is_empty():
		current_tab = id
		button.button_pressed = true
	AudioManager.wire_buttons(button.get_parent())


## Switches to a tab by id (e.g. open the recipe book on "family").
func select_tab(id: String) -> void:
	for button in _tabs.get_children():
		if button.get_meta("tab_id", "") == id:
			(button as Button).button_pressed = true
			current_tab = id
			if is_open():
				refresh()
			return


func clear_tabs() -> void:
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	current_tab = ""


func _input(event: InputEvent) -> void:
	if _root.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _update_money() -> void:
	if _money_label != null:
		_money_label.text = "$%d" % GameState.money


# --- Small builders for subclasses -----------------------------------------

static func make_label(text: String, variation: StringName = &"PaperLabel", wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func make_button(text: String, callback: Callable, min_width: float = 0.0) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"PaperButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(min_width, 0)
	button.pressed.connect(callback)
	return button


static func make_icon(icon: int, color: Color, size: float = 22.0) -> HudIcon:
	var hud_icon := HudIcon.new()
	hud_icon.icon = icon
	hud_icon.color = color
	hud_icon.custom_minimum_size = Vector2(size, size)
	hud_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hud_icon


# --- Frame -----------------------------------------------------------------

func _build_frame() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"PaperPanel"
	_panel.custom_minimum_size = panel_size
	_panel.size = panel_size
	_panel.position = (Vector2(1920, 1080) - panel_size) * 0.5
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	vbox.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	header.add_child(titles)
	_title_label = make_label(title, &"PaperHeader")
	titles.add_child(_title_label)
	_subtitle_label = make_label("", &"PaperMuted")
	titles.add_child(_subtitle_label)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_tabs)

	var money_box := HBoxContainer.new()
	money_box.add_theme_constant_override("separation", 6)
	money_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_box.add_child(make_icon(HudIcon.Icon.COIN, UITheme.GOLD, 26))
	_money_label = make_label("$0", &"PaperSection")
	money_box.add_child(_money_label)
	header.add_child(money_box)

	var close_button := make_button(close_text, close, 160)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(close_button)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(0.776, 0.639, 0.486, 0.5)
	vbox.add_child(line)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	_scroll.add_child(body)
	AudioManager.wire_buttons(_panel)
