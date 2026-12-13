class_name DecorItem
extends Node2D
## One piece of decoration, drawn from its catalogue entry (furniture.json).
##
## The node's origin is the item's bottom-centre (where it touches the floor,
## counter, sill or - for wall items - its lower edge).
##
## Placeholder art: each "kind" is drawn in code below. To use painted art,
## add "art": "res://assets/furniture/<file>.png" to the item in
## furniture.json - the PNG is drawn bottom-centred instead (see ART_ASSETS.md).
##
## Y-sorting: seating is drawn slightly "behind" its real position (sort_lift)
## so a guest sitting on it appears in front of the chair.

const SEATING_LIFT := 120.0
const WOOD := Color("6b4430")
const WOOD_DARK := Color("3f2619")
const WOOD_LIGHT := Color("9a6a46")
const BRASS := Color("c79a52")
const CREAM := Color("f3e8d6")

var item := {}
var flip := false
var uid := -1
var ghost_tint := Color.WHITE  ## Used by decoration mode for the placement preview.
var highlight := false
var _art: Texture2D
var _glow: Sprite2D
var _lift := 0.0


func setup(item_data: Dictionary, flipped: bool = false) -> void:
	item = item_data
	flip = flipped
	_lift = SEATING_LIFT if item.has("seats") else 0.0
	set_process(item.get("kind", "") in ["record_player", "clock"])
	var art_path: String = item.get("art", "")
	_art = load(art_path) if not art_path.is_empty() and ResourceLoader.exists(art_path) else null
	if _glow != null:
		_glow.queue_free()
		_glow = null
	if item.has("glow"):
		var g: Array = item.glow
		_glow = DrawKit.make_glow(Vector2(g[0], g[1]), float(g[2]), Color(1.0, 0.72, 0.38, 0.5))
		add_child(_glow)
		_update_glow()
		if not GameState.time_changed.is_connected(_on_time_changed):
			GameState.time_changed.connect(_on_time_changed)
	queue_redraw()


## Places the node so y-sorting works: `base` is the real bottom-centre.
func set_base(base: Vector2) -> void:
	position = base - Vector2(0, _lift)


func get_base() -> Vector2:
	return position + Vector2(0, _lift)


## Rectangle covered by the item, in parent coordinates.
func get_world_rect() -> Rect2:
	return get_rect_at(get_base(), item)


static func get_rect_at(base: Vector2, item_data: Dictionary) -> Rect2:
	var s: Array = item_data.get("size", [80, 80])
	return Rect2(base.x - float(s[0]) * 0.5, base.y - float(s[1]), float(s[0]), float(s[1]))


func _on_time_changed(_minute: int) -> void:
	_update_glow()


func _update_glow() -> void:
	if _glow == null:
		return
	var hour := GameState.get_hour()
	var night := clampf(inverse_lerp(16.5, 19.5, hour), 0.0, 1.0) if hour > 12.0 else clampf(inverse_lerp(7.5, 5.5, hour), 0.0, 1.0)
	_glow.modulate.a = 0.25 + 0.5 * night
	_glow.position = Vector2(-item.glow[0] if flip else item.glow[0], item.glow[1] + _lift)


