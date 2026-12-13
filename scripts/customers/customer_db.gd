extends Node
## CustomerDB (autoload)
##
## Customer profiles (from data/customers/customers.json) plus what the café
## remembers about each person: visits, friendship and visit history.
## The remembered part is saved with the game.

const DATA_PATH := "res://data/customers/customers.json"
const MAX_HISTORY := 12

var profiles := {}  ## id -> profile Dictionary (read-only data)
## id -> {"visits": int, "last_visit_day": int, "friendship": float, "history": Array}
var relationships := {}
## Which lines each guest has said, and on which day: id -> {line: day}.
## Lets guests vary what they say (see pick_line).
var said := {}
var _ids: Array[String] = []


func _ready() -> void:
	load_data()


func load_data() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not data is Dictionary:
		push_error("CustomerDB: could not read %s" % DATA_PATH)
		return
	profiles.clear()
	_ids.clear()
	for profile in data.get("customers", []):
		profiles[profile.id] = profile
		_ids.append(profile.id)


func get_ids() -> Array[String]:
	return _ids


func get_profile(id: String) -> Dictionary:
	return profiles.get(id, {})


## A guest's favourite drinks. Their taste can change through their story:
## "favorites_after": {"chapters": 3, "drinks": ["hot_chocolate"]} replaces the
## list once that many of their chapters are done (Theo finds his own drink).
func get_favorite_drinks(id: String) -> Array:
	var profile := get_profile(id)
	var after: Dictionary = profile.get("favorites_after", {})
	if not after.is_empty() and StoryDB.get_completed_count(id) >= int(after.get("chapters", 99)):
		return after.get("drinks", [])
	return profile.get("favorite_drinks", [])


func get_relationship(id: String) -> Dictionary:
	if not relationships.has(id):
		relationships[id] = {"visits": 0, "last_visit_day": 0, "friendship": 0.0, "history": []}
	return relationships[id]


## How close the guest and Suzanne are, in words (friendship 0..10).
const BONDS := [[0.0, "New face"], [1.5, "Acquaintance"], [3.0, "Regular"], [5.0, "Friend"], [7.5, "Close friend"]]


func get_bond_name(id: String) -> String:
	var friendship := float(get_relationship(id).friendship)
	var name: String = BONDS[0][1]
	for bond in BONDS:
		if friendship >= bond[0]:
			name = bond[1]
	return name


func is_first_visit(id: String) -> bool:
	return int(get_relationship(id).visits) == 0


## Called when a customer pays and leaves. `happiness` is 0..1.
func record_visit(id: String, day: int, items: Array, happiness: float) -> void:
	var relationship := get_relationship(id)
	relationship.visits = int(relationship.visits) + 1
	relationship.last_visit_day = day
	relationship.friendship = clampf(float(relationship.friendship) + 0.25 + 0.15 * happiness, 0.0, 10.0)
	var history: Array = relationship.history
	history.push_front({"day": day, "items": items, "happiness": snappedf(happiness, 0.01)})
	if history.size() > MAX_HISTORY:
		history.resize(MAX_HISTORY)


# --- Varied dialogue ---------------------------------------------------------

## Picks one of `options` for guest `id` so they don't repeat themselves:
## never a line said today or yesterday if another one is free, lines never
## said before come first, otherwise the one said longest ago. The choice is
## remembered (and saved). Works for any speaker id, e.g. "suzanne".
func pick_line(id: String, options: Array, fallback: String = "") -> String:
	var index := pick_index(id, options.map(func(o) -> String: return str(o)))
	return str(options[index]) if index >= 0 else fallback


## Same as pick_line, but returns the index into `texts` (-1 if empty).
func pick_index(id: String, texts: Array) -> int:
	if texts.is_empty():
		return -1
	var memory: Dictionary = said.get(id, {})
	var best: Array[int] = []
	var best_day := INF
	for i in texts.size():
		var day := float(memory.get(texts[i], -1000))
		if day < best_day - 0.5:
			best_day = day
			best = [i]
		elif absf(day - best_day) < 0.5:
			best.append(i)
	var index: int = best.pick_random()
	remember_line(id, str(texts[index]))
	return index


## True if guest `id` said this line today or yesterday.
func said_recently(id: String, text: String) -> bool:
	return int(said.get(id, {}).get(text, -1000)) >= GameState.day - 1


func remember_line(id: String, text: String) -> void:
	if not said.has(id):
		said[id] = {}
	said[id][text] = GameState.day


func reset() -> void:
	relationships.clear()
	said.clear()


func to_dict() -> Dictionary:
	return {"relationships": relationships.duplicate(true), "said": said.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	relationships.clear()
	said.clear()
	var saved_lines = data.get("said", {})
	if saved_lines is Dictionary:
		for id in saved_lines:
			if saved_lines[id] is Dictionary:
				said[str(id)] = (saved_lines[id] as Dictionary).duplicate()
	var saved = data.get("relationships", {})
	if saved is Dictionary:
		for id in saved:
			if saved[id] is Dictionary:
				var relationship := get_relationship(id)
				relationship.merge(saved[id], true)
