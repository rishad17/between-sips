extends Node
## RecipeDB (autoload)
##
## Loads drinks, food, ingredients, preparation steps and station tools from
## data/recipes/recipes.json. To add a recipe, add an entry to that file:
## no code changes needed as long as it uses existing steps and tools.
##
## Recipe fields: id, name, order_name, description, category ("drink"/"food"),
## price, unlocked (starts unlocked?), unlock_cost, ingredients
## ({ingredient_id: amount}), steps (step ids in order), visual,
## weather_favorite (optional), steep_minutes / steep_window (teas: the ideal
## steeping time for the "steep" mini-game), visual.art_pattern ("heart",
## "leaf" or "tulip" for the latte art mini-game).
##
## Family recipes ("family": true, "short_name" for the chalkboard) come from
## Suzanne's parents' recipe book: they can't be bought, only found through her
## story (SuzeneStory unlocks them).
##
## Guest requests ("requests" in the same file): small wishes like "extra hot"
## or "with a leaf on top". An order item may carry one; build_recipe() returns
## the recipe with that request's extra steps and changed mini-game targets.
##
## Which recipes the player has unlocked is saved (see to_dict / from_dict).

signal recipe_unlocked(id: String)

const DATA_PATH := "res://data/recipes/recipes.json"

var recipes := {}      ## id -> recipe Dictionary
var steps := {}        ## step id -> step Dictionary
var tools := {}        ## tool id -> tool Dictionary
var ingredients := {}  ## ingredient id -> {name, pack_size, pack_price, start}
var requests := {}     ## request id -> {tag, order_text, for, add_after, add_end, change, visual}
var _recipe_order: Array[String] = []
var _unlocked := {}    ## id -> true, for recipes unlocked during play


func _ready() -> void:
	load_data()


func load_data() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not data is Dictionary:
		push_error("RecipeDB: could not read %s" % DATA_PATH)
		return
	steps = data.get("steps", {})
	tools = data.get("tools", {})
	ingredients = data.get("ingredients", {})
	requests = data.get("requests", {})
	recipes.clear()
	_recipe_order.clear()
	for recipe in data.get("recipes", []):
		recipes[recipe.id] = recipe
		_recipe_order.append(recipe.id)
		for step_id in recipe.get("steps", []):
			if not steps.has(step_id):
				push_warning("RecipeDB: recipe '%s' uses unknown step '%s'" % [recipe.id, step_id])
			elif not tools.has(steps[step_id].get("tool", "")):
				push_warning("RecipeDB: step '%s' uses unknown tool" % step_id)
		for ingredient_id in recipe.get("ingredients", {}):
			if not ingredients.has(ingredient_id):
				push_warning("RecipeDB: recipe '%s' uses unknown ingredient '%s'" % [recipe.id, ingredient_id])


func get_recipe(id: String) -> Dictionary:
	return recipes.get(id, {})


func has_recipe(id: String) -> bool:
	return recipes.has(id)


## Every recipe id in file order, locked or not.
func get_all_ids() -> Array[String]:
	return _recipe_order.duplicate()


## Unlocked recipes in file order. category: "" for all, or "drink" / "food".
func get_menu(category: String = "") -> Array[Dictionary]:
	var menu: Array[Dictionary] = []
	for id in _recipe_order:
		var recipe: Dictionary = recipes[id]
		if is_unlocked(id) and (category.is_empty() or recipe.get("category", "") == category):
			menu.append(recipe)
	return menu


func is_unlocked(id: String) -> bool:
	return _unlocked.has(id) or bool(get_recipe(id).get("unlocked", false))


func get_unlock_cost(id: String) -> int:
	return int(get_recipe(id).get("unlock_cost", 0))


## Pays for and unlocks a recipe. Returns false if it is already unlocked or
## the player cannot afford it. free = true skips payment (story rewards).
func unlock(id: String, free: bool = false) -> bool:
	if not has_recipe(id) or is_unlocked(id):
		return false
	if not free and not GameState.spend_money(get_unlock_cost(id)):
		return false
	_unlocked[id] = true
	recipe_unlocked.emit(id)
	return true


func get_price(id: String) -> int:
	return int(get_recipe(id).get("price", 0))


func get_display_name(id: String) -> String:
	return get_recipe(id).get("name", id)


