class_name UiTheme
## The game's UI look: soft rounded panels in dusky purple, chunky pastel buttons and
## big readable text. install() merges it into Godot's default theme, so every Control
## gets it, including ones under a CanvasLayer (a Window theme doesn't reach those,
## which is why menus used to show up in Godot's stock gray).

const INK := Color(0.1, 0.07, 0.14)
const PANEL := Color(0.16, 0.12, 0.23, 0.96)
const PANEL_LIGHT := Color(0.23, 0.18, 0.32, 1.0)
const ACCENT := Color(1.0, 0.78, 0.35)
const ACCENT_2 := Color(0.55, 0.85, 1.0)
const BUTTON := Color(0.34, 0.25, 0.47)
const BUTTON_HOVER := Color(0.45, 0.34, 0.62)
const BUTTON_PRESSED := Color(0.95, 0.68, 0.32)
const TEXT := Color(0.98, 0.95, 1.0)
const TEXT_DIM := Color(0.78, 0.72, 0.86)
const BASE_FONT := 20

static var _cached: Theme
static var _heading: FontVariation
static var _installed := false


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


## Bold version of the default font for titles and headings.
static func heading_font() -> Font:
	if _heading == null:
		_heading = FontVariation.new()
		_heading.base_font = ThemeDB.fallback_font
		_heading.variation_embolden = 0.9
		_heading.spacing_glyph = 1
	return _heading


## A title label: bold, accent coloured, with an outline.
static func title(text: String, font_size: int = 40, color: Color = ACCENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 8)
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
	t.default_font_size = BASE_FONT
	# panels
	t.set_stylebox("panel", "Panel", shadowed(box(PANEL, 18, Color(1, 1, 1, 0.08), 16)))
	t.set_stylebox("panel", "PanelContainer", shadowed(box(PANEL, 18, Color(1, 1, 1, 0.08), 16)))
	# buttons
	var normal := box(BUTTON, 12, Color(1, 1, 1, 0.1), 9)
	var hover := box(BUTTON_HOVER, 12, ACCENT, 9)
	var pressed := box(BUTTON_PRESSED, 12, ACCENT, 9)
	var disabled := box(BUTTON.darkened(0.45), 12, Color.TRANSPARENT, 9)
	var focus := box(Color.TRANSPARENT, 12, ACCENT, 9, 3)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		for k in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(k, type, TEXT)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.35))
	# check boxes: transparent body, the box icon carries the state
	var flat := box(Color.TRANSPARENT, 10, Color.TRANSPARENT, 4)
	var flat_hover := box(Color(1, 1, 1, 0.06), 10, Color.TRANSPARENT, 4)
	for type in ["CheckBox", "CheckButton"]:
		t.set_stylebox("normal", type, flat)
		t.set_stylebox("pressed", type, flat)
		t.set_stylebox("hover", type, flat_hover)
		t.set_stylebox("hover_pressed", type, flat_hover)
		t.set_stylebox("focus", type, box(Color.TRANSPARENT, 10, ACCENT, 4))
		for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(k, type, TEXT)
	t.set_icon("checked", "CheckBox", _check_icon(true))
	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_constant("h_separation", "CheckBox", 10)
	# labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 4)
	# text fields
	t.set_stylebox("normal", "LineEdit", box(INK, 10, Color(1, 1, 1, 0.14), 8))
	t.set_stylebox("focus", "LineEdit", box(INK, 10, ACCENT, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.35))
	t.set_color("caret_color", "LineEdit", ACCENT)
	# popups / dropdowns
	t.set_stylebox("panel", "PopupMenu", shadowed(box(PANEL_LIGHT, 12, Color(1, 1, 1, 0.1), 6)))
	t.set_stylebox("hover", "PopupMenu", box(BUTTON_HOVER, 8, Color.TRANSPARENT, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "TooltipPanel", box(INK, 8, ACCENT, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	# sliders
	var track := box(INK, 6, Color(1, 1, 1, 0.12), 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := box(ACCENT.darkened(0.1), 6, Color.TRANSPARENT, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _dot_icon(ACCENT, 11))
	t.set_icon("grabber_highlight", "HSlider", _dot_icon(Color.WHITE, 12))
	# progress bars
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.45), 8, Color(1, 1, 1, 0.15), 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 8, Color.TRANSPARENT, 0))
	# tabs
	t.set_stylebox("panel", "TabContainer", box(PANEL_LIGHT, 14, Color.TRANSPARENT, 16))
	t.set_stylebox("tab_selected", "TabContainer", box(PANEL_LIGHT, 10, Color.TRANSPARENT, 10))
	t.set_stylebox("tab_unselected", "TabContainer", box(Color(0, 0, 0, 0.0), 10, Color.TRANSPARENT, 10))
	t.set_stylebox("tab_hovered", "TabContainer", box(Color(1, 1, 1, 0.07), 10, Color.TRANSPARENT, 10))
	t.set_stylebox("tab_focus", "TabContainer", box(Color.TRANSPARENT, 10, ACCENT, 10))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_constant("side_margin", "TabContainer", 0)
	# scrollbars
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.25), 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber", "VScrollBar", box(BUTTON_HOVER, 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, 6, Color.TRANSPARENT, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, 6, Color.TRANSPARENT, 0))
	# separators
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.12)
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 12)
	_cached = t
	return t


static func _dot_icon(color: Color, radius: int) -> ImageTexture:
	var d := radius * 2 + 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d, d) / 2.0
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(radius - dist + 0.5, 0.0, 1.0)
			var edge := clampf(radius - 2.0 - dist + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(INK.r, INK.g, INK.b, a).lerp(color, edge) if a > 0.0 else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func _check_icon(on: bool) -> ImageTexture:
	var s := 26
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var edge := mini(mini(x, s - 1 - x), mini(y, s - 1 - y))
			var col := Color(0, 0, 0, 0)
			# rounded corners
			var cx := clampi(x, 5, s - 6)
			var cy := clampi(y, 5, s - 6)
			if Vector2(x, y).distance_to(Vector2(cx, cy)) > 5.5:
				img.set_pixel(x, y, col)
				continue
			if edge < 2:
				col = ACCENT if on else Color(1, 1, 1, 0.4)
			else:
				col = ACCENT if on else INK
			img.set_pixel(x, y, col)
	if on:
		# a check mark
		for i in 12:
			var p1 := Vector2(6, 13).lerp(Vector2(11, 18), i / 11.0)
			var p2 := Vector2(11, 18).lerp(Vector2(20, 7), i / 11.0)
			for p in [p1, p2]:
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						img.set_pixel(clampi(int(p.x) + dx, 0, s - 1), clampi(int(p.y) + dy, 0, s - 1), INK)
	return ImageTexture.create_from_image(img)