func _draw() -> void:
	draw_set_transform(Vector2(0, _lift), 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	if highlight:
		var s: Array = item.get("size", [80, 80])
		DrawKit.rounded_rect(self, Rect2(-float(s[0]) * 0.5 - 8, -float(s[1]) - 8, float(s[0]) + 16, float(s[1]) + 16), Color(1, 0.85, 0.5, 0.18), 12)
	if _art != null:
		draw_texture(_art, Vector2(-_art.get_width() * 0.5, -_art.get_height()), ghost_tint)
		return
	var accent := Color(item.get("color", "#a8644e"))
	match item.get("kind", ""):
		"round_table": _round_table()
		"square_table": _square_table()
		"chair": _chair(accent)
		"rattan_chair": _rattan_chair(accent)
		"armchair": _armchair(accent)
		"sofa": _sofa(accent)
		"floor_lamp": _floor_lamp()
		"lantern": _lantern()
		"candles": _candles()
		"monstera": _monstera()
		"fern_stand": _fern_stand()
		"succulents": _succulents()
		"vase": _vase()
		"clock": _clock()
		"mirror": _mirror()
		"garland": _garland()
		"painting_sea": _painting_sea()
		"painting_city": _painting_city()
		"bookshelf": _bookshelf()
		"wall_shelf": _wall_shelf()
		"cake_stand": _cake_stand()
		"record_player": _record_player()
		"jars": _jars()
		"mika_painting": _mika_painting()
		"sheet_music": _sheet_music()
		"desk_plant": _desk_plant()
		"tea_tin": _tea_tin()
		"herb_pots": _herb_pots()
		"bunting": _bunting()
		"desk_lamp": _desk_lamp()
		"umbrella_stand": _umbrella_stand()
		"easel": _easel()
		"paper_cranes": _paper_cranes()
		"book_stack": _book_stack()
		_:
			var s: Array = item.get("size", [80, 80])
			DrawKit.rounded_rect(self, Rect2(-float(s[0]) * 0.5, -float(s[1]), float(s[0]), float(s[1])), _c(Color("8a654a")), 8)


## Applies the ghost tint (placement preview) to a colour.
func _c(color: Color) -> Color:
	return color * ghost_tint


func _shadow(width: float) -> void:
	DrawKit.ellipse(self, Vector2(0, 0), Vector2(width * 0.5, 9), _c(Color(0, 0, 0, 0.28)), 24)


# --- Tables ----------------------------------------------------------------

func _round_table() -> void:
	_shadow(100)
	DrawKit.hgrad_rect(self, Rect2(-8, -96, 16, 90), _c(WOOD.lightened(0.1)), _c(WOOD_DARK))
	DrawKit.ellipse(self, Vector2(0, -4), Vector2(40, 8), _c(WOOD_DARK))
	DrawKit.ellipse(self, Vector2(0, -98), Vector2(60, 14), _c(WOOD_DARK), 32)
	DrawKit.ellipse(self, Vector2(0, -104), Vector2(60, 14), _c(Color("c9b59a")), 32)
	DrawKit.ellipse(self, Vector2(-12, -107), Vector2(30, 6), _c(Color(1, 1, 1, 0.18)), 24)


func _square_table() -> void:
	_shadow(150)
	for x in [-62.0, 58.0]:
		DrawKit.hgrad_rect(self, Rect2(x, -86, 8, 86), _c(WOOD), _c(WOOD_DARK))
	draw_colored_polygon(PackedVector2Array([Vector2(-75, -92), Vector2(75, -92), Vector2(68, -104), Vector2(-68, -104)]), _c(WOOD_LIGHT))
	DrawKit.vgrad_rect(self, Rect2(-75, -92, 150, 10), _c(WOOD), _c(WOOD_DARK))
	draw_line(Vector2(-60, -100), Vector2(30, -100), _c(Color(1, 1, 1, 0.12)), 2.0)


# --- Seating ---------------------------------------------------------------

func _chair(cushion: Color) -> void:
	var seat := Vector2(0, -100)
	_shadow(90)
	for offset in [-30.0, 30.0]:
		draw_line(seat + Vector2(offset, 6), Vector2(offset * 1.12, 0), _c(WOOD_DARK), 6.0, true)
	draw_line(Vector2(-34, -100), Vector2(-42, -212), _c(WOOD), 7.0, true)
	draw_arc(Vector2(-30, -190), 18, PI * 0.6, PI * 1.6, 12, _c(WOOD), 6.0, true)
	for s in 3:
		draw_line(Vector2(-36 - s * 2, -130 - s * 26), Vector2(-28 - s * 2, -130 - s * 26), _c(WOOD_LIGHT), 4.0)
	DrawKit.rounded_rect(self, Rect2(-42, -104, 84, 14), _c(WOOD), 5.0)
	DrawKit.rounded_rect(self, Rect2(-38, -114, 76, 14), _c(cushion), 7.0)


func _rattan_chair(tone: Color) -> void:
	_shadow(96)
	for offset in [-34.0, 34.0]:
		draw_line(Vector2(offset * 0.8, -96), Vector2(offset, 0), _c(tone.darkened(0.35)), 5.0, true)
	# Rounded woven back.
	var back := DrawKit.ellipse_points(Vector2(-6, -150), Vector2(46, 52), 24)
	draw_colored_polygon(back, _c(tone))
	for i in 6:
		draw_arc(Vector2(-6, -150), 10 + i * 7, 0, TAU, 20, _c(tone.darkened(0.18)), 1.5, true)
	DrawKit.rounded_rect(self, Rect2(-46, -104, 92, 16), _c(tone.darkened(0.1)), 7.0)
	DrawKit.rounded_rect(self, Rect2(-40, -114, 80, 14), _c(Color("efe4d0")), 7.0)


func _armchair(fabric: Color) -> void:
	_shadow(130)
	for x in [-50.0, 46.0]:
		draw_rect(Rect2(x, -16, 6, 16), _c(WOOD_DARK))
	DrawKit.rounded_rect(self, Rect2(-56, -150, 112, 96), _c(fabric.darkened(0.15)), 22.0)  # back
	DrawKit.rounded_rect(self, Rect2(-62, -86, 124, 72), _c(fabric), 16.0)                  # base
	DrawKit.rounded_rect(self, Rect2(-46, -98, 92, 24), _c(fabric.lightened(0.12)), 10.0)  # cushion
	for x in [-66.0, 40.0]:
		DrawKit.rounded_rect(self, Rect2(x, -108, 26, 70), _c(fabric.darkened(0.05)), 12.0)  # arms
	draw_line(Vector2(-40, -140), Vector2(30, -140), _c(Color(1, 1, 1, 0.1)), 3.0)


func _sofa(fabric: Color) -> void:
	_shadow(230)
	for x in [-100.0, 94.0]:
		draw_rect(Rect2(x, -14, 6, 14), _c(WOOD_DARK))
	DrawKit.rounded_rect(self, Rect2(-106, -148, 212, 90), _c(fabric.darkened(0.18)), 24.0)
	DrawKit.rounded_rect(self, Rect2(-112, -84, 224, 70), _c(fabric), 16.0)
	for x in [-96.0, 4.0]:
		DrawKit.rounded_rect(self, Rect2(x, -98, 92, 24), _c(fabric.lightened(0.12)), 10.0)
	for x in [-118.0, 92.0]:
		DrawKit.rounded_rect(self, Rect2(x, -110, 28, 76), _c(fabric.darkened(0.06)), 13.0)
	# Buttons on the backrest.
	for i in 4:
		draw_circle(Vector2(-66 + i * 44, -122), 3.0, _c(fabric.darkened(0.35)))


# --- Lamps -----------------------------------------------------------------

func _floor_lamp() -> void:
	_shadow(70)
	DrawKit.ellipse(self, Vector2(0, -4), Vector2(28, 7), _c(BRASS.darkened(0.3)))
	draw_line(Vector2(0, -6), Vector2(0, -206), _c(BRASS), 5.0, true)
	# Lamp shade, wider at the bottom.
	draw_colored_polygon(PackedVector2Array([Vector2(-36, -204), Vector2(36, -204), Vector2(24, -248), Vector2(-24, -248)]), _c(Color("f0d9b0")))
	DrawKit.ellipse(self, Vector2(0, -204), Vector2(36, 5), _c(Color(1.0, 0.85, 0.55, 0.9)))


func _lantern() -> void:
	draw_line(Vector2(0, -76), Vector2(0, -64), _c(WOOD_DARK), 2.0)
	DrawKit.ellipse(self, Vector2(0, -36), Vector2(24, 30), _c(Color("f1dcb6")), 24)
	for i in 4:
		var y := -58 + i * 14
		draw_line(Vector2(-20 + absf(i - 1.5) * 4, y), Vector2(20 - absf(i - 1.5) * 4, y), _c(Color(0.6, 0.4, 0.25, 0.35)), 1.5)
	DrawKit.ellipse(self, Vector2(0, -36), Vector2(12, 16), _c(Color(1.0, 0.85, 0.5, 0.55)), 16)
	draw_rect(Rect2(-12, -6, 24, 6), _c(WOOD_DARK))


func _candles() -> void:
	DrawKit.ellipse(self, Vector2(0, -3), Vector2(36, 6), _c(Color("8a6a55")))
	var heights := [30.0, 42.0, 24.0]
	for i in 3:
		var x := -20.0 + i * 20.0
		DrawKit.rounded_rect(self, Rect2(x - 7, -heights[i] - 4, 14, heights[i]), _c(CREAM), 4.0)
		DrawKit.ellipse(self, Vector2(x, -heights[i] - 12), Vector2(3.5, 7), _c(Color("ffcf70")), 10)


# --- Plants ----------------------------------------------------------------

func _pot(width: float, height: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-width * 0.5, -height), Vector2(width * 0.5, -height), Vector2(width * 0.38, 0), Vector2(-width * 0.38, 0)]), _c(color))
	draw_rect(Rect2(-width * 0.54, -height - 8, width * 1.08, 10), _c(color.lightened(0.12)))


