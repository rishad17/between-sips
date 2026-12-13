extends SceneTree
## Plays one full café service automatically and checks the results:
## arrival -> order dialogue -> brewing every step at the station -> serve -> payment.
## Run: Godot_console.exe --headless --path . -s res://tools/test_service.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var customer_db = root.get_node("CustomerDB")
	var save_manager = root.get_node("SaveManager")
	var backup := FileAccess.get_file_as_string(save_manager.SAVE_PATH) if FileAccess.file_exists(save_manager.SAVE_PATH) else ""

	game_state.reset_new_game()
	customer_db.reset()
	game_state.flags["intro_seen"] = true
	Engine.time_scale = 8.0  # Fast-forward walking, menu reading and brewing.

	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(5)
	var cafe := current_scene
	var manager = cafe.get_node("CustomerManager")
	var board = cafe.get_node("OrderBoard")
	var brew = cafe.get_node("BrewStation")
	var hud = cafe.get_node("HUD")
	var money_before: int = game_state.money
	var suzene = cafe.get_node("Environment/Suzanne")

	# 1. A guest arrives and sits down.
	var customer = manager.spawn_customer()
	_check(customer != null, "customer spawned")
	await _frames(1)
	_check(suzene.is_speaking(), "Suzanne greets the guest (\"%s\")" % suzene._speech)
	await _wait_for(func() -> bool: return customer.state == customer.State.READY_TO_ORDER, 20.0)
	_check(customer.state == customer.State.READY_TO_ORDER, "customer ready to order (%s)" % customer.display_name)
	_check(customer.figure.pose == customer.figure.Pose.SEATED, "customer is seated")

	# 2. Take the order: click the guest, then click through the dialogue.
	manager._on_customer_clicked(customer)
	await _frames(2)
	_check(hud.dialogue.is_open(), "order dialogue opened")
	var last_entry: Dictionary = hud.dialogue._entries.back()
	_check(last_entry.get("speaker") == "Suzanne", "Suzanne answers the order (\"%s\")" % last_entry.get("text", ""))
	while hud.dialogue.is_open():
		hud.dialogue.advance()
		hud.dialogue.advance()
		await _frames(2)
	await _frames(2)
	_check(customer.state == customer.State.WAITING, "customer waiting after ordering")
	_check(board.orders.size() == 1, "one order on the board")
	var order = customer.order
	print("  Order: %s for %s ($%d)" % [order.describe(), order.customer_name, order.total_price()])

	# 3. Prepare every item at the brewing station, one tool click at a time.
	brew.open()
	await _frames(2)
	var safety := 0
	while not order.is_ready() and safety < 40:
		safety += 1
		var step: Dictionary = brew._current_step()
		if step.is_empty():
			await _frames(3)
			continue
		brew._on_tool_pressed("plate" if step.tool != "plate" else "grinder")  # Wrong tool first: must be harmless.
		_check(not brew._busy, "wrong tool does not start a step")
		brew._on_tool_pressed(step.tool)
		if step.get("type") == "timing":
			await _frames(3)
			brew._on_stop_pressed()
		elif step.get("type") in brew.MINIGAME_TYPES:
			await _frames(3)
			_check(brew._popup.visible, "mini-game popup opened (%s)" % step.get("type"))
			brew.debug_finish_minigame()
		await _wait_for(func() -> bool: return not brew._busy, 10.0)
		await _frames(2)
	_check(order.is_ready(), "all items prepared at the station")
	brew.close()

	# 4. Serve by clicking the order ticket, let them enjoy it, and collect payment.
	cafe._on_order_ticket_pressed(order)
	await _frames(2)
	_check(customer.state == customer.State.ENJOYING, "customer enjoying their order")
	_check(board.orders.is_empty(), "order removed from board after serving")
	customer._timer = 0.01
	await _wait_for(func() -> bool: return game_state.money > money_before, 5.0)
	var earned: int = game_state.money - money_before
	_check(earned >= order.total_price(), "paid at least the menu price (+$%d)" % earned)
	_check(suzene.is_speaking(), "Suzanne says goodbye (\"%s\")" % suzene._speech)
	_check(game_state.served_today == 1, "served counter is 1")
	_check(int(customer_db.get_relationship(customer.customer_id).visits) == 1, "visit recorded")

	# 5. They walk out and free their seat (other guests may have arrived meanwhile).
	var leaving_id: int = customer.get_instance_id()
	var leaving_name: String = customer.customer_id
	customer = null
	await _wait_for(func() -> bool: return instance_from_id(leaving_id) == null, 20.0)
	_check(instance_from_id(leaving_id) == null, "customer walked out of the café")
	var still_listed := false
	for guest in manager.get_customers():
		still_listed = still_listed or guest.customer_id == leaving_name
	_check(not still_listed, "customer removed from the guest list")

	Engine.time_scale = 1.0
	if backup.is_empty():
		save_manager.delete_save()
	else:
		var file := FileAccess.open(save_manager.SAVE_PATH, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## Waits until condition() is true, or `timeout` in-game seconds have passed.
func _wait_for(condition: Callable, timeout: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout / Engine.time_scale * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
