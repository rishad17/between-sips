extends PlaceholderLayer
## The service counter in the foreground (placeholder art). Its front is a
## glass display case full of cakes; on the worktop stand the flowers, the
## cash register, espresso machine, grinder, croissants, pour-over and kettle
## (no cake on top - the cakes all live in the case).
## The glass shine on the case is drawn separately by CounterGlass so the
## anime outline filter doesn't trace the reflections.
##
## Painted replacement: 1920x1080 PNG, transparent everywhere except the counter.

const TOP := CafeLayout.COUNTER_TOP_Y
const FRONT := CafeLayout.COUNTER_FRONT_Y
const RIGHT := CafeLayout.COUNTER_RIGHT
## Inside of the glass case: back panel top, the glass shelf, and the floor.
const CASE_TOP := FRONT + 4
const SHELF_Y := 866.0
const CASE_FLOOR := 932.0
const STEEL := Color("bfb8ae")
const STEEL_DARK := Color("6f6a64")
const CREAM_ENAMEL := Color("e9ddc8")
## The case interior is fully opaque, so it is drawn once into a small texture
## (see _bake_case) and then shown as one image: the cakes are hundreds of
## little shapes, and the counter's anime filter redraws them every frame.
const CASE_RECT := Rect2(0, CASE_TOP, RIGHT + 26, CASE_FLOOR + 14 - CASE_TOP)

## Set on the hidden copy that only draws the case for baking.
var case_only := false
var _case_texture: Texture2D


func _ready() -> void:
	if art_texture == null and not case_only:
		_bake_case()


func _bake_case() -> void:
	var viewport := SubViewport.new()
	viewport.name = "CaseBake"
	viewport.size = Vector2i(CASE_RECT.size.ceil())
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy: Node2D = get_script().new()
	copy.case_only = true
	copy.position = -CASE_RECT.position
	viewport.add_child(copy)
	add_child(viewport)
	_case_texture = viewport.get_texture()
	queue_redraw()


func _draw_placeholder() -> void:
	if case_only:
		_draw_display_case()
		return
	_draw_counter_body()
	# The counter is shorter now (CafeLayout.COUNTER_RIGHT), so everything sits
	# a little closer together. Suzanne stands behind the low pastry tray (x 700)
	# so nothing tall covers her; the kettle's spout reaches over the dripper.
	_draw_flowers(Vector2(44, TOP))
	_draw_register(Vector2(190, TOP))
	_draw_tip_jar(Vector2(284, TOP))
	_draw_espresso_machine(Vector2(322, TOP))
	_draw_grinder(Vector2(566, TOP))
	_draw_pastry_tray(Vector2(700, TOP))
	_draw_pour_over(Vector2(808, TOP))
	_draw_kettle(Vector2(890, TOP))


func _draw_counter_body() -> void:
	# Worktop with a bright front edge.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, TOP), Vector2(RIGHT, TOP), Vector2(RIGHT + 26, FRONT), Vector2(0, FRONT),
	]), Color("8d5f3e"))
	DrawKit.vgrad_rect(self, Rect2(0, TOP, RIGHT, 10), Color(1, 0.85, 0.65, 0.12), Color(0, 0, 0, 0))
	draw_rect(Rect2(0, FRONT - 4, RIGHT + 26, 8), Color("c08b5f"))
	# Glass display case full of cakes (baked once; drawn live as a fallback).
	if _case_texture != null:
		draw_texture(_case_texture, CASE_RECT.position)
	else:
		_draw_display_case()
	# Wooden plinth below the case (the action buttons sit on it).
	var plinth_top := CASE_FLOOR + 14
	DrawKit.vgrad_rect(self, Rect2(0, plinth_top, RIGHT + 26, 1080 - plinth_top), Color("51331f"), Color("2c1b12"))
	DrawKit.vgrad_rect(self, Rect2(0, plinth_top, RIGHT + 26, 14), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0))
	# The counter's right side.
	DrawKit.hgrad_rect(self, Rect2(RIGHT + 26, FRONT, 26, 1080 - FRONT), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))


