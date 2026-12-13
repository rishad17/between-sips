class_name Keepsake
extends Node2D
## A clickable object from Suzanne's past, part of the café's environmental
## storytelling: "photo" (the opening-day family photo on the wall) or "book"
## (her parents' recipe book on the shelf). Clicking emits `clicked`; cafe.gd
## decides what happens (a memory, a thought, or opening the recipe book).
##
## Placeholder art is drawn in code. Painted art is used automatically if it
## exists: res://assets/props/family_photo.png or recipe_book.png (drawn with
## its bottom-centre at this node's position). family_photo.png is currently a
## TEMPORARY painted photo with faces (tools/paint_family_photo.py).

signal clicked(kind: String)

@export_enum("photo", "book") var kind := "photo"

const NAMES := {"photo": "Family photo", "book": "Mum & Dad's recipe book"}
const ART := {"photo": "res://assets/props/family_photo.png", "book": "res://assets/props/recipe_book.png"}

var hovered := false
var glowing := false  ## A soft glow when something new is waiting here.
var _art: Texture2D
var _time := 0.0


func _ready() -> void:
	add_to_group("hoverable")
	if ResourceLoader.exists(ART[kind]):
		_art = load(ART[kind])


func get_hit_rect() -> Rect2:
	if _art != null:
		return Rect2(-_art.get_width() * 0.5, -_art.get_height(), _art.get_width(), _art.get_height())
	return Rect2(-50, -120, 100, 124) if kind == "photo" else Rect2(-30, -70, 60, 74)


func _process(delta: float) -> void:
	_time += delta
	var over := get_hit_rect().grow(4).has_point(get_local_mouse_position())
	if over != hovered:
		hovered = over
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hovered:
		clicked.emit(kind)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if glowing:
		draw_circle(get_hit_rect().get_center(), 70 + sin(_time * 2.5) * 6, Color(1, 0.85, 0.5, 0.12))
	if _art != null:
		draw_texture(_art, Vector2(-_art.get_width() * 0.5, -_art.get_height()), Color(1.1, 1.08, 1.04) if hovered else Color.WHITE)
	elif kind == "photo":
		_draw_photo()
	else:
		_draw_book()
	if hovered:
		var font := UITheme.font("body_bold")
		var text: String = NAMES[kind]
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		var rect := Rect2(Vector2(-text_size.x * 0.5 - 12, get_hit_rect().position.y - 38), text_size + Vector2(24, 10))
		DrawKit.rounded_rect(self, rect, Color(0.16, 0.105, 0.075, 0.92), 10)
		draw_string(font, rect.position + Vector2(12, text_size.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UITheme.CREAM)


## Placeholder: a small wooden frame with a warm, faded photo inside.
func _draw_photo() -> void:
	var lift := 1.06 if hovered else 1.0
	var frame := Rect2(-46, -116, 92, 112)
	draw_line(Vector2(0, -136), Vector2(-30, -116), Color(0.25, 0.18, 0.12, 0.8), 1.5)
	draw_line(Vector2(0, -136), Vector2(30, -116), Color(0.25, 0.18, 0.12, 0.8), 1.5)
	draw_circle(Vector2(0, -137), 3, Color("8a6a4a"))
	DrawKit.rounded_rect(self, Rect2(frame.position + Vector2(4, 6), frame.size), Color(0, 0, 0, 0.3), 4)
	DrawKit.rounded_rect(self, frame, Color("6e4a30") * lift, 4)
	var photo := frame.grow(-10)
	DrawKit.vgrad_rect(self, photo, Color("e9d3a8") * lift, Color("c9a77a") * lift)
	# Faded shapes of three people in front of a café door (stand-in for the painted photo).
	draw_rect(Rect2(photo.position + Vector2(26, 10), Vector2(20, 34)), Color(0.55, 0.38, 0.25, 0.35))
	var heads := [Vector2(-18, -58), Vector2(16, -60), Vector2(0, -44)]
	var sizes := [9.0, 9.5, 7.0]
	for i in 3:
		var h: Vector2 = heads[i]
		draw_circle(h, sizes[i], Color(0.45, 0.3, 0.2, 0.55))
		DrawKit.dome(self, h + Vector2(0, sizes[i] * 3.4), Vector2(sizes[i] * 1.5, sizes[i] * 2.4), Color(0.45, 0.3, 0.2, 0.45))
	draw_rect(photo, Color(1, 0.95, 0.8, 0.12))


## Placeholder: a thick, well-used leather recipe book standing on the shelf.
func _draw_book() -> void:
	var lift := 1.08 if hovered else 1.0
	var cover := Rect2(-24, -66, 48, 66)
	DrawKit.rounded_rect(self, Rect2(cover.position + Vector2(3, 3), cover.size), Color(0, 0, 0, 0.3), 4)
	DrawKit.rounded_rect(self, cover, Color("7a3e2a") * lift, 4)
	draw_rect(Rect2(cover.position.x + 6, cover.position.y + 12, 36, 4), Color("d9b46a") * lift)
	draw_rect(Rect2(cover.position.x + 6, cover.end.y - 16, 36, 4), Color("d9b46a") * lift)
	draw_rect(Rect2(cover.position.x + 10, cover.position.y + 24, 28, 18), Color("efe0c0") * lift)
	draw_line(Vector2(-8, -50), Vector2(8, -50), Color("7a5a3a"), 1.5)
	draw_line(Vector2(-8, -45), Vector2(6, -45), Color("7a5a3a"), 1.5)
	# Ribbon bookmark hanging below the shelf edge.
	draw_line(Vector2(12, -2), Vector2(14, 22), Color("b0453a"), 3.0)
	# Loose paper sticking out of the top.
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -66), Vector2(-2, -66), Vector2(-4, -74), Vector2(-15, -72)]), Color("f3ead6"))
