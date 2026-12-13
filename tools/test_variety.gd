extends SceneTree
## Checks that guests vary what they say and what they order:
##   - a guest never repeats yesterday's lines (and saved memory survives a load);
##   - every guest request ("extra hot", "a thin one"...) is valid data;
##   - requests change the recipe at the brewing station (extra steps, new
##     targets) and the order still gets made, perfectly.
## Run: Godot_console.exe --headless --path . -s res://tools/test_variety.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	game_state.reset_new_game()
	game_state.flags["intro_seen"] = true
	root.get_node("SaveManager").saving_disabled = true
	var customers = root.get_node("CustomerDB")
	var recipes = root.get_node("RecipeDB")

	# --- Dialogue: no repeats from one day to the next ---
	for id in customers.get_ids():
		var profile: Dictionary = customers.get_profile(id)
		var lines: Dictionary = profile.get("lines", {})
		var yesterday := {}
		var seen := {}
		var repeats_next_day := 0
		var repeats_ever := 0
		for day in range(1, 7):
			game_state.day = day
			var today := {}
			for key in ["return_visit", "order", "served", "thanks"]:
				var text: String = customers.pick_line(id, lines.get(key, []))
				today[text] = true
				if yesterday.has(text):
					repeats_next_day += 1
				if seen.has(text):
					repeats_ever += 1
				seen[text] = true
			yesterday = today
		_check(repeats_next_day == 0, "%s never repeats yesterday's lines" % id)
		_check(repeats_ever == 0, "%s says something new on each of six visits" % id)
	# Guest lines only use the {order} / {Order} placeholders (both are filled in).
	var odd := []
	var placeholder := RegEx.create_from_string("\\{(\\w+)\\}")
	for id in customers.get_ids():
		for key in customers.get_profile(id).get("lines", {}):
			var values = customers.get_profile(id).lines[key]
			for text in (values if values is Array else []):
				for m in placeholder.search_all(str(text)):
					if not m.get_string(1) in ["order", "Order"]:
						odd.append("%s: %s" % [id, text])
	_check(odd.is_empty(), "guest lines use only {order}/{Order} %s" % [odd])
	# Couples vary their conversation too.
	var mei: Dictionary = customers.get_profile("mei")
	var talk: Array = mei.get("couple_talk", [])
	var firsts := talk.map(func(p) -> String: return str(p[0]))
	game_state.day = 10
	var a: int = customers.pick_index("mei", firsts)
	game_state.day = 11
	var b: int = customers.pick_index("mei", firsts)
	_check(a != b, "Luna and Ethan don't replay yesterday's conversation")
	# The memory is saved.
	var saved: Dictionary = customers.to_dict()
	var remembered := int(saved.get("said", {}).get("mika", {}).size())
	customers.reset()
	customers.from_dict(JSON.parse_string(JSON.stringify(saved)))
	_check(remembered > 0 and customers.said.get("mika", {}).size() == remembered, "line memory survives save and load (%d lines)" % remembered)

	# --- Requests: valid data ---
	var bad := []
	for request_id in recipes.requests:
		var request: Dictionary = recipes.requests[request_id]
		if str(request.get("tag", "")).is_empty() or str(request.get("order_text", "")).is_empty():
			bad.append("%s: no tag/order_text" % request_id)
		for recipe_id in request.get("for", []):
			if not recipes.has_recipe(recipe_id):
				bad.append("%s: unknown recipe %s" % [request_id, recipe_id])
				continue
			var built: Dictionary = recipes.build_recipe(recipe_id, request_id)
			for step_id in built.steps:
				var step: Dictionary = recipes.get_step(step_id)
				if step.is_empty() or not recipes.tools.has(step.get("tool", "")):
					bad.append("%s/%s: bad step %s" % [request_id, recipe_id, step_id])
			for step_id in built.step_changes:
				if not step_id in built.steps:
					bad.append("%s/%s: changes missing step %s" % [request_id, recipe_id, step_id])
	_check(bad.is_empty(), "all %d requests are valid %s" % [recipes.requests.size(), bad])
	var drinks_with_requests := 0
	for id in recipes.get_all_ids():
		if not recipes.get_requests_for(id).is_empty():
			drinks_with_requests += 1
	_check(drinks_with_requests >= 18, "most recipes can come with a request (%d)" % drinks_with_requests)
	_check(not "art_heart" in recipes.get_requests_for("latte"), "a latte isn't 'requested' with the heart it already has")
	_check(recipes.get_order_text("latte", "extra_hot") == "a latte, extra hot", "order text: %s" % recipes.get_order_text("latte", "extra_hot"))
	var shot: Dictionary = recipes.build_recipe("americano", "extra_shot")
	_check(shot.steps == ["grind", "tamp", "extract", "extract_again", "hot_water"], "extra shot adds a second pull %s" % [shot.steps])
	var cream: Dictionary = recipes.build_recipe("cheesecake", "with_cream")
	_check(cream.steps[-1] == "plate" and "cream_on_side" in cream.steps, "extras go before plating %s" % [cream.steps])
	_check(recipes.build_recipe("latte").steps == recipes.get_recipe("latte").steps, "no request = the usual recipe")
	_check(recipes.get_recipe("latte").get("visual", {}).get("art_pattern") == "heart", "building a recipe doesn't change the original")

	# --- At the station ---
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	for i in 5:
		await process_frame
	var cafe := current_scene
	var board = cafe.get_node("OrderBoard")
	var brew = cafe.get_node("BrewStation")
	var dummy := Node2D.new()
	cafe.add_child(dummy)
	var order = board.create_order(dummy, "Tester", ["latte", "black_tea", "croissant", "cheesecake", "cookie"], ["art_leaf", "strong_tea", "toasty", "thin_slice", "warm_cookies"])
	_check(order.describe() == "Latte (leaf art) & Black Tea (strong) & Croissant (toasty) & Cheesecake (thin slice) & Cookies (warmed)", "ticket: %s" % order.describe())
	brew.open()
	await process_frame
	var seen_values := {}
	var safety := 0
	while not order.is_ready() and safety < 3000:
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
			"latte_art":
				seen_values["pattern"] = brew._latte_art.pattern
				brew.debug_finish_minigame()
			"steep":
				seen_values["steep"] = brew._watch.target
				brew.debug_finish_minigame()
			"bake":
				seen_values["bake_%s" % brew._recipe.id] = brew._watch.target
				brew.debug_finish_minigame()
			"cake_cut":
				seen_values["slice"] = brew._cake_cut.slice_size
				brew.debug_finish_minigame()
		var wait_until := Time.get_ticks_msec() + 5000
		while brew._busy and Time.get_ticks_msec() < wait_until:
			await process_frame
	_check(order.is_ready(), "all five requested items prepared")
	_check(seen_values.get("pattern") == "leaf", "leaf requested -> leaf to trace (%s)" % seen_values.get("pattern"))
	_check(is_equal_approx(float(seen_values.get("steep", 0.0)), 5.0), "strong tea steeps 5 min, not 4 (%s)" % seen_values.get("steep"))
	_check(is_equal_approx(float(seen_values.get("bake_croissant", 0.0)), 0.8), "toasty croissant bakes longer (%s)" % seen_values.get("bake_croissant"))
	_check(seen_values.has("bake_cookie"), "warmed cookies go in the oven")
	_check(seen_values.get("slice") == "thin", "thin slice requested -> thin dotted line")
	var perfect := 0
	for item in order.items:
		perfect += 1 if item.perfect else 0
	_check(perfect == 5, "requested items can be perfect (%d/5)" % perfect)

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