func _shadow(center_x: float, width: float) -> void:
	DrawKit.ellipse(self, Vector2(center_x, TOP + 3), Vector2(width * 0.5, 5), Color(0, 0, 0, 0.28))


func _draw_flowers(base: Vector2) -> void:
	_shadow(base.x, 50)
	DrawKit.rounded_rect(self, Rect2(base.x - 20, base.y - 40, 40, 40), Color("e9dfcf"), 8)
	draw_rect(Rect2(base.x - 20, base.y - 30, 40, 6), Color("a9c19f"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 7:
		var head := base + Vector2(rng.randf_range(-34, 34), rng.randf_range(-110, -60))
		draw_line(base + Vector2(0, -38), head, Color("5f7f45"), 2.0, true)
		DrawKit.leaf(self, base + Vector2(0, -42), -PI * 0.5 + rng.randf_range(-1.0, 1.0), 24, 9, Color("6f9a55"))
	rng.seed = 12
	for i in 7:
		var head := base + Vector2(rng.randf_range(-34, 34), rng.randf_range(-110, -60))
		for p in 8:
			DrawKit.ellipse(self, head + Vector2.RIGHT.rotated(p * TAU / 8.0) * 8.0, Vector2(6, 3.5), Color("fbf3e6"), 10)
		draw_circle(head, 4.0, Color("e8b45c"))


func _draw_register(base: Vector2) -> void:
	# A little retro cash register: teal enamel, dark keys, a pop-up number flag.
	_shadow(base.x, 130)
	var teal := Color("5f8f8b")
	DrawKit.rounded_rect(self, Rect2(base.x - 56, base.y - 34, 112, 34), teal, 6)
	draw_rect(Rect2(base.x - 50, base.y - 16, 100, 3), teal.darkened(0.3))
	draw_circle(Vector2(base.x, base.y - 8), 3.5, Color("d9b66a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 50, base.y - 34), Vector2(base.x + 50, base.y - 34),
		Vector2(base.x + 40, base.y - 70), Vector2(base.x - 40, base.y - 70),
	]), Color("3a3330"))
	for row in 3:
		var y := base.y - 42 - row * 10
		var half := 34 - row * 3
		for k in 5:
			draw_circle(Vector2(base.x - half + k * half * 0.5, y), 3.4, Color("efe4d2"))
	DrawKit.rounded_rect(self, Rect2(base.x - 28, base.y - 98, 56, 28), teal.lightened(0.1), 5)
	DrawKit.rounded_rect(self, Rect2(base.x - 20, base.y - 92, 40, 14), Color("f8f1e2"), 3)
	draw_rect(Rect2(base.x - 12, base.y - 87, 24, 3), Color("c0392b"))
	draw_line(Vector2(base.x + 62, base.y - 30), Vector2(base.x + 70, base.y - 58), STEEL_DARK, 4.0, true)
	draw_circle(Vector2(base.x + 70, base.y - 60), 5, Color("d9b66a"))


func _draw_tip_jar(base: Vector2) -> void:
	_shadow(base.x, 34)
	DrawKit.rounded_rect(self, Rect2(base.x - 14, base.y - 34, 28, 34), Color(0.85, 0.92, 0.95, 0.35), 7)
	for i in 3:
		DrawKit.ellipse(self, base + Vector2(-5 + i * 5, -6 - i * 4), Vector2(6, 2.5), Color("d9b66a"))
	draw_rect(Rect2(base.x - 15, base.y - 38, 30, 5), Color("8d5f3e"))
	draw_rect(Rect2(base.x - 9, base.y - 30, 3, 22), Color(1, 1, 1, 0.45))


# --- The glass display case ------------------------------------------------
# Upper shelf items stand on SHELF_Y, lower ones on the case floor (CASE_FLOOR).

func _draw_display_case() -> void:
	# Warm-lit back panel (opaque, so Suzanne's legs never show through).
	DrawKit.vgrad_rect(self, Rect2(0, CASE_TOP, RIGHT + 26, CASE_FLOOR + 6 - CASE_TOP), Color("f6e2c2"), Color("dcb68a"))
	# Soft LED glow under the worktop and under the shelf.
	DrawKit.vgrad_rect(self, Rect2(0, CASE_TOP, RIGHT + 26, 18), Color(1, 0.97, 0.85, 0.9), Color(1, 0.95, 0.8, 0))
	DrawKit.vgrad_rect(self, Rect2(0, SHELF_Y + 6, RIGHT + 26, 14), Color(1, 0.97, 0.85, 0.7), Color(1, 0.95, 0.8, 0))
	# Case floor seen from just above, then the glass shelf.
	DrawKit.vgrad_rect(self, Rect2(0, CASE_FLOOR - 14, RIGHT + 26, 20), Color("e9cfa8"), Color("f3e1c4"))
	DrawKit.vgrad_rect(self, Rect2(0, SHELF_Y - 10, RIGHT + 26, 12), Color(0.86, 0.95, 0.97, 0.55), Color(0.92, 0.98, 1.0, 0.8))
	draw_rect(Rect2(0, SHELF_Y + 2, RIGHT + 26, 3), Color(0.55, 0.7, 0.72, 0.6))

	# Top row.
	_draw_shortcake_slice(Vector2(62, SHELF_Y))
	_draw_whole_cake(Vector2(160, SHELF_Y), 44, 34, Color("5a2e1c"), Color("3d1e12"), Color("f7ead6"), Color("d83f3a"))
	_draw_mont_blanc(Vector2(262, SHELF_Y))
	_draw_roll_cake(Vector2(388, SHELF_Y))
	_draw_tart(Vector2(486, SHELF_Y), 40)
	_draw_slice(Vector2(578, SHELF_Y), 50, 36, [Color("f4e6c4"), Color("f4e6c4"), Color("c99a5c")], Color("efd9a8"), Color("7b3fa0"))
	_draw_slice(Vector2(696, SHELF_Y), 50, 40, [Color("8fb15d"), Color("f7f0de"), Color("8fb15d"), Color("f7f0de"), Color("6f9147")], Color("9cbd66"), Color("f7f0de"))
	_draw_whole_cake(Vector2(800, SHELF_Y), 46, 30, Color("fbf3e6"), Color("fffaf1"), Color("fffaf1"), Color("d83f3a"))
	_draw_pudding(Vector2(902, SHELF_Y))

	# Bottom row.
	_draw_macarons(Vector2(74, CASE_FLOOR), [Color("f2a7b8"), Color("b9d98f"), Color("f6dd8a"), Color("c6b2e6"), Color("9fd3d9")])
	_draw_cupcake(Vector2(170, CASE_FLOOR), Color("f2a7b8"), Color("d83f3a"))
	_draw_cupcake(Vector2(220, CASE_FLOOR), Color("7a4a2e"), Color("f6dd8a"))
	_draw_loaf_slices(Vector2(282, CASE_FLOOR))
	_draw_slice(Vector2(394, CASE_FLOOR), 54, 42, [Color("e9b24f"), Color("fbf1d8"), Color("e9b24f"), Color("fbf1d8"), Color("e9b24f"), Color("fbf1d8")], Color("d9963a"), Color("f6dd8a"))
	_draw_choux(Vector2(494, CASE_FLOOR))
	_draw_slice(Vector2(590, CASE_FLOOR), 52, 40, [Color("4a2416"), Color("8a5232"), Color("4a2416"), Color("8a5232")], Color("2f160c"), Color("d83f3a"))
	_draw_cupcake(Vector2(684, CASE_FLOOR), Color("a9c98a"), Color("fbf3e6"))
	_draw_cupcake(Vector2(734, CASE_FLOOR), Color("fbf3e6"), Color("6b8fd6"))
	_draw_whole_cake(Vector2(826, CASE_FLOOR), 46, 30, Color("f2dcae"), Color("6b5fae"), Color("f7ead6"), Color("4b3f8a"))
	_draw_tart(Vector2(914, CASE_FLOOR), 32)

	# Little price cards along both rows.
	for x in [100.0, 300.0, 520.0, 742.0, 880.0]:
		_draw_tag(Vector2(x, SHELF_Y))
	for x in [128.0, 336.0, 548.0, 778.0]:
		_draw_tag(Vector2(x, CASE_FLOOR))

	# Wooden frame: top rail, posts and the bottom rail.
	draw_rect(Rect2(0, FRONT + 4, RIGHT + 26, 6), Color("6b4530"))
	for post_x in [318.0, 636.0]:
		draw_rect(Rect2(post_x - 4, FRONT + 4, 8, CASE_FLOOR + 8 - FRONT - 4), Color("6b4530"))
		draw_rect(Rect2(post_x - 4, FRONT + 4, 2, CASE_FLOOR + 8 - FRONT - 4), Color(1, 0.85, 0.65, 0.25))
	draw_rect(Rect2(RIGHT + 18, FRONT + 4, 8, CASE_FLOOR + 8 - FRONT - 4), Color("6b4530"))
	draw_rect(Rect2(0, CASE_FLOOR + 6, RIGHT + 26, 8), Color("c08b5f"))


func _plate(c: Vector2, half_width: float) -> void:
	DrawKit.ellipse(self, c + Vector2(0, 1), Vector2(half_width + 4, 6), Color(0, 0, 0, 0.12))
	DrawKit.ellipse(self, c, Vector2(half_width, 5), Color("fbf8f2"))


func _draw_tag(pos: Vector2) -> void:
	var card := Rect2(pos.x - 13, pos.y - 15, 26, 15)
	draw_rect(card, Color("fffaf0"))
	draw_rect(Rect2(card.position.x + 5, card.position.y + 5, 16, 2), Color("8d5f3e"))
	draw_rect(Rect2(card.position.x + 8, card.position.y + 9, 10, 2), Color("c0392b"))


## A cake slice seen from the front: the cut face shows the layers and the
## top narrows back to the tip.
func _draw_slice(c: Vector2, w: float, h: float, layers: Array, top: Color, topping: Color) -> void:
	_plate(c, w * 0.62)
	var left := c.x - w * 0.5
	var tip := Vector2(c.x + w * 0.18, c.y - h - 12)
	draw_colored_polygon(PackedVector2Array([Vector2(left, c.y - h), Vector2(left + w, c.y - h), tip]), top)
	var band := h / layers.size()
	for i in layers.size():
		draw_rect(Rect2(left, c.y - h + i * band, w, band + 0.5), layers[i])
	draw_rect(Rect2(left, c.y - h - 3, w, 4), top.lightened(0.15))
	draw_circle(Vector2(c.x - 4, c.y - h - 8), 7, Color("fffaf1"))
	draw_circle(Vector2(c.x - 4, c.y - h - 14), 6, topping)
	draw_circle(Vector2(c.x - 6, c.y - h - 16), 1.8, Color(1, 1, 1, 0.6))


func _draw_shortcake_slice(c: Vector2) -> void:
	_draw_slice(c, 52, 40, [Color("fffaf1"), Color("f4d9a0"), Color("fffaf1"), Color("f4d9a0"), Color("fffaf1")], Color("fffaf1"), Color("d83f3a"))
	# Strawberries peeking out of the cream layer.
	for i in 3:
		DrawKit.ellipse(self, Vector2(c.x - 18 + i * 18, c.y - 24), Vector2(5, 3.5), Color("e2554f"), 10)


func _draw_whole_cake(c: Vector2, r: float, h: float, side: Color, top: Color, cream: Color, berry: Color) -> void:
	_plate(c, r + 10)
	DrawKit.ellipse(self, c + Vector2(0, -2), Vector2(r, r * 0.26), side.darkened(0.12))
	draw_rect(Rect2(c.x - r, c.y - 2 - h, r * 2, h), side)
	DrawKit.hgrad_rect(self, Rect2(c.x - r, c.y - 2 - h, r * 0.5, h), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0))
	DrawKit.ellipse(self, c + Vector2(0, -2 - h), Vector2(r, r * 0.26), top)
	for i in 6:
		var a := PI * 0.08 + i * PI * 0.168
		var p := c + Vector2(cos(a) * r * 0.82, -2 - h + sin(a) * r * 0.2)
		draw_circle(p + Vector2(0, -3), 5, cream)
		draw_circle(p + Vector2(0, -8), 4.2, berry)
		draw_circle(p + Vector2(-1.5, -9.5), 1.3, Color(1, 1, 1, 0.55))


