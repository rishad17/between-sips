class_name Protagonist
extends RefCounted
## Suzanne, the café owner the player plays as.
##
## Her profile lives in data/characters/suzene.json (name, look colours used by
## placeholders) and her artwork in res://assets/characters/suzene/.
## Use Protagonist.get_profile() wherever a "profile" dictionary is needed,
## e.g. to show her portrait in the dialogue box.

const PROFILE_PATH := "res://data/characters/suzene.json"

static var _profile := {}


static func get_profile() -> Dictionary:
	if _profile.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		_profile = parsed if parsed is Dictionary else {"id": "suzene", "name": "Suzanne"}
	return _profile


static func get_display_name() -> String:
	return str(get_profile().get("short_name", "Suzanne"))


## A line from suzene.json "lines" (e.g. "greet_new"), with {name},
## {order} and {Order} (capitalised) filled in. Returns "" if the key is missing.
static func line(key: String, values: Dictionary = {}) -> String:
	var options: Array = get_profile().get("lines", {}).get(key, [])
	if options.is_empty():
		return ""
	# Suzanne varies her words too (least recently said line first).
	var text: String = CustomerDB.pick_line("suzanne", options)
	var order := str(values.get("order", ""))
	var fill := values.duplicate()
	fill["Order"] = order.substr(0, 1).to_upper() + order.substr(1)
	return text.format(fill)
