class_name Banner
extends Label
## Big centred announcements: the gate opening, the Boss descending, Decrees,
## Tantrum, and the victory/defeat moment. Driven by Events.banner.

var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_override("font", UiTheme.heading_font())
	add_theme_font_size_override("font_size", 56)
	add_theme_constant_override("outline_size", 14)
	add_theme_color_override("font_shadow_color", Color(0.03, 0.01, 0.06, 0.6))
	add_theme_constant_override("shadow_offset_y", 5)
	add_theme_constant_override("shadow_outline_size", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	Events.banner.connect(show_text)


func show_text(text_value: String, color: Color, time: float) -> void:
	text = text_value
	add_theme_color_override("font_color", color)
	_t = time
	visible = true
	pivot_offset = size / 2
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.18).from(Vector2(1.6, 1.6)).set_trans(Tween.TRANS_BACK)


func _process(delta: float) -> void:
	var vp := get_viewport_rect().size
	size.x = vp.x
	position = Vector2(0, vp.y * 0.22)
	if visible:
		_t -= delta
		modulate.a = clampf(_t * 2.0, 0.0, 1.0)
		if _t <= 0.0:
			visible = false
