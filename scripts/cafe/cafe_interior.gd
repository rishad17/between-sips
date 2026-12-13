extends PlaceholderLayer
## Café interior back layer (placeholder art): walls, chalkboard menu, shelves,
## window frames, window sill, floor and rug.
##
## Painted replacement: 1920x1080 PNG with the window glass area left
## TRANSPARENT so the outside view and rain show through (see CafeLayout.WINDOW_RECT).

const WOOD_DARK := Color("2c1b12")
const WOOD_MID := Color("4c3021")
const WOOD_LIGHT := Color("7c5134")
const WOOD_HIGHLIGHT := Color("a8744a")
const CHALK := Color("efe9dc")

## Wallpaper and floor come from the styles chosen in Decorate > Styles.
## (When a painted art_texture is assigned, the painting is shown as-is.)
var _wall := {}
var _floor := {}


func _ready() -> void:
	_read_styles()
	DecorState.style_changed.connect(func(kind: String) -> void:
		if kind == "wallpaper" or kind == "floor":
			_read_styles()
			queue_redraw()
	)


func _read_styles() -> void:
	_wall = DecorState.get_style("wallpaper")
	_floor = DecorState.get_style("floor")


func _style_color(style: Dictionary, key: String, fallback: String) -> Color:
	return Color(style.get(key, fallback))


func _draw_placeholder() -> void:
	_draw_walls()
	_draw_brick_wall()
	_draw_side_shelf()
	_draw_chalkboard()
	_draw_shelves()
	_draw_pillar()
	_draw_window_frames()
	_draw_sill()
	_draw_floor()


# --- Walls -----------------------------------------------------------------

func _draw_walls() -> void:
	var window := CafeLayout.WINDOW_RECT
	# Wall pieces around (never over) the window opening.
	var pieces := [
		Rect2(0, 0, window.position.x, 1080),
		Rect2(window.end.x, 0, 1920 - window.end.x, 1080),
		Rect2(window.position.x, 0, window.size.x, window.position.y),
		Rect2(window.position.x, window.end.y, window.size.x, 1080 - window.end.y),
	]
	var wall_top := _style_color(_wall, "wall_top", "#3b2519")
	var wall_bottom := _style_color(_wall, "wall_bottom", "#553623")
	for rect in pieces:
		DrawKit.vgrad_rect(self, rect, wall_top, wall_bottom)
	_draw_wall_pattern(pieces)

	# Vertical wood panelling on the left wall.
	for i in 8:
		var x := i * 60.0
		DrawKit.hgrad_rect(self, Rect2(x, 58, 60, 1022), Color(1, 1, 1, 0.02), Color(0, 0, 0, 0.06))
		draw_line(Vector2(x, 58), Vector2(x, 1080), Color(0, 0, 0, 0.25), 2.0)

	# Ceiling beam.
	DrawKit.vgrad_rect(self, Rect2(0, 0, 1920, CafeLayout.CEILING_HEIGHT), Color("1d120c"), Color("2d1c13"))
	draw_rect(Rect2(0, CafeLayout.CEILING_HEIGHT - 4, 1920, 4), Color("5a3a26"))
	DrawKit.vgrad_rect(self, Rect2(0, CafeLayout.CEILING_HEIGHT, 1920, 24), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))


## Optional wallpaper pattern (stripes / little flowers) on the plain wall areas.
func _draw_wall_pattern(pieces: Array) -> void:
	var pattern: String = _wall.get("pattern", "none")
	if pattern == "none":
		return
	var tint := _style_color(_wall, "brick_b", "#8a5238")
	for rect in pieces:
		var r: Rect2 = rect
		if pattern == "stripes":
			var x := r.position.x
			while x < r.end.x:
				draw_rect(Rect2(x, r.position.y, 14, r.size.y).intersection(r), Color(tint, 0.18))
				x += 44
		elif pattern == "floral":
			var rng := RandomNumberGenerator.new()
			rng.seed = 17
			var y := r.position.y + 30
			var row := 0
			while y < r.end.y:
				var x := r.position.x + (30.0 if row % 2 else 0.0)
				while x < r.end.x:
					for p in 5:
						draw_circle(Vector2(x, y) + Vector2.UP.rotated(p * TAU / 5.0) * 5.0, 3.2, Color(tint.lightened(0.3), 0.22))
					draw_circle(Vector2(x, y), 2.4, Color(1.0, 0.85, 0.55, 0.25))
					x += 60
				y += 52
				row += 1


