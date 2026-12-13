class_name OverseerCamera
extends Camera3D
## The Boss's view of the dungeon: pan, zoom, full-dungeon overview, click to fire
## traps. Its focus point is the Gaze, shown to the Heroes as a ghostly eye.

signal trap_clicked(trap: Trap)

var focus := Vector3.ZERO
var height := 26.0
var bounds := AABB(Vector3(-50, 0, -50), Vector3(100, 4, 100))
var overview := false
var rules: MatchRules
var boss_eggs: Node  ## BossEggs
var _saved_focus := Vector3.ZERO
var _saved_height := 26.0
var _drag := false


func _ready() -> void:
	rules = Tuning.match_rules
	fov = 50.0
	far = 400.0


func activate(dungeon_bounds: AABB, start_focus: Vector3) -> void:
	bounds = dungeon_bounds
	focus = start_focus
	height = 26.0
	overview = false
	current = true
	set_process(true)
	set_process_unhandled_input(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func deactivate() -> void:
	current = false
	set_process(false)
	set_process_unhandled_input(false)


func _process(delta: float) -> void:
	var pan := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := rules.overseer_pan_speed * (height / 26.0)
	if Input.is_action_pressed("sprint"):
		speed *= 2.0
	focus += Vector3(pan.x, 0, pan.y) * speed * delta
	focus.x = clampf(focus.x, bounds.position.x, bounds.end.x)
	focus.z = clampf(focus.z, bounds.position.z, bounds.end.z)
	var target := focus + Vector3(0, height, height * 0.55)
	global_position = global_position.lerp(target, 1.0 - exp(-10.0 * delta))
	look_at(focus + (global_position - target), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("boss_zoom_in"):
		height = clampf(height * 0.85, rules.overseer_min_height, rules.overseer_max_height)
	elif event.is_action_pressed("boss_zoom_out"):
		height = clampf(height * 1.18, rules.overseer_min_height, rules.overseer_max_height * 2.0)
	elif event.is_action_pressed("boss_overview"):
		toggle_overview()
	elif event.is_action_pressed("boss_fire"):
		var mouse := get_viewport().get_mouse_position()
		var t := trap_under_mouse(mouse)
		if t:
			trap_clicked.emit(t)
			t.request_fire()
		elif boss_eggs and boss_eggs.selected >= 0:
			var p := floor_under_mouse(mouse)
			var ids: Array = boss_eggs.ids()
			if p != Vector3.INF and boss_eggs.selected < ids.size():
				boss_eggs.request_drop(ids[boss_eggs.selected], p)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		focus -= Vector3(event.relative.x, 0, event.relative.y) * height * 0.0025


func toggle_overview() -> void:
	overview = not overview
	if overview:
		_saved_focus = focus
		_saved_height = height
		focus = bounds.get_center()
		height = maxf(bounds.size.x, bounds.size.z) * 0.95
	else:
		focus = _saved_focus
		height = _saved_height


## The trap whose pick box is under the cursor, or the nearest one on screen within 40 px.
func trap_under_mouse(mouse: Vector2) -> Trap:
	var from := project_ray_origin(mouse)
	var dir := project_ray_normal(mouse)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 500.0, Trap.PICK_LAYER)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider and hit.collider.get_parent() is Trap:
		return hit.collider.get_parent()
	var best: Trap = null
	var best_d := 40.0
	for n in get_tree().get_nodes_in_group(Trap.GROUP):
		var t := n as Trap
		if is_position_behind(t.global_position):
			continue
		var d := unproject_position(t.global_position).distance_to(mouse)
		if d < best_d:
			best_d = d
			best = t
	return best


func floor_under_mouse(mouse: Vector2) -> Vector3:
	var from := project_ray_origin(mouse)
	var q := PhysicsRayQueryParameters3D.create(from, from + project_ray_normal(mouse) * 500.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.normal.y > 0.7:
		return hit.position
	return Vector3.INF
