class_name UiTheme
## The game's UI look: a storybook dungeon. Plum panels with a gold rim, chunky
## glossy buttons, a rounded display font. The art is painted by tools/gen_ui.py into
## assets/ui and drawn with UiSkin. install() merges the theme into Godot's default
## theme, so every Control gets it, including ones under a CanvasLayer (a Window theme
## doesn't reach those, which is why menus used to show up in Godot's stock gray).

const INK := Color(0.094, 0.063, 0.133)
const PANEL := Color(0.19, 0.14, 0.29, 0.97)
const PANEL_LIGHT := Color(0.25, 0.19, 0.36, 1.0)
const ACCENT := Color(1.0, 0.77, 0.33)
const ACCENT_2 := Color(0.55, 0.88, 1.0)
const BUTTON := Color(0.44, 0.33, 0.64)
const BUTTON_HOVER := Color(0.53, 0.41, 0.74)
const BUTTON_PRESSED := Color(0.96, 0.7, 0.3)
const TEXT := Color(0.99, 0.96, 1.0)
const TEXT_DIM := Color(0.8, 0.74, 0.9)
const DANGER := Color(1.0, 0.45, 0.5)
const BASE_FONT := 20

static var _cached: Theme
static var _heading: Font
static var _body: Font
static var _installed := false
static var _icons := {}


## A painted nine-patch from assets/ui. See the sizes in tools/gen_ui.py.
static func skin(art: String, pad_x: float = 14.0, pad_y: float = 10.0) -> UiSkin:
	match art:
		"panel":
			return _tiled(UiSkin.make(art, 76, 16, pad_x, pad_y))
		"panel_plain", "panel_hud":
			return _tiled(UiSkin.make(art, 50, 10, pad_x, pad_y))
		"panel_inset":
			return _tiled(UiSkin.make(art, 28, 2, pad_x, pad_y))
		"field", "field_focus":
			return UiSkin.make(art, 26, 2, pad_x, pad_y)
		"bar_bg", "bar_fill":
			return UiSkin.make(art, 14, 1, 0, 0)
	return UiSkin.make(art, 34, 4, pad_x, pad_y)


static func _tiled(s: UiSkin) -> UiSkin:
	s.tile_v = true
	return s


## The framed, gold-rimmed panel for menus and cards.
static func frame(pad: float = 26.0) -> UiSkin:
	return skin("panel", pad, pad)


## The see-through plate behind HUD read-outs.
static func plate(pad: float = 12.0) -> UiSkin:
	return skin("panel_hud", pad + 2.0, pad)


## Styles a button as the main action (gold) or a dangerous one (red).
static func emphasize(b: Button, art: String = "gold") -> void:
	b.add_theme_stylebox_override("normal", skin("button_" + art, 16, 9).nudged(-2))
	b.add_theme_stylebox_override("hover", skin("button_%s_hover" % art, 16, 9).nudged(-2))
	b.add_theme_stylebox_override("pressed", skin("button_pressed", 16, 9).nudged(2))
	var ink := INK if art == "gold" else TEXT
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_constant_override("outline_size", 0 if art == "gold" else 4)


static func icon(art: String) -> Texture2D:
	if not _icons.has(art):
		_icons[art] = load("res://assets/ui/%s.png" % art)
	return _icons[art]


