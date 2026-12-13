extends PlaceholderLayer
## Foreground depth layer (placeholder art): a large leafy plant in the
## bottom-right corner, plus a soft vignette that frames the whole scene.

const LEAF_DARK := Color("1f3320")
const LEAF := Color("2d4a2b")


func _ready() -> void:
	# Vignette: a small radial gradient stretched over the screen.
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0.01, 0.0, 0.08), Color(0.03, 0.01, 0.0, 0.55)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 0.5)
	texture.width = 192
	texture.height = 108
	var vignette := Sprite2D.new()
	vignette.name = "Vignette"
	vignette.texture = texture
	vignette.centered = false
	vignette.scale = Vector2(10, 10)
	add_child(vignette)


func _draw_placeholder() -> void:
	var root := Vector2(1880, 1100)
	var leaves := [
		[-1.95, 250.0, 120.0], [-2.35, 230.0, 110.0], [-1.6, 210.0, 100.0],
		[-2.75, 190.0, 95.0], [-1.25, 170.0, 80.0], [-2.1, 160.0, 80.0],
	]
	for i in leaves.size():
		var data: Array = leaves[i]
		var tone := LEAF_DARK if i % 2 == 0 else LEAF
		DrawKit.leaf(self, root, data[0], data[1], data[2], tone)
		# Monstera-style splits: thin dark slits across the leaf.
		var dir := Vector2.RIGHT.rotated(data[0])
		for s in 3:
			var p: Vector2 = root + dir * data[1] * (0.45 + s * 0.15)
			draw_line(p, p + dir.orthogonal() * data[2] * 0.3, Color("142214"), 3.0, true)
			draw_line(p, p - dir.orthogonal() * data[2] * 0.3, Color("142214"), 3.0, true)
	# Rim light from the room.
	draw_arc(root + Vector2(-60, -150), 120, PI * 1.05, PI * 1.35, 12, Color(1.0, 0.7, 0.4, 0.12), 3.0, true)
