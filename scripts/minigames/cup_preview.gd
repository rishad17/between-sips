class_name CupPreview
extends Control
## Shows the drink or dish being prepared at the brewing station, filling up
## step by step. Drawn in code from each recipe's "visual" data.

var recipe := {}
var progress := 0.0      ## 0..1, share of steps completed.
var complete := false
var sparkles := true     ## Sparkle around finished items.
var _shown_progress := 0.0
var _time := 0.0


func show_recipe(new_recipe: Dictionary, new_progress: float, is_complete: bool) -> void:
	if new_recipe != recipe:
		_shown_progress = 0.0
	recipe = new_recipe
	progress = new_progress
	complete = is_complete


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_shown_progress = move_toward(_shown_progress, progress, delta * 1.5)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.5 + 30)
	# Soft spotlight behind the item.
	draw_circle(center + Vector2(0, -20), minf(size.x, size.y) * 0.46, Color(1, 0.95, 0.85, 0.5))
	if recipe.is_empty():
		_draw_empty(center)
		return
	var visual: Dictionary = recipe.get("visual", {})
	if visual.has("food"):
		_draw_food(center, visual.food)
	else:
		_draw_drink(center, visual)
	if complete and sparkles:
		_draw_sparkles(center)


func _draw_empty(center: Vector2) -> void:
	DrawKit.ellipse(self, center + Vector2(0, 60), Vector2(110, 20), Color(0.55, 0.4, 0.3, 0.15))
	var font := UITheme.font("serif_italic")
	draw_string(font, Vector2(0, center.y - 10), "Choose an order to begin", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, UITheme.BROWN_SOFT)


func _draw_drink(center: Vector2, visual: Dictionary) -> void:
	var vessel: String = visual.get("vessel", "cup")
	if vessel == "glass":
		_draw_glass(center, visual)
		return
	var liquid := Color(visual.get("liquid", "#5a3420"))
	var top_color := Color(visual.get("top", visual.get("liquid", "#5a3420")))
	var cream := Color("f6efe4")
	var rim_y := center.y - 70.0
	var rim_half := 80.0
	var base_half := 58.0
	var base_y := center.y + 40.0
	match vessel:
		"small_cup":
			rim_y = center.y - 20.0
			rim_half = 56.0
			base_half = 40.0
		"mug":
			rim_y = center.y - 80.0
			rim_half = 70.0
			base_half = 66.0

	# Saucer.
	DrawKit.ellipse(self, Vector2(center.x, base_y + 10), Vector2(rim_half + 56, 24), Color(0, 0, 0, 0.12), 40)
	DrawKit.ellipse(self, Vector2(center.x, base_y + 4), Vector2(rim_half + 50, 22), Color("e9dfcf"), 40)
	DrawKit.ellipse(self, Vector2(center.x, base_y), Vector2(rim_half + 30, 14), cream, 40)
	# Handle and body.
	draw_arc(Vector2(center.x + rim_half - 4, (rim_y + base_y) * 0.5), (base_y - rim_y) * 0.3, -PI * 0.5, PI * 0.5, 16, cream.darkened(0.06), 12.0, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - rim_half, rim_y), Vector2(center.x + rim_half, rim_y),
		Vector2(center.x + base_half, base_y), Vector2(center.x - base_half, base_y),
	]), cream)
	DrawKit.hgrad_rect(self, Rect2(center.x - rim_half + 10, rim_y + 6, 18, base_y - rim_y - 14), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0))
	draw_polygon(PackedVector2Array([
		Vector2(center.x + rim_half * 0.3, rim_y), Vector2(center.x + rim_half, rim_y),
		Vector2(center.x + base_half, base_y), Vector2(center.x + base_half * 0.3, base_y),
	]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0)]))
	# Rim and the inside of the cup.
	DrawKit.ellipse(self, Vector2(center.x, rim_y), Vector2(rim_half, 18), cream.darkened(0.12), 40)
	DrawKit.ellipse(self, Vector2(center.x, rim_y + 2), Vector2(rim_half - 7, 14), Color("d8cbb8"), 40)
	# The liquid surface rises as steps are completed.
	if _shown_progress > 0.01:
		var level := clampf(_shown_progress, 0.0, 1.0)
		var surface_y := rim_y + 2 + (1.0 - level) * 10.0
		var radii := Vector2(rim_half - 9 - (1.0 - level) * 10.0, 12.0 - (1.0 - level) * 3.0)
		DrawKit.ellipse(self, Vector2(center.x, surface_y), radii, liquid, 40)
		if complete and visual.has("top"):
			if visual.get("art", false):
				DrawKit.ellipse(self, Vector2(center.x, surface_y), radii * 0.92, liquid.lightened(0.1), 40)
				_draw_heart(Vector2(center.x, surface_y + 1), radii.x * 0.022, top_color)
			else:
				DrawKit.ellipse(self, Vector2(center.x, surface_y), radii * Vector2(0.9, 0.85), top_color, 40)
				DrawKit.ellipse(self, Vector2(center.x - 8, surface_y - 2), radii * Vector2(0.4, 0.3), top_color.lightened(0.2), 24)
	if complete:
		_draw_steam(Vector2(center.x, rim_y - 16))