func _draw_roll_cake(c: Vector2) -> void:
	_plate(c, 50)
	var sponge := Color("e8b878")
	DrawKit.rounded_rect(self, Rect2(c.x - 30, c.y - 36, 74, 34), sponge, 14)
	DrawKit.vgrad_rect(self, Rect2(c.x - 22, c.y - 34, 60, 6), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0))
	# Spiral cross-section on the cut end.
	var end := c + Vector2(-30, -19)
	DrawKit.ellipse(self, end, Vector2(15, 17), sponge.darkened(0.05))
	DrawKit.ellipse(self, end, Vector2(12, 14), Color("fffaf1"))
	draw_arc(end, 9, 0, TAU * 0.8, 16, sponge, 2.5, true)
	draw_arc(end + Vector2(1, 0), 4.5, PI, TAU * 1.3, 12, sponge, 2.5, true)
	for i in 3:
		draw_circle(Vector2(c.x - 6 + i * 18, c.y - 38), 5, Color("fffaf1"))
		draw_circle(Vector2(c.x - 6 + i * 18, c.y - 43), 4, Color("d83f3a"))


func _draw_tart(c: Vector2, r: float) -> void:
	_plate(c, r + 8)
	DrawKit.ellipse(self, c + Vector2(0, -3), Vector2(r, r * 0.28), Color("b8803f"))
	draw_rect(Rect2(c.x - r, c.y - 15, r * 2, 12), Color("d9a05b"))
	for i in int(r / 5):
		draw_rect(Rect2(c.x - r + 3 + i * 10, c.y - 14, 2, 10), Color("c08a48"))
	DrawKit.ellipse(self, c + Vector2(0, -15), Vector2(r, r * 0.28), Color("d9a05b"))
	DrawKit.ellipse(self, c + Vector2(0, -16), Vector2(r - 5, r * 0.22), Color("f6d98a"))
	var fruit := [Color("d83f3a"), Color("7fb04a"), Color("4b4f9a"), Color("f2a33a"), Color("d83f3a"), Color("4b4f9a")]
	for i in fruit.size():
		var a := i * TAU / fruit.size()
		draw_circle(c + Vector2(cos(a) * r * 0.55, -17 + sin(a) * r * 0.13), r * 0.15, fruit[i])
	draw_circle(c + Vector2(0, -19), r * 0.17, Color("d83f3a"))


