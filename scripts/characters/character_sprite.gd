class_name CharacterSprite
extends Node2D
## A character in the café: standing, walking or seated, with expressions,
## blinking, a sipping pose and gentle idle breathing.
##
## Uses the illustrations in res://assets/characters/<id>/ (see CharacterArt
## for the file names and canvas). The node's origin is the character's feet
## (standing/walking) or the seat point (seated). Walk frames and standing art
## should face RIGHT; the node is mirrored when walking left.
## Missing art falls back to CharacterPlaceholder silhouettes.

enum Pose { STANDING, WALKING, SEATED }

## Bench seats are lower than chairs; below this drop, "seated_low" art is used if it exists.
const LOW_SEAT_DROP := 80.0
const BREATH_AMOUNT := 0.004
const SIP_EVERY := Vector2(5.0, 9.0)
const SIP_TIME := 1.6

var pose: int = Pose.STANDING:
	set(value):
		pose = value
		queue_redraw()
var look := {}
var holding := ""  ## "" / "drink" / "food" / "both" - shows the sipping pose when art exists.
var holding_colors := {"drink": Color("a8754c"), "food": Color("e0b070")}
## Shortcut used by the café: true shows the "happy" expression.
var happy := false
## Expression name (neutral, happy, sad...). Uses <pose>_<expression>.png when it exists.
var expression := "neutral"
var seat_drop := 96.0
## Seated in profile at a two-person table (uses seated_side*.png when they exist).
## Mirror the node (scale.x = -1) for guests who face left.
var side := false
var art: CharacterArt
var display_name := ""

var _time := 0.0
var _blink_timer := 3.0
var _blinking := false
var _sip_timer := 6.0
var _sipping := false


func _ready() -> void:
	# Large illustrations are drawn at half size: mipmaps keep them smooth.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func setup(profile: Dictionary) -> void:
	look = profile.get("look", {})
	display_name = profile.get("short_name", profile.get("name", ""))
	var art_info: Dictionary = profile.get("art", {})
	art = CharacterArt.for_character(str(profile.get("id", display_name.to_lower())), art_info.get("folder", ""))
	_time = randf() * 10.0
	queue_redraw()


func set_expression(new_expression: String) -> void:
	expression = new_expression
	queue_redraw()


## Height of the top of the head above the origin (negative = up), for bubbles.
func get_head_top() -> float:
	var s := _scale()
	if pose == Pose.SEATED:
		return (_num("seated_head_top") - _vec("seat").y) * s
	return (_num("head_top") - _vec("feet").y) * s


## Clickable area around the character, in local coordinates.
func get_hit_rect() -> Rect2:
	var top := get_head_top()
	if pose == Pose.SEATED:
		return Rect2(-50, top - 6, 100, -top + 40)
	return Rect2(-46, top - 6, 92, -top + 6)


func _process(delta: float) -> void:
	_time += delta
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blinking = not _blinking
		_blink_timer = 0.13 if _blinking else randf_range(2.5, 5.5)
	if pose == Pose.SEATED and holding in ["drink", "both"]:
		_sip_timer -= delta
		if _sip_timer <= 0.0:
			_sipping = not _sipping
			_sip_timer = SIP_TIME if _sipping else randf_range(SIP_EVERY.x, SIP_EVERY.y)
	else:
		_sipping = false
	queue_redraw()


func _draw() -> void:
	var s := _scale()
	var seated := pose == Pose.SEATED
	var anchor := _vec("seat") if seated else _vec("feet")
	if not seated:
		DrawKit.ellipse(self, Vector2(0, 1), Vector2(46, 8), Color(0, 0, 0, 0.2))

	var texture := _pick_texture()
	var breath := 1.0 + sin(_time * 1.7) * BREATH_AMOUNT
	var bob := 0.0
	if pose == Pose.WALKING and (art == null or art.get_walk_frames().is_empty()):
		bob = -absf(sin(_time * 8.0)) * 5.0
	# Scale around the anchor (feet / seat) so breathing never lifts the feet.
	draw_set_transform(Vector2(-anchor.x * s, -anchor.y * s * breath + bob), 0.0, Vector2(s, s * breath))
	if texture != null:
		draw_texture(texture, Vector2.ZERO)
	else:
		var pose_name := "seated" if seated else ("walking" if pose == Pose.WALKING else "standing")
		CharacterPlaceholder.draw_body(self, look, pose_name, sin(_time * 8.0) if pose == Pose.WALKING else 0.0,
			"%s - art needed" % display_name, seat_drop / s)
	draw_set_transform(Vector2.ZERO)


## Chooses the frame: walk cycle, sipping, expression, low bench, blink.
func _pick_texture() -> Texture2D:
	if art == null:
		return null
	if pose == Pose.WALKING:
		var frames := art.get_walk_frames()
		if not frames.is_empty():
			return frames[int(_time * _num("walk_fps")) % frames.size()]
		return art.get_texture("standing")
	var base := "seated" if pose == Pose.SEATED else "standing"
	if pose == Pose.SEATED and side and art.has("seated_side"):
		base = "seated_side"
	elif pose == Pose.SEATED and seat_drop < LOW_SEAT_DROP and art.has("seated_low"):
		base = "seated_low"
	if _sipping and art.has("seated_drinking"):
		return art.get_texture("seated_drinking")
	var mood := "happy" if happy else expression
	var name := base
	if mood != "neutral" and art.has(base + "_" + mood):
		name = base + "_" + mood
	if _blinking and art.has(name + "_blink"):
		name += "_blink"
	return art.get_texture(name)


func _scale() -> float:
	return _num("sprite_scale")


func _num(key: String) -> float:
	return art.num(key) if art != null else float(CharacterArt.DEFAULTS[key])


func _vec(key: String) -> Vector2:
	if art != null:
		return art.vec(key)
	var value: Array = CharacterArt.DEFAULTS[key]
	return Vector2(value[0], value[1])
