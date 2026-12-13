class_name WatchGame
extends Control
## "Watch the moment" mini-game, used for tea and the oven.
##
##   mode "tea":  a glass teapot darkens minute by minute; lift the leaves when
##                the steeping time is right (each tea has its own time).
##   mode "oven": a pastry turns golden in the oven; take it out at its best.
##
## Press the button (or Space) at the right moment. Early or late is fine too:
## the drink or snack is still served, it just isn't "perfect".

signal finished(perfect: bool, message: String)

var mode := "tea"
var target := 4.0        ## Ideal value (tea: minutes; oven: 0..1 toastiness).
var window := 0.5        ## +/- around the target that counts as perfect.
var max_value := 7.0
var speed := 1.0         ## Units per real second.
var tea_color := Color("8a4a20")
var value := 0.0
var running := false
var _result := ""


func _ready() -> void:
	custom_minimum_size = Vector2(560, 400)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## config: {"mode": "tea"/"oven", "target": float, "window": float, "color": Color}
func start(config: Dictionary) -> void:
	mode = config.get("mode", "tea")
	if mode == "oven":
		target = float(config.get("target", 0.62))
		window = float(config.get("window", 0.09))
		max_value = 1.0
		speed = 0.16
	else:
		target = float(config.get("target", 4.0))
		window = float(config.get("window", 0.5))
		# The Brass Tea Timer upgrade widens the perfect window and chimes.
		if DecorState.has_upgrade("tea_timer"):
			window *= 1.5
		max_value = target + 3.0
		speed = 0.9  # A "minute" passes a little faster than a real second.
	tea_color = config.get("color", tea_color)
	value = 0.0
	_result = ""
	running = true


func get_action_text() -> String:
	return "Lift the leaves  (Space)" if mode == "tea" else "Take it out  (Space)"


func stop() -> void:
	if not running:
		return
	running = false
	var perfect := absf(value - target) <= window
	var message := ""
	if mode == "tea":
		if perfect:
			message = "Steeped just right - %.1f minutes." % value
		elif value < target:
			message = "A little light, but still lovely."
		else:
			message = "A touch strong - still warming."
	else:
		if perfect:
			message = "Golden and flaky - perfect!"
		elif value < target:
			message = "Warm enough - a little pale."
		else:
			message = "A bit toasty at the edges. Still good."
	_result = "perfect" if perfect else ("early" if value < target else "late")
	finished.emit(perfect, message)


## For automated tests: stop right on the target.
func debug_stop_on_target() -> void:
	value = target
	stop()


func _process(delta: float) -> void:
	if running:
		var before := value
		value += delta * speed
		if mode == "tea" and DecorState.has_upgrade("tea_timer") and before < target - window and value >= target - window:
			AudioManager.play_sfx("story_chime", 0.05)
		if value >= max_value:
			value = max_value
			stop()
	queue_redraw()


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var font := UITheme.font("body_bold")
	var vessel_center := Vector2(size.x * 0.3, size.y * 0.48)
	if mode == "tea":
		_draw_teapot(vessel_center)
	else:
		_draw_oven(vessel_center)
	_draw_gauge(Rect2(size.x * 0.58, size.y * 0.12, size.x * 0.34, size.y * 0.72), font)


func _strength() -> float:
	return clampf(value / maxf(target, 0.01), 0.0, 1.6)


func _draw_teapot(c: Vector2) -> void:
	var s := _strength()
	var liquid := Color("f2e6c8").lerp(tea_color, clampf(s, 0.0, 1.0))
	if s > 1.0:
		liquid = liquid.lerp(Color("2a140a"), (s - 1.0) * 0.9)
	# Glass pot.
	DrawKit.ellipse(self, c + Vector2(0, 112), Vector2(130, 18), Color(0, 0, 0, 0.12))
	draw_circle(c, 112, Color(1, 1, 1, 0.35))
	draw_circle(c + Vector2(0, 14), 98, liquid)
	draw_arc(c, 112, 0, TAU, 64, Color(0.6, 0.5, 0.4, 0.8), 3.0, true)
	# Lid, spout and handle.
	DrawKit.rounded_rect(self, Rect2(c + Vector2(-40, -128), Vector2(80, 20)), Color("c9b9a2"), 8)
	draw_circle(c + Vector2(0, -134), 9, Color("b9a58c"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(100, -10), c + Vector2(160, -50), c + Vector2(168, -40), c + Vector2(110, 20)]), Color(1, 1, 1, 0.4))
	draw_arc(c + Vector2(-112, 0), 42, PI * 0.5, PI * 1.5, 24, Color(0.6, 0.5, 0.4, 0.8), 6.0, true)
	# Leaf infuser and rising swirls while steeping.
	DrawKit.rounded_rect(self, Rect2(c + Vector2(-22, -110), Vector2(44, 120)), Color(0.85, 0.82, 0.75, 0.45), 10)
	for i in 3:
		var t := fmod(Time.get_ticks_msec() / 1000.0 * 0.6 + i * 0.33, 1.0)
		draw_circle(c + Vector2(sin(t * 9.0 + i) * 20, 40 - t * 90), 6 - t * 4, Color(tea_color, 0.5 * (1.0 - t)))
	# Steam.
	if running:
		for i in 3:
			var t := fmod(Time.get_ticks_msec() / 1000.0 * 0.5 + i * 0.33, 1.0)
			draw_circle(c + Vector2(150 + sin(t * 6.0) * 8, -60 - t * 70), 7 + t * 5, Color(1, 1, 1, 0.3 * (1.0 - t)))


