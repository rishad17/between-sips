extends SceneTree
## Checks decoration (Milestone 5): buying, placing, moving, storing, styles,
## upgrades, charm, placement rules, extra seats and saving.
## Run: Godot_console.exe --headless --path . -s res://tools/test_decor.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var decor = root.get_node("DecorState")
	var mode_script = load("res://scripts/decor/decorate_mode.gd")
	game_state.reset_new_game()
	decor.reset()
	game_state.money = 300

	_check(decor.items.size() >= 25, "catalogue loaded (%d items)" % decor.items.size())
	_check(decor.get_charm() == 0, "fresh café has no extra charm")

	# Buying and placing.
	_check(decor.buy_item("bentwood_chair") and game_state.money == 275, "buy a chair for $25")
	_check(not decor.buy_item("mika_painting"), "gifts cannot be bought")
	var chair: Dictionary = decor.get_item("bentwood_chair")
	var spot := Vector2(1800, 1000)
	_check(mode_script.is_valid_spot(chair, spot), "free floor spot is valid")
	_check(not mode_script.is_valid_spot(chair, Vector2(1235, 1040)), "spot on top of the built-in table is invalid")
	_check(not mode_script.is_valid_spot(chair, Vector2(600, 1000)), "floor piece behind the counter is invalid")
	var uid: int = decor.place_from_storage("bentwood_chair", spot, false)
	_check(uid > 0 and decor.get_stored("bentwood_chair") == 0, "chair placed from storage")
	_check(decor.get_charm() == 1, "charm +1 from the chair")
	_check(not mode_script.is_valid_spot(chair, spot + Vector2(20, 0)), "cannot overlap a placed piece")
	_check(mode_script.is_valid_spot(chair, spot + Vector2(20, 0), uid), "moving piece ignores itself")

	# Seats from furniture.
	var seats: Array = decor.get_extra_seats()
	_check(seats.size() == 1 and seats[0].pos == spot + Vector2(0, -98), "chair adds one seat at the right height")
	decor.move_placed(uid, Vector2(1760, 1000), true)
	_check(decor.get_extra_seats()[0].pos.x == 1760, "seat moves with the chair")

	# Wall / counter / sill snapping.
	var painting: Dictionary = decor.get_item("painting_sea")
	_check(mode_script.is_valid_spot(painting, Vector2(628, 600)), "painting fits on the gallery wall")
	_check(not mode_script.is_valid_spot(painting, Vector2(1300, 500)), "painting cannot hang on the window")
	var lantern: Dictionary = decor.get_item("paper_lantern")
	_check(mode_script.snap_base(lantern, Vector2(500, 700)).y == 772.0, "surface piece snaps to the counter top on the left")
	_check(mode_script.snap_base(lantern, Vector2(1500, 700)).y == 760.0, "surface piece snaps to the sill on the right")

	# Storing.
	decor.store_placed(uid)
	_check(decor.placed.is_empty() and decor.get_stored("bentwood_chair") == 1, "chair put back in storage")

	# Styles and upgrades.
	_check(decor.choose_style("curtains", "velvet") and game_state.money == 215, "buy velvet curtains ($60)")
	_check(decor.choose_style("curtains", "none") and game_state.money == 215, "switching to an owned style is free")
	_check(decor.choose_style("curtains", "velvet") and game_state.money == 215, "owned style stays free")
	_check(decor.get_charm() == 3, "style charm counts")
	_check(decor.buy_upgrade("tip_jar") and decor.has_upgrade("tip_jar"), "buy tip jar")
	_check(not decor.buy_upgrade("tip_jar"), "cannot buy an upgrade twice")
	var before: float = decor.get_arrival_multiplier()
	game_state.money = 500
	decor.buy_upgrade("cafe_sign")
	_check(decor.get_arrival_multiplier() < before, "café sign makes guests arrive more often")

	# Gifts.
	decor.grant_item("mika_painting")
	_check(decor.get_stored("mika_painting") == 1, "story gift arrives in storage")

	# Save round trip.
	decor.place_from_storage("bentwood_chair", Vector2(1800, 1000), true)
	var saved: Dictionary = decor.to_dict()
	decor.reset()
	_check(decor.placed.is_empty() and decor.get_style("curtains").id == "none", "reset clears everything")
	decor.from_dict(JSON.parse_string(JSON.stringify(saved)))
	_check(decor.placed.size() == 1 and decor.placed[0].flip and decor.placed[0].pos == Vector2(1800, 1000), "layout restored")
	_check(decor.get_style("curtains").id == "velvet" and decor.has_upgrade("cafe_sign") and decor.get_stored("mika_painting") == 1, "styles, upgrades and storage restored")

	# A guest can sit on the placed chair.
	change_scene_to_file("res://scenes/cafe/cafe.tscn")
	await process_frame
	await process_frame
	var manager = current_scene.get_node("CustomerManager")
	var seat_ids := []
	for seat in manager.get_all_seats():
		seat_ids.append(seat.id)
	_check(seat_ids.size() == load("res://scripts/cafe/cafe_layout.gd").get_seats().size() + 1 and "decor_%d_0" % decor.placed[0].uid in seat_ids, "manager offers the placed chair as a seat")
	var spawner = current_scene.get_node("Environment/DecorSpawner")
	_check(spawner.get_item_nodes().size() == 1, "placed chair is shown in the café")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL\n  " + "\n  ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if condition else "FAIL", label])
	if not condition:
		_failures.append(label)
