class_name CharacterPortrait
extends Control
## An illustrated character portrait (dialogue box, journal).
##
## Shows res://assets/characters/<id>/portrait_<expression>.png scaled to fit
## the control (bottom-centred), with blinking, a talking mouth frame while
## `talking` is true, a short cross-fade between expressions and very slight
## idle breathing. Without art it shows a labelled placeholder silhouette.

const FADE_TIME := 0.18
const TALK_FRAME_TIME := 0.11

var expression := "neutral"
var talking := false
## Extra zoom on top of "fit to the control" (1.0 = whole canvas visible).
var zoom := 1.0
## Vertical framing: 0 = align the canvas bottom with the control bottom.
var offset_y := 0.0

var _art: CharacterArt
var _look := {}
var _character_id := ""
var _time := 0.0
var _blink_timer := 2.5
var _blinking := false
var _previous: Texture2D
var _fade := 1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func set_character(profile: Dictionary) -> void:
	var id := str(profile.get("id", ""))
	if id == _character_id:
		return
	_character_id = id
	_look = profile.get("look", {})
	var art_info: Dictionary = profile.get("art", {})
	_art = CharacterArt.for_character(id, art_info.get("folder", "")) if not id.is_empty() else null
	expression = "neutral"
	_previous = null
	_fade = 1.0
	queue_redraw()


func set_expression(new_expression: String) -> void:
	if new_expression.is_empty():
		new_expression = "neutral"
	if new_expression == expression:
		return
	_previous = _current_texture(false)
	expression = new_expression
	_fade = 0.0 if _previous != null else 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blinking = not _blinking
		_blink_timer = 0.12 if _blinking else randf_range(2.5, 5.0)
	_fade = minf(1.0, _fade + delta / FADE_TIME)
	queue_redraw()


func _current_texture(animated: bool = true) -> Texture2D:
	if _art == null:
		return null
	if animated:
		if _blinking:
			var blink := _art.get_portrait(expression, "blink")
			if blink != null:
				return blink
		if talking and int(_time / TALK_FRAME_TIME) % 2 == 1:
			var talk := _art.get_portrait(expression, "talk")
			if talk != null:
				return talk
	return _art.get_portrait(expression)


func _draw() -> void:
	var canvas := CharacterArt.PORTRAIT_CANVAS
	var fit := minf(size.x / canvas.x, size.y / canvas.y) * zoom
	var breath := 1.0 + sin(_time * 1.6) * 0.003
	var origin := Vector2((size.x - canvas.x * fit) * 0.5, size.y - canvas.y * fit * breath + offset_y)
	draw_set_transform(origin, 0.0, Vector2(fit, fit * breath))
	var texture := _current_texture()
	if texture == null:
		var caption := "Portrait needed: %s/portrait_%s.png" % [_character_id, expression] if OS.is_debug_build() and size.x >= 300.0 else ""
		CharacterPlaceholder.draw_portrait(self, _look, caption)
	else:
		if _previous != null and _fade < 1.0:
			draw_texture_rect(_previous, Rect2(Vector2.ZERO, canvas), false, Color(1, 1, 1, 1.0 - _fade))
		draw_texture_rect(texture, Rect2(Vector2.ZERO, canvas), false, Color(1, 1, 1, _fade if _previous != null else 1.0))
	draw_set_transform(Vector2.ZERO)
