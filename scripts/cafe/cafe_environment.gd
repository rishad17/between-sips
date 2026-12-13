extends Node2D
## CafeEnvironment
##
## The whole café backdrop as one reusable scene (used by the café and the main menu).
## Turns the time of day and the weather into sky colours, rain, snow,
## raindrops on the glass, lightning, window lights and lamp glow, people
## passing outside (street_life.gd), and starts the matching ambience.
##
## Weather changes blend smoothly over a few seconds (clouds roll in, the rain
## fades up) instead of switching instantly.

## When on, the scene follows GameState's clock and weather.
## When off (main menu), it shows the preview time and weather below.
@export var follow_game_state := true
@export_range(0.0, 24.0, 0.25) var preview_hour := 19.0
@export_enum("Sunny", "Cloudy", "Rainy", "Heavy Rain", "Snowy") var preview_weather := 2
@export var play_ambience := true
## Lightning flashes and thunder during heavy rain (off on the title screen).
@export var allow_lightning := true

## Seconds a weather change takes to blend in.
const WEATHER_BLEND_TIME := 6.0
const LIGHTNING_GAP := Vector2(25.0, 70.0)  ## Real seconds between flashes.

## How overcast each weather is (0 = clear, 1 = fully grey).
const CLOUD_COVER := [0.0, 0.45, 0.62, 0.8, 0.55]
## Sky gradient keyframes through the day: [hour, top colour, horizon colour].
const SKY_KEYS := [
	[0.0, Color("0b1026"), Color("27294a")],
	[5.0, Color("141a3a"), Color("3a3558")],
	[6.5, Color("5b6ea8"), Color("e8b89a")],
	[9.0, Color("3f8ce0"), Color("bfe2f6")],    # Anime-blue day sky.
	[15.5, Color("4a8fdc"), Color("f0e4cc")],
	[17.5, Color("4b4f9a"), Color("f2a079")],
	[19.0, Color("252a5c"), Color("7a5a86")],
	[21.0, Color("121838"), Color("3a3466")],
	[24.0, Color("0b1026"), Color("27294a")],
]

@onready var _outside = $OutsideView    # outside_view.gd
@onready var _rain: ColorRect = $Rain
@onready var _lighting = $Lighting      # cafe_lighting.gd

var _snow: ColorRect
var _drops: ColorRect
var _window_flash: ColorRect
var _room_flash: ColorRect
var _street: StreetLife
## Current (blending) and target weather amounts.
var _cloud := 0.62
var _rain_amount := 0.6     ## 0 = dry, 0.6 = rain, 1 = heavy rain
var _snow_amount := 0.0
var _target := {"cloud": 0.62, "rain": 0.6, "snow": 0.0}
var _hour := 19.0
var _weather := 2
var _next_lightning := 30.0
var _blend_timer := 0.0


func _ready() -> void:
	_setup_window_layers()
	if follow_game_state:
		GameState.time_changed.connect(_on_time_changed)
		GameState.weather_changed.connect(_on_weather_changed)
		apply_atmosphere(GameState.get_hour(), GameState.weather, true)
	else:
		apply_atmosphere(preview_hour, preview_weather, true)
	_next_lightning = randf_range(8.0, 20.0)
	Settings.settings_changed.connect(_apply_graphics_quality)
	_apply_graphics_quality()


## Graphics tiers (Settings.get_graphics_tier): High has every effect. Medium turns off
## the full-screen edge-smoothing pass. Low also skips the anime pass's outline search,
## keeping its cel bands and warm grade, so the café still looks like itself.
func _apply_graphics_quality() -> void:
	var tier: int = Settings.get_graphics_tier()
	var anime := get_node_or_null("AnimeLook") as CanvasItem
	if anime != null and anime.material is ShaderMaterial:
		(anime.material as ShaderMaterial).set_shader_parameter("lines_enabled", tier < 2)
	for node_name in ["SmoothBackBuffer", "SmoothEdges"]:
		var node := get_node_or_null(node_name) as CanvasItem
		if node != null:
			node.visible = tier < 1


