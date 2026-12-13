class_name Customer
extends Node2D
## One café guest. Handles the visit's flow and its visuals; decisions that
## involve the rest of the café (orders, money) belong to CustomerManager.
##
## Visit flow:
##   ENTERING -> READING_MENU -> READY_TO_ORDER (click to take the order)
##   -> ORDERING (dialogue) -> WAITING (click to serve when ready)
##   -> ENJOYING -> PAYING -> LEAVING

signal clicked(customer: Customer)
signal finished_enjoying(customer: Customer)
signal left_cafe(customer: Customer)

enum State { ENTERING, READING_MENU, READY_TO_ORDER, ORDERING, WAITING, ENJOYING, PAYING, LEAVING }

const WALK_SPEED := 240.0
const READ_TIME := Vector2(4.0, 7.0)      ## Real seconds spent reading the menu.
const ENJOY_TIME := Vector2(12.0, 18.0)   ## Real seconds spent enjoying the order.
const SPEECH_TIME := 4.0
## Speech balloons: text wraps at this width (screen pixels) and font size.
## The balloon always grows to fit the whole text.
const SPEECH_WIDTH := 220.0
const SPEECH_FONT_SIZE := 16
const SCREEN_MARGIN := 10.0

var customer_id := ""
var profile := {}
var display_name := ""
var seat := {}
var state: int = State.ENTERING
var order: CafeOrder
var wait_time := 0.0  ## Seconds since the order was placed.
## How let down the guest is by a missed mini-game (0 = not at all).
## Lowers their mood a little: no mood tip, a bit less reputation.
var disappointment := 0.0
var hovered := false
var has_story := false  ## A story chapter is ready: shows a chat bubble.
var chatting := false   ## In a conversation: the guest stays until it ends.
## The other half of a visiting couple (they arrive, sit and leave together).
var partner: Customer = null
## Done and paid, but staying at the table until the partner has finished too.
var waiting_for_partner := false

const COUPLE_TALK_GAP := Vector2(9.0, 16.0)
var _couple_talk_timer := 6.0

var _timer := 0.0
var _time := 0.0
var _speech := ""
var _speech_timer := 0.0
var _float_text := ""
var _float_timer := 0.0
var _back_layer: Node2D
var _front_layer: Node2D

@onready var figure: CharacterSprite = $Figure


## Called by CustomerManager right after creating the customer.
func setup(id: String, customer_profile: Dictionary, chosen_seat: Dictionary, back_layer: Node2D, front_layer: Node2D) -> void:
	customer_id = id
	profile = customer_profile
	display_name = profile.get("short_name", profile.get("name", id))
	seat = chosen_seat
	_back_layer = back_layer
	_front_layer = front_layer
	name = "Customer_" + id


func _ready() -> void:
	figure.setup(profile)


## Walk in from the door and sit down.
func arrive(door: Vector2) -> void:
	state = State.ENTERING
	position = door
	scale = Vector2.ONE * CafeLayout.WALK_SCALE
	modulate.a = 0.0
	figure.pose = CharacterSprite.Pose.WALKING
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	var walk_target := Vector2(seat.pos.x, CafeLayout.WALK_Y)
	await _walk_to(walk_target)
	await _sit_down()
	state = State.READING_MENU
	_timer = randf_range(READ_TIME.x, READ_TIME.y)


func start_ordering() -> void:
	state = State.ORDERING


func start_waiting(new_order: CafeOrder) -> void:
	order = new_order
	wait_time = 0.0
	state = State.WAITING


## The order arrives at the table. `missed` items (a mini-game that went
## wrong) leave the guest a bit disappointed instead of beaming.
func receive_order(drink_color: Color, has_drink: bool, has_food: bool, missed: int = 0) -> void:
	state = State.ENJOYING
	disappointment = minf(DISAPPOINTMENT_PER_MISS * missed, DISAPPOINTMENT_MAX)
	figure.happy = missed == 0
	if missed > 0:
		_look_disappointed()
	figure.holding_colors.drink = drink_color
	figure.holding = "drink" if has_drink else "food"
	if seat.has("table"):
		CafeTables.set_cup(seat.id, drink_color if has_drink else Color("f4ede3"), has_food)
	_timer = randf_range(ENJOY_TIME.x, ENJOY_TIME.y)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(figure):
		figure.happy = false


## 1.0 = delighted; drops gently after a long wait, never below 0.4.
## A missed mini-game takes a little more off.
func get_mood() -> float:
	# Comfy cushions (upgrade) make waiting easier: mood never drops below 0.7.
	var lowest := 0.3 if DecorState.has_upgrade("comfy_cushions") else 0.6
	return maxf(1.0 - clampf((wait_time - 90.0) / 240.0, 0.0, lowest) - disappointment, 0.3)