func _draw_mont_blanc(c: Vector2) -> void:
	_plate(c, 30)
	DrawKit.ellipse(self, c + Vector2(0, -6), Vector2(24, 7), Color("d9a05b"))
	draw_rect(Rect2(c.x - 24, c.y - 12, 48, 6), Color("d9a05b"))
	# Piped chestnut cream, a dome of strands.
	var chestnut := Color("b98a5a")
	DrawKit.dome(self, c + Vector2(0, -12), Vector2(22, 34), chestnut, 20)
	for i in 5:
		var x := -16 + i * 8
		draw_line(c + Vector2(x, -12), c + Vector2(x * 0.4, -42), chestnut.darkened(0.15), 1.5, true)
	draw_circle(c + Vector2(0, -46), 7, Color("fffaf1"))
	DrawKit.ellipse(self, c + Vector2(0, -54), Vector2(6, 5), Color("8a5a2e"))


func _draw_pudding(c: Vector2) -> void:
	_plate(c, 30)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-24, -2), c + Vector2(24, -2), c + Vector2(17, -34), c + Vector2(-17, -34),
	]), Color("f3cf6a"))
	DrawKit.ellipse(self, c + Vector2(0, -34), Vector2(17, 5), Color("8a4a1e"))
	DrawKit.vgrad_rect(self, Rect2(c.x - 20, c.y - 30, 40, 7), Color(0.54, 0.29, 0.12, 0.8), Color(0.54, 0.29, 0.12, 0))
	draw_circle(c + Vector2(0, -40), 7, Color("fffaf1"))
	draw_circle(c + Vector2(0, -47), 4.5, Color("c62f3a"))
	draw_line(c + Vector2(0, -51), c + Vector2(5, -58), Color("5f7f45"), 1.5, true)
	draw_rect(Rect2(c.x - 16, c.y - 30, 3, 22), Color(1, 1, 1, 0.3))


