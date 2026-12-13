extends Node
## Title screen: New Game, Continue, Load Game, Settings, Credits, Quit.
## The live café scene plays behind the menu as an animated backdrop.

@onready var _title_block: Control = %TitleBlock
@onready var _buttons: VBoxContainer = %Buttons
@onready var _continue_button: Button = %ContinueButton
@onready var _continue_hint: Label = %ContinueHint
@onready var _settings_panel: Control = %SettingsPanel
@onready var _credits_panel: Control = %CreditsPanel
@onready var _confirm_new_game: Control = %ConfirmNewGame
@onready var _confirm_message: Label = %Message

var _slots: OverlayPanel = preload("res://scripts/ui/save_slots_panel.gd").new()


func _ready() -> void:
	get_tree().paused = false
	GameState.clock_running = false

	var has_save := SaveManager.has_save()
	_continue_button.disabled = not has_save
	_continue_hint.text = SaveManager.get_save_summary() if has_save else "No saved café yet"

	add_child(_slots)
	_slots.slot_loaded.connect(func(_slot: int) -> void: SceneManager.change_scene(SceneManager.CAFE))
	%LoadButton.disabled = not has_save
	%LoadButton.pressed.connect(func() -> void: _slots.open_mode("load"))
	%NewGameButton.pressed.connect(_on_new_game_pressed)
	_continue_button.pressed.connect(_on_continue_pressed)
	%SettingsButton.pressed.connect(func() -> void: _settings_panel.open())
	%CreditsButton.pressed.connect(func() -> void: _credits_panel.open())
	%ExitButton.pressed.connect(func() -> void: get_tree().quit())
	%ExitButton.visible = not OS.has_feature("web")  # A browser tab can't quit itself.
	%CancelNewButton.pressed.connect(_confirm_new_game.hide)
	%ConfirmNewButton.pressed.connect(_start_new_game)

	_show_key_art()
	AudioManager.wire_buttons(self)
	AudioManager.play_music("menu")
	_animate_in()


func _on_new_game_pressed() -> void:
	if SaveManager.has_save():
		_confirm_message.text = "Your autosave (%s) will be replaced by a new café. Saves in manual slots are kept." % SaveManager.get_save_summary()
		_confirm_new_game.show()
	else:
		_start_new_game()


func _start_new_game() -> void:
	_confirm_new_game.hide()
	SaveManager.start_new_game()
	SceneManager.change_scene(SceneManager.CAFE)


func _on_continue_pressed() -> void:
	if SaveManager.load_game():
		SceneManager.change_scene(SceneManager.CAFE)
	else:
		_continue_hint.text = "That save couldn't be read."
		_continue_button.disabled = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _confirm_new_game.visible:
		_confirm_new_game.hide()
		get_viewport().set_input_as_handled()


## The illustrated title screen (Suzanne behind the counter). Until that
## illustration exists, the live café scene plays behind the menu instead.
const KEY_ART := "res://assets/cg/title_suzene.png"


func _show_key_art() -> void:
	if not ResourceLoader.exists(KEY_ART):
		return
	var art := TextureRect.new()
	art.texture = load(KEY_ART)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI/Root.add_child(art)
	$UI/Root.move_child(art, 0)  # Behind the shade and the menu.


## Title fades up first, then the menu entries one after another.
func _animate_in() -> void:
	_title_block.modulate.a = 0.0
	var title_tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	title_tween.tween_property(_title_block, "modulate:a", 1.0, 1.4).set_delay(0.3)
	var delay := 0.9
	for child in _buttons.get_children():
		var item := child as Control
		item.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(item, "modulate:a", 1.0, 0.6).set_delay(delay)
		delay += 0.08
