extends Node2D
## Suzanne standing behind the counter (in the café and on the title screen).
##
## The node's position is where her feet would be; the counter, drawn after
## this node, hides her lower body. She uses her "standing" artwork from
## res://assets/characters/suzene/ (and standing_<expression>.png variants if
## they exist).
##
## During service she reacts to the café (called by cafe.gd):
##   greet(customer)     a guest walks in        -> welcome line, happy face
##   on_served(customer) an order reaches a table -> "enjoy" line
##   farewell(customer)  a guest pays and leaves -> goodbye line, happy face
## Her lines live in data/characters/suzene.json ("lines").

## How much larger she is drawn than a guest (she is closer to the camera).
@export var size_factor := 1.3

const SPEECH_TIME := 3.2

var sprite: CharacterSprite
var _react_timer := 0.0
var _speech := ""
var _speech_timer := 0.0


func _ready() -> void:
	sprite = CharacterSprite.new()
	sprite.scale = Vector2.ONE * size_factor
	add_child(sprite)
	sprite.setup(Protagonist.get_profile())
	sprite.pose = CharacterSprite.Pose.STANDING
	sprite.set_expression("gentle_smile")


## Shows an expression (e.g. "happy" after a guest pays) for a few seconds.
func react(expression: String, seconds: float = 3.0) -> void:
	sprite.set_expression(expression)
	_react_timer = seconds


## Shows a speech bubble above her head.
func say(text: String, seconds: float = SPEECH_TIME) -> void:
	if text.is_empty():
		return
	_speech = text
	_speech_timer = seconds


func is_speaking() -> bool:
	return _speech_timer > 0.0


# --- Service reactions -------------------------------------------------------

func greet(customer: Customer) -> void:
	var values := {"name": customer.display_name}
	var visits := int(CustomerDB.get_relationship(customer.customer_id).visits)
	var text := ""
	if visits >= 3:
		text = Protagonist.line("greet_regular", values)
	elif visits >= 1:
		text = Protagonist.line("greet_return", values)
	elif GameState.is_raining() and randf() < 0.7:
		text = Protagonist.line("greet_new_rain", values)
	elif GameState.weather == GameState.Weather.SNOWY:
		text = Protagonist.line("greet_new_snow", values)
	else:
		text = Protagonist.line("greet_new", values)
	say(text)
	react("happy", 2.0)


func on_served(_customer: Customer) -> void:
	say(Protagonist.line("serve"), 2.4)


func farewell(customer: Customer) -> void:
	var values := {"name": customer.display_name}
	var key := "farewell"
	if GameState.get_hour() >= 21.0:
		key = "farewell_late"
	elif GameState.is_raining() and randf() < 0.6:
		key = "farewell_rain"
	say(Protagonist.line(key, values))
	react("happy", 3.0)


# --- Drawing -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _react_timer > 0.0:
		_react_timer -= delta
		if _react_timer <= 0.0:
			sprite.set_expression("gentle_smile")
	if _speech_timer > 0.0:
		_speech_timer -= delta
	queue_redraw()


func _draw() -> void:
	if sprite == null:
		return
	var top := sprite.get_head_top() * size_factor
	if _speech_timer > 0.0:
		_draw_speech(Vector2(0, top - 30))
	elif OS.is_debug_build() and sprite.art != null and not sprite.art.has("standing"):
		# Debug builds label the stand-in clearly (her real art isn't made yet).
		var font := ThemeDB.fallback_font
		var text := "Suzanne - placeholder (art needed)"
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		DrawKit.rounded_rect(self, Rect2(-width * 0.5 - 10, top - 78, width + 20, 24), Color(0.1, 0.07, 0.05, 0.72), 8)
		draw_string(font, Vector2(-width * 0.5, top - 61), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.92, 0.8, 0.9))


func _draw_speech(anchor: Vector2) -> void:
	var font := UITheme.font("body")
	var width := 300.0
	var text_size := font.get_multiline_string_size(_speech, HORIZONTAL_ALIGNMENT_LEFT, width, 18)
	var rect := Rect2(anchor + Vector2(-text_size.x * 0.5 - 18, -text_size.y - 16), text_size + Vector2(36, 22))
	var alpha := clampf(_speech_timer / 0.4, 0.0, 1.0)
	var fill := Color(0.99, 0.96, 0.9, 0.97 * alpha)
	DrawKit.rounded_rect(self, Rect2(rect.position + Vector2(0, 3), rect.size), Color(0, 0, 0, 0.18 * alpha), 14)
	DrawKit.rounded_rect(self, rect, fill, 14)
	draw_colored_polygon(PackedVector2Array([anchor + Vector2(-9, 6), anchor + Vector2(9, 6), anchor + Vector2(0, 19)]), fill)
	# A small olive tab marks the bubble as Suzanne's (her apron colour).
	DrawKit.rounded_rect(self, Rect2(rect.position + Vector2(14, -9), Vector2(70, 18)), Color(0.435, 0.498, 0.353, alpha), 8)
	draw_string(UITheme.font("body_bold"), rect.position + Vector2(22, 5), Protagonist.get_display_name(), HORIZONTAL_ALIGNMENT_LEFT, 56, 13, Color(1, 0.97, 0.9, alpha))
	draw_multiline_string(font, rect.position + Vector2(18, 28), _speech, HORIZONTAL_ALIGNMENT_LEFT, width, 18, -1, Color(UITheme.BROWN, alpha))