const DISAPPOINTMENT_PER_MISS := 0.15
const DISAPPOINTMENT_MAX := 0.25
const DISAPPOINTED_TIME := 4.0

## A sad face for a few seconds, then back to normal.
func _look_disappointed() -> void:
	figure.set_expression("sad")
	await get_tree().create_timer(DISAPPOINTED_TIME).timeout
	if is_instance_valid(figure) and figure.expression == "sad":
		figure.set_expression("neutral")


func is_interactive() -> bool:
	return state == State.READY_TO_ORDER or state == State.WAITING or (state == State.ENJOYING and not chatting)


## Gives the guest more time at the table (e.g. when they have a story to tell).
func extend_stay(seconds: float) -> void:
	if state == State.ENJOYING:
		_timer += seconds


## Closing time: wraps up the visit within a few seconds.
func hurry() -> void:
	_timer = minf(_timer, 2.5)


func say(text: String, duration: float = SPEECH_TIME) -> void:
	_speech = text
	_speech_timer = duration
	# A couple answer each other: the first balloon closes when the reply starts,
	# so the two never cover each other.
	if partner != null and is_instance_valid(partner) and partner._speech_timer > 0.4:
		partner._speech_timer = 0.4


func show_floating_text(text: String) -> void:
	_float_text = text
	_float_timer = 1.8


func leave(door: Vector2) -> void:
	state = State.LEAVING
	await get_tree().create_timer(1.4).timeout
	await _stand_up()
	await _walk_to(door)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	await fade.finished
	left_cafe.emit(self)
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	if _speech_timer > 0.0:
		_speech_timer -= delta
	if _float_timer > 0.0:
		_float_timer -= delta
	# While a conversation is on screen the clock stands still, and so do the
	# guests' timers (reading the menu, patience, enjoying their order).
	var frozen := GameState.is_clock_held()
	if not frozen:
		_update_couple_talk(delta)
	match state if not frozen else -1:
		State.READING_MENU:
			_timer -= delta
			if _timer <= 0.0:
				state = State.READY_TO_ORDER
				AudioManager.play_sfx("ui_open", 0.1)
		State.WAITING:
			# Special days (a storm, a slow Sunday) make guests more patient.
			wait_time += delta / CafeEvents.get_patience()
		State.ENJOYING:
			if not chatting:
				_timer -= delta
			if _timer <= 0.0:
				state = State.PAYING
				finished_enjoying.emit(self)
	hovered = is_interactive() and _hit_rect().has_point(get_local_mouse_position())
	figure.modulate = Color(1.12, 1.08, 1.04) if hovered else Color.WHITE
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _hit_rect().has_point(get_local_mouse_position()):
			clicked.emit(self)
			get_viewport().set_input_as_handled()


func _hit_rect() -> Rect2:
	return figure.get_hit_rect()


# --- Movement --------------------------------------------------------------

func _walk_to(target: Vector2) -> void:
	figure.pose = CharacterSprite.Pose.WALKING
	figure.scale.x = -1.0 if target.x < position.x else 1.0
	var tween := create_tween()
	tween.tween_property(self, "position", target, position.distance_to(target) / WALK_SPEED)
	await tween.finished
	# Guests stay in side view (mid-stride) while they fade into or out of a
	# seat, so they never flash to the front-facing standing sprite.


func _sit_down() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.2)
	await fade.finished
	if seat.get("layer", "front") == "back":
		reparent(_back_layer)
	position = seat.pos
	# Two-person tables: smaller in the back row, in profile facing the partner seat.
	var depth := float(seat.get("depth", 1.0))
	scale = Vector2.ONE * depth
	figure.seat_drop = (float(seat.get("floor_y", seat.pos.y + 96.0)) - seat.pos.y) / depth
	figure.side = seat.has("facing")
	figure.scale.x = float(seat.get("facing", 1))
	figure.pose = CharacterSprite.Pose.SEATED
	var appear := create_tween()
	appear.tween_property(self, "modulate:a", 1.0, 0.3)
	await appear.finished


func _stand_up() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.2)
	await fade.finished
	figure.holding = ""
	CafeTables.clear_cup(seat.get("id", ""))
	if get_parent() != _front_layer:
		reparent(_front_layer)
	position = Vector2(seat.pos.x, CafeLayout.WALK_Y)
	scale = Vector2.ONE * CafeLayout.WALK_SCALE
	figure.side = false
	figure.scale.x = 1.0  # The door is on the right.
	figure.pose = CharacterSprite.Pose.WALKING
	var appear := create_tween()
	appear.tween_property(self, "modulate:a", 1.0, 0.2)
	await appear.finished


# --- Couples ---------------------------------------------------------------

