class_name TimingMeter
extends Control
## A gentle timing mini-game: a needle sweeps back and forth, and stopping it
## inside the golden zone gives a "perfect" result. Missing is fine too: the
## step still succeeds, it just isn't perfect.

signal stopped(perfect: bool)

const SPEED := 0.85        ## Sweeps per second.
const ZONE_WIDTH := 0.18

var running := false
var _value := 0.0
var _direction := 1.0
var _speed := SPEED
var _zone_start := 0.4
var _result := -1  ## -1 none, 0 good, 1 perfect


## The golden zone lands somewhere between zone_from and zone_to (a guest's
## "extra hot" milk moves it later), and each pour sweeps at a slightly
## different speed, so no two brews feel quite the same.
func start(zone_from: float = 0.3, zone_to: float = 0.7) -> void:
	_zone_start = randf_range(zone_from, maxf(zone_from, zone_to - ZONE_WIDTH))
	_speed = SPEED * randf_range(0.85, 1.2)
	_value = 0.0
	_direction = 1.0
	_result = -1
	running = true


func stop() -> bool:
	if not running:
		return false
	running = false
	var perfect := _value >= _zone_start and _value <= _zone_start + ZONE_WIDTH
	_result = 1 if perfect else 0
	stopped.emit(perfect)
	return perfect


func _process(delta: float) -> void:
	if not running:
		queue_redraw()
		return
	_value += _direction * _speed * delta
	if _value >= 1.0 or _value <= 0.0:
		_value = clampf(_value, 0.0, 1.0)
		_direction = -_direction
	queue_redraw()


func _draw() -> void:
	var track := Rect2(0, size.y * 0.5 - 12, size.x, 24)
	DrawKit.rounded_rect(self, track, UITheme.PAPER_DARK, 12)
	var zone := Rect2(track.position.x + track.size.x * _zone_start, track.position.y, track.size.x * ZONE_WIDTH, track.size.y)
	DrawKit.rounded_rect(self, zone, Color("e8c47a"), 10)
	DrawKit.rounded_rect(self, zone.grow_individual(-zone.size.x * 0.3, -4, -zone.size.x * 0.3, -4), Color("f4d996"), 8)
	var x := track.position.x + track.size.x * _value
	var needle_color := UITheme.BROWN
	if _result == 1:
		needle_color = Color("6f9a55")
	elif _result == 0:
		needle_color = Color("c9756a")
	draw_line(Vector2(x, track.position.y - 10), Vector2(x, track.end.y + 10), needle_color, 4.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 9, track.position.y - 16), Vector2(x + 9, track.position.y - 16), Vector2(x, track.position.y - 4)]), needle_color)
