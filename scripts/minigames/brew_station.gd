extends CanvasLayer
## Brewing Station: prepare the drinks and food for open orders.
##
## 1. Pick an order item on the left.
## 2. Follow the recipe steps by clicking the right station tool.
##    Most steps fill a progress bar; some are mini-games:
##      "timing"    stop the needle in the golden zone (espresso, milk)
##      "latte_art" trace the pattern with milk (LatteArtGame)
##      "steep"     lift the tea leaves at the right minute (WatchGame, tea)
##      "bake"      take the pastry out when it's golden (WatchGame, oven)
##      "cake_cut"  cut a neat slice of cake on the dotted line (CakeCutGame)
##    A "perfect" result earns a tip.
## 3. The finished item waits on the counter until you serve the guest.
##
## Mistakes are never punished: a wrong tool just gets a friendly hint.
## Ingredients (see Inventory) are used when an item is finished.

signal item_prepared(order: CafeOrder, recipe_id: String, perfect: bool)

var order_board: OrderBoard

var _selected := {}       ## {"order": CafeOrder, "index": int} or empty
var _recipe := {}
var _step_index := 0
var _perfect := false
## The current item had a timing or mini-game step (so it could be missed).
var _challenged := false
var _busy := false
var _step_tween: Tween
var _order_group := ButtonGroup.new()
var _tool_buttons := {}   ## tool id -> Button

## Mini-game popup (latte art, tea steeping, oven), built in code.
const MINIGAME_TYPES := ["latte_art", "steep", "bake", "cake_cut"]
var _minigame := ""       ## "", "latte_art" or "watch" while a popup game runs.
var _popup: Control
var _popup_title: Label
var _popup_hint: Label
var _popup_button: Button
var _latte_art: LatteArtGame
var _watch: WatchGame
var _cake_cut: CakeCutGame

@onready var _root: Control = $Root
@onready var _order_list: VBoxContainer = %OrderList
@onready var _empty_label: Label = %EmptyLabel
@onready var _preview: CupPreview = %CupPreview
@onready var _recipe_name: Label = %RecipeName
@onready var _recipe_info: Label = %RecipeInfo
@onready var _step_list: VBoxContainer = %StepList
@onready var _tool_grid: GridContainer = %ToolGrid
@onready var _progress: ProgressBar = %StepProgress
@onready var _meter: TimingMeter = %TimingMeter
@onready var _stop_button: Button = %StopButton
@onready var _hint: Label = %HintLabel
@onready var _ready_label: Label = %ReadyLabel


func _ready() -> void:
	_root.hide()
	for tool_id in RecipeDB.get_tool_ids():
		var button := Button.new()
		button.text = RecipeDB.get_tool_name(tool_id)
		button.theme_type_variation = &"PaperButton"
		button.custom_minimum_size = Vector2(196, 44)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_tool_pressed.bind(tool_id))
		_tool_grid.add_child(button)
		_tool_buttons[tool_id] = button
	%CloseButton.pressed.connect(close)
	_stop_button.pressed.connect(_on_stop_pressed)
	_build_minigame_popup()
	AudioManager.wire_buttons(self)
	_show_action_area("")


func setup(board: OrderBoard) -> void:
	order_board = board
	order_board.orders_changed.connect(_on_orders_changed)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible:
		return
	_root.show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	AudioManager.play_sfx("ui_open")
	_refresh_orders()
	if not _is_selection_valid():
		_select_first_pending()
	_update_view()


## Opens the station with the first unprepared item of this order selected.
func open_for_order(order: CafeOrder) -> void:
	open()
	if _busy:
		return
	for entry in order_board.get_pending_items():
		if entry.order == order:
			_select(entry)
			return


func close_if_open() -> void:
	if _root.visible:
		close()


func close() -> void:
	_cancel_step()
	_root.hide()
	AudioManager.play_sfx("ui_close")


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _meter.running:
		_on_stop_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _minigame == "watch" and _watch.running:
		_watch.stop()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _minigame == "cake_cut" and _cake_cut.running:
		_cake_cut.stop()
		get_viewport().set_input_as_handled()


# --- Orders ----------------------------------------------------------------

func _on_orders_changed() -> void:
	if _root.visible:
		_refresh_orders()
		if not _is_selection_valid() and not _busy and _step_index == 0:
			_select_first_pending()
		_update_view()


