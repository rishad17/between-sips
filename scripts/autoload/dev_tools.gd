extends Node
## DevTools (autoload) - developer helpers. Does nothing in normal play.
##
## Command-line options (put them after "--"):
##   --scene=cafe            start directly in the café
##   --time=21:00            set the clock (24h)
##   --weather=2             0 Sunny, 1 Cloudy, 2 Rainy, 3 Heavy Rain, 4 Snowy
##   --ui=pause              open the pause menu (or settings, brew, or any HUD
##                           action such as recipes, inventory, decorate, journal)
##   --money=500             set the café's money
##   --unlock-recipes=all    unlock every recipe (or a list: honey_latte,sit_a_while)
##   --demo-decor            place a few decorations and pick new styles
##                           (--demo-decor=extras places the story-unlocked pieces and gifts)
##   --demo-journal          fill the journal with some visits and story progress
##   --story=mika            play that guest's next story chapter now
##                           (add --story-skip=N to click through N lines)
##                           (add --open-log to show the conversation log)
##   --guests=3              skip the intro and seat this many guests (fast-forwarded)
##   --couples=mei,june      with --guests: these couples come in first (by any member's id)
##   --serve-all             with --guests: everyone gets their order (cups on the tables)
##   --say=Hello             with --guests: every guest says this (--say=long: their longest line)
##   --walk-in=mika,june     these guests walk in now, in real time (to watch them walk)
##   --demo-order            the first guest orders a latte and a croissant
##                           (--demo-order=requests: a latte with a leaf and a thin slice of cheesecake)
##   --suzene-say            Suzanne greets the first guest (speech bubble)
##   --suzene-event=photo    play one of Suzanne's scenes (ids in data/suzene/story.json)
##   --event=market_day      make today a special day (ids in data/events/events.json)
##   --hazel                 wake Hazel the cat (as if clicked)
##   --ui=photo              click the family photo (shows it up close)
##   --ui=ending             show the ending screen (main stories marked finished)
##   --minigame=latte_art    open a brewing mini-game (latte_art, leaf, steep, bake, cake,
##                           cheesecake, loaf; with a guest request: thin, toasty, strong)
##   --fps=10                print average FPS over 10 seconds (vsync off), then quit
##   --advance=2             click through 2 dialogue lines (e.g. the opening scene)
##   --allow-save            let this dev run write saves (off by default)
##   --capture=C:/shot.png   save a screenshot after --capture-delay seconds, then quit
##
## Example:
##   Godot.exe --path . -- --scene=cafe --time=21:00 --capture=C:/temp/night.png


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var options := _parse_args()
	if options.is_empty():
		return
	# Dev runs never overwrite the player's saves (add --allow-save to test saving).
	if not options.has("allow-save"):
		SaveManager.saving_disabled = true
	await get_tree().process_frame

	if options.has("guests") or options.has("story") or options.has("skip-intro"):
		GameState.flags["intro_seen"] = true
	if options.has("scene") and options["scene"] == "cafe":
		get_tree().change_scene_to_file(SceneManager.CAFE)
		await get_tree().process_frame
	if options.has("time"):
		var parts: PackedStringArray = options["time"].split(":")
		GameState.minutes = int(parts[0]) * 60 + (int(parts[1]) if parts.size() > 1 else 0)
		GameState.from_dict(GameState.to_dict())  # Re-emit all signals.
	if options.has("demo-journal"):
		for id in ["mika", "ren", "eleanor"]:
			var rel := CustomerDB.get_relationship(id)
			for i in 3:
				CustomerDB.record_visit(id, i + 1, CustomerDB.get_profile(id).get("favorite_drinks", []).slice(0, 1), 1.0)
			var first: Dictionary = StoryDB.get_chapters(id)[0]
			var choice: Dictionary = first.nodes.start.get("choices", [{}])[0]
			StoryDB.add_note(first.id, choice.get("note", ""))
			StoryDB.complete_chapter(id, first)
	if options.get("demo-decor", "") == "extras":
		# The pieces that unlock through Suzanne's story and progress (Milestone 7).
		for pair in [["herb_pots", Vector2(1190, 772)], ["brass_desk_lamp", Vector2(900, 772)], ["margaret_tea_tin", Vector2(1290, 772)],
				["opening_bunting", Vector2(640, 250)], ["umbrella_stand", Vector2(1700, 1060)], ["specials_easel", Vector2(1540, 1060)],
				["hana_paper_cranes", Vector2(330, 760)], ["theo_book_stack", Vector2(1010, 772)]]:
			DecorState.grant_item(pair[0])
			DecorState.place_from_storage(pair[0], pair[1], false)
	elif options.has("demo-decor"):
		for pair in [["floor_lamp", Vector2(1860, 1060)], ["monstera_pot", Vector2(1160, 1060)], ["painting_sea", Vector2(628, 600)],
				["wall_clock", Vector2(628, 460)], ["paper_lantern", Vector2(1300, 760)], ["record_player", Vector2(980, 772)], ["armchair", Vector2(1780, 960)]]:
			DecorState.grant_item(pair[0])
			DecorState.place_from_storage(pair[0], pair[1], false)
		DecorState.grant_item("mika_painting")
		DecorState.owned_styles["curtains:linen"] = true
		DecorState.choose_style("curtains", "linen")
		if options.has("demo-styles"):
			for pair in [["wallpaper", "whitewashed"], ["floor", "checker_tiles"]]:
				DecorState.owned_styles["%s:%s" % pair] = true
				DecorState.choose_style(pair[0], pair[1])
	if options.has("money"):
		GameState.money = int(options["money"])
		GameState.money_changed.emit(GameState.money)
	if options.has("weather"):
		GameState.set_weather(int(options["weather"]))
	if options.has("unlock-recipes"):
		var ids: Array = RecipeDB.get_all_ids() if options["unlock-recipes"] == "all" else Array(str(options["unlock-recipes"]).split(","))
		for id in ids:
			RecipeDB.unlock(str(id), true)
	if options.has("guests"):
		var manager = get_tree().current_scene.get_node_or_null("CustomerManager")
		if manager != null:
			if options.has("couples"):
				for id in str(options["couples"]).split(","):
					manager.spawn_customer(id)
			for i in int(options["guests"]):
				manager.spawn_customer()
			Engine.time_scale = 6.0
			await get_tree().create_timer(9.0, true, false, true).timeout
			Engine.time_scale = 1.0
			if options.has("serve-all"):
				for guest in manager.get_customers():
					if guest.state == Customer.State.READING_MENU or guest.state == Customer.State.READY_TO_ORDER:
						guest.order = manager.order_board.create_order(guest, guest.display_name, ["latte"])
						manager.order_board.remove_order(guest.order)
						guest.receive_order(Color("c8955c"), true, randf() < 0.5)
			if options.has("demo-order") and not manager.get_customers().is_empty():
				var guest = manager.get_customers()[0]
				var with_requests: bool = options["demo-order"] == "requests"
				var order = manager.order_board.create_order(guest, guest.display_name,
						["latte", "cheesecake"] if with_requests else ["latte", "croissant"],
						["art_leaf", "thin_slice"] if with_requests else [])
				guest.start_waiting(order)
			if options.has("say"):
				# Every seated guest says this line (checks speech balloons):
				# --say=long uses the longest line in each guest's profile.
				for guest in manager.get_customers():
					guest.say(_longest_line(guest.profile) if options["say"] == "long" else str(options["say"]), 60.0)
			if options.has("suzene-say") and not manager.get_customers().is_empty():
				var suzene = get_tree().current_scene.get_node("Environment/Suzanne")
				suzene.greet(manager.get_customers()[0])
				suzene.sprite.set_expression("happy")
	if options.has("event"):
		await get_tree().create_timer(0.5, true, false, true).timeout
		var event := CafeEvents.force(str(options["event"]))
		if not event.is_empty():
			get_tree().current_scene._announce_event(event)
	if options.has("walk-in"):
		var walk_manager = get_tree().current_scene.get_node_or_null("CustomerManager")
		if walk_manager != null:
			for id in str(options["walk-in"]).split(","):
				walk_manager.spawn_customer(id)
	if options.has("hazel"):
		await get_tree().create_timer(0.5, true, false, true).timeout
		get_tree().current_scene._on_hazel_clicked()
	if options.has("minigame"):
		await get_tree().create_timer(0.5, true, false, true).timeout
		get_tree().current_scene.get_node("BrewStation").debug_preview(options["minigame"])
	if options.has("ui"):
		# Open a café overlay for screenshots: --ui=pause or --ui=settings
		await get_tree().create_timer(0.5, true, false, true).timeout
		var pause_menu := get_tree().current_scene.get_node_or_null("PauseMenu")
		if options["ui"] == "credits" and get_tree().current_scene.get("_credits_panel") != null:
			get_tree().current_scene._credits_panel.open()  # Title screen: --ui=credits
		elif pause_menu != null:
			if options["ui"] == "settings":
				pause_menu.open_settings()
			elif options["ui"] == "brew":
				get_tree().current_scene.get_node("BrewStation").open()
			elif options["ui"] == "photo":
				get_tree().current_scene._on_keepsake_clicked("photo")
			elif options["ui"] == "ending":
				for id in StoryDB.MAIN_STORY_GUESTS:
					for chapter in StoryDB.get_chapters(id):
						StoryDB.complete_chapter(id, chapter)
				get_tree().current_scene._ending.open(true)
			elif options["ui"] == "pause":
				pause_menu.open()
			elif options["ui"] in ["save", "load"]:
				pause_menu.open()
				pause_menu._slots.open_mode(options["ui"])
			elif options["ui"] == "summary":
				GameState.log_guest("Mika")
				GameState.log_story("Mika - \"Rainy Sketches\"")
				GameState.close_day()
			else:
				get_tree().current_scene._on_hud_action(options["ui"])
				if options.has("tab"):  # e.g. --tab=food for the recipe book
					for panel in get_tree().current_scene.find_children("*", "OverlayPanel", false, false):
						if panel.is_open():
							panel.select_tab(options["tab"])
					var decorate = get_tree().current_scene.get("_decorate")
					if decorate != null and decorate.is_open():
						decorate._tab = options["tab"]
						for button in decorate._tabs.get_children():
							button.set_pressed_no_signal(false)
						decorate._refresh()
	if options.has("story"):
		await get_tree().create_timer(0.5, true, false, true).timeout
		var cafe := get_tree().current_scene
		var hud = cafe.get_node("HUD")
		var id: String = options["story"]
		var chapter_index := StoryDB.get_completed_count(id)
		var chapter: Dictionary = StoryDB.get_chapters(id)[chapter_index]
		StoryRunner.run(chapter, id, CustomerDB.get_profile(id), hud.dialogue)
		for i in int(options.get("story-skip", "0")):
			await get_tree().create_timer(0.25, true, false, true).timeout
			hud.dialogue.advance()
			hud.dialogue.advance()
		if options.has("open-log"):
			await get_tree().create_timer(0.5, true, false, true).timeout
			hud.dialogue.open_log()
	if options.has("suzene-event"):
		# Play one of Suzanne's scenes: --suzene-event=photo (add --story-skip=N to click through lines)
		await get_tree().create_timer(0.5, true, false, true).timeout
		var cafe := get_tree().current_scene
		cafe._play_suzene_event(SuzeneStory.get_event(options["suzene-event"]))
		for i in int(options.get("story-skip", "0")):
			await get_tree().create_timer(0.3, true, false, true).timeout
			cafe.get_node("HUD").dialogue.advance()
			cafe.get_node("HUD").dialogue.advance()
	if options.has("advance"):
		# Click through N dialogue lines (e.g. the opening scene): --advance=2
		await get_tree().create_timer(2.0, true, false, true).timeout
		var dialogue = get_tree().current_scene.get_node("HUD").dialogue
		for i in int(options["advance"]):
			dialogue.advance()
			dialogue.advance()
			await get_tree().create_timer(0.3, true, false, true).timeout
	if options.has("drawcalls"):
		# Which parts of the scene cost draw calls: hide each node (to --drawcalls=DEPTH
		# levels) for a few frames and print how many draw calls disappear.
		await get_tree().create_timer(2.0, true, false, true).timeout
		var root := get_tree().current_scene
		var results := []
		var depth := int(options["drawcalls"])
		var base := await _measure_draw_calls()
		print("Draw calls, whole frame: ", base)
		var queue := [[root, 0]]
		while not queue.is_empty():
			var entry: Array = queue.pop_front()
			var node: Node = entry[0]
			for child in node.get_children():
				if child is CanvasItem and (child as CanvasItem).visible:
					(child as CanvasItem).visible = false
					var without := await _measure_draw_calls()
					(child as CanvasItem).visible = true
					results.append([base - without, str(root.get_path_to(child)), child.get_class()])
				if entry[1] + 1 < depth and (child is CanvasItem or child is CanvasLayer):
					queue.append([child, entry[1] + 1])
				elif child is CanvasLayer and entry[1] + 1 < depth:
					queue.append([child, entry[1] + 1])
		results.sort_custom(func(a, b) -> bool: return a[0] > b[0])
		for r in results.slice(0, 40):
			print("  %5d  %s (%s)" % r)
		get_tree().quit()
		return
	if options.has("fps"):
		# Measure the frame rate for N seconds: --fps=10 (vsync off for an honest number).
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		if options.has("graphics"):  # --graphics=1|2|3 (High, Medium, Low)
			Settings.set_graphics(int(options["graphics"]))
		var vp_rid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp_rid, true)
		await get_tree().create_timer(1.0, true, false, true).timeout
		var seconds := float(options["fps"])
		var start := Time.get_ticks_usec()
		var frames := Engine.get_process_frames()
		var worst := 0.0
		var sums := {"script": 0.0, "render_cpu": 0.0, "gpu": 0.0, "draw_calls": 0.0, "items": 0.0}
		var samples := 0
		while Time.get_ticks_usec() - start < seconds * 1000000.0:
			await get_tree().process_frame
			worst = maxf(worst, get_process_delta_time())
			sums.script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			sums.render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			sums.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			sums.draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			sums.items += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			samples += 1
		var elapsed := (Time.get_ticks_usec() - start) / 1000000.0
		var n := maxf(samples, 1)
		print("FPS report: avg %.1f fps over %.1f s, worst frame %.1f ms, static memory %.1f MB" % [
			(Engine.get_process_frames() - frames) / elapsed, elapsed, worst * 1000.0,
			OS.get_static_memory_usage() / 1048576.0])
		print("Frame breakdown (avg): scripts %.2f ms, render CPU %.2f ms, GPU %.2f ms, %d draw calls, nodes %d" % [
			sums.script / n, sums.render_cpu / n, sums.gpu / n, roundi(sums.draw_calls / n),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		get_tree().quit()
		return
	if options.has("capture"):
		var delay := float(options.get("capture-delay", "2.5"))
		await get_tree().create_timer(delay, true, false, true).timeout
		var image := get_viewport().get_texture().get_image()
		image.save_png(options["capture"])
		print("[DevTools] Screenshot saved: ", options["capture"])
		get_tree().quit()


## Average draw calls over a few frames (after letting a visibility change settle).
func _measure_draw_calls() -> int:
	for i in 3:
		await get_tree().process_frame
	var total := 0.0
	for i in 5:
		await get_tree().process_frame
		total += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return roundi(total / 5.0)


func _parse_args() -> Dictionary:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			var key := arg.substr(2, arg.find("=") - 2)
			options[key] = arg.substr(arg.find("=") + 1)
		elif arg.begins_with("--"):
			options[arg.substr(2)] = "true"
	return options


## The longest line in a guest profile's "lines" and "couple_talk" (for --say=long).
static func _longest_line(profile: Dictionary) -> String:
	var found := [""]
	var walk := func(value, self_ref: Callable) -> void:
		if value is String and value.length() > found[0].length():
			found[0] = value
		elif value is Array:
			for item in value:
				self_ref.call(item, self_ref)
		elif value is Dictionary:
			for item in value.values():
				self_ref.call(item, self_ref)
	walk.call(profile.get("lines", {}), walk)
	walk.call(profile.get("couple_talk", []), walk)
	return found[0].replace("{order}", "a latte")
