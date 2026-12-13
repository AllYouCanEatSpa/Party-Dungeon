class_name RadialMenu
extends Control
## The Boss's arena trap menu in the Throne Room: hold Tab, flick the mouse toward a
## trap, let go to spring it. Traps sit around the ring where they are in the room,
## relative to where the camera looks.

const RADIUS := 150.0
const DEADZONE := 30.0

var main: Node
var camera: HeroCamera
var _open := false
var _aim := Vector2.ZERO
var _labels: Dictionary = {}  # trap -> Label
var selected: Trap = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _can_open() -> bool:
	var me: Fuzzy = main.local_fuzzy() if main else null
	return Game.state == &"THRONE" and me != null and me.is_boss_form and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if _open and event is InputEventMouseMotion:
		_aim += (event as InputEventMouseMotion).relative
		_aim = _aim.limit_length(RADIUS)


func _process(_delta: float) -> void:
	var want := Input.is_action_pressed("boss_overview") and _can_open()
	if want and not _open:
		_open = true
		_aim = Vector2.ZERO
		if camera:
			camera.frozen = true
	elif not want and _open:
		_open = false
		if camera:
			camera.frozen = false
		if selected and is_instance_valid(selected) and _aim.length() > DEADZONE:
			selected.request_fire()
		selected = null
	visible = _open
	if _open:
		_update_ring()
	queue_redraw()


func traps() -> Array[Trap]:
	var lvl := main.level as DungeonLevel if main else null
	return lvl.arena_traps if lvl else ([] as Array[Trap])


## Screen-ring direction of a trap, as seen from the Boss with the camera's yaw.
func trap_dir(t: Trap, from: Vector3, yaw: float) -> Vector2:
	var d := t.global_position - from
	var local := Vector3(d.x, 0, d.z).rotated(Vector3.UP, -yaw)
	return Vector2(local.x, local.z).normalized()


func _update_ring() -> void:
	var me: Fuzzy = main.local_fuzzy()
	var yaw := camera.yaw if camera else 0.0
	selected = null
	var best := -2.0
	var aim_dir := _aim.normalized()
	for t in traps():
		if not _labels.has(t):
			var l := Label.new()
			l.add_theme_font_size_override("font_size", 20)
			l.add_theme_constant_override("outline_size", 6)
			add_child(l)
			_labels[t] = l
		var dir := trap_dir(t, me.global_position, yaw)
		var l: Label = _labels[t]
		l.position = size / 2 + dir * RADIUS - Vector2(30, 12)
		l.text = t.def.display_name if t.def.display_name != "" else t.def.id
		var dot := dir.dot(aim_dir)
		if _aim.length() > DEADZONE and dot > best:
			best = dot
			selected = t
	for t in _labels:
		var l: Label = _labels[t]
		var ready: bool = is_instance_valid(t) and t.is_ready()
		l.modulate = Color(1, 0.4, 0.3) if t == selected else (Color.WHITE if ready else Color(0.5, 0.5, 0.5))


func _draw() -> void:
	if not _open:
		return
	var c := size / 2
	draw_arc(c, RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.35), 3.0)
	draw_circle(c, DEADZONE, Color(1, 1, 1, 0.12))
	draw_line(c, c + _aim, Color(1, 0.4, 0.3), 3.0)
