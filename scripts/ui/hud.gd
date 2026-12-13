extends CanvasLayer
## In-game HUD: date, time, weather, money, reputation, today's goals,
## action buttons, toast messages and the dialogue box.
## It only *displays* GameState; gameplay decisions happen elsewhere.

signal action_pressed(action_id: String)
signal order_ticket_pressed(order: CafeOrder)  ## A ticket was clicked: serve it or brew it.

## Action buttons, left to right, in a row along the counter front.
const ACTIONS := [
	{"id": "brew", "label": "Brew", "icon": HudIcon.Icon.CUP},
	{"id": "serve", "label": "Serve", "icon": HudIcon.Icon.TRAY},
	{"id": "recipes", "label": "Recipes", "icon": HudIcon.Icon.BOOK},
	{"id": "inventory", "label": "Inventory", "icon": HudIcon.Icon.BOX},
	{"id": "decorate", "label": "Decorate", "icon": HudIcon.Icon.LAMP},
	{"id": "journal", "label": "Journal", "icon": HudIcon.Icon.JOURNAL},
	{"id": "settings", "label": "Settings", "icon": HudIcon.Icon.GEAR},
]
const MONEY_GOAL := 200
const SERVE_GOAL := 5
const STAR_ON := Color("f1bd56")
const STAR_OFF := Color(1, 1, 1, 0.18)

@onready var dialogue: Control = %DialogueBox
@onready var _date_label: Label = %DateLabel
@onready var _time_label: Label = %TimeLabel
@onready var _weather_icon: HudIcon = %WeatherIcon
@onready var _weather_label: Label = %WeatherLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _money_panel: Control = %MoneyPanel
@onready var _stars: HBoxContainer = %Stars
@onready var _goal_list: VBoxContainer = %GoalList
@onready var _action_bar: HBoxContainer = %ActionBar  ## A row along the counter front, so the window floor stays clear.
@onready var _toast: PanelContainer = %Toast
@onready var _toast_label: Label = %ToastLabel
@onready var _fps_label: Label = %FpsLabel
@onready var _order_tickets: VBoxContainer = %OrderTickets
@onready var _orders_empty: Label = %OrdersEmpty

var _goals := {}  ## goal id -> [HudIcon, Label]
var _order_board: OrderBoard
var _toast_tween: Tween
var _toast_queue: Array = []  ## [message, seconds] waiting for the current toast.
var _fps_timer := 0.0
var _ticket_bars: Array[Control] = []  ## Patience bars, redrawn while guests wait.
var _bar_timer := 0.0


func _ready() -> void:
	_build_action_buttons()
	_build_goals()
	_toast.modulate.a = 0.0

	GameState.time_changed.connect(_on_time_changed)
	GameState.weather_changed.connect(_on_weather_changed)
	GameState.period_changed.connect(_on_weather_changed)
	GameState.money_changed.connect(_on_money_changed)
	GameState.reputation_changed.connect(_on_reputation_changed)
	GameState.stats_changed.connect(_update_goals)
	Settings.settings_changed.connect(_on_settings_changed)

	_on_time_changed(int(GameState.minutes))
	_on_weather_changed(GameState.weather)
	_on_money_changed(GameState.money, false)
	_on_reputation_changed(GameState.reputation)
	_on_settings_changed()
	_update_goals()
	AudioManager.wire_buttons(self)


## Connects the order tickets panel to the café's OrderBoard.
func bind_orders(board: OrderBoard) -> void:
	_order_board = board
	board.orders_changed.connect(_refresh_orders)
	_refresh_orders()


func _process(delta: float) -> void:
	# The control hint would sit under the dialogue portrait.
	$Root/BottomLeft/HintLabel.visible = not dialogue.visible
	# The clock dims while a conversation holds time still.
	_time_label.modulate.a = 0.55 if GameState.is_clock_held() else 1.0
	_bar_timer -= delta
	if _bar_timer <= 0.0:
		_bar_timer = 0.5
		for bar in _ticket_bars:
			if is_instance_valid(bar):
				bar.queue_redraw()
	if _fps_label.visible:
		_fps_timer -= delta
		if _fps_timer <= 0.0:
			_fps_timer = 0.5
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


