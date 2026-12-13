class_name PlaceholderLayer
extends Node2D
## Base class for café art layers.
##
## Each layer draws procedural placeholder art until you give it real artwork:
## select the layer node in the editor and assign a PNG to "Art Texture".
## The PNG should be 1920x1080 with transparency wherever the layers behind
## should show through (see ART_ASSETS.md for the list of layers).
##
## No editor work needed either: a PNG named after the node in snake_case is
## picked up automatically, e.g. node "HangingDecor" ->
## res://assets/backgrounds/hanging_decor.png

@export var art_texture: Texture2D:
	set(value):
		art_texture = value
		queue_redraw()
## Where the art texture's top-left corner is drawn.
@export var art_offset := Vector2.ZERO

const ART_FOLDER := "res://assets/backgrounds/"


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY and art_texture == null:
		var path := get_conventional_art_path()
		if ResourceLoader.exists(path):
			art_texture = load(path)


## res://assets/backgrounds/<node_name_in_snake_case>.png
func get_conventional_art_path() -> String:
	return ART_FOLDER + String(name).to_snake_case() + ".png"


func _draw() -> void:
	if art_texture != null:
		draw_texture(art_texture, art_offset)
	else:
		_draw_placeholder()


## Override in each layer to draw the placeholder art.
func _draw_placeholder() -> void:
	pass
