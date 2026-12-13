class_name CrowningUI
extends Control
## Gray-box Crowning (GDD §4): a roulette of names that slows down and lands on the
## new Boss, then a banner.

var _names: HBoxContainer
var _banner: Label
var _seq: Array = []
var _boss := 0
var _step := 0
var _next := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names = HBoxContainer.new()
	_names.alignment = BoxContainer.ALIGNMENT_CENTER
	_names.set_anchors_preset(Control.PRESET_CENTER)
	_names.add_theme_constant_override("separation", 24)
	add_child(_names)
	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 12)
	add_child(_banner)
	visible = false
	Game.crowning_started.connect(start)
	Game.state_entered.connect(func(s, _d): if s != &"CROWNING": visible = false)


func start(boss: int, roulette: Array) -> void:
	_boss = boss
	_seq = roulette
	_step = 0
	_t = 0.0
	_next = 0.0
	_banner.text = ""
	for c in _names.get_children():
		c.queue_free()
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var l := Label.new()
		l.name = str(id)
		l.text = Net.player_name(id)
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_color", Net.player_color(id))
		_names.add_child(l)
	visible = true


func _process(delta: float) -> void:
	if not visible or _seq.is_empty():
		return
	_t += delta
	var spin_time := Game.rules.crowning_time * 0.55
	if _step < _seq.size() and _t >= _next:
		_highlight(_seq[_step])
		Sfx.play("tick", null, 0.0)
		_step += 1
		# ticks slow down as the roulette winds down
		var k := float(_step) / _seq.size()
		_next = _t + lerpf(0.06, 0.45, k * k) * spin_time / 2.5
	if _step >= _seq.size() and _banner.text == "":
		_banner.text = "♛ %s IS THE BOSS! ♛" % Net.player_name(_boss).to_upper()
		_banner.pivot_offset = _banner.size / 2
		_banner.scale = Vector2(2, 2)
		Sfx.play("crown")
		_confetti()
		create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	_banner.position = Vector2(size.x / 2 - _banner.size.x / 2, size.y * 0.25)
	_names.position = Vector2(size.x / 2 - _names.size.x / 2, size.y * 0.6)


func _highlight(id: int) -> void:
	for c in _names.get_children():
		var on: bool = str(id) == c.name
		(c as Label).scale = Vector2(1.3, 1.3) if on else Vector2.ONE
		(c as Label).modulate = Color.WHITE if on else Color(1, 1, 1, 0.35)


## Crowning flourish: a burst of confetti from the top of the screen.
func _confetti() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _boss
	var col := Net.player_color(_boss)
	for i in 40:
		var c := ColorRect.new()
		c.size = Vector2(10, 16)
		c.color = [col, Color(1, 0.85, 0.3), Color.WHITE, col.lightened(0.4)][i % 4]
		c.position = Vector2(size.x / 2 + rng.randf_range(-60, 60), size.y * 0.2)
		c.pivot_offset = c.size / 2
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		var to := c.position + Vector2(rng.randf_range(-size.x * 0.45, size.x * 0.45), rng.randf_range(size.y * 0.3, size.y * 0.8))
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "position", to, rng.randf_range(1.2, 2.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation", rng.randf_range(-12, 12), 2.0)
		tw.tween_property(c, "modulate:a", 0.0, 2.2).set_delay(0.6)
		tw.chain().tween_callback(c.queue_free)
