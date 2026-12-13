extends CanvasLayer
## Decoration mode: buy furniture, place it, move it around, change the
## wallpaper / floor / curtains and buy café upgrades.
##
## While open, the game is paused. Controls:
##   Shop (bottom): pick a piece -> it follows the mouse as a preview.
##   Left click: place (only where the preview is not red).
##   R: rotate (turn the piece to face the other way).
##   Right click / Esc: cancel.   X: put the carried piece back in storage.
##   Click a placed piece (no piece carried) to pick it up and move it.
##   Tab: hide / show the shop (it also slides away while you carry a piece,
##   so the floor stays visible).
## Positions snap to a 20 px grid.

signal closed

enum Mode { IDLE, PLACING, MOVING }

const SHOP_HEIGHT := 340.0
const CARD_SIZE := Vector2(200, 0)
const PREVIEW_SIZE := Vector2(170, 92)
## Shop pictures are drawn 4x bigger and shrunk to fit by averaging (see
## shaders/downsample.gdshader), which gives them smooth edges: 2D
## anti-aliasing isn't available in this renderer.
const PREVIEW_SUPERSAMPLE := 4
const DOWNSAMPLE_SHADER := preload("res://shaders/downsample.gdshader")
const OK_TINT := Color(1.0, 1.0, 1.0, 0.85)
const BAD_TINT := Color(1.0, 0.45, 0.4, 0.75)
## Footprints of the café's built-in tables and chairs: [x, floor y, width].
const BUILT_IN_FOOTPRINTS := [[1235, 1045, 190], [1665, 1078, 180], [1400, 1048, 80], [1510, 1072, 80]]

var spawner        ## decor_spawner.gd in the café environment
var is_seat_taken: Callable  ## (seat_id: String) -> bool, set by the café

var _mode := Mode.IDLE
var _carry_id := ""
var _carry_uid := -1
var _carry_flip := false
var _original := {}     ## For MOVING: {pos, flip} to restore on cancel.
var _ghost: DecorItem
var _ghost_valid := false
var _hovered: DecorItem
var _tab := "tables"

var _root: Control
var _charm_label: Label
var _money_label: Label
var _hint_label: Label
var _carry_buttons: Array[Button] = []
var _shop: PanelContainer
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _scroll: ScrollContainer
var _tab_group := ButtonGroup.new()
var _toast: Label
var _toast_tween: Tween
var _was_paused := false
var _shop_hidden := false      ## Hidden by the player (Tab / button).
var _shop_tween: Tween
var _shop_button: Button
var _downsample := ShaderMaterial.new()


func _ready() -> void:
	layer = 18
	_downsample.shader = DOWNSAMPLE_SHADER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.hide()
	set_process(false)
	DecorState.storage_changed.connect(_refresh_if_open)
	DecorState.layout_changed.connect(_update_header)
	GameState.money_changed.connect(func(_m: int) -> void: _refresh_if_open())


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	_root.show()
	set_process(true)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	AudioManager.play_sfx("ui_open")
	_shop_hidden = false
	_set_mode(Mode.IDLE)
	_refresh()


func close() -> void:
	if not _root.visible:
		return
	_cancel_carry()
	_set_hover(null)
	_root.hide()
	set_process(false)
	get_tree().paused = _was_paused
	AudioManager.play_sfx("ui_close")
	closed.emit()


# --- Carrying pieces -------------------------------------------------------

func _start_placing(id: String) -> void:
	_cancel_carry()
	_carry_id = id
	_carry_uid = -1
	_carry_flip = false
	_make_ghost(id)
	_set_mode(Mode.PLACING)


