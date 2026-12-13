extends Node2D
## A soft curl of steam rising from a cup or machine. Place the node at the
## top of the cup. Very cheap: two short lines redrawn each frame.

@export var height := 46.0
@export var sway := 6.0
@export var strength := 0.28
@export var speed := 1.0

var _time := 0.0


func _ready() -> void:
	_time = randf() * 10.0  # Desynchronise neighbouring wisps.


func _process(delta: float) -> void:
	_time += delta * speed
	queue_redraw()


func _draw() -> void:
	for strand in 2:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var phase := _time * 1.6 + strand * 2.2
		for i in 9:
			var t := i / 8.0
			var x := sin(phase + t * 5.0) * sway * t + (strand * 2 - 1) * 4.0
			points.append(Vector2(x, -t * height))
			# Fade in from the cup, then out at the top, and "breathe" over time.
			var alpha := sin(t * PI) * strength * (0.6 + 0.4 * sin(_time * 0.9 + strand))
			colors.append(Color(1, 1, 1, alpha))
		draw_polyline_colors(points, colors, 3.0, true)
