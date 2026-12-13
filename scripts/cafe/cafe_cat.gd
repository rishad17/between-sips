class_name CafeCat
extends Node2D
## Hazel, the café cat, asleep on the window sill. She is mostly white with
## hazelnut-brown patches, which is where her name comes from.
##
## Small, cheap animation so the café feels lived-in:
##   - slow breathing, an ear twitch and a tail flick now and then;
##   - little "z"s drifting up while she sleeps;
##   - click her and she lifts her head, gives a sleepy "mrrp" and Suzanne
##     says something (cafe.gd listens to `clicked`).
##
## Temporary painted art (tools/paint_cat.py, anime style) is in
## res://assets/props/hazel.png (asleep) and, optionally,
## res://assets/props/hazel_awake.png. Both are drawn with their
## bottom-centre at this node's position + (0, 24). Without them, a simple
## code-drawn cat is shown instead.

signal clicked

const ART_ASLEEP := "res://assets/props/hazel.png"
const ART_AWAKE := "res://assets/props/hazel_awake.png"
const AWAKE_TIME := 3.5
## Hazel is drawn a little smaller than her art (80 %), shrinking toward her
## base on the sill so she still sits on it.
const DRAW_SCALE := 0.8
const BASE := Vector2(0, 24)
const FUR := Color("f6f1e8")     ## Mostly white...
const PATCH := Color("b07846")   ## ...with hazelnut-brown patches.
const CREAM := Color("ecd6b4")   ## Muzzle and chest.
const EYES := Color("8a8a3a")    ## Hazel (green-brown).
const OUTLINE := Color("4e3222")

var hovered := false
var _time := 0.0
var _awake := 0.0           ## Seconds left awake after a click.
var _tail_flick := 0.0      ## 0..1 while the tail tip moves.
var _ear_twitch := 0.0
var _next_flick := 5.0
var _next_twitch := 9.0
var _next_z := 2.0
var _zs: Array[Vector2] = []   ## x = age in seconds, y = sideways drift seed.
var _heart := -1.0          ## Age of the little heart after a click (-1 = none).
var _art_asleep: Texture2D
var _art_awake: Texture2D


func _ready() -> void:
	add_to_group("hoverable")
	if ResourceLoader.exists(ART_ASLEEP):
		_art_asleep = load(ART_ASLEEP)
	if ResourceLoader.exists(ART_AWAKE):
		_art_awake = load(ART_AWAKE)
	_next_flick = randf_range(3.0, 7.0)


func is_awake() -> bool:
	return _awake > 0.0


func get_hit_rect() -> Rect2:
	var full := Rect2(-70, -34, 130, 56)
	return Rect2(BASE + (full.position - BASE) * DRAW_SCALE, full.size * DRAW_SCALE)


## Wakes her for a moment (also used by tests and DevTools).
func wake() -> void:
	_awake = AWAKE_TIME
	_heart = 0.0
	AudioManager.play_sfx("cat_mrrp", 0.08)


func _process(delta: float) -> void:
	_time += delta
	# Only interactive where someone is listening (the café, not the title screen).
	var over := not clicked.get_connections().is_empty() \
			and get_hit_rect().grow(4).has_point(get_local_mouse_position())
	hovered = over
	_awake = maxf(_awake - delta, 0.0)
	_tail_flick = maxf(_tail_flick - delta / 0.7, 0.0)
	_ear_twitch = maxf(_ear_twitch - delta / 0.25, 0.0)
	_next_flick -= delta
	if _next_flick <= 0.0:
		_tail_flick = 1.0
		_next_flick = randf_range(4.0, 10.0)
	_next_twitch -= delta
	if _next_twitch <= 0.0:
		_ear_twitch = 1.0
		_next_twitch = randf_range(6.0, 15.0)
	if _heart >= 0.0:
		_heart += delta
		if _heart > 1.6:
			_heart = -1.0
	# Sleepy z's.
	for i in range(_zs.size() - 1, -1, -1):
		_zs[i].x += delta
		if _zs[i].x > 2.6:
			_zs.remove_at(i)
	_next_z -= delta
	if _next_z <= 0.0:
		_next_z = randf_range(2.2, 3.6)
		if not is_awake():
			_zs.append(Vector2(0.0, randf()))
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hovered:
		get_viewport().set_input_as_handled()
		clicked.emit()


