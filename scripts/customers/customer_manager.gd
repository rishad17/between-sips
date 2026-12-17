class_name CustomerManager
extends Node
## Runs the café service: decides when guests arrive, seats them, takes their
## orders (with dialogue), serves prepared orders and collects payment.
##
## Cozy rules: guests never leave angry. Waiting a long time only lowers the tip.

signal order_taken(order: CafeOrder)
signal customer_paid(customer: Customer, amount: int, tip: int)
signal story_started(customer: Customer)
signal all_guests_left  ## After closing time, once the last guest is out the door.
signal customer_arrived(customer: Customer)  ## A guest just walked in (Suzanne greets them).
signal order_served(customer: Customer)      ## An order reached the guest's table.
signal prepare_requested(order: CafeOrder)   ## A waiting guest was clicked before their order was ready.

const CUSTOMER_SCENE := preload("res://scenes/characters/customer.tscn")
## Real seconds between arrivals (random in this range; shorter with better
## reputation). Turned into in-game minutes with GameState.GAME_MINUTES_PER_SECOND,
## so the pace stays the same if the clock speed changes.
const ARRIVAL_GAP := Vector2(26.0, 42.0)
const FIRST_ARRIVAL_DELAY := 4.0  ## Real seconds after opening.
## No new guests after this time (in-game minutes since midnight).
const LAST_ARRIVAL := 22 * 60
const CHANCE_FAVORITE_DRINK := 0.6
const CHANCE_WEATHER_DRINK := 0.5
## On special days, how often a guest picks one of the featured recipes.
const CHANCE_FEATURED := 0.45
const CHANCE_WEATHER_REMARK := 0.5
## How often an item comes with a little request ("extra hot", "a thin one"...).
const CHANCE_REQUEST := 0.45
## Extra real seconds a guest with a story waits at the table for a chat.
const STORY_EXTRA_TIME := 25.0
## Real seconds after serving before a guest with an "auto_start" chapter speaks up.
const AUTO_STORY_DELAY := 2.5
## On their visiting days, guests with "visit_days" are this much more likely to come.
const VISIT_DAY_WEIGHT := 4.0
## Main-story regulars with chapters left come in first (StoryDB.MAIN_STORY_GUESTS),
## so their stories fit into the short main story.
const MAIN_STORY_WEIGHT := 25.0
const CLOSING_LINES := [
	"Oh, is it closing time already? I'll come by tomorrow!",
	"Time flies in here. Good night!",
	"I'll save my order for tomorrow. Sleep well!",
	"Closing up? No worries - see you soon.",
]

var order_board: OrderBoard
var hud  # hud.gd - for the dialogue box and messages
var _back_layer: Node2D
var _front_layer: Node2D
var _customers: Array[Customer] = []
var _seat_owner := {}  ## seat id -> Customer
var _visited_today := {}
var _next_arrival := INF
var _service_open := false
var _sent_home := {}  ## Customers already told it's closing time.


func setup(board: OrderBoard, hud_node, back_layer: Node2D, front_layer: Node2D) -> void:
	order_board = board
	hud = hud_node
	_back_layer = back_layer
	_front_layer = front_layer
	GameState.day_started.connect(_on_day_started)


## Called once the opening narration is over.
func open_service() -> void:
	_service_open = true
	_next_arrival = GameState.minutes + FIRST_ARRIVAL_DELAY * GameState.GAME_MINUTES_PER_SECOND


func _process(_delta: float) -> void:
	if GameState.is_closed:
		_close_up()
		return
	if not _service_open or not GameState.clock_running:
		return
	if GameState.minutes >= _next_arrival:
		if GameState.minutes < LAST_ARRIVAL and spawn_customer() != null:
			_schedule_next_arrival()
		else:
			_next_arrival = GameState.minutes + 5.0  # Café full: check again soon.
	_update_cursor()


## Closing time: guests who haven't been served yet head home with a kind word
## (no penalty), guests enjoying their order finish up a little sooner.
func _close_up() -> void:
	if _customers.is_empty():
		if not _sent_home.has("_done"):
			_sent_home["_done"] = true
			all_guests_left.emit()
		return
	if hud.dialogue.is_open():
		return
	for customer in _customers.duplicate():
		if not is_instance_valid(customer) or _sent_home.has(customer):
			continue
		match customer.state:
			Customer.State.READING_MENU, Customer.State.READY_TO_ORDER, Customer.State.WAITING:
				_sent_home[customer] = true
				if customer.order != null:
					order_board.remove_order(customer.order)
				customer.say(CustomerDB.pick_line(customer.customer_id, CLOSING_LINES), 3.0)
				customer.leave(CafeLayout.DOOR)
			Customer.State.ENJOYING:
				if not customer.chatting:
					_sent_home[customer] = true
					customer.hurry()


