extends PlaceholderLayer
## The town seen through the café windows: sky, buildings, street lamp, wet street.
## Colours are driven by CafeEnvironment (time of day + weather).
##
## Painted replacement: a 1060x670 PNG of the view, with Art Offset = (830, 90).
## (When using painted art, tint changes come from this node's `modulate`.)

const HORIZON_Y := 652.0
const LAMP_X := 1470.0

var sky_top := Color("252a5c")
var sky_bottom := Color("7a5a86")
var cloud_color := Color(0.5, 0.48, 0.62, 0.35)
var far_city := Color("3a3d66")
var near_city := Color("1d1f3b")
var street_color := Color("15172b")
var haze_color := Color("6a6f92")
## 0 = full daylight (few lights), 1 = night (windows and street lamp glowing).
var lights_on := 1.0
## Mist toward the horizon (stronger in rain).
var haze := 0.4
## Big anime-style cumulus clouds: 1 on a clear day, 0 at night or when grey.
var cumulus := 0.0

## Cumulus clouds: [centre, width, height]. Puffs are placed from a fixed seed.
const CUMULUS := [
	[Vector2(1160, 440), 250.0, 84.0],
	[Vector2(1460, 400), 330.0, 116.0],
	[Vector2(1290, 330), 150.0, 46.0],
]


## Called by CafeEnvironment with a dictionary of the properties above.
func set_atmosphere(values: Dictionary) -> void:
	for key in values:
		if key in self:
			set(key, values[key])
	queue_redraw()


func _draw_placeholder() -> void:
	var view := CafeLayout.WINDOW_RECT
	var rng := RandomNumberGenerator.new()

	# Sky and soft cloud bands.
	DrawKit.vgrad_rect(self, Rect2(view.position, Vector2(view.size.x, HORIZON_Y - view.position.y)), sky_top, sky_bottom)
	rng.seed = 4242
	for i in 10:
		var center := Vector2(rng.randf_range(view.position.x, view.end.x), rng.randf_range(120, 300))
		DrawKit.ellipse(self, center, Vector2(rng.randf_range(140, 280), rng.randf_range(20, 46)), cloud_color)
	if cumulus > 0.01:
		_draw_cumulus(rng)

	_draw_far_skyline(rng, view)
	_draw_trees(rng)
	_draw_near_buildings(rng)
	_draw_street(view)
	_draw_street_lamp()

	# Rain mist rising toward the horizon.
	var mist := Color(haze_color, 0.0)
	DrawKit.vgrad_rect(self, Rect2(view.position.x, 330, view.size.x, HORIZON_Y - 330), mist, Color(haze_color, haze * 0.75))
	DrawKit.vgrad_rect(self, Rect2(view.position.x, HORIZON_Y, view.size.x, 50), Color(haze_color, haze * 0.75), mist)



## Anime-style cumulus: round puffs with a bright cel-shaded top, a soft
## lavender underside and a flat base. Blended into the sky by `cumulus`.
func _draw_cumulus(rng: RandomNumberGenerator) -> void:
	var view := CafeLayout.WINDOW_RECT
	for cloud in CUMULUS:
		var center: Vector2 = cloud[0]
		var width: float = cloud[1]
		var height: float = cloud[2]
		var t := clampf((center.y - view.position.y) / (HORIZON_Y - view.position.y), 0.0, 1.0)
		var sky := sky_top.lerp(sky_bottom, t)
		var shade := sky.lerp(Color("c9cbe6"), 0.55).lerp(sky, 1.0 - cumulus)
		var lit := Color("fffaf2").lerp(sky_bottom, 0.18).lerp(sky, 1.0 - cumulus)
		var rim := Color(1, 1, 1).lerp(sky, 1.0 - cumulus)
		rng.seed = int(center.x)
		var puffs: Array = []
		for i in 9:
			var x := rng.randf_range(-0.42, 0.42) * width
			var r := rng.randf_range(0.32, 0.55) * height * (1.0 - absf(x) / width)
			puffs.append([center + Vector2(x, -r * 0.5 - rng.randf_range(0, height * 0.35)), r])
		# Underside and flat base in the shade colour.
		for p in puffs:
			draw_circle(p[0], p[1], shade)
		DrawKit.ellipse(self, center + Vector2(0, -4), Vector2(width * 0.5, height * 0.16), shade, 32)
		# Sunlit tops: the same puffs, a bit smaller and raised (a hard cel edge).
		for p in puffs:
			draw_circle(p[0] + Vector2(-4, -7), p[1] * 0.82, lit)
		# Bright rims on the highest puffs.
		for p in puffs:
			draw_arc(p[0] + Vector2(-4, -7), p[1] * 0.82 - 2.0, PI * 1.1, PI * 1.6, 10, Color(rim, 0.7), 3.0, true)