func _monstera() -> void:
	_shadow(100)
	var leaf_color := Color("3f6b3a")
	var angles := [-2.3, -1.9, -1.5, -1.15, -0.8, -2.6, -0.5]
	for i in angles.size():
		var length := 70.0 + (i % 3) * 18.0
		var base := Vector2(0, -66)
		var tip := base + Vector2.RIGHT.rotated(angles[i]) * length
		draw_line(base, tip, _c(Color("4d6b35")), 2.5, true)
		DrawKit.leaf(self, tip - Vector2.RIGHT.rotated(angles[i]) * 18, angles[i], 46, 34, _c(leaf_color.lightened((i % 3) * 0.08)))
	_pot(64, 62, Color("d8c8ae"))


func _fern_stand() -> void:
	_shadow(70)
	for x in [-22.0, 22.0]:
		draw_line(Vector2(x * 0.6, -80), Vector2(x, 0), _c(WOOD_DARK), 4.0, true)
	DrawKit.rounded_rect(self, Rect2(-30, -84, 60, 8), _c(WOOD), 3.0)
	for i in 11:
		var angle := -PI + 0.15 + i * (PI - 0.3) / 10.0
		var start := Vector2(0, -112)
		var tip := start + Vector2.RIGHT.rotated(angle) * (56.0 + 10 * sin(i * 1.7))
		tip.y += 26
		DrawKit.leaf(self, start, start.angle_to_point(tip), start.distance_to(tip), 12, _c(Color("5f8a45").lightened((i % 2) * 0.1)))
	_pot_at(Vector2(0, -84), 46, 32, Color("b46a4a"))


