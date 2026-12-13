class_name HeroHUD
extends Control
## Hearts and stamina for the local Hero. Grows in later phases (Gizmo, Boss Portrait, Doom Clock).

var fuzzy: Fuzzy
var _hearts: Label
var _stamina: ProgressBar
var _state: Label
var _portrait: PanelContainer
var _portrait_face: Label
var _portrait_name: Label
var _clock: Label
var _emote_t := 0.0
var _coins: Label
var _weapon: Label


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
	_coins = Label.new()
	_coins.add_theme_font_size_override("font_size", 22)
	_coins.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	box.add_child(_coins)
	_weapon = Label.new()
	box.add_child(_weapon)

	# Boss Portrait (top right)
	_portrait = PanelContainer.new()
	_portrait.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_portrait.position = Vector2(-200, 20)
	_portrait.custom_minimum_size = Vector2(170, 120)
	add_child(_portrait)
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait.add_child(pv)
	_portrait_face = Label.new()
	_portrait_face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_face.add_theme_font_size_override("font_size", 40)
	_portrait_face.text = ":)"
	pv.add_child(_portrait_face)
	_portrait_name = Label.new()
	_portrait_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_portrait_name)
	_clock = Label.new()
	_clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock.position = Vector2(-60, 16)
	_clock.add_theme_font_size_override("font_size", 28)
	add_child(_clock)
	Events.boss_emote.connect(_on_boss_emote)


func _on_boss_emote(i: int) -> void:
	_portrait_face.text = Game.BOSS_EMOTES[i]
	_emote_t = Game.rules.boss_emote_time
	_portrait.pivot_offset = _portrait.size / 2
	var tw := create_tween()
	tw.tween_property(_portrait, "scale", Vector2(1.25, 1.25), 0.08)
	tw.tween_property(_portrait, "scale", Vector2.ONE, 0.15)


func _process(delta: float) -> void:
	_portrait.visible = Game.boss_id != 0 and not Game.local_is_boss()
	_portrait.position.x = size.x - 200
	if _portrait.visible:
		_portrait_name.text = "BOSS: " + Net.player_name(Game.boss_id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Net.player_color(Game.boss_id).darkened(0.3)
		sb.set_corner_radius_all(16)
		_portrait.add_theme_stylebox_override("panel", sb)
		_emote_t -= delta
		if _emote_t <= 0.0:
			_portrait_face.text = ":)"
	_clock.position.x = size.x / 2 - 60
	_clock.text = "Released in %d" % ceili(Game.time_left()) if Game.state == &"BOSS_PREP" else ""
	if fuzzy == null or not is_instance_valid(fuzzy):
		return
	_hearts.text = "♥".repeat(fuzzy.hearts) + "♡".repeat(fuzzy.stats.hearts - fuzzy.hearts)
	_stamina.max_value = fuzzy.stats.stamina_max
	_stamina.value = fuzzy.stamina
	_stamina.modulate = Color(1, 0.4, 0.4) if fuzzy.exhausted else Color.WHITE
	_state.text = "" if fuzzy.state == Fuzzy.State.NORMAL else Fuzzy.State.keys()[fuzzy.state]
	_coins.text = "◎ %d coins" % Game.coins_of(fuzzy.owner_peer)
	var w := fuzzy.weapon()
	_weapon.text = "%s (%d)" % [w.display_name, fuzzy.weapon_uses] if w else "Bare paws"