## Builds the snow, glass-droplet and lightning layers over the window.
func _setup_window_layers() -> void:
	var window := CafeLayout.WINDOW_RECT
	_rain.position = window.position
	_rain.size = window.size
	(_rain.material as ShaderMaterial).set_shader_parameter("rect_size", window.size)
	_snow = _make_window_rect("Snow", "res://shaders/snow.gdshader")
	_window_flash = ColorRect.new()
	_window_flash.name = "LightningFlash"
	_window_flash.color = Color(0.85, 0.9, 1.0, 0.0)
	_window_flash.position = window.position
	_window_flash.size = window.size
	_window_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window_flash)
	_drops = _make_window_rect("WindowDrops", "res://shaders/window_drops.gdshader")
	# Order behind the interior: flash (lights up the sky), rain, snow, drops on the glass.
	move_child(_window_flash, _rain.get_index())
	move_child(_snow, _rain.get_index() + 1)
	move_child(_drops, _snow.get_index() + 1)
	# People passing outside, behind the rain.
	_street = StreetLife.new()
	_street.name = "StreetLife"
	add_child(_street)
	move_child(_street, _rain.get_index())
	# Faint flash over the whole room (drawn last).
	_room_flash = ColorRect.new()
	_room_flash.name = "RoomFlash"
	_room_flash.color = Color(0.8, 0.85, 1.0, 0.0)
	_room_flash.size = Vector2(1920, 1080)
	_room_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room_flash)


func _make_window_rect(node_name: String, shader_path: String) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.position = CafeLayout.WINDOW_RECT.position
	rect.size = CafeLayout.WINDOW_RECT.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	material.set_shader_parameter("rect_size", CafeLayout.WINDOW_RECT.size)
	rect.material = material
	add_child(rect)
	# Just above the rain, below the interior (so window frames stay in front).
	move_child(rect, _rain.get_index() + 1)
	return rect


func _process(delta: float) -> void:
	# Blend toward the target weather.
	var step := delta / WEATHER_BLEND_TIME
	var changed := false
	for key in ["cloud", "rain", "snow"]:
		var current: float = {"cloud": _cloud, "rain": _rain_amount, "snow": _snow_amount}[key]
		var value := move_toward(current, _target[key], step)
		if value != current:
			changed = true
			match key:
				"cloud": _cloud = value
				"rain": _rain_amount = value
				"snow": _snow_amount = value
	if changed:
		_blend_timer -= delta
		if _blend_timer <= 0.0:
			_blend_timer = 0.1
			_apply_visuals()
	if allow_lightning and follow_game_state and _rain_amount > 0.85:
		_next_lightning -= delta
		if _next_lightning <= 0.0:
			_next_lightning = randf_range(LIGHTNING_GAP.x, LIGHTNING_GAP.y)
			_lightning()


func _lightning() -> void:
	var tween := create_tween()
	for strength in [0.55, 0.0, 0.35, 0.0]:
		tween.tween_property(_window_flash, "color:a", strength, 0.06)
		tween.parallel().tween_property(_room_flash, "color:a", strength * 0.12, 0.06)
	tween.tween_property(_window_flash, "color:a", 0.0, 0.4)
	# Thunder follows a moment later.
	await get_tree().create_timer(randf_range(0.6, 1.8)).timeout
	AudioManager.play_sfx("thunder", 0.1)


func refresh() -> void:
	apply_atmosphere(GameState.get_hour(), GameState.weather)


func _on_time_changed(minute_of_day: int) -> void:
	# Light changes slowly; updating every 5 in-game minutes is plenty.
	if minute_of_day % 5 == 0:
		refresh()


func _on_weather_changed(_weather: int) -> void:
	refresh()


## Sets the time and weather to show. instant = no blending (scene start).
func apply_atmosphere(hour: float, weather: int, instant: bool = false) -> void:
	_hour = hour
	_weather = weather
	_target = {
		"cloud": CLOUD_COVER[weather],
		"rain": 1.0 if weather == GameState.Weather.HEAVY_RAIN else (0.6 if weather == GameState.Weather.RAINY else 0.0),
		"snow": 1.0 if weather == GameState.Weather.SNOWY else 0.0,
	}
	if instant:
		_cloud = _target.cloud
		_rain_amount = _target.rain
		_snow_amount = _target.snow
	_apply_visuals()
	if play_ambience:
		_update_ambience()