## True while the café is closed and guests are still on their way out.
func is_closing() -> bool:
	return GameState.is_closed and not _sent_home.has("_done")


## Brings a guest in. force_id picks who (tests and debugging); otherwise
## someone who hasn't visited today is chosen. A visiting couple ("couple" in
## customers.json) comes in together and takes a free two-person table; the
## couple's lead is returned.
func spawn_customer(force_id: String = "") -> Customer:
	var id := force_id if not force_id.is_empty() else _choose_customer_id()
	if id.is_empty():
		return null
	var couple: Dictionary = CustomerDB.get_profile(id).get("couple", {})
	if not couple.is_empty():
		var lead := id if couple.get("lead", false) else str(couple.get("partner", ""))
		var other := str(couple.get("partner", "")) if lead == id else id
		return _spawn_couple(lead, other)
	var seat := _free_seat()
	if seat.is_empty():
		return null
	var customer := _create_customer(id, seat)
	customer_arrived.emit(customer)
	return customer


func _spawn_couple(lead_id: String, partner_id: String) -> Customer:
	var seats := _free_table_seats()
	if seats.is_empty():
		return null
	var lead := _create_customer(lead_id, seats[0])
	var other := _create_customer(partner_id, seats[1], 0.8)  # A step behind.
	lead.partner = other
	other.partner = lead
	customer_arrived.emit(lead)
	return lead


func _create_customer(id: String, seat: Dictionary, delay: float = 0.0) -> Customer:
	var customer: Customer = CUSTOMER_SCENE.instantiate()
	customer.setup(id, CustomerDB.get_profile(id), seat, _back_layer, _front_layer)
	customer.position = CafeLayout.DOOR
	customer.modulate.a = 0.0
	_front_layer.add_child(customer)
	customer.clicked.connect(_on_customer_clicked)
	customer.finished_enjoying.connect(_on_customer_finished)
	customer.left_cafe.connect(_on_customer_left)
	_customers.append(customer)
	_seat_owner[seat.id] = customer
	_visited_today[id] = true
	if delay <= 0.0:
		AudioManager.play_sfx("doorbell")
		customer.arrive(CafeLayout.DOOR)
	else:
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(customer):
				customer.arrive(CafeLayout.DOOR))
	return customer


## Serves one specific order if it is complete (clicking its HUD ticket).
func serve_order(order: CafeOrder) -> bool:
	if order == null or not order.is_ready() or not is_instance_valid(order.customer):
		return false
	if order.customer.state != Customer.State.WAITING:
		return false
	_serve(order.customer)
	return true


## Serves the first order whose items are all prepared (HUD "Serve" button).
func serve_next_ready() -> bool:
	for order in order_board.get_ready_orders():
		if is_instance_valid(order.customer) and order.customer.state == Customer.State.WAITING:
			_serve(order.customer)
			return true
	return false


## Gap multiplier per GameState.Weather (lower = guests arrive more often).
const WEATHER_ARRIVAL := {0: 0.85, 1: 1.0, 2: 1.1, 3: 1.3, 4: 1.2}


func _schedule_next_arrival() -> void:
	# Better reputation brings guests a little more often.
	var speed_up := 1.0 - clampf(GameState.reputation / 5.0, 0.0, 1.0) * 0.35
	# Charm (decorations) and the café sign bring guests more often too.
	speed_up *= DecorState.get_arrival_multiplier()
	# Weather: sunny days are busier; storms and snow keep people at home.
	speed_up *= WEATHER_ARRIVAL.get(GameState.weather, 1.0)
	# Special days: a market brings crowds, a slow Sunday fewer guests.
	speed_up *= CafeEvents.get_arrival_multiplier()
	_next_arrival = GameState.minutes + randf_range(ARRIVAL_GAP.x, ARRIVAL_GAP.y) * speed_up * GameState.GAME_MINUTES_PER_SECOND


func get_customers() -> Array[Customer]:
	return _customers


