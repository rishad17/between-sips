extends PlaceholderLayer
## Things hanging from the ceiling (placeholder art): pendant lamps, string
## lights across the windows, hanging planters and ivy along the beam.
## The light *glow* is added separately by CafeLighting.

const CORD := Color("1a1210")
const SHADE := Color("2b2522")
const SHADE_RIM := Color("6b5a48")
const BULB := Color("ffe2a8")
const STRING_NAILS := [Vector2(846, 104), Vector2(1190, 104), Vector2(1530, 104), Vector2(1874, 104)]
const STRING_SAG := 34.0
const BULB_SPACING := 38.0


func _draw_placeholder() -> void:
	_draw_ivy()
	_draw_string_lights()
	for bulb in CafeLayout.PENDANT_LAMPS:
		_draw_pendant(bulb)
	_draw_hanging_planter(Vector2(706, 58), 150.0, 0)
	_draw_hanging_planter(Vector2(1296, 58), 128.0, 1)


## Positions of every string-light bulb (also used by CafeLighting for the glows).
static func string_light_positions() -> PackedVector2Array:
	var positions := PackedVector2Array()
	for i in STRING_NAILS.size() - 1:
		var a: Vector2 = STRING_NAILS[i]
		var b: Vector2 = STRING_NAILS[i + 1]
		var mid := (a + b) * 0.5 + Vector2(0, STRING_SAG * 2.0)
		var count := int(a.distance_to(b) / BULB_SPACING)
		for j in range(1, count):
			var t := j / float(count)
			positions.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t) + Vector2(0, 6))
	return positions


func _draw_string_lights() -> void:
	for i in STRING_NAILS.size() - 1:
		var a: Vector2 = STRING_NAILS[i]
		var b: Vector2 = STRING_NAILS[i + 1]
		draw_polyline(DrawKit.curve_points(a, (a + b) * 0.5 + Vector2(0, STRING_SAG * 2.0), b, 24), Color("2a1d16"), 1.5, true)
	for p in string_light_positions():
		draw_line(p - Vector2(0, 6), p, Color("2a1d16"), 1.5)
		draw_circle(p + Vector2(0, 3), 4.5, BULB)
		draw_circle(p + Vector2(-1, 2), 1.5, Color.WHITE)


func _draw_pendant(bulb: Vector2) -> void:
	var shade_bottom := bulb.y + 6.0
	var shade_top := bulb.y - 58.0
	draw_line(Vector2(bulb.x, CafeLayout.CEILING_HEIGHT - 4), Vector2(bulb.x, shade_top), CORD, 2.5)
	DrawKit.rounded_rect(self, Rect2(bulb.x - 10, CafeLayout.CEILING_HEIGHT - 6, 20, 8), CORD, 3)
	# Dome-shaped metal shade.
	var shade := PackedVector2Array([
		Vector2(bulb.x - 12, shade_top), Vector2(bulb.x + 12, shade_top),
		Vector2(bulb.x + 30, shade_top + 22), Vector2(bulb.x + 66, shade_bottom - 6), Vector2(bulb.x + 70, shade_bottom),
		Vector2(bulb.x - 70, shade_bottom), Vector2(bulb.x - 66, shade_bottom - 6), Vector2(bulb.x - 30, shade_top + 22),
	])
	draw_colored_polygon(shade, SHADE)
	draw_polyline(PackedVector2Array([Vector2(bulb.x - 26, shade_top + 22), Vector2(bulb.x - 58, shade_bottom - 8)]), Color(1, 1, 1, 0.12), 3.0, true)
	draw_rect(Rect2(bulb.x - 70, shade_bottom - 3, 140, 4), SHADE_RIM)
	# Glowing underside and bulb.
	DrawKit.ellipse(self, Vector2(bulb.x, shade_bottom + 1), Vector2(64, 8), Color("ffd896"), 28)
	DrawKit.ellipse(self, Vector2(bulb.x, shade_bottom + 4), Vector2(16, 12), BULB, 20)
	draw_circle(Vector2(bulb.x, shade_bottom + 5), 7, Color.WHITE)


func _draw_hanging_planter(anchor: Vector2, drop: float, style: int) -> void:
	var pot_center := anchor + Vector2(0, drop)
	for offset in [-30.0, 0.0, 30.0]:
		draw_line(anchor, pot_center + Vector2(offset, -6), Color("c8b08a"), 1.5, true)
	var pot_color := Color("e9dfcf") if style == 0 else Color("b86a45")
	DrawKit.ellipse(self, pot_center + Vector2(0, -4), Vector2(36, 7), pot_color.darkened(0.2))
	draw_colored_polygon(DrawKit.ellipse_points(pot_center + Vector2(0, -4), Vector2(36, 34), 20, 0.0, PI), pot_color)
	draw_rect(Rect2(pot_center.x - 36, pot_center.y - 6, 72, 6), pot_color.lightened(0.1))
	# Trailing vines.
	var rng := RandomNumberGenerator.new()
	rng.seed = 30 + style
	for v in 5:
		var start := pot_center + Vector2(rng.randf_range(-30, 30), -6)
		var end := start + Vector2(rng.randf_range(-50, 50), rng.randf_range(90, 190))
		var control := (start + end) * 0.5 + Vector2(rng.randf_range(-40, 40), 0)
		var points := DrawKit.curve_points(start, control, end, 16)
		draw_polyline(points, Color("3f5a30"), 2.0, true)
		for i in range(1, points.size(), 2):
			var side := 1.0 if i % 4 == 1 else -1.0
			DrawKit.leaf(self, points[i], PI * 0.5 + side * rng.randf_range(0.6, 1.2), rng.randf_range(14, 20), 11,
				Color("6f9a55").darkened(rng.randf_range(0.0, 0.3)))
	# Leaves spilling over the rim.
	for i in 7:
		DrawKit.leaf(self, pot_center + Vector2(rng.randf_range(-26, 26), -6), -PI * 0.5 + rng.randf_range(-1.4, 1.4), 24, 14,
			Color("7aa45e").darkened(rng.randf_range(0.0, 0.25)))


func _draw_ivy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var x := 0.0
	while x < 1920.0:
		var base := Vector2(x, CafeLayout.CEILING_HEIGHT - 2)
		var length := rng.randf_range(10, 60) if (x > 820 and x < 1890) else rng.randf_range(4, 24)
		var end := base + Vector2(rng.randf_range(-10, 10), length)
		draw_line(base, end, Color("3f5a30"), 1.5, true)
		for i in int(length / 12.0) + 1:
			var p := base.lerp(end, (i + 1) / (length / 12.0 + 1.0))
			DrawKit.leaf(self, p, PI * 0.5 + (0.9 if i % 2 == 0 else -0.9), 15, 10, Color("5f8a4a").darkened(rng.randf_range(0.0, 0.35)))
		x += rng.randf_range(18, 40)