func _refresh_orders() -> void:
	for child in _order_list.get_children():
		child.queue_free()
	var pending := order_board.get_pending_items()
	_empty_label.visible = pending.is_empty()
	for entry in pending:
		var order: CafeOrder = entry.order
		var recipe_id: String = order.items[entry.index].recipe_id
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _order_group
		button.theme_type_variation = &"PaperButton"
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s  ·  %s" % [order.item_label(entry.index), order.customer_name]
		button.button_pressed = _is_selected(entry)
		button.pressed.connect(_select.bind(entry))
		_order_list.add_child(button)

	var ready_names: Array[String] = []
	for order in order_board.get_ready_orders():
		ready_names.append("%s (%s)" % [order.customer_name, order.describe()])
	if ready_names.is_empty():
		_ready_label.text = "Nothing waiting on the counter yet."
	else:
		_ready_label.text = "Ready to serve: %s. Close the station and click the guest (or use Serve)." % ", ".join(ready_names)


func _select_first_pending() -> void:
	var pending := order_board.get_pending_items()
	if pending.is_empty():
		_selected = {}
		_recipe = {}
		_set_hint("No orders yet. Click a guest with a golden  !  bubble to take their order.")
	else:
		_select(pending[0])


func _select(entry: Dictionary) -> void:
	if _busy:
		return
	if _is_selected(entry) and not _recipe.is_empty():
		return
	_selected = entry
	var order: CafeOrder = entry.order
	# The recipe as this guest asked for it (extra steps, changed targets).
	var item: Dictionary = order.items[entry.index]
	_recipe = RecipeDB.build_recipe(item.recipe_id, item.get("request", ""))
	_step_index = 0
	_perfect = false
	_challenged = false
	_refresh_orders()
	_update_view()
	if not Inventory.can_make(_recipe.id):
		_set_hint("We're out of %s. Restock from the Inventory shelf (it only takes a moment)." % ", ".join(Inventory.get_missing(_recipe.id)))
	else:
		_set_hint("Next: %s. Use the %s." % [_current_step().get("label", ""), RecipeDB.get_tool_name(_current_step().get("tool", ""))])


func _is_selected(entry: Dictionary) -> bool:
	return not _selected.is_empty() and _selected.order == entry.order and _selected.index == entry.index


func _is_selection_valid() -> bool:
	if _selected.is_empty():
		return false
	var order: CafeOrder = _selected.order
	return order_board.orders.has(order) and order.items[_selected.index].status == CafeOrder.PENDING


# --- Steps -----------------------------------------------------------------

func _current_step() -> Dictionary:
	return _step_at(_step_index)


## Step `index` of the current recipe, with the guest's request applied.
func _step_at(index: int) -> Dictionary:
	var steps: Array = _recipe.get("steps", [])
	if index < 0 or index >= steps.size():
		return {}
	var step := RecipeDB.get_step(steps[index]).duplicate()
	step.merge(_recipe.get("step_changes", {}).get(steps[index], {}), true)
	return step


func _on_tool_pressed(tool_id: String) -> void:
	if _busy:
		return
	if _recipe.is_empty():
		_set_hint("Choose an order on the left first.")
		return
	var step := _current_step()
	if step.is_empty():
		return
	if _step_index == 0 and not Inventory.can_make(_recipe.id):
		_set_hint("We're out of %s. Restock from the Inventory shelf, then come back." % ", ".join(Inventory.get_missing(_recipe.id)))
		return
	if step.tool != tool_id:
		_set_hint("Not quite - next is \"%s\". Try the %s." % [step.label, RecipeDB.get_tool_name(step.tool)])
		_flash(_tool_buttons[step.tool])
		return
	_start_step(step)


