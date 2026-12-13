class_name CharacterPlaceholder
extends RefCounted
## Stand-in drawings used ONLY while a character's illustrations are missing.
##
## These are deliberately plain, faceless silhouettes with natural proportions
## (about 7 heads tall), tinted with the character's hair and outfit colours so
## guests can be told apart. They are NOT artwork and are not meant to look
## finished. Debug builds also print "art needed" under them.
## All coordinates are on the CharacterArt canvases (600×900 sprite, 800×1000 portrait).

const OUTLINE := Color(1.0, 0.86, 0.66, 0.35)


static func _colors(look: Dictionary) -> Dictionary:
	var outfit := Color(look.get("outfit", "#8a7a6a"))
	var hair := Color(look.get("hair", "#3b2620"))
	var bottom := Color(look.get("bottom_color", "#3a3a44"))
	var skin := Color(look.get("skin", "#e8cdb8"))
	# Muted so they read as mannequins, not characters.
	return {
		"outfit": outfit.lerp(Color(0.45, 0.4, 0.37), 0.45),
		"hair": hair.lerp(Color(0.2, 0.17, 0.16), 0.35),
		"bottom": bottom.lerp(Color(0.25, 0.23, 0.24), 0.4),
		"skin": skin.lerp(Color(0.62, 0.55, 0.5), 0.55),
	}


## Full-body silhouette. pose: "standing", "walking", "seated". step: -1..1 walk phase.
## leg: seated leg length on the canvas (seat to floor).
static func draw_body(ci: CanvasItem, look: Dictionary, pose: String, step: float = 0.0, label: String = "", leg: float = 190.0) -> void:
	var c := _colors(look)
	var long_hair: bool = look.get("hair_style", "") == "long"
	var seated := pose == "seated"
	var hip_y := 560.0 if seated else 530.0
	var shoulder_y := hip_y - 235.0
	var head := Vector2(300, shoulder_y - 78)

	if not seated:
		DrawKit.ellipse(ci, Vector2(300, 862), Vector2(95, 16), Color(0, 0, 0, 0.22))
	# Hair behind the shoulders.
	if long_hair:
		_poly(ci, [head + Vector2(-58, -10), head + Vector2(58, -10), head + Vector2(66, 175), head + Vector2(-66, 175)], c.hair.darkened(0.15))

	# Legs.
	if seated:
		_poly(ci, [Vector2(240, hip_y - 10), Vector2(360, hip_y - 10), Vector2(352, hip_y + 48), Vector2(248, hip_y + 48)], c.bottom)
		for side in [-1.0, 1.0]:
			var x: float = 300.0 + side * 30.0
			_poly(ci, [Vector2(x - 22, hip_y + 40), Vector2(x + 22, hip_y + 40), Vector2(x + 17, hip_y + leg), Vector2(x - 17, hip_y + leg)], c.bottom.darkened(0.08))
			DrawKit.ellipse(ci, Vector2(x + side * 4, hip_y + leg + 6), Vector2(26, 11), c.bottom.darkened(0.35))
	else:
		for side in [-1.0, 1.0]:
			var swing: float = step * 26.0 * side
			var x: float = 300.0 + side * 24.0
			_poly(ci, [Vector2(x - 27, hip_y), Vector2(x + 27, hip_y), Vector2(x + 15 + swing, 848), Vector2(x - 15 + swing, 848)], c.bottom.darkened(0.05 if side < 0 else 0.0))
			DrawKit.ellipse(ci, Vector2(x + swing + side * 6, 852), Vector2(28, 11), c.bottom.darkened(0.35))
		_poly(ci, [Vector2(236, hip_y - 40), Vector2(364, hip_y - 40), Vector2(370, hip_y + 18), Vector2(230, hip_y + 18)], c.bottom)

	# Torso: shoulders -> waist -> hips.
	_poly(ci, [
		Vector2(222, shoulder_y + 12), Vector2(260, shoulder_y - 6), Vector2(340, shoulder_y - 6), Vector2(378, shoulder_y + 12),
		Vector2(360, hip_y - 80), Vector2(366, hip_y - 20), Vector2(234, hip_y - 20), Vector2(240, hip_y - 80),
	], c.outfit)
	# Arms.
	for side in [-1.0, 1.0]:
		var sx: float = 300.0 + side * 80.0
		var swing_arm: float = -step * 18.0 * side
		_poly(ci, [Vector2(sx - 18 * side, shoulder_y + 4), Vector2(sx + 14 * side, shoulder_y + 20),
			Vector2(sx + 10 * side + swing_arm, hip_y + 6), Vector2(sx - 14 * side + swing_arm, hip_y + 2)], c.outfit.darkened(0.1))
		DrawKit.ellipse(ci, Vector2(sx - 2 * side + swing_arm, hip_y + 14), Vector2(14, 18), c.skin)

	# Neck and head (no face on purpose).
	_poly(ci, [Vector2(284, shoulder_y - 40), Vector2(316, shoulder_y - 40), Vector2(320, shoulder_y + 2), Vector2(280, shoulder_y + 2)], c.skin.darkened(0.1))
	DrawKit.ellipse(ci, head, Vector2(48, 58), c.skin, 36)
	DrawKit.dome(ci, head + Vector2(0, -8), Vector2(54, 56), c.hair, 28)
	if look.get("hair_style", "") in ["long", "bob"]:
		_poly(ci, [head + Vector2(-54, -12), head + Vector2(-36, -12), head + Vector2(-38, 62), head + Vector2(-56, 58)], c.hair)
		_poly(ci, [head + Vector2(36, -12), head + Vector2(54, -12), head + Vector2(56, 58), head + Vector2(38, 62)], c.hair)
	elif look.get("hair_style", "") == "bun":
		ci.draw_circle(head + Vector2(0, -66), 26, c.hair)
	elif look.get("hair_style", "") == "ponytail":
		DrawKit.ellipse(ci, head + Vector2(50, 40), Vector2(16, 62), c.hair.darkened(0.1), 20)

	# Soft rim so it sits in the warm light.
	ci.draw_arc(head, 58, PI * 1.1, PI * 1.9, 16, OUTLINE, 3.0, true)
	if not label.is_empty() and OS.is_debug_build():
		var font := ThemeDB.fallback_font
		var y := (hip_y + leg + 46.0) if seated else 892.0
		ci.draw_string(font, Vector2(150, y), label, HORIZONTAL_ALIGNMENT_CENTER, 300, 22, Color(1, 0.9, 0.75, 0.75))


