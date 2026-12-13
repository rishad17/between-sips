extends SceneTree
## Checks recipes, unlocking and ingredient stock (Milestone 3).
## Run: Godot_console.exe --headless --path . -s res://tools/test_economy.gd

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_state = root.get_node("GameState")
	var recipe_db = root.get_node("RecipeDB")
	var inventory = root.get_node("Inventory")
	game_state.reset_new_game()
	recipe_db.reset()
	inventory.reset()

	# Data integrity: every step, tool and ingredient referenced exists.
	for id in recipe_db.get_all_ids():
		for step_id in recipe_db.get_recipe(id).steps:
			_check(recipe_db.steps.has(step_id), "%s: step %s exists" % [id, step_id], true)
			_check(recipe_db.tools.has(recipe_db.get_step(step_id).tool), "%s: tool for %s exists" % [id, step_id], true)
		for ingredient_id in recipe_db.get_ingredients(id):
			_check(recipe_db.ingredients.has(ingredient_id), "%s: ingredient %s exists" % [id, ingredient_id], true)
	var family: Array = recipe_db.get_all_ids().filter(func(id) -> bool: return recipe_db.get_recipe(id).get("family", false))
	_check(recipe_db.get_all_ids().size() == 21 and family.size() == 4, "21 recipes defined (17 on the menu + 4 family recipes)")
	_check(recipe_db.get_menu().size() == 8, "8 recipes on the starting menu")

	# Unlocking.
	game_state.money = 10
	_check(not recipe_db.unlock("matcha_latte"), "cannot unlock without enough money")
	game_state.money = 100
	_check(recipe_db.unlock("matcha_latte"), "unlock matcha latte")
	_check(game_state.money == 55, "unlock cost paid ($100 -> $55)")
	_check(recipe_db.is_unlocked("matcha_latte"), "matcha latte unlocked")
	_check(not recipe_db.unlock("matcha_latte"), "cannot unlock twice")
	_check(recipe_db.unlock("sandwich", true) and game_state.money == 55, "free unlock (story reward) costs nothing")

	# Stock.
	_check(not inventory.can_make("matcha_latte"), "no matcha in stock yet")
	_check(inventory.buy_pack("matcha"), "buy matcha pack")
	_check(inventory.get_stock("matcha") == 6 and game_state.money == 48, "pack added 6 servings for $7")
	_check(inventory.servings_available("latte") == 16, "latte servings limited by milk (16)")
	_check(inventory.servings_available("latte", {"milk": 15}) == 1, "reservations reduce servings")
	_check(inventory.consume_recipe("latte"), "consume one latte")
	_check(inventory.get_stock("coffee_beans") == 19 and inventory.get_stock("milk") == 15, "latte used 1 bean + 1 milk")
	game_state.money = 0
	_check(not inventory.buy_pack("milk"), "cannot buy without money")

	# Guests only order what can be made.
	var board = load("res://scripts/cafe/order_board.gd").new()
	var manager = load("res://scripts/customers/customer_manager.gd").new()
	manager.order_board = board
	root.add_child(board)
	root.add_child(manager)
	var empty := {}
	for id in inventory.to_dict():
		empty[id] = 0
	empty["tea_leaves"] = 1  # Everything else is empty.
	inventory.from_dict(empty)
	var profile := {"favorite_drinks": ["latte"], "favorite_foods": ["croissant"], "food_chance": 1.0}
	var items: Array = manager._choose_items(profile)
	_check(items == ["black_tea"], "only black tea can be ordered (%s)" % [items])
	board.create_order(null, "Test", items)
	items = manager._choose_items(profile)
	_check(items.is_empty(), "nothing left once the last tea is promised (%s)" % [items])

	# Save round trip.
	var saved_recipes: Dictionary = recipe_db.to_dict()
	var saved_stock: Dictionary = inventory.to_dict()
	recipe_db.reset()
	inventory.reset()
	recipe_db.from_dict(saved_recipes)
	inventory.from_dict(saved_stock)
	_check(recipe_db.is_unlocked("matcha_latte") and recipe_db.is_unlocked("sandwich"), "unlocks restored")
	_check(inventory.get_stock("tea_leaves") == 1 and inventory.get_stock("milk") == 0, "stock restored")

	print("RESULT: %s" % ("PASS" if _failures.is_empty() else "FAIL\n  " + "\n  ".join(_failures)))
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String, quiet: bool = false) -> void:
	if condition:
		if not quiet:
			print("  [ok] ", label)
	else:
		print("  [FAIL] ", label)
		_failures.append(label)
