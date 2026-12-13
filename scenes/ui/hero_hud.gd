class_name HeroHUD
extends Control
## Hearts and stamina for the local Hero. Grows in later phases (Gizmo, Boss Portrait, Doom Clock).

var fuzzy: Fuzzy
var _hearts: HBoxContainer
var _hearts_shown := Vector2i(-1, -1)
var _stamina: ProgressBar
var _state: Label
var _portrait: PanelContainer
var _portrait_face: Label
var _portrait_name: Label
var _clock: Label
var _emote_t := 0.0
var _coins: Label
var _weapon: Label
var _gizmo: Label
var _hint: Label
var _boss_bar: ProgressBar
var _boss_label: Label
var _gate_t := 0.0
var _boss_keys: Label
var _decree: Label
var _gate_p := 0.0
var _portrait_color := Color(0, 0, 0, 0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.name = "Status"
	card.position = Vector2(20, 18)
	card.add_theme_stylebox_override("panel", UiTheme.plate())
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	_hearts = HBoxContainer.new()
	_hearts.name = "Hearts"
	_hearts.add_theme_constant_override("separation", 2)
	box.add_child(_hearts)
	_stamina = ProgressBar.new()
	_stamina.custom_minimum_size = Vector2(190, 14)
	_stamina.add_theme_stylebox_override("fill", UiTheme.skin("bar_fill").tinted(Color(0.55, 0.95, 0.6)))
	_stamina.show_percentage = false
	box.add_child(_stamina)
	_state = Label.new()
	box.add_child(_state)
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 6)
	box.add_child(purse)
	purse.add_child(UiTheme.icon_rect("coin", 26))
	_coins = Label.new()
	_coins.add_theme_font_override("font", UiTheme.heading_font())
	_coins.add_theme_font_size_override("font_size", 24)
	_coins.add_theme_color_override("font_color", UiTheme.ACCENT)
	purse.add_child(_coins)
	_weapon = Label.new()
	box.add_child(_weapon)
	_gizmo = Label.new()
	box.add_child(_gizmo)
	# centre hint: downed / bleed-out / revive / ghost / gate
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 24)
	_hint.add_theme_constant_override("outline_size", 8)
	add_child(_hint)
	# Boss health (Throne Room)
	_boss_label = Label.new()
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_boss_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(420, 18)
	_boss_bar.show_percentage = false
	_boss_bar.add_theme_stylebox_override("fill", UiTheme.skin("bar_fill").tinted(Color(1.0, 0.36, 0.42)))
	_boss_label.add_theme_font_override("font", UiTheme.heading_font())
	_boss_label.add_theme_font_size_override("font_size", 22)
	_boss_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(_boss_bar)
	_boss_keys = Label.new()
	_boss_keys.add_theme_font_size_override("font_size", 18)
	box.add_child(_boss_keys)
	_decree = Label.new()
	_decree.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_decree.add_theme_font_override("font", UiTheme.heading_font())
	_decree.add_theme_font_size_override("font_size", 30)
	_decree.add_theme_color_override("font_color", UiTheme.ACCENT)
	_decree.add_theme_constant_override("outline_size", 8)
	add_child(_decree)
	Events.gate_progress.connect(func(p): _gate_p = p; _gate_t = 0.5)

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
	_clock.add_theme_font_override("font", UiTheme.heading_font())
	_clock.add_theme_font_size_override("font_size", 32)
	_clock.add_theme_constant_override("outline_size", 8)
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
		var boss_color := Net.player_color(Game.boss_id)
		if boss_color != _portrait_color:
			_portrait_color = boss_color
			_portrait.add_theme_stylebox_override("panel", UiTheme.shadowed(UiTheme.box(boss_color.darkened(0.35), 18, UiTheme.ACCENT, 10, 3), 8))
		_emote_t -= delta
		if _emote_t <= 0.0:
			_portrait_face.text = ":)"
	_clock.position.x = size.x / 2 - 60
	match Game.state:
		&"BOSS_PREP":
			_clock.text = "Released in %d" % ceili(Game.time_left())
		&"RUN", &"THRONE":
			var t := ceili(Game.doom_left)
			_clock.text = "☠ %d:%02d" % [t / 60, t % 60]
			_clock.modulate = Color(1, 0.4, 0.4) if t <= 60 else Color.WHITE
		_:
			_clock.text = ""
	_update_boss_bar()
	_gate_t -= delta
	if fuzzy == null or not is_instance_valid(fuzzy):
		return
	_show_hearts(fuzzy.hearts, fuzzy.stats.hearts)
	_stamina.max_value = fuzzy.stats.stamina_max
	_stamina.value = fuzzy.stamina
	_stamina.modulate = Color(1, 0.4, 0.4) if fuzzy.exhausted else Color.WHITE
	_state.text = "" if fuzzy.state == Fuzzy.State.NORMAL else Fuzzy.State.keys()[fuzzy.state]
	_coins.text = str(Game.coins_of(fuzzy.owner_peer))
	var w := fuzzy.weapon()
	_weapon.text = "%s (%d)" % [w.display_name, fuzzy.weapon_uses] if w else "Bare paws"
	var g := Tuning.gizmo_def(fuzzy.gizmo_id)
	_gizmo.text = "[F] %s x%d: %s" % [g.display_name, fuzzy.gizmo_uses, g.hint()] if g else ""
	_update_hint()
	_update_throne()
	# empty lines would leave a gap in the status card
	for l in [_state, _weapon, _gizmo, _boss_keys]:
		(l as Label).visible = (l as Label).text != ""


