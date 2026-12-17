extends Node
## The main café scene: starts the clock, connects the HUD, brewing station
## and customer service, plays the opening narration and handles autosaving.
##
## Debug keys (debug builds only):
##   F2  advance one hour     F3  next weather     F4  +$25     F5  a guest arrives now

## The opening scene of a new game: Suzanne's first evening in her café.
## "s" = Suzanne speaking (with her portrait and an expression), "n" = narration.
## Her backstory is only hinted at here; it unfolds later in the game.
const INTRO := [
	["n", "The streetlamps flicker awake one by one, each wearing a little halo of rain."],
	["n", "Inside, the lamps glow amber, the kettle murmurs to itself, and the whole room smells of fresh-ground coffee, like a promise someone has kept warm."],
	["s", "Mum always said a café should smell like this before anyone walks in. Like someone has been waiting for you.", "nostalgic"],
	["n", "On the shelf behind the counter sits an old recipe book, its spine soft from years of use. Suzanne hasn't opened it yet."],
	["s", "...Not tonight. Tonight I just need to open the door.", "thoughtful"],
	["n", "Hazel, the café cat, has already claimed the window sill. The chalkboard is written. The cups are warm."],
	["s", "Okay. Sign turned. Let's see who the rain brings in.", "gentle_smile"],
	["n", "When a guest shows a golden [b]![/b] bubble, click them to take their order. Prepare it at the [b]Brew[/b] station, then click the guest again to serve."],
]

@onready var _hud = $HUD                        # hud.gd
@onready var _pause_menu = $PauseMenu           # pause_menu.gd
@onready var _brew_station = $BrewStation       # brew_station.gd
@onready var _order_board: OrderBoard = $OrderBoard
@onready var _customers: CustomerManager = $CustomerManager
@onready var _environment: Node2D = $Environment

var _recipe_book: OverlayPanel = preload("res://scripts/ui/recipe_book.gd").new()
var _inventory_panel: OverlayPanel = preload("res://scripts/ui/inventory_panel.gd").new()
var _journal: OverlayPanel = preload("res://scripts/ui/journal_panel.gd").new()
var _decorate = preload("res://scripts/decor/decorate_mode.gd").new()
var _day_summary: OverlayPanel = preload("res://scripts/ui/day_summary.gd").new()
var _photo_viewer := PhotoViewer.new()  ## The family photo, up close.
var _ending := EndingScreen.new()  ## The end of the main story (night of day 5).

## Autosave every this many in-game minutes (on top of the morning save).
const AUTOSAVE_EVERY_MINUTES := 120
var _last_autosave_slot := -1
var _in_memory := false  ## Suzanne's memory theme is playing.


func _ready() -> void:
	get_tree().paused = false
	GameState.clock_running = true
	_update_music()

	_customers.setup(_order_board, _hud, _environment.get_node("BenchCustomers"), _environment.get_node("FloorCustomers"))
	_brew_station.setup(_order_board)
	_hud.bind_orders(_order_board)
	_hud.action_pressed.connect(_on_hud_action)
	GameState.day_started.connect(_on_day_started)
	add_child(_recipe_book)
	add_child(_inventory_panel)
	add_child(_journal)
	add_child(_decorate)
	add_child(_day_summary)
	add_child(_photo_viewer)
	add_child(_ending)
	_day_summary.closed.connect(_on_day_summary_closed)
	GameState.day_ended.connect(_on_day_ended)
	GameState.time_changed.connect(_on_time_changed)
	GameState.weather_changed.connect(_on_weather_changed)
	_customers.all_guests_left.connect(_on_all_guests_left)
	_customers.customer_paid.connect(_on_customer_paid)
	_customers.customer_arrived.connect(func(c: Customer) -> void: _suzene().greet(c))
	_customers.order_served.connect(func(c: Customer) -> void: _suzene().on_served(c))
	_hud.order_ticket_pressed.connect(_on_order_ticket_pressed)
	_customers.prepare_requested.connect(_on_prepare_requested)
	_last_autosave_slot = int(GameState.minutes) / AUTOSAVE_EVERY_MINUTES
	_decorate.spawner = _environment.get_node("DecorSpawner")
	_decorate.is_seat_taken = _customers.is_seat_taken
	_decorate.closed.connect(_on_decorate_closed)
	Inventory.stock_changed.connect(_on_stock_changed)

	for keepsake in _environment.get_node("Keepsakes").get_children():
		keepsake.clicked.connect(_on_keepsake_clicked)
	_update_keepsakes()
	_environment.get_node("FurnitureBack/Hazel").clicked.connect(_on_hazel_clicked)

	if not GameState.flags.get("intro_seen", false):
		# The clock waits during the opening narration (the first evening is short).
		GameState.clock_running = false
		await get_tree().create_timer(1.0).timeout
		_hud.dialogue.play_entries(_intro_entries())
		GameState.flags["intro_seen"] = true
		await _hud.dialogue.finished
		GameState.clock_running = true
	elif GameState.minutes <= GameState.OPENING_MINUTES + 30:
		# Continuing at the start of a day: any morning scene still waiting plays first.
		await get_tree().create_timer(0.8).timeout
		await _start_of_day()
	_customers.open_service()