func _draw_food(center: Vector2, food: String) -> void:
	var plate_y := center.y + 40.0
	DrawKit.ellipse(self, Vector2(center.x, plate_y + 10), Vector2(150, 34), Color(0, 0, 0, 0.12), 48)
	DrawKit.ellipse(self, Vector2(center.x, plate_y), Vector2(146, 32), Color("f6efe4"), 48)
	DrawKit.ellipse(self, Vector2(center.x, plate_y), Vector2(110, 22), Color("ece2d2"), 48)
	if _shown_progress <= 0.01:
		return
	var alpha := clampf(_shown_progress * 2.0, 0.0, 1.0)
	if progress >= 0.6 and food == "croissant":
		draw_circle(Vector2(center.x, plate_y - 20), 90, Color(1.0, 0.7, 0.35, 0.18))
	match food:
		"croissant":
			for s in 7:
				var t := (s - 3) / 3.0
				var golden := Color("d99a50").darkened(absf(t) * 0.15)
				DrawKit.ellipse(self, Vector2(center.x + t * 62, plate_y - 30 + absf(t) * 20), Vector2(30 - absf(t) * 8, 34 - absf(t) * 10), Color(golden, alpha), 24)
			for s in 4:
				var x := center.x - 36 + s * 24
				draw_line(Vector2(x - 4, plate_y - 58), Vector2(x + 4, plate_y - 6), Color(0.6, 0.38, 0.18, alpha * 0.8), 2.5)
		"cookie":
			for i in 3:
				var c := Vector2(center.x - 50 + i * 50, plate_y - 14 - (i % 2) * 12)
				DrawKit.ellipse(self, c, Vector2(36, 16), Color(Color("c98b4e"), alpha), 28)
				DrawKit.ellipse(self, c + Vector2(0, -3), Vector2(32, 12), Color(Color("dca066"), alpha), 28)
				for chip in 4:
					draw_circle(c + Vector2(-16 + chip * 10, -4 + (chip % 2) * 5), 3.5, Color(Color("4a2a18"), alpha))
		"cheesecake":
			_draw_cake_slice(center, plate_y, alpha, Color("b9834e"), Color("f6e7c8"), Color("fff4dc"))
			if progress >= 0.99:
				draw_circle(Vector2(center.x + 40, plate_y - 92), 11, Color("d6453d"))
				draw_circle(Vector2(center.x + 37, plate_y - 95), 3, Color(1, 1, 1, 0.6))
				DrawKit.leaf(self, Vector2(center.x + 48, plate_y - 98), -0.6, 16, 8, Color("6f9a55"))
		"chocolate_cake":
			_draw_cake_slice(center, plate_y, alpha, Color("3a1f14"), Color("5a3021"), Color("4a2619"))
			# Cream layers through the side of the slice.
			var tip := Vector2(center.x - 80, plate_y - 10)
			for layer in 2:
				var t := 0.35 + layer * 0.3
				draw_line(tip + Vector2(4, -8.0 * (1.0 - t) - 2), Vector2(center.x + 70, lerpf(plate_y - 90, plate_y - 30, t)), Color(Color("e8cfb0"), alpha * 0.9), 4.0, true)
			if progress >= 0.99:
				for i in 3:
					draw_circle(Vector2(center.x + 20 + i * 22, plate_y - 88 - i * 3), 7, Color("2a140c"))
					draw_circle(Vector2(center.x + 18 + i * 22, plate_y - 91 - i * 3), 2, Color(1, 1, 1, 0.4))
		"lemon_cake":
			_draw_cake_slice(center, plate_y, alpha, Color("c9a04e"), Color("f2d77e"), Color("fbeaa6"))
			if progress >= 0.99:
				# White icing drizzle and a twist of lemon.
				for i in 4:
					var x := center.x - 50 + i * 34
					draw_line(Vector2(x, plate_y - 96 + i * 8), Vector2(x + 16, plate_y - 60 + i * 6), Color(1, 1, 1, 0.85), 4.0, true)
				DrawKit.ellipse(self, Vector2(center.x + 44, plate_y - 100), Vector2(14, 7), Color("f2d23a"))
				DrawKit.leaf(self, Vector2(center.x + 54, plate_y - 106), -0.5, 14, 7, Color("6f9a55"))
		"muffin":
			var base := Vector2(center.x, plate_y - 8)
			# Paper case with pleats.
			draw_colored_polygon(PackedVector2Array([base + Vector2(-52, -60), base + Vector2(52, -60), base + Vector2(40, 0), base + Vector2(-40, 0)]), Color(Color("c9a77c"), alpha))
			for pleat in 7:
				var x := -46.0 + pleat * 15.3
				draw_line(base + Vector2(x, -58), base + Vector2(x * 0.78, -2), Color(Color("a8865d"), alpha), 2.0, true)
			# Domed top with blueberries.
			DrawKit.dome(self, base + Vector2(0, -56), Vector2(66, 58), Color(Color("c88848"), alpha))
			DrawKit.ellipse(self, base + Vector2(-16, -86), Vector2(26, 14), Color(Color("dba062"), alpha * 0.8), 20)
			for berry in [Vector2(-30, -70), Vector2(10, -92), Vector2(28, -66), Vector2(-6, -64), Vector2(-20, -98), Vector2(40, -84)]:
				draw_circle(base + berry, 6, Color(Color("3e3a6e"), alpha))
				draw_circle(base + berry + Vector2(-2, -2), 1.8, Color(1, 1, 1, alpha * 0.35))
		"cinnamon_roll":
			var roll := Vector2(center.x, plate_y - 34)
			DrawKit.ellipse(self, roll + Vector2(0, 14), Vector2(74, 22), Color(Color("b8763e"), alpha), 32)
			DrawKit.ellipse(self, roll, Vector2(70, 36), Color(Color("d79a5a"), alpha), 32)
			# The swirl: a spiral of darker cinnamon.
			var spiral := PackedVector2Array()
			for i in 40:
				var t := i / 39.0
				var angle := t * TAU * 2.6
				spiral.append(roll + Vector2(cos(angle) * (6 + t * 54), sin(angle) * (3 + t * 27)))
			draw_polyline(spiral, Color(Color("8a4e24"), alpha), 5.0, true)
			if progress >= 0.99:
				# White icing drizzled across once it's plated.
				for i in 3:
					var y := roll.y - 14 + i * 12
					draw_polyline(PackedVector2Array([Vector2(roll.x - 50, y), Vector2(roll.x - 20, y - 8), Vector2(roll.x + 10, y + 4), Vector2(roll.x + 46, y - 6)]),
							Color(1, 0.98, 0.94, 0.9), 4.0, true)
		"sandwich":
			var c := Vector2(center.x, plate_y - 12)
			# Bottom bread, lettuce, cheese, tomato - stacked as the steps complete.
			var layers := [[Color("d9a861"), 16.0, 0.0], [Color("7fa856"), 8.0, -14.0], [Color("f3d27a"), 7.0, -22.0], [Color("d97b6c"), 7.0, -30.0]]
			var shown := int(ceil(_shown_progress * 3.0))
			for i in layers.size():
				if i > shown:
					break
				var layer: Array = layers[i]
				DrawKit.rounded_rect(self, Rect2(c.x - 110, c.y + float(layer[2]) - float(layer[1]), 220, float(layer[1]) + 4), Color(layer[0], alpha), 6.0)
			if progress >= 0.99:
				DrawKit.dome(self, Vector2(c.x, c.y - 34), Vector2(114, 30), Color("e0b06a"))
				DrawKit.ellipse(self, Vector2(c.x - 30, c.y - 52), Vector2(40, 6), Color(1, 1, 1, 0.25), 20)
				draw_line(Vector2(c.x, c.y - 60), Vector2(c.x, c.y - 96), Color("8a6a4a"), 3.0)
				draw_circle(Vector2(c.x, c.y - 98), 6, Color("d6453d"))


