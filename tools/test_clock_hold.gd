extends SceneTree
## Checks that time stands still while a conversation is on screen:
## the café clock and the guests' timers (patience, eating) don't move,
## and both carry on once the dialogue closes.
## Run: Godot_console.exe --headless --path . -s res://tools/test_clock_hold.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	game_state.reset_new_game()
	game_state.flags["intro_seen"] = true
	root.get_node("SaveManager").saving_disabled = true
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	for i in 10:
		await process_frame
	var cafe := current_scene
	var dialogue = cafe.get_node("HUD").dialogue
	var manager = cafe.get_node("CustomerManager")
	game_state.clock_running = true

	# A waiting guest, to watch their patience.
	var guest = manager.spawn_customer("mika")
	var deadline := Time.get_ticks_msec() + 20000
	while guest != null and guest.state != guest.State.READY_TO_ORDER and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(guest != null and guest.state == guest.State.READY_TO_ORDER, "a guest sat down and is ready to order")
	var order = manager.order_board.create_order(guest, guest.display_name, ["latte"])
	guest.start_waiting(order)

	# Time flows normally.
	var before: float = game_state.minutes
	await create_timer(0.5).timeout
	_check(game_state.minutes > before, "the clock runs with no dialogue (%.2f -> %.2f)" % [before, game_state.minutes])

	# A conversation opens: everything holds still.
	dialogue.play("Mika", ["A long line to read slowly.", "And another one."])
	await process_frame
	_check(game_state.is_clock_held(), "the dialogue holds the clock")
	var held_minutes: float = game_state.minutes
	var held_wait: float = guest.wait_time
	await create_timer(1.0).timeout
	_check(is_equal_approx(game_state.minutes, held_minutes), "no café time passes while reading (%.2f -> %.2f)" % [held_minutes, game_state.minutes])
	_check(is_equal_approx(guest.wait_time, held_wait), "the waiting guest's patience doesn't drain (%.2f -> %.2f)" % [held_wait, guest.wait_time])
	_check(is_equal_approx(cafe.get_node("HUD")._time_label.modulate.a, 0.55), "the clock dims while time is held")

	# Story-style scenes that stop and restart the clock can't undo the hold.
	game_state.clock_running = false
	game_state.clock_running = true
	await create_timer(0.3).timeout
	_check(is_equal_approx(game_state.minutes, held_minutes), "restarting the clock mid-dialogue still waits for the dialogue")

	# Closing the dialogue lets time flow again.
	dialogue.close()
	await create_timer(0.5).timeout
	_check(not game_state.is_clock_held(), "the hold is released when the dialogue closes")
	var after: float = game_state.minutes
	await create_timer(0.5).timeout
	_check(game_state.minutes > after, "the clock runs again (%.2f -> %.2f)" % [after, game_state.minutes])
	_check(guest.wait_time > held_wait, "the guest's patience counts again (state %d, %.2f -> %.2f)" % [guest.state, held_wait, guest.wait_time])

	# Leaving the café never leaves the clock stuck.
	dialogue.play("Mika", ["One more line."])
	await process_frame
	change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	for i in 5:
		await process_frame
	_check(not game_state.is_clock_held(), "leaving the café mid-dialogue releases the hold")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
