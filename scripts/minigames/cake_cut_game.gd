class_name CakeCutGame
extends Control
## "Cut a neat slice" mini-game for the cakes (cheesecake, chocolate cake,
## lemon drizzle).
##
##   Round cakes are seen from above with a couple of slices already gone. The
##   knife sweeps slowly back and forth from the cut edge; a dotted line shows
##   the ideal slice (an eighth of the cake). Click the cake, press the
##   button or Space to cut.
##   The lemon drizzle is a loaf: the knife slides along it instead, and the
##   dotted line marks a nice thick slice.
##
## A slice close to the dotted line is "perfect" (a tip). Thin or generous
## slices are still served - nothing is ever wasted or punished.
## Drawn in code (temporary placeholder art, like the rest of the brewing station).

signal finished(perfect: bool, message: String)

## Looks per food id (recipes.json "visual.food").
const STYLES := {
	"cheesecake": {"shape": "round", "top": Color("f6e7b8"), "side": Color("f1dca0"), "crust": Color("c9924f"),
		"topping": "berries", "accent": Color("b8324a")},
	"chocolate_cake": {"shape": "round", "top": Color("4a2416"), "side": Color("5e301c"), "crust": Color("3a1a0e"),
		"topping": "cherries", "accent": Color("d23a3a")},
	"lemon_cake": {"shape": "loaf", "top": Color("f6dd8a"), "side": Color("e9b85a"), "crust": Color("c98b3a"),
		"topping": "glaze", "accent": Color("fffaf0")},
}
const OUTLINE := Color("3a2418")
const PLATE := Color("fbf8f2")
## Round cakes: an eighth of the cake is ideal; the knife sweeps between these.
const ROUND_MIN := PI / 10.0
const ROUND_MAX := PI * 0.5
const ROUND_WINDOW := deg_to_rad(6.0)
## Loaf: slice thickness in pixels.
const LOAF_MIN := 22.0
const LOAF_MAX := 120.0
const LOAF_WINDOW := 8.0
const SWEEP_SPEED := 0.55  ## Back-and-forth cycles per second.
## Guests may ask for a thin or a big slice: the dotted line moves.
const ROUND_TARGETS := {"thin": PI / 6.0, "": PI / 4.0, "big": PI / 3.0}
const LOAF_TARGETS := {"thin": 42.0, "": 62.0, "big": 90.0}

var food := "cheesecake"
var slice_size := ""      ## "", "thin" or "big".
var running := false
var cut := -1.0           ## The chosen slice (angle or thickness) once cut; -1 before.
var _style: Dictionary = STYLES["cheesecake"]
var _phase := 0.0
var _lift := 0.0          ## 0..1: the cut slice slides out.


