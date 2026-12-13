class_name CafeTables
extends Node
## The two-person tables and their chairs (placeholder art drawn in code).
##
## On _ready it adds one node per chair and per table to its parent, the
## y-sorted FloorCustomers layer, at the depth of the seats. So guests
## sitting at the back row are hidden behind front-row tables, and walkers
## pass in front. Chairs and tables are drawn just BEFORE the guests at their
## seats: guests' hands rest on the table top, their backs against the chair.
##
## Style: anime-like flat colours with soft painted shading, warm-brown
## outlines and a bright rim of window light. Sizes scale with the table's
## depth (CafeLayout.TABLES), so the back row looks farther away.
##
## Served orders show as cups (and a plate) on the table: Customer calls
## CafeTables.set_cup(seat_id, colour, has_food) and clear_cup(seat_id).

const WOOD := Color("8a5a39")
const WOOD_DARK := Color("4e3022")
const WOOD_LIGHT := Color("b47c50")
const LINE := Color("2e1c13")
const WINDOW_LIGHT := Color(0.82, 0.88, 1.0)
const CUSHIONS := [Color("e0a49a"), Color("a9c19f"), Color("ecd9b6"), Color("9db4d6")]

## seat id -> {"color": Color, "food": bool}
static var cups := {}
static var _pieces: Array = []


static func set_cup(seat_id: String, color: Color, has_food: bool) -> void:
	CafeTables.cups[seat_id] = {"color": color, "food": has_food}
	_redraw_all()


static func clear_cup(seat_id: String) -> void:
	if CafeTables.cups.erase(seat_id):
		_redraw_all()


static func _redraw_all() -> void:
	for piece in _pieces:
		if is_instance_valid(piece):
			piece.queue_redraw()


func _ready() -> void:
	cups.clear()
	_pieces.clear()
	var i := 0
	for table in CafeLayout.TABLES:
		for seat in CafeLayout.get_seats():
			if seat.table == table.id:
				_add_piece("chair", table, seat, seat.pos.y - 2.0, CUSHIONS[i % CUSHIONS.size()])
				i += 1
		# The table is drawn after the chairs, just before the guests (hands on top).
		_add_piece("table", table, {}, table.center.y + CafeLayout.SEAT_BELOW_TOP * table.depth - 1.0, Color.WHITE)


func _add_piece(kind: String, table: Dictionary, seat: Dictionary, depth_y: float, cushion: Color) -> void:
	var piece := Piece.new()
	piece.kind = kind
	piece.table = table
	piece.seat = seat
	piece.cushion = cushion
	piece.name = "%s_%s" % [kind.capitalize(), seat.get("id", table.id)]
	piece.position = Vector2(0, depth_y)
	_pieces.append(piece)
	get_parent().add_child.call_deferred(piece)