func _draw_cupcake(c: Vector2, frosting: Color, sprinkle: Color) -> void:
	_plate(c, 22)
	var liner := Color("f2e6d0")
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-16, -26), c + Vector2(16, -26), c + Vector2(12, -2), c + Vector2(-12, -2),
	]), liner)
	for i in 5:
		draw_line(c + Vector2(-12 + i * 6, -25), c + Vector2(-9 + i * 4.5, -3), liner.darkened(0.12), 1.2)
	DrawKit.ellipse(self, c + Vector2(0, -30), Vector2(19, 8), frosting)
	DrawKit.ellipse(self, c + Vector2(0, -38), Vector2(14, 7), frosting.lightened(0.06))
	DrawKit.ellipse(self, c + Vector2(0, -45), Vector2(8, 5), frosting.lightened(0.12))
	draw_circle(c + Vector2(0, -51), 4, sprinkle)
	for i in 4:
		draw_rect(Rect2(c.x - 12 + i * 7, c.y - 34 - (i % 2) * 6, 3, 1.5), sprinkle)


func _draw_macarons(c: Vector2, colors: Array) -> void:
	_plate(c, 52)
	for i in colors.size():
		var p := c + Vector2(-40 + i * 20, -8 - (i % 2) * 3)
		var col: Color = colors[i]
		DrawKit.ellipse(self, p + Vector2(0, 0), Vector2(11, 6), col.darkened(0.08))
		draw_rect(Rect2(p.x - 9, p.y - 6, 18, 3), Color("fbf3e6"))
		DrawKit.ellipse(self, p + Vector2(0, -9), Vector2(11, 6), col)
		DrawKit.ellipse(self, p + Vector2(-3, -11), Vector2(4, 1.6), Color(1, 1, 1, 0.4))


