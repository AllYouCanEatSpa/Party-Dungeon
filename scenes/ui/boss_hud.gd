class_name BossHUD
extends Control
## The Overseer's HUD: trap overlay with cooldown rings, prep timer, controls, emotes.
## Egg hotbar, and the Boss Perk pick during Boss Prep (7 8 9).

var camera: OverseerCamera
var boss_eggs: BossEggs
var _toast := ""
var _toast_t := 0.0
var _info: Label
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info = Label.new()
	_info.position = Vector2(24, 16)
	_info.add_theme_font_size_override("font_size", 26)
	add_child(_info)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.position = Vector2(24, -60)
	_hint.text = "WASD pan · wheel zoom · Tab overview · click a trap to spring it · 1-6 pick an egg, click the floor to drop it · Z X C R G H react"
	Events.egg_fizzled.connect(func(_p): _toast = "Too close to a Hero, the egg fizzled (refunded)"; _toast_t = 2.5)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	add_child(_hint)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for i in Game.BOSS_EMOTES.size():
		if event.is_action_pressed("boss_emote_%d" % (i + 1)):
			Game.send_boss_emote(i)
	if Game.state == &"BOSS_PREP" and Game.boss_perk == "":
		for i in 3:
			if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_7 + i:
				Game.pick_perk(i)
	if boss_eggs:
		for i in 6:
			if event.is_action_pressed("egg_slot_%d" % (i + 1)) and i < boss_eggs.ids().size():
				boss_eggs.selected = -1 if boss_eggs.selected == i else i


func _process(_delta: float) -> void:
	if not visible:
		return
	_hint.position.y = size.y - 40
	var t := Game.time_left()
	match Game.state:
		&"BOSS_PREP":
			_info.text = "YOU ARE THE BOSS  ·  Heroes released in %d" % ceili(t)
			if Game.boss_perk == "":
				var lines: Array = []
				var offer := BossPerks.offer(Game.session_seed)
				for i in offer.size():
					var p: Dictionary = BossPerks.ALL[offer[i]]
					lines.append("[%d] %s: %s" % [7 + i, p.name, p.text])
				_info.text += "\nPICK A PERK\n" + "\n".join(lines)
			else:
				_info.text += "\nPerk: " + BossPerks.ALL[Game.boss_perk].name
		&"RUN":
			_info.text = "RUIN THEIR DAY"
		_:
			_info.text = String(Game.state)
	queue_redraw()


func _draw() -> void:
	if camera == null or not camera.current:
		return
	var font := get_theme_default_font()
	_toast_t -= get_process_delta_time()
	if _toast_t > 0.0:
		draw_string(font, Vector2(size.x / 2 - 220, 90), _toast, HORIZONTAL_ALIGNMENT_CENTER, 440, 18, Color(1, 0.8, 0.5))
	# egg hotbar
	if boss_eggs:
		var ids: Array = boss_eggs.ids()
		var x0 := size.x / 2 - ids.size() * 60
		for i in ids.size():
			var def := Tuning.egg_def(ids[i])
			var rect := Rect2(x0 + i * 120, size.y - 130, 110, 70)
			draw_rect(rect, Color(0, 0, 0, 0.55))
			if boss_eggs.selected == i:
				draw_rect(rect, Color(1, 0.85, 0.3), false, 3.0)
			draw_circle(rect.position + Vector2(25, 35), 16, def.spot_color)
			draw_string(font, rect.position + Vector2(48, 30), "x%d" % boss_eggs.supply.get(ids[i], 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
			draw_string(font, rect.position + Vector2(6, 64), "%d %s" % [i + 1, def.display_name], HORIZONTAL_ALIGNMENT_LEFT, 104, 12)
	for n in get_tree().get_nodes_in_group(Trap.GROUP):
		var trap := n as Trap
		if camera.is_position_behind(trap.global_position):
			continue
		var p := camera.unproject_position(trap.global_position + Vector3.UP * 0.5)
		if not get_viewport_rect().has_point(p):
			continue
		var r := clampf(260.0 / camera.height, 6.0, 22.0)
		var c := trap.def.icon_color
		match trap.phase:
			Trap.Phase.READY:
				draw_circle(p, r, Color(c, 0.85))
				draw_arc(p, r + 3, 0, TAU, 32, Color.WHITE, 2.0)
			Trap.Phase.TELEGRAPH, Trap.Phase.ACTIVE:
				draw_circle(p, r * 1.3, Color(1, 1, 1, 0.9))
			Trap.Phase.COOLDOWN:
				draw_circle(p, r, Color(c, 0.25))
				draw_arc(p, r + 3, -PI / 2, -PI / 2 + TAU * trap.readiness(), 32, Color(c, 0.9), 3.0)
		if camera.height < 30.0:
			draw_string(font, p + Vector2(-40, r + 16), trap.def.display_name, HORIZONTAL_ALIGNMENT_CENTER, 80, 12)
