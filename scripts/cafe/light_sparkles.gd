class_name LightSparkles
extends Node2D
## Anime-style sparkle on the café lights (added by CafeLighting):
##  - four-pointed star glints on the pendant lamp bulbs, slowly pulsing,
##  - little stars that blink on and off among the fairy lights,
##  - dust motes drifting slowly through the lamp light.
## Drawn with additive blending; about 60 small shapes, cheap on any GPU.

const GLINT := Color(1.0, 0.93, 0.78)
const MOTE_COUNT := 28

## 0 = bright day (sparkles faint), 1 = evening (sparkles clear).
var strength := 1.0

var _time := 0.0
var _string_bulbs: Array = []
var _motes: Array = []  ## Each: [position, drift speed, phase, size]


func _ready() -> void:
	material = DrawKit.additive_material()
	_string_bulbs = preload("res://scripts/cafe/hanging_decor.gd").string_light_positions()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in MOTE_COUNT:
		var lamp: Vector2 = CafeLayout.PENDANT_LAMPS[i % CafeLayout.PENDANT_LAMPS.size()]
		var pos := lamp + Vector2(rng.randf_range(-170, 170), rng.randf_range(40, 520))
		_motes.append([pos, rng.randf_range(4.0, 10.0), rng.randf() * TAU, rng.randf_range(1.2, 2.4)])


func _process(delta: float) -> void:
	_time += delta
	for mote in _motes:
		var pos: Vector2 = mote[0]
		pos.y -= mote[1] * delta
		pos.x += sin(_time * 0.4 + mote[2]) * 3.0 * delta
		if pos.y < 150.0:
			pos.y += 520.0
		mote[0] = pos
	queue_redraw()


func _draw() -> void:
	var s := lerpf(0.35, 1.0, strength)
	# Big glints on the pendant bulbs.
	for i in CafeLayout.PENDANT_LAMPS.size():
		var bulb: Vector2 = CafeLayout.PENDANT_LAMPS[i] + Vector2(0, 12)
		var pulse := 0.75 + 0.25 * sin(_time * 1.3 + i * 1.7)
		_star(bulb, 34.0 * pulse, Color(GLINT, 0.55 * s * pulse), _time * 0.05 + i)
	# Fairy lights: a few at a time flare into small stars.
	for i in _string_bulbs.size():
		var flare := sin(_time * (0.7 + (i % 7) * 0.13) + i * 2.4)
		if flare > 0.6:
			var k := (flare - 0.6) / 0.4
			_star(_string_bulbs[i] + Vector2(0, 3), 14.0 * k, Color(GLINT, 0.7 * k * s), 0.0)
	# Dust motes in the lamplight, fading in and out.
	for mote in _motes:
		var a := 0.5 + 0.5 * sin(_time * 0.9 + mote[2])
		draw_circle(mote[0], mote[3], Color(1.0, 0.86, 0.6, 0.22 * a * s))


## A four-pointed star: two thin crossing diamonds with a bright core.
func _star(center: Vector2, radius: float, color: Color, angle: float) -> void:
	if radius < 1.0 or color.a < 0.01:
		return
	var thin := radius * 0.12
	for arm in [0.0, PI * 0.5]:
		var dir := Vector2.RIGHT.rotated(angle + arm)
		var side := dir.orthogonal() * thin
		draw_colored_polygon(PackedVector2Array([
			center + dir * radius, center + side, center - dir * radius, center - side]), color)
	draw_circle(center, thin * 1.6, Color(1, 1, 1, color.a))