func _pot_at(base: Vector2, width: float, height: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([base + Vector2(-width * 0.5, -height), base + Vector2(width * 0.5, -height), base + Vector2(width * 0.38, 0), base + Vector2(-width * 0.38, 0)]), _c(color))


func _succulents() -> void:
	for i in 3:
		var x := -26.0 + i * 26.0
		_pot_at(Vector2(x, 0), 22, 18, [Color("e6d6bf"), Color("b46a4a"), Color("7d8c95")][i])
		for p in 5:
			DrawKit.leaf(self, Vector2(x, -18), -PI * 0.5 + (p - 2) * 0.5, 16 + (p % 2) * 4, 8, _c(Color("7fa56a").lightened(p * 0.03)))


func _vase() -> void:
	DrawKit.rounded_rect(self, Rect2(-11, -40, 22, 40), _c(Color(0.78, 0.88, 0.92, 0.6)), 9.0)
	var stems := [Vector2(-16, -82), Vector2(2, -90), Vector2(16, -76)]
	var petals := [Color("f6d1cb"), Color("fff2e0"), Color("f0b8a8")]
	for i in 3:
		draw_line(Vector2(0, -36), stems[i], _c(Color("5f7f45")), 2.0, true)
		for p in 5:
			draw_circle(stems[i] + Vector2.UP.rotated(p * TAU / 5.0) * 5.0, 4.5, _c(petals[i]))
		draw_circle(stems[i], 3.0, _c(Color("e8b45c")))


func _desk_plant() -> void:
	_pot_at(Vector2.ZERO, 40, 30, Color("4a6a7a"))
	draw_line(Vector2(0, -30), Vector2(-4, -62), _c(Color("5a4030")), 4.0, true)
	draw_line(Vector2(-3, -50), Vector2(14, -70), _c(Color("5a4030")), 3.0, true)
	for spot in [Vector2(-10, -72), Vector2(8, -80), Vector2(20, -70), Vector2(-2, -86), Vector2(-18, -64)]:
		DrawKit.ellipse(self, spot, Vector2(14, 10), _c(Color("5f8f4a")), 14)
		DrawKit.ellipse(self, spot + Vector2(-3, -3), Vector2(7, 4), _c(Color("8fbf6a")), 10)


## Mum's herbs: rosemary, mint and basil in a long terracotta trough.
func _herb_pots() -> void:
	DrawKit.rounded_rect(self, Rect2(-54, -26, 108, 26), _c(Color("b46a4a")), 4.0)
	draw_rect(Rect2(-54, -26, 108, 5), _c(Color("c98262")))
	for i in 3:
		var x := -34.0 + i * 34.0
		var green: Color = [Color("6f8f5a"), Color("7fae6a"), Color("5f9a4a")][i]
		for p in 7:
			DrawKit.leaf(self, Vector2(x, -24), -PI * 0.5 + (p - 3) * 0.32, 22 + (p % 3) * 8, 7, _c(green.lightened(p * 0.02)))
	# Little chalk labels.
	for i in 3:
		draw_rect(Rect2(-42 + i * 34, -16, 16, 8), _c(Color("3a3a36")))


## Opening-day bunting: small cloth flags on a string.
func _bunting() -> void:
	var points := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		points.append(Vector2(-100 + t * 200, -58 + sin(t * PI) * 26))
	draw_polyline(points, _c(Color("8a6a4a")), 2.0, true)
	var colors := [Color("d9a6a0"), Color("e9d6a8"), Color("a8c0b0"), Color("c9b4d6"), Color("f0c890")]
	for i in range(1, 20, 2):
		var p := points[i]
		draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0), p + Vector2(0, 20)]), _c(colors[(i / 2) % colors.size()]))


