extends SceneTree
## Milestone 8 (new roadmap): atmosphere.
##   music that follows the time of day and weather (and Suzanne's memories),
##   people passing outside (umbrellas in rain), sunbeams through the window,
##   and Hazel the café cat waking when clicked.
## Run: Godot_console.exe --headless --path . -s res://tools/test_atmosphere.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var audio = root.get_node("AudioManager")
	var story = root.get_node("SuzeneStory")
	root.get_node("SaveManager").saving_disabled = true
	gs.reset_new_game()
	story.reset()

	# --- Music choice ---------------------------------------------------------------
	var CafeScript = load("res://scripts/cafe/cafe.gd")
	var W = gs.Weather
	_check(CafeScript.music_for(8.0, W.SUNNY) == "cafe_morning", "sunny morning: morning music")
	_check(CafeScript.music_for(14.0, W.SUNNY) == "cafe", "afternoon: the lo-fi loop")
	_check(CafeScript.music_for(14.0, W.RAINY) == "cafe_evening", "rainy afternoon: the soft evening loop")
	_check(CafeScript.music_for(9.0, W.SNOWY) == "cafe_evening", "snowy morning: the soft loop")
	_check(CafeScript.music_for(20.0, W.SUNNY) == "cafe_evening", "evening: the evening loop")
	for path in ["music/cafe_morning", "music/cafe_evening", "music/memory_theme", "sfx/cat_mrrp"]:
		_check(ResourceLoader.exists("res://assets/audio/%s.wav" % path), "%s.wav exists and is imported" % path)

	# --- In the café --------------------------------------------------------------
	gs.flags["intro_seen"] = true
	gs.day = 1
	gs.minutes = 8 * 60 + 30
	gs.weather = W.SUNNY
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await _frames(6)
	var cafe := current_scene
	var env = cafe.get_node("Environment")
	_check(audio._current_music == "cafe_morning", "the café opens with the morning music (%s)" % audio._current_music)
	gs.set_weather(W.RAINY)
	await _frames(2)
	_check(audio._current_music == "cafe_evening", "rain starts: the music softens (%s)" % audio._current_music)

	# Street life.
	var street = env.get_node("StreetLife")
	_check(street.get_walker_count() >= 1, "people are already walking past when the café opens")
	var first: Dictionary = street._walkers[0]
	var start_x: float = first.x
	await create_timer(0.5).timeout
	_check(absf(first.x - start_x) > 10.0, "passers-by walk (moved %.0f px)" % absf(first.x - start_x))
	street._walkers.clear()
	street.set_atmosphere({"rain": 1.0, "snow": 0.0})
	for i in 20:
		street._spawn(0.5)
	var umbrellas: int = street._walkers.filter(func(w: Dictionary) -> bool: return w.umbrella).size()
	_check(umbrellas >= 12, "in heavy rain most carry umbrellas (%d of 20)" % umbrellas)
	street._walkers.clear()
	street.set_atmosphere({"rain": 0.0, "snow": 1.0})
	for i in 10:
		street._spawn(0.5)
	var dry: int = street._walkers.filter(func(w: Dictionary) -> bool: return w.winter and not w.umbrella).size()
	_check(dry == 10, "in snow: hats and scarves, no umbrellas")
	street._walkers.clear()
	street._spawn()
	street._walkers[0].x = street.size.x + 200.0
	await _frames(2)
	_check(street.get_walker_count() == 0, "passers-by leave once they are out of view")

	# Sunbeams.
	var lighting = env.get_node("Lighting")
	env.apply_atmosphere(17.4, W.SUNNY, true)
	var golden: float = lighting.get_sun()
	env.apply_atmosphere(12.5, W.SUNNY, true)
	var noon: float = lighting.get_sun()
	env.apply_atmosphere(17.4, W.HEAVY_RAIN, true)
	var rainy: float = lighting.get_sun()
	env.apply_atmosphere(22.0, W.SUNNY, true)
	var night: float = lighting.get_sun()
	_check(golden > 0.8 and noon > 0.15 and noon < golden * 0.6, "sunbeams: golden hour %.2f, noon %.2f" % [golden, noon])
	_check(rainy < 0.02 and night < 0.02, "no sunbeams in heavy rain (%.2f) or at night (%.2f)" % [rainy, night])

	# Hazel.
	var hazel = env.get_node("FurnitureBack/Hazel")
	var suzene = env.get_node("Suzanne")
	_check(not hazel.is_awake(), "Hazel starts asleep")
	cafe._on_hazel_clicked()
	await _frames(2)
	_check(hazel.is_awake(), "clicking Hazel wakes her")
	var said: String = suzene._speech
	var lines: Dictionary = load("res://scripts/characters/protagonist.gd").get_profile().get("lines", {})
	_check(suzene.is_speaking() and (said in lines.get("hazel", []) or said in lines.get("hazel_rain", [])),
			"Suzanne says something to her (%s)" % said)
	await create_timer(hazel.AWAKE_TIME + 0.3).timeout
	_check(not hazel.is_awake(), "...and she goes back to sleep")

	# Suzanne's memories have their own music, and the café music returns after.
	gs.day = 3
	var event: Dictionary = story.get_event("photo")
	cafe._play_suzene_event(event)
	await create_timer(0.5).timeout
	_check(audio._current_music == "memory", "a memory plays the music-box theme (%s)" % audio._current_music)
	var dialogue = cafe.get_node("HUD").dialogue
	var safety := 0
	while dialogue.is_open() and safety < 200:
		safety += 1
		dialogue.advance()
		dialogue.advance()
		await _frames(2)
	await _frames(4)
	_check(audio._current_music != "memory", "after the memory the café music returns (%s)" % audio._current_music)

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
