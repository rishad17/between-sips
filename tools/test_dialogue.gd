extends SceneTree
## Milestone 4: the visual novel system.
##   text speed (instant), conversation history and log panel, auto mode,
##   choices recorded in the history, relationship hearts and bond names,
##   chapter conditions (weekday / friendship / weather / not_flags), and
##   clicking a guest's chat bubble to start their story.
## Run: Godot_console.exe --headless --path . -s res://tools/test_dialogue.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var customer_db = root.get_node("CustomerDB")
	var story_db = root.get_node("StoryDB")
	var settings = root.get_node("Settings")
	root.get_node("SaveManager").saving_disabled = true
	game_state.reset_new_game()
	customer_db.reset()
	story_db.reset()
	game_state.flags["intro_seen"] = true
	var old_speed: int = settings.text_speed

	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(5)
	var cafe := current_scene
	var dialogue = cafe.get_node("HUD").dialogue

	# Text speed: instant shows the whole line at once.
	settings.text_speed = 3
	dialogue.history.clear()
	dialogue.play_entries([
		{"speaker": "Mika", "text": "First line."},
		{"speaker": "", "text": "Some narration.", "narrator": true},
		{"speaker": "Suzanne", "text": "Third line."}])
	await _frames(1)
	_check(dialogue._text.visible_ratio >= 1.0, "instant text speed shows the full line")
	settings.text_speed = 1
	dialogue.advance()
	await _frames(1)
	_check(dialogue._text.visible_ratio < 1.0, "normal text speed types the line out")
	_check(dialogue.history.size() == 2, "history keeps every shown line (%d)" % dialogue.history.size())
	_check(dialogue.history[1].speaker == "", "narration is stored without a speaker")

	# Log panel.
	dialogue.open_log()
	await _frames(3)
	_check(dialogue.is_log_open() and dialogue._log_list.get_child_count() == 2, "log panel lists the history")
	dialogue.close_log()
	_check(not dialogue.is_log_open(), "log panel closes")

	# Auto mode finishes the conversation without clicks.
	settings.text_speed = 3
	settings.auto_delay = 0.2
	dialogue.set_auto_mode(true)
	var deadline := Time.get_ticks_msec() + 6000
	while dialogue.is_open() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not dialogue.visible or dialogue.modulate.a < 1.0, "auto mode advanced through every line")
	_check(dialogue.history.size() == 3, "all three lines reached the history")
	dialogue.set_auto_mode(false)
	settings.auto_delay = 1.4

	# Choices are recorded.
	await _frames(20)
	dialogue.play_entries([{"speaker": "Mika", "text": "Tea or coffee?"}], true)
	await _frames(1)
	dialogue.advance()
	await _frames(1)
	dialogue.ask(["Tea, please.", "Coffee!"])  # Not awaited: the test answers it below.
	await _frames(2)
	dialogue._on_choice(1)
	await _frames(1)
	dialogue.close()
	_check(dialogue.history.back().choice and dialogue.history.back().text == "Coffee!", "the chosen answer is in the history")
	dialogue.show_heart("Mika")
	await _frames(2)
	_check(dialogue._heart.visible, "relationship heart appears")

	# Bonds.
	customer_db.get_relationship("mika").friendship = 0.0
	_check(customer_db.get_bond_name("mika") == "New face", "friendship 0 = New face")
	customer_db.get_relationship("mika").friendship = 5.5
	_check(customer_db.get_bond_name("mika") == "Friend", "friendship 5.5 = Friend")

	# Chapter conditions.
	game_state.day = 7  # Sunday
	_check(story_db.meets_conditions({"weekday": "Sun"}), "weekday condition met on Sunday")
	game_state.day = 8
	_check(not story_db.meets_conditions({"weekday": "Sun"}), "weekday condition fails on Monday")
	_check(not story_db.meets_conditions({"min_friendship": 6.0}, "mika"), "min_friendship blocks a chapter")
	_check(story_db.meets_conditions({"min_friendship": 5.0}, "mika"), "min_friendship allows a chapter")
	story_db.set_flag("test_flag")
	_check(not story_db.meets_conditions({"not_flags": ["test_flag"]}), "not_flags blocks a chapter")
	game_state.set_weather(game_state.Weather.RAINY)
	_check(story_db.meets_conditions({"weather": ["rainy"]}) and not story_db.meets_conditions({"weather": ["sunny"]}), "weather condition")
	story_db.reset()
	customer_db.reset()

	# Clicking a guest who wants to chat starts their story (the old click bug).
	settings.text_speed = 3
	Engine.time_scale = 8.0
	var manager = cafe.get_node("CustomerManager")
	var mika = manager.spawn_customer("mika")
	var deadline2 := Time.get_ticks_msec() + 6000
	while mika.state != mika.State.READING_MENU and Time.get_ticks_msec() < deadline2:
		await process_frame
	var order = manager.order_board.create_order(mika, "Mika", ["espresso"])
	mika.start_waiting(order)
	manager.order_board.complete_item(order, 0, false)
	manager._on_customer_clicked(mika)
	await _frames(2)
	_check(mika.has_story, "Mika has a story to tell after being served")
	_check(not dialogue.is_open(), "her story waits for a click (not auto_start)")
	manager._on_customer_clicked(mika)
	await _frames(3)
	_check(dialogue.is_open() and mika.chatting, "clicking her chat bubble starts her story")
	Engine.time_scale = 1.0

	settings.text_speed = old_speed
	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