func _start_step(step: Dictionary) -> void:
	_busy = true
	_set_tools_enabled(false)
	if step.has("sfx"):
		AudioManager.play_sfx(step.sfx)
	var step_type: String = step.get("type", "progress")
	if step_type in MINIGAME_TYPES or step_type == "timing":
		_challenged = true
	if step_type in MINIGAME_TYPES:
		_open_minigame(step)
	elif step_type == "timing":
		_show_action_area("timing")
		var zone: Array = step.get("zone", [])
		if zone.size() == 2:
			_meter.start(float(zone[0]), float(zone[1]))
		else:
			_meter.start()
		_set_hint("%s: press Stop (or Space) while the needle is in the golden zone." % step.label)
	else:
		_show_action_area("progress")
		_set_hint("%s..." % step.label)
		_progress.value = 0.0
		_step_tween = create_tween()
		var duration := float(step.get("duration", 0.8))
		if DecorState.has_upgrade("pro_grinder"):
			duration *= 0.65
		_step_tween.tween_property(_progress, "value", 100.0, duration)
		_step_tween.tween_callback(_finish_step.bind(false, ""))


func _on_stop_pressed() -> void:
	if not _meter.running:
		return
	var perfect := _meter.stop()
	var step := _current_step()
	var message: String = step.get("perfect_text", "Perfect!") if perfect else "Lovely - not perfect, but made with care."
	_stop_button.disabled = true
	await get_tree().create_timer(0.5).timeout
	_finish_step(perfect, message)


func _finish_step(perfect: bool, message: String) -> void:
	if not _busy:
		return
	_busy = false
	_perfect = _perfect or perfect
	_step_index += 1
	_show_action_area("")
	_set_tools_enabled(true)
	var steps: Array = _recipe.get("steps", [])
	if _step_index >= steps.size():
		_complete_item()
		return
	_update_view()
	var next := _current_step()
	var prefix := message + "  " if not message.is_empty() else ""
	_set_hint("%sNext: %s. Use the %s." % [prefix, next.label, RecipeDB.get_tool_name(next.tool)])


func _complete_item() -> void:
	var order: CafeOrder = _selected.order
	var index: int = _selected.index
	var recipe_id: String = _recipe.id
	Inventory.consume_recipe(recipe_id)
	_update_view(true)
	var verdict := ""
	if _perfect:
		verdict = "  It turned out perfect."
	elif _challenged:
		verdict = "  It's not quite right - %s may be a little disappointed." % order.customer_name
	_set_hint("%s is ready for %s!%s" % [_recipe.name, order.customer_name, verdict])
	AudioManager.play_sfx("cup_place")
	_selected = {}
	order_board.complete_item(order, index, _perfect, _challenged and not _perfect)
	item_prepared.emit(order, recipe_id, _perfect)
	# Show the finished item for a moment, then move on to the next order.
	await get_tree().create_timer(1.6).timeout
	if _root.visible and not _busy and _selected.is_empty():
		_step_index = 0
		_select_first_pending()
		_update_view()


func _cancel_step() -> void:
	if _step_tween != null:
		_step_tween.kill()
	_meter.running = false
	_close_minigame()
	_busy = false
	_show_action_area("")
	_set_tools_enabled(true)


# --- View ------------------------------------------------------------------

func _update_view(complete: bool = false) -> void:
	var steps: Array = _recipe.get("steps", [])
	if _recipe.is_empty():
		_recipe_name.text = "Brewing Station"
		_recipe_info.text = "Pick an order to see its recipe."
	else:
		_recipe_name.text = _recipe.name
		var guest: String = _selected.order.customer_name if not _selected.is_empty() else ""
		_recipe_info.text = "$%d  ·  for %s" % [int(_recipe.price), guest] if not guest.is_empty() else "$%d" % int(_recipe.price)
		var tag := RecipeDB.get_request_tag(_recipe.get("request", ""))
		if not tag.is_empty():
			_recipe_info.text += "  ·  asked for: %s" % tag
	var progress := 1.0 if complete else (float(_step_index) / steps.size() if not steps.is_empty() else 0.0)
	_preview.show_recipe(_recipe, progress, complete)

	for child in _step_list.get_children():
		child.queue_free()
	for i in steps.size():
		var step := _step_at(i)
		var done := complete or i < _step_index
		var current := not complete and i == _step_index
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := HudIcon.new()
		icon.icon = HudIcon.Icon.CHECK if done else HudIcon.Icon.UNCHECKED
		icon.color = UITheme.BROWN_SOFT
		icon.custom_minimum_size = Vector2(22, 22)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var label := Label.new()
		label.theme_type_variation = &"PaperLabel"
		var timing_mark := "  (timing)" if step.get("type") == "timing" else ("  (mini-game)" if step.get("type") in MINIGAME_TYPES else "")
		label.text = "%s%s" % [step.get("label", steps[i]), timing_mark]
		if current:
			label.add_theme_font_override("font", UITheme.font("body_bold"))
		elif done:
			label.modulate.a = 0.55
		else:
			label.modulate.a = 0.8
		row.add_child(label)
		_step_list.add_child(row)


