class_name LatteArtGame
extends Control
## Latte art mini-game: hold the left mouse button and trace the faint
## pattern on the coffee to pour milk along it.
##
## Patterns: "heart", "leaf" (rosetta) and "tulip". The recipe chooses one with
## "visual": {"art_pattern": "leaf"}. Scoring is forgiving: covering most of
## the guide without spilling too much gives a perfect cup (and a tip), and any
## other result still makes a lovely drink.

signal finished(perfect: bool, message: String)

const CUP_RADIUS := 190.0
const STROKE_WIDTH := 22.0
const HIT_DISTANCE := 20.0    ## A guide point counts as covered within this distance.
const STRAY_DISTANCE := 34.0  ## Milk further than this from the guide counts as a spill.
const PERFECT_SCORE := 0.68
const AUTO_FINISH_COVERAGE := 0.95

var pattern := "heart"
var coffee_color := Color("8a5a36")
var milk_color := Color("f6ead6")
var running := false

var _guide: PackedVector2Array = []     ## Points along the pattern (relative to the cup centre).
var _covered: PackedByteArray = []
var _strokes: Array[PackedVector2Array] = []
var _pouring := false
var _time := 0.0
var _hit_distance := HIT_DISTANCE
var _stray_distance := STRAY_DISTANCE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(CUP_RADIUS * 2 + 70, CUP_RADIUS * 2 + 110)


func start(art_pattern: String, surface: Color) -> void:
	pattern = art_pattern if art_pattern in ["heart", "leaf", "tulip"] else "heart"
	coffee_color = surface
	_guide = _make_guide(pattern)
	_covered = PackedByteArray()
	_covered.resize(_guide.size())
	_covered.fill(0)
	_strokes.clear()
	_pouring = false
	running = true
	# The Steady Milk Pitcher upgrade makes pouring more forgiving.
	var steady := DecorState.has_upgrade("steady_pitcher")
	_hit_distance = HIT_DISTANCE * (1.35 if steady else 1.0)
	_stray_distance = STRAY_DISTANCE * (1.25 if steady else 1.0)
	queue_redraw()


## Share of the pattern covered with milk, 0..1.
func get_coverage() -> float:
	if _guide.is_empty():
		return 0.0
	var count := 0
	for c in _covered:
		count += c
	return float(count) / _guide.size()


## Share of poured milk that landed away from the pattern, 0..1.
func get_spill() -> float:
	var total := 0
	var stray := 0
	for stroke in _strokes:
		for point in stroke:
			total += 1
			if _distance_to_guide(point) > _stray_distance:
				stray += 1
	return float(stray) / total if total > 0 else 0.0


func get_score() -> float:
	return clampf(get_coverage() - get_spill(), 0.0, 1.0)


func has_poured() -> bool:
	return not _strokes.is_empty()


## Ends the pour and reports the result.
func finish() -> void:
	if not running:
		return
	running = false
	_pouring = false
	var perfect := get_score() >= PERFECT_SCORE
	var names := {"heart": "heart", "leaf": "rosetta leaf", "tulip": "tulip"}
	var message := ("A beautiful %s!" % names[pattern]) if perfect else ("A sweet, wobbly %s - made with care." % names[pattern])
	finished.emit(perfect, message)


## For automated tests: pours exactly along the guide.
func debug_trace_guide() -> void:
	_strokes.append(_guide.duplicate())
	_covered.fill(1)
	queue_redraw()


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _local(event.position).length() < CUP_RADIUS:
			_pouring = true
			_strokes.append(PackedVector2Array())
			AudioManager.play_sfx("pour", 0.1)
			_add_point(_local(event.position))
		elif not event.pressed:
			_pouring = false
			if get_coverage() >= AUTO_FINISH_COVERAGE:
				finish()
		accept_event()
	elif event is InputEventMouseMotion and _pouring:
		_add_point(_local(event.position))
		accept_event()


func _local(pos: Vector2) -> Vector2:
	return pos - size * 0.5


func _add_point(point: Vector2) -> void:
	if point.length() > CUP_RADIUS - 8:
		return
	var stroke: PackedVector2Array = _strokes.back()
	if not stroke.is_empty() and stroke[stroke.size() - 1].distance_to(point) < 3.0:
		return
	stroke.append(point)
	_strokes[_strokes.size() - 1] = stroke
	for i in _guide.size():
		if _covered[i] == 0 and _guide[i].distance_to(point) <= _hit_distance:
			_covered[i] = 1
	queue_redraw()


