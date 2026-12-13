extends SceneTree
## The 30-minute main story: five short days, three main-story regulars
## (Mika, Walter, Theo), a rainy last night where Suzanne says how her parents
## died, the letter, the ending screen, and free play afterwards (the other
## regulars' stories open).
## Run: Godot_console.exe --headless --path . -s res://tools/test_main_story.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var story = root.get_node("SuzeneStory")
	var stories = root.get_node("StoryDB")
	var customers = root.get_node("CustomerDB")
	root.get_node("SaveManager").saving_disabled = true
	gs.reset_new_game()
	story.reset()
	stories.reset()
	customers.reset()

	# --- Length -------------------------------------------------------------------
	var day_seconds: float = (gs.CLOSING_MINUTES - gs.OPENING_MINUTES) / gs.GAME_MINUTES_PER_SECOND
	var first_seconds: float = (gs.CLOSING_MINUTES - gs.FIRST_DAY_START_MINUTES) / gs.GAME_MINUTES_PER_SECOND
	var total_minutes: float = (first_seconds + day_seconds * (gs.STORY_DAYS - 1)) / 60.0
	_check(is_equal_approx(day_seconds, 300.0), "a café day lasts 5 real minutes (%.0f s)" % day_seconds)
	_check(first_seconds <= 120.0, "the first evening lasts about 2 minutes (%.0f s)" % first_seconds)
	_check(gs.STORY_DAYS == 5 and total_minutes < 25.0, "%d days of café time = %.1f minutes (plus scenes: about 30)" % [gs.STORY_DAYS, total_minutes])

	# --- Who carries the story ----------------------------------------------------------
	for id in stories.MAIN_STORY_GUESTS:
		var visits: Array = stories.get_chapters(id).map(func(c: Dictionary) -> int: return int(c.get("requires", {}).get("visits", 0)))
		_check(visits == [0, 1, 2], "%s tells one chapter per visit (%s)" % [id, str(visits)])
	_check(not stories.is_story_open("ren") and not stories.is_story_open("hana"), "the other regulars' stories wait for the ending")
	var manager = load("res://scripts/customers/customer_manager.gd").new()
	gs.day = 2
	var main_picks := 0
	for i in 300:
		if manager._choose_customer_id() in stories.MAIN_STORY_GUESTS:
			main_picks += 1
	_check(main_picks > 180, "on day 2 Mika, Walter and Theo come in first (%d/300 picks)" % main_picks)
	manager.free()

	# --- The last day turns rainy in the evening ---------------------------------------
	gs.day = gs.STORY_DAYS - 1
	gs.start_next_day()
	_check(gs.day == gs.STORY_DAYS and gs.weather == gs.Weather.CLOUDY, "day %d starts grey" % gs.day)
	gs.minutes = gs.FINAL_RAIN_MINUTES + 1
	gs._check_weather_change()
	_check(gs.weather == gs.Weather.RAINY, "and it rains by the evening")

	# --- The last night in the café ------------------------------------------------------
	story.from_dict({"seen": {"first_morning": 2, "recipe_book": 3, "photo": 3, "dads_watch": 3, "hairpins": 4}})
	gs.flags["intro_seen"] = true
	gs.minutes = 12 * 60
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(6)
	var cafe := current_scene
	var dialogue = cafe.get_node("HUD").dialogue
	gs.day = gs.STORY_DAYS
	gs.is_closed = true
	Engine.time_scale = 6.0
	_check(cafe.is_story_ending(), "tonight is the end of the main story")
	cafe._on_all_guests_left()
	await _wait_for(func() -> bool: return dialogue.is_open(), 10.0)
	await _click_through(dialogue)
	_check(story.has_seen("rainy_night"), "Suzanne told what happened that night")
	_check(_history_has(dialogue, "The road was wet") and _history_has(dialogue, "phone rang"), "she says it was a car accident in the rain")
	await _wait_for(func() -> bool: return dialogue.is_open(), 10.0)
	await _click_through(dialogue)
	_check(story.has_seen("letter"), "then she reads her parents' letter")
	await _wait_for(func() -> bool: return cafe._ending.is_open(), 20.0)
	_check(cafe._ending.is_open() and stories.has_flag(stories.ENDING_FLAG), "the ending screen opens")
	_check(not cafe.get_node("HUD").visible, "the HUD is hidden during the ending")
	await _wait_for(func() -> bool: return cafe._ending._end_box.modulate.a > 0.9, 30.0)
	_check(cafe._ending._lines.get_child_count() >= 3, "the epilogue was shown (%d lines)" % cafe._ending._lines.get_child_count())
	cafe._ending._finish("continue")
	await _frames(3)
	_check(cafe._day_summary.is_open(), "Keep the café open -> the night's summary")
	_check(stories.is_story_open("ren") and stories.is_story_open("hana"), "after the ending, the other regulars' stories open")
	_check(not cafe.is_story_ending(), "the ending plays only once")

	Engine.time_scale = 1.0
	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _click_through(dialogue) -> void:
	var safety := 0
	while dialogue.is_open() and safety < 200:
		safety += 1
		dialogue.advance()
		dialogue.advance()
		await _frames(2)


func _wait_for(condition: Callable, seconds: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < seconds:
		await create_timer(0.1, true, false, true).timeout
		waited += 0.1


func _history_has(dialogue, fragment: String) -> bool:
	for item in dialogue.history:
		if fragment in str(item.text):
			return true
	return false


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