# --- Interaction -----------------------------------------------------------

func _on_customer_clicked(customer: Customer) -> void:
	if hud.dialogue.is_open():
		return
	match customer.state:
		Customer.State.READY_TO_ORDER:
			if not GameState.is_closed:
				_take_order(customer)
		Customer.State.WAITING:
			if customer.order.is_ready():
				_serve(customer)
			else:
				# Not ready yet: go straight to the Brew station for this guest's order.
				prepare_requested.emit(customer.order)
		Customer.State.ENJOYING:
			# A guest with a chat bubble tells the next part of their story;
			# anyone else shares a little small talk.
			if customer.chatting:
				return
			if customer.has_story:
				_tell_story(customer)
			else:
				# Guests without story chapters (the couples) have their own small talk.
				var line := _random_line(customer.profile, "small_talk", "")
				customer.say(line if not line.is_empty() else StoryDB.get_small_talk(customer.customer_id), 3.5)


func _take_order(customer: Customer) -> void:
	customer.start_ordering()
	var items := _choose_items(customer.profile)
	if items.is_empty():
		# Nothing on the shelves: the guest is kind about it and comes back another day.
		hud.dialogue.play(customer.profile.get("name", customer.display_name), [
			"Oh - it looks like the shelves are a little bare tonight.",
			"No worries at all. I'll come back another time!",
		], customer.profile, "thoughtful")
		await hud.dialogue.finished
		if is_instance_valid(customer):
			hud.show_toast("Restock ingredients from the Inventory shelf so guests can order.", 3.5)
			customer.leave(CafeLayout.DOOR)
		return
	var requests := _choose_requests(items)
	var entries := []
	for line in _order_dialogue(customer, items, requests):
		entries.append({"speaker": customer.profile.get("name", customer.display_name), "text": line, "profile": customer.profile, "expression": "happy"})
	# Suzanne answers, so taking an order feels like a small conversation.
	entries.append(_suzene_order_reply(customer, items, requests))
	hud.dialogue.play_entries(entries)
	await hud.dialogue.finished
	if not is_instance_valid(customer):
		return
	if GameState.is_closed:
		customer.state = Customer.State.READY_TO_ORDER  # _close_up() sends them home kindly.
		return
	var order := order_board.create_order(customer, customer.display_name, items, requests)
	customer.start_waiting(order)
	order_taken.emit(order)
	hud.show_toast("New order: %s for %s" % [order.describe(), customer.display_name])


func _serve(customer: Customer) -> void:
	var order := customer.order
	order_board.remove_order(order)
	var drink := ""
	var has_food := false
	for recipe_id in order.get_recipe_ids():
		var recipe := RecipeDB.get_recipe(recipe_id)
		if recipe.get("category") == "drink" and drink.is_empty():
			drink = recipe_id
		elif recipe.get("category") == "food":
			has_food = true
	var drink_color := Color(RecipeDB.get_recipe(drink).get("visual", {}).get("top", "#a8754c")) if not drink.is_empty() else Color.WHITE
	var missed := order.missed_count()
	customer.receive_order(drink_color, not drink.is_empty(), has_food, missed)
	if missed > 0:
		customer.say(_random_line(customer.profile, "served_missed", "Oh... it's not quite right. That's okay."))
		hud.show_toast("%s seems a little disappointed." % customer.display_name, 3.0)
	else:
		customer.say(_random_line(customer.profile, "served", "Thank you!"))
	AudioManager.play_sfx("cup_place")
	order_served.emit(customer)
	if not StoryDB.get_available_chapter(customer.customer_id).is_empty():
		customer.has_story = true
		customer.extend_stay(STORY_EXTRA_TIME)
		AudioManager.play_sfx("chat_pop", 0.05)
		if StoryDB.get_available_chapter(customer.customer_id).get("auto_start", false):
			# Some guests start the conversation themselves, right after being served.
			_start_story_soon(customer)
		else:
			hud.show_toast("%s seems to have something on their mind. Click them to chat." % customer.display_name, 3.5)


## The guest starts talking after a short pause (once nothing else is open).
func _start_story_soon(customer: Customer) -> void:
	await get_tree().create_timer(AUTO_STORY_DELAY).timeout
	while is_instance_valid(customer) and customer.state == Customer.State.ENJOYING and customer.has_story and not customer.chatting:
		if not hud.dialogue.is_open():
			_tell_story(customer)
			return
		await get_tree().create_timer(0.5).timeout


