@tool
class_name HudIcon
extends Control
## Small vector icon drawn in code, so the HUD looks clean before icon art exists.
## Icons are designed on a 32x32 grid and scale with the control's size.
## To switch to painted icons later, replace this node with a TextureRect.

enum Icon {
	CALENDAR, CLOCK, SUN, MOON, CLOUD, RAIN, HEAVY_RAIN, SNOW,
	COIN, STAR, HEART, CUP, TRAY, BOOK, BOX, LAMP, JOURNAL, GEAR,
	CHECK, UNCHECKED,
}

@export var icon: Icon = Icon.CUP:
	set(value):
		icon = value
		queue_redraw()
@export var color: Color = Color("f3e5cc"):
	set(value):
		color = value
		queue_redraw()
@export var accent: Color = Color("dcae6a"):
	set(value):
		accent = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(30, 30)


func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 32.0
	var offset := (size - Vector2(32, 32) * scale_factor) * 0.5
	draw_set_transform(offset, 0.0, Vector2(scale_factor, scale_factor))
	match icon:
		Icon.CALENDAR: _calendar()
		Icon.CLOCK: _clock()
		Icon.SUN: _sun()
		Icon.MOON: _moon()
		Icon.CLOUD: _cloud(Vector2.ZERO, color)
		Icon.RAIN: _rain(3, Color("9cc3ff"))
		Icon.HEAVY_RAIN: _rain(5, Color("7fa9f0"))
		Icon.SNOW: _snow()
		Icon.COIN: _coin()
		Icon.STAR: _star(Vector2(16, 16), 13.0, 5.5, accent)
		Icon.HEART: _heart(Vector2(16, 17), 1.0, Color("e8938a"))
		Icon.CUP: _cup()
		Icon.TRAY: _tray()
		Icon.BOOK: _book()
		Icon.BOX: _box()
		Icon.LAMP: _lamp()
		Icon.JOURNAL: _journal()
		Icon.GEAR: _gear()
		Icon.CHECK: _checkbox(true)
		Icon.UNCHECKED: _checkbox(false)


func _calendar() -> void:
	draw_rect(Rect2(5, 7, 22, 20), color, false, 2.2)
	draw_rect(Rect2(5, 7, 22, 6), color)
	draw_line(Vector2(11, 4), Vector2(11, 9), color, 2.4)
	draw_line(Vector2(21, 4), Vector2(21, 9), color, 2.4)
	for row in 2:
		for col in 3:
			draw_rect(Rect2(9 + col * 5.5, 16 + row * 5, 3, 3), accent if row == 0 and col == 0 else color)


func _clock() -> void:
	draw_arc(Vector2(16, 16), 12, 0, TAU, 40, color, 2.3, true)
	draw_line(Vector2(16, 16), Vector2(16, 8.5), color, 2.3, true)
	draw_line(Vector2(16, 16), Vector2(21.5, 18.5), accent, 2.3, true)
	draw_circle(Vector2(16, 16), 1.8, color)


func _sun() -> void:
	var sun_color := Color("f6c56b")
	draw_circle(Vector2(16, 16), 6.5, sun_color)
	for i in 8:
		var dir := Vector2.RIGHT.rotated(i * TAU / 8.0)
		draw_line(Vector2(16, 16) + dir * 9.5, Vector2(16, 16) + dir * 13.5, sun_color, 2.2, true)


func _moon() -> void:
	draw_arc(Vector2(15, 16), 8.5, PI * 0.38, PI * 1.62, 28, Color("f2dfae"), 5.0, true)
	draw_circle(Vector2(24, 9), 1.2, Color("f2dfae"))


func _cloud(shift: Vector2, cloud_color: Color) -> void:
	draw_circle(Vector2(10, 19) + shift, 5.5, cloud_color)
	draw_circle(Vector2(16.5, 15) + shift, 7.5, cloud_color)
	draw_circle(Vector2(23, 19) + shift, 5.5, cloud_color)
	draw_rect(Rect2(Vector2(10, 18) + shift, Vector2(13, 6.5)), cloud_color)


func _rain(drops: int, drop_color: Color) -> void:
	_cloud(Vector2(0, -5), color)
	for i in drops:
		var x := 8.0 + i * (16.0 / maxf(1.0, drops - 1))
		draw_line(Vector2(x + 1.5, 23), Vector2(x - 1.0, 29), drop_color, 2.0, true)


func _snow() -> void:
	_cloud(Vector2(0, -5), color)
	for i in 3:
		draw_circle(Vector2(10 + i * 6, 26 + (i % 2) * 2), 1.7, Color.WHITE)