## A short message that fades in at the top of the screen.
func show_toast(message: String, duration: float = 2.6) -> void:
	_toast_label.text = message
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_show_next_toast)


## Like show_toast, but waits for the current message to finish first
## (announcements that shouldn't wipe each other out: new day, special day, unlocks).
func queue_toast(message: String, duration: float = 3.5) -> void:
	if _toast_tween == null or not _toast_tween.is_running():
		show_toast(message, duration)
	elif _toast_queue.size() < 4 and not _toast_queue.any(func(t: Array) -> bool: return t[0] == message):
		_toast_queue.append([message, duration])


func _show_next_toast() -> void:
	if not _toast_queue.is_empty():
		var next: Array = _toast_queue.pop_front()
		show_toast(next[0], next[1])


# --- Building --------------------------------------------------------------

func _build_action_buttons() -> void:
	for action in ACTIONS:
		var button := Button.new()
		button.name = action.label + "Button"
		button.theme_type_variation = &"ActionButton"
		button.custom_minimum_size = Vector2(124, 56)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = action.label

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -4

		var icon := HudIcon.new()
		icon.icon = action.icon
		icon.custom_minimum_size = Vector2(22, 22)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)

		var label := Label.new()
		label.text = action.label
		label.theme_type_variation = &"HudValue"
		label.add_theme_font_size_override("font_size", 16)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_FILL
		row.add_child(label)

		# A small lift on hover.
		button.mouse_entered.connect(func() -> void: create_tween().tween_property(row, "position:y", -4.0, 0.12))
		button.mouse_exited.connect(func() -> void: create_tween().tween_property(row, "position:y", 0.0, 0.15))
		button.pressed.connect(func() -> void: action_pressed.emit(action.id))
		_action_bar.add_child(button)


func _build_goals() -> void:
	for id in ["first_guest", "serve", "money"]:
		_goals[id] = _add_goal("", false)


func _add_goal(text: String, done: bool) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := HudIcon.new()
	icon.icon = HudIcon.Icon.CHECK if done else HudIcon.Icon.UNCHECKED
	icon.custom_minimum_size = Vector2(24, 24)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	if done:
		label.modulate.a = 0.7
	row.add_child(label)
	_goal_list.add_child(row)
	return [icon, label]


# --- Updates ---------------------------------------------------------------

func _on_time_changed(_minute: int) -> void:
	_date_label.text = GameState.get_date_string()
	_time_label.text = GameState.get_time_string()


func _on_weather_changed(_value: int) -> void:
	_weather_label.text = GameState.get_weather_name()
	var night := GameState.get_period() == GameState.Period.NIGHT
	match GameState.weather:
		GameState.Weather.SUNNY:
			_weather_icon.icon = HudIcon.Icon.MOON if night else HudIcon.Icon.SUN
		GameState.Weather.CLOUDY:
			_weather_icon.icon = HudIcon.Icon.CLOUD
		GameState.Weather.RAINY:
			_weather_icon.icon = HudIcon.Icon.RAIN
		GameState.Weather.HEAVY_RAIN:
			_weather_icon.icon = HudIcon.Icon.HEAVY_RAIN
		GameState.Weather.SNOWY:
			_weather_icon.icon = HudIcon.Icon.SNOW