func _ready() -> void:
	custom_minimum_size = Vector2(560, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP


## food: "cheesecake", "chocolate_cake" or "lemon_cake" (anything else looks like cheesecake).
## size: "" (a normal slice), "thin" or "big".
func start(food_id: String, size: String = "") -> void:
	food = food_id if STYLES.has(food_id) else "cheesecake"
	slice_size = size if ROUND_TARGETS.has(size) else ""
	_style = STYLES[food]
	_phase = 0.0
	_lift = 0.0
	cut = -1.0
	running = true


func is_loaf() -> bool:
	return _style.shape == "loaf"


func get_action_text() -> String:
	return "Cut  (Space)"


## Where the knife is right now (angle for round cakes, thickness for the loaf).
func current_value() -> float:
	var t := 0.5 - 0.5 * cos(_phase * TAU)  # Smooth back and forth, 0..1.
	return lerpf(LOAF_MIN, LOAF_MAX, t) if is_loaf() else lerpf(ROUND_MIN, ROUND_MAX, t)


func target_value() -> float:
	return float(LOAF_TARGETS[slice_size]) if is_loaf() else float(ROUND_TARGETS[slice_size])


func window_value() -> float:
	return LOAF_WINDOW if is_loaf() else ROUND_WINDOW


func stop() -> void:
	if not running:
		return
	running = false
	cut = current_value()
	var difference := cut - target_value()
	var perfect := absf(difference) <= window_value()
	var message := ""
	if perfect:
		message = "A beautifully neat slice."
	elif difference < 0.0:
		message = "A dainty slice - still lovely."
	else:
		message = "A generous slice. Nobody will complain."
	AudioManager.play_sfx("cup_place", 0.05)
	var tween := create_tween()
	tween.tween_property(self, "_lift", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	finished.emit(perfect, message)


## For automated tests: cut right on the dotted line.
func debug_cut_on_target() -> void:
	# Find the phase where the knife is on the target.
	var t := inverse_lerp(LOAF_MIN, LOAF_MAX, target_value()) if is_loaf() else inverse_lerp(ROUND_MIN, ROUND_MAX, target_value())
	_phase = acos(1.0 - 2.0 * t) / TAU
	stop()


func _gui_input(event: InputEvent) -> void:
	if running and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		stop()
		accept_event()


func _process(delta: float) -> void:
	if running:
		_phase += delta * SWEEP_SPEED
	queue_redraw()


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	if is_loaf():
		_draw_loaf()
	else:
		_draw_round()
	var font := UITheme.font("body")
	var hint := "Cut on the dotted line for a perfect slice"
	draw_string(font, Vector2(0, size.y - 8), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(UITheme.BROWN_SOFT, 0.9))


## A round cake from slightly above: the top is an ellipse, with its side below.
func _draw_round() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.44)
	var r := Vector2(170, 118)
	var depth := 34.0
	# Plate and shadow.
	DrawKit.ellipse(self, c + Vector2(0, depth + 10), r + Vector2(46, 34), Color(0, 0, 0, 0.12), 48)
	DrawKit.ellipse(self, c + Vector2(0, depth + 4), r + Vector2(40, 30), PLATE, 48)
	draw_polyline(DrawKit.ellipse_points(c + Vector2(0, depth + 4), r + Vector2(40, 30), 48, 0.0, TAU), Color(OUTLINE, 0.25), 2.0, true)

	# The cake: everything except the gap where slices were already served
	# (from -90 degrees to the cut edge at 0 degrees, i.e. the top-right quarter).
	var edge := 0.0
	var slice_angle := cut if cut >= 0.0 else current_value()
	var remaining_from := edge
	var remaining_to := TAU - PI * 0.5
	# The slice being cut (from the edge to the knife) is drawn separately so it can lift out.
	var slice_offset := Vector2.ZERO
	if cut >= 0.0:
		var mid := edge + cut * 0.5
		slice_offset = Vector2(cos(mid), sin(mid) * 0.7) * 60.0 * _lift
		remaining_from = edge + cut
	_draw_wedge(c, r, depth, remaining_from, remaining_to, Vector2.ZERO)
	if cut >= 0.0:
		_draw_wedge(c, r, depth, edge, edge + cut, slice_offset)

	# Guide (dotted, the ideal cut) and the knife.
	if cut < 0.0:
		_dotted(c, c + _on_ellipse(r + Vector2(16, 12), edge + target_value()), Color("c0392b"))
		var tip := c + _on_ellipse(r + Vector2(30, 22), edge + slice_angle)
		_draw_knife(c - _on_ellipse(Vector2(20, 14), edge + slice_angle), tip)


## Part of the round cake between two angles (clockwise on screen).
func _draw_wedge(c: Vector2, r: Vector2, depth: float, from: float, to: float, offset: Vector2) -> void:
	var center := c + offset
	var steps := maxi(4, int((to - from) / TAU * 64.0))
	var top := PackedVector2Array([center])
	for i in steps + 1:
		top.append(center + _on_ellipse(r, lerpf(from, to, float(i) / steps)))
	# Side wall: only the parts that face the viewer (angles between 0 and PI).
	var side_from := clampf(from, 0.0, PI)
	var side_to := clampf(to, 0.0, PI)
	if side_to > side_from:
		var wall := PackedVector2Array()
		var n := maxi(2, int((side_to - side_from) / PI * 40.0))
		for i in n + 1:
			wall.append(center + _on_ellipse(r, lerpf(side_from, side_to, float(i) / n)))
		for i in range(n, -1, -1):
			wall.append(center + _on_ellipse(r, lerpf(side_from, side_to, float(i) / n)) + Vector2(0, depth))
		draw_colored_polygon(wall, _style.side)
		# Crust band at the bottom of the side.
		var crust := PackedVector2Array()
		for i in n + 1:
			crust.append(center + _on_ellipse(r, lerpf(side_from, side_to, float(i) / n)) + Vector2(0, depth - 9))
		for i in range(n, -1, -1):
			crust.append(center + _on_ellipse(r, lerpf(side_from, side_to, float(i) / n)) + Vector2(0, depth))
		draw_colored_polygon(crust, _style.crust)
		draw_polyline(wall, Color(OUTLINE, 0.7), 2.0, true)
	# Cut faces (the inside of the cake) at both straight edges, where visible.
	for angle in [from, to]:
		var outer := center + _on_ellipse(r, angle)
		var face := PackedVector2Array([center, outer, outer + Vector2(0, depth), center + Vector2(0, depth)])
		draw_colored_polygon(face, _style.side.darkened(0.08))
		draw_polyline(PackedVector2Array([center, outer, outer + Vector2(0, depth), center + Vector2(0, depth), center]), Color(OUTLINE, 0.6), 1.5, true)
	draw_colored_polygon(top, _style.top)
	_draw_topping(center, r, from, to)
	var outline := top.duplicate()
	outline.append(center)
	draw_polyline(outline, OUTLINE, 2.5, true)


func _draw_topping(center: Vector2, r: Vector2, from: float, to: float) -> void:
	match _style.topping:
		"berries":
			# A ring of berry sauce and blueberries.
			var count := 16
			for i in count:
				var a := (i + 0.5) * TAU / count
				if a < from or a > to:
					continue
				var p := center + _on_ellipse(r * 0.78, a)
				draw_circle(p, 9, _style.accent)
				draw_circle(p + Vector2(-3, -3), 2.5, Color(1, 1, 1, 0.5))
		"cherries":
			for i in 8:
				var a := (i + 0.5) * TAU / 8.0
				if a < from or a > to:
					continue
				var p := center + _on_ellipse(r * 0.8, a)
				DrawKit.ellipse(self, p + Vector2(0, 4), Vector2(14, 8), Color("fbf3e6"))
				draw_circle(p - Vector2(0, 4), 8, _style.accent)
				draw_circle(p - Vector2(3, 7), 2.4, Color(1, 1, 1, 0.55))
				draw_line(p - Vector2(0, 11), p - Vector2(-6, 22), Color("5f7f45"), 2.0, true)
			# Chocolate shavings.
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 26:
				var a := rng.randf_range(0.0, TAU)
				if a < from or a > to:
					continue
				var p := center + _on_ellipse(r * rng.randf_range(0.1, 0.6), a)
				draw_line(p, p + Vector2(7, 2), Color("7a4a2e"), 2.5, true)


func _draw_loaf() -> void:
	var body := Rect2(size.x * 0.5 - 220, size.y * 0.32, 440, 120)
	var depth := 46.0
	# Board.
	DrawKit.rounded_rect(self, Rect2(body.position + Vector2(-40, -24), body.size + Vector2(80, depth + 60)), Color("c99a64"), 16)
	DrawKit.rounded_rect(self, Rect2(body.position + Vector2(-40, -24), body.size + Vector2(80, depth + 60)), Color(0, 0, 0, 0), 16, Color(OUTLINE, 0.4), 2)
	var thickness := cut if cut >= 0.0 else current_value()
	var split := body.position.x + (cut if cut >= 0.0 else 0.0)
	# Main loaf (right of the cut).
	_draw_loaf_piece(Rect2(split, body.position.y, body.end.x - split, body.size.y), depth, Vector2.ZERO, cut >= 0.0)
	if cut >= 0.0:
		_draw_loaf_piece(Rect2(body.position.x, body.position.y, cut, body.size.y), depth, Vector2(-50.0 * _lift, 10.0 * _lift), true)
	else:
		var guide_x := body.position.x + target_value()
		_dotted(Vector2(guide_x, body.position.y - 18), Vector2(guide_x, body.end.y + depth + 14), Color("c0392b"))
		var knife_x := body.position.x + thickness
		_draw_knife(Vector2(knife_x, body.end.y + depth + 24), Vector2(knife_x, body.position.y - 40))


func _draw_loaf_piece(rect: Rect2, depth: float, offset: Vector2, cut_face: bool) -> void:
	if rect.size.x <= 1.0:
		return
	var r := Rect2(rect.position + offset, rect.size)
	# Front side and top.
	draw_rect(Rect2(r.position + Vector2(0, r.size.y), Vector2(r.size.x, depth)), _style.side)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y + depth - 10), Vector2(r.size.x, 10)), _style.crust)
	draw_rect(r, _style.top)
	# Glaze drips along the front edge.
	var x := r.position.x + 8.0
	var i := 0
	while x < r.end.x - 8.0:
		var drip := 8.0 + float(i % 3) * 7.0
		DrawKit.rounded_rect(self, Rect2(x, r.end.y - 4, 12, drip + 4), _style.accent, 6)
		x += 30.0
		i += 1
	# Glaze zigzag on top.
	var zig := PackedVector2Array()
	var zx := r.position.x + 10.0
	var up := true
	while zx < r.end.x - 10.0:
		zig.append(Vector2(zx, r.position.y + (18.0 if up else r.size.y - 18.0)))
		zx += 22.0
		up = not up
	if zig.size() > 1:
		draw_polyline(zig, Color(_style.accent, 0.95), 5.0, true)
	if cut_face:
		draw_line(r.position, r.position + Vector2(0, r.size.y + depth), OUTLINE, 2.0, true)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y + depth), OUTLINE, 2.0, true)
	draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y + depth)), OUTLINE, false, 2.5)


