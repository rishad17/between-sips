class_name UITheme
extends RefCounted
## Between Sips visual style: colour palette, fonts and the Theme builder.
##
## The game uses the saved theme res://resources/ui/between_sips_theme.tres
## (Project Settings > GUI > Theme > Custom). You can tweak that file in the
## Inspector, or change the values here and regenerate it with:
##   Godot_console.exe --headless --path . -s res://tools/build_theme.gd
##
## Theme type variations (set "Theme Type Variation" on a node to use them):
##   Labels:  HudValue, MutedLabel, TitleLabel, TaglineLabel, HeaderLabel,
##            PaperHeader, PaperSection, PaperLabel, PaperMuted
##   Panels:  HudPanel, PaperPanel, PaperCard, PaperCardLocked, DialoguePanel, NameTag, ToastPanel
##   Buttons: ActionButton, PaperButton, TitleMenuButton

# --- Palette ---------------------------------------------------------------
const INK := Color("2a1d16")
const PANEL_DARK := Color(0.16, 0.105, 0.075, 0.86)
const PANEL_DARK_HOVER := Color(0.27, 0.185, 0.13, 0.94)
const PANEL_DARK_PRESSED := Color(0.11, 0.075, 0.055, 0.95)
const GOLD := Color("dcae6a")
const GOLD_SOFT := Color(0.86, 0.68, 0.42, 0.42)
const CREAM := Color("f8edda")
const CREAM_TEXT := Color("f3e5cc")
const CREAM_MUTED := Color(0.95, 0.9, 0.8, 0.62)
const PAPER := Color("f5ead7")
const PAPER_DARK := Color("e4d0b1")
const PAPER_BORDER := Color("c6a37c")
## Shop / card backgrounds (PaperCard and PaperCardLocked).
const CARD := Color("f3e6d2")
const CARD_LOCKED := Color("e6d8c3")
const BROWN := Color("4a3326")
const BROWN_SOFT := Color("8a654a")
const ROSE := Color("e09a90")
const SAGE := Color("a9c19f")
const SKY := Color("a7bfe0")

