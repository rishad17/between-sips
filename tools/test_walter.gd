extends SceneTree
## Milestone 5: the full hybrid loop with Walter, the two-o'clock guest.
##   1. Walter enters (every day from day 2)   2. orders   3. the order is brewed
##   4. served (by ticket)   5. he starts the conversation himself
##   6. the visual novel dialogue appears   7. a response is chosen
##   8. he reacts   9. the outcome is saved (real save slot, then loaded back)
##   10. the next day his new chapter opens differently because of that choice.
## Run: Godot_console.exe --headless --path . -s res://tools/test_walter.gd

const TEST_SLOT := 3
const BACKUP_PATH := "user://saves/test_backup/slot_3_walter.json"

var _failures: Array[String] = []
var game_state
var customer_db
var story_db
var save_manager


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game_state = root.get_node("GameState")
	customer_db = root.get_node("CustomerDB")
	story_db = root.get_node("StoryDB")
	save_manager = root.get_node("SaveManager")
	_backup_slot()

	game_state.reset_new_game()
	customer_db.reset()
	story_db.reset()
	game_state.flags["intro_seen"] = true

	# Walter is in the main story: he comes every day from day 2, and early.
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(5)
	var manager = current_scene.get_node("CustomerManager")
	game_state.day = 1
	var picked_on_day_one := false
	for i in 200:
		picked_on_day_one = picked_on_day_one or manager._choose_customer_id() == "walter"
	_check(not picked_on_day_one, "Walter doesn't come on the first evening")
	game_state.day = 2
	var walter_picks := 0
	for i in 200:
		walter_picks += 1 if manager._choose_customer_id() == "walter" else 0
	_check(walter_picks > 40, "Walter comes on day 2, usually among the first guests (%d/200 picks)" % walter_picks)
	for chapter in story_db.get_chapters("walter"):
		_check(not chapter.get("requires", {}).has("weekday"), "%s needs no particular weekday" % chapter.id)

	# --- Day 2: "Two Cups" ---
	await _visit_and_talk(2)  # Choice 3: "My mum used to set a cup out for my dad..."
	_check(story_db.has_flag("walter_shared"), "choice remembered (flag walter_shared)")
	_check(story_db.get_notes("walter_1").size() == 1, "choice written in the journal")
	_check(float(customer_db.get_relationship("walter").friendship) >= 0.5, "Walter and Suzanne grew closer (friendship %.2f)" % float(customer_db.get_relationship("walter").friendship))
	_check(_history_has("Then you know."), "Walter reacted to the choice")
	_check(story_db.get_completed_count("walter") == 1, "chapter 1 completed")

	# --- Save, wipe, load: the choice must survive ---
	save_manager.saving_disabled = false
	_check(save_manager.save_to_slot(TEST_SLOT), "game saved to slot %d" % TEST_SLOT)
	story_db.reset()
	customer_db.reset()
	_check(save_manager.load_slot(TEST_SLOT), "game loaded from slot %d" % TEST_SLOT)
	save_manager.saving_disabled = true
	_check(story_db.has_flag("walter_shared") and story_db.get_completed_count("walter") == 1, "flag and progress restored after loading")

	# Loading changes scene; wait for the café again.
	await _frames(10)
	if current_scene == null or current_scene.name != "Cafe":
		change_scene_to_file("res://scenes/cafe/cafe.tscn")
		await _frames(5)

	# --- The next day: "The Crossword" opens with the remembered choice ---
	_check(story_db.get_available_chapter("walter").is_empty(), "no second Walter chapter on the same day")
	game_state.day = 3
	await _visit_and_talk(1)
	_check(_history_has("are they well?"), "Walter asks about Suzanne's parents because of yesterday's choice")
	_check(story_db.has_flag("suzene_told_walter"), "Suzanne told Walter about her parents (flag)")
	_check(story_db.has_flag("walter_remnant"), "crossword answer remembered")
	_check(story_db.get_completed_count("walter") == 2, "chapter 2 completed")

	Engine.time_scale = 1.0
	_restore_slot()
	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


## One visit: arrive, order, brew everything, serve by ticket, then the story
## starts by itself; `choice` is picked at the first question.
func _visit_and_talk(choice: int) -> void:
	Engine.time_scale = 8.0
	var cafe := current_scene
	var manager = cafe.get_node("CustomerManager")
	var hud = cafe.get_node("HUD")
	var brew = cafe.get_node("BrewStation")
	hud.dialogue.history.clear()
	var walter = manager.spawn_customer("walter")
	_check(walter != null, "Walter walks in (day %d)" % game_state.day)
	await _wait_for(func() -> bool: return walter.state == walter.State.READY_TO_ORDER, 30.0)
	manager._on_customer_clicked(walter)
	await _frames(2)
	while hud.dialogue.is_open():
		hud.dialogue.advance()
		hud.dialogue.advance()
		await _frames(2)
	_check(walter.state == walter.State.WAITING, "Walter ordered %s" % (walter.order.describe() if walter.order else "-"))
	var order = walter.order
	brew.open_for_order(order)
	var safety := 0
	while order != null and not order.is_ready() and safety < 3000:
		safety += 1
		var step: Dictionary = brew._current_step()
		if step.is_empty() or brew._busy:
			await process_frame
			continue
		brew._on_tool_pressed(step.tool)
		await process_frame
		if step.get("type") == "timing":
			brew._on_stop_pressed()
		elif step.get("type") in brew.MINIGAME_TYPES:
			brew.debug_finish_minigame()
	_check(order.is_ready(), "Walter's order prepared")
	brew.close()
	cafe._on_order_ticket_pressed(order)
	await _frames(2)
	_check(walter.state == walter.State.ENJOYING, "Walter served")
	# He starts talking by himself after a moment.
	await _wait_for(func() -> bool: return hud.dialogue.is_open(), 10.0)
	_check(hud.dialogue.is_open() and walter.chatting, "Walter starts the conversation himself")
	var picked := false
	safety = 0
	while hud.dialogue.is_open() and safety < 400:
		safety += 1
		if hud.dialogue._choosing:
			hud.dialogue._on_choice(choice if not picked else 0)
			picked = true
		else:
			hud.dialogue.advance()
		await _frames(2)
	_check(picked, "a response was chosen")
	# He finishes his tea, pays and leaves (this counts the visit).
	var visits_before := int(customer_db.get_relationship("walter").visits)
	walter._timer = 0.01
	await _wait_for(func() -> bool: return int(customer_db.get_relationship("walter").visits) > visits_before, 10.0)
	_check(int(customer_db.get_relationship("walter").visits) == visits_before + 1, "Walter paid and the visit was counted")
	await _frames(3)
	Engine.time_scale = 1.0


func _history_has(fragment: String) -> bool:
	var hud = current_scene.get_node("HUD")
	for item in hud.dialogue.history:
		if fragment in str(item.text):
			return true
	return false


func _backup_slot() -> void:
	var path := "user://saves/slot_%d.json" % TEST_SLOT
	if FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute("user://saves/test_backup")
		DirAccess.copy_absolute(path, BACKUP_PATH)


func _restore_slot() -> void:
	var path := "user://saves/slot_%d.json" % TEST_SLOT
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.copy_absolute(BACKUP_PATH, path)
		DirAccess.remove_absolute(BACKUP_PATH)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait_for(condition: Callable, timeout: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout / Engine.time_scale * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
