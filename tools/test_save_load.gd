extends SceneTree
## Quick check that saving and loading round-trips GameState.
## Run: Godot_console.exe --headless --path . -s res://tools/test_save_load.gd

func _initialize() -> void:
	await process_frame
	var game_state = root.get_node("GameState")
	var save_manager = root.get_node("SaveManager")
	# Keep any real save safe while testing.
	var backup := FileAccess.get_file_as_string(save_manager.SAVE_PATH) if FileAccess.file_exists(save_manager.SAVE_PATH) else ""
	game_state.reset_new_game()
	game_state.add_money(40)
	game_state.day = 3
	game_state.minutes = 14 * 60 + 15
	game_state.flags["intro_seen"] = true
	var saved: bool = save_manager.save_game()
	game_state.reset_new_game()
	var loaded: bool = save_manager.load_game()
	var ok: bool = saved and loaded and game_state.money == 165 and game_state.day == 3 \
		and int(game_state.minutes) == 855 and game_state.flags.get("intro_seen", false)
	print("save=%s load=%s money=%d day=%d time=%s intro=%s -> %s" % [saved, loaded, game_state.money,
		game_state.day, game_state.get_time_string(), game_state.flags.get("intro_seen"), "PASS" if ok else "FAIL"])
	save_manager.delete_save()
	if not backup.is_empty():
		var file := FileAccess.open(save_manager.SAVE_PATH, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
	quit(0 if ok else 1)