func _distance_to_guide(point: Vector2) -> float:
	var best := INF
	for g in _guide:
		best = minf(best, g.distance_squared_to(point))
	return sqrt(best)


# --- Patterns ----------------------------------------------------------------

func _make_guide(kind: String) -> PackedVector2Array:
	var raw := PackedVector2Array()
	match kind:
		"leaf":
			# Rosetta: side-to-side wiggles that shrink towards the top,
			# then one straight pull through the middle.
			var steps := 160
			for i in steps + 1:
				var t := float(i) / steps
				var y := lerpf(110.0, -105.0, t)
				var width := lerpf(95.0, 22.0, t)
				raw.append(Vector2(sin(t * PI * 13.0) * width, y))
			raw.append_array(_line(Vector2(0, -120), Vector2(0, 135)))
		"tulip":
			# Three stacked cups, largest at the bottom, and a short stem.
			for k in 3:
				var cy := 70.0 - k * 62.0
				var r := 78.0 - k * 16.0
				for i in 41:
					var a := lerpf(0.0, PI, float(i) / 40.0)
					raw.append(Vector2(cos(a) * r, cy + sin(a) * r * 0.55 - r * 0.2))
			raw.append_array(_line(Vector2(0, 110), Vector2(0, -120)))
		_:
			# Classic heart.
			for i in 181:
				var t := TAU * float(i) / 180.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				raw.append(Vector2(x, y + 2.0) * 7.0)
	return _resample(raw, 9.0)


func _line(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 21:
		out.append(a.lerp(b, float(i) / 20.0))
	return out


## Evenly spaced points, so every part of the pattern counts the same.
func _resample(points: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	var carry := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var length := a.distance_to(b)
		var d := spacing - carry
		while d <= length:
			out.append(a.lerp(b, d / length))
			d += spacing
		carry = length - (d - spacing)
	return out


# --- Drawing -----------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if running:
		queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	# Saucer and cup rim (top view).
	draw_circle(center + Vector2(0, 8), CUP_RADIUS + 34, Color(0, 0, 0, 0.12))
	draw_circle(center, CUP_RADIUS + 30, Color("f3ece0"))
	draw_arc(center, CUP_RADIUS + 30, 0, TAU, 96, Color("d8cbb8"), 3.0, true)
	draw_circle(center, CUP_RADIUS + 12, Color("fbf7f0"))
	# Coffee with a lighter crema ring.
	draw_circle(center, CUP_RADIUS, coffee_color.darkened(0.15))
	draw_circle(center, CUP_RADIUS - 12, coffee_color)
	draw_circle(center + Vector2(-30, -40), CUP_RADIUS * 0.55, Color(coffee_color.lightened(0.12), 0.35))
	# The guide: faint dots, gently pulsing, hidden where milk already covers it.
	var pulse := 0.35 + 0.15 * sin(_time * 3.0)
	for i in _guide.size():
		if _covered[i] == 0:
			draw_circle(center + _guide[i], 3.0, Color(1, 0.97, 0.9, pulse))
	# Poured milk.
	for stroke in _strokes:
		if stroke.size() == 1:
			draw_circle(center + stroke[0], STROKE_WIDTH * 0.5, milk_color)
			continue
		var shifted := PackedVector2Array()
		for p in stroke:
			shifted.append(center + p)
		draw_polyline(shifted, milk_color, STROKE_WIDTH, true)
		draw_circle(shifted[0], STROKE_WIDTH * 0.5, milk_color)
		draw_circle(shifted[shifted.size() - 1], STROKE_WIDTH * 0.5, milk_color)
	# Coverage meter under the cup.
	var bar := Rect2(center + Vector2(-120, CUP_RADIUS + 44), Vector2(240, 8))
	if bar.end.y < size.y:
		DrawKit.rounded_rect(self, bar, Color(0.35, 0.22, 0.14, 0.2), 4)
		DrawKit.rounded_rect(self, Rect2(bar.position, Vector2(bar.size.x * get_coverage(), bar.size.y)), Color("c99a5b"), 4)