func _intro_entries() -> Array:
	var entries := []
	for line in INTRO:
		if line[0] == "s":
			entries.append({"speaker": Protagonist.get_display_name(), "text": line[1], "profile": Protagonist.get_profile(), "expression": line[2]})
		else:
			entries.append({"speaker": "", "text": line[1], "narrator": true})
	return entries


func _suzene() -> Node2D:
	return _environment.get_node("Suzanne")


## Suzanne thanks the guest and smiles when they pay.
func _on_customer_paid(customer: Customer, _amount: int, _tip: int) -> void:
	_suzene().farewell(customer)


## Clicking an order ticket: serve it if it's ready, otherwise start preparing it.
func _on_order_ticket_pressed(order: CafeOrder) -> void:
	if _hud.dialogue.is_open():
		return
	if order.is_ready():
		if not _customers.serve_order(order):
			_hud.show_toast("%s isn't ready to be served just yet." % order.customer_name)
	else:
		_brew_station.open_for_order(order)


## Clicking a waiting guest whose order isn't ready opens Brew on their order.
func _on_prepare_requested(order: CafeOrder) -> void:
	if _decorate.is_open() or _photo_viewer.is_open():
		return
	_brew_station.open_for_order(order)


func _exit_tree() -> void:
	GameState.clock_running = false


func _notification(what: int) -> void:
	# Autosave when the window is closed.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game()
	# In a browser (especially on phones) the tab can be closed or killed with no
	# close request, so autosave whenever the page loses focus or is hidden.
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("web"):
		SaveManager.save_game()


func _on_hud_action(action_id: String) -> void:
	match action_id:
		"brew":
			_brew_station.open()
		"serve":
			if not _customers.serve_next_ready():
				_hud.show_toast("Nothing is ready to serve yet. Prepare orders at the Brew station.")
		"settings":
			_pause_menu.open_settings()
		"recipes":
			_brew_station.close_if_open()
			_recipe_book.open()
		"inventory":
			_brew_station.close_if_open()
			_inventory_panel.open()
		"journal":
			_brew_station.close_if_open()
			_journal.open()
		"decorate":
			_brew_station.close_if_open()
			if _hud.dialogue.is_open():
				_hud.show_toast("Finish the conversation first.")
				return
			_hud.visible = false
			_decorate.open()


func _on_decorate_closed() -> void:
	_hud.visible = true
	_hud.show_toast("The café looks lovely.  Charm: %d" % DecorState.get_charm(), 2.5)
	SaveManager.save_game()


## A gentle heads-up when a menu ingredient runs out.
func _on_stock_changed(ingredient_id: String, amount: int) -> void:
	if amount > 0 or _inventory_panel.is_open():
		return
	for recipe in RecipeDB.get_menu():
		if RecipeDB.get_ingredients(recipe.id).has(ingredient_id):
			_hud.show_toast("We just ran out of %s. Restock it from the Inventory shelf when you have a moment." % RecipeDB.get_ingredient_name(ingredient_id), 4.0)
			return


func _on_time_changed(minute_of_day: int) -> void:
	if minute_of_day % 30 == 0:
		_update_music()
	if minute_of_day == CustomerManager.LAST_ARRIVAL:
		_hud.show_toast("Last orders - no new guests after 10 PM. The café closes at 11.", 3.5)
	var autosave_slot := minute_of_day / AUTOSAVE_EVERY_MINUTES
	if autosave_slot != _last_autosave_slot:
		_last_autosave_slot = autosave_slot
		SaveManager.save_game()