func _start_moving(node: DecorItem) -> void:
	var entry := DecorState.get_placed(node.uid)
	if entry.is_empty():
		return
	for seat in DecorState.get_extra_seats():
		if seat.decor_uid == node.uid and is_seat_taken.is_valid() and is_seat_taken.call(seat.id):
			_show_toast("Someone is sitting there - move it after they leave.")
			return
	_carry_id = entry.id
	_carry_uid = entry.uid
	_carry_flip = entry.flip
	_original = {"pos": entry.pos, "flip": entry.flip}
	node.visible = false
	_make_ghost(entry.id)
	_set_mode(Mode.MOVING)
	AudioManager.play_sfx("ui_click")


func _make_ghost(id: String) -> void:
	if _ghost != null:
		_ghost.queue_free()
	_ghost = DecorItem.new()
	_ghost.setup(DecorState.get_item(id), _carry_flip)
	_root.add_child(_ghost)
	_root.move_child(_ghost, 0)  # Below the UI panels.
	_update_ghost()


func _confirm() -> void:
	if not _ghost_valid:
		_show_toast("It doesn't fit there. Try a spot where the preview isn't red.")
		return
	var base := _ghost.get_base()
	if _mode == Mode.PLACING:
		DecorState.place_from_storage(_carry_id, base, _carry_flip)
		_show_toast("Placed %s.  (+%d charm)" % [DecorState.get_item(_carry_id).name, int(DecorState.get_item(_carry_id).get("charm", 0))])
	else:
		DecorState.move_placed(_carry_uid, base, _carry_flip)
	AudioManager.play_sfx("cup_place")
	var keep_placing := _mode == Mode.PLACING and DecorState.get_stored(_carry_id) > 0
	var id := _carry_id
	_clear_carry()
	if keep_placing:
		_start_placing(id)  # Place another of the same piece straight away.
	_refresh()


func _store_carried() -> void:
	if _mode == Mode.MOVING:
		DecorState.store_placed(_carry_uid)
		_show_toast("Put away. You can place it again from the shop for free.")
		_clear_carry()
		_refresh()


func _cancel_carry() -> void:
	if _mode == Mode.MOVING:
		var node: DecorItem = spawner.get_item_node(_carry_uid) if spawner != null else null
		if node != null:
			node.visible = true
	_clear_carry()


func _clear_carry() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_carry_id = ""
	_carry_uid = -1
	_set_mode(Mode.IDLE)


func _set_mode(mode: Mode) -> void:
	_mode = mode
	_update_shop_position()
	if _carry_buttons.size() == 3:
		_shop_button.visible = mode == Mode.IDLE
		_carry_buttons[0].visible = mode != Mode.IDLE
		_carry_buttons[1].visible = mode == Mode.MOVING
		_carry_buttons[2].visible = mode != Mode.IDLE
	if DisplayServer.is_touchscreen_available():
		match mode:
			Mode.IDLE:
				_hint_label.text = "Pick something from the shop, or tap a placed piece to move it."
			_:
				_hint_label.text = "Tap where it should go."
		return
	match mode:
		Mode.IDLE:
			_hint_label.text = "Pick something from the shop, or click a placed piece to move it.   Tab: hide shop   ·   Esc: finish"
		Mode.PLACING:
			_hint_label.text = "Click to place   ·   R: rotate   ·   Right-click / Esc: cancel"
		Mode.MOVING:
			_hint_label.text = "Click to place   ·   R: rotate   ·   X: put away   ·   Right-click / Esc: cancel"


func _rotate_carried() -> void:
	if _ghost != null:
		_carry_flip = not _carry_flip
		_ghost.setup(DecorState.get_item(_carry_id), _carry_flip)
		AudioManager.play_sfx("ui_hover")


# --- Input -----------------------------------------------------------------

func _process(_delta: float) -> void:
	if _ghost != null:
		_update_ghost()
	elif _mode == Mode.IDLE:
		_set_hover(_piece_under_mouse())


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			# A tap has no hover beforehand: catch the ghost / hover up to the tap point first.
			if _ghost != null:
				_update_ghost()
			elif _mode == Mode.IDLE:
				_set_hover(_piece_under_mouse())
			if _mode != Mode.IDLE:
				_confirm()
			elif _hovered != null:
				var node := _hovered
				_set_hover(null)
				_start_moving(node)
			get_viewport().set_input_as_handled()
		elif mouse.button_index == MOUSE_BUTTON_RIGHT and _mode != Mode.IDLE:
			_cancel_carry()
			get_viewport().set_input_as_handled()