func _draw_oven(c: Vector2) -> void:
	var t := clampf(value, 0.0, 1.0)
	# Oven box and window.
	DrawKit.rounded_rect(self, Rect2(c + Vector2(-150, -120), Vector2(300, 250)), Color("4a3a32"), 16)
	DrawKit.rounded_rect(self, Rect2(c + Vector2(-124, -88), Vector2(248, 170)), Color(1.0, 0.55, 0.2, 0.25 + 0.35 * t), 10)
	for i in 4:
		draw_circle(c + Vector2(-100 + i * 66, -104), 6, Color("8a7a6e"))
	# Glowing heating element.
	draw_line(c + Vector2(-110, 70), c + Vector2(110, 70), Color(1.0, 0.4 + 0.2 * t, 0.15, 0.6 + 0.4 * t), 5.0)
	# The pastry: pale dough -> golden -> dark.
	var pastry := Color("f1dcae").lerp(Color("d99a45"), clampf(t / 0.62, 0.0, 1.0))
	if t > 0.62:
		pastry = pastry.lerp(Color("6b3a18"), (t - 0.62) / 0.38)
	DrawKit.ellipse(self, c + Vector2(0, 46), Vector2(92, 16), Color(0.25, 0.2, 0.18, 0.6))
	DrawKit.ellipse(self, c + Vector2(0, 20), Vector2(78, 34), pastry)
	DrawKit.ellipse(self, c + Vector2(-12, 8), Vector2(40, 12), pastry.lightened(0.15))
	for i in 3:
		draw_arc(c + Vector2(-34 + i * 34, 20), 20, PI * 1.15, PI * 1.85, 10, pastry.darkened(0.2), 3.0, true)


func _draw_gauge(rect: Rect2, font: Font) -> void:
	# A vertical scale from 0 (bottom) to max_value (top) with the golden zone marked.
	var bar := Rect2(rect.position + Vector2(rect.size.x * 0.5 - 18, 0), Vector2(36, rect.size.y))
	DrawKit.rounded_rect(self, bar, Color(0.35, 0.22, 0.14, 0.15), 14)
	var to_y := func(v: float) -> float: return bar.end.y - bar.size.y * clampf(v / max_value, 0.0, 1.0)
	var zone_top: float = to_y.call(target + window)
	var zone_bottom: float = to_y.call(target - window)
	DrawKit.rounded_rect(self, Rect2(bar.position.x - 6, zone_top, bar.size.x + 12, zone_bottom - zone_top), Color(0.95, 0.75, 0.3, 0.55), 8)
	var fill_y: float = to_y.call(value)
	DrawKit.rounded_rect(self, Rect2(bar.position.x + 6, fill_y, bar.size.x - 12, bar.end.y - fill_y), Color("b0784a"), 10)
	# Needle.
	draw_line(Vector2(bar.position.x - 14, fill_y), Vector2(bar.end.x + 14, fill_y), UITheme.BROWN, 3.0)
	# Labels.
	var label: String = "%.1f min" % value if mode == "tea" else ["Pale", "Warming", "Golden", "Toasty"][clampi(int(value / 0.3), 0, 3)]
	draw_string(font, Vector2(bar.end.x + 22, fill_y + 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.BROWN)
	var zone_text := "%.1f min" % target if mode == "tea" else "golden"
	draw_string(UITheme.font("body"), Vector2(rect.position.x - 6, (zone_top + zone_bottom) * 0.5 + 6), zone_text, HORIZONTAL_ALIGNMENT_RIGHT, bar.position.x - rect.position.x - 4, 17, UITheme.BROWN_SOFT)
