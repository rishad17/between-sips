extends Node
## DecorState (autoload)
##
## Everything about how the café looks: furniture the player owns, where each
## piece is placed, the chosen wallpaper / floor / curtains, and bought upgrades.
## The catalogue lives in data/furniture/furniture.json.
##
## Placed pieces are saved as {uid, id, pos: [x, y], flip}. Unplaced pieces wait
## in storage ({id: count}) and can be placed again for free.

signal layout_changed
signal style_changed(kind: String)
signal upgrades_changed
signal storage_changed

const DATA_PATH := "res://data/furniture/furniture.json"
const STYLE_KINDS := ["wallpaper", "floor", "curtains"]

var categories: Array = []
var items := {}       ## id -> item Dictionary
var styles := {}      ## kind -> Array of style Dictionaries
var upgrades := {}    ## id -> upgrade Dictionary
var _item_order: Array[String] = []
var _upgrade_order: Array[String] = []

var placed: Array[Dictionary] = []  ## {uid, id, pos: Vector2, flip: bool}
var storage := {}                   ## item id -> count
var chosen_styles := {}             ## kind -> style id
var owned_styles := {}              ## "kind:id" -> true
var owned_upgrades := {}            ## upgrade id -> true
var _next_uid := 1
var _announced := {}                ## item ids already announced as newly unlocked


func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not data is Dictionary:
		push_error("DecorState: could not read %s" % DATA_PATH)
		return
	categories = data.get("categories", [])
	for item in data.get("items", []):
		items[item.id] = item
		_item_order.append(item.id)
	styles = data.get("styles", {})
	for upgrade in data.get("upgrades", []):
		upgrades[upgrade.id] = upgrade
		_upgrade_order.append(upgrade.id)
	reset()


func reset() -> void:
	placed.clear()
	storage.clear()
	owned_upgrades.clear()
	owned_styles.clear()
	chosen_styles.clear()
	_announced.clear()
	_next_uid = 1
	for kind in STYLE_KINDS:
		var first: Dictionary = styles.get(kind, [{}])[0]
		chosen_styles[kind] = first.get("id", "")
		owned_styles["%s:%s" % [kind, first.get("id", "")]] = true
	layout_changed.emit()
	for kind in STYLE_KINDS:
		style_changed.emit(kind)
	upgrades_changed.emit()


# --- Catalogue -------------------------------------------------------------

func get_item(id: String) -> Dictionary:
	return items.get(id, {})


