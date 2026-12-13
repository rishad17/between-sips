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
## Graphics quality. AUTO (the default on phones) measures the frame rate and steps
## down a tier until the phone keeps up: flagships stay on High at 60 FPS, mid-range
## phones settle on Medium or Low. The PC defaults to High, exactly as before.
enum Graphics { AUTO, HIGH, MEDIUM, LOW }
const GRAPHICS_NAMES := ["Auto", "High", "Medium", "Low"]
var graphics: int = Graphics.AUTO if is_phone() else Graphics.HIGH
## The tier Auto settled on (0 High, 1 Medium, 2 Low), remembered between visits.
## auto_tier is saved as "auto_tier_v2": tiers picked before the art was baked
## (when phones were far slower) are thrown away and measured again.
var auto_tier := 0
## Phones: how sharp the page is drawn per tier (screen pixels per page pixel). PCs keep full sharpness on High.
const PHONE_PIXEL_RATIO := [2.0, 1.75, 1.5]
## Auto steps down when the average over a measuring window is below this.
const AUTO_MIN_FPS := 50.0
const AUTO_WARMUP := 6.0    ## Seconds to wait after starting or changing tier before measuring.
const AUTO_WINDOW := 5.0    ## Seconds per measurement.
var _auto_wait := AUTO_WARMUP
var _auto_time := 0.0
var _auto_frames := 0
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
	apply_graphics()


## True in a phone or tablet browser (and in a mobile build).
static func is_phone() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")


## The tier in use: 0 High, 1 Medium, 2 Low.
func get_graphics_tier() -> int:
	return auto_tier if graphics == Graphics.AUTO else graphics - Graphics.HIGH


func set_graphics(value: int) -> void:
	graphics = clampi(value, Graphics.AUTO, Graphics.LOW)
	if graphics == Graphics.AUTO:
		auto_tier = 0  # Measure again from the top.
	_auto_wait = AUTO_WARMUP
	apply_graphics()
	settings_changed.emit()


## Applies the tier: the café effects listen to settings_changed; on the web the
## page's drawing sharpness is set here (tools/web_head.html, __setPixelRatioCap).
func apply_graphics() -> void:
	Engine.max_fps = 0
	if not OS.has_feature("web"):
		return
	var tier := get_graphics_tier()
	var ratio: float = PHONE_PIXEL_RATIO[tier]
	if not is_phone() and tier == 0:
		ratio = 0.0  # PC browser on High: full sharpness, as before.
	JavaScriptBridge.eval("window.__setPixelRatioCap && window.__setPixelRatioCap(%s)" % ratio)


## Auto: measure the frame rate and step down a tier while the phone can't keep up.
func _process(delta: float) -> void:
	if graphics != Graphics.AUTO or not is_phone() or auto_tier >= PHONE_PIXEL_RATIO.size() - 1:
		return
	if delta > 0.5 or get_tree().paused or SceneManager.is_busy():
		_auto_wait = maxf(_auto_wait, 2.0)  # Tab hidden, loading or paused: not a fair sample.
		_auto_time = 0.0
		_auto_frames = 0
		return
	if _auto_wait > 0.0:
		_auto_wait -= delta
		return
	_auto_time += delta
	_auto_frames += 1
	if _auto_time < AUTO_WINDOW:
		return
	var fps := _auto_frames / _auto_time
	_auto_time = 0.0
	_auto_frames = 0
	if fps < AUTO_MIN_FPS:
		auto_tier += 1
		_auto_wait = AUTO_WARMUP
		print("[Graphics] %.0f FPS: auto quality -> %s" % [fps, GRAPHICS_NAMES[auto_tier + 1]])
		apply_graphics()
		settings_changed.emit()
		save_settings()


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
	config.set_value("display", "graphics", graphics)
	config.set_value("display", "auto_tier_v2", auto_tier)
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
	graphics = clampi(int(config.get_value("display", "graphics", graphics)), Graphics.AUTO, Graphics.LOW)
	auto_tier = clampi(int(config.get_value("display", "auto_tier_v2", 0)), 0, PHONE_PIXEL_RATIO.size() - 1)
	text_speed = clampi(int(config.get_value("dialogue", "text_speed", 1)), 0, TEXT_SPEED_CPS.size() - 1)