func _draw_knife(handle_end: Vector2, tip: Vector2) -> void:
	var dir := (tip - handle_end).normalized()
	var normal := Vector2(-dir.y, dir.x)
	var handle_len := 70.0
	var blade_start := handle_end + dir * handle_len
	# Blade (silver) with a bright edge, then the wooden handle.
	draw_colored_polygon(PackedVector2Array([blade_start + normal * 9, tip + normal * 2, tip - normal * 1, blade_start - normal * 7]), Color("d9dde2"))
	draw_line(blade_start - normal * 6, tip - normal * 1, Color(1, 1, 1, 0.9), 2.0, true)
	draw_polyline(PackedVector2Array([blade_start + normal * 9, tip + normal * 2, tip - normal * 1, blade_start - normal * 7, blade_start + normal * 9]), Color(OUTLINE, 0.8), 1.5, true)
	draw_line(handle_end, blade_start, Color("6b4530"), 16.0, true)
	draw_line(handle_end + normal * 3, blade_start + normal * 3, Color(1, 0.85, 0.65, 0.3), 3.0, true)


func _dotted(a: Vector2, b: Vector2, color: Color) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / maxf(length, 0.001)
	var d := 0.0
	while d < length:
		draw_line(a + dir * d, a + dir * minf(d + 9.0, length), Color(color, 0.85), 3.0, true)
		d += 17.0


static func _on_ellipse(r: Vector2, angle: float) -> Vector2:
	return Vector2(cos(angle) * r.x, sin(angle) * r.y)
