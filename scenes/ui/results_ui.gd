class_name ResultsUI
extends Control
## Results screen: who won and why, the awards, Party Points so far, and the host's
## Rematch / Lobby buttons.

const REASONS := {
	"boss_bonked": "The Heroes bonked the Boss off the throne!",
	"boss_left": "The Boss fled the throne room.",
	"wipe": "Every Hero is down. Long live the Boss.",
	"doom": "The Doom Clock ran out.",
}

var _title: Label
var _reason: Label
var _awards: VBoxContainer
var _points: Label
var _rematch: Button
var _lobby: Button
var _timer: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.shadowed(UiTheme.box(UiTheme.PANEL, 24, Color(1, 1, 1, 0.1), 30), 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_title = _label(box, 54)
	_title.add_theme_font_override("font", UiTheme.heading_font())
	_title.add_theme_constant_override("outline_size", 10)
	_reason = _label(box, 22)
	_awards = VBoxContainer.new()
	box.add_child(_awards)
	_points = _label(box, 18)
	_timer = _label(box, 14)
	box.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_rematch = Button.new()
	_rematch.text = "Rematch"
	_rematch.custom_minimum_size = Vector2(200, 52)
	_rematch.pressed.connect(func(): Game.start_match())
	row.add_child(_rematch)
	_lobby = Button.new()
	_lobby.text = "Back to lobby"
	_lobby.custom_minimum_size = Vector2(200, 52)
	_lobby.pressed.connect(func(): Game.end_session())
	row.add_child(_lobby)
	Game.match_ended.connect(_show)
	Game.state_entered.connect(func(s, _d): if s != &"RESULTS": visible = false)


func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l


func _show(r: Dictionary) -> void:
	await get_tree().create_timer(Game.rules.finale_moment_time).timeout
	if Game.state != &"RESULTS":
		return
	visible = true
	var heroes_won: bool = r.get("winner", "") == "heroes"
	var local_won := heroes_won != Game.local_is_boss()
	_title.text = ("HEROES WIN!" if heroes_won else "THE BOSS WINS!")
	_title.add_theme_color_override("font_color", Color(0.5, 1, 0.6) if local_won else Color(1, 0.5, 0.45))
	_reason.text = REASONS.get(r.get("reason", ""), "")
	for c in _awards.get_children():
		c.queue_free()
	for a in r.get("awards", []):
		var l := _label(_awards, 20)
		l.text = "%s: %s (%d)" % [a.title, Net.player_name(a.peer), a.value]
		l.add_theme_color_override("font_color", Net.player_color(a.peer).lightened(0.3))
	var pts: Dictionary = r.get("points", {})
	var parts: Array = []
	for id in pts:
		parts.append("%s %d" % [Net.player_name(id), pts[id]])
	_points.text = "Party Points: " + ", ".join(parts)
	_rematch.visible = multiplayer.is_server()
	_lobby.visible = multiplayer.is_server()


func _process(_delta: float) -> void:
	if visible:
		_timer.text = "Back to the lobby in %d" % ceili(Game.time_left()) if Game.state == &"RESULTS" else ""
