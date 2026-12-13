class_name OrderBoard
extends Node
## All open orders in the café. The brewing station prepares their items,
## the HUD shows them as tickets, and CustomerManager serves them.

signal orders_changed

var orders: Array[CafeOrder] = []
var _next_id := 1


func create_order(customer: Node2D, customer_name: String, recipe_ids: Array, requests: Array = []) -> CafeOrder:
	var order := CafeOrder.new(_next_id, customer, customer_name, recipe_ids, requests)
	_next_id += 1
	orders.append(order)
	orders_changed.emit()
	return order


func remove_order(order: CafeOrder) -> void:
	orders.erase(order)
	orders_changed.emit()


## Every item still to be prepared, oldest order first: [{"order": CafeOrder, "index": int}]
func get_pending_items() -> Array[Dictionary]:
	var pending: Array[Dictionary] = []
	for order in orders:
		for i in order.items.size():
			if order.items[i].status == CafeOrder.PENDING:
				pending.append({"order": order, "index": i})
	return pending


func complete_item(order: CafeOrder, index: int, perfect: bool, missed: bool = false) -> void:
	if not orders.has(order) or index < 0 or index >= order.items.size():
		return
	order.items[index].status = CafeOrder.READY
	order.items[index].perfect = perfect
	order.items[index].missed = missed and not perfect
	orders_changed.emit()


func get_ready_orders() -> Array[CafeOrder]:
	var ready: Array[CafeOrder] = []
	for order in orders:
		if order.is_ready():
			ready.append(order)
	return ready


func clear() -> void:
	orders.clear()
	orders_changed.emit()