func _draw_brick_wall() -> void:
	var area := Rect2(470, CafeLayout.CEILING_HEIGHT, 320, 720)
	draw_rect(area, _style_color(_wall, "mortar", "#3a2219"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var brick := Vector2(54, 22)
	var row := 0
	var y := area.position.y + 2
	while y < area.end.y:
		var x := area.position.x - (brick.x * 0.5 if row % 2 == 1 else 0.0)
		while x < area.end.x:
			var rect := Rect2(x + 2, y, brick.x - 3, brick.y - 3).intersection(area)
			if rect.has_area():
				var tone := _style_color(_wall, "brick_a", "#6e3d2c").lerp(_style_color(_wall, "brick_b", "#8a5238"), rng.randf()).darkened(rng.randf_range(0.0, 0.25))
				draw_rect(rect, tone)
				draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2)), Color(1, 1, 1, 0.05))
			x += brick.x
		y += brick.y
		row += 1
	# Warm light falling down the bricks.
	DrawKit.vgrad_rect(self, area, Color(0, 0, 0, 0.35), Color(0.2, 0.08, 0.0, 0.1))
	DrawKit.hgrad_rect(self, area, Color(0, 0, 0, 0.25), Color(0, 0, 0, 0))


# --- Left wall -------------------------------------------------------------

func _draw_side_shelf() -> void:
	# Narrow shelf column on the far left edge with bottles.
	draw_rect(Rect2(0, 70, 92, 700), Color(0, 0, 0, 0.18))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for shelf_y in [220.0, 400.0, 580.0]:
		var x := 8.0
		while x < 78.0:
			var kind := rng.randi() % 3
			if kind == 0:
				x += _bottle(Vector2(x, shelf_y), rng) + 6
			else:
				x += _jar(Vector2(x, shelf_y), rng) + 6
		_shelf_board(Rect2(0, shelf_y, 96, 12))


func _draw_chalkboard() -> void:
	var frame := Rect2(110, 106, 340, 462)
	DrawKit.rounded_rect(self, frame.grow(6), Color(0, 0, 0, 0.3), 14)
	DrawKit.rounded_rect(self, frame, Color("5e3c27"), 12)
	DrawKit.rounded_rect(self, frame.grow(-4), Color("7a5236"), 10)
	var board := frame.grow(-18)
	DrawKit.vgrad_rect(self, board, Color("24302b"), Color("19211e"))
	# Chalk dust smudges.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 7:
		DrawKit.ellipse(self, Vector2(rng.randf_range(board.position.x + 40, board.end.x - 40), rng.randf_range(board.position.y + 40, board.end.y - 40)),
			Vector2(rng.randf_range(40, 90), rng.randf_range(10, 22)), Color(1, 1, 1, 0.025))

	var chalk_font := UITheme.font("chalk")
	draw_string(chalk_font, Vector2(150, 190), "Menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 50, CHALK)
	# Little cup doodle beside the title.
	var cup := Vector2(330, 158)
	draw_polyline(PackedVector2Array([cup, cup + Vector2(6, 24), cup + Vector2(34, 24), cup + Vector2(40, 0)]), CHALK, 2.5, true)
	draw_arc(cup + Vector2(44, 10), 7, -PI * 0.5, PI * 0.5, 10, CHALK, 2.5, true)
	draw_line(cup + Vector2(-6, 30), cup + Vector2(46, 30), CHALK, 2.5, true)
	draw_polyline(PackedVector2Array([cup + Vector2(14, -6), cup + Vector2(10, -14), cup + Vector2(14, -22)]), Color(CHALK, 0.7), 2.0, true)
	draw_polyline(PackedVector2Array([cup + Vector2(24, -6), cup + Vector2(20, -14), cup + Vector2(24, -22)]), Color(CHALK, 0.7), 2.0, true)

	# The menu text itself is drawn by ChalkboardMenu (chalkboard_menu.gd) so it
	# stays live (unlocks, weather specials) even after this layer gets painted art.
	# (The little chalk heart sits right after the special's text, so it is drawn there too.)
	# Chalk tray.
	draw_rect(Rect2(118, 566, 324, 10), Color("5e3c27"))
	draw_rect(Rect2(160, 560, 20, 6), CHALK)
	draw_rect(Rect2(196, 561, 14, 5), Color("f2b8b0"))


func _draw_shelves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# The middle of the brick wall is left open as a "gallery wall" for
	# paintings and clocks the player hangs in Decorate mode.
	var shelf_ys := [190.0, 316.0, 694.0]
	for index in shelf_ys.size():
		var shelf_y: float = shelf_ys[index]
		var x := 492.0
		while x < 752.0:
			var kind := rng.randi() % 6
			var used := 0.0
			match kind:
				0, 1: used = _jar(Vector2(x, shelf_y), rng)
				2: used = _bottle(Vector2(x, shelf_y), rng)
				3: used = _tin(Vector2(x, shelf_y), rng)
				4: used = _books(Vector2(x, shelf_y), rng)
				5: used = _small_plant(Vector2(x, shelf_y), rng)
			x += used + rng.randf_range(6, 14)
		_shelf_board(Rect2(476, shelf_y, 304, 14))
	# Trailing pothos from the top shelf.
	_vine(Vector2(500, 190), Vector2(470, 300), Vector2(520, 380), 9)
	_vine(Vector2(740, 190), Vector2(780, 260), Vector2(745, 330), 7)


func _shelf_board(rect: Rect2) -> void:
	DrawKit.vgrad_rect(self, Rect2(rect.position.x, rect.end.y, rect.size.x, 18), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
	draw_rect(rect, WOOD_LIGHT)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), WOOD_HIGHLIGHT)
	draw_rect(Rect2(rect.position.x, rect.end.y - 3, rect.size.x, 3), WOOD_MID)