## The couple's lead now and then starts a little exchange ("couple_talk" in
## customers.json: pairs of [lead line, partner reply]).
func _update_couple_talk(delta: float) -> void:
	if partner == null or not is_instance_valid(partner) or not profile.get("couple", {}).get("lead", false):
		return
	var talk: Array = profile.get("couple_talk", [])
	if talk.is_empty() or not _seated_and_free() or not partner._seated_and_free():
		return
	_couple_talk_timer -= delta
	if _couple_talk_timer > 0.0:
		return
	_couple_talk_timer = randf_range(COUPLE_TALK_GAP.x, COUPLE_TALK_GAP.y)
	# Couples don't replay yesterday's conversation either.
	var pair: Array = talk[CustomerDB.pick_index(customer_id, talk.map(func(p) -> String: return str(p[0])))]
	say(str(pair[0]), 3.0)
	await get_tree().create_timer(2.6).timeout
	if is_instance_valid(partner) and partner._seated_and_free() and pair.size() > 1:
		partner.say(str(pair[1]), 3.0)


func _seated_and_free() -> bool:
	return state in [State.READING_MENU, State.WAITING, State.ENJOYING, State.PAYING] and not chatting and _speech_timer <= 0.0


# --- Bubbles ---------------------------------------------------------------

func _draw() -> void:
	var head_top: float = figure.get_head_top()
	var anchor := Vector2(0, head_top - 34)
	var font := UITheme.font("body_bold")

	if _speech_timer > 0.0:
		_draw_speech(anchor, font)
	else:
		match state:
			State.READING_MENU:
				_draw_thought(anchor)
			State.READY_TO_ORDER:
				_draw_exclamation(anchor + Vector2(0, sin(_time * 4.0) * 4.0), font)
			State.WAITING:
				_draw_waiting(anchor)
			State.ENJOYING:
				if has_story and not chatting:
					_draw_chat(anchor + Vector2(0, sin(_time * 3.0) * 3.0))
				else:
					var t := fmod(_time, 3.0) / 3.0
					_draw_heart(anchor + Vector2(18, -t * 40), 0.8, Color(0.91, 0.58, 0.54, sin(t * PI) * 0.9))

	if hovered:
		var label_size := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		var pill := Rect2(Vector2(-label_size.x * 0.5 - 12, head_top - 4 - label_size.y - 6), label_size + Vector2(24, 8))
		DrawKit.rounded_rect(self, pill, Color(0.16, 0.105, 0.075, 0.9), 10)
		draw_string(font, pill.position + Vector2(12, label_size.y - 1), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.CREAM)

	if _float_timer > 0.0:
		var t := 1.0 - _float_timer / 1.8
		var pos := anchor + Vector2(0, -20 - t * 60)
		var color := Color("f6d27a", clampf(_float_timer / 0.6, 0.0, 1.0))
		draw_string_outline(font, pos + Vector2(-40, 0), _float_text, HORIZONTAL_ALIGNMENT_CENTER, 80, 30, 6, Color(0.2, 0.1, 0.05, color.a * 0.8))
		draw_string(font, pos + Vector2(-40, 0), _float_text, HORIZONTAL_ALIGNMENT_CENTER, 80, 30, color)


func _bubble(rect: Rect2, fill: Color) -> void:
	DrawKit.rounded_rect(self, Rect2(rect.position + Vector2(0, 3), rect.size), Color(0, 0, 0, 0.18), 14)
	DrawKit.rounded_rect(self, rect, fill, 14)


func _draw_thought(anchor: Vector2) -> void:
	var rect := Rect2(anchor + Vector2(-30, -26), Vector2(60, 34))
	_bubble(rect, Color(0.98, 0.95, 0.9, 0.92))
	draw_circle(anchor + Vector2(-8, 14), 5, Color(0.98, 0.95, 0.9, 0.92))
	draw_circle(anchor + Vector2(-14, 24), 3, Color(0.98, 0.95, 0.9, 0.92))
	for i in 3:
		var lift := sin(_time * 5.0 - i * 0.8) * 2.0
		draw_circle(anchor + Vector2(-12 + i * 12, -9 + lift), 3.2, UITheme.BROWN_SOFT)


func _draw_exclamation(anchor: Vector2, font: Font) -> void:
	draw_circle(anchor, 30, Color(1.0, 0.8, 0.45, 0.18))
	draw_circle(anchor, 21, Color("f1bd56"))
	draw_colored_polygon(PackedVector2Array([anchor + Vector2(-6, 16), anchor + Vector2(6, 16), anchor + Vector2(0, 28)]), Color("f1bd56"))
	draw_string(font, anchor + Vector2(-20, 10), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 30, Color("5a3414"))