const FONT_STACKS := {
	"body": ["Segoe UI", "Noto Sans", "Helvetica Neue", "Arial", "sans-serif"],
	"body_bold": ["Segoe UI Semibold", "Segoe UI", "Noto Sans", "Arial", "sans-serif"],
	"serif": ["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "serif"],
	"serif_italic": ["Georgia", "Palatino Linotype", "Book Antiqua", "serif"],
	"title": ["Gabriola", "Palatino Linotype", "Georgia", "serif"],
	"chalk": ["Segoe Print", "Ink Free", "Comic Sans MS", "sans-serif"],
}

## Open-licence (OFL) look-alikes in assets/fonts/, used where the Windows fonts
## above don't exist (the web build, Mac, Linux): [file, variable-font weight or 0].
const BUNDLED_FONTS := {
	"body": ["Selawik-Regular.ttf", 0],            # Segoe UI
	"body_bold": ["Selawik-Semibold.ttf", 0],      # Segoe UI Semibold
	"serif": ["Gelasio-Variable.ttf", 400],        # Georgia
	"serif_italic": ["Gelasio-Italic-Variable.ttf", 400],
	"title": ["CormorantGaramond-Variable.ttf", 500],  # Gabriola (wider: see TITLE_SIZE_SCALE)
	"chalk": ["PatrickHand-Regular.ttf", 0],       # Segoe Print
}
## Cormorant is wider than Gabriola: theme text in the title font is drawn this much smaller.
const TITLE_SIZE_SCALE := 0.85
## Glyphs the fonts above lack (♪, ♥). Their line metrics were shrunk (OFL allows it)
## because Godot sizes a line by the tallest font in the fallback chain.
const SYMBOL_FALLBACKS := ["NotoMusic-Regular.ttf", "NotoSansSymbols2-Regular.ttf"]
const FONT_DIR := "res://assets/fonts/"

static var _fonts := {}


## True where the Windows system fonts aren't available. On Windows, add
## "-- --bundled-fonts" to the command line to preview the web build's fonts.
static func uses_bundled_fonts() -> bool:
	return not OS.has_feature("windows") or "--bundled-fonts" in OS.get_cmdline_user_args()


## Returns a shared font: "body", "body_bold", "serif", "serif_italic", "title" or "chalk".
## On Windows these are system fonts; elsewhere the bundled OFL look-alikes.
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	if uses_bundled_fonts():
		_fonts[kind] = _bundled_font(kind)
		return _fonts[kind]
	var system_font := SystemFont.new()
	var names: Array = FONT_STACKS.get(kind, FONT_STACKS["body"])
	system_font.font_names = PackedStringArray(names)
	system_font.font_italic = kind == "serif_italic"
	if kind == "body_bold":
		system_font.font_weight = 600
	system_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	system_font.hinting = TextServer.HINTING_LIGHT
	_fonts[kind] = system_font
	return system_font


static func _bundled_font(kind: String) -> Font:
	var spec: Array = BUNDLED_FONTS.get(kind, BUNDLED_FONTS["body"])
	var file: FontFile = load(FONT_DIR + spec[0])
	if file.fallbacks.is_empty():
		var fallbacks: Array[Font] = []
		for path in SYMBOL_FALLBACKS:
			fallbacks.append(load(FONT_DIR + path))
		file.fallbacks = fallbacks
	if int(spec[1]) <= 0:
		return file
	# Variable font: pick the weight that matches the Windows font.
	var variation := FontVariation.new()
	variation.base_font = file
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	variation.variation_opentype = {wght: int(spec[1])}
	return variation


## Which font() kind a SystemFont from the saved theme stands for.
static func _kind_for(system_font: SystemFont) -> String:
	var first := system_font.font_names[0] if not system_font.font_names.is_empty() else ""
	match first:
		"Segoe UI Semibold":
			return "body_bold"
		"Gabriola":
			return "title"
		"Segoe Print":
			return "chalk"
		"Georgia":
			return "serif_italic" if system_font.font_italic else "serif"
	return "body"


## Swaps every SystemFont in a theme for its bundled look-alike (only where
## uses_bundled_fonts(): on Windows the theme is left alone).
static func apply_bundled_fonts(theme: Theme) -> void:
	if theme == null or not uses_bundled_fonts():
		return
	if theme.default_font is SystemFont:
		theme.default_font = font(_kind_for(theme.default_font))
	for type in theme.get_font_type_list():
		for font_name in theme.get_font_list(type):
			var f := theme.get_font(font_name, type)
			if f is SystemFont:
				var kind := _kind_for(f)
				theme.set_font(font_name, type, font(kind))
				if kind == "title" and theme.has_font_size("font_size", type):
					theme.set_font_size("font_size", type, roundi(theme.get_font_size("font_size", type) * TITLE_SIZE_SCALE))


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = font("body")
	theme.default_font_size = 22

	_build_labels(theme)
	_build_panels(theme)
	_build_buttons(theme)
	_build_controls(theme)
	return theme


# --- Labels ----------------------------------------------------------------

static func _build_labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", CREAM_TEXT)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))

	_label_variation(theme, "HudValue", font("body_bold"), 23, CREAM_TEXT)
	_label_variation(theme, "MutedLabel", font("body"), 17, CREAM_MUTED)
	_label_variation(theme, "HeaderLabel", font("serif"), 25, GOLD)
	_label_variation(theme, "TaglineLabel", font("serif_italic"), 27, Color("e9c99a"))
	_label_variation(theme, "PaperHeader", font("serif"), 40, BROWN)
	_label_variation(theme, "PaperLabel", font("body"), 21, BROWN)
	_label_variation(theme, "PaperSection", font("serif"), 27, BROWN)
	_label_variation(theme, "PaperMuted", font("body"), 17, BROWN_SOFT)

	_label_variation(theme, "TitleLabel", font("title"), 168, CREAM)
	theme.set_color("font_shadow_color", "TitleLabel", Color(0.05, 0.02, 0.0, 0.55))
	theme.set_constant("shadow_offset_x", "TitleLabel", 0)
	theme.set_constant("shadow_offset_y", "TitleLabel", 5)
	theme.set_constant("shadow_outline_size", "TitleLabel", 18)
	theme.set_constant("line_spacing", "TitleLabel", -40)

	theme.set_color("default_color", "RichTextLabel", CREAM_TEXT)
	theme.set_font("normal_font", "RichTextLabel", font("body"))
	theme.set_font("italics_font", "RichTextLabel", font("serif_italic"))
	theme.set_font("bold_font", "RichTextLabel", font("body_bold"))
	theme.set_font_size("normal_font_size", "RichTextLabel", 27)
	theme.set_font_size("italics_font_size", "RichTextLabel", 27)
	theme.set_font_size("bold_font_size", "RichTextLabel", 27)
	theme.set_constant("line_separation", "RichTextLabel", 6)


static func _label_variation(theme: Theme, name: String, label_font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(name, "Label")
	theme.set_font("font", name, label_font)
	theme.set_font_size("font_size", name, size)
	theme.set_color("font_color", name, color)


# --- Panels ----------------------------------------------------------------

static func _build_panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "PanelContainer", _box(PANEL_DARK, 14, GOLD_SOFT, 1, 18, 10))
	theme.set_stylebox("panel", "Panel", _box(PANEL_DARK, 14, GOLD_SOFT, 1))

	theme.set_type_variation("HudPanel", "PanelContainer")
	theme.set_stylebox("panel", "HudPanel", _box(PANEL_DARK, 14, GOLD_SOFT, 1, 20, 10, 10))

	theme.set_type_variation("DialoguePanel", "PanelContainer")
	theme.set_stylebox("panel", "DialoguePanel", _box(Color(0.15, 0.1, 0.07, 0.9), 22, GOLD_SOFT, 2, 44, 30, 18))

	theme.set_type_variation("NameTag", "PanelContainer")
	theme.set_stylebox("panel", "NameTag", _box(Color("6b4733"), 12, Color(0.86, 0.68, 0.42, 0.7), 2, 26, 6, 8))

	theme.set_type_variation("ToastPanel", "PanelContainer")
	theme.set_stylebox("panel", "ToastPanel", _box(Color(0.16, 0.105, 0.075, 0.93), 22, GOLD_SOFT, 1, 26, 12, 14))

	theme.set_type_variation("PaperPanel", "PanelContainer")
	var paper := _box(PAPER, 20, PAPER_BORDER, 2, 44, 36, 26)
	paper.shadow_color = Color(0.05, 0.02, 0.0, 0.4)
	paper.shadow_offset = Vector2(0, 10)
	theme.set_stylebox("panel", "PaperPanel", paper)


# --- Buttons ---------------------------------------------------------------

static func _build_buttons(theme: Theme) -> void:
	# Default buttons: dark glass panels with cream text (used over the café scene).
	_button_styles(theme, "Button",
		_box(PANEL_DARK, 12, GOLD_SOFT, 1, 20, 10),
		_box(PANEL_DARK_HOVER, 12, GOLD, 1, 20, 10),
		_box(PANEL_DARK_PRESSED, 12, GOLD, 1, 20, 10),
		CREAM_TEXT, CREAM)
	theme.set_font("font", "Button", font("body_bold"))
	theme.set_font_size("font_size", "Button", 21)

	# Action buttons in the café HUD (a row on the counter front).
	theme.set_type_variation("ActionButton", "Button")
	_button_styles(theme, "ActionButton",
		_box(PANEL_DARK, 14, GOLD_SOFT, 1, 18, 8, 8),
		_box(PANEL_DARK_HOVER, 14, GOLD, 2, 18, 8, 8),
		_box(PANEL_DARK_PRESSED, 14, GOLD, 2, 18, 8, 4),
		CREAM_TEXT, CREAM)

	# Buttons inside cream "paper" dialogs.
	theme.set_type_variation("PaperButton", "Button")
	_button_styles(theme, "PaperButton",
		_box(PAPER_DARK, 12, PAPER_BORDER, 1, 22, 11),
		_box(Color("efdcbf"), 12, BROWN_SOFT, 2, 22, 11),
		_box(Color("d8c09c"), 12, BROWN_SOFT, 2, 22, 11),
		BROWN, INK)

	# Title-screen menu: text only, with a soft gold bar when hovered.
	theme.set_type_variation("TitleMenuButton", "Button")
	var plain := _box(Color(0, 0, 0, 0), 4, Color(0, 0, 0, 0), 0, 26, 8)
	var hover := _box(Color(1.0, 0.85, 0.6, 0.08), 4, GOLD, 0, 26, 8)
	hover.border_width_left = 3
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(1.0, 0.85, 0.6, 0.14)
	_button_styles(theme, "TitleMenuButton", plain, hover, pressed, CREAM_TEXT, Color("ffe3b0"))
	theme.set_font("font", "TitleMenuButton", font("serif"))
	theme.set_font_size("font_size", "TitleMenuButton", 34)


static func _button_styles(theme: Theme, type: String, normal: StyleBox, hover: StyleBox,
		pressed: StyleBox, text: Color, text_hover: Color) -> void:
	var disabled := normal.duplicate() as StyleBoxFlat
	if disabled:
		disabled.bg_color.a *= 0.55
		disabled.border_color.a *= 0.4
	var focus := StyleBoxEmpty.new()
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, hover)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled if disabled else normal)
	theme.set_stylebox("focus", type, focus)
	theme.set_color("font_color", type, text)
	theme.set_color("font_hover_color", type, text_hover)
	theme.set_color("font_pressed_color", type, text_hover)
	theme.set_color("font_hover_pressed_color", type, text_hover)
	theme.set_color("font_focus_color", type, text)
	theme.set_color("font_disabled_color", type, Color(text, 0.38))