func _draw_loaf_slices(c: Vector2) -> void:
	_plate(c, 40)
	for i in 2:
		var x := c.x - 34 + i * 30
		DrawKit.rounded_rect(self, Rect2(x, c.y - 38, 36, 36), Color("f6dd8a"), 5)
		draw_rect(Rect2(x, c.y - 38, 36, 5), Color("c98b3a"))
		# White glaze dripping off the top.
		draw_rect(Rect2(x, c.y - 42, 36, 6), Color("fffaf1"))
		for d in 3:
			DrawKit.rounded_rect(self, Rect2(x + 4 + d * 11, c.y - 38, 6, 6 + (d % 2) * 5), Color("fffaf1"), 3)
		draw_circle(Vector2(x + 30, c.y - 46), 3, Color("e9c43a"))


func _draw_choux(c: Vector2) -> void:
	_plate(c, 44)
	for p in [Vector2(-22, -14), Vector2(22, -14), Vector2(0, -30)]:
		var centre: Vector2 = c + p
		DrawKit.ellipse(self, centre, Vector2(18, 15), Color("d9a05b"), 20)
		DrawKit.ellipse(self, centre + Vector2(0, 5), Vector2(15, 2.2), Color("fffaf1"))
		DrawKit.ellipse(self, centre + Vector2(-5, -7), Vector2(7, 4), Color(1, 0.95, 0.85, 0.55))
		for d in 4:
			draw_circle(centre + Vector2(-8 + d * 5, -9 + (d % 2) * 2), 1.4, Color(1, 1, 1, 0.8))


