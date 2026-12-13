extends Node
## GameState (autoload)
##
## The current café run: money, reputation, calendar, clock and weather.
## Scenes read values from here and listen to the signals to stay in sync.
## Everything that must be saved goes through to_dict() / from_dict().

signal money_changed(new_amount: int)
signal reputation_changed(new_value: float)
signal time_changed(minute_of_day: int)  ## Emitted once per in-game minute.
signal period_changed(period: int)
signal weather_changed(weather: int)
signal day_started(day: int)
signal stats_changed  ## Served / earned counters changed.
signal day_ended(day: int)  ## 11:00 PM: the café closes; the clock stops until the next day starts.

enum Period { MORNING, AFTERNOON, EVENING, NIGHT }
enum Weather { SUNNY, CLOUDY, RAINY, HEAVY_RAIN, SNOWY }

const OPENING_MINUTES := 8 * 60   ## 8:00 AM
const CLOSING_MINUTES := 23 * 60  ## 11:00 PM - the day rolls over here.
## The very first day is an evening "soft opening" so the player meets the café at its coziest.
const FIRST_DAY_START_MINUTES := 17 * 60 + 30
## Real seconds -> in-game minutes. 3.0 means a full 15-hour day (8 AM - 11 PM)
## lasts 5 real minutes; the first evening (from 5:30 PM) about 2 minutes.
const GAME_MINUTES_PER_SECOND := 3.0
## The main story takes this many days (about 30 minutes): its ending plays on
## the night of the last one. The café stays open afterwards.
const STORY_DAYS := 5
## On the last story day, clouds roll in and it starts raining at this time
## (the ending happens on a rainy night).
const FINAL_RAIN_MINUTES := 17 * 60
const STARTING_MONEY := 125
const STARTING_REPUTATION := 1.0

const WEEKDAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTH_LENGTHS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const START_MONTH := 3         ## April (0-based index)
const START_DAY_OF_MONTH := 21 ## Day 1 of the game is Monday, April 21.

const WEATHER_NAMES := ["Sunny", "Cloudy", "Rainy", "Heavy Rain", "Snowy"]
const PERIOD_NAMES := ["Morning", "Afternoon", "Evening", "Night"]
const SEASON_NAMES := ["Spring", "Summer", "Autumn", "Winter"]
## Relative chance of each weather when a new day starts, per season.
## Order: Sunny, Cloudy, Rainy, Heavy Rain, Snowy. Snow only falls in winter.
const SEASON_WEATHER_WEIGHTS := [
	[30, 25, 30, 15, 0],   # Spring (Mar-May)
	[50, 20, 20, 10, 0],   # Summer (Jun-Aug)
	[20, 30, 35, 15, 0],   # Autumn (Sep-Nov)
	[15, 30, 10, 5, 40],   # Winter (Dec-Feb)
]
## Chance that the weather turns once during a day (at a random time).
const WEATHER_CHANGE_CHANCE := 0.55

var money: int = STARTING_MONEY
var reputation: float = STARTING_REPUTATION
var day: int = 1
var minutes: float = FIRST_DAY_START_MINUTES  ## Minutes since midnight.
var weather: int = Weather.RAINY
## In-game minute when today's weather will turn (-1 = it stays the same all day).
var weather_change_at := -1
## Today's and lifetime service counters (for goals and the end-of-day summary later).
var served_today := 0
var earned_today := 0
var total_served := 0
var total_earned := 0
## Small persistent story/tutorial flags, e.g. {"intro_seen": true}.
var flags := {}
## The clock only runs while the café scene is active and not paused.
var clock_running := false
## Reasons the clock is held still for now, e.g. "dialogue" while a
## conversation is on screen: time doesn't pass while you read. Kept apart
## from clock_running, so scenes that start and stop the clock can't undo it.
var _clock_holds := {}

## True between closing time and the start of the next day.
var is_closed := false
## Notes for the end-of-day summary: tips, guests served and stories heard today.
var day_log := {}

var _last_minute := -1
var _last_period := -1


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	_clock_holds.clear()
	money = STARTING_MONEY
	reputation = STARTING_REPUTATION
	day = 1
	minutes = FIRST_DAY_START_MINUTES
	weather = Weather.RAINY  # The story begins on a rainy evening.
	weather_change_at = -1
	flags = {}
	served_today = 0
	earned_today = 0
	total_served = 0
	total_earned = 0
	is_closed = false
	_reset_day_log()
	stats_changed.emit()
	_emit_everything()