func get_items_in(category: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in _item_order:
		if items[id].get("category", "") == category:
			list.append(items[id])
	return list


func get_upgrade_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in _upgrade_order:
		list.append(upgrades[id])
	return list


# --- Furniture -------------------------------------------------------------

func get_stored(id: String) -> int:
	return int(storage.get(id, 0))


func get_placed_count(id: String) -> int:
	var count := 0
	for entry in placed:
		if entry.id == id:
			count += 1
	return count


## Some pieces unlock through the story or progress ("requires" in furniture.json).
func is_item_unlocked(item: Dictionary) -> bool:
	var needs: Dictionary = item.get("requires", {})
	if needs.has("flag") and not StoryDB.has_flag(str(needs.flag)):
		return false
	if GameState.day < int(needs.get("day", 0)):
		return false
	if GameState.reputation < float(needs.get("reputation", 0.0)):
		return false
	if needs.has("stage") and SuzeneStory.get_stage() < int(needs.stage):
		return false
	return true


## Names of pieces that unlocked since the last call (for a "new in the shop" note).
func take_new_unlocks() -> Array[String]:
	var names: Array[String] = []
	for id in _item_order:
		var item: Dictionary = items[id]
		if item.has("requires") and not _announced.has(id) and is_item_unlocked(item):
			_announced[id] = true
			names.append(str(item.name))
	return names


## Buys one piece into storage.
func buy_item(id: String) -> bool:
	var item := get_item(id)
	if item.is_empty() or item.get("gift", false) or not is_item_unlocked(item):
		return false
	if not GameState.spend_money(int(item.get("price", 0))):
		return false
	_add_to_storage(id, 1)
	return true


## A gift from a guest goes straight into storage.
func grant_item(id: String) -> void:
	if items.has(id):
		_add_to_storage(id, 1)


## Places a stored piece. Returns its uid (or -1 if none is stored).
func place_from_storage(id: String, pos: Vector2, flip: bool) -> int:
	if get_stored(id) <= 0:
		return -1
	_add_to_storage(id, -1)
	var uid := _next_uid
	_next_uid += 1
	placed.append({"uid": uid, "id": id, "pos": pos, "flip": flip})
	layout_changed.emit()
	return uid


func move_placed(uid: int, pos: Vector2, flip: bool) -> void:
	for entry in placed:
		if entry.uid == uid:
			entry.pos = pos
			entry.flip = flip
	layout_changed.emit()


## Takes a placed piece back into storage.
func store_placed(uid: int) -> void:
	for i in placed.size():
		if placed[i].uid == uid:
			_add_to_storage(placed[i].id, 1)
			placed.remove_at(i)
			layout_changed.emit()
			return


func get_placed(uid: int) -> Dictionary:
	for entry in placed:
		if entry.uid == uid:
			return entry
	return {}


func _add_to_storage(id: String, amount: int) -> void:
	storage[id] = maxi(0, get_stored(id) + amount)
	storage_changed.emit()


## Extra places to sit, from placed chairs and sofas. Same format as CafeLayout.SEATS.
func get_extra_seats() -> Array:
	var seats := []
	for entry in placed:
		var item := get_item(entry.id)
		var offsets: Array = item.get("seats", [])
		for i in offsets.size():
			var offset := Vector2(offsets[i][0], offsets[i][1])
			if entry.flip:
				offset.x = -offset.x
			seats.append({
				"id": "decor_%d_%d" % [entry.uid, i],
				"pos": entry.pos + offset,
				"floor_y": entry.pos.y,
				"layer": "front",
				"decor_uid": entry.uid,
			})
	return seats


# --- Styles ----------------------------------------------------------------

func get_styles(kind: String) -> Array:
	return styles.get(kind, [])


func get_style(kind: String) -> Dictionary:
	for style in get_styles(kind):
		if style.id == chosen_styles.get(kind, ""):
			return style
	return get_styles(kind)[0] if not get_styles(kind).is_empty() else {}


func owns_style(kind: String, id: String) -> bool:
	return owned_styles.has("%s:%s" % [kind, id])


## Buys the style if needed, then applies it. Returns false if unaffordable.
func choose_style(kind: String, id: String) -> bool:
	var style := {}
	for s in get_styles(kind):
		if s.id == id:
			style = s
	if style.is_empty():
		return false
	if not owns_style(kind, id):
		if not GameState.spend_money(int(style.get("price", 0))):
			return false
		owned_styles["%s:%s" % [kind, id]] = true
	chosen_styles[kind] = id
	style_changed.emit(kind)
	return true


# --- Upgrades --------------------------------------------------------------

func has_upgrade(id: String) -> bool:
	return owned_upgrades.has(id)


func buy_upgrade(id: String) -> bool:
	if has_upgrade(id) or not upgrades.has(id):
		return false
	if not GameState.spend_money(int(upgrades[id].get("price", 0))):
		return false
	owned_upgrades[id] = true
	upgrades_changed.emit()
	return true


# --- Charm -----------------------------------------------------------------

## How inviting the café is: placed decorations plus chosen styles.
func get_charm() -> int:
	var charm := 0
	for entry in placed:
		charm += int(get_item(entry.id).get("charm", 0))
	for kind in STYLE_KINDS:
		charm += int(get_style(kind).get("charm", 0))
	return charm


## Multiplier for the time between guests: more charm, more guests (up to 25% more often).
func get_arrival_multiplier() -> float:
	var multiplier := 1.0 - clampf(get_charm() / 40.0, 0.0, 1.0) * 0.25
	if has_upgrade("cafe_sign"):
		multiplier *= 0.85
	return multiplier


# --- Saving ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var layout := []
	for entry in placed:
		layout.append({"uid": entry.uid, "id": entry.id, "pos": [entry.pos.x, entry.pos.y], "flip": entry.flip})
	return {
		"placed": layout,
		"storage": storage.duplicate(),
		"styles": chosen_styles.duplicate(),
		"owned_styles": owned_styles.keys(),
		"upgrades": owned_upgrades.keys(),
		"next_uid": _next_uid,
		"announced": _announced.keys(),
	}


func from_dict(data: Dictionary) -> void:
	reset()
	for entry in data.get("placed", []):
		if entry is Dictionary and items.has(str(entry.get("id", ""))):
			var pos: Array = entry.get("pos", [0, 0])
			placed.append({"uid": int(entry.get("uid", _next_uid)), "id": str(entry.id), "pos": Vector2(float(pos[0]), float(pos[1])), "flip": bool(entry.get("flip", false))})
			_next_uid = maxi(_next_uid, int(entry.get("uid", 0)) + 1)
	var saved_storage = data.get("storage", {})
	if saved_storage is Dictionary:
		for id in saved_storage:
			if items.has(id):
				storage[id] = maxi(0, int(saved_storage[id]))
	for key in data.get("owned_styles", []):
		owned_styles[str(key)] = true
	var saved_styles = data.get("styles", {})
	if saved_styles is Dictionary:
		for kind in saved_styles:
			if owns_style(kind, str(saved_styles[kind])):
				chosen_styles[kind] = str(saved_styles[kind])
	for id in data.get("upgrades", []):
		if upgrades.has(str(id)):
			owned_upgrades[str(id)] = true
	_next_uid = maxi(_next_uid, int(data.get("next_uid", 1)))
	for id in data.get("announced", []):
		_announced[str(id)] = true
	layout_changed.emit()
	for kind in STYLE_KINDS:
		style_changed.emit(kind)
	upgrades_changed.emit()
	storage_changed.emit()