func _show_action_area(mode: String) -> void:
	_progress.visible = mode == "progress"
	_meter.visible = mode == "timing"
	_stop_button.visible = mode == "timing"
	_stop_button.disabled = false


func _set_tools_enabled(enabled: bool) -> void:
	for button in _tool_buttons.values():
		(button as Button).disabled = not enabled


func _set_hint(text: String) -> void:
	_hint.text = text


func _flash(control: Control) -> void:
	var tween := create_tween()
	for i in 2:
		tween.tween_property(control, "modulate", Color(1.25, 1.1, 0.8), 0.15)
		tween.tween_property(control, "modulate", Color.WHITE, 0.15)


# --- Mini-game popup ---------------------------------------------------------

func _build_minigame_popup() -> void:
	_popup = Control.new()
	_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_popup)
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.06, 0.04, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PaperPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	_popup.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_popup_title = Label.new()
	_popup_title.theme_type_variation = &"PaperSection"
	_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_popup_title)
	_popup_hint = Label.new()
	_popup_hint.theme_type_variation = &"PaperLabel"
	_popup_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_hint.custom_minimum_size = Vector2(700, 0)
	box.add_child(_popup_hint)
	var holder := CenterContainer.new()
	box.add_child(holder)
	_latte_art = LatteArtGame.new()
	_latte_art.finished.connect(_on_minigame_finished)
	holder.add_child(_latte_art)
	_watch = WatchGame.new()
	_watch.finished.connect(_on_minigame_finished)
	holder.add_child(_watch)
	_cake_cut = CakeCutGame.new()
	_cake_cut.finished.connect(_on_minigame_finished)
	holder.add_child(_cake_cut)
	_popup_button = Button.new()
	_popup_button.theme_type_variation = &"PaperButton"
	_popup_button.custom_minimum_size = Vector2(260, 50)
	_popup_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_popup_button.focus_mode = Control.FOCUS_NONE
	_popup_button.pressed.connect(_on_popup_button)
	box.add_child(_popup_button)
	_popup.hide()
	# Centre the panel once its size is known.
	panel.resized.connect(func() -> void: panel.position = (_root.size - panel.size) * 0.5)


func _open_minigame(step: Dictionary) -> void:
	_popup.show()
	_popup_title.text = "%s  ·  %s" % [_recipe.get("name", ""), step.get("label", "")]
	_popup_button.disabled = false
	var visual: Dictionary = _recipe.get("visual", {})
	_cake_cut.hide()
	match step.get("type"):
		"latte_art":
			_minigame = "latte_art"
			_latte_art.show()
			_watch.hide()
			var surface := Color(visual.get("liquid", "#a8754c")).lightened(0.05)
			_latte_art.start(visual.get("art_pattern", "heart"), surface)
			_popup_hint.text = "Hold the left mouse button and trace the dotted %s to pour the milk." % visual.get("art_pattern", "heart")
			_popup_button.text = "Done pouring"
		"steep":
			_minigame = "watch"
			_watch.show()
			_latte_art.hide()
			# "Nice and strong" / "nice and light" shift the ideal time.
			var minutes := maxf(2.0, float(_recipe.get("steep_minutes", step.get("target", 4.0))) + float(step.get("target_delta", 0.0)))
			_watch.start({"mode": "tea", "target": minutes, "window": float(_recipe.get("steep_window", 0.5)), "color": Color(visual.get("liquid", "#8a4a20"))})
			_popup_hint.text = "%s steeps best for about %.1f minutes. Lift the leaves when the gauge reaches the golden band." % [_recipe.get("name", "This tea"), minutes]
			_popup_button.text = _watch.get_action_text()
		"bake":
			_minigame = "watch"
			_watch.show()
			_latte_art.hide()
			_watch.start({"mode": "oven", "target": float(step.get("target", 0.62)), "window": float(step.get("window", 0.09))})
			var oven_target := float(step.get("target", 0.62))
			if oven_target >= 0.72:
				_popup_hint.text = "They'd like it nice and toasty: wait until it's a deep golden brown."
			elif oven_target <= 0.5:
				_popup_hint.text = "They'd like it just lightly warmed: take it out early, while it's still pale."
			else:
				_popup_hint.text = "Watch the pastry warm up and take it out when it's golden."
			_popup_button.text = _watch.get_action_text()
		"cake_cut":
			_minigame = "cake_cut"
			_cake_cut.show()
			_watch.hide()
			_latte_art.hide()
			var slice_size := str(step.get("size", ""))
			_cake_cut.start(str(visual.get("food", "cheesecake")), slice_size)
			var wish: String = {"thin": " They asked for a thin one.", "big": " They asked for a big one."}.get(slice_size, "")
			if _cake_cut.is_loaf():
				_popup_hint.text = "The knife slides along the loaf. Cut (click, the button or Space) when it's on the dotted line.%s" % wish
			else:
				_popup_hint.text = "The knife sweeps round the cake. Cut (click, the button or Space) when it's on the dotted line.%s" % wish
			_popup_button.text = _cake_cut.get_action_text()
	_popup.get_child(1).reset_size()