func _apply_visuals() -> void:
	var sky := _sample_sky(_hour)
	var darkness := _darkness(_hour)
	var cloud := _cloud
	var rain := _rain_amount
	var heavy := clampf((rain - 0.6) / 0.4, 0.0, 1.0)

	var grey_top := Color("5d6478").lerp(Color("161a2c"), darkness)
	var grey_bottom := Color("8a90a0").lerp(Color("2c2f48"), darkness)
	var top: Color = sky[0].lerp(grey_top, cloud)
	var bottom: Color = sky[1].lerp(grey_bottom, cloud)
	var lights := clampf(darkness + cloud * 0.35, 0.0, 1.0)

	_outside.set_atmosphere({
		"sky_top": top,
		"sky_bottom": bottom,
		"cloud_color": Color(top.lerp(bottom, 0.5).lightened(0.06), 0.2 + cloud * 0.3),
		"far_city": bottom.darkened(0.42).lerp(Color("2a2d4f"), 0.3),
		"near_city": top.darkened(0.55).lerp(Color("15172a"), 0.4),
		"street_color": top.darkened(0.62),
		"haze_color": bottom.lerp(Color("8a90a8"), 0.4).lerp(Color("dfe4ee"), _snow_amount * 0.4),
		"haze": 0.12 + cloud * 0.2 + rain * 0.3 + heavy * 0.1 + _snow_amount * 0.25,
		"lights_on": lights,
		"cumulus": clampf(1.0 - cloud * 1.8, 0.0, 1.0) * clampf(1.0 - darkness * 1.4, 0.0, 1.0),
	})

	_street.set_atmosphere({
		"tint": top.darkened(0.55).lerp(Color("15172a"), 0.4),
		"lights": lights,
		"rain": rain,
		"snow": _snow_amount,
	})

	_rain.visible = rain > 0.01
	var rain_material := _rain.material as ShaderMaterial
	rain_material.set_shader_parameter("intensity", lerpf(0.6, 0.95, heavy))
	rain_material.set_shader_parameter("opacity", lerpf(0.48, 0.62, heavy) * clampf(rain / 0.6, 0.0, 1.0))
	rain_material.set_shader_parameter("speed", lerpf(1.0, 1.25, heavy))
	rain_material.set_shader_parameter("wind", lerpf(0.12, 0.2, heavy))
	rain_material.set_shader_parameter("rain_color", Color("d4defc").lerp(bottom.lightened(0.5), 0.25))

	_drops.visible = rain > 0.01
	(_drops.material as ShaderMaterial).set_shader_parameter("amount", clampf(rain, 0.0, 1.0))
	(_drops.material as ShaderMaterial).set_shader_parameter("opacity", lerpf(0.55, 0.75, darkness))
	_snow.visible = _snow_amount > 0.01
	(_snow.material as ShaderMaterial).set_shader_parameter("amount", _snow_amount)

	_lighting.set_levels(lights, bottom)
	var sun := _sun_strength(_hour) * clampf(1.0 - cloud * 1.6, 0.0, 1.0)
	var golden := _golden(_hour)
	_lighting.set_sun(sun, Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.72, 0.42), golden), clampf((13.0 - _hour) / 6.0, -1.0, 1.0))


func _update_ambience() -> void:
	match int(_target.rain * 10):
		10:
			AudioManager.play_ambient("rain_heavy")
		6:
			AudioManager.play_ambient("rain_light")
		_:
			AudioManager.stop_ambient()
	# Soft café murmur underneath, whatever the weather.
	AudioManager.play_room("cafe_murmur")


## How strong the sunbeams are by the hour (before clouds): faint at midday,
## strongest in the early morning and late afternoon, none at night.
func _sun_strength(hour: float) -> float:
	var day := 1.0 - _darkness(hour)
	return clampf(maxf(day * 0.35, _golden(hour)) * day * 1.2, 0.0, 1.0)


## 1 in the golden hours (around 7:30 and 17:30), 0 at midday.
func _golden(hour: float) -> float:
	var morning := exp(-pow((hour - 7.6) / 1.3, 2.0))
	var evening := exp(-pow((hour - 17.4) / 1.4, 2.0))
	return clampf(maxf(morning, evening), 0.0, 1.0)


## 0 during the bright middle of the day, 1 at night, smooth at dawn and dusk.
func _darkness(hour: float) -> float:
	if hour < 5.0 or hour >= 20.5:
		return 1.0
	if hour < 7.5:
		return 1.0 - smoothstep(5.0, 7.5, hour)
	if hour < 16.0:
		return 0.0
	return smoothstep(16.0, 20.5, hour)


func _sample_sky(hour: float) -> Array:
	for i in SKY_KEYS.size() - 1:
		var a: Array = SKY_KEYS[i]
		var b: Array = SKY_KEYS[i + 1]
		if hour >= a[0] and hour <= b[0]:
			var t := inverse_lerp(a[0], b[0], hour)
			return [(a[1] as Color).lerp(b[1], t), (a[2] as Color).lerp(b[2], t)]
	return [SKY_KEYS[0][1], SKY_KEYS[0][2]]
