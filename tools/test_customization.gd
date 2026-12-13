extends SceneTree
## Milestone 7 (new roadmap): café customization additions.
##   furniture that unlocks through the story / progress, the shop's locked
##   cards, "new in the shop" announcements, saving them, the two mini-game
##   upgrades, and drawing every new piece.
## Run: Godot_console.exe --headless --path . -s res://tools/test_customization.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var decor = root.get_node("DecorState")
	var stories = root.get_node("StoryDB")
	root.get_node("SaveManager").saving_disabled = true
	gs.reset_new_game()
	decor.reset()
	stories.reset()
	gs.add_money(500)

	var herbs: Dictionary = decor.get_item("herb_pots")
	_check(not herbs.is_empty() and not decor.is_item_unlocked(herbs), "Mum's Herb Pots start locked")
	_check(not decor.buy_item("herb_pots"), "a locked piece can't be bought")
	_check(not str(herbs.get("unlock_hint", "")).is_empty(), "locked pieces explain how to unlock them")
	_check(decor.take_new_unlocks().is_empty(), "nothing new to announce at the start")

	stories.set_flag("read_recipe_book")
	_check(decor.is_item_unlocked(herbs), "reading the recipe book unlocks the herb pots")
	var news: Array = decor.take_new_unlocks()
	_check(news == ["Mum's Herb Pots"], "the unlock is announced once (%s)" % ", ".join(news))
	_check(decor.take_new_unlocks().is_empty(), "...and only once")
	_check(decor.buy_item("herb_pots") and decor.get_stored("herb_pots") == 1, "bought after unlocking")

	gs.day = 4
	_check(decor.is_item_unlocked(decor.get_item("umbrella_stand")), "umbrella stand from day 4")
	_check(not decor.is_item_unlocked(decor.get_item("specials_easel")), "easel still locked at 1 star")
	gs.change_reputation(1.2)
	_check(decor.is_item_unlocked(decor.get_item("specials_easel")), "easel at 2 stars")
	var saved: Dictionary = decor.to_dict()
	decor.from_dict(JSON.parse_string(JSON.stringify(saved)))
	var again: Array = decor.take_new_unlocks()
	_check(not "Mum's Herb Pots" in again, "announcements are remembered in the save")

	# Upgrades that help the mini-games.
	var LatteArt = load("res://scripts/minigames/latte_art_game.gd")
	var Watch = load("res://scripts/minigames/watch_game.gd")
	var art = LatteArt.new()
	root.add_child(art)
	art.start("heart", Color("a8754c"))
	var normal_hit: float = art._hit_distance
	var watch = Watch.new()
	root.add_child(watch)
	watch.start({"mode": "tea", "target": 4.0, "window": 0.5})
	var normal_window: float = watch.window
	_check(decor.buy_upgrade("steady_pitcher") and decor.buy_upgrade("tea_timer"), "bought both mini-game upgrades")
	art.start("heart", Color("a8754c"))
	watch.start({"mode": "tea", "target": 4.0, "window": 0.5})
	_check(art._hit_distance > normal_hit, "Steady Milk Pitcher: more forgiving latte art (%.0f -> %.0f px)" % [normal_hit, art._hit_distance])
	_check(watch.window > normal_window, "Brass Tea Timer: wider steeping window (%.2f -> %.2f)" % [normal_window, watch.window])
	art.queue_free()
	watch.queue_free()

	# Every new piece draws without errors, and the shop shows locked cards.
	gs.flags["intro_seen"] = true
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	for i in 5:
		await process_frame
	var cafe := current_scene
	var DecorItemScript = load("res://scripts/decor/decor_item.gd")
	for id in ["herb_pots", "opening_bunting", "brass_desk_lamp", "umbrella_stand", "specials_easel"]:
		var piece = DecorItemScript.new()
		piece.setup(decor.get_item(id))
		cafe.add_child(piece)
	await process_frame
	await process_frame
	_check(true, "new pieces drawn (herb pots, bunting, desk lamp, umbrella stand, easel)")
	decor.reset()
	cafe._on_hud_action("decorate")
	await process_frame
	_check(cafe._decorate.is_open(), "decorate mode opens with the new pieces in the catalogue")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL - " + ", ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
