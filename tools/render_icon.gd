extends SceneTree
## Renders icon.svg to icon_256.png (for the Windows .ico and app stores).
##   Godot_console.exe --headless --path . -s res://tools/render_icon.gd


func _init() -> void:
	var image := Image.new()
	var err := image.load_svg_from_string(FileAccess.get_file_as_string("res://icon.svg"), 1.0)
	if err != OK:
		push_error("Could not read icon.svg")
	else:
		image.save_png("res://build/icon_256.png")
		var big := Image.new()
		big.load_svg_from_string(FileAccess.get_file_as_string("res://icon.svg"), 2.0)
		big.save_png("res://build/icon_512.png")
		print("rendered ", image.get_size(), " and ", big.get_size())
	quit()