func _draw_cake_slice(center: Vector2, plate_y: float, alpha: float, base_color: Color, side_color: Color, top_color: Color) -> void:
	var tip := Vector2(center.x - 80, plate_y - 10)
	draw_colored_polygon(PackedVector2Array([tip, Vector2(center.x + 70, plate_y - 34), Vector2(center.x + 70, plate_y + 6)]), Color(base_color, alpha))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -8), Vector2(center.x + 70, plate_y - 90), Vector2(center.x + 70, plate_y - 30), tip]), Color(side_color, alpha))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -8), Vector2(center.x + 70, plate_y - 90), Vector2(center.x + 90, plate_y - 82), tip + Vector2(14, -14)]), Color(top_color, alpha))


## A tall glass for iced drinks: ice cubes first, then the coffee rises.
func _draw_glass(center: Vector2, visual: Dictionary) -> void:
	var liquid := Color(visual.get("liquid", "#5a3420"))
	var top_y := center.y - 110.0
	var base_y := center.y + 46.0
	var top_half := 62.0
	var base_half := 48.0
	var glass := Color(0.85, 0.93, 1.0, 0.28)
	DrawKit.ellipse(self, Vector2(center.x, base_y + 6), Vector2(base_half + 26, 12), Color(0, 0, 0, 0.12), 32)
	var body := PackedVector2Array([
		Vector2(center.x - top_half, top_y), Vector2(center.x + top_half, top_y),
		Vector2(center.x + base_half, base_y), Vector2(center.x - base_half, base_y),
	])
	draw_colored_polygon(body, glass)
	# Coffee rises with progress.
	var level := clampf(_shown_progress, 0.0, 1.0)
	if level > 0.01:
		var surface_y := lerpf(base_y - 6, top_y + 26, level)
		var t := inverse_lerp(base_y, top_y, surface_y)
		var half := lerpf(base_half, top_half, t) - 5
		draw_colored_polygon(PackedVector2Array([
			Vector2(center.x - half, surface_y), Vector2(center.x + half, surface_y),
			Vector2(center.x + base_half - 5, base_y - 6), Vector2(center.x - base_half + 5, base_y - 6),
		]), liquid)
		DrawKit.ellipse(self, Vector2(center.x, surface_y), Vector2(half, 8), liquid.lightened(0.15), 32)
	# Ice cubes appear once the ice step is done (the last step for iced coffee).
	if complete or level > 0.7:
		var cubes := [Vector2(-24, -70), Vector2(14, -84), Vector2(-6, -40), Vector2(22, -48), Vector2(-28, -18)]
		for i in cubes.size():
			var p: Vector2 = Vector2(center.x, center.y) + cubes[i]
			var angle := 0.25 * (i % 3 - 1)
			var pts := PackedVector2Array()
			for corner in [Vector2(-13, -13), Vector2(13, -13), Vector2(13, 13), Vector2(-13, 13)]:
				pts.append(p + (corner as Vector2).rotated(angle))
			draw_colored_polygon(pts, Color(0.95, 0.98, 1.0, 0.45))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.7), 1.5, true)
	# Glass outline and shine.
	draw_polyline(PackedVector2Array([body[0], body[3], body[2], body[1]]), Color(1, 1, 1, 0.75), 3.0, true)
	DrawKit.ellipse(self, Vector2(center.x, top_y), Vector2(top_half, 10), Color(1, 1, 1, 0.25), 32)
	draw_line(Vector2(center.x - top_half + 14, top_y + 18), Vector2(center.x - base_half + 12, base_y - 20), Color(1, 1, 1, 0.45), 6.0, true)
	if complete:
		# A paper straw.
		draw_line(Vector2(center.x + 18, top_y + 40), Vector2(center.x + 40, top_y - 44), Color("f2ebe0"), 9.0, true)
		draw_line(Vector2(center.x + 18, top_y + 40), Vector2(center.x + 40, top_y - 44), Color(0.75, 0.35, 0.3, 0.55), 3.0, true)


