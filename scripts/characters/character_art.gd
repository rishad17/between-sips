class_name CharacterArt
extends RefCounted
## Finds a character's illustrations by file name, so adding a character
## never needs code: put the PNGs in res://assets/characters/<id>/.
##
## IN-CAFÉ SPRITES - all on the same 600×900 canvas (drawn at 2× and shown
## at half size, so they stay sharp on 1080p and 1440p screens):
##   standing.png              feet on the FEET point (300, 860)
##   seated.png                hips on the SEAT point (300, 560), legs hanging
##                             down for a chair (~200 px on the canvas)
##   seated_low.png            optional: legs for a lower seat
##   seated_side.png           optional: seated in profile facing RIGHT, hands on a
##                             small table (two-person tables; mirrored to face left)
##   walk_0.png ... walk_N.png optional walk cycle (4-8 frames)
##   seated_drinking.png       optional: sipping pose, shown now and then
##   <pose>_blink.png          optional: eyes closed (pose = standing/seated)
##   <pose>_<expression>.png   optional: e.g. seated_happy.png
##
## DIALOGUE PORTRAITS - 800×1000 canvas, bust from the waist up, head
## around the upper third (shown at 0.6 scale = 480×600):
##   portrait_neutral.png      required for portraits
##   portrait_<expression>.png happy, sad, surprised, thoughtful, embarrassed,
##                             tired, laugh... any name used in the stories
##   portrait_<expression>_blink.png  optional eyes-closed frame
##   portrait_<expression>_talk.png   optional mouth-open frame (alternates
##                                    with the base while text types)
##
## Optional res://assets/characters/<id>/character.json overrides the defaults:
##   {"sprite_scale": 0.5, "feet": [300, 860], "seat": [300, 560],
##    "head_top": 170, "portrait_scale": 0.6, "walk_fps": 8}
## Anything missing falls back to a labelled placeholder silhouette.

const ROOT := "res://assets/characters/"
const EXPRESSIONS := ["neutral", "happy", "sad", "surprised", "thoughtful", "embarrassed"]
const SPRITE_CANVAS := Vector2(600, 900)
const PORTRAIT_CANVAS := Vector2(800, 1000)
const DEFAULTS := {
	"sprite_scale": 0.5,
	"feet": [300, 860],
	"seat": [300, 560],
	"head_top": 170,   ## Canvas y of the top of the head (standing) - for bubbles.
	"seated_head_top": 210,
	"portrait_scale": 0.6,
	"walk_fps": 8,
}

var id := ""
var folder := ""
var config := {}
var _cache := {}  ## file name -> Texture2D or null (looked up once)

static var _instances := {}


## One shared CharacterArt per character id (textures are loaded on demand).
static func for_character(character_id: String, folder_override: String = "") -> CharacterArt:
	if not _instances.has(character_id):
		var art := CharacterArt.new()
		art.id = character_id
		art.folder = folder_override if not folder_override.is_empty() else ROOT + character_id + "/"
		if not art.folder.ends_with("/"):
			art.folder += "/"
		art.config = DEFAULTS.duplicate()
		var json_path := art.folder + "character.json"
		if FileAccess.file_exists(json_path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(json_path))
			if parsed is Dictionary:
				art.config.merge(parsed, true)
		_instances[character_id] = art
	return _instances[character_id]


## The texture for a file name without ".png", or null if it doesn't exist.
func get_texture(file_name: String) -> Texture2D:
	if _cache.has(file_name):
		return _cache[file_name]
	var path := folder + file_name + ".png"
	var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[file_name] = texture
	return texture


func has(file_name: String) -> bool:
	return get_texture(file_name) != null


func get_walk_frames() -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	var i := 0
	while i < 16:
		var frame := get_texture("walk_%d" % i)
		if frame == null:
			break
		frames.append(frame)
		i += 1
	return frames


## Portrait for an expression, falling back to neutral. variant: "", "blink", "talk".
func get_portrait(expression: String, variant: String = "") -> Texture2D:
	var base := "portrait_" + (expression if has("portrait_" + expression) else "neutral")
	if variant.is_empty():
		return get_texture(base)
	return get_texture(base + "_" + variant)


func has_any_portrait() -> bool:
	return has("portrait_neutral")


func vec(key: String) -> Vector2:
	var value = config.get(key, DEFAULTS.get(key, [0, 0]))
	return Vector2(float(value[0]), float(value[1])) if value is Array and value.size() >= 2 else Vector2.ZERO


func num(key: String) -> float:
	return float(config.get(key, DEFAULTS.get(key, 0.0)))


## Every file this character could use, with whether it exists (for tools/check_art.gd).
func get_checklist() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for file_name in ["standing", "seated", "walk_0", "standing_blink", "seated_blink", "seated_drinking", "seated_happy", "seated_low",
			"seated_side", "seated_side_blink", "seated_side_happy"]:
		list.append({"file": file_name + ".png", "exists": has(file_name), "required": file_name in ["standing", "seated"]})
	# A character can list its own expressions in character.json ("expressions": [...]).
	for expression in config.get("expressions", EXPRESSIONS):
		for variant in ["", "_blink", "_talk"]:
			var file_name: String = "portrait_" + expression + variant
			list.append({"file": file_name + ".png", "exists": has(file_name), "required": variant.is_empty()})
	return list


## Forget cached lookups (after new art was imported while the game runs).
static func clear_cache() -> void:
	_instances.clear()