func _on_popup_button() -> void:
	match _minigame:
		"latte_art":
			if not _latte_art.has_poured():
				_popup_hint.text = "Hold the left mouse button over the cup and trace the dots first."
				return
			_latte_art.finish()
		"watch":
			_watch.stop()
		"cake_cut":
			_cake_cut.stop()


func _on_minigame_finished(perfect: bool, message: String) -> void:
	if _minigame.is_empty():
		return
	_minigame = ""
	_popup_button.disabled = true
	_popup_hint.text = message
	if perfect:
		AudioManager.play_sfx("story_chime", 0.05)
	await get_tree().create_timer(1.1).timeout
	_close_minigame()
	_finish_step(perfect, message)


func _close_minigame() -> void:
	_minigame = ""
	if _latte_art != null:
		_latte_art.running = false
	if _watch != null:
		_watch.running = false
	if _cake_cut != null:
		_cake_cut.running = false
	if _popup != null:
		_popup.hide()


## For automated tests: completes the running popup mini-game perfectly.
func debug_finish_minigame() -> void:
	match _minigame:
		"latte_art":
			_latte_art.debug_trace_guide()
			_latte_art.finish()
		"watch":
			_watch.debug_stop_on_target()
		"cake_cut":
			_cake_cut.debug_cut_on_target()


## Dev screenshots (--minigame=latte_art|leaf|steep|bake|cake|loaf): opens a mini-game
## with some progress already made.
func debug_preview(kind: String) -> void:
	var recipe_id: String = {"latte_art": "latte", "leaf": "matcha_latte", "steep": "black_tea", "bake": "croissant",
		"cake": "chocolate_cake", "cheesecake": "cheesecake", "loaf": "lemon_drizzle", "thin": "cheesecake",
		"toasty": "croissant", "strong": "black_tea"}.get(kind, "latte")
	var step_id: String = {"latte_art": "latte_art", "leaf": "latte_art", "steep": "steep", "bake": "warm",
		"cake": "slice", "cheesecake": "slice", "loaf": "slice", "thin": "slice", "toasty": "warm",
		"strong": "steep"}.get(kind, "latte_art")
	# A few previews show a guest's request: thin slice, toasty, strong tea.
	var request: String = {"thin": "thin_slice", "toasty": "toasty", "strong": "strong_tea"}.get(kind, "")
	open()
	_recipe = RecipeDB.build_recipe(recipe_id, request)
	_step_index = maxi(0, (_recipe.steps as Array).find(step_id))
	_update_view()
	_open_minigame(_current_step())
	if _minigame == "latte_art":
		# Pour roughly the first half of the pattern, a little wobbly.
		var half := _latte_art._guide.slice(0, _latte_art._guide.size() / 2)
		_latte_art._strokes.append(PackedVector2Array())
		for i in half.size():
			_latte_art._add_point(half[i] + Vector2(sin(i * 0.7) * 5.0, cos(i * 0.5) * 4.0))
	elif _minigame == "cake_cut":
		_cake_cut._phase = 0.2  # The knife on its way towards the dotted line.
	else:
		_watch.value = _watch.target * 0.85
