extends Node
## Inventory (autoload)
##
## How many servings of each ingredient are on the shelves. Ingredients are
## defined in data/recipes/recipes.json ("ingredients"). Buying a pack adds
## pack_size servings for pack_price. Preparing a recipe uses its
## "ingredients" amounts.
##
## Nothing here ever punishes the player: if stock runs out, guests simply
## order something else (see CustomerManager).

signal stock_changed(ingredient_id: String, amount: int)

var _stock := {}  ## ingredient id -> servings


func _ready() -> void:
	reset()


## Fills the shelves with the starting stock from the data file.
func reset() -> void:
	_stock.clear()
	for id in RecipeDB.ingredients:
		_stock[id] = int(RecipeDB.ingredients[id].get("start", 0))


func get_stock(ingredient_id: String) -> int:
	return int(_stock.get(ingredient_id, 0))


func get_pack_size(ingredient_id: String) -> int:
	return int(RecipeDB.ingredients.get(ingredient_id, {}).get("pack_size", 1))


func get_pack_price(ingredient_id: String) -> int:
	return int(RecipeDB.ingredients.get(ingredient_id, {}).get("pack_price", 0))


## Buys one pack. Returns false if the player cannot afford it.
func buy_pack(ingredient_id: String) -> bool:
	if not RecipeDB.ingredients.has(ingredient_id):
		return false
	if not GameState.spend_money(get_pack_price(ingredient_id)):
		return false
	add_stock(ingredient_id, get_pack_size(ingredient_id))
	AudioManager.play_sfx("coins")
	return true


func add_stock(ingredient_id: String, amount: int) -> void:
	_stock[ingredient_id] = maxi(0, get_stock(ingredient_id) + amount)
	stock_changed.emit(ingredient_id, _stock[ingredient_id])


## How many servings of a recipe the shelves can make, minus `reserved`
## ({ingredient_id: amount} already promised to other orders).
func servings_available(recipe_id: String, reserved: Dictionary = {}) -> int:
	var needs := RecipeDB.get_ingredients(recipe_id)
	if needs.is_empty():
		return 999
	var best := 999
	for id in needs:
		var per := maxi(1, int(needs[id]))
		best = mini(best, (get_stock(id) - int(reserved.get(id, 0))) / per)
	return maxi(best, 0)


func can_make(recipe_id: String, reserved: Dictionary = {}) -> bool:
	return servings_available(recipe_id, reserved) > 0


## Uses the ingredients of one serving. Returns false (and uses nothing) if
## something is missing.
func consume_recipe(recipe_id: String) -> bool:
	if not can_make(recipe_id):
		return false
	var needs := RecipeDB.get_ingredients(recipe_id)
	for id in needs:
		add_stock(id, -int(needs[id]))
	return true


## Ingredient names that are missing for one serving, for hints.
func get_missing(recipe_id: String) -> Array[String]:
	var missing: Array[String] = []
	var needs := RecipeDB.get_ingredients(recipe_id)
	for id in needs:
		if get_stock(id) < int(needs[id]):
			missing.append(RecipeDB.get_ingredient_name(id))
	return missing


## Adds the ingredients of each recipe id to a {ingredient_id: amount} total.
static func sum_ingredients(recipe_ids: Array) -> Dictionary:
	var total := {}
	for recipe_id in recipe_ids:
		var needs := RecipeDB.get_ingredients(recipe_id)
		for id in needs:
			total[id] = int(total.get(id, 0)) + int(needs[id])
	return total


## True if any ingredient used by an unlocked recipe is running low.
func is_low(ingredient_id: String) -> bool:
	return get_stock(ingredient_id) <= 3


func to_dict() -> Dictionary:
	return _stock.duplicate()


func from_dict(data: Dictionary) -> void:
	reset()
	for id in data:
		if RecipeDB.ingredients.has(id):
			_stock[id] = maxi(0, int(data[id]))