## An icon from assets/ui at a set size (the art is 2x).
static func icon_rect(art: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(art)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The rounded everyday font.
static func body_font() -> Font:
	if _body == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Fredoka.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
		fv.fallbacks = [ThemeDB.fallback_font]
		_body = fv
	return _body


static func box(color: Color, radius: int = 14, border: Color = Color.TRANSPARENT, pad: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad + 4
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	return sb


static func shadowed(sb: StyleBoxFlat, size: int = 10) -> StyleBoxFlat:
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = size
	sb.shadow_offset = Vector2(0, 4)
	return sb


## The chunky display font for titles and headings.
static func heading_font() -> Font:
	if _heading == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
		fv.spacing_glyph = 1
		fv.fallbacks = [ThemeDB.fallback_font]
		_heading = fv
	return _heading


## A title label: bold, accent coloured, with an outline.
static func title(text: String, font_size: int = 40, color: Color = ACCENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(6, font_size / 5))
	l.add_theme_color_override("font_shadow_color", Color(0.03, 0.01, 0.06, 0.6))
	l.add_theme_constant_override("shadow_offset_y", maxi(2, font_size / 12))
	l.add_theme_constant_override("shadow_outline_size", maxi(6, font_size / 5))
	return l


## Makes a full-screen overlay Control actually fill its parent / the viewport.
## (set_anchors_preset alone keeps the current, zero, size: the bug that put the
## Settings menu in the top-left corner.)
static func fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Merges the theme into Godot's default theme once (call before building UI).
static func install() -> void:
	if _installed:
		return
	_installed = true
	ThemeDB.get_default_theme().merge_with(make())


static func make() -> Theme:
	if _cached:
		return _cached
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = BASE_FONT
	# panels
	t.set_stylebox("panel", "Panel", frame(18))
	t.set_stylebox("panel", "PanelContainer", frame(18))
	# buttons: a raised face with a lip; the label sits on the face, and sinks when pressed
	var normal := skin("button", 16, 9).nudged(-2)
	var hover := skin("button_hover", 16, 9).nudged(-2)
	var pressed := skin("button_pressed", 16, 9).nudged(2)
	var disabled := skin("button_disabled", 16, 9)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, box(Color.TRANSPARENT, 12, ACCENT, 9, 3))
		for k in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(k, type, TEXT)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.38))
		t.set_color("font_outline_color", type, Color(INK, 0.55))
		t.set_constant("outline_size", type, 4)
	t.set_icon("arrow", "OptionButton", _arrow_icon())
	t.set_constant("arrow_margin", "OptionButton", 12)
	# check boxes: transparent body, the box icon carries the state
	var flat := box(Color.TRANSPARENT, 10, Color.TRANSPARENT, 4)
	var flat_hover := box(Color(1, 1, 1, 0.07), 10, Color.TRANSPARENT, 4)
	for type in ["CheckBox", "CheckButton"]:
		t.set_stylebox("normal", type, flat)
		t.set_stylebox("pressed", type, flat)
		t.set_stylebox("hover", type, flat_hover)
		t.set_stylebox("hover_pressed", type, flat_hover)
		t.set_stylebox("focus", type, box(Color.TRANSPARENT, 10, ACCENT, 4))
		for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(k, type, TEXT)
		t.set_constant("outline_size", type, 0)
	t.set_icon("checked", "CheckBox", _half("check_on"))
	t.set_icon("unchecked", "CheckBox", _half("check_off"))
	t.set_constant("h_separation", "CheckBox", 10)
	# labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 4)
	# text fields
	t.set_stylebox("normal", "LineEdit", skin("field", 12, 8))
	t.set_stylebox("focus", "LineEdit", skin("field_focus", 12, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.35))
	t.set_color("caret_color", "LineEdit", ACCENT)
	# popups / dropdowns
	t.set_stylebox("panel", "PopupMenu", skin("panel_plain", 8, 8))
	t.set_stylebox("hover", "PopupMenu", box(BUTTON_HOVER, 8, Color.TRANSPARENT, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "TooltipPanel", box(INK, 8, ACCENT, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	# sliders
	var track := skin("bar_bg")
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := skin("bar_fill").tinted(ACCENT)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _half("knob"))
	t.set_icon("grabber_highlight", "HSlider", _half("knob_hover"))
	# progress bars
	t.set_stylebox("background", "ProgressBar", skin("bar_bg"))
	t.set_stylebox("fill", "ProgressBar", skin("bar_fill").tinted(ACCENT))
	# tabs
	t.set_stylebox("panel", "TabContainer", skin("panel_inset", 18, 16))
	t.set_stylebox("tab_selected", "TabContainer", skin("button_gold", 16, 8).nudged(-2))
	t.set_stylebox("tab_unselected", "TabContainer", skin("button_disabled", 16, 8))
	t.set_stylebox("tab_hovered", "TabContainer", skin("button", 16, 8).nudged(-2))
	t.set_stylebox("tab_focus", "TabContainer", box(Color.TRANSPARENT, 10, ACCENT, 10))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_constant("side_margin", "TabContainer", 0)
	t.set_constant("outline_size", "TabContainer", 0)
	# scrollbars
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.3), 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber", "VScrollBar", box(BUTTON_HOVER, 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, 6, Color.TRANSPARENT, 0))
	# separators
	var line := StyleBoxLine.new()
	line.color = Color(ACCENT, 0.22)
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 12)
	_cached = t
	return t


## A 2x icon from assets/ui as a texture at UI size (theme icons can't be scaled).
static func _half(art: String) -> ImageTexture:
	var img: Image = icon(art).get_image()
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func _arrow_icon() -> ImageTexture:
	var s := 14
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := absf(x + 0.5 - s / 2.0) - (10.5 - y) * 0.75
			img.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - d, 0.0, 1.0) * clampf(y - 3.0, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
