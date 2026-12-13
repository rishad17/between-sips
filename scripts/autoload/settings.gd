extends Node
## Settings (autoload)
##
## Player preferences: volumes, display options and dialogue text speed.
## Stored separately from the game save (user://settings.cfg) so they survive
## starting a new game.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const VOLUME_BUSES := ["Master", "Music", "SFX", "Ambient"]

var volumes := {
	"Master": 0.9,
	"Music": 0.7,
	"SFX": 0.8,
	"Ambient": 0.7,
}
var fullscreen := false
var show_fps := false
## Dialogue text speed: 0 slow, 1 normal, 2 fast, 3 instant.
var text_speed := 1
## Auto mode: seconds to wait after a line is fully shown (plus a little per character).
var auto_delay := 1.4

const TEXT_SPEED_NAMES := ["Slow", "Normal", "Fast", "Instant"]
const TEXT_SPEED_CPS := [26.0, 48.0, 95.0, 0.0]  ## Characters per second (0 = instant).


func _ready() -> void:
	# Web / non-Windows: swap the theme's Windows system fonts for the bundled look-alikes.
	UITheme.apply_bundled_fonts(ThemeDB.get_project_theme())
	load_settings()
	apply_audio()
	# On the web the page goes fullscreen on the first tap (see the Web preset's
	# head include), so the saved setting isn't applied at startup there.
	if not OS.has_feature("web"):
		apply_display()


func get_volume(bus_name: String) -> float:
	return volumes.get(bus_name, 1.0)


func set_volume(bus_name: String, value: float) -> void:
	volumes[bus_name] = clampf(value, 0.0, 1.0)
	apply_audio()
	settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_display()
	settings_changed.emit()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	settings_changed.emit()


func set_text_speed(value: int) -> void:
	text_speed = clampi(value, 0, TEXT_SPEED_CPS.size() - 1)
	settings_changed.emit()


## Characters per second for the typewriter effect (0 = show instantly).
func get_text_cps() -> float:
	return TEXT_SPEED_CPS[text_speed]


func apply_audio() -> void:
	for bus_name in VOLUME_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		if index == -1:
			continue
		var linear := get_volume(bus_name)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(index, linear <= 0.001)


func apply_display() -> void:
	var mode := DisplayServer.window_get_mode()
	if fullscreen and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func save_settings() -> void:
	var config := ConfigFile.new()
	for bus_name in VOLUME_BUSES:
		config.set_value("audio", bus_name, get_volume(bus_name))
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "show_fps", show_fps)
	config.set_value("dialogue", "text_speed", text_speed)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save settings (error %d)" % error)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return  # First launch: keep defaults.
	for bus_name in VOLUME_BUSES:
		volumes[bus_name] = clampf(float(config.get_value("audio", bus_name, get_volume(bus_name))), 0.0, 1.0)
	fullscreen = bool(config.get_value("display", "fullscreen", false))
	show_fps = bool(config.get_value("display", "show_fps", false))
	text_speed = clampi(int(config.get_value("dialogue", "text_speed", 1)), 0, TEXT_SPEED_CPS.size() - 1)
