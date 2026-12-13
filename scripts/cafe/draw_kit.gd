class_name DrawKit
extends RefCounted
## Small drawing helpers for the procedural placeholder art.
## All functions draw onto the CanvasItem passed in, inside its _draw().

static var _glow_texture: GradientTexture2D
static var _additive: CanvasItemMaterial


static func vgrad_rect(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
	]), PackedColorArray([top, top, bottom, bottom]))


static func hgrad_rect(ci: CanvasItem, rect: Rect2, left: Color, right: Color) -> void:
	ci.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
	]), PackedColorArray([left, right, right, left]))


static func ellipse_points(center: Vector2, radii: Vector2, segments: int = 32,
		from_angle: float = 0.0, to_angle: float = TAU) -> PackedVector2Array:
	var points := PackedVector2Array()
	var full := is_equal_approx(to_angle - from_angle, TAU)
	var count := segments if full else segments + 1
	for i in count:
		var angle := from_angle + (to_angle - from_angle) * i / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


static func ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, color: Color, segments: int = 32) -> void:
	ci.draw_colored_polygon(ellipse_points(center, radii, segments), color)


## Upper half of an ellipse (a dome), flat side at the bottom.
static func dome(ci: CanvasItem, center: Vector2, radii: Vector2, color: Color, segments: int = 24) -> void:
	ci.draw_colored_polygon(ellipse_points(center, radii, segments, PI, TAU), color)


static func rounded_rect(ci: CanvasItem, rect: Rect2, color: Color, radius: float = 8.0,
		border_color: Color = Color(0, 0, 0, 0), border_width: int = 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	if border_width > 0:
		box.border_color = border_color
		box.set_border_width_all(border_width)
	ci.draw_style_box(box, rect)


## A pointed leaf shape growing from `base` in direction `angle`.
static func leaf(ci: CanvasItem, base: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	var dir := Vector2.RIGHT.rotated(angle)
	var normal := dir.orthogonal()
	var points := PackedVector2Array()
	var steps := 7
	for i in steps + 1:
		var t := i / float(steps)
		points.append(base + dir * length * t + normal * sin(t * PI) * width * 0.5)
	for i in range(steps - 1, 0, -1):
		var t := i / float(steps)
		points.append(base + dir * length * t - normal * sin(t * PI) * width * 0.5)
	ci.draw_colored_polygon(points, color)
	ci.draw_line(base, base + dir * length * 0.8, color.darkened(0.25), 1.0, true)


## Quadratic curve points (for cords, vines and garlands).
static func curve_points(a: Vector2, control: Vector2, b: Vector2, segments: int = 16) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments + 1:
		var t := i / float(segments)
		points.append(a.lerp(control, t).lerp(control.lerp(b, t), t))
	return points


## A soft radial glow texture (white, fades to transparent). Shared by all glows.
static func glow_texture() -> GradientTexture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		gradient.colors = PackedColorArray([
			Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0),
		])
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = gradient
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(0.5, 0.0)
		_glow_texture.width = 256
		_glow_texture.height = 256
	return _glow_texture


## Shared additive-blend material for light effects.
static func additive_material() -> CanvasItemMaterial:
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive


## Creates an additive glow sprite. `radius` is in pixels.
static func make_glow(position: Vector2, radius: float, color: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = glow_texture()
	sprite.material = additive_material()
	sprite.position = position
	sprite.scale = Vector2.ONE * (radius * 2.0 / 256.0)
	sprite.modulate = color
	return sprite
