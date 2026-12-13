extends Node2D
## Warm lighting for the café: additive glow sprites and light cones.
## Cheap on integrated GPUs: a few blended sprites, no real-time 2D lights.
## CafeEnvironment calls set_levels() and set_sun() when time or weather changes.
##
## Sunbeams: on clear days, soft shafts of light fall through the window panes,
## strongest and most golden in the early morning and late afternoon. Their
## slant follows the sun through the day.

const WARM := Color(1.0, 0.72, 0.4)
const WARM_SOFT := Color(1.0, 0.62, 0.32)
const FLICKER_AMOUNT := 0.025

var _pendant_glows: Array[Sprite2D] = []
var _cones: Array[Polygon2D] = []
var _small_glows: Array[Sprite2D] = []
var _counter_wash: Sprite2D
var _daylight: Sprite2D
var _night := 1.0
var _time := 0.0
var _small_base := 0.45
var _beams: Array[Polygon2D] = []
var _sun := 0.0
var _sun_slant := 0.0
var _sparkles: LightSparkles


func _ready() -> void:
	# Cool daylight spilling in from the windows (strong by day, gone at night).
	_daylight = DrawKit.make_glow(Vector2(1360, 520), 820, Color(0.6, 0.7, 0.9, 0.0))
	add_child(_daylight)
	# Warm wash over the counter.
	_counter_wash = DrawKit.make_glow(Vector2(560, 800), 560, Color(WARM_SOFT, 0.2))
	add_child(_counter_wash)
	for bulb in CafeLayout.PENDANT_LAMPS:
		var cone := _make_cone(bulb + Vector2(0, 8))
		add_child(cone)
		_cones.append(cone)
		var glow := DrawKit.make_glow(bulb + Vector2(0, 10), 300, Color(WARM, 0.5))
		add_child(glow)
		_pendant_glows.append(glow)
		var core := DrawKit.make_glow(bulb + Vector2(0, 8), 70, Color(1.0, 0.85, 0.6, 0.8))
		add_child(core)
	for p in preload("res://scripts/cafe/hanging_decor.gd").string_light_positions():
		var glow := DrawKit.make_glow(p + Vector2(0, 3), 24, Color(1.0, 0.8, 0.45, 0.45))
		add_child(glow)
		_small_glows.append(glow)
	# One sunbeam per window pane (between the mullions), behind the lamp cones.
	var window := CafeLayout.WINDOW_RECT
	var edges := [window.position.x + 20.0, CafeLayout.MULLIONS[0].x, CafeLayout.MULLIONS[1].x, window.end.x - 20.0]
	for i in 3:
		var beam := Polygon2D.new()
		beam.material = DrawKit.additive_material()
		beam.set_meta("pane", Vector2(edges[i] + 14.0, edges[i + 1] - 14.0))
		add_child(beam)
		move_child(beam, 0)
		_beams.append(beam)
	# Anime-style star glints and dust motes in the lamplight (on top).
	_sparkles = LightSparkles.new()
	_sparkles.name = "Sparkles"
	add_child(_sparkles)
	set_levels(1.0, Color(0.5, 0.55, 0.8))
	set_sun(0.0, Color.WHITE, 0.0)


## night: 0 = bright day, 1 = dark evening. sky: colour of the light outside.
func set_levels(night: float, sky: Color) -> void:
	_night = night
	_daylight.modulate = Color(sky.lightened(0.3), (1.0 - night) * 0.22)
	_counter_wash.modulate.a = lerpf(0.1, 0.22, night)
	for cone in _cones:
		cone.modulate.a = lerpf(0.35, 1.0, night)
	_small_base = lerpf(0.15, 0.45, night)
	if _sparkles != null:
		_sparkles.strength = night


## strength: 0 = no sunbeams, 1 = full golden beams. slant: -1 = light falling
## toward the left (afternoon), 1 = toward the right (morning).
func set_sun(strength: float, color: Color, slant: float) -> void:
	_sun = strength
	_sun_slant = slant
	var top_y := CafeLayout.WINDOW_RECT.position.y + 70.0
	var floor_y := 1040.0
	var shift := lerpf(-420.0, 260.0, (slant + 1.0) * 0.5)
	for beam in _beams:
		var pane: Vector2 = beam.get_meta("pane")
		beam.visible = strength > 0.01
		beam.polygon = PackedVector2Array([
			Vector2(pane.x, top_y), Vector2(pane.y, top_y),
			Vector2(pane.y + shift, floor_y), Vector2(pane.x + shift, floor_y),
		])
		var bright := Color(color, 0.11 * strength)
		var faint := Color(color, 0.0)
		beam.vertex_colors = PackedColorArray([bright, bright, faint, faint])


func get_sun() -> float:
	return _sun


func _process(delta: float) -> void:
	# Gentle, almost unnoticeable flicker on the pendant lamps.
	_time += delta
	for i in _pendant_glows.size():
		var flicker := sin(_time * 2.3 + i * 1.7) * 0.5 + sin(_time * 5.1 + i) * 0.5
		_pendant_glows[i].modulate.a = lerpf(0.28, 0.5, _night) + flicker * FLICKER_AMOUNT
	# The fairy lights twinkle, each bulb at its own pace.
	for i in _small_glows.size():
		var twinkle := sin(_time * (1.1 + (i % 5) * 0.37) + i * 2.1)
		_small_glows[i].modulate.a = _small_base * (0.82 + 0.18 * twinkle)
	# Sunbeams breathe very slightly, like light through moving air.
	if _sun > 0.01:
		for i in _beams.size():
			_beams[i].modulate.a = 0.9 + 0.1 * sin(_time * 0.6 + i * 1.9)


func _make_cone(top: Vector2) -> Polygon2D:
	var cone := Polygon2D.new()
	cone.material = DrawKit.additive_material()
	var bottom_y := minf(top.y + 520, 1000)
	cone.polygon = PackedVector2Array([
		top + Vector2(-56, 0), top + Vector2(56, 0),
		Vector2(top.x + 250, bottom_y), Vector2(top.x - 250, bottom_y),
	])
	var light := Color(1.0, 0.75, 0.45, 0.16)
	cone.vertex_colors = PackedColorArray([light, light, Color(light, 0.0), Color(light, 0.0)])
	return cone