func _draw_far_skyline(rng: RandomNumberGenerator, view: Rect2) -> void:
	rng.seed = 7
	var x := view.position.x - 10.0
	while x < view.end.x:
		var width := rng.randf_range(55, 125)
		var height := rng.randf_range(120, 310)
		var rect := Rect2(x, HORIZON_Y - height, width, height)
		draw_rect(rect, far_city)
		var roof := rng.randf()
		if roof < 0.3:
			draw_colored_polygon(PackedVector2Array([
				rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.get_center().x, rect.position.y - width * 0.35),
			]), far_city)
		elif roof < 0.5:
			draw_line(Vector2(x + width * 0.7, rect.position.y), Vector2(x + width * 0.7, rect.position.y - 26), far_city, 2.0)
		_draw_windows(rng, rect.grow_individual(-8, -10, -8, -30), Vector2(6, 9), Vector2(14, 20), far_city, 0.9)
		x += width + rng.randf_range(2, 12)


func _draw_trees(rng: RandomNumberGenerator) -> void:
	rng.seed = 99
	# Leafy green by day (anime streets are full of colour), dark at night.
	var tree_color := far_city.darkened(0.35).lerp(Color("5c8f52"), 0.6 * (1.0 - lights_on))
	for i in 7:
		var x := rng.randf_range(1050, 1620)
		var size := rng.randf_range(34, 58)
		draw_rect(Rect2(x - 3, HORIZON_Y - size, 6, size), tree_color)
		DrawKit.ellipse(self, Vector2(x, HORIZON_Y - size - 10), Vector2(size * 0.8, size * 0.75), tree_color)
		DrawKit.ellipse(self, Vector2(x - size * 0.4, HORIZON_Y - size + 4), Vector2(size * 0.55, size * 0.5), tree_color)


func _draw_near_buildings(rng: RandomNumberGenerator) -> void:
	rng.seed = 2024
	# Left: a tall townhouse with an awning; right: an apartment block with balconies.
	var left := Rect2(820, 180, 215, HORIZON_Y - 180)
	var right := Rect2(1655, 120, 245, HORIZON_Y - 120)
	for rect in [left, right]:
		draw_rect(rect, near_city)
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 10), near_city.lightened(0.08))
		_draw_windows(rng, rect.grow_individual(-24, -36, -20, -110), Vector2(26, 38), Vector2(56, 78), near_city, 1.0)

	# Awning and glowing shop window at street level on the left.
	var shop := Rect2(848, 560, 150, 82)
	draw_rect(shop, Color("ffcf86").lerp(near_city, 0.55 - lights_on * 0.4))
	draw_colored_polygon(PackedVector2Array([
		Vector2(836, 548), Vector2(1012, 548), Vector2(1000, 520), Vector2(848, 520),
	]), Color("7a3e4a").lerp(near_city, 0.35))
	for i in 6:
		draw_rect(Rect2(848 + i * 26, 520, 13, 28), Color(1, 1, 1, 0.08))
	# Balcony rails on the right.
	for i in 3:
		var y := 260.0 + i * 78.0
		draw_rect(Rect2(1660, y + 34, 120, 4), near_city.lightened(0.18))
		for j in 8:
			draw_line(Vector2(1665 + j * 15, y + 36), Vector2(1665 + j * 15, y + 56), near_city.lightened(0.15), 1.5)