## Emilia's gift: paper cranes folded from old receipts, hanging on a string.
func _paper_cranes() -> void:
	draw_line(Vector2(-90, -100), Vector2(90, -100), _c(Color("8a6a4a")), 2.0, true)
	var paper := [Color("f6f1e6"), Color("efe6d2"), Color("f3ece0"), Color("e9dfca"), Color("f6f1e6")]
	for i in 5:
		var x := -72.0 + i * 36.0
		var y := -62.0 + (i % 2) * 14.0
		draw_line(Vector2(x, -100), Vector2(x, y - 12), _c(Color(0.55, 0.45, 0.35, 0.8)), 1.0, true)
		var c: Color = paper[i]
		var shade := c.darkened(0.12)
		# Wings, body, neck and tail of a small origami crane.
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 12), Vector2(x - 15, y - 2), Vector2(x, y + 2)]), _c(c))
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 12), Vector2(x + 15, y - 4), Vector2(x, y + 2)]), _c(shade))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4, y + 2), Vector2(x + 4, y + 2), Vector2(x, y + 9)]), _c(shade.darkened(0.08)))
		draw_line(Vector2(x - 3, y + 1), Vector2(x - 12, y - 12), _c(c), 2.0, true)
		draw_line(Vector2(x - 12, y - 12), Vector2(x - 15, y - 10), _c(c), 2.0, true)
		draw_line(Vector2(x + 3, y + 1), Vector2(x + 12, y - 10), _c(shade), 2.0, true)
		# Faint receipt print on one wing.
		draw_line(Vector2(x - 9, y - 3), Vector2(x - 3, y - 6), _c(Color(0.3, 0.3, 0.35, 0.35)), 1.0)


## Dad's brass desk lamp with a green glass shade.
func _desk_lamp() -> void:
	DrawKit.ellipse(self, Vector2(0, -4), Vector2(26, 6), _c(Color("8a6a3a")))
	draw_line(Vector2(-6, -6), Vector2(-6, -60), _c(Color("b08a4a")), 4.0)
	draw_line(Vector2(-6, -60), Vector2(14, -70), _c(Color("b08a4a")), 4.0)
	DrawKit.dome(self, Vector2(16, -70), Vector2(28, 18), _c(Color("2f6a4a")))
	DrawKit.ellipse(self, Vector2(16, -70), Vector2(28, 5), _c(Color(1.0, 0.86, 0.55, 0.9)))
	draw_circle(Vector2(-6, -60), 4, _c(Color("d9b46a")))


## A rainy-day umbrella stand with two forgotten umbrellas.
func _umbrella_stand() -> void:
	_shadow(56)
	draw_line(Vector2(-10, -64), Vector2(-16, -124), _c(Color("4a5a7a")), 5.0, true)
	draw_arc(Vector2(-12, -124), 6, PI, TAU, 8, _c(Color("3a2a20")), 3.0)
	draw_line(Vector2(10, -64), Vector2(18, -116), _c(Color("a84a4a")), 5.0, true)
	draw_arc(Vector2(22, -116), 6, PI, TAU, 8, _c(Color("3a2a20")), 3.0)
	DrawKit.rounded_rect(self, Rect2(-24, -70, 48, 70), _c(Color("6a7a6a")), 6.0)
	draw_rect(Rect2(-24, -58, 48, 4), _c(Color("8a9a88")))
	draw_rect(Rect2(-24, -16, 48, 4), _c(Color("8a9a88")))


## A wooden A-frame easel with today's special in chalk.
func _easel() -> void:
	_shadow(100)
	draw_line(Vector2(-44, 0), Vector2(-20, -184), _c(WOOD_DARK), 6.0)
	draw_line(Vector2(44, 0), Vector2(20, -184), _c(WOOD_DARK), 6.0)
	DrawKit.rounded_rect(self, Rect2(-46, -176, 92, 112), _c(WOOD), 4.0)
	draw_rect(Rect2(-40, -170, 80, 100), _c(Color("2f3a34")))
	var font := UITheme.font("chalk")
	draw_string(font, Vector2(-36, -146), "today", HORIZONTAL_ALIGNMENT_LEFT, 72, 16, _c(Color(0.95, 0.93, 0.88)))
	var special := RecipeDB.get_special(GameState.get_weather_key(), GameState.day)
	var special_name := RecipeDB.get_display_name(special).to_lower() if not special.is_empty() else "cake"
	draw_string(font, Vector2(-36, -122), special_name, HORIZONTAL_ALIGNMENT_LEFT, 74, 14, _c(Color("f1d9a0")))
	draw_string(font, Vector2(-36, -98), "come in :)", HORIZONTAL_ALIGNMENT_LEFT, 74, 13, _c(Color(0.95, 0.93, 0.88, 0.8)))


## Walter's gift: Margaret's dented tin with faded blue flowers.
func _tea_tin() -> void:
	DrawKit.ellipse(self, Vector2(0, -2), Vector2(26, 6), _c(Color(0, 0, 0, 0.25)))
	DrawKit.rounded_rect(self, Rect2(-24, -58, 48, 56), _c(Color("e8e0cf")), 6.0)
	DrawKit.rounded_rect(self, Rect2(-26, -66, 52, 12), _c(Color("9fb3c8")), 4.0)
	draw_line(Vector2(-24, -18), Vector2(24, -18), _c(Color("9fb3c8")), 3.0)
	for spot in [Vector2(-10, -40), Vector2(9, -32), Vector2(-4, -26), Vector2(12, -46)]:
		for k in 5:
			draw_circle(spot + Vector2.UP.rotated(k * TAU / 5.0) * 4.0, 3.0, _c(Color("6f8fb5")))
		draw_circle(spot, 2.0, _c(Color("e9d48a")))
	# A small dent and a worn highlight.
	draw_arc(Vector2(16, -12), 6, PI * 0.9, PI * 1.6, 8, _c(Color(0.5, 0.45, 0.4, 0.5)), 2.0, true)
	draw_line(Vector2(-18, -54), Vector2(-18, -24), _c(Color(1, 1, 1, 0.35)), 3.0)