func _draw_pillar() -> void:
	DrawKit.hgrad_rect(self, Rect2(790, 58, 42, 1022), Color("3b261a"), Color("24170f"))
	draw_rect(Rect2(792, 58, 3, 1022), Color(1, 1, 1, 0.07))


# --- Shelf items -------------------------------------------------------------
# Each returns the width it used. `base` is the bottom-left corner standing on the shelf.

func _jar(base: Vector2, rng: RandomNumberGenerator) -> float:
	var width := rng.randf_range(30, 42)
	var height := rng.randf_range(44, 66)
	var contents := [Color("4a2c1c"), Color("5e6a38"), Color("e7dfcf"), Color("8aa65a"), Color("7a4a2a"), Color("c9894e")]
	var body := Rect2(base.x, base.y - height, width, height)
	draw_rect(Rect2(body.position.x + 2, base.y - 3, width, 3), Color(0, 0, 0, 0.3))
	DrawKit.rounded_rect(self, body, Color(0.85, 0.9, 0.92, 0.18), 6)
	var fill := height * rng.randf_range(0.45, 0.8)
	DrawKit.rounded_rect(self, Rect2(body.position.x + 3, base.y - fill, width - 6, fill - 3), contents[rng.randi() % contents.size()], 4)
	draw_rect(Rect2(body.position.x - 1, body.position.y - 7, width + 2, 9), WOOD_LIGHT if rng.randf() < 0.5 else Color("8f8a82"))
	draw_rect(Rect2(body.position.x + 5, body.position.y + 6, 3, height - 16), Color(1, 1, 1, 0.3))
	if rng.randf() < 0.6:
		draw_rect(Rect2(body.position.x + 8, base.y - height * 0.55, width - 16, 12), Color("efe3cc"))
	return width


func _bottle(base: Vector2, rng: RandomNumberGenerator) -> float:
	var width := rng.randf_range(18, 26)
	var height := rng.randf_range(54, 76)
	var liquids := [Color("b5651d"), Color("8a2f4a"), Color("e8d2a0"), Color("6b3b1f"), Color("c9a04a")]
	var liquid: Color = liquids[rng.randi() % liquids.size()]
	var body_height := height * 0.62
	draw_rect(Rect2(base.x + 2, base.y - 3, width, 3), Color(0, 0, 0, 0.3))
	DrawKit.rounded_rect(self, Rect2(base.x, base.y - body_height, width, body_height), Color(liquid, 0.88), 5)
	draw_rect(Rect2(base.x + width * 0.32, base.y - height, width * 0.36, height - body_height + 4), Color(liquid.darkened(0.2), 0.9))
	draw_rect(Rect2(base.x + width * 0.28, base.y - height - 5, width * 0.44, 7), Color("2a1d16"))
	draw_rect(Rect2(base.x + 4, base.y - body_height + 6, 3, body_height - 14), Color(1, 1, 1, 0.3))
	draw_rect(Rect2(base.x + 3, base.y - body_height * 0.62, width - 6, body_height * 0.3), Color("f0e4cc"))
	return width