func _draw_windows(rng: RandomNumberGenerator, area: Rect2, window_size: Vector2, spacing: Vector2,
		wall: Color, glow_scale: float) -> void:
	var lit_chance := lerpf(0.1, 0.55, lights_on)
	var lit_color := Color("ffcf7a").lerp(Color("ffe6b3"), 0.3)
	var y := area.position.y
	while y + window_size.y <= area.end.y:
		var x := area.position.x
		while x + window_size.x <= area.end.x:
			var roll := rng.randf()  # Always consume one value so the layout never shifts.
			var rect := Rect2(x, y, window_size.x, window_size.y)
			if roll < lit_chance:
				var warm := lit_color if roll > lit_chance * 0.15 else Color("a9c9ff")
				var strength := lerpf(0.35, 1.0, lights_on)
				draw_rect(rect.grow(2.0 * glow_scale), Color(warm, 0.12 * strength))
				draw_rect(rect, Color(warm.lerp(wall, 1.0 - strength), 1.0))
			else:
				draw_rect(rect, wall.lightened(0.07))
			x += spacing.x
		y += spacing.y


func _draw_street(view: Rect2) -> void:
	var street := Rect2(view.position.x, HORIZON_Y, view.size.x, view.end.y - HORIZON_Y)
	DrawKit.vgrad_rect(self, street, street_color.lightened(0.12), street_color)
	draw_rect(Rect2(view.position.x, HORIZON_Y, view.size.x, 16), near_city.lightened(0.12))
	# A parked car with tail lights.
	DrawKit.rounded_rect(self, Rect2(1100, 680, 190, 40), near_city.lightened(0.05), 14)
	DrawKit.rounded_rect(self, Rect2(1140, 660, 110, 30), near_city.lightened(0.05), 14)
	draw_rect(Rect2(1150, 666, 40, 18), sky_bottom.darkened(0.4))
	draw_rect(Rect2(1198, 666, 42, 18), sky_bottom.darkened(0.4))
	var tail := Color("ff6a5a")
	draw_circle(Vector2(1286, 694), 14, Color(tail, 0.18 * (0.4 + lights_on * 0.6)))
	draw_rect(Rect2(1282, 690, 8, 7), tail)
	# Wet-street reflections.
	DrawKit.vgrad_rect(self, Rect2(1278, 722, 16, 38), Color(tail, 0.3), Color(tail, 0.0))
	var lamp_reflection := Color("ffd28a", 0.45 * lights_on)
	DrawKit.vgrad_rect(self, Rect2(LAMP_X - 14, 670, 28, 90), lamp_reflection, Color(lamp_reflection, 0.0))
	DrawKit.vgrad_rect(self, Rect2(860, 668, 130, 70), Color("ffcf86", 0.18 * lights_on), Color(1, 1, 1, 0))


func _draw_street_lamp() -> void:
	var pole := Color("101224")
	draw_rect(Rect2(LAMP_X - 3, 390, 6, HORIZON_Y - 380), pole)
	draw_rect(Rect2(LAMP_X - 9, HORIZON_Y - 8, 18, 10), pole)
	draw_colored_polygon(PackedVector2Array([
		Vector2(LAMP_X - 14, 366), Vector2(LAMP_X + 14, 366), Vector2(LAMP_X + 9, 392), Vector2(LAMP_X - 9, 392),
	]), pole)
	draw_rect(Rect2(LAMP_X - 17, 360, 34, 7), pole)
	var light := Color("ffd896")
	var on := lights_on
	draw_circle(Vector2(LAMP_X, 382), 120, Color(light, 0.05 * on))
	draw_circle(Vector2(LAMP_X, 382), 60, Color(light, 0.12 * on))
	draw_circle(Vector2(LAMP_X, 382), 22, Color(light, 0.3 * on))
	draw_rect(Rect2(LAMP_X - 8, 369, 16, 21), light.lerp(pole, 1.0 - (0.25 + on * 0.75)))
	# Light cone falling on the pavement.
	draw_polygon(PackedVector2Array([
		Vector2(LAMP_X - 8, 392), Vector2(LAMP_X + 8, 392), Vector2(LAMP_X + 95, HORIZON_Y + 14), Vector2(LAMP_X - 95, HORIZON_Y + 14),
	]), PackedColorArray([Color(light, 0.16 * on), Color(light, 0.16 * on), Color(light, 0.0), Color(light, 0.0)]))