func _coin() -> void:
	var gold := Color("f1bd56")
	draw_circle(Vector2(16, 16), 13, Color("c98b2c"))
	draw_circle(Vector2(16, 15.2), 12, gold)
	draw_arc(Vector2(16, 15.2), 8.5, 0, TAU, 32, Color("d99a3a"), 1.6, true)
	var font := get_theme_default_font()
	draw_string(font, Vector2(10.5, 21.5), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("9a5f17"))


func _star(center: Vector2, outer: float, inner: float, star_color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else inner
		points.append(center + Vector2.UP.rotated(i * TAU / 10.0) * radius)
	draw_colored_polygon(points, star_color)


func _heart(center: Vector2, s: float, heart_color: Color) -> void:
	draw_circle(center + Vector2(-5, -4) * s, 6.2 * s, heart_color)
	draw_circle(center + Vector2(5, -4) * s, 6.2 * s, heart_color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-10.8, -2) * s, center + Vector2(10.8, -2) * s, center + Vector2(0, 11) * s,
	]), heart_color)


func _cup() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(6, 14), Vector2(22, 14), Vector2(20, 26), Vector2(8, 26)]), color)
	draw_arc(Vector2(22.5, 18.5), 3.8, -PI * 0.5, PI * 0.5, 12, color, 2.2, true)
	draw_line(Vector2(4, 28), Vector2(24, 28), color, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(12, 11), Vector2(10.5, 8), Vector2(12, 5)]), accent, 1.8, true)
	draw_polyline(PackedVector2Array([Vector2(17, 11), Vector2(15.5, 8), Vector2(17, 5)]), accent, 1.8, true)


func _tray() -> void:
	var dome := PackedVector2Array()
	for i in 17:
		dome.append(Vector2(16, 23) + Vector2.LEFT.rotated(i * PI / 16.0) * 11.0)
	draw_colored_polygon(dome, color)
	draw_circle(Vector2(16, 10.5), 2.2, accent)
	draw_line(Vector2(3, 25), Vector2(29, 25), color, 2.6, true)


func _book() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(4, 8), Vector2(15, 10), Vector2(15, 27), Vector2(4, 25)]), color)
	draw_colored_polygon(PackedVector2Array([Vector2(17, 10), Vector2(28, 8), Vector2(28, 25), Vector2(17, 27)]), color)
	for i in 3:
		draw_line(Vector2(19, 14 + i * 4), Vector2(26, 13 + i * 4), Color(accent, 0.9), 1.4)


func _box() -> void:
	draw_rect(Rect2(5, 12, 22, 15), color)
	draw_rect(Rect2(3.5, 8, 25, 5), color)
	draw_line(Vector2(3.5, 13.5), Vector2(28.5, 13.5), Color(0, 0, 0, 0.35), 1.2)
	draw_rect(Rect2(12, 16, 8, 4), accent)


func _lamp() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(10, 5), Vector2(22, 5), Vector2(27, 16), Vector2(5, 16)]), color)
	draw_line(Vector2(16, 16), Vector2(16, 26), color, 2.4)
	draw_line(Vector2(10, 27), Vector2(22, 27), color, 2.8, true)
	draw_circle(Vector2(16, 17.5), 2.2, accent)


func _journal() -> void:
	draw_rect(Rect2(7, 4, 19, 24), color)
	draw_rect(Rect2(7, 4, 3.5, 24), Color(0, 0, 0, 0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(19, 4), Vector2(23, 4), Vector2(23, 13), Vector2(21, 11), Vector2(19, 13)]), Color("e8938a"))
	for i in 2:
		draw_line(Vector2(13, 17 + i * 4), Vector2(22, 17 + i * 4), Color(0, 0, 0, 0.3), 1.3)


func _gear() -> void:
	var center := Vector2(16, 16)
	for i in 8:
		var angle := i * TAU / 8.0
		var tooth := PackedVector2Array()
		for corner in [Vector2(-2.6, 8.5), Vector2(2.6, 8.5), Vector2(2.2, 13.5), Vector2(-2.2, 13.5)]:
			tooth.append(center + (corner as Vector2).rotated(angle))
		draw_colored_polygon(tooth, color)
	draw_arc(center, 7.0, 0, TAU, 32, color, 4.5, true)


func _checkbox(checked: bool) -> void:
	if checked:
		draw_circle(Vector2(16, 16), 11, Color("8fb07f"))
		draw_polyline(PackedVector2Array([Vector2(10.5, 16.5), Vector2(14.5, 20.5), Vector2(22, 11.5)]), Color.WHITE, 2.6, true)
	else:
		draw_arc(Vector2(16, 16), 10, 0, TAU, 32, Color(color, 0.7), 2.0, true)