func _tin(base: Vector2, rng: RandomNumberGenerator) -> float:
	var width := rng.randf_range(32, 40)
	var height := rng.randf_range(36, 48)
	var tones := [Color("a9c19f"), Color("d9918a"), Color("e8d4b0"), Color("9db4d6"), Color("c46f4a")]
	var tone: Color = tones[rng.randi() % tones.size()]
	draw_rect(Rect2(base.x + 2, base.y - 3, width, 3), Color(0, 0, 0, 0.3))
	DrawKit.rounded_rect(self, Rect2(base.x, base.y - height, width, height), tone, 4)
	draw_rect(Rect2(base.x, base.y - height, width, 6), tone.darkened(0.2))
	draw_rect(Rect2(base.x, base.y - height * 0.55, width, 10), Color("f5ead7", 0.85))
	draw_rect(Rect2(base.x + 4, base.y - height + 8, 3, height - 12), Color(1, 1, 1, 0.22))
	return width


func _books(base: Vector2, rng: RandomNumberGenerator) -> float:
	var tones := [Color("7a3e3a"), Color("3f5a4a"), Color("c7a46a"), Color("4b4f72"), Color("8f6a4a")]
	var x := base.x
	var count := rng.randi_range(3, 5)
	for i in count:
		var width := rng.randf_range(9, 14)
		var height := rng.randf_range(48, 66)
		var tone: Color = tones[rng.randi() % tones.size()]
		draw_rect(Rect2(x, base.y - height, width, height), tone)
		draw_rect(Rect2(x, base.y - height + 8, width, 3), Color("e8c98a", 0.6))
		x += width + 1
	return x - base.x


func _small_plant(base: Vector2, rng: RandomNumberGenerator) -> float:
	var pot := Rect2(base.x + 4, base.y - 26, 30, 26)
	draw_colored_polygon(PackedVector2Array([pot.position, Vector2(pot.end.x, pot.position.y),
		Vector2(pot.end.x - 4, pot.end.y), Vector2(pot.position.x + 4, pot.end.y)]), Color("b86a45"))
	draw_rect(Rect2(pot.position.x - 2, pot.position.y, pot.size.x + 4, 6), Color("c97b55"))
	var green := Color("6f9a55")
	for i in 6:
		var angle := -PI * 0.5 + rng.randf_range(-1.0, 1.0)
		DrawKit.leaf(self, pot.position + Vector2(15, 2), angle, rng.randf_range(20, 32), 11, green.darkened(rng.randf_range(0.0, 0.3)))
	return 38.0


func _vine(start: Vector2, control: Vector2, end: Vector2, leaves: int) -> void:
	var points := DrawKit.curve_points(start, control, end, 20)
	draw_polyline(points, Color("3f5a30"), 2.0, true)
	for i in leaves:
		var t := (i + 1) / float(leaves + 1)
		var p := points[int(t * (points.size() - 1))]
		var side := 1.0 if i % 2 == 0 else -1.0
		DrawKit.leaf(self, p, PI * 0.5 + side * 0.9, 20, 13, Color("6f9a55").darkened(0.1 * (i % 3)))


# --- Windows ----------------------------------------------------------------

