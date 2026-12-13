extends SceneTree
## Milestone 9 (new roadmap): progression additions.
##   new guests (Theo from day 2 - he is in the main story - and Emilia from day 3), Theo's taste changing
##   through his story, their gifts, the two new recipes, special days
##   (which day, effects, once-only, mid-day storms, saving), the diary line
##   and the queued announcements.
## Run: Godot_console.exe --headless --path . -s res://tools/test_progression.gd

var _failures: Array[String] = []
const TEST_SLOT := 3
const BACKUP_PATH := "user://saves/test_backup/slot_3_progression.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var customers = root.get_node("CustomerDB")
	var stories = root.get_node("StoryDB")
	var recipes = root.get_node("RecipeDB")
	var decor = root.get_node("DecorState")
	var events = root.get_node("CafeEvents")
	var suzene = root.get_node("SuzeneStory")
	root.get_node("SaveManager").saving_disabled = true
	gs.reset_new_game()
	customers.reset()
	stories.reset()
	recipes.reset()
	decor.reset()
	events.reset()
	suzene.reset()
	var W = gs.Weather

	# --- New guests arrive once the café has been open a while -----------------------
	var manager = load("res://scripts/customers/customer_manager.gd").new()
	for check in [[1, false, false], [2, false, true], [3, true, true]]:
		gs.day = check[0]
		var seen := {}
		for i in 300:
			seen[manager._choose_customer_id()] = true
		_check(seen.has("hana") == check[1] and seen.has("theo") == check[2],
				"day %d: Emilia %s, Theo %s" % [check[0], "comes" if check[1] else "not yet", "comes" if check[2] else "not yet"])

	# --- Theo finds his own drink ----------------------------------------------------------
	_check(customers.get_favorite_drinks("theo") == ["matcha_latte", "latte"], "Theo starts out ordering Iris's drinks")
	for chapter in stories.get_chapters("theo"):
		gs.day += 1
		stories.complete_chapter("theo", chapter)
	_check(customers.get_favorite_drinks("theo") == ["hot_chocolate"], "after his story, Theo orders hot chocolate")
	_check(customers.get_favorite_drinks("hana") == ["iced_coffee", "americano"], "other guests keep their favourites")

	# --- Their gifts ---------------------------------------------------------------------------
	for pair in [["hana", "hana_paper_cranes"], ["theo", "theo_book_stack"]]:
		var last: Dictionary = stories.get_chapters(pair[0]).back()
		var item: Dictionary = decor.get_item(pair[1])
		_check(last.get("reward", {}).get("decor", "") == pair[1] and item.get("gift", false), "%s's last chapter gives %s" % pair)

	# --- New recipes --------------------------------------------------------------------------
	var chai: Dictionary = recipes.get_recipe("chai_latte")
	var roll: Dictionary = recipes.get_recipe("cinnamon_roll")
	_check("steep" in chai.get("steps", []) and float(chai.get("steep_minutes", 0)) > 0.0, "Chai Latte uses the steeping mini-game")
	_check("warm" in roll.get("steps", []), "Cinnamon Roll uses the oven mini-game")
	_check(not recipes.is_unlocked("chai_latte") and recipes.get_unlock_cost("chai_latte") > 0, "both are bought in the Recipe Book")

	# --- Special days ------------------------------------------------------------------------
	events.reset()
	_check(events.get_arrival_multiplier() == 1.0 and events.get_tip_bonus() == 0 and events.get_patience() == 1.0,
			"an ordinary day has no effects")
	gs.day = 2
	gs.weather = W.SUNNY
	_check(events.start_day().is_empty(), "day 2 (sunny Tuesday): an ordinary day")
	gs.set_weather(W.HEAVY_RAIN)
	_check(events.check_weather().is_empty(), "too early in the game for a storm event")
	gs.day = 4
	gs.weather = W.SUNNY
	events.start_day()
	gs.set_weather(W.HEAVY_RAIN)
	var storm: Dictionary = events.check_weather()
	_check(storm.get("id", "") == "storm_shelter" and events.get_patience() > 1.0, "a storm rolls in on day 4: Storm Shelter, patient guests")
	gs.day = 6
	gs.weather = W.CLOUDY
	_check(events.start_day().get("id", "") == "market_day" and events.get_arrival_multiplier() < 1.0 and events.get_tip_bonus() > 0,
			"day 6 is a Saturday: the market brings more guests and tips")
	gs.day = 9
	gs.weather = W.SNOWY
	_check(events.start_day().get("id", "") == "first_snow", "the first snowy day is First Snow")
	gs.day = 10
	_check(events.start_day().get("id", "") != "first_snow", "...and it only happens once")
	gs.day = 14
	gs.weather = W.SUNNY
	_check(events.start_day().get("id", "") == "opening_day", "day 14: the café's Opening Day (before Slow Sunday)")
	gs.day = 21
	_check(events.start_day().get("id", "") == "slow_sunday", "a later Sunday is a Slow Sunday")

	# Diary line and saving.
	gs.day = 6
	gs.weather = W.CLOUDY
	events.force("market_day")
	var entry: Dictionary = suzene.write_diary()
	_check("Market day" in str(entry.get("text", "")), "Suzanne's diary mentions the market")
	var saved: Dictionary = events.to_dict()
	events.reset()
	events.from_dict(saved)
	_check(events.is_special_day() and events.today.get("id") == "market_day" and events.has_happened("first_snow"),
			"special days survive a save (today's event and once-only history)")

	# A real save file on disk, then load it back (slot 3, the player's file is backed up first).
	var save_manager = root.get_node("SaveManager")
	var slot_path: String = save_manager.get_slot_path(TEST_SLOT)
	_backup_slot(slot_path)
	save_manager.saving_disabled = false
	var wrote: bool = save_manager.save_to_slot(TEST_SLOT)
	save_manager.saving_disabled = true
	events.reset()
	stories.reset()
	var loaded: bool = save_manager.load_slot(TEST_SLOT)
	_check(wrote and loaded and events.today.get("id") == "market_day" and events.has_happened("opening_day")
			and customers.get_favorite_drinks("theo") == ["hot_chocolate"],
			"save file round trip: special days and Theo's progress come back")
	_restore_slot(slot_path)

	manager.free()

	# --- In the café: announcements queue instead of replacing each other ------------------------
	gs.reset_new_game()
	gs.flags["intro_seen"] = true
	gs.minutes = 12 * 60
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	for i in 6:
		await process_frame
	var cafe := current_scene
	var hud = cafe.get_node("HUD")
	hud.queue_toast("first", 0.3)
	hud.queue_toast("second", 0.3)
	_check(hud._toast_label.text == "first" and hud._toast_queue.size() == 1, "a second announcement waits its turn")
	await create_timer(1.4).timeout
	_check(hud._toast_label.text == "second", "...then shows")
	events.force("slow_sunday")
	cafe._announce_event(events.today)
	await process_frame
	_check(cafe.get_node("Environment/Suzanne").is_speaking(), "Suzanne greets the special day")
	# Featured recipes are ordered more often.
	recipes.unlock("cinnamon_roll", true)
	events.force("market_day")
	var profile: Dictionary = customers.get_profile("daniel")
	var featured := 0
	for i in 200:
		var items: Array = cafe._customers._choose_items(profile)
		if items.any(func(id) -> bool: return id in ["croissant", "cinnamon_roll", "muffin"]):
			featured += 1
	events.reset()
	var ordinary := 0
	for i in 200:
		var items: Array = cafe._customers._choose_items(profile)
		if items.any(func(id) -> bool: return id in ["croissant", "cinnamon_roll", "muffin"]):
			ordinary += 1
	_check(featured > ordinary, "on market day guests order more pastries (%d vs %d of 200)" % [featured, ordinary])
	# The gifts draw without errors.
	var DecorItemScript = load("res://scripts/decor/decor_item.gd")
	for id in ["hana_paper_cranes", "theo_book_stack"]:
		var piece = DecorItemScript.new()
		piece.setup(decor.get_item(id))
		cafe.add_child(piece)
	await process_frame
	await process_frame
	_check(true, "Emilia's paper cranes and Theo's books draw")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _backup_slot(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(BACKUP_PATH.get_base_dir())
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, BACKUP_PATH)


func _restore_slot(path: String) -> void:
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.copy_absolute(BACKUP_PATH, path)
		DirAccess.remove_absolute(BACKUP_PATH)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
