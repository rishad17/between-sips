extends SceneTree
## A missed mini-game leaves the guest a bit disappointed: a disappointed
## line instead of the usual thanks, no happy face, lower mood (so no mood
## tip). A perfect or simply-prepared item still gets the normal reaction.
## Run: Godot_console.exe --headless --path . -s res://tools/test_disappointed.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var customer_db = root.get_node("CustomerDB")
	var story_db = root.get_node("StoryDB")
	root.get_node("SaveManager").saving_disabled = true
	game_state.reset_new_game()
	customer_db.reset()
	story_db.reset()
	game_state.flags["intro_seen"] = true

	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(5)
	var manager = current_scene.get_node("CustomerManager")
	var missed_lines: Array = customer_db.get_profile("daniel").get("lines", {}).get("served_missed", []) if customer_db.has_method("get_profile") else []
	Engine.time_scale = 8.0

	# Missed: the guest is let down.
	var daniel = await _seated(manager, "daniel")
	var order = manager.order_board.create_order(daniel, "Daniel", ["espresso"])
	daniel.start_waiting(order)
	manager.order_board.complete_item(order, 0, false, true)
	_check(order.missed_count() == 1, "the order remembers the missed item")
	manager._on_customer_clicked(daniel)
	await _frames(2)
	_check(daniel.disappointment > 0.0, "guest is disappointed (%.2f)" % daniel.disappointment)
	_check(daniel.get_mood() < 0.95, "mood drops below the happy-tip line (%.2f)" % daniel.get_mood())
	_check(daniel.get_mood() >= 0.7, "only a bit disappointed (mood %.2f)" % daniel.get_mood())
	_check(not daniel.figure.happy and daniel.figure.expression == "sad", "no happy face; looks sad")
	if not missed_lines.is_empty():
		_check(daniel._speech in missed_lines, "says a disappointed line: \"%s\"" % daniel._speech)
	else:
		print("  says: \"%s\"" % daniel._speech)

	# Perfect: the usual delighted reaction.
	var mika = await _seated(manager, "mika")
	var order2 = manager.order_board.create_order(mika, "Mika", ["espresso"])
	mika.start_waiting(order2)
	manager.order_board.complete_item(order2, 0, true, false)
	manager._on_customer_clicked(mika)
	await _frames(2)
	_check(mika.disappointment == 0.0 and mika.figure.happy, "a perfect item: happy, not disappointed")
	_check(is_equal_approx(mika.get_mood(), 1.0), "mood stays at 1.0")

	# "missed" can't be set on a perfect item.
	var eleanor = await _seated(manager, "eleanor")
	var order3 = manager.order_board.create_order(eleanor, "Eleanor", ["espresso"])
	manager.order_board.complete_item(order3, 0, true, true)
	_check(order3.missed_count() == 0, "a perfect item is never 'missed'")
	Engine.time_scale = 1.0

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _seated(manager, id: String):
	var guest = manager.spawn_customer(id)
	var deadline := Time.get_ticks_msec() + 8000
	while guest.state != guest.State.READING_MENU and Time.get_ticks_msec() < deadline:
		await process_frame
	return guest


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
