extends SceneTree
## Prints which illustrations exist and which are still placeholders.
## Run: Godot_console.exe --headless --path . -s res://tools/check_art.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var customer_db = root.get_node("CustomerDB")
	var character_art = load("res://scripts/characters/character_art.gd")
	var total := 0
	var done := 0

	print("\n=== CHARACTERS (res://assets/characters/<id>/) ===")
	var ids: Array = ["suzene"] + Array(customer_db.get_ids())
	for id in ids:
		var profile: Dictionary = customer_db.get_profile(id) if id != "suzene" else {}
		var art = character_art.for_character(id, profile.get("art", {}).get("folder", ""))
		var missing: Array[String] = []
		var have: Array[String] = []
		var required := 0
		var required_done := 0
		var painted := 0
		# Files painted by tools/paint_characters.py are TEMPORARY: listed, not counted as art.
		var generated: Array = []
		var list_path: String = art.folder + "generated_art.json"
		if FileAccess.file_exists(list_path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(list_path))
			if parsed is Dictionary:
				generated = parsed.get("files", [])
		for item in art.get_checklist():
			var is_painted: bool = item.exists and item.file in generated
			if item.required:
				required += 1
				if item.exists and not is_painted:
					required_done += 1
				elif is_painted:
					painted += 1
			if item.exists and not is_painted:
				have.append(item.file)
			elif item.required and not is_painted:
				missing.append(item.file)
		total += required
		done += required_done
		print("%-8s %d/%d required  | temporary painted: %d | missing: %s" % [id, required_done, required, painted,
			", ".join(missing) if not missing.is_empty() else "-"])
		if not have.is_empty():
			print("         present: %s" % ", ".join(have))

	print("\n=== CG ILLUSTRATIONS (res://assets/cg/) ===")
	for cg in ["title_suzene"]:
		total += 1
		var exists := ResourceLoader.exists("res://assets/cg/%s.png" % cg)
		if exists:
			done += 1
		print("%-16s %s" % [cg + ".png", "ART " if exists else "----"])

	print("\n=== PROPS (res://assets/props/) ===")
	# Keepsakes and Hazel. hazel_awake.png is optional (she lifts her head when clicked).
	# Props painted by tools/paint_family_photo.py are TEMPORARY (listed in generated_art.json).
	var painted_props: Array = []
	if FileAccess.file_exists("res://assets/props/generated_art.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/props/generated_art.json"))
		if parsed is Dictionary:
			painted_props = parsed.get("files", [])
	for prop in ["family_photo", "recipe_book", "hazel", "hazel_awake"]:
		total += 1
		var exists := ResourceLoader.exists("res://assets/props/%s.png" % prop)
		var painted: bool = exists and (prop + ".png") in painted_props
		if exists and not painted:
			done += 1
		print("%-16s %s" % [prop + ".png", "temporary painted" if painted else ("ART " if exists else "----")])

	print("\n=== ENVIRONMENT LAYERS (res://assets/backgrounds/) ===")
	var environment: Node = load("res://scenes/cafe/cafe_environment.tscn").instantiate()
	root.add_child(environment)
	await process_frame
	for node in environment.find_children("*", "", true, false):
		if node.get("art_texture") == null and not node.has_method("get_conventional_art_path"):
			continue
		total += 1
		var has_art: bool = node.get("art_texture") != null
		if has_art:
			done += 1
		print("%-16s %s  %s" % [node.name, "ART " if has_art else "----", node.get_conventional_art_path()])
	environment.queue_free()

	print("\n=== FURNITURE (\"art\" in data/furniture/furniture.json) ===")
	var decor = root.get_node("DecorState")
	var with_art := 0
	for id in decor.items:
		var path: String = decor.items[id].get("art", "")
		if not path.is_empty() and ResourceLoader.exists(path):
			with_art += 1
	print("%d of %d pieces have painted art" % [with_art, decor.items.size()])
	total += decor.items.size()
	done += with_art

	print("\nOverall: %d of %d illustrations in place (%.0f%%)." % [done, total, 100.0 * done / maxf(1.0, total)])
	print("Everything else is drawn as a labelled placeholder. See CHARACTER_ART_BRIEF.md and ART_ASSETS.md.")
	quit(0)