## Keys are read before the GUI and the pause menu, so Esc never opens the pause menu here.
func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_R:
				_rotate_carried()
			KEY_X, KEY_DELETE:
				_store_carried()
			KEY_TAB:
				_toggle_shop()
			KEY_ESCAPE:
				if _mode != Mode.IDLE:
					_cancel_carry()
				else:
					close()
			_:
				return
		get_viewport().set_input_as_handled()


func _toggle_shop() -> void:
	_shop_hidden = not _shop_hidden
	_update_shop_position()


## The shop slides down out of the way while carrying a piece or when hidden.
func _update_shop_position() -> void:
	if _shop == null:
		return
	var away := _shop_hidden or _mode != Mode.IDLE
	var target_y := 1092.0 if away else 1080.0 - SHOP_HEIGHT - 12.0
	if _shop_tween != null:
		_shop_tween.kill()
	_shop_tween = create_tween()
	_shop_tween.tween_property(_shop, "position:y", target_y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _shop_button != null:
		_shop_button.text = "Show shop" if _shop_hidden else "Hide shop"


func _shop_top() -> float:
	return _shop.position.y if _shop != null else 1080.0


func _mouse() -> Vector2:
	return _root.get_global_mouse_position()


func _piece_under_mouse() -> DecorItem:
	if spawner == null or _mouse().y > _shop_top() - 8:
		return null
	var best: DecorItem = null
	for node in spawner.get_item_nodes():
		var piece := node as DecorItem
		if piece.visible and piece.get_world_rect().has_point(_mouse()):
			if best == null or piece.get_base().y > best.get_base().y:
				best = piece
	return best


func _set_hover(node: DecorItem) -> void:
	if node == _hovered:
		return
	if _hovered != null and is_instance_valid(_hovered):
		_hovered.highlight = false
		_hovered.queue_redraw()
	_hovered = node
	if node != null:
		node.highlight = true
		node.queue_redraw()
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if node != null else Input.CURSOR_ARROW)


# --- Snapping and validity -------------------------------------------------

func _update_ghost() -> void:
	var item := DecorState.get_item(_carry_id)
	var base := snap_base(item, _mouse())
	_ghost.set_base(base)
	_ghost_valid = is_valid_spot(item, base, _carry_uid)
	var tint := OK_TINT if _ghost_valid else BAD_TINT
	if _ghost.ghost_tint != tint:
		_ghost.ghost_tint = tint
		_ghost.queue_redraw()
	# Hide the preview while the mouse is over the shop.
	_ghost.visible = _mouse().y < _shop_top() - 8


## Where a piece would stand if the mouse were at `mouse` (grid-snapped).
static func snap_base(item: Dictionary, mouse: Vector2) -> Vector2:
	var s: Array = item.get("size", [80, 80])
	var grid := CafeLayout.DECOR_GRID
	var base := Vector2(snappedf(mouse.x, grid), snappedf(mouse.y + float(s[1]) * 0.5, grid))
	match _surface_for(item, mouse):
		"counter":
			base.y = CafeLayout.COUNTER_TOP_Y
		"sill":
			base.y = CafeLayout.SILL_Y
	return base


static func _surface_for(item: Dictionary, mouse: Vector2) -> String:
	var placement: String = item.get("placement", "floor")
	if placement == "surface":
		return "counter" if mouse.x <= CafeLayout.DECOR_COUNTER_SPAN.y else "sill"
	return placement