func _draw_waiting(anchor: Vector2) -> void:
	var ready := order != null and order.is_ready()
	var fill := Color("e3f0d8") if ready else Color(0.98, 0.95, 0.9, 0.95)
	draw_circle(anchor, 23, Color(0, 0, 0, 0.15))
	draw_circle(anchor, 22, fill)
	if ready:
		draw_circle(anchor, 27, Color(0.6, 0.8, 0.5, 0.25 + 0.15 * sin(_time * 4.0)))
		draw_polyline(PackedVector2Array([anchor + Vector2(-9, 0), anchor + Vector2(-2, 7), anchor + Vector2(10, -7)]), Color("5f8a4a"), 3.5, true)
	else:
		# Small cup icon and a soft ring that slowly fills while waiting.
		draw_colored_polygon(PackedVector2Array([anchor + Vector2(-9, -6), anchor + Vector2(9, -6), anchor + Vector2(7, 9), anchor + Vector2(-7, 9)]), UITheme.BROWN_SOFT)
		draw_arc(anchor + Vector2(10, 1), 4, -PI * 0.5, PI * 0.5, 8, UITheme.BROWN_SOFT, 2.0, true)
		var progress := clampf(wait_time / 120.0, 0.0, 1.0)
		draw_arc(anchor, 22, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(0.85, 0.6, 0.4, 0.8), 3.0, true)


## The speech balloon. It is measured and drawn with the same font, so the
## balloon always fits the text, and drawn at screen size (back-row guests are
## scaled down, their text isn't). Seated guests' balloons lean towards their
## own table, so neighbouring tables don't overlap, and balloons stay on screen.
func _draw_speech(anchor: Vector2, _font: Font) -> void:
	var font := UITheme.font("body")
	var text_size := font.get_multiline_string_size(_speech, HORIZONTAL_ALIGNMENT_LEFT, SPEECH_WIDTH, SPEECH_FONT_SIZE)
	var pad := Vector2(14, 10)
	var box := text_size + pad * 2.0
	var lean := 0.0
	if state != State.ENTERING and state != State.LEAVING and seat.has("facing"):
		lean = float(seat.facing) * maxf(0.0, box.x * 0.5 - 30.0)
	var rect := Rect2(Vector2(-box.x * 0.5 + lean, -box.y - 12.0), box)
	# Keep the balloon inside the screen.
	var node_scale := maxf(absf(global_scale.x), 0.01)
	var screen_left := global_position.x + anchor.x * node_scale + rect.position.x
	var screen_width := get_viewport_rect().size.x
	if screen_left < SCREEN_MARGIN:
		rect.position.x += SCREEN_MARGIN - screen_left
	elif screen_left + box.x > screen_width - SCREEN_MARGIN:
		rect.position.x -= screen_left + box.x - (screen_width - SCREEN_MARGIN)
	var alpha := clampf(_speech_timer / 0.4, 0.0, 1.0)
	var fill := Color(0.98, 0.95, 0.9, 0.97 * alpha)
	draw_set_transform(anchor, 0.0, Vector2.ONE / node_scale)
	_bubble(rect, fill)
	var tail_x := clampf(0.0, rect.position.x + 16.0, rect.end.x - 16.0)
	draw_colored_polygon(PackedVector2Array([Vector2(tail_x - 8, -13), Vector2(tail_x + 8, -13), Vector2(tail_x, 0)]), fill)
	var first_baseline := pad.y + font.get_ascent(SPEECH_FONT_SIZE)
	draw_multiline_string(font, rect.position + Vector2(pad.x, first_baseline), _speech, HORIZONTAL_ALIGNMENT_LEFT, SPEECH_WIDTH, SPEECH_FONT_SIZE, -1, Color(UITheme.BROWN, alpha))
	draw_set_transform(Vector2.ZERO)


## A rosy speech bubble: this guest would like to talk.
func _draw_chat(anchor: Vector2) -> void:
	var rect := Rect2(anchor + Vector2(-34, -26), Vector2(68, 42))
	draw_circle(anchor + Vector2(0, -5), 40, Color(0.95, 0.6, 0.55, 0.16 + 0.08 * sin(_time * 3.0)))
	_bubble(rect, Color("f6d6cf"))
	draw_colored_polygon(PackedVector2Array([anchor + Vector2(-12, 14), anchor + Vector2(4, 14), anchor + Vector2(-10, 28)]), Color("f6d6cf"))
	for i in 3:
		var lift := sin(_time * 4.0 - i * 0.9) * 2.5
		draw_circle(anchor + Vector2(-14 + i * 14, -5 + lift), 4.2, Color("b0574e"))


func _draw_heart(center: Vector2, s: float, color: Color) -> void:
	draw_circle(center + Vector2(-5, -4) * s, 6.0 * s, color)
	draw_circle(center + Vector2(5, -4) * s, 6.0 * s, color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-10.5, -2) * s, center + Vector2(10.5, -2) * s, center + Vector2(0, 10) * s]), color)
