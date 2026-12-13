class_name Fuzzy
extends CharacterBody3D
## A Fuzzy: the round little creature every player controls.
## Simulation runs only on the multiplayer authority (the owning client).
## Anything that pushes a Fuzzy goes through apply_knockback(), so in multiplayer
## it can be sent as an impulse to the owner (plan §2.2).

signal hearts_changed(hearts: int)
signal state_changed(old_state: State, new_state: State)
signal bonked(target: Node)
signal hurt(amount: int)

enum State { NORMAL, TUMBLE, GETUP, DOWNED, CARRIED, GHOST }

const BONK_GROUP := &"bonkable"   ## nodes with on_bonked(by: Fuzzy, impulse: Vector3)
const GRAB_GROUP := &"grabbable"  ## RigidBody3D props that can be picked up

@export var fur_color: Color = Color(0.95, 0.55, 0.75)

var stats: FuzzyStats
var input := FuzzyInput.new()
var state: State = State.NORMAL
var hearts: int = 3
var stamina: float = 0.0
var exhausted := false
var held: Node3D = null
var carrier: Fuzzy = null

var visual: Node3D
var body_mesh: MeshInstance3D
var _body_mat: StandardMaterial3D

var _invuln := 0.0
var _bonk_cd := 0.0
var _tumble_t := 0.0
var _getup_t := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _regen_delay := 0.0
var _spin_axis := Vector3.RIGHT
var _flash := 0.0
var _squash := 0.0
var _shake := 0.0
var _released_exceptions: Array = []  # [[body, time_left]]
var _pupils: Array[MeshInstance3D] = []
var _pupil_velocity: Array[Vector3] = []


func _ready() -> void:
	if stats == null:
		stats = Tuning.fuzzy
	hearts = stats.hearts
	stamina = stats.stamina_max
	floor_snap_length = 0.3
	_build_body()


# --- Simulation -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if is_multiplayer_authority():
		simulate(delta)


func simulate(delta: float) -> void:
	_tick_timers(delta)
	match state:
		State.NORMAL:
			_locomotion(delta, _ground_speed())
			_handle_actions()
		State.DOWNED:
			_locomotion(delta, stats.downed_crawl_speed, false)
			input.consume_bonk()
			input.consume_grab()
		State.TUMBLE:
			_apply_gravity(delta)
			if is_on_floor():
				var h := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, stats.tumble_ground_friction * delta)
				velocity.x = h.x
				velocity.z = h.z
			if _tumble_t <= 0.0 and is_on_floor():
				_set_state(State.GETUP)
				_getup_t = stats.getup_time
				_shake = 1.0
		State.GETUP:
			_apply_gravity(delta)
			velocity.x = move_toward(velocity.x, 0, stats.ground_accel * delta)
			velocity.z = move_toward(velocity.z, 0, stats.ground_accel * delta)
			if _getup_t <= 0.0:
				_set_state(State.DOWNED if hearts <= 0 else State.NORMAL)
		State.CARRIED:
			velocity = Vector3.ZERO
			if carrier == null or not is_instance_valid(carrier) or carrier.held != self:
				_set_state(State.NORMAL)
			return
		State.GHOST:
			_locomotion(delta, stats.walk_speed)
	move_and_slide()
	_update_held()


func _tick_timers(delta: float) -> void:
	_invuln = maxf(_invuln - delta, 0.0)
	_bonk_cd = maxf(_bonk_cd - delta, 0.0)
	_tumble_t -= delta
	_getup_t -= delta
	_jump_buffer -= delta
	_coyote = stats.coyote_time if is_on_floor() else _coyote - delta
	for e in _released_exceptions.duplicate():
		e[1] -= delta
		if e[1] <= 0.0:
			if is_instance_valid(e[0]):
				remove_collision_exception_with(e[0])
			_released_exceptions.erase(e)


func _ground_speed() -> float:
	var want_sprint := input.sprint and input.move.length() > 0.1 and not exhausted
	var speed := stats.walk_speed
	if want_sprint and stamina > 0.0:
		speed = stats.sprint_speed
		stamina = maxf(stamina - stats.stamina_drain_per_sec * get_physics_process_delta_time(), 0.0)
		_regen_delay = stats.stamina_regen_delay
		if stamina <= 0.0:
			exhausted = true
	else:
		_regen_delay -= get_physics_process_delta_time()
		if _regen_delay <= 0.0:
			stamina = minf(stamina + stats.stamina_regen_per_sec * get_physics_process_delta_time(), stats.stamina_max)
		if exhausted and stamina >= stats.stamina_max * stats.stamina_unlock_fraction:
			exhausted = false
	if held:
		speed *= stats.carry_speed_mult
	return speed


func move_direction() -> Vector3:
	var m := input.move.limit_length(1.0)
	return Basis(Vector3.UP, input.aim_yaw) * Vector3(m.x, 0, -m.y)


func forward() -> Vector3:
	return -global_transform.basis.z


