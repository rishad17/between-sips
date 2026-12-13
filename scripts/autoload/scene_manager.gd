extends CanvasLayer
## SceneManager (autoload)
##
## Changes scenes with a soft fade through warm black.
## Usage: SceneManager.change_scene(SceneManager.CAFE)

const MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const CAFE := "res://scenes/cafe/cafe.tscn"

const FADE_OUT_TIME := 0.45
const FADE_IN_TIME := 0.7

var _fade: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.07, 0.045, 0.035)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	# Fade in from black when the game first opens.
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 0.0, 1.0).set_delay(0.15)


func is_busy() -> bool:
	return _busy


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP  # Block clicks during the fade.

	var fade_out := create_tween()
	fade_out.tween_property(_fade, "modulate:a", 1.0, FADE_OUT_TIME)
	await fade_out.finished

	get_tree().paused = false
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Could not change scene to %s (%s)" % [path, error_string(error)])
	# Give the new scene a couple of frames to build before revealing it.
	await get_tree().process_frame
	await get_tree().process_frame

	var fade_in := create_tween()
	fade_in.tween_property(_fade, "modulate:a", 0.0, FADE_IN_TIME)
	await fade_in.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
