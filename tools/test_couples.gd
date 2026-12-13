extends SceneTree
## Checks the reworked café floor and the visiting couples:
## 8 seats at 4 two-person tables (2 rows), a couple sharing a table and
## facing each other in side view, cups on the table, and leaving together.
## Run: Godot_console.exe --headless --path . -s res://tools/test_couples.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var customer_db = root.get_node("CustomerDB")
	var save_manager = root.get_node("SaveManager")
	var backup := FileAccess.get_file_as_string(save_manager.SAVE_PATH) if FileAccess.file_exists(save_manager.SAVE_PATH) else ""
	var layout = load("res://scripts/cafe/cafe_layout.gd")
	var tables_script = load("res://scripts/cafe/cafe_tables.gd")

	game_state.reset_new_game()
	customer_db.reset()
	game_state.flags["intro_seen"] = true
	Engine.time_scale = 8.0

	# Layout: 4 tables, 8 seats, back row smaller, partners face each other.
	var seats: Array = layout.get_seats()
	_check(layout.TABLES.size() == 4 and seats.size() == 8, "4 two-person tables, 8 seats")
	var back_row := seats.filter(func(s) -> bool: return s.depth < 0.9)
	_check(back_row.size() == 4, "4 seats in the smaller back row")
	_check(seats.all(func(s) -> bool: return s.pos.x > layout.COUNTER_RIGHT + 40.0 and s.pos.x < 1860.0), "every seat is on the floor between the counter and the window edge")

	# Data: two couples, each pointing at the other, no story chapters.
	for pair in [["mei", "kai"], ["june", "harold"]]:
		var a: Dictionary = customer_db.get_profile(pair[0]).get("couple", {})
		var b: Dictionary = customer_db.get_profile(pair[1]).get("couple", {})
		_check(a.get("partner") == pair[1] and b.get("partner") == pair[0] and a.get("lead") and not b.get("lead"),
			"%s & %s are a couple" % pair)
		_check(ResourceLoader.exists("res://assets/characters/%s/seated_side.png" % pair[0]), "%s has side-view art" % pair[0])

	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(5)
	var cafe := current_scene
	var manager = cafe.get_node("CustomerManager")
	var floor_layer = cafe.get_node("Environment/FloorCustomers")
	var pieces := floor_layer.get_children().filter(func(n) -> bool: return n.has_method("_draw_chair"))
	_check(pieces.size() == 12, "8 chairs and 4 tables in the y-sorted floor layer (%d)" % pieces.size())

	# A couple arrives (asking for the partner brings the lead too).
	var lead = manager.spawn_customer("kai")
	_check(lead != null and lead.customer_id == "mei", "asking for Ethan brings Luna and Ethan (lead %s)" % (lead.customer_id if lead else "-"))
	var partner = lead.partner
	_check(partner != null and partner.customer_id == "kai" and partner.partner == lead, "partners know each other")
	_check(lead.seat.table == partner.seat.table, "same table (%s)" % lead.seat.table)
	await _wait_for(func() -> bool: return lead.state == lead.State.READING_MENU and partner.state == partner.State.READING_MENU, 30.0)
	_check(lead.figure.side and partner.figure.side, "both seated in side view")
	_check(lead.figure.scale.x == -partner.figure.scale.x, "facing each other")
	_check(is_equal_approx(lead.scale.x, float(lead.seat.depth)), "scaled by the table's depth")
	_check(lead.figure._pick_texture() != null and String(lead.figure._pick_texture().resource_path).contains("seated_side"),
		"uses the side-view picture")

	# A second couple needs a whole free table of its own.
	var june = manager.spawn_customer("june")
	_check(june != null and june.seat.table != lead.seat.table, "June & Harold get their own table")

	# Served: cups appear on the table.
	for guest in [lead, partner]:
		guest.order = manager.order_board.create_order(guest, guest.display_name, ["latte"])
		manager.order_board.remove_order(guest.order)
	lead.receive_order(Color("c8955c"), true, true)
	partner.receive_order(Color("8a5a39"), true, false)
	_check(tables_script.cups.has(lead.seat.id) and tables_script.cups.has(partner.seat.id), "cups on the table")

	# Couple talk: the lead starts a little exchange.
	lead._couple_talk_timer = 0.0
	lead._speech_timer = 0.0
	await _frames(2)
	_check(lead._speech_timer > 0.0, "the couple chats (\"%s\")" % lead._speech)

	# Luna finishes first: she pays but waits for Ethan; then they leave together.
	lead._timer = 0.0
	await _wait_for(func() -> bool: return lead.waiting_for_partner, 10.0)
	_check(lead.waiting_for_partner and lead.state == lead.State.PAYING, "Luna waits at the table for Ethan")
	partner._timer = 0.0
	await _wait_for(func() -> bool: return lead.state == lead.State.LEAVING and partner.state == partner.State.LEAVING, 10.0)
	_check(lead.state == lead.State.LEAVING and partner.state == partner.State.LEAVING, "they leave together")
	await _wait_for(func() -> bool: return not tables_script.cups.has(lead.seat.id), 20.0)
	_check(not tables_script.cups.has(lead.seat.id), "cups cleared when they stand up")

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
