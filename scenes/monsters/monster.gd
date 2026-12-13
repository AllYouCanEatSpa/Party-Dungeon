class_name Monster
extends CharacterBody3D
## Monster base: NavigationAgent3D plus a state machine
## (idle → chase → attack → stagger). Host simulates; clients interpolate.
## Hatched from Boss eggs or spawned naturally by rooms.

enum State { IDLE, CHASE, ATTACK, STAGGER }

const GROUP := &"monsters"

var def: MonsterDef
var hp := 1
var natural := false
var state: State = State.IDLE
var target: Fuzzy = null
var agent: NavigationAgent3D
var net_pos := Vector3.ZERO
var net_rot_y := 0.0
var sight_radius := 5.0
var last_hit_by := 0
var _timer := 0.0
var _cooldown := 0.0
var _repath := 0.0
var _body: MeshInstance3D
var _mat: StandardMaterial3D
var _flash := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Fuzzy.BONK_GROUP)
	add_to_group(BossSight.EYES_GROUP)
	hp = def.hp
	sight_radius = def.sight_radius
	collision_layer = 1 | (1 << 2)
	var shape := CapsuleShape3D.new()
	shape.radius = def.radius
	shape.height = maxf(def.height, def.radius * 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.height / 2
	add_child(col)
	_body = MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = def.radius
	m.height = shape.height
	_body.mesh = m
	_body.position.y = shape.height / 2
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = def.color
	_mat.emission_enabled = true
	_mat.emission = Color.BLACK
	_body.material_override = _mat
	add_child(_body)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = def.radius * 0.28
		em.height = def.radius * 0.56
		eye.mesh = em
		eye.material_override = GrayBox.material(Color(1, 0.95, 0.4))
		eye.position = Vector3(side * def.radius * 0.4, shape.height * 0.3, -def.radius * 0.85)
		_body.add_child(eye)
	var teeth := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(def.radius * 1.2, def.radius * 0.35, 0.08)
	teeth.mesh = tm
	teeth.rotation_degrees.z = 180
	teeth.material_override = GrayBox.material(Color.WHITE)
	teeth.position = Vector3(0, shape.height * 0.05, -def.radius * 0.95)
	_body.add_child(teeth)
	agent = NavigationAgent3D.new()
	agent.radius = def.radius
	agent.height = shape.height
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = def.attack_range * 0.8
	add_child(agent)
	net_pos = position
	NetUtil.add_host_sync(self, [":net_pos", ":net_rot_y"], 0.05, [":state"])


func is_seeing() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		global_position = global_position.lerp(net_pos, 1.0 - exp(-15.0 * delta))
		rotation.y = lerp_angle(rotation.y, net_rot_y, 1.0 - exp(-15.0 * delta))
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_timer -= delta
	match state:
		State.IDLE:
			_brake(delta)
			target = _find_target(def.aggro_range)
			if target:
				state = State.CHASE
		State.CHASE:
			if not _target_ok(def.give_up_range):
				target = null
				state = State.IDLE
			else:
				var d := _flat_dist(target.global_position)
				if def.ranged and d < def.keep_away:
					_back_off(delta)
				elif def.ranged and d <= def.attack_range and _cooldown > 0.0:
					_brake(delta)
					_face(target.global_position)
				elif d <= def.attack_range and _cooldown <= 0.0:
					state = State.ATTACK
					_timer = def.attack_windup
					_face(target.global_position)
				else:
					_chase(delta)
		State.ATTACK:
			_brake(delta)
			if _timer <= 0.0:
				if def.ranged and _target_ok(def.give_up_range):
					_spit()
				elif _target_ok(def.give_up_range) and _flat_dist(target.global_position) <= def.attack_range * 1.35:
					var dir := (target.global_position - global_position)
					dir.y = 0
					target.take_damage(def.damage, dir.normalized() * def.knockback + Vector3.UP * def.lift, def.id)
				_cooldown = def.attack_cooldown
				state = State.CHASE
		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 12.0 * delta)
			if _timer <= 0.0:
				state = State.CHASE if target else State.IDLE
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	move_and_slide()
	net_pos = global_position
	net_rot_y = rotation.y
	if global_position.y < -30.0:
		queue_free()


