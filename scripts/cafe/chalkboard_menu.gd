extends Node2D
## The live text on the café chalkboard: unlocked recipes with prices and
## today's weather special. Redraws only when the menu, weather or day changes.
## Sits on top of the Interior layer (which draws the board itself).
## Every line is fitted inside the board: long names are written smaller
## (down to MIN_FONT_SIZE) and, only if still too long, shortened with "...".

const CHALK := Color("efe9dc")
const PRICE := Color("f3d9a4")
const SPECIAL := Color("f2b8b0")
const LEFT := 150.0
const TOP := 248.0
const BOTTOM := 492.0
## Right edge for chalk text (the board's dark area ends at x 432).
const RIGHT := 420.0
const MIN_FONT_SIZE := 12
## The chalk heart after today's special: its width and the space before it.
const HEART_WIDTH := 20.0
const HEART_GAP := 8.0


func _ready() -> void:
	RecipeDB.recipe_unlocked.connect(func(_id: String) -> void: queue_redraw())
	GameState.weather_changed.connect(func(_w: int) -> void: queue_redraw())
	GameState.day_started.connect(func(_d: int) -> void: queue_redraw())


func _draw() -> void:
	var font := UITheme.font("chalk")
	var menu := RecipeDB.get_menu()
	if menu.size() <= 8:
		# One column with prices.
		var spacing := minf(44.0, (BOTTOM - TOP) / maxf(1.0, menu.size() - 1))
		var y := TOP
		for recipe in menu:
			var price := "$%d" % int(recipe.price)
			var price_width := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
			draw_string(font, Vector2(RIGHT - price_width, y), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, PRICE)
			# The name gets the space up to the price.
			_item(font, Vector2(LEFT, y), recipe.get("short_name", recipe.name), 25, RIGHT - price_width - 12.0)
			y += spacing
	else:
		# Two columns (drinks | food), names only.
		var columns := [RecipeDB.get_menu("drink"), RecipeDB.get_menu("food")]
		var column_width := (RIGHT - LEFT + 8.0) * 0.5
		for c in 2:
			var items: Array = columns[c]
			var spacing := minf(34.0, (BOTTOM - TOP) / maxf(1.0, items.size() - 1))
			var y := TOP
			var x := LEFT + c * column_width
			for recipe in items:
				_item(font, Vector2(x, y), recipe.get("short_name", recipe.name), 18, x + column_width - 8.0)
				y += spacing

	var special := RecipeDB.get_special(GameState.get_weather_key(), GameState.day)
	var text := "today's special: %s" % RecipeDB.get_display_name(special).to_lower() if not special.is_empty() else "fresh pastries every day"
	# Leave room for the little heart that follows the text.
	var fitted := fit_text(font, text, 17, RIGHT - LEFT - HEART_GAP - HEART_WIDTH)
	var baseline := Vector2(LEFT, 530)
	draw_string(font, baseline, fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.size, SPECIAL)
	var text_width := font.get_string_size(fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.size).x
	var heart_center := baseline + Vector2(text_width + HEART_GAP + HEART_WIDTH * 0.5, -fitted.size * 0.38)
	_chalk_heart(heart_center, HEART_WIDTH / 32.0)


## A small chalk heart outline; at scale 1 it is about 32 px wide.
func _chalk_heart(center: Vector2, scale: float) -> void:
	var points := PackedVector2Array()
	for i in 49:
		var t := i / 48.0 * TAU
		points.append(center + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * scale)
	draw_polyline(points, SPECIAL, 1.6, true)


## One menu line: a chalk dot and the name, fitted to end before `right`.
func _item(font: Font, pos: Vector2, text: String, font_size: int, right: float) -> void:
	draw_circle(pos + Vector2(2, -font_size * 0.32), 3, Color(CHALK, 0.85))
	var fitted := fit_text(font, text, font_size, right - pos.x - 16.0)
	draw_string(font, pos + Vector2(16, 0), fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.size, CHALK)


## The largest font size (from font_size down to MIN_FONT_SIZE) at which
## `text` fits in max_width; if even the smallest is too wide, the text is
## shortened with "...". Returns {"text", "size"}.
static func fit_text(font: Font, text: String, font_size: int, max_width: float) -> Dictionary:
	var size := font_size
	while size > MIN_FONT_SIZE and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
		size -= 1
	var shown := text
	while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
		shown = shown.left(shown.length() - 2).strip_edges() + "…"
	return {"text": shown, "size": size}