## Plays the guest's next story chapter in the dialogue box.
func _tell_story(customer: Customer) -> void:
	var chapter := StoryDB.get_available_chapter(customer.customer_id)
	if chapter.is_empty():
		customer.has_story = false
		return
	customer.chatting = true
	story_started.emit(customer)
	var message: String = await StoryRunner.run(chapter, customer.customer_id, customer.profile, hud.dialogue)
	if not is_instance_valid(customer):
		return
	customer.chatting = false
	customer.has_story = false
	customer.extend_stay(4.0)
	AudioManager.play_sfx("story_chime")
	GameState.log_story("%s - \"%s\"" % [customer.display_name, chapter.get("title", "")])
	hud.show_toast("Journal updated: %s - \"%s\"" % [customer.display_name, chapter.get("title", "")], 3.0)
	if not message.is_empty():
		await get_tree().create_timer(3.2).timeout
		hud.show_toast(message, 4.5)


func _on_customer_finished(customer: Customer) -> void:
	var order := customer.order
	var amount := order.total_price()
	var tip := _calculate_tip(customer)
	GameState.record_sale(amount + tip)
	GameState.record_tip(tip)
	GameState.log_guest(customer.display_name)
	GameState.record_customer_served()
	GameState.change_reputation(0.03 + 0.03 * customer.get_mood())
	CustomerDB.record_visit(customer.customer_id, GameState.day, order.get_recipe_ids(), customer.get_mood())
	customer.show_floating_text("+$%d" % (amount + tip))
	customer.say(_random_line(customer.profile, "thanks", "Thank you, see you again!"), 3.5)
	AudioManager.play_sfx("coins")
	customer_paid.emit(customer, amount, tip)
	# Couples leave together: the first one done waits at the table.
	var partner := customer.partner
	if partner != null and is_instance_valid(partner) and partner.state < Customer.State.PAYING:
		customer.waiting_for_partner = true
		return
	customer.leave(CafeLayout.DOOR)
	_release_partner(customer)


## The partner of a guest who is leaving stops waiting and goes too.
func _release_partner(customer: Customer) -> void:
	var partner := customer.partner
	if partner != null and is_instance_valid(partner) and partner.waiting_for_partner:
		partner.waiting_for_partner = false
		partner.leave(CafeLayout.DOOR)


func _on_customer_left(customer: Customer) -> void:
	_release_partner(customer)
	_customers.erase(customer)
	for seat_id in _seat_owner.keys():
		if _seat_owner[seat_id] == customer:
			_seat_owner.erase(seat_id)


func _on_day_started(_day: int) -> void:
	_visited_today.clear()
	_sent_home.clear()
	if _service_open:
		_next_arrival = GameState.minutes + FIRST_ARRIVAL_DELAY * GameState.GAME_MINUTES_PER_SECOND


# --- Choices ---------------------------------------------------------------

func _choose_customer_id() -> String:
	var candidates: Array[String] = []
	var weights: Array[float] = []
	var table_free := not _free_table_seats().is_empty()
	for id in CustomerDB.get_ids():
		if _visited_today.has(id):
			continue
		# Couples are picked once (through their lead) and need a whole free table.
		var couple: Dictionary = CustomerDB.get_profile(id).get("couple", {})
		if not couple.is_empty():
			if not couple.get("lead", false) or not table_free or _visited_today.has(str(couple.get("partner", ""))):
				continue
		# Newer faces start coming once the café has been open a while ("first_day": 5).
		if GameState.day < int(CustomerDB.get_profile(id).get("first_day", 1)):
			continue
		# Some guests only come on certain days ("visit_days": ["Sun"]).
		var days: Array = CustomerDB.get_profile(id).get("visit_days", [])
		if not days.is_empty() and not GameState.get_weekday_name() in days:
			continue
		candidates.append(id)
		# Regulars come back a little more often.
		var weight := 1.0 + minf(float(CustomerDB.get_relationship(id).visits), 5.0) * 0.15
		if not days.is_empty():
			weight *= VISIT_DAY_WEIGHT
		if StoryDB.has_main_story_left(id):
			weight *= MAIN_STORY_WEIGHT
		weights.append(weight)
	if candidates.is_empty():
		return ""
	var total := 0.0
	for w in weights:
		total += w
	var roll := randf() * total
	for i in candidates.size():
		roll -= weights[i]
		if roll <= 0.0:
			return candidates[i]
	return candidates.back()


