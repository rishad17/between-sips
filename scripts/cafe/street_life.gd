class_name StreetLife
extends Control
## People walking past the café window: the town outside feels alive.
##
## - In rain they carry umbrellas (in a few muted colours), in snow they wear
##   hats and scarves, on dry days some carry a bag.
## - Fewer people pass at night and in heavy rain.
## - They are soft silhouettes, tinted by the light outside, so they sit in the
##   painted-looking street instead of standing out from it.
##
## Placed between the outside view and the rain (CafeEnvironment adds it), so
## rain and the drops on the glass fall in front of them. It clips to the window.
## Drawn in code: this is placeholder art like the rest of the town outside.

const FEET_Y := 652.0          ## Feet just below the window bottom edge (local y).
const MAX_WALKERS := 4
const BASE_GAP := Vector2(3.5, 8.0)   ## Seconds between passers-by in the day.
const UMBRELLAS := [Color("8e3b3b"), Color("2f3e66"), Color("b08a3e"), Color("3f6b66"), Color("5e3d5c"), Color("26262c"), Color("c46d4f")]
const COATS := [Color("4b4a5e"), Color("6a5443"), Color("3c4a5a"), Color("5b5b52"), Color("704848"), Color("3e3a44")]
const SCARVES := [Color("c4524a"), Color("e0c07a"), Color("6f93b8"), Color("8db07a")]

## Set by CafeEnvironment.
var tint := Color("1d1f3b")      ## Colour of the nearest buildings (shadow colour).
var lights := 1.0                ## 0 = day, 1 = night.
var rain := 0.0                  ## 0 = dry, 0.6 = rain, 1 = heavy rain.
var snow := 0.0

var _walkers: Array[Dictionary] = []
var _next_spawn := 1.0


func _ready() -> void:
	position = CafeLayout.WINDOW_RECT.position
	size = CafeLayout.WINDOW_RECT.size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A couple of people already on their way, so the street is never empty at first.
	for i in 2:
		_spawn(randf_range(0.15, 0.85))


func set_atmosphere(values: Dictionary) -> void:
	for key in values:
		if key in self:
			set(key, values[key])


func get_walker_count() -> int:
	return _walkers.size()


func _process(delta: float) -> void:
	for i in range(_walkers.size() - 1, -1, -1):
		var w := _walkers[i]
		w.x += w.dir * w.speed * delta
		w.phase += delta * w.speed / 9.0
		if w.x < -80.0 or w.x > size.x + 80.0:
			_walkers.remove_at(i)
	_next_spawn -= delta
	if _next_spawn <= 0.0:
		var gap := randf_range(BASE_GAP.x, BASE_GAP.y)
		gap *= lerpf(1.0, 2.6, lights) * (1.0 + clampf(rain - 0.6, 0.0, 0.4) * 2.0)
		_next_spawn = gap
		if _walkers.size() < MAX_WALKERS:
			_spawn()
	queue_redraw()


## at: where along the street to start (0..1), or -1 to enter from one side.
func _spawn(at: float = -1.0) -> void:
	var dir := 1.0 if randf() < 0.5 else -1.0
	var x := (-60.0 if dir > 0 else size.x + 60.0) if at < 0.0 else at * size.x
	var walker := {
		"x": x, "dir": dir,
		"speed": randf_range(52.0, 78.0) * (1.15 if rain > 0.85 else 1.0),
		"scale": randf_range(0.88, 1.08),
		"phase": randf() * TAU,
		"coat": COATS.pick_random(),
		"umbrella": rain > 0.3 and randf() < 0.9,
		"umbrella_color": UMBRELLAS.pick_random(),
		"winter": snow > 0.3,
		"scarf": SCARVES.pick_random(),
		"bag": randf() < 0.35,
		"long_coat": randf() < 0.5,
		"depth": randf_range(0.0, 1.0),   ## 0 = near the glass, 1 = across the pavement.
	}
	_walkers.append(walker)


func _draw() -> void:
	# Farther walkers first.
	var order := _walkers.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth > b.depth)
	for w in order:
		_draw_walker(w)


## Colour of a piece of clothing as seen through the window: mostly the street's
## shadow colour, a little of its own colour by day.
func _shade(own: Color, w: Dictionary, own_amount: float = 0.45) -> Color:
	var amount := own_amount * lerpf(1.0, 0.45, lights) * lerpf(1.0, 0.7, w.depth)
	return tint.lightened(0.12).lerp(own, amount)