func _draw_steam(base: Vector2) -> void:
	for strand in 3:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 10:
			var t := i / 9.0
			points.append(base + Vector2((strand - 1) * 22 + sin(_time * 2.0 + t * 5.0 + strand) * 8.0 * t, -t * 70))
			colors.append(Color(1, 1, 1, sin(t * PI) * 0.55))
		draw_polyline_colors(points, colors, 3.5, true)


func _draw_sparkles(center: Vector2) -> void:
	for i in 4:
		var angle := i * TAU / 4.0 + _time * 0.6
		var pos := center + Vector2(cos(angle) * 150, sin(angle) * 70 - 40)
		var s := 6.0 + 3.0 * sin(_time * 3.0 + i)
		var color := Color(1.0, 0.85, 0.45, 0.8)
		draw_line(pos - Vector2(s, 0), pos + Vector2(s, 0), color, 2.0, true)
		draw_line(pos - Vector2(0, s), pos + Vector2(0, s), color, 2.0, true)


func _draw_heart(center: Vector2, s: float, color: Color) -> void:
	draw_circle(center + Vector2(-5, -3) * s, 6.0 * s, color)
	draw_circle(center + Vector2(5, -3) * s, 6.0 * s, color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-10.6, -1) * s, center + Vector2(10.6, -1) * s, center + Vector2(0, 9) * s]), color)