## The café's built-in seats plus chairs and sofas placed while decorating.
func get_all_seats() -> Array:
	return CafeLayout.get_seats() + DecorState.get_extra_seats()


func is_seat_taken(seat_id: String) -> bool:
	return _seat_owner.has(seat_id)


## Both seats of a two-person table where nobody sits yet ([] if none).
func _free_table_seats() -> Array:
	var tables := {}
	for seat in CafeLayout.get_seats():
		if not tables.has(seat.table):
			tables[seat.table] = []
		tables[seat.table].append(seat)
	var free: Array = []
	for table_id in tables:
		var pair: Array = tables[table_id]
		if pair.size() == 2 and not _seat_owner.has(pair[0].id) and not _seat_owner.has(pair[1].id):
			free.append(pair)
	return free.pick_random() if not free.is_empty() else []


func _free_seat() -> Dictionary:
	var free: Array = []
	for seat in get_all_seats():
		if not _seat_owner.has(seat.id):
			free.append(seat)
	return free.pick_random() if not free.is_empty() else {}


## Picks a drink (favourite, weather-appropriate or random) and maybe some food.
## Only items the shelves can still make are chosen: ingredients already
## promised to other open orders are counted as used.
func _choose_items(profile: Dictionary) -> Array[String]:
	var reserved := Inventory.sum_ingredients(_pending_recipe_ids())
	var available := func(id) -> bool: return RecipeDB.is_unlocked(id) and Inventory.can_make(id, reserved)
	var drinks: Array = RecipeDB.get_menu("drink").map(func(r: Dictionary) -> String: return r.id).filter(available)
	var foods: Array = RecipeDB.get_menu("food").map(func(r: Dictionary) -> String: return r.id).filter(available)
	var items: Array[String] = []

	var drink := ""
	var favorites: Array = CustomerDB.get_favorite_drinks(str(profile.get("id", ""))).filter(func(id) -> bool: return id in drinks)
	var weather_key := GameState.get_weather_key()
	var weather_drinks := drinks.filter(func(id: String) -> bool: return RecipeDB.is_weather_favorite(id, weather_key))
	# "favorite_chance" in a profile overrides the usual chance (Walter always has his tea).
	var featured: Array = CafeEvents.get_featured().filter(func(id) -> bool: return id in drinks)
	if not favorites.is_empty() and randf() < float(profile.get("favorite_chance", CHANCE_FAVORITE_DRINK)):
		drink = favorites.pick_random()
	elif not featured.is_empty() and randf() < CHANCE_FEATURED:
		# A special day's featured drinks (cocoa on the first snow...).
		drink = featured.pick_random()
	elif not weather_drinks.is_empty() and randf() < CHANCE_WEATHER_DRINK:
		drink = weather_drinks.pick_random()
	elif not drinks.is_empty():
		drink = drinks.pick_random()
	if not drink.is_empty():
		items.append(drink)
		# The drink's ingredients are now promised too.
		reserved = Inventory.sum_ingredients(_pending_recipe_ids() + [drink])
		foods = foods.filter(func(id: String) -> bool: return Inventory.can_make(id, reserved))

	var featured_foods: Array = CafeEvents.get_featured().filter(func(id) -> bool: return id in foods)
	var food_chance := float(profile.get("food_chance", 0.4)) + (0.2 if not featured_foods.is_empty() else 0.0)
	var wants_food := randf() < food_chance
	if not foods.is_empty() and (wants_food or items.is_empty()):
		var food_favorites: Array = profile.get("favorite_foods", []).filter(func(id) -> bool: return id in foods)
		if not food_favorites.is_empty() and randf() < 0.7:
			items.append(food_favorites.pick_random())
		elif not featured_foods.is_empty() and randf() < CHANCE_FEATURED:
			items.append(featured_foods.pick_random())
		else:
			items.append(foods.pick_random())
	return items


## One request id (or "") per item. Each item may come with a small wish,
## so the same drink isn't always brewed the same way.
func _choose_requests(items: Array[String]) -> Array[String]:
	var requests: Array[String] = []
	for id in items:
		var options := RecipeDB.get_requests_for(id)
		requests.append(options.pick_random() if not options.is_empty() and randf() < CHANCE_REQUEST else "")
	return requests


