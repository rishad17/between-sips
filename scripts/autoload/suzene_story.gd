extends Node
## SuzeneStory (autoload)
##
## Suzanne's own story: the events and memories of her parents, her nightly
## journal, and how she is healing (her "stage", 0..4 = memories faced).
## Content lives in data/suzene/story.json (built by tools/make_suzene_story.py).
##
## The café asks:
##   next_event("day_start")  -> an event to play before opening (or {})
##   next_event("day_end")    -> an event to play after the last guest leaves
##   next_event("click:photo")-> when the family photo is clicked
##   complete_event(event)    -> marks it seen and hands out its rewards
##   write_diary()            -> tonight's journal entry (once per day)
##
## Saved: seen events, diary entries (see to_dict / from_dict).

signal event_completed(event: Dictionary)
signal diary_written(entry: Dictionary)

const DATA_PATH := "res://data/suzene/story.json"
const MAX_STAGE := 4

var events: Array = []
var diary_text := {}
var keepsakes := {}
var stages: Array = []
var morning: Array = []

var _seen := {}            ## event id -> day it happened
var diary: Array = []      ## [{"day", "date", "weather", "text"}], oldest first
var _events_today: Array = []  ## event ids completed today (for the diary)


func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not data is Dictionary:
		push_error("SuzeneStory: could not read %s" % DATA_PATH)
		return
	events = data.get("events", [])
	diary_text = data.get("diary", {})
	keepsakes = data.get("keepsakes", {})
	stages = data.get("stages", [])
	morning = data.get("morning", [])
	GameState.day_started.connect(func(_day: int) -> void: _events_today.clear())


# --- Events ------------------------------------------------------------------

## The first unseen event for this trigger whose requirements are met, or {}.
func next_event(trigger: String) -> Dictionary:
	for event in events:
		if event.get("trigger") == trigger and not has_seen(event.id) and _requirements_met(event.get("requires", {})):
			return event
	return {}


func has_seen(event_id: String) -> bool:
	return _seen.has(event_id)


func get_event(event_id: String) -> Dictionary:
	for event in events:
		if event.id == event_id:
			return event
	return {}


## Marks the event as seen and gives its rewards. Returns a message for the
## player ("" if none), e.g. about a new family recipe.
func complete_event(event: Dictionary) -> String:
	if event.is_empty() or has_seen(event.id):
		return ""
	_seen[event.id] = GameState.day
	_events_today.append(event.id)
	var rewards: Dictionary = event.get("rewards", {})
	StoryDB.set_flag(rewards.get("flag", ""))
	var ingredients: Dictionary = rewards.get("ingredients", {})
	for id in ingredients:
		Inventory.add_stock(id, int(ingredients[id]))
	var message := ""
	if rewards.has("unlock_recipe") and RecipeDB.unlock(rewards.unlock_recipe, true):
		message = "New family recipe: %s. Find it in the Recipe Book (Family)." % RecipeDB.get_display_name(rewards.unlock_recipe)
	event_completed.emit(event)
	return message


## Memories faced so far = Suzanne's stage (0..4).
func get_stage() -> int:
	return mini(get_memories_seen(), MAX_STAGE)


func get_memories_seen() -> int:
	var count := 0
	for event in events:
		if event.get("memory", false) and has_seen(event.id):
			count += 1
	return count


func get_seen_memories() -> Array:
	var seen := []
	for event in events:
		if event.get("memory", false) and has_seen(event.id):
			seen.append(event)
	return seen


func get_stage_text() -> String:
	return str(stages[get_stage()]) if get_stage() < stages.size() else ""


func get_morning_line() -> String:
	var options: Array = morning[get_stage()] if get_stage() < morning.size() else []
	return str(options.pick_random()) if not options.is_empty() else ""


## What Suzanne thinks when a keepsake ("photo" / "book") is clicked again.
func get_keepsake_line(id: String) -> String:
	var lines: Array = keepsakes.get(id, [])
	return str(lines[mini(get_stage(), lines.size() - 1)]) if not lines.is_empty() else ""


func _requirements_met(needs: Dictionary) -> bool:
	if GameState.day < int(needs.get("min_day", 0)):
		return false
	if GameState.total_served < int(needs.get("total_served", 0)):
		return false
	if get_memories_seen() < int(needs.get("memories", 0)):
		return false
	for flag in needs.get("flags", []):
		if not StoryDB.has_flag(flag):
			return false
	if needs.has("min_friends"):
		var friends := 0
		for id in CustomerDB.get_ids():
			if float(CustomerDB.get_relationship(id).friendship) >= 5.0:
				friends += 1
		if friends < int(needs.min_friends):
			return false
	return true


# --- Diary -------------------------------------------------------------------

## Suzanne's journal entry for today, written once (calling again returns it).
func write_diary() -> Dictionary:
	if not diary.is_empty() and int(diary.back().day) == GameState.day:
		return diary.back()
	var parts: Array[String] = []
	var weather_lines: Array = diary_text.get("weather", {}).get(GameState.get_weather_key(), [])
	if not weather_lines.is_empty():
		parts.append(str(weather_lines.pick_random()))

	var guests: Array = GameState.day_log.get("guests", [])
	if guests.is_empty():
		parts.append(_pick("guests_none", {}))
	elif guests.size() == 1:
		parts.append(_pick("guests_one", {"name": guests[0]}))
	else:
		var shown := guests.slice(0, 3)
		parts.append(_pick("guests_many", {"count": guests.size(), "names": ", ".join(PackedStringArray(shown)), "name": guests.pick_random()}))

	# A special day (CafeEvents) gets its own line.
	var special: Dictionary = CafeEvents.today if CafeEvents.is_special_day() else {}
	if not str(special.get("diary", "")).is_empty():
		parts.append(str(special.diary))

	# A line for one story heard today ("Name - "Title"" entries in the day log).
	var stories: Array = GameState.day_log.get("stories", [])
	if not stories.is_empty():
		parts.append(_pick("story", {"name": str(stories.back()).get_slice(" - ", 0)}))

	for event_id in _events_today:
		var line := str(get_event(event_id).get("diary", ""))
		if not line.is_empty():
			parts.append(line)

	var closing: Array = diary_text.get("closing", [])
	if get_stage() < closing.size():
		parts.append(str((closing[get_stage()] as Array).pick_random()))

	var entry := {"day": GameState.day, "date": GameState.get_date_string(), "weather": GameState.get_weather_name(), "text": " ".join(parts)}
	diary.append(entry)
	diary_written.emit(entry)
	return entry


func _pick(key: String, values: Dictionary) -> String:
	var options: Array = diary_text.get(key, [])
	return str(options.pick_random()).format(values) if not options.is_empty() else ""


# --- Save data -----------------------------------------------------------------

func reset() -> void:
	_seen.clear()
	diary.clear()
	_events_today.clear()


func to_dict() -> Dictionary:
	return {"seen": _seen.duplicate(), "diary": diary.duplicate(true), "today": _events_today.duplicate()}


func from_dict(data: Dictionary) -> void:
	reset()
	var seen = data.get("seen", {})
	if seen is Dictionary:
		for id in seen:
			_seen[str(id)] = int(seen[id])
	var entries = data.get("diary", [])
	if entries is Array:
		for entry in entries:
			if entry is Dictionary:
				diary.append(entry)
	var today = data.get("today", [])
	if today is Array:
		_events_today = today.duplicate()
