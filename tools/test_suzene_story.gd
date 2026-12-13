extends SceneTree
## Milestone 6: Suzanne's story and journal.
##   events in order (first morning -> recipe book -> photo -> watch ->
##   hairpins -> the rainy night -> letter, all within the 5-day main story), family recipe unlocks, her stage, the nightly diary,
##   save data, and the café hooks (morning scene, keepsake clicks, memory
##   tint, recipe book Family tab, diary in the day summary, journal page).
## Run: Godot_console.exe --headless --path . -s res://tools/test_suzene_story.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var story = root.get_node("SuzeneStory")
	var recipes = root.get_node("RecipeDB")
	var inventory = root.get_node("Inventory")
	var customers = root.get_node("CustomerDB")
	var stories = root.get_node("StoryDB")
	root.get_node("SaveManager").saving_disabled = true
	gs.reset_new_game()
	story.reset()
	recipes.reset()
	inventory.reset()
	customers.reset()
	stories.reset()

	# --- The arc, step by step (data only) ---
	_check(story.get_stage() == 0, "stage 0 at the start")
	_check(story.next_event("day_start").is_empty(), "no morning scene on day 1")
	gs.day = 2
	var e: Dictionary = story.next_event("day_start")
	_check(e.get("id") == "first_morning", "day 2: the first morning")
	story.complete_event(e)
	_check(story.get_stage() == 0, "the first morning is not a memory")
	gs.day = 3
	_check(story.next_event("day_start").is_empty(), "the recipe book waits until 3 guests were served")
	gs.total_served = 3
	e = story.next_event("day_start")
	_check(e.get("id") == "recipe_book", "day 3: the recipe book")
	var message: String = story.complete_event(e)
	_check(recipes.is_unlocked("honey_latte") and "Honey Latte" in message, "Mum's Honey Latte unlocked (%s)" % message)
	_check(inventory.get_stock("honey") >= 8, "honey added to the shelves")
	_check(story.get_stage() == 1, "stage 1 after the first memory")
	e = story.next_event("click:photo")
	_check(e.get("id") == "photo", "clicking the photo has a memory")
	story.complete_event(e)
	_check(story.next_event("click:photo").is_empty(), "the photo memory plays only once")
	_check(story.next_event("day_end").is_empty(), "Dad's watch waits for 8 guests")
	gs.total_served = 8
	e = story.next_event("day_end")
	_check(e.get("id") == "dads_watch", "day 3 evening: Dad's watch")
	story.complete_event(e)
	_check(recipes.is_unlocked("rainy_cocoa"), "Dad's Rainy-Day Cocoa unlocked")
	_check(story.next_event("day_start").is_empty(), "the hairpins wait for day 4")
	gs.day = 4
	e = story.next_event("day_start")
	_check(e.get("id") == "hairpins", "day 4: Mum's hairpins")
	story.complete_event(e)
	_check(recipes.is_unlocked("lemon_drizzle") and inventory.get_stock("lemon_cake") > 0, "Mum's Lemon Drizzle unlocked and stocked")
	_check(story.next_event("day_end").is_empty(), "the last night waits for day %d" % gs.STORY_DAYS)
	gs.day = gs.STORY_DAYS
	e = story.next_event("day_end")
	_check(e.get("id") == "rainy_night", "day 5 night: Suzanne tells what happened (the accident)")
	_check("accident" in str(e.get("lines", [])).to_lower() or "wet" in str(e.get("lines", [])), "the scene says how her parents died")
	var memories_before: int = story.get_memories_seen()
	story.complete_event(e)
	_check(story.get_memories_seen() == memories_before, "telling it is not a flashback memory")
	e = story.next_event("day_end")
	_check(e.get("id") == "letter", "then, the same night: the letter")
	story.complete_event(e)
	_check(story.next_event("day_end").is_empty(), "nothing else that night")
	_check(recipes.is_unlocked("sit_a_while"), "Suzanne's own Sit-a-While Tea")
	_check(story.get_stage() == 4, "stage 4 after facing every memory (%d)" % story.get_stage())
	_check(stories.has_flag("read_letter"), "flag read_letter set")

	# --- Diary ---
	gs.day_log = {"tips": 0, "guests": ["Mika", "Walter"], "stories": ["Mika - \"Opening Night\""]}
	var entry: Dictionary = story.write_diary()
	_check(not str(entry.text).is_empty() and "Mika" in str(entry.text), "diary mentions today's guests")
	_check("letter" in str(entry.text), "diary includes today's event (%s)" % str(entry.text).left(80))
	_check(story.write_diary() == entry and story.diary.size() == 1, "only one entry per day")

	# --- Save data ---
	var saved: Dictionary = story.to_dict()
	story.reset()
	_check(story.get_stage() == 0, "reset clears progress")
	story.from_dict(JSON.parse_string(JSON.stringify(saved)))
	_check(story.get_stage() == 4 and story.diary.size() == 1 and story.has_seen("photo"), "progress and diary restored from save data")

	# --- In the café ---
	story.reset()
	recipes.reset()
	gs.reset_new_game()
	gs.flags["intro_seen"] = true
	gs.minutes = 12 * 60  # Mid-day: no morning scene on load.
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(6)
	var cafe := current_scene
	var dialogue = cafe.get_node("HUD").dialogue
	var photo = cafe.get_node("Environment/Keepsakes/FamilyPhoto")
	_check(photo.glowing, "the photo glows until Suzanne looks at it")

	# Morning of day 2.
	gs.day = 2
	cafe._start_of_day()
	await _frames(3)
	_check(dialogue.is_open() and not gs.clock_running, "the first-morning scene plays before opening (clock waits)")
	await _click_through(dialogue)
	await _frames(3)
	_check(story.has_seen("first_morning") and gs.clock_running, "scene done, café open")
	await _frames(2)
	_check(cafe.get_node("Environment/Suzanne").is_speaking(), "Suzanne shares a morning thought")

	# Clicking the photo: first it is shown up close (game paused), then the
	# memory plays with the sepia tint once the close-up is closed.
	var viewer = cafe._photo_viewer
	cafe._on_keepsake_clicked("photo")
	await _frames(2)
	_check(viewer.is_open() and paused and viewer._photo.texture != null, "clicking the photo shows it up close, game paused")
	_check(viewer._photo.texture.get_width() >= 400, "the close-up uses the large photo (%d px wide)" % viewer._photo.texture.get_width())
	_check(not dialogue.is_open(), "the memory waits until the close-up is closed")
	viewer.close()
	await create_timer(1.0).timeout
	_check(not viewer.is_open() and not paused, "close-up closed, game running again")
	_check(dialogue.is_open() and dialogue._memory_tint.color.a > 0.05, "photo memory plays with the sepia tint")
	var voices := 0
	for item in dialogue._entries:
		if item.get("voice", false):
			voices += 1
	_check(voices >= 2, "Mum and Dad speak as voices (%d lines)" % voices)
	await _click_through(dialogue)
	await _frames(3)
	_check(story.has_seen("photo") and not photo.glowing, "photo memory done, glow gone")
	cafe._on_keepsake_clicked("photo")
	await _frames(2)
	_check(viewer.is_open(), "the photo opens up close every time")
	viewer.close()
	await _frames(2)
	_check(cafe.get_node("Environment/Suzanne").is_speaking(), "clicking the photo again: a thought instead")

	# The recipe book opens on the Family tab once it has been read.
	story._seen["recipe_book"] = 2
	recipes.unlock("honey_latte", true)
	cafe._on_keepsake_clicked("book")
	await _frames(3)
	_check(cafe._recipe_book.is_open() and cafe._recipe_book.current_tab == "family", "the recipe book opens on the Family tab")
	cafe._recipe_book.close()

	# Day summary with the diary, and the journal page.
	gs.day_log = {"tips": 2, "guests": ["Sophie"], "stories": []}
	cafe._day_summary.open()
	await _frames(3)
	_check(_find_text(cafe._day_summary.body, "Suzanne's journal"), "day summary shows Suzanne's journal")
	cafe._day_summary._root.hide()
	get_root().get_tree().paused = false
	cafe._journal.open()
	await _frames(3)
	_check(cafe._journal.current_tab == "suzene" and _find_text(cafe._journal.body, "Memories faced"), "journal opens on Suzanne's page")
	cafe._journal.close()

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _click_through(dialogue) -> void:
	var safety := 0
	while dialogue.is_open() and safety < 200:
		safety += 1
		dialogue.advance()
		dialogue.advance()
		await _frames(2)


func _find_text(node: Node, fragment: String) -> bool:
	for child in node.find_children("*", "Label", true, false):
		if fragment in (child as Label).text:
			return true
	return false


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