# --- Other controls --------------------------------------------------------

static func _build_controls(theme: Theme) -> void:
	# Sliders (used in cream settings panels).
	var track := _box(PAPER_DARK, 6, Color(0, 0, 0, 0), 0, 0, 4)
	var fill := _box(BROWN_SOFT, 6, Color(0, 0, 0, 0), 0, 0, 4)
	var fill_hover := _box(Color("a0775a"), 6, Color(0, 0, 0, 0), 0, 0, 4)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill_hover)
	theme.set_icon("grabber", "HSlider", _circle_texture(26, PAPER, BROWN_SOFT, 3.0))
	theme.set_icon("grabber_highlight", "HSlider", _circle_texture(26, Color.WHITE, BROWN, 3.0))
	theme.set_icon("grabber_disabled", "HSlider", _circle_texture(26, PAPER_DARK, PAPER_BORDER, 3.0))
	theme.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())

	# Check boxes (cream panels). CheckBox inherits Button, so give it its own empty styles.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 2
		empty.content_margin_right = 2
		empty.content_margin_top = 4
		empty.content_margin_bottom = 4
		theme.set_stylebox(state, "CheckBox", empty)
	theme.set_icon("checked", "CheckBox", _check_texture(true))
	theme.set_icon("unchecked", "CheckBox", _check_texture(false))
	theme.set_icon("checked_disabled", "CheckBox", _check_texture(true))
	theme.set_icon("unchecked_disabled", "CheckBox", _check_texture(false))
	theme.set_constant("h_separation", "CheckBox", 12)
	theme.set_font("font", "CheckBox", font("body"))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(color_name, "CheckBox", BROWN)

	# Progress bars (brewing steps).
	theme.set_stylebox("background", "ProgressBar", _box(PAPER_DARK, 10, Color(0, 0, 0, 0), 0, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(Color("c0905f"), 10, Color(0, 0, 0, 0), 0, 0, 0))
	theme.set_color("font_color", "ProgressBar", BROWN)

	# Scroll bars (long lists in cream panels).
	for bar in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar, _box(Color(PAPER_DARK, 0.6), 6, Color(0, 0, 0, 0), 0, 5, 5))
		theme.set_stylebox("grabber", bar, _box(Color(BROWN_SOFT, 0.55), 6, Color(0, 0, 0, 0), 0, 5, 5))
		theme.set_stylebox("grabber_highlight", bar, _box(Color(BROWN_SOFT, 0.8), 6, Color(0, 0, 0, 0), 0, 5, 5))
		theme.set_stylebox("grabber_pressed", bar, _box(BROWN_SOFT, 6, Color(0, 0, 0, 0), 0, 5, 5))
		for icon_name in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
			theme.set_icon(icon_name, bar, ImageTexture.new())
	# Cards inside cream panels (recipe book entries, shelf rows, shop items).
	theme.set_type_variation("PaperCard", "PanelContainer")
	theme.set_stylebox("panel", "PaperCard", _box(CARD, 12, Color(PAPER_BORDER, 0.7), 1, 16, 12))
	theme.set_type_variation("PaperCardLocked", "PanelContainer")
	theme.set_stylebox("panel", "PaperCardLocked", _box(CARD_LOCKED, 12, Color(PAPER_BORDER, 0.45), 1, 16, 12))

	# Tooltips.
	theme.set_stylebox("panel", "TooltipPanel", _box(Color(0.14, 0.09, 0.065, 0.96), 10, GOLD_SOFT, 1, 14, 8))
	theme.set_color("font_color", "TooltipLabel", CREAM_TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 18)


