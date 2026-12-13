class_name UiTheme
## The game's UI look (plan Phase 10 placeholder): soft rounded panels in dusky purple,
## chunky pastel buttons and big readable text. Applied to the window, so every
## Control inherits it unless it overrides.

const INK := Color(0.12, 0.09, 0.16)
const PANEL := Color(0.2, 0.15, 0.27, 0.92)
const ACCENT := Color(1.0, 0.78, 0.35)
const BUTTON := Color(0.38, 0.28, 0.5)
const BUTTON_HOVER := Color(0.5, 0.38, 0.65)
const BUTTON_PRESSED := Color(0.85, 0.6, 0.3)
const TEXT := Color(0.98, 0.95, 1.0)

static var _cached: Theme


static func box(color: Color, radius: int = 14, border: Color = Color.TRANSPARENT, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make() -> Theme:
	if _cached:
		return _cached
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("panel", "Panel", box(PANEL, 16))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 16))
	t.set_stylebox("normal", "Button", box(BUTTON, 12, Color(1, 1, 1, 0.12), 8))
	t.set_stylebox("hover", "Button", box(BUTTON_HOVER, 12, ACCENT, 8))
	t.set_stylebox("pressed", "Button", box(BUTTON_PRESSED, 12, ACCENT, 8))
	t.set_stylebox("focus", "Button", box(Color.TRANSPARENT, 12, ACCENT, 8))
	t.set_stylebox("disabled", "Button", box(BUTTON.darkened(0.4), 12, Color.TRANSPARENT, 8))
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(k, "Button", TEXT)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("normal", "LineEdit", box(INK, 10, Color(1, 1, 1, 0.15), 6))
	t.set_stylebox("focus", "LineEdit", box(INK, 10, ACCENT, 6))
	t.set_stylebox("normal", "OptionButton", box(BUTTON, 12, Color(1, 1, 1, 0.12), 8))
	t.set_stylebox("hover", "OptionButton", box(BUTTON_HOVER, 12, ACCENT, 8))
	t.set_stylebox("pressed", "OptionButton", box(BUTTON_PRESSED, 12, ACCENT, 8))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 10))
	t.set_stylebox("background", "ProgressBar", box(INK, 8, Color.TRANSPARENT, 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 8, Color.TRANSPARENT, 0))
	_cached = t
	return t