func _draw_walker(w: Dictionary) -> void:
	var s: float = w.scale * lerpf(1.0, 0.82, w.depth)
	var feet := Vector2(w.x, FEET_Y - w.depth * 14.0)
	var dir: float = w.dir
	var swing := sin(w.phase) * 0.38
	var bob := absf(cos(w.phase)) * 2.0 * s
	var hip := feet + Vector2(0, -50 * s - bob)
	var shoulder := feet + Vector2(0, -94 * s - bob)
	var head := feet + Vector2(dir * 2 * s, -106 * s - bob)
	var coat := _shade(w.coat, w)
	var skin := _shade(Color("c99a7a"), w, 0.3)
	var leg := tint.lightened(0.05)

	# Legs (striding).
	for side in [-1.0, 1.0]:
		var angle: float = swing * side
		var foot := hip + Vector2(sin(angle) * 52 * s * dir, cos(angle) * 50 * s)
		draw_line(hip, foot, leg, 6.0 * s, true)
		draw_line(foot, foot + Vector2(dir * 7 * s, 0), leg, 4.0 * s, true)
	# Coat.
	var hem := 34.0 if w.long_coat else 46.0
	draw_colored_polygon(PackedVector2Array([
		shoulder + Vector2(-11 * s, 0), shoulder + Vector2(11 * s, 0),
		feet + Vector2(15 * s, -hem * s - bob), feet + Vector2(-15 * s, -hem * s - bob),
	]), coat)
	DrawKit.ellipse(self, shoulder + Vector2(0, 2 * s), Vector2(12 * s, 6 * s), coat, 16)
	# Free arm swinging (the other one holds the umbrella or the bag).
	var arm_swing := -swing * 0.8
	var hand := shoulder + Vector2(sin(arm_swing) * 30 * s * dir, cos(arm_swing) * 40 * s)
	draw_line(shoulder + Vector2(-dir * 6 * s, 3 * s), hand + Vector2(-dir * 6 * s, 0), coat.darkened(0.12), 6.0 * s, true)
	# Head and neck.
	draw_line(shoulder, head + Vector2(0, 8 * s), skin, 5.0 * s, true)
	draw_circle(head, 9.5 * s, skin)
	DrawKit.dome(self, head + Vector2(-dir * 1.5 * s, -1 * s), Vector2(10.5 * s, 8 * s), tint.lightened(0.04), 16)
	if w.winter:
		var scarf := _shade(w.scarf, w, 0.7)
		draw_line(shoulder + Vector2(-9 * s, -3 * s), shoulder + Vector2(9 * s, -3 * s), scarf, 6.0 * s, true)
		draw_line(shoulder + Vector2(-dir * 6 * s, -2 * s), shoulder + Vector2(-dir * 14 * s, 18 * s), scarf, 4.0 * s, true)
		DrawKit.dome(self, head + Vector2(0, -3 * s), Vector2(11 * s, 10 * s), scarf, 16)
		draw_circle(head + Vector2(0, -14 * s), 3.5 * s, scarf.lightened(0.2))

	# Umbrellas come down once the rain stops (snow is fine either way).
	if w.umbrella and (rain > 0.12 or snow > 0.3):
		var grip := shoulder + Vector2(dir * 10 * s, 16 * s)
		var top := head + Vector2(dir * 4 * s, -38 * s)
		draw_line(grip, top + Vector2(0, 4 * s), tint.darkened(0.2), 2.5 * s, true)
		var canopy := _shade(w.umbrella_color, w, 0.8)
		DrawKit.dome(self, top + Vector2(0, 12 * s), Vector2(44 * s, 26 * s), canopy, 24)
		# Scalloped edge and a highlight.
		for i in 5:
			var cx := top.x + (-35.2 + i * 17.6) * s
			draw_arc(Vector2(cx, top.y + 12 * s), 8.8 * s, 0.0, PI, 8, canopy, 2.0 * s, true)
		draw_arc(top + Vector2(0, 12 * s), 30 * s, PI * 1.15, PI * 1.45, 10, Color(1, 1, 1, 0.12 + 0.1 * (1.0 - lights)), 3.0 * s, true)
		draw_line(top, top + Vector2(0, -6 * s), tint.darkened(0.2), 2.0 * s, true)
	else:
		var other_hand := shoulder + Vector2(-sin(arm_swing) * 30 * s * dir, cos(arm_swing) * 40 * s)
		draw_line(shoulder + Vector2(dir * 6 * s, 3 * s), other_hand + Vector2(dir * 6 * s, 0), coat.darkened(0.06), 6.0 * s, true)
		if w.bag:
			DrawKit.rounded_rect(self, Rect2(other_hand + Vector2(dir * 2 * s - 8 * s, 0), Vector2(16 * s, 14 * s)), _shade(Color("8a6a4a"), w), 3.0 * s)
