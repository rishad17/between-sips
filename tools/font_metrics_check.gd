extends SceneTree
## Prints line heights of the Windows system fonts and the bundled web fonts.
##   Godot_console.exe --headless --path . -s res://tools/font_metrics_check.gd


func _init() -> void:
	var pairs := [
		["Segoe UI", "Selawik-Regular.ttf"],
		["Georgia", "Gelasio-Variable.ttf"],
		["Gabriola", "CormorantGaramond-Variable.ttf"],
		["Segoe Print", "PatrickHand-Regular.ttf"],
	]
	for pair in pairs:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray([pair[0]])
		var file: FontFile = load("res://assets/fonts/" + pair[1])
		for size in [22, 34, 120]:
			print("%-12s %3d  system asc %6.1f desc %6.1f  |  bundled asc %6.1f desc %6.1f  w(Between) %6.1f vs %6.1f" % [
				pair[0], size, sys.get_ascent(size), sys.get_descent(size),
				file.get_ascent(size), file.get_descent(size),
				sys.get_string_size("Between Sips", 0, -1, size).x, file.get_string_size("Between Sips", 0, -1, size).x])
	for path in ["Gelasio-Variable.ttf", "CormorantGaramond-Variable.ttf"]:
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/" + path)
		var plain_asc := v.get_ascent(34)
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 400}
		print("%s variation 34: asc %.1f desc %.1f (no wght: asc %.1f)" % [path, v.get_ascent(34), v.get_descent(34), plain_asc])
	quit()