func _on_money_changed(amount: int, animate: bool = true) -> void:
	_money_label.text = str(amount)
	_update_goals()
	if animate:
		_money_panel.pivot_offset = _money_panel.size * 0.5
		var tween := create_tween()
		tween.tween_property(_money_panel, "scale", Vector2(1.08, 1.08), 0.08)
		tween.tween_property(_money_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func _update_goals() -> void:
	if _goals.is_empty():
		return
	_set_goal("first_guest", "Welcome your first guest", GameState.total_served >= 1)
	_set_goal("serve", "Serve %d guests today  (%d/%d)" % [SERVE_GOAL, mini(GameState.served_today, SERVE_GOAL), SERVE_GOAL],
		GameState.served_today >= SERVE_GOAL)
	_set_goal("money", "Earn $%d  ($%d/%d)" % [MONEY_GOAL, mini(GameState.money, MONEY_GOAL), MONEY_GOAL],
		GameState.money >= MONEY_GOAL)


func _set_goal(id: String, text: String, done: bool) -> void:
	var icon: HudIcon = _goals[id][0]
	var label: Label = _goals[id][1]
	label.text = text
	label.modulate.a = 0.7 if done else 1.0
	icon.icon = HudIcon.Icon.CHECK if done else HudIcon.Icon.UNCHECKED


func _refresh_orders() -> void:
	for child in _order_tickets.get_children():
		child.queue_free()
	_ticket_bars.clear()
	var orders: Array[CafeOrder] = []
	if _order_board != null:
		orders = _order_board.orders
	_orders_empty.visible = orders.is_empty()
	# Hide the whole panel when there is nothing to show (keeps the chalkboard visible).
	$Root/OrdersPanel.visible = not orders.is_empty()
	for order in orders:
		_order_tickets.add_child(_make_ticket(order))


## One order ticket: guest name, status, items and a patience bar.
## Clicking it serves the order (if ready) or opens the Brew station on it.
func _make_ticket(order: CafeOrder) -> Control:
	var ticket := PanelContainer.new()
	ticket.mouse_filter = Control.MOUSE_FILTER_STOP
	ticket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.0)
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color(1, 0.9, 0.7, 0.08)
	ticket.add_theme_stylebox_override("panel", normal)
	ticket.mouse_entered.connect(func() -> void: ticket.add_theme_stylebox_override("panel", hover))
	ticket.mouse_exited.connect(func() -> void: ticket.add_theme_stylebox_override("panel", normal))
	ticket.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_sfx("ui_click")
			order_ticket_pressed.emit(order))
	ticket.tooltip_text = "Click to serve" if order.is_ready() else "Click to prepare at the Brew station"

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	ticket.add_child(box)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := Label.new()
	name_label.text = order.customer_name
	name_label.theme_type_variation = &"HudValue"
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var status := Label.new()
	status.theme_type_variation = &"MutedLabel"
	status.text = "ready - serve" if order.is_ready() else "preparing"
	if order.is_ready():
		status.add_theme_color_override("font_color", Color("b9d7a4"))
	header.add_child(status)
	box.add_child(header)
	for item_index in order.items.size():
		var item: Dictionary = order.items[item_index]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		var icon := HudIcon.new()
		icon.icon = HudIcon.Icon.CHECK if item.status == CafeOrder.READY else HudIcon.Icon.UNCHECKED
		icon.custom_minimum_size = Vector2(20, 20)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var item_label := Label.new()
		item_label.text = order.item_label(item_index)
		item_label.add_theme_font_size_override("font_size", 18)
		row.add_child(item_label)
		box.add_child(row)
	# Patience: full while the guest is happy to wait, shrinking after a long wait.
	# (Guests never leave upset - a long wait only means a smaller tip.)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var mood := 1.0
		if is_instance_valid(order.customer) and order.customer.has_method("get_mood"):
			mood = order.customer.get_mood()
		var fill := clampf((mood - 0.4) / 0.6, 0.0, 1.0)
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.1))
		bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * fill, bar.size.y)), Color("b9d7a4").lerp(Color("e0a060"), 1.0 - fill)))
	box.add_child(bar)
	_ticket_bars.append(bar)
	return ticket


func _on_reputation_changed(value: float) -> void:
	var filled := roundi(value)
	for i in _stars.get_child_count():
		var star := _stars.get_child(i) as HudIcon
		star.accent = STAR_ON if i < filled else STAR_OFF
	_stars.tooltip_text = "Reputation %.1f / 5" % value


func _on_settings_changed() -> void:
	_fps_label.visible = Settings.show_fps
