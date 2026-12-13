extends SceneTree
## Regenerates res://resources/ui/between_sips_theme.tres from scripts/ui/ui_theme.gd.
## Run from the project folder:
##   Godot_console.exe --headless --path . -s res://tools/build_theme.gd

const UIThemeScript := preload("res://scripts/ui/ui_theme.gd")
const OUTPUT_PATH := "res://resources/ui/between_sips_theme.tres"


func _init() -> void:
	var theme: Theme = UIThemeScript.build_theme()
	var error := ResourceSaver.save(theme, OUTPUT_PATH)
	if error == OK:
		print("Theme saved to ", OUTPUT_PATH)
	else:
		push_error("Could not save theme: %s" % error_string(error))
	quit(0 if error == OK else 1)