## Theo's gift: a stack of secondhand books, one lying open on top.
func _book_stack() -> void:
	DrawKit.ellipse(self, Vector2(0, -2), Vector2(52, 7), _c(Color(0, 0, 0, 0.25)))
	var books := [[Vector2(-44, -18), 92, Color("5e6b5a")], [Vector2(-40, -32), 82, Color("8e3b3b")],
			[Vector2(-46, -44), 90, Color("c9a66b")], [Vector2(-36, -58), 76, Color("3d4b66")]]
	for b in books:
		var pos: Vector2 = b[0]
		var width: float = b[1]
		var height := 14.0 if pos.y > -30 else 12.0
		DrawKit.rounded_rect(self, Rect2(pos, Vector2(width, height)), _c(b[2]), 2.0)
		draw_rect(Rect2(pos.x + width - 8, pos.y + 2, 6, height - 4), _c(Color("efe4cc")))
		draw_line(pos + Vector2(6, height * 0.5), pos + Vector2(26, height * 0.5), _c(Color(1, 1, 1, 0.3)), 2.0)
	# Open book on top, pages fanned.
	var top := Vector2(0, -62)
	draw_colored_polygon(PackedVector2Array([top + Vector2(-34, 2), top + Vector2(0, 6), top + Vector2(0, -6), top + Vector2(-32, -10)]), _c(Color("f3ead6")))
	draw_colored_polygon(PackedVector2Array([top + Vector2(34, 2), top + Vector2(0, 6), top + Vector2(0, -6), top + Vector2(32, -10)]), _c(Color("ece0c6")))
	for i in 3:
		draw_line(top + Vector2(-26, -4 + i * 3), top + Vector2(-6, -1 + i * 3), _c(Color(0.45, 0.38, 0.3, 0.45)), 1.0)
		draw_line(top + Vector2(6, -1 + i * 3), top + Vector2(26, -4 + i * 3), _c(Color(0.45, 0.38, 0.3, 0.45)), 1.0)


# --- Wall pieces -----------------------------------------------------------

func _frame(rect: Rect2, frame_color: Color) -> void:
	DrawKit.rounded_rect(self, Rect2(rect.position + Vector2(4, 6), rect.size), _c(Color(0, 0, 0, 0.3)), 4.0)
	DrawKit.rounded_rect(self, rect, _c(frame_color), 4.0)


func _clock() -> void:
	var c := Vector2(0, -40)
	draw_circle(c + Vector2(3, 5), 38, _c(Color(0, 0, 0, 0.3)))
	draw_circle(c, 38, _c(WOOD_DARK))
	draw_circle(c, 32, _c(CREAM))
	for i in 12:
		var dir := Vector2.UP.rotated(i * TAU / 12.0)
		draw_line(c + dir * 26, c + dir * 30, _c(WOOD_DARK), 2.0)
	var minutes := GameState.minutes
	draw_line(c, c + Vector2.UP.rotated(fmod(minutes / 60.0, 12.0) / 12.0 * TAU) * 16, _c(WOOD_DARK), 3.0, true)
	draw_line(c, c + Vector2.UP.rotated(fmod(minutes, 60.0) / 60.0 * TAU) * 24, _c(WOOD_DARK), 2.0, true)
	draw_circle(c, 3, _c(Color("b0574e")))


func _mirror() -> void:
	var c := Vector2(0, -48)
	draw_circle(c + Vector2(3, 5), 48, _c(Color(0, 0, 0, 0.28)))
	draw_circle(c, 48, _c(BRASS))
	draw_circle(c, 40, _c(Color("8fa3ad")))
	DrawKit.ellipse(self, c + Vector2(-12, -12), Vector2(16, 26), _c(Color(1, 1, 1, 0.25)), 16)


func _garland() -> void:
	var points := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		points.append(Vector2(-90 + t * 180, -60 + sin(t * PI) * 40))
	draw_polyline(points, _c(Color("8a6a4a")), 2.0, true)
	var colors := [Color("e0b7a0"), Color("d9c49a"), Color("b8a0b8"), Color("c99a7a")]
	for i in range(1, 20, 2):
		var p := points[i]
		DrawKit.leaf(self, p, PI * 0.5 + 0.4, 16, 6, _c(Color("8a9a6a")))
		draw_circle(p + Vector2(4, 6), 6, _c(colors[i % 4]))