class Piece extends Node2D:
	var kind := "table"
	var table := {}
	var seat := {}
	var cushion := Color.WHITE
	## Phones: like PlaceholderLayer, each piece is drawn once into a small
	## off-screen image and shown as one draw call (tables re-bake when a cup
	## or plate changes). PCs draw live.
	var is_bake_copy := false
	var _bake_viewport: SubViewport
	var _bake_copy: Piece
	var _bake_rect := Rect2()
	var _bake_ready := false
	var _bake_queued := false
	var _baked_key := 0
	var _showing_bake := false

	func _draw() -> void:
		if not is_bake_copy and PlaceholderLayer.bake_enabled() and get_viewport() == get_tree().root:
			if _bake_ready:
				draw_texture(_bake_viewport.get_texture(), _bake_rect.position - position)
			else:
				_draw_live()
			if not _showing_bake and (not _bake_ready or _state_key() != _baked_key):
				_bake()
			_showing_bake = false
			return
		_draw_live()

	func _draw_live() -> void:
		draw_set_transform(-position)  # Draw in café coordinates.
		if kind == "chair":
			_draw_chair()
		else:
			_draw_table()

	## What this piece's drawing depends on (a table's cups and plates).
	func _state_key() -> int:
		var served := []
		if kind == "table":
			for s in CafeLayout.get_seats():
				if s.table == table.id and CafeTables.cups.has(s.id):
					served.append([s.id, CafeTables.cups[s.id]])
		return hash([kind, table, seat, cushion, served])

	## The café-space area this piece draws into (generous, from its geometry).
	func _bounds() -> Rect2:
		if kind == "chair":
			var d: float = seat.depth
			var hip: Vector2 = seat.pos
			var top := hip.y + 4.0 * d - 135.0 * d
			return Rect2(hip.x - 85.0 * d, top, 170.0 * d, seat.floor_y + 14.0 - top)
		var td: float = table.depth
		var c: Vector2 = table.center
		var r: Vector2 = table.radii * td
		var floor_y := c.y + (CafeLayout.SEAT_BELOW_TOP + CafeLayout.SEAT_LEG_DROP) * td
		return Rect2(c.x - r.x - 24.0, c.y - 56.0 * td, r.x * 2.0 + 48.0, floor_y + 16.0 - (c.y - 56.0 * td))

	func _bake() -> void:
		if _bake_queued:
			return
		_bake_queued = true
		await get_tree().process_frame
		if not is_inside_tree():
			_bake_queued = false
			return
		if _bake_viewport == null:
			var bounds := _bounds()
			_bake_rect = Rect2(bounds.position.floor(), (bounds.size + Vector2(2, 2)).ceil())
			_bake_viewport = SubViewport.new()
			_bake_viewport.size = Vector2i(_bake_rect.size)
			_bake_viewport.transparent_bg = true
			_bake_viewport.disable_3d = true
			_bake_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_bake_copy = Piece.new()
			_bake_copy.is_bake_copy = true
			_bake_copy.kind = kind
			_bake_copy.table = table
			_bake_copy.seat = seat
			_bake_copy.cushion = cushion
			_bake_copy.position = position
			_bake_viewport.add_child(_bake_copy)
			add_child(_bake_viewport)
			# Show only this piece's area (set once the viewport is in the tree).
			_bake_viewport.canvas_transform = Transform2D(0.0, -_bake_rect.position)
			await get_tree().process_frame
		else:
			_bake_copy.queue_redraw()
			await get_tree().process_frame
		_baked_key = _state_key()
		_bake_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		_bake_queued = false
		if not _bake_ready:
			_bake_ready = true
			material = PlaceholderLayer._premult_material()
		_showing_bake = true
		queue_redraw()

	func _line(points: PackedVector2Array, width: float, color: Color = LINE) -> void:
		draw_polyline(points, color, width, true)

	func _outlined_poly(points: PackedVector2Array, fill: Color, width: float) -> void:
		draw_colored_polygon(points, fill)
		var closed := points.duplicate()
		closed.append(points[0])
		_line(closed, width)

	# A side-view chair: the backrest is behind the guest's back.
	func _draw_chair() -> void:
		var d: float = seat.depth
		var f: float = seat.facing
		var hip: Vector2 = seat.pos
		var floor_y: float = seat.floor_y
		var seat_y := hip.y + 4.0 * d
		var back_x := hip.x - f * 30.0 * d
		var front_x := hip.x + f * 34.0 * d
		var lw := 2.2 * d
		DrawKit.ellipse(self, Vector2(hip.x, floor_y + 2), Vector2(50, 7) * d, Color(0, 0, 0, 0.22))
		# Legs (far ones darker), splayed a little.
		for x in [back_x + f * 6 * d, front_x - f * 4 * d]:
			_outlined_poly(PackedVector2Array([Vector2(x - 3 * d, seat_y), Vector2(x + 3 * d, seat_y),
				Vector2(x + 4 * d + f * 2 * d, floor_y), Vector2(x - 2 * d + f * 2 * d, floor_y)]), WOOD_DARK.darkened(0.25), lw * 0.8)
		for x in [back_x, front_x]:
			_outlined_poly(PackedVector2Array([Vector2(x - 4 * d, seat_y), Vector2(x + 4 * d, seat_y),
				Vector2(x + 5 * d - f * 3 * d, floor_y), Vector2(x - 3 * d - f * 3 * d, floor_y)]), WOOD_DARK, lw)
		# Backrest: a curved post with two rails.
		var top := Vector2(back_x - f * 10 * d, seat_y - 116 * d)
		var post := PackedVector2Array([Vector2(back_x - 4 * d, seat_y), Vector2(back_x + 4 * d, seat_y),
			top + Vector2(5 * d, 0), top + Vector2(-5 * d, 0)])
		_outlined_poly(post, WOOD, lw)
		for k in 2:
			var y := seat_y - (52 + k * 38) * d
			var x := back_x - f * (2 + k * 3) * d
			_outlined_poly(PackedVector2Array([Vector2(x - 5 * d, y - 9 * d), Vector2(x + 5 * d, y - 9 * d),
				Vector2(x + 5 * d, y + 9 * d), Vector2(x - 5 * d, y + 9 * d)]), WOOD_LIGHT, lw * 0.8)
		draw_circle(top, 7 * d, WOOD_LIGHT)
		draw_arc(top, 7 * d, 0, TAU, 16, LINE, lw, true)
		# Seat with a cushion; a line of window light along the top.
		var seat_rect := Rect2(min(back_x, front_x) - 6 * d, seat_y - 2 * d, absf(front_x - back_x) + 12 * d, 11 * d)
		DrawKit.rounded_rect(self, seat_rect, WOOD, 4 * d)
		_line(PackedVector2Array([seat_rect.position, Vector2(seat_rect.end.x, seat_rect.position.y),
			seat_rect.end, Vector2(seat_rect.position.x, seat_rect.end.y), seat_rect.position]), lw * 0.8)
		var cushion_rect := Rect2(seat_rect.position + Vector2(4 * d, -10 * d), Vector2(seat_rect.size.x - 8 * d, 11 * d))
		DrawKit.rounded_rect(self, cushion_rect, cushion, 6 * d)
		draw_rect(Rect2(cushion_rect.position + Vector2(4 * d, 1 * d), Vector2(cushion_rect.size.x - 8 * d, 2 * d)), Color(1, 1, 1, 0.25))
		draw_rect(Rect2(seat_rect.position + Vector2(2, 1), Vector2(seat_rect.size.x - 4, 2 * d)), Color(WINDOW_LIGHT, 0.3))

	# A small round café table with one pedestal, seen from slightly above.
	func _draw_table() -> void:
		var d: float = table.depth
		var c: Vector2 = table.center
		var r: Vector2 = table.radii * d
		var floor_y := c.y + (CafeLayout.SEAT_BELOW_TOP + CafeLayout.SEAT_LEG_DROP) * d
		var lw := 2.4 * d
		DrawKit.ellipse(self, Vector2(c.x, floor_y), Vector2(r.x * 0.75, 9 * d), Color(0, 0, 0, 0.28))
		# Pedestal and foot.
		DrawKit.hgrad_rect(self, Rect2(c.x - 7 * d, c.y + 8 * d, 14 * d, floor_y - c.y - 14 * d), WOOD_DARK.lightened(0.15), WOOD_DARK.darkened(0.35))
		_line(PackedVector2Array([Vector2(c.x - 7 * d, c.y + 8 * d), Vector2(c.x - 7 * d, floor_y - 6 * d)]), lw)
		_line(PackedVector2Array([Vector2(c.x + 7 * d, c.y + 8 * d), Vector2(c.x + 7 * d, floor_y - 6 * d)]), lw)
		DrawKit.ellipse(self, Vector2(c.x, floor_y - 4 * d), Vector2(30, 7) * d, WOOD_DARK.darkened(0.2))
		# Thick top: the edge band, then the surface.
		DrawKit.ellipse(self, c + Vector2(0, 7 * d), r, WOOD_DARK, 40)
		DrawKit.ellipse(self, c, r, WOOD_LIGHT, 40)
		var rim := DrawKit.ellipse_points(c + Vector2(0, 7 * d), r, 40)
		rim.append(rim[0])
		_line(rim, lw)
		var edge := DrawKit.ellipse_points(c, r, 40)
		edge.append(edge[0])
		_line(edge, lw * 0.8, LINE.lightened(0.15))
		# Anime-style shine: window light from the right, lamp glow from above.
		DrawKit.ellipse(self, c + Vector2(r.x * 0.32, -r.y * 0.15), r * Vector2(0.42, 0.42), Color(WINDOW_LIGHT, 0.22), 24)
		DrawKit.ellipse(self, c + Vector2(r.x * 0.42, -r.y * 0.25), r * Vector2(0.16, 0.16), Color(1, 1, 1, 0.35), 16)
		# A tiny vase or candle in the middle.
		if String(table.id).ends_with("left"):
			_vase(c + Vector2(0, -2 * d), d)
		else:
			_candle(c + Vector2(0, -2 * d), d)
		# Served cups and plates in front of each guest.
		for s in CafeLayout.get_seats():
			if s.table == table.id and CafeTables.cups.has(s.id):
				var cup: Dictionary = CafeTables.cups[s.id]
				var at := Vector2(c.x - s.facing * 34.0 * d, c.y + 2 * d)
				if cup.food:
					DrawKit.ellipse(self, at + Vector2(-s.facing * 14 * d, 4 * d), Vector2(15, 5) * d, Color("f4ede3"))
					DrawKit.ellipse(self, at + Vector2(-s.facing * 14 * d, 1 * d), Vector2(8, 4) * d, Color("d9a35f"))
				_cup(at, cup.color, d)

	func _cup(at: Vector2, color: Color, d: float) -> void:
		DrawKit.ellipse(self, at + Vector2(0, 2 * d), Vector2(12, 4) * d, Color("efe6d8"))
		var body := PackedVector2Array([at + Vector2(-8, -14) * d, at + Vector2(8, -14) * d, at + Vector2(6, 0) * d, at + Vector2(-6, 0) * d])
		_outlined_poly(body, Color("fbf6ee"), 1.4 * d)
		DrawKit.ellipse(self, at + Vector2(0, -14 * d), Vector2(8, 2.5) * d, color)
		draw_arc(at + Vector2(9, -8) * d, 4 * d, -PI * 0.5, PI * 0.5, 8, LINE, 1.4 * d, true)

	func _vase(base: Vector2, d: float) -> void:
		DrawKit.rounded_rect(self, Rect2(base.x - 5 * d, base.y - 18 * d, 10 * d, 18 * d), Color(0.8, 0.9, 0.92, 0.6), 4 * d)
		for k in 3:
			var head := base + Vector2(-7 + k * 7, -30 - (k % 2) * 6) * d
			draw_line(base + Vector2(0, -16 * d), head, Color("5f7f45"), 1.5 * d, true)
			draw_circle(head, 4 * d, [Color("f6d1cb"), Color("fff2e0"), Color("f0b8a8")][k])

	func _candle(base: Vector2, d: float) -> void:
		DrawKit.rounded_rect(self, Rect2(base.x - 7 * d, base.y - 18 * d, 14 * d, 18 * d), Color(0.85, 0.9, 0.92, 0.4), 4 * d)
		draw_rect(Rect2(base.x - 4 * d, base.y - 12 * d, 8 * d, 11 * d), Color("f4ead8"))
		draw_circle(base + Vector2(0, -17 * d), 6 * d, Color(1.0, 0.8, 0.45, 0.3))
		DrawKit.ellipse(self, base + Vector2(0, -17 * d), Vector2(2, 4) * d, Color("ffd27a"))