func _draw_window_frames() -> void:
	var window := CafeLayout.WINDOW_RECT
	var frame := CafeLayout.WINDOW_FRAME
	# Glass: faint warm reflection of the room at the bottom of each pane, and soft glare.
	for pane in _panes():
		DrawKit.vgrad_rect(self, Rect2(pane.position.x, pane.end.y - pane.size.y * 0.45, pane.size.x, pane.size.y * 0.45),
			Color(1.0, 0.7, 0.4, 0.0), Color(1.0, 0.72, 0.42, 0.13))
		var glare := PackedVector2Array([
			pane.position + Vector2(pane.size.x * 0.15, 0), pane.position + Vector2(pane.size.x * 0.32, 0),
			pane.position + Vector2(pane.size.x * 0.02, pane.size.y), pane.position + Vector2(-pane.size.x * 0.15, pane.size.y),
		])
		var clipped := Geometry2D.intersect_polygons(glare, _rect_polygon(pane))
		for polygon in clipped:
			draw_colored_polygon(polygon, Color(1, 1, 1, 0.035))

	var outer := Color("2b1a11")
	var bevel := Color("6a4630")
	var bars := [
		Rect2(window.position.x, window.position.y, window.size.x, frame),
		Rect2(window.position.x, window.end.y - frame, window.size.x, frame),
		Rect2(window.position.x, window.position.y, frame, window.size.y),
		Rect2(window.end.x - frame, window.position.y, frame, window.size.y),
		Rect2(window.position.x, CafeLayout.TRANSOM.x, window.size.x, CafeLayout.TRANSOM.y),
	]
	for mullion in CafeLayout.MULLIONS:
		bars.append(Rect2(mullion.x, window.position.y, mullion.y, window.size.y))
	for bar in bars:
		draw_rect(bar, outer)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x, 2)), bevel)
		draw_rect(Rect2(bar.position, Vector2(2, bar.size.y)), Color(bevel, 0.6))
	# Small latch handles.
	for mullion in CafeLayout.MULLIONS:
		DrawKit.rounded_rect(self, Rect2(mullion.x + 4, 500, 10, 26), Color("b8925a"), 4)


func _panes() -> Array[Rect2]:
	var window := CafeLayout.WINDOW_RECT
	var frame := CafeLayout.WINDOW_FRAME
	var xs := [window.position.x + frame]
	for mullion in CafeLayout.MULLIONS:
		xs.append(mullion.x)
		xs.append(mullion.x + mullion.y)
	xs.append(window.end.x - frame)
	var rows := [
		Vector2(window.position.y + frame, CafeLayout.TRANSOM.x),
		Vector2(CafeLayout.TRANSOM.x + CafeLayout.TRANSOM.y, window.end.y - frame),
	]
	var panes: Array[Rect2] = []
	for row in rows:
		for i in range(0, xs.size(), 2):
			panes.append(Rect2(xs[i], row.x, xs[i + 1] - xs[i], row.y - row.x))
	return panes


func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _draw_sill() -> void:
	var sill := Rect2(812, CafeLayout.SILL_Y, 1096, 24)
	DrawKit.vgrad_rect(self, Rect2(sill.position.x, sill.end.y, sill.size.x, 26), Color(0, 0, 0, 0.4), Color(0, 0, 0, 0))
	DrawKit.vgrad_rect(self, sill, WOOD_HIGHLIGHT, WOOD_LIGHT)
	draw_rect(Rect2(sill.position, Vector2(sill.size.x, 2)), Color("c89464"))
	# Wainscot panels below the window.
	var wall := Rect2(832, sill.end.y, 1088, CafeLayout.FLOOR_Y - sill.end.y)
	DrawKit.vgrad_rect(self, wall, Color("4a2e1f"), Color("3a2418"))
	var x := wall.position.x + 18
	while x + 150 < wall.end.x:
		var panel := Rect2(x, wall.position.y + 18, 150, wall.size.y - 34)
		draw_rect(panel, Color(0, 0, 0, 0.14))
		draw_rect(Rect2(panel.position.x, panel.end.y - 2, panel.size.x, 2), Color(1, 1, 1, 0.06))
		x += 172


# --- Floor -----------------------------------------------------------------

func _draw_floor() -> void:
	var floor_rect := Rect2(832, CafeLayout.FLOOR_Y, 1088, 1080 - CafeLayout.FLOOR_Y)
	DrawKit.vgrad_rect(self, floor_rect, _style_color(_floor, "top", "#5a3a27"), _style_color(_floor, "bottom", "#3f281b"))
	draw_rect(Rect2(floor_rect.position, Vector2(floor_rect.size.x, 6)), Color("2b1a11"))
	match _floor.get("pattern", "planks"):
		"checker":
			_draw_floor_tiles(floor_rect, true)
		"tiles":
			_draw_floor_tiles(floor_rect, false)
		_:
			_draw_floor_planks(floor_rect)
	_draw_floor_shine(floor_rect)
	_draw_rug()