## Music follows the day: a bright morning loop, the lo-fi loop through the
## afternoon, and a slow, soft loop for evenings and rainy or snowy weather.
static func music_for(hour: float, weather: int) -> String:
	if weather in [GameState.Weather.RAINY, GameState.Weather.HEAVY_RAIN, GameState.Weather.SNOWY] or hour >= 18.5:
		return "cafe_evening"
	if hour < 11.0:
		return "cafe_morning"
	return "cafe"


func _update_music(fade_time: float = 4.0) -> void:
	if not _in_memory:
		AudioManager.play_music(music_for(GameState.get_hour(), GameState.weather), fade_time)


func _on_day_ended(_day: int) -> void:
	_brew_station.close_if_open()
	_hud.show_toast("Closing time. Your last guests are finishing up.", 3.5)


## Once the café is empty after closing: Suzanne's evening scenes (if any),
## the ending on the last story night, then the end-of-day summary with her
## journal entry.
func _on_all_guests_left() -> void:
	if _decorate.is_open():
		await _decorate.closed
	await get_tree().create_timer(1.2).timeout
	await _run_suzene_events("day_end")
	if is_story_ending():
		if not await _play_ending():
			return  # Back to the title screen.
	_day_summary.open()


## True on the night the main story ends (and only the first time).
static func is_story_ending() -> bool:
	return GameState.day >= GameState.STORY_DAYS and not StoryDB.has_flag(StoryDB.ENDING_FLAG)


## The ending: epilogue, "The End", credits. Unlocks the other regulars'
## stories. Returns false if the player went back to the title screen.
func _play_ending() -> bool:
	StoryDB.set_flag(StoryDB.ENDING_FLAG)
	_hud.visible = false
	_ending.open()
	var choice: String = await _ending.closed
	SaveManager.save_game()
	if choice == "title":
		SceneManager.change_scene(SceneManager.MAIN_MENU)
		return false
	_hud.visible = true
	_update_music(3.0)
	_hud.queue_toast("The café stays open. The other regulars have stories to share now, too.", 5.0)
	return true


# --- Suzanne's story ------------------------------------------------------------

## Plays every waiting event for this trigger (at most four in a row: on the
## last story night that can be a late memory, the rainy-night talk and the letter).
func _run_suzene_events(trigger: String) -> void:
	for i in 4:
		var event := SuzeneStory.next_event(trigger)
		if event.is_empty():
			return
		while _hud.dialogue.is_open():
			await _hud.dialogue.finished
		await _play_suzene_event(event)


## One scene from Suzanne's story. Memories tint the café sepia and let her
## parents speak (as voices - they have no portraits).
func _play_suzene_event(event: Dictionary) -> void:
	var entries := []
	for line in event.get("lines", []):
		match line[0]:
			"s":
				entries.append({"speaker": Protagonist.get_display_name(), "text": line[1], "profile": Protagonist.get_profile(),
					"expression": line[2] if line.size() > 2 else "gentle_smile"})
			"mum":
				entries.append({"speaker": "Mum", "text": line[1], "voice": true})
			"dad":
				entries.append({"speaker": "Dad", "text": line[1], "voice": true})
			_:
				entries.append({"speaker": "", "text": line[1], "narrator": true})
	var memory: bool = event.get("memory", false)
	if memory:
		_hud.dialogue.set_memory_mode(true)
		AudioManager.play_sfx("story_chime")
		_in_memory = true
		AudioManager.play_music("memory", 2.5)
	_hud.show_toast(("Memory  ·  %s" if memory else "%s") % event.get("title", ""), 2.5)
	_hud.dialogue.play_entries(entries)
	await _hud.dialogue.finished
	if memory:
		_hud.dialogue.set_memory_mode(false)
		_in_memory = false
		_update_music(3.0)
	var message := SuzeneStory.complete_event(event)
	_update_keepsakes()
	if not message.is_empty():
		await get_tree().create_timer(0.6).timeout
		_hud.show_toast(message, 4.5)
		await get_tree().create_timer(4.8).timeout
	_announce_unlocks()


