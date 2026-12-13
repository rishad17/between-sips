extends Node
## Shows the player's placed decorations in the café scene and keeps them in
## sync with DecorState. Lives inside cafe_environment.tscn.
##
## Layers (set in the scene): wall pieces hang on the wall, "sill" pieces sit
## on the window sill, "counter" pieces on the counter top, and floor pieces
## join the y-sorted FloorCustomers layer so guests walk in front of / behind
## them naturally.

@export var wall_layer: NodePath
@export var sill_layer: NodePath
@export var counter_layer: NodePath
@export var floor_layer: NodePath

var _nodes := {}  ## uid -> DecorItem


func _ready() -> void:
	DecorState.layout_changed.connect(_sync)
	_sync()


func get_item_node(uid: int) -> DecorItem:
	return _nodes.get(uid)


func get_item_nodes() -> Array:
	return _nodes.values()


## Which layer an item at `base` belongs to.
func layer_for(item: Dictionary, base: Vector2) -> Node2D:
	match item.get("placement", "floor"):
		"wall":
			return get_node(wall_layer)
		"counter":
			return get_node(counter_layer)
		"sill":
			return get_node(sill_layer)
		"surface":
			# Counter and sill are almost the same height; the counter ends where the sill begins.
			return get_node(counter_layer) if base.x <= CafeLayout.DECOR_COUNTER_SPAN.y else get_node(sill_layer)
		_:
			return get_node(floor_layer)


func _sync() -> void:
	var alive := {}
	for entry in DecorState.placed:
		alive[entry.uid] = true
		var item := DecorState.get_item(entry.id)
		var node: DecorItem = _nodes.get(entry.uid)
		var layer := layer_for(item, entry.pos)
		if node == null:
			node = DecorItem.new()
			node.uid = entry.uid
			node.setup(item, entry.flip)
			layer.add_child(node)
			_nodes[entry.uid] = node
		else:
			if node.get_parent() != layer:
				node.reparent(layer)
			if node.flip != entry.flip:
				node.setup(item, entry.flip)
		node.set_base(_shown_pos(item, entry.pos))
		node.visible = true
	for uid in _nodes.keys():
		if not alive.has(uid):
			_nodes[uid].queue_free()
			_nodes.erase(uid)


## Counter items saved before the counter was made shorter are shown at its
## right end instead of floating past it (the saved position is not changed).
func _shown_pos(item: Dictionary, pos: Vector2) -> Vector2:
	if item.get("placement", "") != "counter":
		return pos
	var half := float(item.get("size", [0, 0])[0]) * 0.5
	return Vector2(clampf(pos.x, CafeLayout.DECOR_COUNTER_SPAN.x + half, CafeLayout.DECOR_COUNTER_SPAN.y - half), pos.y)
