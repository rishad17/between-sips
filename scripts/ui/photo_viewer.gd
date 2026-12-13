class_name PhotoViewer
extends CanvasLayer
## Shows the family photo up close when it is clicked on the café wall.
##
## A dim background, the photo as large as fits, a handwritten caption and a
## hint. Click anywhere or press Esc to close; `closed` is emitted afterwards
## (cafe.gd then plays the memory or Suzanne's thought). The game is paused
## while it is open, like the other panels.
##
## Art: res://assets/props/family_photo_large.png (about 600 x 760). If only
## the small family_photo.png exists, that is shown enlarged instead.

signal closed

const LARGE_ART := "res://assets/props/family_photo_large.png"
const SMALL_ART := "res://assets/props/family_photo.png"
const CAPTION := "Opening day - Mum, Dad and me."
const MAX_SIZE := Vector2(640, 820)

var _root: Control
var _photo: TextureRect
var _was_paused := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_input)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.03, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_photo)

	var caption := Label.new()
	caption.text = CAPTION
	caption.add_theme_font_override("font", UITheme.font("chalk"))
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", UITheme.CREAM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.offset_left = -400
	caption.offset_right = 400
	caption.offset_top = -118
	caption.offset_bottom = -72
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(caption)

	var hint := Label.new()
	hint.text = "Click anywhere or press Esc to close"
	hint.theme_type_variation = &"MutedLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -300
	hint.offset_right = 300
	hint.offset_top = -64
	hint.offset_bottom = -36
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint)
	_root.hide()


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible:
		return
	var path := LARGE_ART if ResourceLoader.exists(LARGE_ART) else SMALL_ART
	if not ResourceLoader.exists(path):
		closed.emit()  # No picture yet: carry straight on with the memory or thought.
		return
	var texture: Texture2D = load(path)
	_photo.texture = texture
	# As large as fits above the caption, keeping its shape.
	var fit := minf(MAX_SIZE.x / texture.get_width(), MAX_SIZE.y / texture.get_height())
	var size := texture.get_size() * fit
	_photo.size = size
	_photo.position = Vector2((1920 - size.x) * 0.5, (1080 - 120 - size.y) * 0.5 + 10)
	_photo.pivot_offset = size * 0.5
	_was_paused = get_tree().paused
	get_tree().paused = true
	_root.show()
	_root.modulate.a = 0.0
	_photo.scale = Vector2(0.9, 0.9)
	var tween := create_tween().set_parallel()
	tween.tween_property(_root, "modulate:a", 1.0, 0.2)
	tween.tween_property(_photo, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx("ui_open")


func close() -> void:
	if not _root.visible:
		return
	_root.hide()
	get_tree().paused = _was_paused
	AudioManager.play_sfx("ui_close")
	closed.emit()


func _on_root_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
		_root.accept_event()


func _input(event: InputEvent) -> void:
	if _root.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
