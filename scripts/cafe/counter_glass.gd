class_name CounterGlass
extends Node2D
## The glass front of Suzanne's display case: a faint cool tint, a bright top
## edge and a few diagonal reflections over the cakes.
##
## It is its own node (after CounterGroup) so the anime outline filter on the
## counter doesn't draw ink lines around the soft reflections. When a painted
## counter.png replaces the placeholder counter, this hides itself, because
## the painting will have its own glass.

const LEFT := 0.0
const RIGHT := CafeLayout.COUNTER_RIGHT + 18
const TOP := CafeLayout.COUNTER_FRONT_Y + 10
const BOTTOM := 938.0

@export var counter_path := NodePath("../CounterGroup/Counter")


func _ready() -> void:
	var counter := get_node_or_null(counter_path) as PlaceholderLayer
	visible = counter == null or counter.art_texture == null


func _draw() -> void:
	var glass := Rect2(LEFT, TOP, RIGHT - LEFT, BOTTOM - TOP)
	draw_rect(glass, Color(0.82, 0.93, 1.0, 0.08))
	# Bright top edge of the glass and a soft sheen fading down from it.
	draw_rect(Rect2(LEFT, TOP, glass.size.x, 2), Color(1, 1, 1, 0.55))
	DrawKit.vgrad_rect(self, Rect2(LEFT, TOP + 2, glass.size.x, 16), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0))
	# Diagonal reflections: a wide faint band with a thin bright one beside it.
	for x in [70.0, 400.0, 720.0]:
		_streak(x, 46, 0.10)
		_streak(x + 58, 10, 0.2)
	# Glass edge where the shelf meets the front.
	draw_line(Vector2(LEFT, 868), Vector2(RIGHT, 868), Color(0.9, 0.98, 1.0, 0.35), 1.5)


func _streak(x: float, width: float, alpha: float) -> void:
	var slant := 50.0
	var points := PackedVector2Array([
		Vector2(x + slant, TOP), Vector2(x + slant + width, TOP),
		Vector2(x + width, BOTTOM), Vector2(x, BOTTOM),
	])
	var clipped := Geometry2D.intersect_polygons(points, PackedVector2Array([
		Vector2(LEFT, TOP), Vector2(RIGHT, TOP), Vector2(RIGHT, BOTTOM), Vector2(LEFT, BOTTOM),
	]))
	for poly in clipped:
		draw_colored_polygon(poly, Color(1, 1, 1, alpha))