## True if the piece fits at `base`: inside its area and not overlapping
## other pieces (ignore_uid: the piece being moved).
static func is_valid_spot(item: Dictionary, base: Vector2, ignore_uid: int = -1) -> bool:
	var s: Array = item.get("size", [80, 80])
	var half := float(s[0]) * 0.5
	var rect := DecorItem.get_rect_at(base, item)
	var surface := _surface_for(item, base)
	match surface:
		"floor":
			if not CafeLayout.DECOR_FLOOR_AREA.has_point(base):
				return false
			for f in BUILT_IN_FOOTPRINTS:
				if absf(base.x - f[0]) < (half + f[2] * 0.5) * 0.85 and absf(base.y - f[1]) < 46:
					return false
		"wall":
			if not CafeLayout.DECOR_WALL_AREA.encloses(rect):
				return false
		"counter":
			if base.x - half < CafeLayout.DECOR_COUNTER_SPAN.x or base.x + half > CafeLayout.DECOR_COUNTER_SPAN.y:
				return false
		"sill":
			if base.x - half < CafeLayout.DECOR_SILL_SPAN.x or base.x + half > CafeLayout.DECOR_SILL_SPAN.y:
				return false
	for entry in DecorState.placed:
		if entry.uid == ignore_uid:
			continue
		var other := DecorState.get_item(entry.id)
		if _surface_for(other, entry.pos) != surface:
			continue
		var other_half := float(other.get("size", [80, 80])[0]) * 0.5
		if surface == "floor":
			if absf(base.x - entry.pos.x) < (half + other_half) * 0.8 and absf(base.y - entry.pos.y) < 46:
				return false
		elif rect.grow(-6).intersects(DecorItem.get_rect_at(entry.pos, other).grow(-6)):
			return false
	return true


# --- Shop UI ---------------------------------------------------------------

func _refresh_if_open() -> void:
	if _root.visible:
		_refresh()


func _refresh() -> void:
	_update_header()
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	match _tab:
		"styles":
			for kind in DecorState.STYLE_KINDS:
				for style in DecorState.get_styles(kind):
					_cards.add_child(_style_card(kind, style))
		"upgrades":
			for upgrade in DecorState.get_upgrade_list():
				_cards.add_child(_upgrade_card(upgrade))
		_:
			for item in DecorState.get_items_in(_tab):
				_cards.add_child(_item_card(item))
			if _tab == "gifts" and _cards.get_child_count() > 0:
				pass
	AudioManager.wire_buttons(_cards)


func _update_header() -> void:
	if _charm_label != null:
		_charm_label.text = "Charm %d" % DecorState.get_charm()
		_money_label.text = "$%d" % GameState.money


func _card_frame(locked: bool = false) -> Array:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PaperCardLocked" if locked else &"PaperCard"
	card.custom_minimum_size = CARD_SIZE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	return [card, box]


func _item_card(item: Dictionary) -> Control:
	var gift: bool = item.get("gift", false)
	var stored := DecorState.get_stored(item.id)
	var placed := DecorState.get_placed_count(item.id)
	var owned := stored + placed > 0
	var locked := not owned and not DecorState.is_item_unlocked(item)
	var parts := _card_frame((gift and not owned) or locked)
	var box: VBoxContainer = parts[1]
	box.add_child(_item_preview(item, (gift and not owned) or locked))
	box.add_child(OverlayPanel.make_label(item.name, &"PaperLabel"))
	var info := "Charm +%d" % int(item.get("charm", 0))
	if placed > 0:
		info += "  ·  %d placed" % placed
	if locked:
		# The unlock hint replaces the charm line so the card keeps its height.
		var hint := OverlayPanel.make_label(str(item.get("unlock_hint", "Not available yet.")), &"PaperMuted", true)
		hint.add_theme_font_size_override("font_size", 14)
		hint.custom_minimum_size = Vector2(CARD_SIZE.x - 32, 0)
		box.add_child(hint)
	else:
		box.add_child(OverlayPanel.make_label(info, &"PaperMuted"))
	var button: Button
	if stored > 0:
		button = OverlayPanel.make_button("Place  (%d stored)" % stored, _start_placing.bind(item.id))
	elif locked:
		button = OverlayPanel.make_button("Locked", func() -> void: pass)
		button.disabled = true
		button.tooltip_text = str(item.get("unlock_hint", "Not available yet."))
	elif gift:
		button = OverlayPanel.make_button("A gift from a guest", func() -> void: pass)
		button.disabled = true
		if not owned:
			button.tooltip_text = "Some regulars may give you this as part of their story."
	else:
		var price := int(item.get("price", 0))
		button = OverlayPanel.make_button("Buy  $%d" % price, _buy_item.bind(item.id))
		button.disabled = GameState.money < price
	box.add_child(button)
	return parts[0]


