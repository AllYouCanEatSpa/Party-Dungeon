class_name HeroHUD
extends Control
## Hearts and stamina for the local Hero. Grows in later phases (Gizmo, Boss Portrait, Doom Clock).

var fuzzy: Fuzzy
var _hearts: Label
var _stamina: ProgressBar
var _state: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	add_child(box)
	_hearts = Label.new()
	_hearts.add_theme_font_size_override("font_size", 34)
	_hearts.add_theme_color_override("font_color", Color(1, 0.35, 0.45))
	box.add_child(_hearts)
	_stamina = ProgressBar.new()
	_stamina.custom_minimum_size = Vector2(180, 12)
	_stamina.show_percentage = false
	box.add_child(_stamina)
	_state = Label.new()
	box.add_child(_state)


func _process(_delta: float) -> void:
	if fuzzy == null or not is_instance_valid(fuzzy):
		return
	_hearts.text = "♥".repeat(fuzzy.hearts) + "♡".repeat(fuzzy.stats.hearts - fuzzy.hearts)
	_stamina.max_value = fuzzy.stats.stamina_max
	_stamina.value = fuzzy.stamina
	_stamina.modulate = Color(1, 0.4, 0.4) if fuzzy.exhausted else Color.WHITE
	_state.text = "" if fuzzy.state == Fuzzy.State.NORMAL else Fuzzy.State.keys()[fuzzy.state]