func _painting_sea() -> void:
	var r := Rect2(-70, -104, 140, 104)
	_frame(r, Color("c79a52"))
	var inner := r.grow(-9)
	DrawKit.vgrad_rect(self, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.55)), _c(Color("f1c9a0")), _c(Color("e8a98a")))
	DrawKit.vgrad_rect(self, Rect2(inner.position + Vector2(0, inner.size.y * 0.55), Vector2(inner.size.x, inner.size.y * 0.45)), _c(Color("6f97a8")), _c(Color("3e6577")))
	draw_circle(inner.position + Vector2(inner.size.x * 0.7, inner.size.y * 0.42), 12, _c(Color("fff0d0")))
	for i in 3:
		var y := inner.position.y + inner.size.y * (0.66 + i * 0.1)
		draw_line(Vector2(inner.position.x + 10, y), Vector2(inner.end.x - 16 - i * 10, y), _c(Color(1, 1, 1, 0.3)), 1.5)


func _painting_city() -> void:
	var r := Rect2(-52, -140, 104, 140)
	_frame(r, Color("2a2a2e"))
	var inner := r.grow(-8)
	DrawKit.vgrad_rect(self, inner, _c(Color("2a3555")), _c(Color("6a5a7a")))
	var heights := [50.0, 74.0, 40.0, 88.0, 58.0]
	for i in heights.size():
		var w := inner.size.x / heights.size()
		var b := Rect2(inner.position.x + i * w, inner.end.y - heights[i], w - 2, heights[i])
		draw_rect(b, _c(Color("1c2035")))
		for wy in range(int(b.position.y) + 8, int(b.end.y) - 6, 12):
			draw_rect(Rect2(b.position.x + 4, wy, 4, 5), _c(Color("f0c46a", 0.8)))
	draw_circle(inner.position + Vector2(inner.size.x * 0.75, 20), 8, _c(Color("f5ecd0")))


func _mika_painting() -> void:
	var r := Rect2(-80, -120, 160, 120)
	_frame(r, Color("8a5a3a"))
	var inner := r.grow(-10)
	DrawKit.vgrad_rect(self, inner, _c(Color("4a4f78")), _c(Color("c98a7a")))
	# A tiny café with glowing windows in the rain.
	var cafe := Rect2(inner.position.x + 26, inner.position.y + 36, inner.size.x - 52, inner.size.y - 36)
	draw_rect(cafe, _c(Color("3a2a25")))
	for i in 3:
		draw_rect(Rect2(cafe.position.x + 8 + i * 30, cafe.position.y + 14, 22, 30), _c(Color("f6c97a")))
	draw_colored_polygon(PackedVector2Array([cafe.position + Vector2(-8, 0), cafe.position + Vector2(cafe.size.x + 8, 0), cafe.position + Vector2(cafe.size.x - 4, -12), cafe.position + Vector2(4, -12)]), _c(Color("8a3a3a")))
	for i in 14:
		var x := inner.position.x + fmod(i * 37.0, inner.size.x)
		var y := inner.position.y + fmod(i * 23.0, inner.size.y - 10)
		draw_line(Vector2(x, y), Vector2(x - 3, y + 9), _c(Color(0.85, 0.9, 1.0, 0.5)), 1.0)
	# Her little cup signature.
	draw_rect(Rect2(inner.end.x - 16, inner.end.y - 12, 8, 7), _c(CREAM))


func _sheet_music() -> void:
	var r := Rect2(-60, -140, 120, 140)
	_frame(r, Color("2f2420"))
	var inner := r.grow(-9)
	draw_rect(inner, _c(Color("f4ead6")))
	for staff in 4:
		var top := inner.position.y + 14 + staff * 28
		for line in 5:
			draw_line(Vector2(inner.position.x + 6, top + line * 3.5), Vector2(inner.end.x - 6, top + line * 3.5), _c(Color(0.25, 0.2, 0.18, 0.55)), 1.0)
		for n in 5:
			var x := inner.position.x + 16 + n * 18
			var y := top + fmod(n * 5.0 + staff * 3.0, 14.0)
			DrawKit.ellipse(self, Vector2(x, y), Vector2(3.2, 2.4), _c(Color("2a201c")), 10)
			draw_line(Vector2(x + 3, y), Vector2(x + 3, y - 10), _c(Color("2a201c")), 1.0)
	draw_line(inner.position + Vector2(10, inner.size.y - 8), inner.position + Vector2(50, inner.size.y - 14), _c(Color(0.5, 0.45, 0.6, 0.6)), 1.5)