func _item_preview(item: Dictionary, hidden: bool) -> Control:
	var holder := Node2D.new()
	var s: Array = item.get("size", [80, 80])
	var piece := DecorItem.new()
	piece.setup(item)
	var scale_factor := minf(1.0, minf((PREVIEW_SIZE.x - 20) / float(s[0]), (PREVIEW_SIZE.y - 12) / float(s[1])))
	piece.scale = Vector2.ONE * scale_factor
	piece.position = Vector2(PREVIEW_SIZE.x * 0.5, PREVIEW_SIZE.y - 6) - Vector2(0, piece._lift * scale_factor)
	if hidden:
		piece.modulate = Color(0.3, 0.25, 0.22, 0.35)
	holder.add_child(piece)
	return _smooth_picture(holder, UITheme.CARD_LOCKED if hidden else UITheme.CARD)


## Shows a shop picture with smooth edges: the picture is drawn once at
## PREVIEW_SUPERSAMPLE x size (on the card's own colour, so there are no
## see-through fringes) and the result is averaged down to PREVIEW_SIZE.
func _smooth_picture(content: CanvasItem, background: Color) -> Control:
	var view := SubViewport.new()
	view.size = Vector2i(PREVIEW_SIZE) * PREVIEW_SUPERSAMPLE
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var back := ColorRect.new()
	back.color = background
	back.size = Vector2(view.size)
	view.add_child(back)
	var zoom := Node2D.new()
	zoom.scale = Vector2.ONE * PREVIEW_SUPERSAMPLE
	zoom.add_child(content)
	view.add_child(zoom)
	var picture := TextureRect.new()
	picture.custom_minimum_size = PREVIEW_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.material = _downsample
	picture.texture = view.get_texture()
	picture.add_child(view)
	return picture


func _buy_item(id: String) -> void:
	if DecorState.buy_item(id):
		AudioManager.play_sfx("coins")
		_start_placing(id)
		_refresh()


func _style_card(kind: String, style: Dictionary) -> Control:
	var parts := _card_frame()
	var box: VBoxContainer = parts[1]
	box.add_child(_style_swatch(kind, style))
	box.add_child(OverlayPanel.make_label(style.name, &"PaperLabel"))
	box.add_child(OverlayPanel.make_label("%s  ·  Charm +%d" % [kind.capitalize(), int(style.get("charm", 0))], &"PaperMuted"))
	var button: Button
	if DecorState.chosen_styles.get(kind, "") == style.id:
		button = OverlayPanel.make_button("In use", func() -> void: pass)
		button.disabled = true
	elif DecorState.owns_style(kind, style.id):
		button = OverlayPanel.make_button("Use", _choose_style.bind(kind, style.id))
	else:
		var price := int(style.get("price", 0))
		button = OverlayPanel.make_button("Buy  $%d" % price, _choose_style.bind(kind, style.id))
		button.disabled = GameState.money < price
	box.add_child(button)
	return parts[0]


