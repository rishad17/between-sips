extends Node
## CafeEvents (autoload) - special days at the café (Milestone 9).
##
## Events live in data/events/events.json: a Saturday market, a storm that
## drives people inside, the first snow of the year, the café's opening day...
## Each has conditions (day, weekday, weather...) and small effects on the
## day (busier, better tips, more patient guests, featured recipes).
##
## When the café opens, cafe.gd calls start_day(). If the weather turns during
## the day, check_weather() may start a weather event (a storm rolling in).
## Other systems ask for effects with get_effect(); with no event, every effect
## has a neutral default.
##
## Saved: which one-time events already happened, and today's event.

const DATA_PATH := "res://data/events/events.json"

signal event_started(event: Dictionary)

var events: Array = []
var today: Dictionary = {}   ## Today's event ({} = an ordinary day).
var _today_day := -1
var _happened := {}          ## event id -> day it happened.


func _ready() -> void:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_warning("CafeEvents: %s is missing - no special days." % DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	if data is Dictionary:
		events = data.get("events", [])


## Picks today's event (call once when the café opens). Returns it, or {}.
func start_day() -> Dictionary:
	if _today_day == GameState.day:
		return today
	_today_day = GameState.day
	today = {}
	var event := _find_event(false)
	if not event.is_empty():
		_begin(event)
	return today


## The weather changed: a storm or the first snow can still make it a special day.
func check_weather() -> Dictionary:
	if not today.is_empty() or _today_day != GameState.day:
		return {}
	var event := _find_event(true)
	if not event.is_empty():
		_begin(event)
		return event
	return {}


## Makes `id` today's event (tests and DevTools).
func force(id: String) -> Dictionary:
	var event := get_event(id)
	if not event.is_empty():
		_today_day = GameState.day
		_begin(event)
	return event


func is_special_day() -> bool:
	return not today.is_empty() and _today_day == GameState.day


func get_effect(key: String, default_value = null):
	if not is_special_day():
		return default_value
	return today.get("effects", {}).get(key, default_value)


func get_arrival_multiplier() -> float:
	return float(get_effect("arrival", 1.0))


func get_tip_bonus() -> int:
	return int(get_effect("tip_bonus", 0))


func get_patience() -> float:
	return float(get_effect("patience", 1.0))


func get_featured() -> Array:
	return get_effect("featured", [])


func get_featured_bonus() -> int:
	return int(get_effect("featured_bonus", 0))


func has_happened(id: String) -> bool:
	return _happened.has(id)


func get_event(id: String) -> Dictionary:
	for event in events:
		if event.get("id", "") == id:
			return event
	return {}


func _begin(event: Dictionary) -> void:
	today = event
	_happened[event.id] = GameState.day
	event_started.emit(event)


## weather_only: only events that depend on the weather (for mid-day changes).
func _find_event(weather_only: bool) -> Dictionary:
	for event in events:
		if weather_only and not event.has("weather"):
			continue
		if _matches(event):
			return event
	return {}


func _matches(event: Dictionary) -> bool:
	if event.get("once", false) and _happened.has(event.get("id", "")):
		return false
	if event.has("day") and GameState.day != int(event.day):
		return false
	if GameState.day < int(event.get("min_day", 1)):
		return false
	if event.has("weekday") and GameState.get_weekday_name() != event.weekday:
		return false
	if event.has("weather") and GameState.get_weather_key() != event.weather:
		return false
	return true


# --- Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"happened": _happened.duplicate(), "today": today.get("id", ""), "today_day": _today_day}


func from_dict(data: Dictionary) -> void:
	reset()
	var happened: Dictionary = data.get("happened", {})
	for id in happened:
		_happened[id] = int(happened[id])
	_today_day = int(data.get("today_day", -1))
	today = get_event(str(data.get("today", "")))


func reset() -> void:
	today = {}
	_today_day = -1
	_happened.clear()