## Heart icons: full ones, then empty sockets (a long Boss bar wraps into the number).
func _show_hearts(have: int, of: int) -> void:
	var want := Vector2i(have, of)
	if want == _hearts_shown:
		return
	var lost := _hearts_shown.x > have and _hearts_shown.y == of
	_hearts_shown = want
	for c in _hearts.get_children():
		c.queue_free()
	var shown := mini(of, 8)
	for i in shown:
		_hearts.add_child(UiTheme.icon_rect("heart" if i < mini(have, shown) else "heart_empty", 34))
	if of > shown:
		var more := Label.new()
		more.text = "%d/%d" % [have, of]
		more.add_theme_font_override("font", UiTheme.heading_font())
		more.add_theme_font_size_override("font_size", 22)
		_hearts.add_child(more)
	if lost:
		_hearts.pivot_offset = Vector2(20, 17)
		var tw := create_tween()
		tw.tween_property(_hearts, "scale", Vector2(1.25, 1.25), 0.07)
		tw.tween_property(_hearts, "scale", Vector2.ONE, 0.18)


func _update_throne() -> void:
	var main := GameMain.find(get_tree())
	var ab: BossAbilities = main.boss_abilities if main else null
	_decree.position = Vector2(size.x / 2 - 300, 110)
	_decree.size.x = 600
	_decree.text = ""
	_boss_keys.text = ""
	if ab == null or Game.state != &"THRONE":
		return
	if ab.decree >= 0:
		_decree.text = "DECREE: %s  %d" % [BossAbilities.DECREE_TEXT.get(ab.decree, ""), ceili(ab.decree_left)]
	if fuzzy.is_boss_form:
		var parts: Array = []
		for a in [[BossAbilities.Ability.CROWN_TOSS, "[RMB] Crown Toss"], [BossAbilities.Ability.ROYAL_STOMP, "[F] Royal Stomp"], [BossAbilities.Ability.DECREE, "[Q] Decree"]]:
			var left := ab.ready_in(a[0])
			parts.append("%s %s" % [a[1], "READY" if left <= 0.0 else "%ds" % ceili(left)])
		var eggs: Array = []
		var ids: Array = main.boss_eggs.ids()
		for i in ids.size():
			eggs.append("[%d] %s x%d" % [i + 1, Tuning.egg_def(ids[i]).display_name, main.boss_eggs.supply.get(ids[i], 0)])
		_boss_keys.text = "\n".join(parts) + "\n" + "  ".join(eggs) + "\n[Hold Tab] arena traps" + ("\nTANTRUM!" if ab.tantrum else "")


func _update_hint() -> void:
	_hint.position = Vector2(size.x / 2 - 300, size.y * 0.62)
	_hint.size.x = 600
	var life := _hero_life()
	var st: Array = life.status.get(fuzzy.owner_peer, []) if life else []
	if fuzzy.state == Fuzzy.State.DOWNED:
		if st.size() == 2:
			_hint.text = "DOWN! Bleeding out in %d\nA friend can hold Grab next to you" % ceili(st[0])
			if st[1] > 0.0:
				_hint.text = "Being revived... %d%%" % roundi(st[1] * 100.0)
		else:
			_hint.text = "DOWN!"
	elif fuzzy.state == Fuzzy.State.GHOST:
		var cost := Game.rules.ghost_heal_cost
		var t := fuzzy.heal_target()
		_hint.text = "GHOST  ✦ %d energy\nGrab glowing orbs. %s\nThe Campfire brings you back." % [fuzzy.ghost_energy,
			("[Bonk] Heal %s (+1 heart, %d energy)" % [t.display_name, cost]) if t and fuzzy.ghost_energy >= cost else "Heal a hurt teammate for %d energy." % cost]
	elif _gate_t > 0.0 and _gate_p < 1.0:
		_hint.text = "Push together! %d%%" % roundi(_gate_p * 100.0)
	else:
		_hint.text = _revive_prompt(life)


func _revive_prompt(life: HeroLife) -> String:
	if life == null:
		return ""
	for peer in life.status:
		var f := fuzzy.get_parent().get_node_or_null(str(peer)) as Fuzzy
		if f and f != fuzzy and f.global_position.distance_to(fuzzy.global_position) < Game.rules.revive_range + 1.0:
			return "Hold Grab to revive %s" % f.display_name
	return ""


func _hero_life() -> HeroLife:
	var main := GameMain.find(get_tree())
	return main.hero_life if main else null


func _update_boss_bar() -> void:
	var main := GameMain.find(get_tree())
	var boss: Fuzzy = RunRules.boss_form(main) if main and Game.state == &"THRONE" else null
	_boss_bar.visible = boss != null
	_boss_label.visible = boss != null
	if boss:
		_boss_bar.position = Vector2(size.x / 2 - 210, 64)
		_boss_label.position = Vector2(size.x / 2 - 210, 84)
		_boss_label.size.x = 420
		_boss_bar.max_value = boss.stats.hearts
		_boss_bar.value = boss.hearts
		_boss_label.text = "KING %s" % boss.display_name.to_upper()