func _style_swatch(kind: String, style: Dictionary) -> Control:
	var swatch := Control.new()
	swatch.custom_minimum_size = PREVIEW_SIZE
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.draw.connect(func() -> void:
		var r := Rect2(Vector2(10, 8), PREVIEW_SIZE - Vector2(20, 14))
		match kind:
			"wallpaper":
				DrawKit.vgrad_rect(swatch, Rect2(r.position, Vector2(r.size.x * 0.45, r.size.y)), Color(style.wall_top), Color(style.wall_bottom))
				var bricks := Rect2(r.position + Vector2(r.size.x * 0.5, 0), Vector2(r.size.x * 0.5, r.size.y))
				swatch.draw_rect(bricks, Color(style.mortar))
				for row in 6:
					for col in 4:
						var x := bricks.position.x + col * 26 - (13 if row % 2 else 0)
						var brick := Rect2(x + 2, bricks.position.y + row * 16 + 2, 22, 12).intersection(bricks)
						if brick.has_area():
							swatch.draw_rect(brick, Color(style.brick_a).lerp(Color(style.brick_b), float((row + col) % 3) / 2.0))
			"floor":
				DrawKit.vgrad_rect(swatch, r, Color(style.top), Color(style.bottom))
				for i in 5:
					swatch.draw_line(Vector2(r.position.x, r.position.y + 10 + i * 18), Vector2(r.end.x, r.position.y + 10 + i * 18), Color(0, 0, 0, 0.25), 1.5)
				DrawKit.ellipse(swatch, r.get_center() + Vector2(0, 12), Vector2(60, 14), Color(style.rug[1]))
			"curtains":
				swatch.draw_rect(r, Color("2a3555"))
				if style.has("color"):
					for side in [0, 1]:
						var x0 := r.position.x if side == 0 else r.end.x - 50
						for f in 4:
							swatch.draw_rect(Rect2(x0 + f * 12.5, r.position.y, 12.5, r.size.y), Color(style.color).darkened(0.08 * (f % 2)))
				else:
					swatch.draw_string(UITheme.font("body"), r.position + Vector2(0, r.size.y * 0.55), "(bare window)", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Color(1, 1, 1, 0.7))
		DrawKit.rounded_rect(swatch, r, Color(0, 0, 0, 0), 4.0, Color(UITheme.PAPER_BORDER, 0.8), 1)
	)
	return _smooth_picture(swatch, UITheme.CARD)


func _choose_style(kind: String, id: String) -> void:
	var owned := DecorState.owns_style(kind, id)
	if DecorState.choose_style(kind, id):
		AudioManager.play_sfx("coins" if not owned else "ui_click")
		_refresh()


func _upgrade_card(upgrade: Dictionary) -> Control:
	var owned := DecorState.has_upgrade(upgrade.id)
	var parts := _card_frame()
	var box: VBoxContainer = parts[1]
	var icon_row := HBoxContainer.new()
	icon_row.custom_minimum_size = Vector2(0, 36)
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_child(OverlayPanel.make_icon(HudIcon.Icon.STAR, UITheme.GOLD if owned else UITheme.BROWN_SOFT, 34))
	box.add_child(icon_row)
	box.add_child(OverlayPanel.make_label(upgrade.name, &"PaperLabel"))
	var description := OverlayPanel.make_label(upgrade.get("description", ""), &"PaperMuted", true)
	description.custom_minimum_size = Vector2(CARD_SIZE.x - 32, 0)
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var button: Button
	if owned:
		button = OverlayPanel.make_button("Owned", func() -> void: pass)
		button.disabled = true
	else:
		var price := int(upgrade.get("price", 0))
		button = OverlayPanel.make_button("Buy  $%d" % price, _buy_upgrade.bind(upgrade.id))
		button.disabled = GameState.money < price
	box.add_child(button)
	return parts[0]