# --- Helpers ---------------------------------------------------------------

static func _box(bg: Color, radius: int, border: Color = Color(0, 0, 0, 0), border_width: int = 0,
		margin_h: float = 16.0, margin_v: float = 10.0, shadow: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.anti_aliasing = true
	if border_width > 0:
		box.border_color = border
		box.set_border_width_all(border_width)
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	if shadow > 0:
		box.shadow_color = Color(0.03, 0.015, 0.0, 0.3)
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0, shadow * 0.35)
	return box


## Anti-aliased filled circle with an optional ring, generated at runtime.
static func _circle_texture(diameter: int, fill: Color, ring: Color, ring_width: float) -> ImageTexture:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center := Vector2(diameter, diameter) * 0.5
	var radius := diameter * 0.5 - 1.0
	for y in diameter:
		for x in diameter:
			var dist := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(center)
			var coverage := clampf(radius - dist + 0.5, 0.0, 1.0)
			if coverage <= 0.0:
				continue
			var color := fill.lerp(ring, clampf(dist - (radius - ring_width) + 0.5, 0.0, 1.0))
			color.a *= coverage
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## Rounded check box icon (checked shows a cream tick on brown).
static func _check_texture(checked: bool) -> ImageTexture:
	var size := 28
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var d := _sd_round_box(p - half, Vector2(12, 12), 6.0)
			var coverage := clampf(0.5 - d, 0.0, 1.0)
			if coverage <= 0.0:
				continue
			var color: Color
			if checked:
				color = BROWN_SOFT
				var tick := minf(_sd_segment(p, Vector2(8, 14.5), Vector2(12.5, 19)),
						_sd_segment(p, Vector2(12.5, 19), Vector2(20.5, 9.5)))
				color = color.lerp(PAPER, clampf(2.0 - tick, 0.0, 1.0))
			else:
				color = Color.WHITE.lerp(BROWN_SOFT, clampf(d + 2.5, 0.0, 1.0))
			color.a *= coverage
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


static func _sd_round_box(p: Vector2, half_size: Vector2, radius: float) -> float:
	var q := p.abs() - half_size + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


static func _sd_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length()