## "a latte, extra hot and a croissant"
func _describe_for_speech(items: Array[String], requests: Array[String]) -> String:
	var names: Array[String] = []
	for i in items.size():
		names.append(RecipeDB.get_order_text(items[i], requests[i] if i < requests.size() else ""))
	return " and ".join(names)


## Recipe ids of every item that has been ordered but not prepared yet.
func _pending_recipe_ids() -> Array:
	var ids := []
	for entry in order_board.get_pending_items():
		ids.append(entry.order.items[entry.index].recipe_id)
	return ids


func _order_dialogue(customer: Customer, items: Array[String], requests: Array[String] = []) -> Array:
	var profile := customer.profile
	var lines := []
	var first := CustomerDB.is_first_visit(customer.customer_id)
	lines.append(_random_line(profile, "first_visit" if first else "return_visit", "Hello!"))
	var weather_lines: Dictionary = profile.get("lines", {}).get("weather", {})
	var weather_key := GameState.get_weather_key()
	if weather_lines.has(weather_key) and randf() < CHANCE_WEATHER_REMARK:
		var remark := str(weather_lines[weather_key])
		# Only one remark per weather, so not again if it was said yesterday.
		if not CustomerDB.said_recently(customer.customer_id, remark):
			CustomerDB.remember_line(customer.customer_id, remark)
			lines.append(remark)
	var order_text := _describe_for_speech(items, requests)
	var line := _random_line(profile, "order", "Could I have {order}, please?").format({"order": order_text, "Order": order_text.substr(0, 1).to_upper() + order_text.substr(1)})
	lines.append(line[0].to_upper() + line.substr(1))
	return lines


## Suzanne's answer after a guest orders. Regulars who order a favourite
## get "your usual?", which shows she remembers them.
func _suzene_order_reply(customer: Customer, items: Array[String], requests: Array[String] = []) -> Dictionary:
	var values := {"name": customer.display_name, "order": _describe_for_speech(items, requests)}
	var favorites: Array = CustomerDB.get_favorite_drinks(customer.customer_id)
	var usual := int(CustomerDB.get_relationship(customer.customer_id).visits) >= 2 and not items.is_empty() and items[0] in favorites
	var text := Protagonist.line("take_order_usual" if usual else "take_order", values)
	if text.is_empty():
		text = "Coming right up."
	return {"speaker": Protagonist.get_display_name(), "text": text, "profile": Protagonist.get_profile(), "expression": "gentle_smile"}


func _calculate_tip(customer: Customer) -> int:
	var tip := 0
	if customer.get_mood() >= 0.95:
		tip += 1
	tip += mini(customer.order.perfect_count(), 2)
	# Special days: generous market crowds, a featured treat on a stormy day.
	tip += CafeEvents.get_tip_bonus()
	for id in customer.order.get_recipe_ids():
		if id in CafeEvents.get_featured():
			tip += CafeEvents.get_featured_bonus()
			break
	var favorites: Array = CustomerDB.get_favorite_drinks(customer.customer_id) + customer.profile.get("favorite_foods", [])
	for id in customer.order.get_recipe_ids():
		if id in favorites:
			tip += 1
			break
	# A charming café earns the occasional extra coin.
	if randf() < clampf(DecorState.get_charm() / 60.0, 0.0, 0.5):
		tip += 1
	if DecorState.has_upgrade("tip_jar") and customer.get_mood() >= 0.8 and randf() < 0.6:
		tip += 1
	return tip


## A line from the guest's profile ("order", "thanks"...), chosen so they
## don't say what they said yesterday (CustomerDB remembers).
func _random_line(profile: Dictionary, key: String, fallback: String) -> String:
	var options: Array = profile.get("lines", {}).get(key, [])
	return CustomerDB.pick_line(str(profile.get("id", "")), options, fallback)


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _update_cursor() -> void:
	var pointing := false
	for customer in _customers:
		if customer.hovered:
			pointing = true
			break
	for node in get_tree().get_nodes_in_group("hoverable"):  # Keepsakes in the café.
		if node.hovered and node.is_visible_in_tree():
			pointing = true
	var shape := Input.CURSOR_POINTING_HAND if pointing else Input.CURSOR_ARROW
	if Input.get_current_cursor_shape() != shape:
		Input.set_default_cursor_shape(shape)