func _buy_upgrade(id: String) -> void:
	if DecorState.buy_upgrade(id):
		AudioManager.play_sfx("coins")
		_show_toast("%s bought!" % DecorState.upgrades[id].name)
		_refresh()


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top bar: title, charm, money, Done.
	var top := PanelContainer.new()
	top.theme_type_variation = &"HudPanel"
	top.position = Vector2(500, 18)
	top.custom_minimum_size = Vector2(920, 0)
	_root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	top.add_child(row)
	row.add_child(OverlayPanel.make_icon(HudIcon.Icon.LAMP, UITheme.GOLD, 30))
	var title := OverlayPanel.make_label("Decorating", &"HeaderLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(OverlayPanel.make_icon(HudIcon.Icon.STAR, UITheme.GOLD, 24))
	_charm_label = OverlayPanel.make_label("Charm 0", &"HudValue")
	_charm_label.tooltip_text = "Charm makes the café more inviting: more guests and better tips."
	_charm_label.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(_charm_label)
	row.add_child(OverlayPanel.make_icon(HudIcon.Icon.COIN, UITheme.GOLD, 24))
	_money_label = OverlayPanel.make_label("$0", &"HudValue")
	row.add_child(_money_label)
	_shop_button = Button.new()
	_shop_button.text = "Hide shop"
	_shop_button.theme_type_variation = &"ActionButton"
	_shop_button.focus_mode = Control.FOCUS_NONE
	_shop_button.custom_minimum_size = Vector2(130, 0)
	_shop_button.pressed.connect(_toggle_shop)
	row.add_child(_shop_button)
	# On-screen versions of R / X / Esc, shown while carrying a piece (needed on phones).
	_carry_buttons.clear()
	for spec in [["Rotate", _rotate_carried], ["Put away", _store_carried], ["Cancel", _cancel_carry]]:
		var b := Button.new()
		b.text = spec[0]
		b.theme_type_variation = &"ActionButton"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[1])
		b.hide()
		row.add_child(b)
		_carry_buttons.append(b)
	var done := Button.new()
	done.text = "Done"
	done.theme_type_variation = &"ActionButton"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(120, 0)
	done.pressed.connect(close)
	row.add_child(done)
	for child in row.get_children():
		if child is Control:
			(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var hint_panel := PanelContainer.new()
	hint_panel.theme_type_variation = &"ToastPanel"
	hint_panel.position = Vector2(500, 96)
	hint_panel.custom_minimum_size = Vector2(920, 0)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint_panel)
	_hint_label = OverlayPanel.make_label("", &"MutedLabel")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel.add_child(_hint_label)

	_toast = OverlayPanel.make_label("", &"HudValue")
	_toast.position = Vector2(560, 150)
	_toast.custom_minimum_size = Vector2(800, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04, 0.85))
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	# Bottom shop.
	_shop = PanelContainer.new()
	_shop.theme_type_variation = &"PaperPanel"
	_shop.add_theme_stylebox_override("panel", _shop_style())
	_shop.position = Vector2(24, 1080 - SHOP_HEIGHT - 12)
	_shop.custom_minimum_size = Vector2(1872, SHOP_HEIGHT)
	_shop.size = _shop.custom_minimum_size
	_root.add_child(_shop)
	var shop_box := VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 8)
	_shop.add_child(shop_box)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	shop_box.add_child(_tabs)
	for category in DecorState.categories:
		_add_tab(category.id, category.name)
	_add_tab("styles", "Wallpaper, Floors & Curtains")
	_add_tab("upgrades", "Upgrades")
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_box.add_child(_scroll)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	_scroll.add_child(_cards)
	AudioManager.wire_buttons(_root)


func _add_tab(id: String, label: String) -> void:
	var button := Button.new()
	button.text = label
	button.toggle_mode = true
	button.button_group = _tab_group
	button.theme_type_variation = &"PaperButton"
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.button_pressed = id == _tab
	button.pressed.connect(func() -> void:
		_tab = id
		_scroll.scroll_horizontal = 0
		_refresh()
	)
	_tabs.add_child(button)


func _shop_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UITheme.PAPER, 0.97)
	box.set_corner_radius_all(18)
	box.border_color = UITheme.PAPER_BORDER
	box.set_border_width_all(2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	box.shadow_color = Color(0, 0, 0, 0.3)
	box.shadow_size = 16
	return box