## Holds (held = true) or releases the clock for one reason ("dialogue"...).
func hold_clock(reason: String, held: bool) -> void:
	if held:
		_clock_holds[reason] = true
	else:
		_clock_holds.erase(reason)


## True while something (like a conversation) holds the clock still.
func is_clock_held() -> bool:
	return not _clock_holds.is_empty()


func _process(delta: float) -> void:
	if not clock_running or is_clock_held():
		return
	minutes += delta * GAME_MINUTES_PER_SECOND
	if minutes >= CLOSING_MINUTES:
		close_day()
	else:
		_check_weather_change()
		_check_time_signals()


## Closing time: stops the clock and tells the café to wrap up the day.
func close_day() -> void:
	if is_closed:
		return
	minutes = CLOSING_MINUTES
	is_closed = true
	clock_running = false
	_check_time_signals()
	day_ended.emit(day)


func start_next_day() -> void:
	is_closed = false
	_reset_day_log()
	day += 1
	minutes = OPENING_MINUTES
	weather = _roll_weather()
	_plan_weather_change()
	if day == STORY_DAYS:
		# The last story day: grey all day, and it starts raining in the evening.
		weather = Weather.CLOUDY
		weather_change_at = FINAL_RAIN_MINUTES
	served_today = 0
	earned_today = 0
	stats_changed.emit()
	day_started.emit(day)
	_emit_everything()


## Moves the clock forward (used by debug keys now, sleeping/closing later).
func advance_time(game_minutes: float) -> void:
	if is_closed:
		return
	minutes += game_minutes
	if minutes >= CLOSING_MINUTES:
		close_day()
	else:
		_check_time_signals()


func set_weather(new_weather: int) -> void:
	weather = new_weather
	weather_changed.emit(weather)


func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)


