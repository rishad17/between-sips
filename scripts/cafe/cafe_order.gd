class_name CafeOrder
extends RefCounted
## One customer's order: a list of recipe items, each pending or ready.

const PENDING := "pending"
const READY := "ready"

var id := 0
var customer: Node2D  ## The Customer who placed it.
var customer_name := ""
## Each item: {"recipe_id": String, "request": String ("" or a RecipeDB
## request id like "extra_hot"), "status": PENDING or READY, "perfect": bool,
## "missed": bool (a timing or mini-game step was attempted and none came out perfect)}
var items: Array[Dictionary] = []


## `requests` (optional) runs parallel to recipe_ids: "" means no request.
func _init(order_id: int, for_customer: Node2D, name: String, recipe_ids: Array, requests: Array = []) -> void:
	id = order_id
	customer = for_customer
	customer_name = name
	for i in recipe_ids.size():
		var request: String = str(requests[i]) if i < requests.size() else ""
		items.append({"recipe_id": recipe_ids[i], "request": request, "status": PENDING, "perfect": false, "missed": false})


## "Latte (extra hot)"
func item_label(index: int) -> String:
	return RecipeDB.get_item_label(items[index].recipe_id, items[index].get("request", ""))


func is_ready() -> bool:
	for item in items:
		if item.status != READY:
			return false
	return true


func get_pending_recipe_ids() -> Array[String]:
	var pending: Array[String] = []
	for item in items:
		if item.status == PENDING:
			pending.append(item.recipe_id)
	return pending


func get_recipe_ids() -> Array[String]:
	var ids: Array[String] = []
	for item in items:
		ids.append(item.recipe_id)
	return ids


func total_price() -> int:
	var total := 0
	for item in items:
		total += RecipeDB.get_price(item.recipe_id)
	return total


## Items whose timing / mini-game steps all missed: the guest is a bit let down.
func missed_count() -> int:
	var count := 0
	for item in items:
		if item.get("missed", false):
			count += 1
	return count


func perfect_count() -> int:
	var count := 0
	for item in items:
		if item.perfect:
			count += 1
	return count


## "Latte (extra hot) & Cheesecake". With recipe_ids, only those items
## (still with their requests).
func describe(recipe_ids: Array = []) -> String:
	var names: Array[String] = []
	var wanted := recipe_ids.duplicate()
	for i in items.size():
		if not recipe_ids.is_empty():
			if not items[i].recipe_id in wanted:
				continue
			wanted.erase(items[i].recipe_id)
		names.append(item_label(i))
	return " & ".join(names)