## Bust silhouette for dialogue/journal portraits, with a note saying which file is missing.
static func draw_portrait(ci: CanvasItem, look: Dictionary, caption: String = "") -> void:
	var c := _colors(look)
	var head := Vector2(400, 390)
	if look.get("hair_style", "") == "long":
		_poly(ci, [head + Vector2(-150, -20), head + Vector2(150, -20), head + Vector2(175, 560), head + Vector2(-175, 560)], c.hair.darkened(0.15))
	_poly(ci, [Vector2(130, 1000), Vector2(150, 720), Vector2(260, 640), Vector2(540, 640), Vector2(650, 720), Vector2(670, 1000)], c.outfit)
	_poly(ci, [Vector2(355, 520), Vector2(445, 520), Vector2(455, 655), Vector2(345, 655)], c.skin.darkened(0.1))
	DrawKit.ellipse(ci, head, Vector2(130, 158), c.skin, 48)
	DrawKit.dome(ci, head + Vector2(0, -20), Vector2(146, 150), c.hair, 36)
	if look.get("hair_style", "") in ["long", "bob"]:
		_poly(ci, [head + Vector2(-148, -30), head + Vector2(-100, -30), head + Vector2(-104, 170), head + Vector2(-152, 160)], c.hair)
		_poly(ci, [head + Vector2(100, -30), head + Vector2(148, -30), head + Vector2(152, 160), head + Vector2(104, 170)], c.hair)
	elif look.get("hair_style", "") == "bun":
		ci.draw_circle(head + Vector2(0, -175), 62, c.hair)
	ci.draw_arc(head, 158, PI * 1.1, PI * 1.9, 24, OUTLINE, 5.0, true)
	if not caption.is_empty():
		var font := ThemeDB.fallback_font
		DrawKit.rounded_rect(ci, Rect2(40, 140, 720, 58), Color(0.1, 0.07, 0.05, 0.75), 14)
		ci.draw_string(font, Vector2(40, 180), caption, HORIZONTAL_ALIGNMENT_CENTER, 720, 30, Color(1, 0.92, 0.8, 0.9))


static func _poly(ci: CanvasItem, points: Array, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(points), color)
