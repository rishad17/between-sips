extends CanvasLayer
## Pause menu (Esc): resume, settings, save, return to title, quit.
## Runs while the game tree is paused (process_mode = Always).

@onready var _root: Control = $Root
@onready var _settings: Control = %SettingsPanel
@onready var _subtitle: Label = %Subtitle
@onready var _status: Label = %StatusLabel

var _slots: OverlayPanel = preload("res://scripts/ui/save_slots_panel.gd").new()


func _ready() -> void:
	_root.hide()
	%ResumeButton.pressed.connect(resume)
	%SettingsButton.pressed.connect(func() -> void: _settings.open())
	%SaveButton.pressed.connect(func() -> void: _slots.open_mode("save"))
	%LoadButton.pressed.connect(func() -> void: _slots.open_mode("load"))
	add_child(_slots)
	_slots.layer = layer + 1
	_slots.slot_loaded.connect(_on_slot_loaded)
	%MainMenuButton.pressed.connect(_on_main_menu_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	%QuitButton.visible = not OS.has_feature("web")  # A browser tab can't quit itself.
	AudioManager.wire_buttons(self)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible or SceneManager.is_busy():
		return
	get_tree().paused = true
	_subtitle.text = "%s  ·  %s" % [GameState.get_date_string(), GameState.get_time_string()]
	_status.text = ""
	_settings.hide()
	_root.show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	AudioManager.play_sfx("ui_open")


func resume() -> void:
	_settings.hide()
	_root.hide()
	get_tree().paused = false
	AudioManager.play_sfx("ui_close")


## Opens the pause menu with the settings dialog on top.
func open_settings() -> void:
	open()
	_settings.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _slots.is_open():
		if _root.visible:
			resume()
		else:
			open()
		get_viewport().set_input_as_handled()


## A slot was loaded: reopen the café scene with the loaded day.
func _on_slot_loaded(_slot: int) -> void:
	_root.hide()
	get_tree().paused = false
	SceneManager.change_scene(SceneManager.CAFE)


func _on_main_menu_pressed() -> void:
	SaveManager.save_game()
	SceneManager.change_scene(SceneManager.MAIN_MENU)


func _on_quit_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()
