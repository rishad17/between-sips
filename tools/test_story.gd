extends SceneTree
## Checks the story system (Milestone 4): chapter availability, choices,
## flags, notes, branches, rewards and saving.
## Run: Godot_console.exe --headless --path . -s res://tools/test_story.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var customer_db = root.get_node("CustomerDB")
	var story_db = root.get_node("StoryDB")
	var recipe_db = root.get_node("RecipeDB")
	var inventory = root.get_node("Inventory")
	game_state.reset_new_game()
	customer_db.reset()
	story_db.reset()
	recipe_db.reset()
	inventory.reset()

	# Data: every guest has three chapters.
	for id in customer_db.get_ids():
		if customer_db.get_profile(id).has("couple"):  # Visiting couples have no chapters.
			_check(story_db.get_chapters(id).is_empty(), "%s (couple) has no chapters" % id)
			continue
		_check(story_db.get_chapters(id).size() == 3, "%s has 3 chapters" % id)

	# Availability.
	_check(not story_db.get_available_chapter("mika").is_empty(), "Mika's first chapter is ready on her first visit")
	_check(story_db.get_available_chapter("ren").is_empty(), "Ren's first chapter waits for a return visit")
	customer_db.get_relationship("ren").visits = 2
	# Main story (30 minutes): only Mika, Walter and Theo tell their stories until the ending.
	_check(story_db.get_available_chapter("ren").is_empty(), "Ren's story waits until after the ending")
	_check(story_db.is_story_open("mika") and story_db.is_story_open("walter") and story_db.is_story_open("theo"), "main-story regulars are open from the start")
	story_db.set_flag(story_db.ENDING_FLAG)
	_check(story_db.is_story_open("ren"), "after the ending, the other regulars' stories open")

	# Play Ren's chapter 1 through a real dialogue box, choosing option 1 (sets ren_dream).
	var dialogue = load("res://scenes/ui/dialogue_box.tscn").instantiate()
	root.add_child(dialogue)
	await process_frame
	var runner = load("res://scripts/stories/story_runner.gd")
	var chapter: Dictionary = story_db.get_available_chapter("ren")
	_check(chapter.get("id") == "ren_1", "Ren chapter 1 available after a visit")
	var result := [null]
	_play(runner, chapter, "ren", customer_db.get_profile("ren"), dialogue, result)
	await _click_through(dialogue, 0)
	_check(result[0] != null, "chapter finished")
	_check(story_db.has_flag("ren_dream"), "choice set flag ren_dream")
	_check(story_db.get_notes("ren_1").size() == 1, "choice left a journal note")
	_check(story_db.get_completed_count("ren") == 1, "chapter counted as completed")
	_check(float(customer_db.get_relationship("ren").friendship) >= 1.0, "friendship increased")

	# Same day: chapter 2 must wait for another day.
	_check(story_db.get_available_chapter("ren").is_empty(), "only one chapter per guest per day")
	game_state.day += 1
	chapter = story_db.get_available_chapter("ren")
	_check(chapter.get("id") == "ren_2", "Ren chapter 2 available the next day")

	# Chapter 2 branches on ren_dream and rewards the sandwich recipe.
	result = [null]
	var seen_lines: Array = []
	dialogue.lines_done.connect(func() -> void: seen_lines.append(dialogue.get_node("%Text").get_parsed_text()))
	_play(runner, chapter, "ren", customer_db.get_profile("ren"), dialogue, result)
	await _click_through(dialogue, 1)
	_check(recipe_db.is_unlocked("sandwich"), "reward: sandwich recipe unlocked for free")
	_check(inventory.get_stock("bread") == 6, "reward: 6 bread added")
	_check(str(result[0]).contains("sandwich"), "reward message returned")
	var branch_seen := false
	for line in seen_lines:
		if "grandad" in line:
			branch_seen = true
	_check(branch_seen, "flag branch (grandad line) was played")

	# Save round trip.
	var saved: Dictionary = story_db.to_dict()
	story_db.reset()
	story_db.from_dict(saved)
	_check(story_db.get_completed_count("ren") == 2 and story_db.has_flag("ren_dream") and story_db.get_notes("ren_1").size() == 1, "story progress restored from save data")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL\n  " + "\n  ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _play(runner, chapter: Dictionary, id: String, profile: Dictionary, dialogue, result: Array) -> void:
	result[0] = await runner.run(chapter, id, profile, dialogue)


## Clicks through lines and always picks `choice` when options appear.
func _click_through(dialogue, choice: int) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while dialogue.visible and Time.get_ticks_msec() < deadline:
		await process_frame
		if dialogue._choosing:
			dialogue._on_choice(mini(choice, dialogue._choices.get_child_count() - 1))
		else:
			dialogue.advance()
	await process_frame


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
