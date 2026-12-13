extends Control
## Settings dialog: volume sliders and display options.
## Shared by the main menu and the pause menu. Changes apply immediately
## and are written to disk when the dialog closes.

signal closed

## [audio bus, label shown to the player]
const VOLUME_ROWS := [
	["Master", "Master volume"],
	["Music", "Music"],
	["SFX", "Sound effects"],
	["Ambient", "Ambience"],
]

@onready var _rows: VBoxContainer = %Rows
@onready var _fullscreen: CheckBox = %FullscreenCheck
@onready var _fps: CheckBox = %FpsCheck
@onready var _close_button: Button = %CloseButton

var _graphics_buttons: Array[Button] = []
var _sliders := {}
var _speed_buttons: Array[Button] = []


func _ready() -> void:
	for row in VOLUME_ROWS:
		_add_volume_row(row[0], row[1])
	_add_text_speed_row()
	_fullscreen.toggled.connect(Settings.set_fullscreen)
	_fps.toggled.connect(Settings.set_show_fps)
	_add_graphics_row()
	_close_button.pressed.connect(close)
	AudioManager.wire_buttons(self)


func open() -> void:
	# Refresh from current settings each time the dialog opens.
	for bus_name in _sliders:
		(_sliders[bus_name] as HSlider).set_value_no_signal(Settings.get_volume(bus_name))
		_update_value_label(bus_name)
	if OS.has_feature("web"):
		# The page goes fullscreen on the first tap and the player can leave it with Esc,
		# so show the real state rather than the saved setting.
		Settings.fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_fullscreen.set_pressed_no_signal(Settings.fullscreen)
	_fps.set_pressed_no_signal(Settings.show_fps)
	_update_graphics_buttons()
	_update_speed_buttons()
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	Settings.save_settings()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _add_volume_row(bus_name: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var label := Label.new()
	label.text = label_text
	label.theme_type_variation = &"PaperLabel"
	label.custom_minimum_size = Vector2(210, 0)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(260, 26)
	slider.value = Settings.get_volume(bus_name)
	slider.value_changed.connect(func(value: float) -> void:
		Settings.set_volume(bus_name, value)
		_update_value_label(bus_name)
	)
	slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play_sfx("ui_click"))
	row.add_child(slider)

	var value_label := Label.new()
	value_label.name = "Value"
	value_label.theme_type_variation = &"PaperMuted"
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	_rows.add_child(row)
	_sliders[bus_name] = slider
	_update_value_label(bus_name)


## Dialogue text speed: Slow / Normal / Fast / Instant.
func _add_text_speed_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "Text speed"
	label.theme_type_variation = &"PaperLabel"
	label.custom_minimum_size = Vector2(210, 0)
	row.add_child(label)
	var group := ButtonGroup.new()
	for i in Settings.TEXT_SPEED_NAMES.size():
		var button := Button.new()
		button.text = Settings.TEXT_SPEED_NAMES[i]
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = &"PaperButton"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(92, 36)
		button.pressed.connect(func() -> void: Settings.set_text_speed(i))
		row.add_child(button)
		_speed_buttons.append(button)
	_rows.add_child(row)
	_update_speed_buttons()


## Graphics: Auto / High / Medium / Low. Auto shows the tier it settled on.
func _add_graphics_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "Graphics"
	label.theme_type_variation = &"PaperLabel"
	label.custom_minimum_size = Vector2(210, 0)
	row.add_child(label)
	var group := ButtonGroup.new()
	for i in Settings.GRAPHICS_NAMES.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = &"PaperButton"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(92, 36)
		button.pressed.connect(func() -> void:
			Settings.set_graphics(i)
			_update_graphics_buttons())
		row.add_child(button)
		_graphics_buttons.append(button)
	_rows.add_child(row)
	_update_graphics_buttons()


func _update_graphics_buttons() -> void:
	for i in _graphics_buttons.size():
		var button := _graphics_buttons[i]
		button.set_pressed_no_signal(i == Settings.graphics)
		button.text = Settings.GRAPHICS_NAMES[i]
	if Settings.graphics == Settings.Graphics.AUTO:
		_graphics_buttons[0].text = "Auto (%s)" % Settings.GRAPHICS_NAMES[Settings.auto_tier + 1]
		_graphics_buttons[0].custom_minimum_size.x = 150


func _update_speed_buttons() -> void:
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == Settings.text_speed)


func _update_value_label(bus_name: String) -> void:
	var slider: HSlider = _sliders[bus_name]
	var value_label := slider.get_parent().get_node("Value") as Label
	value_label.text = "%d%%" % roundi(slider.value * 100.0)