## Anime-style glossy floor: soft reflections of the three window panes and
## warm pools of lamplight.
func _draw_floor_shine(floor_rect: Rect2) -> void:
	var panes := [Vector2(850, 1181), Vector2(1199, 1521), Vector2(1539, 1890)]
	for pane in panes:
		var top_y := floor_rect.position.y + 8
		var poly := PackedVector2Array([
			Vector2(pane.x + 30, top_y), Vector2(pane.y - 30, top_y),
			Vector2(pane.y + 40, 1080), Vector2(pane.x + 90, 1080)])
		var colors := PackedColorArray([Color(0.8, 0.88, 1.0, 0.16), Color(0.8, 0.88, 1.0, 0.16),
			Color(0.8, 0.88, 1.0, 0.0), Color(0.8, 0.88, 1.0, 0.0)])
		draw_polygon(poly, colors)
	for lamp in CafeLayout.PENDANT_LAMPS:
		if lamp.x < floor_rect.position.x:
			continue
		var pool := Vector2(lamp.x, floor_rect.position.y + 120)
		for k in 3:
			DrawKit.ellipse(self, pool, Vector2(170 - k * 45, 34 - k * 9), Color(1.0, 0.78, 0.5, 0.05 + k * 0.025), 32)


func _draw_floor_planks(floor_rect: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var y := floor_rect.position.y + 6
	var row_height := 20.0
	while y < 1080:
		var x := floor_rect.position.x - rng.randf_range(0, 200)
		while x < floor_rect.end.x:
			var plank_length := rng.randf_range(180, 320)
			draw_rect(Rect2(x, y, plank_length, row_height), Color(1, 1, 1, rng.randf_range(0.0, 0.04)))
			draw_line(Vector2(x, y), Vector2(x, y + row_height), Color(0, 0, 0, 0.3), 1.5)
			x += plank_length
		draw_line(Vector2(floor_rect.position.x, y), Vector2(floor_rect.end.x, y), Color(0, 0, 0, 0.32), 1.5)
		y += row_height
		row_height *= 1.16  # Planks get taller toward the viewer: a hint of perspective.


## Square tiles that grow toward the viewer. checker = alternate dark tiles.
func _draw_floor_tiles(floor_rect: Rect2, checker: bool) -> void:
	var y := floor_rect.position.y + 6
	var row_height := 18.0
	var row := 0
	var dark := _style_color(_floor, "bottom", "#3f281b").darkened(0.35)
	while y < 1080:
		var tile_width := row_height * 2.2
		var x := floor_rect.position.x - fmod(row * tile_width * 0.5, tile_width) if not checker else floor_rect.position.x
		var col := 0
		while x < floor_rect.end.x:
			var rect := Rect2(x, y, tile_width, row_height).intersection(floor_rect)
			if checker and (row + col) % 2 == 1:
				draw_rect(rect, Color(dark, 0.75))
			elif not checker:
				draw_rect(rect, Color(1, 1, 1, 0.03 * (col % 3)))
			draw_line(Vector2(x, y), Vector2(x, y + row_height), Color(0, 0, 0, 0.25), 1.5)
			x += tile_width
			col += 1
		draw_line(Vector2(floor_rect.position.x, y), Vector2(floor_rect.end.x, y), Color(0, 0, 0, 0.28), 1.5)
		y += row_height
		row_height *= 1.18
		row += 1


func _draw_rug() -> void:
	var rug: Array = _floor.get("rug", ["#8a5f5a", "#a87a6e", "#8f6460"])
	var rug_center := Vector2(1450, 1000)
	DrawKit.ellipse(self, rug_center + Vector2(0, 6), Vector2(400, 74), Color(0, 0, 0, 0.25), 48)
	DrawKit.ellipse(self, rug_center, Vector2(396, 70), Color(rug[0]), 48)
	DrawKit.ellipse(self, rug_center, Vector2(360, 58), Color(rug[1]), 48)
	DrawKit.ellipse(self, rug_center, Vector2(330, 50), Color(rug[2]), 48)
	var trim := DrawKit.ellipse_points(rug_center, Vector2(300, 42), 48)
	trim.append(trim[0])
	draw_polyline(trim, Color("e3c7a2", 0.45), 2.0, true)