func _locomotion(delta: float, speed: float, can_jump: bool = true) -> void:
	var dir := move_direction()
	var target := dir * speed
	var accel := stats.ground_accel if is_on_floor() else stats.air_accel
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(target, accel * delta)
	velocity.x = h.x
	velocity.z = h.z
	_apply_gravity(delta)
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-stats.turn_speed * delta))
	if input.consume_jump():
		_jump_buffer = stats.jump_buffer_time
	if can_jump and _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = stats.jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_squash = -0.6


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= stats.gravity * delta


func _handle_actions() -> void:
	if input.consume_bonk():
		if held:
			throw_held()
		elif _bonk_cd <= 0.0:
			bonk()
	if input.consume_grab():
		if held:
			drop_held()
		else:
			try_grab()


# --- Bonk -----------------------------------------------------------------------

## Swing in front of the Fuzzy. Returns everything that was hit.
func bonk() -> Array:
	_bonk_cd = stats.bonk_cooldown
	_squash = 0.8
	var hits: Array = []
	var center := global_position + Vector3.UP * stats.height * 0.5 + forward() * stats.bonk_reach
	for collider in _overlap_sphere(center, stats.bonk_radius):
		if collider == self or collider == held:
			continue
		var dir: Vector3 = collider.global_position - global_position
		dir.y = 0
		dir = forward() if dir.length() < 0.01 else dir.normalized()
		var impulse := dir * stats.bonk_knockback + Vector3.UP * stats.bonk_lift
		if collider is Fuzzy:
			(collider as Fuzzy).receive_bonk(self, impulse)
		elif collider.is_in_group(BONK_GROUP) and collider.has_method("on_bonked"):
			collider.on_bonked(self, impulse)
		elif collider is RigidBody3D:
			(collider as RigidBody3D).apply_central_impulse(dir * stats.bonk_prop_impulse * (collider as RigidBody3D).mass + Vector3.UP * stats.bonk_prop_impulse * 0.4)
		else:
			continue
		hits.append(collider)
		bonked.emit(collider)
	return hits


## Bonks between Fuzzies only knock back; they never cost hearts.
func receive_bonk(_by: Fuzzy, impulse: Vector3) -> void:
	apply_knockback(impulse)


func _overlap_sphere(center: Vector3, radius: float) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	var out: Array = []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
		if r.collider and not out.has(r.collider):
			out.append(r.collider)
	return out


# --- Grab & Throw -----------------------------------------------------------------

func try_grab() -> Node3D:
	var center := global_position + Vector3.UP * stats.height * 0.5 + forward() * stats.grab_reach
	var best: Node3D = null
	var best_d := INF
	for c in _overlap_sphere(center, stats.grab_radius):
		if not can_grab(c):
			continue
		var d: float = c.global_position.distance_to(center)
		if d < best_d:
			best_d = d
			best = c
	if best:
		pick_up(best)
	return best


func can_grab(c: Object) -> bool:
	if c is RigidBody3D and (c as Node).is_in_group(GRAB_GROUP):
		return true
	return false


func pick_up(thing: Node3D) -> void:
	held = thing
	add_collision_exception_with(thing)
	if thing is RigidBody3D:
		var rb := thing as RigidBody3D
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
	_update_held()


func hold_point() -> Vector3:
	return global_position + Vector3.UP * (stats.height + stats.hold_height)


func _update_held() -> void:
	if held == null:
		return
	if not is_instance_valid(held):
		held = null
		return
	held.global_position = hold_point()
	held.global_rotation = Vector3(0, rotation.y, 0)


func throw_held() -> void:
	_release(forward() * stats.throw_speed + Vector3.UP * stats.throw_lift)


func drop_held() -> void:
	_release(forward() * stats.drop_speed)


func _release(launch: Vector3) -> void:
	if held == null:
		return
	var thing := held
	held = null
	if is_instance_valid(thing):
		thing.global_position = hold_point() + forward() * 0.3
		if thing is RigidBody3D:
			var rb := thing as RigidBody3D
			rb.freeze = false
			rb.linear_velocity = launch + Vector3(velocity.x, 0, velocity.z)
		_released_exceptions.append([thing, 0.25])


# --- Health & knockback -----------------------------------------------------------

## Push this Fuzzy. Big pushes send it tumbling.
func apply_knockback(impulse: Vector3, force_tumble: bool = false) -> void:
	if state == State.GHOST:
		return
	if state == State.CARRIED:
		_set_state(State.NORMAL)
	velocity += impulse
	if is_on_floor() and velocity.y > 0.0:
		global_position.y += 0.05  # unstick from floor snap
	if (force_tumble or impulse.length() >= stats.tumble_threshold) and state != State.DOWNED:
		_enter_tumble()


func take_damage(amount: int, impulse: Vector3 = Vector3.ZERO) -> void:
	if state == State.GHOST:
		return
	if _invuln > 0.0 or state == State.DOWNED:
		apply_knockback(impulse)
		return
	set_hearts(hearts - amount)
	_invuln = stats.hurt_invuln_time
	_flash = 1.0
	hurt.emit(amount)
	apply_knockback(impulse)
	if hearts <= 0 and state != State.TUMBLE:
		go_downed()