func get_order_name(id: String) -> String:
	return get_recipe(id).get("order_name", get_display_name(id).to_lower())


## {ingredient_id: amount} used by one serving.
func get_ingredients(id: String) -> Dictionary:
	return get_recipe(id).get("ingredients", {})


func get_ingredient_name(ingredient_id: String) -> String:
	return ingredients.get(ingredient_id, {}).get("name", ingredient_id)


func get_step(step_id: String) -> Dictionary:
	return steps.get(step_id, {})


# --- Guest requests ----------------------------------------------------------

## The requests a guest may make for this recipe (latte art requests that match
## the recipe's own pattern are left out: nothing would change).
func get_requests_for(recipe_id: String) -> Array[String]:
	var result: Array[String] = []
	var own_pattern: String = get_recipe(recipe_id).get("visual", {}).get("art_pattern", "")
	for request_id in requests:
		var request: Dictionary = requests[request_id]
		if not recipe_id in request.get("for", []):
			continue
		if request.get("visual", {}).get("art_pattern", "") == own_pattern and not own_pattern.is_empty():
			continue
		result.append(request_id)
	return result


## Short label for tickets and the station, e.g. "extra hot" ("" for none).
func get_request_tag(request_id: String) -> String:
	return requests.get(request_id, {}).get("tag", "")


## "a latte, extra hot" - how a guest asks for it.
func get_order_text(recipe_id: String, request_id: String = "") -> String:
	return get_order_name(recipe_id) + str(requests.get(request_id, {}).get("order_text", ""))


## "Latte (extra hot)" - for tickets and lists.
func get_item_label(recipe_id: String, request_id: String = "") -> String:
	var tag := get_request_tag(request_id)
	return get_display_name(recipe_id) + (" (%s)" % tag if not tag.is_empty() else "")


## The recipe as this guest wants it: a copy with the request's steps added,
## its look changed, and "step_changes" ({step id: {key: value}}) for the
## brewing station to apply. Without a request it is a plain copy.
func build_recipe(recipe_id: String, request_id: String = "") -> Dictionary:
	var recipe := get_recipe(recipe_id).duplicate(true)
	if recipe.is_empty():
		return recipe
	recipe["step_changes"] = {}
	recipe["request"] = ""
	var request: Dictionary = requests.get(request_id, {})
	if request.is_empty() or not recipe_id in request.get("for", []):
		return recipe
	recipe.request = request_id
	var new_steps: Array = []
	var add_after: Dictionary = request.get("add_after", {})
	for step_id in recipe.get("steps", []):
		new_steps.append(step_id)
		new_steps.append_array(add_after.get(step_id, []))
	# Extras go before the final "plate" step, if there is one.
	var add_end: Array = request.get("add_end", [])
	if not add_end.is_empty():
		var at := new_steps.size() - 1 if not new_steps.is_empty() and new_steps[-1] == "plate" else new_steps.size()
		for i in add_end.size():
			new_steps.insert(at + i, add_end[i])
	recipe.steps = new_steps
	recipe.step_changes = request.get("change", {}).duplicate(true)
	var visual: Dictionary = recipe.get("visual", {})
	visual.merge(request.get("visual", {}), true)
	recipe.visual = visual
	return recipe


func get_tool_ids() -> Array:
	return tools.keys()


func get_tool_name(tool_id: String) -> String:
	return tools.get(tool_id, {}).get("name", tool_id)


## True if this recipe is especially popular in the given weather ("rainy", ...).
func is_weather_favorite(id: String, weather_key: String) -> bool:
	return weather_key in get_recipe(id).get("weather_favorite", [])


## Today's special: an unlocked drink that suits the weather, changing by day.
## Returns "" when no drink fits.
func get_special(weather_key: String, day: int) -> String:
	var options: Array[String] = []
	for recipe in get_menu("drink"):
		if is_weather_favorite(recipe.id, weather_key):
			options.append(recipe.id)
	if options.is_empty():
		return ""
	return options[day % options.size()]


func reset() -> void:
	_unlocked.clear()


func to_dict() -> Dictionary:
	return {"unlocked": _unlocked.keys()}


func from_dict(data: Dictionary) -> void:
	_unlocked.clear()
	for id in data.get("unlocked", []):
		if has_recipe(str(id)):
			_unlocked[str(id)] = true
