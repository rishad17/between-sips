extends Node2D
## Curtains on either side of the big window (placeholder art), in the style
## chosen in Decorate > Styles. "No Curtains" draws nothing.

func _ready() -> void:
	DecorState.style_changed.connect(func(kind: String) -> void:
		if kind == "curtains":
			queue_redraw()
	)


func _draw() -> void:
	var style := DecorState.get_style("curtains")
	if not style.has("color"):
		return
	var color := Color(style.color)
	var window := CafeLayout.WINDOW_RECT
	# Rod across the top.
	draw_line(Vector2(window.position.x - 30, window.position.y - 10), Vector2(window.end.x + 20, window.position.y - 10), Color("3a2a20"), 6.0, true)
	for side in [-1, 1]:
		var x0 := window.position.x - 26.0 if side < 0 else window.end.x - 104.0
		_draw_panel(Rect2(x0, window.position.y - 8, 130, window.size.y + 24), color, side)


## One gathered curtain panel with soft folds and a tie-back.
func _draw_panel(rect: Rect2, color: Color, side: int) -> void:
	var tie_y := rect.position.y + rect.size.y * 0.58
	var folds := 6
	for i in folds:
		var t0 := float(i) / folds
		var t1 := float(i + 1) / folds
		var shade := 0.88 + 0.12 * sin(i * 1.7)
		var top_x0 := rect.position.x + rect.size.x * t0
		var top_x1 := rect.position.x + rect.size.x * t1
		# Panels pinch in toward the tie-back, then flare out at the hem.
		var pinch := rect.position.x + (rect.size.x * 0.25 if side < 0 else rect.size.x * 0.75)
		var mid_x0 := lerpf(pinch - 18, pinch + 18, t0)
		var mid_x1 := lerpf(pinch - 18, pinch + 18, t1)
		var hem_x0 := lerpf(rect.position.x + 6, rect.end.x - 40, t0) if side < 0 else lerpf(rect.position.x + 40, rect.end.x - 6, t0)
		var hem_x1 := lerpf(rect.position.x + 6, rect.end.x - 40, t1) if side < 0 else lerpf(rect.position.x + 40, rect.end.x - 6, t1)
		var c := Color(color.r * shade, color.g * shade, color.b * shade)
		draw_colored_polygon(PackedVector2Array([
			Vector2(top_x0, rect.position.y), Vector2(top_x1, rect.position.y),
			Vector2(mid_x1, tie_y), Vector2(mid_x0, tie_y)]), c)
		draw_colored_polygon(PackedVector2Array([
			Vector2(mid_x0, tie_y), Vector2(mid_x1, tie_y),
			Vector2(hem_x1, rect.end.y), Vector2(hem_x0, rect.end.y)]), c.darkened(0.06))
	# Tie-back.
	var pinch_x := rect.position.x + (rect.size.x * 0.25 if side < 0 else rect.size.x * 0.75)
	DrawKit.rounded_rect(self, Rect2(pinch_x - 24, tie_y - 6, 48, 12), color.darkened(0.35), 6.0)
	# Gentle shadow on the window frame.
	DrawKit.hgrad_rect(self, Rect2(rect.end.x if side < 0 else rect.position.x - 24, rect.position.y, 24, rect.size.y), Color(0, 0, 0, 0.18 if side < 0 else 0.0), Color(0, 0, 0, 0.0 if side < 0 else 0.18))