func set_hearts(h: int) -> void:
	hearts = clampi(h, 0, stats.hearts)
	hearts_changed.emit(hearts)


func go_downed() -> void:
	drop_held()
	_set_state(State.DOWNED)


func revive(to_hearts: int = 1) -> void:
	set_hearts(to_hearts)
	_set_state(State.NORMAL)
	_invuln = stats.hurt_invuln_time


func is_invulnerable() -> bool:
	return _invuln > 0.0


func _enter_tumble() -> void:
	drop_held()
	_set_state(State.TUMBLE)
	_tumble_t = stats.tumble_min_time
	_spin_axis = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if _spin_axis == Vector3.ZERO:
		_spin_axis = Vector3.RIGHT


func _set_state(s: State) -> void:
	if s == state:
		return
	var old := state
	state = s
	state_changed.emit(old, s)


# --- Visuals --------------------------------------------------------------------

func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = stats.radius
	shape.height = stats.height
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	col.position.y = stats.height * 0.5
	add_child(col)

	visual = Node3D.new()
	visual.name = "Visual"
	visual.position.y = stats.height * 0.5
	add_child(visual)

	var mesh := CapsuleMesh.new()
	mesh.radius = stats.radius
	mesh.height = stats.height
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	body_mesh.mesh = mesh
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = fur_color
	_body_mat.roughness = 1.0
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.BLACK
	body_mesh.material_override = _body_mat
	visual.add_child(body_mesh)

	for side in [-1.0, 1.0]:
		_add_googly_eye(Vector3(side * stats.radius * 0.42, stats.height * 0.22, -stats.radius * 0.88))


func set_fur_color(c: Color) -> void:
	fur_color = c
	if _body_mat:
		_body_mat.albedo_color = c


func _add_googly_eye(pos: Vector3) -> void:
	var white := MeshInstance3D.new()
	var white_mesh := SphereMesh.new()
	white_mesh.radius = 0.12
	white_mesh.height = 0.24
	white.mesh = white_mesh
	white.material_override = GrayBox.material(Color.WHITE)
	white.position = pos
	visual.add_child(white)

	var pupil := MeshInstance3D.new()
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.055
	pupil_mesh.height = 0.11
	pupil.mesh = pupil_mesh
	pupil.material_override = GrayBox.material(Color(0.05, 0.05, 0.05))
	pupil.position = Vector3(0, 0, -0.085)
	white.add_child(pupil)
	_pupils.append(pupil)
	_pupil_velocity.append(Vector3.ZERO)


func _process(delta: float) -> void:
	_wobble_eyes(delta)
	_animate_body(delta)


func _animate_body(delta: float) -> void:
	if visual == null:
		return
	match state:
		State.TUMBLE:
			visual.rotate(_spin_axis, stats.tumble_spin_speed * delta)
		State.DOWNED:
			visual.rotation = visual.rotation.lerp(Vector3(-1.25, 0, 0), 1.0 - exp(-10 * delta))
			visual.position.y = lerpf(visual.position.y, stats.radius, 1.0 - exp(-10 * delta))
		_:
			visual.quaternion = visual.quaternion.slerp(Quaternion.IDENTITY, 1.0 - exp(-12 * delta))
			visual.position.y = lerpf(visual.position.y, stats.height * 0.5, 1.0 - exp(-12 * delta))
	# squash & stretch, get-up shake
	_squash = lerpf(_squash, 0.0, 1.0 - exp(-10 * delta))
	_shake = maxf(_shake - delta * 2.5, 0.0)
	var wob := sin(Time.get_ticks_msec() * 0.06) * 0.12 * _shake
	visual.scale = Vector3(1.0 + _squash * 0.2 + wob, 1.0 - _squash * 0.2 - wob, 1.0 + _squash * 0.2 + wob)
	# hurt flash, plus blink while invulnerable
	_flash = maxf(_flash - delta * 4.0, 0.0)
	if _body_mat:
		_body_mat.emission = Color(1, 0.2, 0.2) * _flash
	if body_mesh:
		body_mesh.visible = state == State.GHOST or _invuln <= 0.0 or int(Time.get_ticks_msec() / 80) % 2 == 0


## Googly pupils lag behind body motion and swing back, like a spring.
func _wobble_eyes(delta: float) -> void:
	var local_vel := global_transform.basis.inverse() * velocity
	for i in _pupils.size():
		var rest := Vector3(0, -0.02, -0.085)
		var p := _pupils[i].position
		var accel := (rest - p) * 120.0 - _pupil_velocity[i] * 8.0 - local_vel * 0.6
		_pupil_velocity[i] += accel * delta
		p += _pupil_velocity[i] * delta
		var flat := Vector2(p.x, p.y).limit_length(0.05)
		_pupils[i].position = Vector3(flat.x, flat.y, -0.085)