func _draw_pastry_tray(base: Vector2) -> void:
	_shadow(base.x, 130)
	DrawKit.rounded_rect(self, Rect2(base.x - 64, base.y - 12, 128, 12), Color("6b4530"), 4)
	# Croissants.
	for i in 3:
		var c := base + Vector2(-36 + i * 36, -22 - (i % 2) * 6)
		var golden := Color("d9a05b").darkened(i * 0.05)
		for s in 5:
			var t := (s - 2) / 2.0
			DrawKit.ellipse(self, c + Vector2(t * 13, absf(t) * 5), Vector2(9 - absf(t) * 2, 10 - absf(t) * 2.5), golden.darkened(absf(t) * 0.12), 14)
		draw_line(c + Vector2(-6, -8), c + Vector2(-4, 6), Color("a86e34"), 1.5)
		draw_line(c + Vector2(6, -8), c + Vector2(4, 6), Color("a86e34"), 1.5)


func _draw_espresso_machine(base: Vector2) -> void:
	var body := Rect2(base.x, base.y - 140, 200, 140)
	_shadow(body.get_center().x, 220)
	# Cups warming on top.
	for i in 3:
		var cup := Vector2(body.position.x + 40 + i * 52, body.position.y - 4)
		draw_colored_polygon(PackedVector2Array([cup + Vector2(-14, -24), cup + Vector2(14, -24), cup + Vector2(11, 0), cup + Vector2(-11, 0)]), Color("f1e9dc"))
	DrawKit.rounded_rect(self, Rect2(body.position.x - 4, body.position.y - 6, body.size.x + 8, 12), Color("3a3633"), 4)
	DrawKit.rounded_rect(self, body, CREAM_ENAMEL, 14)
	DrawKit.hgrad_rect(self, Rect2(body.position.x + 8, body.position.y + 10, 16, body.size.y - 20), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0))
	# Steel front panel and pressure gauge.
	DrawKit.rounded_rect(self, Rect2(body.position.x + 22, body.position.y + 18, body.size.x - 44, 52), STEEL, 10)
	draw_circle(Vector2(body.get_center().x, body.position.y + 44), 19, STEEL_DARK)
	draw_circle(Vector2(body.get_center().x, body.position.y + 44), 16, Color("f8f3ea"))
	draw_line(Vector2(body.get_center().x, body.position.y + 44), Vector2(body.get_center().x + 9, body.position.y + 36), Color("c0392b"), 2.0, true)
	# Two group heads with portafilters.
	for gx in [body.position.x + 56, body.position.x + 144]:
		draw_rect(Rect2(gx - 18, body.position.y + 78, 36, 14), STEEL_DARK)
		DrawKit.rounded_rect(self, Rect2(gx - 22, body.position.y + 90, 44, 12), Color("2a2523"), 4)
		draw_line(Vector2(gx + 20, body.position.y + 96), Vector2(gx + 48, body.position.y + 104), Color("2a2523"), 7.0, true)
		# Little cup under the spout.
		draw_colored_polygon(PackedVector2Array([Vector2(gx - 12, body.end.y - 30), Vector2(gx + 12, body.end.y - 30), Vector2(gx + 9, body.end.y - 12), Vector2(gx - 9, body.end.y - 12)]), Color("f1e9dc"))
	# Drip tray and steam wand.
	DrawKit.rounded_rect(self, Rect2(body.position.x + 10, body.end.y - 12, body.size.x - 20, 12), STEEL_DARK, 3)
	draw_line(Vector2(body.end.x - 4, body.position.y + 70), Vector2(body.end.x + 14, body.position.y + 120), STEEL, 5.0, true)