func _draw() -> void:
	var art := _art_awake if is_awake() and _art_awake != null else _art_asleep
	if art != null:
		var breath := 1.0 + sin(_time * 2.2) * 0.012
		draw_set_transform(BASE, 0.0, Vector2(DRAW_SCALE, breath * DRAW_SCALE))
		draw_texture(art, Vector2(-art.get_width() * 0.5, -art.get_height()), Color(1.08, 1.06, 1.03) if hovered else Color.WHITE)
	# Everything below is drawn at DRAW_SCALE around her base (z's and heart too).
	draw_set_transform(BASE * (1.0 - DRAW_SCALE), 0.0, Vector2.ONE * DRAW_SCALE)
	if art == null:
		_draw_placeholder()
	_draw_zs()
	if _heart >= 0.0:
		var t := _heart / 1.6
		_draw_heart(Vector2(-44, -44 - t * 40), 7.0, Color(1.0, 0.55, 0.6, 1.0 - t))
	draw_set_transform(Vector2.ZERO)
	if hovered:
		var font := UITheme.font("body_bold")
		var text := "Hazel"
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		var rect := Rect2(Vector2(-text_size.x * 0.5 - 12, get_hit_rect().position.y - 44), text_size + Vector2(24, 10))
		DrawKit.rounded_rect(self, rect, Color(0.16, 0.105, 0.075, 0.92), 10)
		draw_string(font, rect.position + Vector2(12, text_size.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UITheme.CREAM)


func _draw_heart(center: Vector2, size: float, color: Color) -> void:
	draw_circle(center + Vector2(-size * 0.5, 0), size * 0.55, color)
	draw_circle(center + Vector2(size * 0.5, 0), size * 0.55, color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-size * 1.02, size * 0.15), center + Vector2(size * 1.02, size * 0.15), center + Vector2(0, size * 1.25),
	]), color)


func _draw_zs() -> void:
	var font := UITheme.font("body_bold")
	for z in _zs:
		var t := z.x / 2.6
		var pos := Vector2(-58 - t * 18 + sin(z.x * 2.0 + z.y * 6.0) * 5.0, -30 - t * 46)
		var alpha := sin(t * PI) * 0.75
		draw_string(font, pos, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 + t * 8), Color(0.98, 0.94, 0.86, alpha))


## Fallback: a white cat with hazelnut patches, curled up, head on her paws.
func _draw_placeholder() -> void:
	var lift := 1.06 if hovered else 1.0
	var fur := FUR * lift
	var patch := PATCH * lift
	var breath := sin(_time * 2.2) * 1.3
	DrawKit.ellipse(self, Vector2(4, 16), Vector2(54, 8), Color(0, 0, 0, 0.18))
	# Body, curled up (rises and falls as she breathes).
	DrawKit.ellipse(self, Vector2(0, -breath * 0.5), Vector2(48, 21 + breath * 0.5), fur, 36)
	DrawKit.ellipse(self, Vector2(14, -6 - breath * 0.6), Vector2(24, 12), patch, 24)
	DrawKit.ellipse(self, Vector2(-22, 8), Vector2(14, 8), CREAM * lift, 18)  # Cream chest.
	# Tail wrapped around the front; the tip lifts when it flicks.
	var flick := sin(_tail_flick * PI) * 10.0
	var tail := DrawKit.curve_points(Vector2(44, 6), Vector2(30, 30), Vector2(-30, 18 - flick), 14)
	draw_polyline(tail, patch, 9.0, true)
	draw_circle(tail[tail.size() - 1], 4.5, patch)
	# Head resting on her paws, lifted while she's awake.
	var raise := smoothstep(0.0, 1.0, clampf(minf(_awake, AWAKE_TIME - _awake) / 0.3, 0.0, 1.0))
	var head := Vector2(-44, -raise * 12.0)
	var ear := sin(_ear_twitch * PI) * 3.0
	DrawKit.ellipse(self, Vector2(-38, 13), Vector2(12, 6), fur)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-15, -8), head + Vector2(-12 - ear, -26 + ear), head + Vector2(-2, -13)]), fur)
	draw_colored_polygon(PackedVector2Array([head + Vector2(3, -13), head + Vector2(12, -26), head + Vector2(15, -6)]), patch)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-11, -11), head + Vector2(-11 - ear * 0.6, -20 + ear * 0.6), head + Vector2(-5, -13)]), Color("e8a8a0"))
	DrawKit.ellipse(self, head, Vector2(18, 15), fur, 28)
	DrawKit.ellipse(self, head + Vector2(5, -8), Vector2(11, 6), patch, 18)
	DrawKit.ellipse(self, head + Vector2(-0.5, 7), Vector2(8, 5), CREAM * lift, 16)  # Cream muzzle.
	if is_awake():
		# Half-open, sleepy eyes.
		for x in [-7.0, 6.0]:
			DrawKit.ellipse(self, head + Vector2(x, 1), Vector2(3.4, 2.2), EYES)
			draw_line(head + Vector2(x - 4, -1), head + Vector2(x + 4, -1), OUTLINE, 1.6, true)
	else:
		draw_arc(head + Vector2(-7, 1), 3.5, 0.15, PI - 0.15, 8, OUTLINE, 1.6, true)
		draw_arc(head + Vector2(6, 1), 3.5, 0.15, PI - 0.15, 8, OUTLINE, 1.6, true)
	draw_circle(head + Vector2(-0.5, 6.5), 1.6, Color("d9807a"))
	draw_line(head + Vector2(-12, 8), head + Vector2(-24, 6), Color(OUTLINE, 0.5), 1.0, true)
	draw_line(head + Vector2(11, 8), head + Vector2(23, 6), Color(OUTLINE, 0.5), 1.0, true)
