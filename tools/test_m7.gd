extends SceneTree
## Checks closing time, the day log and save slots.
## Run: Godot_console.exe --headless --path . -s res://tools/test_m7.gd
## Real saves are backed up first and restored afterwards.

var _failures: Array[String] = []
var _checks := 0
const BACKUP_DIR := "user://saves/test_backup/"


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(label)
		print("  FAIL: ", label)


func _run() -> void:
	var game_state = root.get_node("GameState")
	var save_manager = root.get_node("SaveManager")
	var recipe_db = root.get_node("RecipeDB")
	var decor = root.get_node("DecorState")

	# Back up every slot to disk first (so even a crashed test can't lose a save):
	# user://saves/test_backup/. If that folder is still there from an
	# interrupted run, its files are restored instead of being overwritten.
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var leftover := DirAccess.get_files_at(BACKUP_DIR).size() > 0
	if not leftover:
		for slot in save_manager.MANUAL_SLOTS + 1:
			var path: String = save_manager.get_slot_path(slot)
			if FileAccess.file_exists(path):
				DirAccess.copy_absolute(path, BACKUP_DIR + path.get_file())
	for slot in save_manager.MANUAL_SLOTS + 1:
		save_manager.delete_save(slot)

	# --- Closing time ---
	save_manager.start_new_game()
	_check(not save_manager.slot_exists(1), "new game does not touch manual slots")
	var ended := [0]
	game_state.day_ended.connect(func(_d: int) -> void: ended[0] += 1)
	game_state.clock_running = true
	game_state.minutes = game_state.CLOSING_MINUTES - 0.5
	game_state._process(1.0)
	_check(game_state.is_closed, "café closes at 11 PM")
	_check(not game_state.clock_running, "clock stops at closing")
	_check(ended[0] == 1 and game_state.day == 1, "day_ended fires once, day not yet advanced")
	game_state.advance_time(60.0)
	_check(game_state.day == 1 and ended[0] == 1, "advance_time does nothing while closed")
	game_state.start_next_day()
	_check(game_state.day == 2 and not game_state.is_closed, "next day starts after the summary")
	_check(int(game_state.minutes) == game_state.OPENING_MINUTES, "next day starts at opening time")

	# --- Day log ---
	game_state.record_tip(3)
	game_state.record_tip(2)
	game_state.log_guest("Mika")
	game_state.log_guest("Mika")
	game_state.log_guest("Daniel")
	game_state.log_story("Mika - test")
	_check(int(game_state.day_log.tips) == 5, "tips add up")
	_check(game_state.day_log.guests.size() == 2, "guests listed once each")

	# --- Slots ---
	game_state.add_money(77)
	var money_slot1: int = game_state.money
	recipe_db.unlock("cappuccino", true)
	decor.grant_item("monstera_pot")
	_check(save_manager.save_to_slot(1), "save to slot 1")
	await create_timer(1.1).timeout  # Different timestamps so "latest" is well defined.
	game_state.add_money(10)
	game_state.day = 5
	_check(save_manager.save_game(), "autosave")
	_check(save_manager.get_latest_slot() == 0, "autosave is the latest")
	var info: Dictionary = save_manager.get_slot_info(1)
	_check(info.exists and info.day == 2 and info.money == money_slot1, "slot info reads day and money")
	_check(not save_manager.get_slot_info(2).exists, "empty slot reported as empty")

	save_manager.start_new_game()
	_check(save_manager.load_slot(1), "load slot 1")
	_check(game_state.day == 2 and game_state.money == money_slot1, "slot 1 restored day and money")
	_check(recipe_db.is_unlocked("cappuccino"), "slot 1 restored recipe unlock")
	_check(decor.storage.has("monstera_pot"), "slot 1 restored decor storage")
	_check(int(game_state.day_log.get("tips", 0)) == 5 and game_state.day_log.stories.size() == 1, "day log survives save/load")

	# --- Legacy migration ---
	save_manager.delete_save(0)
	var legacy := FileAccess.open(save_manager.LEGACY_SAVE_PATH, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"game": {"day": 9, "money": 300}}))
	legacy.close()
	save_manager._migrate_legacy_save()
	_check(save_manager.slot_exists(0) and not FileAccess.file_exists(save_manager.LEGACY_SAVE_PATH), "old savegame.json moves to the autosave slot")
	_check(save_manager.get_slot_info(0).day == 9, "migrated save is readable")

	# Restore real saves.
	for slot in save_manager.MANUAL_SLOTS + 1:
		save_manager.delete_save(slot)
	for file_name in DirAccess.get_files_at(BACKUP_DIR):
		DirAccess.copy_absolute(BACKUP_DIR + file_name, save_manager.SAVE_DIR + file_name)
		DirAccess.remove_absolute(BACKUP_DIR + file_name)
	DirAccess.remove_absolute(BACKUP_DIR)

	print("%d checks" % _checks)
	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)