func _draw_grinder(base: Vector2) -> void:
	_shadow(base.x + 4, 70)
	DrawKit.rounded_rect(self, Rect2(base.x - 26, base.y - 90, 52, 90), Color("2f2a27"), 8)
	draw_rect(Rect2(base.x - 20, base.y - 84, 6, 70), Color(1, 1, 1, 0.08))
	# Hopper full of beans.
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 30, base.y - 150), Vector2(base.x + 30, base.y - 150), Vector2(base.x + 14, base.y - 92), Vector2(base.x - 14, base.y - 92),
	]), Color(0.85, 0.9, 0.92, 0.3))
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 24, base.y - 128), Vector2(base.x + 24, base.y - 128), Vector2(base.x + 14, base.y - 94), Vector2(base.x - 14, base.y - 94),
	]), Color("4a2a18"))
	draw_rect(Rect2(base.x - 32, base.y - 156, 64, 8), Color("2f2a27"))


func _draw_pour_over(base: Vector2) -> void:
	_shadow(base.x, 90)
	# Glass carafe with coffee.
	var carafe := Rect2(base.x - 34, base.y - 66, 68, 64)
	DrawKit.rounded_rect(self, carafe, Color(0.85, 0.92, 0.95, 0.25), 16)
	DrawKit.rounded_rect(self, Rect2(carafe.position.x + 4, carafe.position.y + 26, carafe.size.x - 8, 34), Color("3a1e10"), 12)
	draw_rect(Rect2(carafe.position.x + 8, carafe.position.y + 8, 4, 46), Color(1, 1, 1, 0.35))
	draw_rect(Rect2(base.x - 16, carafe.position.y - 8, 32, 10), Color("6b4530"))
	# Ceramic dripper.
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 40, base.y - 120), Vector2(base.x + 40, base.y - 120), Vector2(base.x + 14, base.y - 74), Vector2(base.x - 14, base.y - 74),
	]), Color("c98b5a"))
	draw_rect(Rect2(base.x - 42, base.y - 124, 84, 7), Color("d89c6a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 34, base.y - 117), Vector2(base.x - 20, base.y - 117), Vector2(base.x - 8, base.y - 80), Vector2(base.x - 12, base.y - 80),
	]), Color(1, 1, 1, 0.18))


func _draw_kettle(base: Vector2) -> void:
	_shadow(base.x, 90)
	var black := Color("221d1b")
	DrawKit.ellipse(self, base + Vector2(0, -30), Vector2(38, 30), black, 32)
	draw_rect(Rect2(base.x - 38, base.y - 30, 76, 30), black)
	DrawKit.ellipse(self, base + Vector2(0, -62), Vector2(14, 5), Color("3a3330"))
	# Gooseneck spout and handle.
	var spout := DrawKit.curve_points(base + Vector2(-30, -14), base + Vector2(-72, -26), base + Vector2(-70, -86), 14)
	draw_polyline(spout, black, 7.0, true)
	draw_arc(base + Vector2(40, -36), 22, -PI * 0.55, PI * 0.45, 14, black, 7.0, true)
	draw_arc(base + Vector2(-8, -34), 22, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.25), 4.0, true)

