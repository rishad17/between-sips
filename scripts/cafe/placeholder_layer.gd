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
##
## Phones: the placeholder art is hundreds of small shapes, and in the browser
## every shape is a separate draw call (about 2000 a frame for the café), which
## is what made phones slow. There each layer is drawn once into an off-screen
## image (a "bake") and that image is shown instead: one draw call per layer.
## When a layer redraws (new wallpaper, the sky changing colour) the image is
## refreshed, at most every BAKE_MIN_INTERVAL seconds. PCs draw live as before;
## preview the phone path on a PC with "-- --bake-layers".

@export var art_texture: Texture2D:
	set(value):
		art_texture = value
		queue_redraw()
## Where the art texture's top-left corner is drawn.
@export var art_offset := Vector2.ZERO

const ART_FOLDER := "res://assets/backgrounds/"
const BAKE_SIZE := Vector2i(1920, 1080)
const BAKE_MIN_INTERVAL := 1.5

static var _premult: CanvasItemMaterial

## True for the copy that draws into the bake viewport (it always draws live).
var is_bake_copy := false
var _bake_viewport: SubViewport
var _bake_copy: PlaceholderLayer
var _bake_ready := false
var _bake_queued := false
var _baked_key := 0
var _last_bake_msec := -100000
## Set while redrawing only to show a finished bake (that redraw mustn't queue another).
var _showing_bake := false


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
	elif _uses_bake():
		if _bake_ready:
			draw_texture(_bake_viewport.get_texture(), Vector2.ZERO)
		else:
			_draw_placeholder()  # Until the first bake is ready.
		# Engine redraws (visibility updates and the like) don't change the art:
		# re-bake only when something the drawing depends on has changed.
		if not _showing_bake and (not _bake_ready or _state_key() != _baked_key):
			_queue_bake()
		_showing_bake = false
	else:
		_draw_placeholder()


## Override in each layer to draw the placeholder art.
func _draw_placeholder() -> void:
	pass


static func bake_enabled() -> bool:
	return Settings.is_phone() or "--bake-layers" in OS.get_cmdline_user_args()


func _uses_bake() -> bool:
	# A layer with its own material (a shader) is left alone: the bake needs the
	# premultiplied-alpha material to show the image correctly.
	# Layers already drawn into their own off-screen viewport (e.g. the counter's
	# glass-case copy) aren't on screen every frame, so baking them gains nothing.
	return not is_bake_copy and bake_enabled() and get_viewport() == get_tree().root \
		and (material == null or material == _premult_material())


## What the drawing depends on: this layer's own settings and the café's decor
## choices (wallpaper, floor, curtains...). Equal keys mean the bake is still right.
func _state_key() -> int:
	var values := []
	for source in [self, DecorState]:
		for property in source.get_property_list():
			if not (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var key: String = property.name
			if key.begins_with("_bake") or key in ["_showing_bake", "_last_bake_msec", "_baked_key"]:
				continue
			var value = source.get(key)
			if not (value is Object):
				values.append(value)
	return hash(values)


func _queue_bake() -> void:
	if _bake_queued:
		return
	_bake_queued = true
	var wait := BAKE_MIN_INTERVAL - (Time.get_ticks_msec() - _last_bake_msec) / 1000.0
	if wait > 0.0:
		await get_tree().create_timer(wait, true, false, true).timeout
	else:
		await get_tree().process_frame
	if not is_inside_tree():
		_bake_queued = false
		return
	_bake()


func _bake() -> void:
	if _bake_viewport == null:
		_bake_viewport = SubViewport.new()
		_bake_viewport.size = BAKE_SIZE
		_bake_viewport.transparent_bg = true
		_bake_viewport.disable_3d = true
		_bake_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_bake_copy = get_script().new()
		_bake_copy.is_bake_copy = true
		_copy_state_to(_bake_copy)
		_bake_viewport.add_child(_bake_copy)
		add_child(_bake_viewport)
	else:
		_copy_state_to(_bake_copy)
		_bake_copy.queue_redraw()
	# Let the copy finish setting itself up (some layers prepare their own
	# off-screen parts in _ready), then render it once.
	await get_tree().process_frame
	await get_tree().process_frame
	# Only the layer's own art goes in the image: its child nodes (e.g. the
	# Foreground's vignette) are still drawn by the real layer, on top.
	for child in _bake_copy.get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
	_baked_key = _state_key()
	_bake_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_last_bake_msec = Time.get_ticks_msec()
	_bake_queued = false
	if OS.is_debug_build() and "--bake-layers" in OS.get_cmdline_user_args():
		print("[Bake] %s at %.1f s" % [name, _last_bake_msec / 1000.0])
	if not _bake_ready:
		_bake_ready = true
		material = _premult_material()
	_showing_bake = true
	queue_redraw()


## Copies this layer's script variables (colours, styles, state) to the bake copy.
func _copy_state_to(copy: PlaceholderLayer) -> void:
	for property in get_property_list():
		if not (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var key: String = property.name
		if key.begins_with("_bake") or key in ["is_bake_copy", "_showing_bake", "_last_bake_msec", "art_texture"]:
			continue
		var value = get(key)
		if value is Node:
			continue  # Node references stay the copy's own.
		copy.set(key, value)


## The viewport image has premultiplied alpha (soft edges already darkened by
## their transparency), so it must be blended as premultiplied to look right.
static func _premult_material() -> CanvasItemMaterial:
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premult