## Host: lob a glob at the target, leading it a little.
func _spit() -> void:
	var p := Projectiles.find(get_tree())
	if p == null or target == null:
		return
	var origin := global_position + Vector3.UP * def.height * 0.7
	var aim := target.global_position + Vector3.UP * 0.5 + target.net_vel * 0.25
	var to := aim - origin
	var flat := Vector3(to.x, 0, to.z)
	var t := flat.length() / def.spit_speed
	var vel := flat.normalized() * def.spit_speed + Vector3.UP * (to.y / maxf(t, 0.05) + 3.0 * t)
	p.host_spit(self, origin, vel, def.damage, def.knockback)


func _back_off(delta: float) -> void:
	var away := global_position - target.global_position
	away.y = 0
	var v := away.normalized() * def.speed * 0.8
	velocity.x = move_toward(velocity.x, v.x, 20.0 * delta)
	velocity.z = move_toward(velocity.z, v.z, 20.0 * delta)
	_face(target.global_position)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	var glow := Color.BLACK
	if state == State.ATTACK:
		glow = Color(1, 0.3, 0.1) * 0.8  # windup telegraph
	_mat.emission = glow + Color(1, 1, 1) * _flash
	_body.scale = Vector3.ONE * (1.0 + (0.15 if state == State.ATTACK else 0.0))


func _find_target(range_m: float) -> Fuzzy:
	var best: Fuzzy = null
	var best_d := range_m
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if not _alive_hero(f):
			continue
		var d := _flat_dist(f.global_position)
		if d < best_d and absf(f.global_position.y - global_position.y) < 3.0:
			best_d = d
			best = f
	return best


func _alive_hero(f: Fuzzy) -> bool:
	return is_instance_valid(f) and f.owner_peer != Game.boss_id and f.state != Fuzzy.State.GHOST and f.state != Fuzzy.State.DOWNED


func _target_ok(range_m: float) -> bool:
	return target != null and _alive_hero(target) and _flat_dist(target.global_position) <= range_m


func _chase(delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.25
		agent.target_position = target.global_position
	var next := agent.get_next_path_position()
	var to := next - global_position
	to.y = 0
	if to.length() < 0.05 or NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) == 0:
		to = target.global_position - global_position  # no navmesh (playground/tests): go straight
		to.y = 0
	var dir := to.normalized()
	velocity.x = move_toward(velocity.x, dir.x * def.speed, 30.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * def.speed, 30.0 * delta)
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))


func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 20.0 * delta)


func _face(p: Vector3) -> void:
	var d := p - global_position
	rotation.y = atan2(-d.x, -d.z)


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Host: hit by a bonk or weapon.
func on_bonked(by: Node, impulse: Vector3, damage: int = 1) -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	hp -= maxi(damage, 1)
	if by is Fuzzy:
		last_hit_by = (by as Fuzzy).owner_peer
		if target == null:
			target = by
	NetUtil.broadcast(self, &"_cl_flash")
	if hp <= 0:
		die()
		return
	velocity += impulse * def.knockback_taken_mult
	state = State.STAGGER
	_timer = def.stagger_time


@rpc("authority", "call_local", "unreliable")
func _cl_flash() -> void:
	_flash = 1.0


func die() -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	var rng := RandomNumberGenerator.new()
	var coins := rng.randi_range(def.coins_min, def.coins_max)
	Events.monster_killed.emit(self, last_hit_by)
	Pickup.drop_coins(get_tree(), global_position + Vector3.UP * 0.3, coins)
	Fx.puff(get_tree(), global_position + Vector3.UP * 0.4, def.color)
	queue_free()
