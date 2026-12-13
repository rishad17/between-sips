extends SceneTree
## Checks the brewing mini-games (Milestone 3):
##   latte art scoring (good trace = perfect, scribble = not perfect),
##   tea steeping and oven timing, and preparing a latte, a black tea and a
##   croissant at the station with the mini-game popup.
## Run: Godot_console.exe --headless --path . -s res://tools/test_minigames.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	game_state.reset_new_game()
	game_state.flags["intro_seen"] = true
	root.get_node("SaveManager").saving_disabled = true

	# --- Latte art scoring ---
	var LatteArt = load("res://scripts/minigames/latte_art_game.gd")
	for pattern in ["heart", "leaf", "tulip"]:
		var art = LatteArt.new()
		root.add_child(art)
		art.size = Vector2(450, 490)
		art.start(pattern, Color("a8754c"))
		var result := []
		art.finished.connect(func(p: bool, m: String) -> void: result.append([p, m]))
		# A careful (slightly wobbly) trace along the guide.
		art._strokes.append(PackedVector2Array())
		for i in art._guide.size():
			art._add_point(art._guide[i] + Vector2(sin(i * 0.9) * 6.0, cos(i * 0.7) * 6.0))
		art.finish()
		_check(result.size() == 1 and result[0][0], "%s: careful trace is perfect (score %.2f, %s)" % [pattern, art.get_score(), result[0][1] if not result.is_empty() else "-"])
		art.queue_free()

	var scribble = LatteArt.new()
	root.add_child(scribble)
	scribble.size = Vector2(450, 490)
	scribble.start("heart", Color("a8754c"))
	scribble._strokes.append(PackedVector2Array())
	for i in 200:
		scribble._add_point(Vector2(randf_range(-170, 170), randf_range(-170, 170)))
	_check(scribble.get_score() < scribble.PERFECT_SCORE, "random scribble is not perfect (score %.2f)" % scribble.get_score())
	scribble.queue_free()

	# --- Watch game (tea / oven) ---
	var Watch = load("res://scripts/minigames/watch_game.gd")
	var watch = Watch.new()
	root.add_child(watch)
	var outcomes := []
	watch.finished.connect(func(p: bool, m: String) -> void: outcomes.append([p, m]))
	watch.start({"mode": "tea", "target": 4.0, "window": 0.5})
	watch.value = 4.2
	watch.stop()
	watch.start({"mode": "tea", "target": 4.0, "window": 0.5})
	watch.value = 2.0
	watch.stop()
	watch.start({"mode": "oven", "target": 0.62, "window": 0.09})
	watch.value = 0.95
	watch.stop()
	_check(outcomes.size() == 3, "watch game reported three results")
	if outcomes.size() == 3:
		_check(outcomes[0][0], "tea at 4.2 of 4.0 min is perfect (%s)" % outcomes[0][1])
		_check(not outcomes[1][0], "tea at 2.0 min is not perfect (%s)" % outcomes[1][1])
		_check(not outcomes[2][0], "burnt pastry is not perfect (%s)" % outcomes[2][1])
	# Left alone, the timer ends by itself.
	watch.start({"mode": "tea", "target": 1.0, "window": 0.3})
	Engine.time_scale = 10.0
	var deadline := Time.get_ticks_msec() + 3000
	while watch.running and Time.get_ticks_msec() < deadline:
		await process_frame
	Engine.time_scale = 1.0
	_check(not watch.running, "steeping stops on its own if forgotten")
	watch.queue_free()

	# --- Cake cutting ---
	var CakeCut = load("res://scripts/minigames/cake_cut_game.gd")
	var knife = CakeCut.new()
	root.add_child(knife)
	var cuts := []
	knife.finished.connect(func(p: bool, m: String) -> void: cuts.append([p, m]))
	for food_id in ["cheesecake", "chocolate_cake", "lemon_cake"]:
		knife.start(food_id)
		knife.debug_cut_on_target()
		await knife.finished
	knife.start("cheesecake")
	knife._phase = 0.0  # Knife at its thinnest.
	knife.stop()
	await knife.finished
	knife.start("lemon_cake")
	knife._phase = 0.5  # Knife at its thickest.
	knife.stop()
	await knife.finished
	_check(cuts.size() == 5, "cake cutting reported five results")
	if cuts.size() == 5:
		_check(cuts[0][0] and cuts[1][0] and cuts[2][0], "cuts on the dotted line are perfect (round and loaf)")
		_check(not cuts[3][0], "a sliver of cheesecake is not perfect (%s)" % cuts[3][1])
		_check(not cuts[4][0], "a huge slab of loaf is not perfect (%s)" % cuts[4][1])
	knife.queue_free()

	# --- At the station ---
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	for i in 5:
		await process_frame
	var cafe := current_scene
	var board = cafe.get_node("OrderBoard")
	var brew = cafe.get_node("BrewStation")
	var dummy := Node2D.new()
	cafe.add_child(dummy)
	var order = board.create_order(dummy, "Tester", ["latte", "black_tea", "croissant", "cheesecake"])
	brew.open()
	await process_frame
	var popups := {}
	var safety := 0
	while not order.is_ready() and safety < 2000:
		safety += 1
		var step: Dictionary = brew._current_step()
		if step.is_empty() or brew._busy:
			await process_frame
			continue
		brew._on_tool_pressed(step.tool)
		await process_frame
		match step.get("type"):
			"timing":
				brew._on_stop_pressed()
			"latte_art", "steep", "bake", "cake_cut":
				popups[step.type] = brew._popup.visible
				brew.debug_finish_minigame()
		var wait_until := Time.get_ticks_msec() + 5000
		while brew._busy and Time.get_ticks_msec() < wait_until:
			await process_frame
	_check(order.is_ready(), "latte, black tea, croissant and cheesecake prepared")
	_check(popups.get("latte_art", false), "latte art popup shown for the latte")
	_check(popups.get("steep", false), "steeping popup shown for the tea")
	_check(popups.get("bake", false), "oven popup shown for the croissant")
	_check(popups.get("cake_cut", false), "cake-cutting popup shown for the cheesecake")
	var perfect := 0
	for item in order.items:
		perfect += 1 if item.perfect else 0
	_check(perfect == 4, "all four items perfect (%d/4)" % perfect)
	_check(not brew._popup.visible, "popup closed afterwards")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