## Furniture unlocked through the story or progress shows up in the shop.
func _announce_unlocks() -> void:
	var names := DecorState.take_new_unlocks()
	if not names.is_empty():
		_hud.queue_toast("New in the Decorate shop: %s" % ", ".join(names), 4.0)


## The family photo and the recipe book: a memory the first time, then a thought.
## The photo is first shown up close; the memory or thought follows when it closes.
func _on_keepsake_clicked(kind: String) -> void:
	if _hud.dialogue.is_open() or _decorate.is_open() or _brew_station.is_open() or _photo_viewer.is_open():
		return
	if kind == "photo":
		_photo_viewer.open()
		if _photo_viewer.is_open():
			await _photo_viewer.closed
	var event := SuzeneStory.next_event("click:" + kind)
	if not event.is_empty():
		_play_suzene_event(event)
		return
	_suzene().say(SuzeneStory.get_keepsake_line(kind), 3.0)
	if kind == "book" and SuzeneStory.has_seen("recipe_book"):
		_recipe_book.open()
		_recipe_book.select_tab("family")


## A special day (data/events/events.json): Suzanne says something and a toast explains it.
func _announce_event(event: Dictionary) -> void:
	_suzene().say(str(event.get("suzene", "")), 4.0)
	_hud.queue_toast("Special day  ·  %s\n%s" % [event.get("title", ""), event.get("text", "")], 5.5)
	AudioManager.play_sfx("story_chime")


func _on_weather_changed(_weather: int) -> void:
	_update_music()
	# A storm rolling in (or the first snow) can turn an ordinary day special.
	if not GameState.is_closed:
		var event := CafeEvents.check_weather()
		if not event.is_empty():
			_announce_event(event)


## Hazel, the café cat: she wakes for a moment and Suzanne says something to her.
func _on_hazel_clicked() -> void:
	if _hud.dialogue.is_open() or _decorate.is_open() or _brew_station.is_open():
		return
	var hazel = _environment.get_node("FurnitureBack/Hazel")
	if hazel.is_awake():
		return
	hazel.wake()
	_suzene().say(Protagonist.line("hazel_rain" if GameState.is_raining() and randf() < 0.5 else "hazel"), 3.5)


func _update_keepsakes() -> void:
	# The photo glows softly until Suzanne has really looked at it.
	_environment.get_node("Keepsakes/FamilyPhoto").glowing = not SuzeneStory.has_seen("photo")


func _on_day_summary_closed() -> void:
	GameState.start_next_day()
	_last_autosave_slot = int(GameState.minutes) / AUTOSAVE_EVERY_MINUTES
	await _start_of_day()


## Morning: Suzanne's scenes for the new day play before the doors open
## (the clock waits), then she shares a small thought.
func _start_of_day() -> void:
	GameState.clock_running = false
	await _run_suzene_events("day_start")
	GameState.clock_running = true
	var special := CafeEvents.start_day()
	if special.is_empty():
		_suzene().say(SuzeneStory.get_morning_line(), 3.5)
	else:
		_announce_event(special)
	_announce_unlocks()


func _on_day_started(day: int) -> void:
	SaveManager.save_game()
	var day_text := "Day %d of %d" % [day, GameState.STORY_DAYS] if day <= GameState.STORY_DAYS and not StoryDB.has_flag(StoryDB.ENDING_FLAG) else "Day %d" % day
	_hud.queue_toast("%s  ·  %s  ·  %s" % [day_text, GameState.get_date_string(), GameState.get_weather_name()], 3.5)


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_F2:
			GameState.advance_time(60.0)
			_hud.show_toast("[Debug] +1 hour: %s (%s)" % [GameState.get_time_string(), GameState.get_period_name()], 1.5)
		KEY_F3:
			GameState.set_weather((GameState.weather + 1) % GameState.Weather.size())
			_hud.show_toast("[Debug] Weather: %s" % GameState.get_weather_name(), 1.5)
		KEY_F4:
			GameState.add_money(25)
			_hud.show_toast("[Debug] +$25", 1.0)
		KEY_F5:
			if _customers.spawn_customer() == null:
				_hud.show_toast("[Debug] No free seat or no guest left to visit today.", 1.5)