## Returns false (and spends nothing) if the player cannot afford it.
func spend_money(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	money_changed.emit(money)
	return true


## A customer paid: adds the money and updates the counters.
func record_sale(amount: int) -> void:
	earned_today += amount
	total_earned += amount
	add_money(amount)
	stats_changed.emit()


func record_tip(amount: int) -> void:
	day_log["tips"] = int(day_log.get("tips", 0)) + amount


## Remembers who visited today (for the end-of-day summary).
func log_guest(guest_name: String) -> void:
	var guests: Array = day_log.get("guests", [])
	if not guests.has(guest_name):
		guests.append(guest_name)
	day_log["guests"] = guests


func log_story(text: String) -> void:
	var stories: Array = day_log.get("stories", [])
	stories.append(text)
	day_log["stories"] = stories


func _reset_day_log() -> void:
	day_log = {"tips": 0, "guests": [], "stories": [], "reputation_start": reputation, "money_start": money}


func record_customer_served() -> void:
	served_today += 1
	total_served += 1
	stats_changed.emit()


func change_reputation(amount: float) -> void:
	reputation = clampf(reputation + amount, 0.0, 5.0)
	reputation_changed.emit(reputation)


# --- Queries ---------------------------------------------------------------

func get_hour() -> float:
	return minutes / 60.0


func get_period() -> int:
	var hour := get_hour()
	if hour >= 5.0 and hour < 11.0:
		return Period.MORNING
	if hour >= 11.0 and hour < 16.5:
		return Period.AFTERNOON
	if hour >= 16.5 and hour < 20.0:
		return Period.EVENING
	return Period.NIGHT


func get_period_name() -> String:
	return PERIOD_NAMES[get_period()]


func get_weather_name() -> String:
	return WEATHER_NAMES[weather]


## Lowercase key used in data files: "sunny", "cloudy", "rainy", "heavy_rain", "snowy".
func get_weather_key() -> String:
	return WEATHER_NAMES[weather].to_lower().replace(" ", "_")


func is_raining() -> bool:
	return weather == Weather.RAINY or weather == Weather.HEAVY_RAIN


func get_time_string() -> String:
	var total := int(minutes)
	var hour24 := (total / 60) % 24
	var minute := total % 60
	var suffix := "AM" if hour24 < 12 else "PM"
	var hour12 := hour24 % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d %s" % [hour12, minute, suffix]


## "Mon" .. "Sun" (day 1 is a Monday).
func get_weekday_name() -> String:
	return WEEKDAYS[(day - 1) % 7]


func get_date_string() -> String:
	var weekday: String = WEEKDAYS[(day - 1) % 7]
	var month := START_MONTH
	var day_of_month := START_DAY_OF_MONTH + day - 1
	while day_of_month > MONTH_LENGTHS[month]:
		day_of_month -= MONTH_LENGTHS[month]
		month = (month + 1) % 12
	return "%s, %s %d" % [weekday, MONTHS[month], day_of_month]


# --- Save data -------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"money": money,
		"reputation": reputation,
		"day": day,
		"minutes": minutes,
		"weather": weather,
		"weather_change_at": weather_change_at,
		"flags": flags.duplicate(true),
		"served_today": served_today,
		"earned_today": earned_today,
		"total_served": total_served,
		"total_earned": total_earned,
		"day_log": day_log.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	money = int(data.get("money", STARTING_MONEY))
	reputation = float(data.get("reputation", STARTING_REPUTATION))
	day = maxi(1, int(data.get("day", 1)))
	minutes = clampf(float(data.get("minutes", OPENING_MINUTES)), 0.0, CLOSING_MINUTES - 1.0)
	weather = clampi(int(data.get("weather", Weather.SUNNY)), 0, Weather.size() - 1)
	weather_change_at = int(data.get("weather_change_at", -1))
	var saved_flags = data.get("flags", {})
	flags = saved_flags if saved_flags is Dictionary else {}
	served_today = int(data.get("served_today", 0))
	earned_today = int(data.get("earned_today", 0))
	total_served = int(data.get("total_served", 0))
	total_earned = int(data.get("total_earned", 0))
	is_closed = false
	var saved_log = data.get("day_log", {})
	if saved_log is Dictionary and not saved_log.is_empty():
		day_log = saved_log
	else:
		_reset_day_log()
	stats_changed.emit()
	_emit_everything()


# --- Internals -------------------------------------------------------------

func _check_time_signals() -> void:
	var minute := int(minutes)
	if minute != _last_minute:
		_last_minute = minute
		time_changed.emit(minute)
	var period := get_period()
	if period != _last_period:
		_last_period = period
		period_changed.emit(period)


func _emit_everything() -> void:
	_last_minute = int(minutes)
	_last_period = get_period()
	money_changed.emit(money)
	reputation_changed.emit(reputation)
	time_changed.emit(_last_minute)
	period_changed.emit(_last_period)
	weather_changed.emit(weather)


## 0-based month of the current game day (0 = January).
func get_month() -> int:
	var month := START_MONTH
	var day_of_month := START_DAY_OF_MONTH + day - 1
	while day_of_month > MONTH_LENGTHS[month]:
		day_of_month -= MONTH_LENGTHS[month]
		month = (month + 1) % 12
	return month


## 0 Spring, 1 Summer, 2 Autumn, 3 Winter.
func get_season() -> int:
	return [3, 3, 0, 0, 0, 1, 1, 1, 2, 2, 2, 3][get_month()]


func get_season_name() -> String:
	return SEASON_NAMES[get_season()]


func _roll_weather() -> int:
	var weights: Array = SEASON_WEATHER_WEIGHTS[get_season()]
	var total := 0
	for weight in weights:
		total += weight
	var roll := randi_range(1, total)
	for kind in weights.size():
		roll -= weights[kind]
		if roll <= 0:
			return kind
	return Weather.SUNNY


## Maybe schedule one gentle weather change for today, between 10:00 and 20:00.
func _plan_weather_change() -> void:
	weather_change_at = randi_range(10 * 60, 20 * 60) if randf() < WEATHER_CHANGE_CHANCE else -1


func _check_weather_change() -> void:
	if weather_change_at >= 0 and minutes >= weather_change_at:
		weather_change_at = -1
		set_weather(Weather.RAINY if day == STORY_DAYS else _next_weather(weather))


## Weather drifts to a neighbouring state: sunny <-> cloudy <-> rainy <-> heavy rain,
## and in winter cloudy <-> snowy.
func _next_weather(current: int) -> int:
	var winter := get_season() == 3
	match current:
		Weather.SUNNY:
			return Weather.CLOUDY
		Weather.CLOUDY:
			if winter and randf() < 0.6:
				return Weather.SNOWY
			return [Weather.SUNNY, Weather.RAINY].pick_random()
		Weather.RAINY:
			return [Weather.CLOUDY, Weather.HEAVY_RAIN].pick_random()
		Weather.HEAVY_RAIN:
			return Weather.RAINY
		Weather.SNOWY:
			return Weather.CLOUDY
	return current