func _wall_shelf() -> void:
	DrawKit.rounded_rect(self, Rect2(-80, -14, 160, 12), _c(WOOD_LIGHT), 3.0)
	draw_rect(Rect2(-80, -4, 160, 4), _c(WOOD_DARK))
	for x in [-60.0, 52.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x, -2), Vector2(x + 8, -2), Vector2(x + 8, 16)]), _c(WOOD_DARK))
	# Books, a jar and a small plant.
	var books := [[Color("8a3a3a"), 40.0], [Color("3a5a6a"), 46.0], [Color("c9a46c"), 36.0], [Color("5a6a4a"), 42.0]]
	for i in books.size():
		draw_rect(Rect2(-72 + i * 12, -14 - books[i][1], 10, books[i][1]), _c(books[i][0]))
	DrawKit.rounded_rect(self, Rect2(-10, -44, 26, 30), _c(Color(0.85, 0.9, 0.9, 0.55)), 6.0)
	_pot_at(Vector2(52, -14), 24, 18, Color("d8c8ae"))
	for p in 4:
		DrawKit.leaf(self, Vector2(52, -32), -PI * 0.5 + (p - 1.5) * 0.6, 22, 9, _c(Color("6f9a55")))


func _bookshelf() -> void:
	_shadow(130)
	DrawKit.vgrad_rect(self, Rect2(-65, -240, 130, 240), _c(WOOD), _c(WOOD_DARK))
	draw_rect(Rect2(-57, -230, 114, 222), _c(Color("2a1a12")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for shelf in 4:
		var y := -230 + shelf * 56.0 + 54
		draw_rect(Rect2(-60, y, 120, 6), _c(WOOD_LIGHT))
		var x := -54.0
		while x < 46.0:
			var w := rng.randf_range(8, 14)
			var h := rng.randf_range(30, 46)
			var tone: Color = [Color("8a3a3a"), Color("3a5a6a"), Color("c9a46c"), Color("5a6a4a"), Color("d8c8ae"), Color("6a4a6a")][rng.randi() % 6]
			draw_rect(Rect2(x, y - h, w, h), _c(tone))
			x += w + 1.5


# --- Counter ---------------------------------------------------------------

func _cake_stand() -> void:
	DrawKit.ellipse(self, Vector2(0, -2), Vector2(22, 5), _c(Color("e6ddd0")))
	draw_rect(Rect2(-4, -34, 8, 32), _c(Color("e6ddd0")))
	DrawKit.ellipse(self, Vector2(0, -34), Vector2(46, 8), _c(Color("f3ece2")))
	DrawKit.rounded_rect(self, Rect2(-32, -72, 64, 36), _c(Color("e8c49a")), 6.0)
	DrawKit.rounded_rect(self, Rect2(-32, -78, 64, 12), _c(Color("fff1e0")), 6.0)
	for i in 4:
		draw_circle(Vector2(-22 + i * 15, -82), 5, _c(Color("d6453d")))
	# Glass dome.
	DrawKit.dome(self, Vector2(0, -36), Vector2(46, 58), _c(Color(0.85, 0.92, 1.0, 0.16)))
	draw_arc(Vector2(0, -36), 46, PI, TAU, 24, _c(Color(1, 1, 1, 0.35)), 2.0, true)


func _record_player() -> void:
	DrawKit.rounded_rect(self, Rect2(-55, -32, 110, 32), _c(Color("6a4430")), 6.0)
	draw_rect(Rect2(-55, -6, 110, 6), _c(WOOD_DARK))
	DrawKit.ellipse(self, Vector2(-8, -34), Vector2(40, 9), _c(Color("1c1c1f")), 28)
	DrawKit.ellipse(self, Vector2(-8, -34), Vector2(12, 3), _c(Color("b0574e")), 16)
	draw_line(Vector2(42, -36), Vector2(16, -38), _c(BRASS), 3.0, true)
	# Little music notes drifting up.
	var t := fmod(Time.get_ticks_msec() / 1000.0, 3.0) / 3.0
	draw_string(UITheme.font("body"), Vector2(20, -50 - t * 20), "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, _c(Color(0.95, 0.85, 0.65, (1.0 - t) * 0.8)))


func _jars() -> void:
	var tones := [Color("3a2216"), Color("6a4430"), Color("8a5a36")]
	for i in 3:
		var x := -32.0 + i * 32.0
		var h := 46.0 + (i % 2) * 12.0
		DrawKit.rounded_rect(self, Rect2(x - 13, -h, 26, h), _c(Color(0.85, 0.9, 0.9, 0.5)), 6.0)
		DrawKit.rounded_rect(self, Rect2(x - 10, -h * 0.75, 20, h * 0.72), _c(tones[i]), 4.0)
		draw_rect(Rect2(x - 14, -h - 6, 28, 7), _c(WOOD_LIGHT))


func _process(_delta: float) -> void:
	# Only animated pieces (record player, clock) process; see setup().
	queue_redraw()
