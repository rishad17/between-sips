extends Node
## SaveManager (autoload)
##
## Saves the game as JSON files in user://saves/:
##   autosave.json        - slot 0, written automatically (new day, every 2 in-game
##                          hours, leaving the café, closing the window)
##   slot_1..3.json       - manual slots, written from the pause menu
## On Windows, user:// is %APPDATA%\Godot\app_userdata\Between Sips\
##
## Sections: "game" (GameState), "customers" (CustomerDB memories),
## "recipes" (unlocks), "inventory" (ingredient stock), "stories" (chapters,
## choices and journal notes), "decor" (furniture layout, styles, upgrades),
## "suzene" (her story and diary) and "events" (special days).
##
## "Continue" on the title screen loads whichever slot was saved most recently.

signal game_saved(slot: int)
signal game_loaded(slot: int)

const SAVE_DIR := "user://saves/"
const AUTOSAVE_SLOT := 0
const MANUAL_SLOTS := 3
## The autosave file (kept as SAVE_PATH so tools and tests can find it).
const SAVE_PATH := "user://saves/autosave.json"
## Where the very first versions of the game saved (moved into the autosave slot).
const LEGACY_SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 2

## Set by DevTools for screenshot runs so they never overwrite real saves.
var saving_disabled := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_migrate_legacy_save()


## Resets every system to a fresh café and writes the first autosave.
## Manual save slots are left untouched.
func start_new_game() -> void:
	GameState.reset_new_game()
	CustomerDB.reset()
	RecipeDB.reset()
	Inventory.reset()
	StoryDB.reset()
	DecorState.reset()
	SuzeneStory.reset()
	CafeEvents.reset()
	save_game()


# --- Slots -----------------------------------------------------------------

static func get_slot_path(slot: int) -> String:
	if slot == AUTOSAVE_SLOT:
		return SAVE_PATH
	return SAVE_DIR + "slot_%d.json" % slot


static func get_slot_name(slot: int) -> String:
	return "Autosave" if slot == AUTOSAVE_SLOT else "Slot %d" % slot


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))


## True if any slot holds a save.
func has_save() -> bool:
	return get_latest_slot() >= 0


## The slot saved most recently, or -1 if there are no saves.
func get_latest_slot() -> int:
	var best := -1
	var best_time := -1.0
	for slot in MANUAL_SLOTS + 1:
		if not slot_exists(slot):
			continue
		var saved_unix := float(_read_slot(slot).get("saved_unix", 0.0))
		if saved_unix > best_time:
			best_time = saved_unix
			best = slot
	return best


## A short description of a slot for menus:
## {exists, day, money, served, saved_at, stories}.
func get_slot_info(slot: int) -> Dictionary:
	var data := _read_slot(slot)
	var game: Dictionary = _section(data, "game")
	if game.is_empty():
		return {"exists": false}
	return {
		"exists": true,
		"day": int(game.get("day", 1)),
		"money": int(game.get("money", 0)),
		"served": int(game.get("total_served", 0)),
		"saved_at": str(data.get("saved_at", "")).replace("T", "  "),
		"stories": _count_stories(_section(data, "stories")),
	}


## A short description for the Continue button, e.g. "Day 3 · $240 · Autosave".
func get_save_summary() -> String:
	var slot := get_latest_slot()
	if slot < 0:
		return ""
	var info := get_slot_info(slot)
	return "Day %d  ·  $%d  ·  %s" % [info.get("day", 1), info.get("money", 0), get_slot_name(slot)]


# --- Save / load -----------------------------------------------------------

## Writes the autosave slot.
func save_game() -> bool:
	return save_to_slot(AUTOSAVE_SLOT)


func save_to_slot(slot: int) -> bool:
	if saving_disabled:
		return true
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"saved_unix": Time.get_unix_time_from_system(),
		"game": GameState.to_dict(),
		"customers": CustomerDB.to_dict(),
		"recipes": RecipeDB.to_dict(),
		"inventory": Inventory.to_dict(),
		"stories": StoryDB.to_dict(),
		"decor": DecorState.to_dict(),
		"suzene": SuzeneStory.to_dict(),
		"events": CafeEvents.to_dict(),
	}
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := get_slot_path(slot)
	# Write to a temporary file first, then swap it in, so a crash mid-write
	# can never corrupt the existing save.
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	var dir := DirAccess.open(SAVE_DIR)
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	var error := dir.rename(temp_path.get_file(), path.get_file())
	if error != OK:
		push_error("Save failed while replacing file: %s" % error_string(error))
		return false
	game_saved.emit(slot)
	return true


## Loads the most recent save.
func load_game() -> bool:
	var slot := get_latest_slot()
	return slot >= 0 and load_slot(slot)


func load_slot(slot: int) -> bool:
	var data := _read_slot(slot)
	if data.is_empty():
		return false
	GameState.from_dict(_section(data, "game"))
	CustomerDB.from_dict(_section(data, "customers"))
	RecipeDB.from_dict(_section(data, "recipes"))
	Inventory.from_dict(_section(data, "inventory"))
	StoryDB.from_dict(_section(data, "stories"))
	DecorState.from_dict(_section(data, "decor"))
	SuzeneStory.from_dict(_section(data, "suzene"))
	CafeEvents.from_dict(_section(data, "events"))
	game_loaded.emit(slot)
	return true


## Deletes the autosave (used by tests). Pass a slot to delete another one.
func delete_save(slot: int = AUTOSAVE_SLOT) -> void:
	if slot_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(get_slot_path(slot)))


# --- Internals -------------------------------------------------------------

## A save section as a Dictionary, or {} if it is missing (older saves).
func _section(data: Dictionary, key: String) -> Dictionary:
	var value = data.get(key, {})
	return value if value is Dictionary else {}


func _count_stories(stories: Dictionary) -> int:
	var total := 0
	var progress = stories.get("progress", {})
	if progress is Dictionary:
		for entry in progress.values():
			if entry is Dictionary:
				total += int(entry.get("completed", 0))
	return total


func _read_slot(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("Save file %s is unreadable and was ignored." % path)
		return {}
	return parsed


## Moves user://savegame.json (saves from before save slots) into the autosave slot.
func _migrate_legacy_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH) or slot_exists(AUTOSAVE_SLOT):
		return
	var error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(LEGACY_SAVE_PATH),
		ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		push_warning("Could not move the old save into the autosave slot: %s" % error_string(error))
