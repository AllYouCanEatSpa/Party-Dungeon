class_name Fuzzy
extends CharacterBody3D
## A Fuzzy: the round little creature every player controls.
## Simulation runs only on the multiplayer authority (the owning client).
## Anything that pushes a Fuzzy goes through apply_knockback(), which in multiplayer
## is sent as an impulse to the owner (plan §2.2). Hearts are owned by the host.
##
## Networking: two synchronizers. "MoveSync" (owner -> everyone, ~20 Hz) carries
## position, facing, velocity and movement state. "StatusSync" (host -> everyone,
## on change) carries hearts.

signal hearts_changed(hearts: int)
signal state_changed(old_state: State, new_state: State)
signal bonked(target: Node)
signal hurt(amount: int)

enum State { NORMAL, TUMBLE, GETUP, DOWNED, CARRIED, GHOST }

const GROUP := &"fuzzies"
const BONK_GROUP := &"bonkable"   ## nodes with on_bonked(by: Fuzzy, impulse: Vector3)
const GRAB_GROUP := &"grabbable"  ## RigidBody3D props that can be picked up

const SYNC_INTERVAL := 0.05  ## 20 Hz movement sync

@export var fur_color: Color = Color(0.95, 0.55, 0.75)
## Peer that controls this Fuzzy. Its node name is str(owner_peer) in multiplayer.
@export var owner_peer: int = 1
@export var display_name: String = ""
## The Boss in the Throne Room: bigger, crowned, lots of hearts, Bonk only.
@export var is_boss_form := false
## Pattern / eyes / hat (Cosmetics), set at spawn
var cosmetics: Dictionary = {}
## A display model only (the menu's dressing room): no physics, groups or network sync.
var preview := false

var stats: FuzzyStats
var input := FuzzyInput.new()
var state: State = State.NORMAL:
	set(v):
		if v != state:
			var old := state
			state = v
			if v == State.GHOST or old == State.GHOST:
				_apply_ghost_look(v == State.GHOST)
			state_changed.emit(old, v)
var hearts: int = 3:
	set(v):
		if v < hearts:
			_flash = 1.0
			_on_hurt_fx()
		hearts = v
		hearts_changed.emit(v)
## Synced movement (written by the owner, read by everyone else)
var net_pos := Vector3.ZERO
var net_rot_y := 0.0
var net_vel := Vector3.ZERO
var carrier_peer := 0
## Held weapon (host-owned, synced to everyone). "" = bare-pawed Bonk.
var weapon_id := "":
	set(v):
		weapon_id = v
		_refresh_weapon_visual()
var weapon_uses := 0
var _weapon_mesh: Node3D
## Owner -> everyone: holding grab (reviving)
var wants_revive := false
## Host-owned Gizmo
var gizmo_id := ""
var gizmo_uses := 0
## Host-owned: ghosts collect energy from orbs and spend it on healing spells
var ghost_energy := 0
var _heal_cd := 0.0
var _last_shot_time := -100.0
var _shot_tokens := 3.0
var _weapon_rest := Vector3.ZERO
var _hat: Node3D
## Owner: slowed by slime
var _slow_t := 0.0
var _slow_mult := 1.0
## Owner + everyone (visual): Brolly open / Pogo springs, seconds left
var brolly_t := 0.0
var pogo_t := 0.0
var _pogo_mult := 1.8
var _brolly_mesh: Node3D
## Host: Hush Hat (seconds left): no noise, voice included
var hush_t := 0.0
## Host: what last hurt this Fuzzy (for the match log)
var last_damage_cause := ""
var stamina: float = 0.0
var exhausted := false
var held: Node3D = null

var visual: Node3D
var name_tag: Label3D
var move_sync: MultiplayerSynchronizer
var status_sync: MultiplayerSynchronizer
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
var _flying_off := false
var _pupils: Array[MeshInstance3D] = []
var _pupil_velocity: Array[Vector3] = []


func _ready() -> void:
	if stats == null:
		stats = Tuning.fuzzy
	if is_boss_form:
		stats = stats.duplicate()
		stats.hearts = Tuning.scaling.pick(Tuning.scaling.boss_health, Game.hero_ids().size()) + BossPerks.extra_boss_hearts(Game.boss_perk)
		stats.hurt_invuln_time = Game.rules.boss_hurt_invuln
		stats.tumble_threshold = 999.0
		stats.height *= Game.rules.boss_form_scale
		stats.radius *= Game.rules.boss_form_scale
		stats.bonk_reach *= Game.rules.boss_form_scale
		stats.bonk_radius *= Game.rules.boss_form_scale
	hearts = stats.hearts
	stamina = stats.stamina_max
	floor_snap_length = 0.3
	if preview:
		set_physics_process(false)
		_build_body()
		(get_node("Collision") as CollisionShape3D).disabled = true
		return
	add_to_group(GROUP)
	net_pos = position
	net_rot_y = rotation.y
	set_multiplayer_authority(owner_peer, false)
	_build_body()
	_build_sync()


func _build_sync() -> void:
	var mc := SceneReplicationConfig.new()
	for prop in [":net_pos", ":net_rot_y", ":net_vel"]:
		mc.add_property(NodePath(prop))
		mc.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop in [":state", ":carrier_peer", ":wants_revive"]:
		mc.add_property(NodePath(prop))
		mc.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	move_sync = MultiplayerSynchronizer.new()
	move_sync.name = "MoveSync"
	move_sync.replication_config = mc
	move_sync.replication_interval = SYNC_INTERVAL
	move_sync.delta_interval = SYNC_INTERVAL
	move_sync.set_multiplayer_authority(owner_peer)
	add_child(move_sync)

	var sc := SceneReplicationConfig.new()
	for prop in [":hearts", ":weapon_id", ":weapon_uses", ":gizmo_id", ":gizmo_uses", ":ghost_energy"]:
		sc.add_property(NodePath(prop))
		sc.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	status_sync = MultiplayerSynchronizer.new()
	status_sync.name = "StatusSync"
	status_sync.replication_config = sc
	status_sync.set_multiplayer_authority(1)
	add_child(status_sync)


func is_local() -> bool:
	return owner_peer == multiplayer.get_unique_id()


func carrier_node() -> Fuzzy:
	if carrier_peer == 0 or get_parent() == null:
		return null
	return get_parent().get_node_or_null(str(carrier_peer)) as Fuzzy


# --- Simulation -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if is_multiplayer_authority():
		wants_revive = input.grab_held and held == null and state == State.NORMAL
		if input.consume_ping() and not is_boss_form:
			Pings.ping(get_tree(), global_position + forward() * 2.5, owner_peer)
		simulate(delta)
		net_pos = global_position
		net_rot_y = rotation.y
		net_vel = velocity
	else:
		# the host decides damage for every Fuzzy, so it runs the hurt timer for all
		_invuln = maxf(_invuln - delta, 0.0)
		_heal_cd = maxf(_heal_cd - delta, 0.0)
		_follow_network(delta)


## Remote Fuzzies glide toward the last synced position, extrapolating a little
## with the synced velocity, so 20 Hz updates don't look choppy.
func _follow_network(delta: float) -> void:
	var c := carrier_node()
	if state == State.CARRIED and c:
		global_position = c.hold_point()
		return
	velocity = net_vel
	var goal := net_pos + net_vel * SYNC_INTERVAL
	if global_position.distance_to(goal) > 1.5:
		global_position = net_pos  # teleport / respawn: jump, never sweep through others
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-15.0 * delta))
	rotation.y = lerp_angle(rotation.y, net_rot_y, 1.0 - exp(-15.0 * delta))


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
			var c := carrier_node()
			if c == null:
				_set_state(State.NORMAL)
				carrier_peer = 0
				return
			global_position = c.hold_point()
			rotation.y = c.rotation.y
			if input.consume_jump():
				wiggle_free()
			return
		State.GHOST:
			_locomotion(delta, stats.walk_speed)
			# ghosts can't use items: Bonk casts a healing spell instead
			if input.consume_bonk():
				Net.send(1, self, &"_srv_ghost_heal", [])
			input.consume_grab()
			input.consume_gizmo()
	move_and_slide()
	_update_held()


func _tick_timers(delta: float) -> void:
	_slow_t = maxf(_slow_t - delta, 0.0)
	_invuln = maxf(_invuln - delta, 0.0)
	_heal_cd = maxf(_heal_cd - delta, 0.0)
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
	if _slow_t > 0.0:
		speed *= _slow_mult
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
		velocity.y = stats.jump_velocity * (_pogo_mult if pogo_t > 0.0 else 1.0) * (0.6 if _slow_t > 0.0 else 1.0)
		_jump_buffer = 0.0
		_coyote = 0.0
		_squash = -0.6
		Sfx.play("jump", global_position)
		make_noise(0.4)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= stats.gravity * delta
		if brolly_t > 0.0 and velocity.y < -2.5:
			velocity.y = -2.5  # the Brolly floats you down


func _handle_actions() -> void:
	var w := weapon()
	if w and w.is_ranged() and not is_boss_form:
		var pulled := input.consume_bonk()
		if held:
			if pulled:
				throw_held()
		elif (pulled or (w.auto_fire and input.bonk_held)) and _bonk_cd <= 0.0:
			fire()
	elif input.consume_bonk():
		if held:
			throw_held()
		elif _bonk_cd <= 0.0:
			bonk()
	if input.consume_gizmo() and gizmo_id != "":
		Net.send(1, self, &"_srv_use_gizmo", [])
	if input.consume_grab():
		if is_boss_form:
			return
		if held:
			drop_held()
		elif try_grab() == null:
			try_interact()


# --- Bonk -----------------------------------------------------------------------

## Swing in front of the Fuzzy. Returns everything that was hit.
func weapon() -> WeaponDef:
	return Tuning.weapon_def(weapon_id) if weapon_id != "" else null


func bonk() -> Array:
	var w := weapon()
	_bonk_cd = w.cooldown if w else stats.bonk_cooldown
	_squash = 0.8
	if look_parts:
		look_parts.punch()
	Sfx.play("bonk", global_position)
	make_noise(0.7)
	if _weapon_mesh:
		var tw := create_tween()
		tw.tween_property(_weapon_mesh, "rotation:x", -1.6, 0.08)
		tw.tween_property(_weapon_mesh, "rotation:x", 0.0, 0.2)
	var hits: Array = []
	var reach := w.reach if w else stats.bonk_reach
	var radius := w.radius if w else stats.bonk_radius
	var center := global_position + Vector3.UP * stats.height * 0.5 + forward() * reach
	for collider in _overlap_sphere(center, radius):
		if collider == self or collider == held:
			continue
		var dir: Vector3 = collider.global_position - global_position
		dir.y = 0
		dir = forward() if dir.length() < 0.01 else dir.normalized()
		var impulse := dir * (w.knockback if w else stats.bonk_knockback) + Vector3.UP * (w.lift if w else stats.bonk_lift)
		if not (collider is Fuzzy or collider is RigidBody3D or collider.is_in_group(BONK_GROUP)):
			continue
		Net.send(1, self, &"_srv_bonk", [collider.get_path(), impulse])
		hits.append(collider)
		bonked.emit(collider)
	return hits


## Owner: shoot the ranged weapon. The host makes the actual shots.
func fire() -> void:
	var w := weapon()
	if w == null or not w.is_ranged():
		return
	_bonk_cd = w.cooldown
	make_noise(0.6 if w.shape == WeaponDef.Shape.BOW or w.shape == WeaponDef.Shape.CROSSBOW else 1.0)
	if _weapon_mesh:
		var tw := create_tween()
		tw.tween_property(_weapon_mesh, "position:z", _weapon_rest.z + 0.12, 0.03)
		tw.tween_property(_weapon_mesh, "position:z", _weapon_rest.z, 0.08)
	var origin := global_position + Vector3.UP * stats.height * 0.55 + forward() * (stats.radius + 0.25)
	var dir := Projectiles.aim_dir(get_tree(), self, w, origin)
	Net.send(1, self, &"_srv_fire", [origin, dir, randi()])


@rpc("any_peer", "reliable")
func _srv_fire(origin: Vector3, dir: Vector3, seed_value: int) -> void:
	if not multiplayer.is_server() or not _sender_owns_me() or state != State.NORMAL:
		return
	var w := weapon()
	var p := Projectiles.find(get_tree())
	if w == null or not w.is_ranged() or p == null or weapon_uses <= 0:
		return
	# rate limit with a little burst allowance, so packets bunched up by the
	# network still count but nobody fires faster than the weapon allows
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	_shot_tokens = minf(_shot_tokens + (now - _last_shot_time) / maxf(w.cooldown, 0.01), 3.0)
	_last_shot_time = now
	if _shot_tokens < 1.0:
		return
	_shot_tokens -= 1.0
	if origin.distance_to(global_position) > 3.0:
		origin = global_position + Vector3.UP * stats.height * 0.55
	p.host_fire(self, w, origin, dir.normalized(), seed_value)
	weapon_uses -= 1
	if weapon_uses <= 0:
		weapon_id = ""
		Fx.puff(get_tree(), global_position + Vector3.UP, w.color)


## Host resolves a bonk: Fuzzies get knocked back (never hurt), props get shoved,
## bonkables (eggs, ...) get on_bonked().
@rpc("any_peer", "reliable")
func _srv_bonk(target_path: NodePath, impulse: Vector3) -> void:
	if not multiplayer.is_server() or not _sender_owns_me():
		return
	var target := get_node_or_null(target_path) as Node3D
	if target == null or target.global_position.distance_to(global_position) > 5.0:
		return
	var w := weapon()
	impulse = impulse.limit_length((w.knockback if w else stats.bonk_knockback) * 2.0)
	if target is Fuzzy:
		var tf := target as Fuzzy
		if tf.is_boss_form:
			tf.take_damage(w.damage if w else 1, impulse * 0.2, "hero:%d" % owner_peer)
			Events.boss_hit.emit(owner_peer, w.damage if w else 1)
		elif is_boss_form:
			tf.take_damage(Game.rules.boss_bonk_damage, impulse * 1.5, "boss")
		else:
			tf.apply_knockback(impulse)
	elif target.is_in_group(BONK_GROUP) and target.has_method("on_bonked"):
		target.on_bonked(self, impulse, w.damage if w else 1)
		if w:
			weapon_uses -= 1
			if weapon_uses <= 0:
				weapon_id = ""
				Fx.puff(get_tree(), global_position + Vector3.UP, w.color)
	elif target is RigidBody3D:
		var rb := target as RigidBody3D
		var flat := Vector3(impulse.x, 0, impulse.z).normalized()
		rb.apply_central_impulse((flat + Vector3.UP * 0.4) * stats.bonk_prop_impulse * rb.mass)


func _sender_owns_me() -> bool:
	var sender := multiplayer.get_remote_sender_id()
	return sender == 0 or sender == owner_peer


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
# The owner picks a target and asks the host. The host validates and answers the
# owner (and, for a Fuzzy, tells the carried Fuzzy's owner). Props are positioned by
# the host; a carried Fuzzy positions itself under its carrier.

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
		Net.send(1, self, &"_srv_grab", [best.get_path()])
	return best


func can_grab(c: Object) -> bool:
	if c is Fuzzy:
		var f := c as Fuzzy
		return f != self and f.state == State.NORMAL and f.carrier_peer == 0 and held != f
	if c is RigidBody3D and (c as Node).is_in_group(GRAB_GROUP):
		return c.get("holder") == null
	return false


@rpc("any_peer", "reliable")
func _srv_grab(path: NodePath) -> void:
	if not multiplayer.is_server() or not _sender_owns_me() or held != null:
		return
	var thing := get_node_or_null(path) as Node3D
	if thing == null or not can_grab(thing) or thing.global_position.distance_to(global_position) > 3.5:
		return
	if thing is Fuzzy:
		var f := thing as Fuzzy
		Net.send(f.owner_peer, f, &"_own_set_carried", [owner_peer])
	else:
		thing.set("holder", self)
	Net.send(owner_peer, self, &"_own_grab_ok", [path])
	if owner_peer != Net.my_id():
		held = thing  # host-side copy so the host can position props


@rpc("any_peer", "call_remote", "reliable")
func _own_grab_ok(path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	held = get_node_or_null(path) as Node3D
	if held:
		add_collision_exception_with(held)
		if held is RigidBody3D:
			(held as RigidBody3D).freeze = true


## Kept for single-player helpers and tests: pick up directly (host/offline only).
func pick_up(thing: Node3D) -> void:
	Net.send(1, self, &"_srv_grab", [thing.get_path()])


func hold_point() -> Vector3:
	return global_position + Vector3.UP * (stats.height + stats.hold_height)


func _update_held() -> void:
	if held == null:
		return
	if not is_instance_valid(held):
		held = null
		return
	if held is Fuzzy:
		return  # the carried Fuzzy follows us itself
	held.global_position = hold_point()
	held.global_rotation = Vector3(0, rotation.y, 0)


func throw_held() -> void:
	make_noise(0.6)
	_release(forward() * stats.throw_speed + Vector3.UP * stats.throw_lift)


func drop_held() -> void:
	_release(forward() * stats.drop_speed)


func _release(launch: Vector3) -> void:
	if held == null:
		return
	var thing := held
	held = null
	if is_instance_valid(thing):
		_released_exceptions.append([thing, 0.3])
		Net.send(1, self, &"_srv_release", [thing.get_path(), launch + Vector3(velocity.x, 0, velocity.z), hold_point() + forward() * 0.3])


@rpc("any_peer", "reliable")
func _srv_release(path: NodePath, launch: Vector3, from: Vector3) -> void:
	if not multiplayer.is_server() or not _sender_owns_me():
		return
	if owner_peer != Net.my_id():
		held = null
	var thing := get_node_or_null(path) as Node3D
	if thing == null:
		return
	launch = launch.limit_length(stats.throw_speed * 2.5)
	if thing is Fuzzy:
		var f := thing as Fuzzy
		if f.carrier_peer == owner_peer:
			Net.send(f.owner_peer, f, &"_own_thrown", [launch, from])
	elif thing is RigidBody3D:
		thing.set("holder", null)
		var rb := thing as RigidBody3D
		rb.global_position = from
		rb.freeze = false
		rb.linear_velocity = launch


@rpc("any_peer", "call_remote", "reliable")
func _own_set_carried(by_peer: int) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	drop_held()
	carrier_peer = by_peer
	_set_state(State.CARRIED)


@rpc("any_peer", "call_remote", "reliable")
func _own_thrown(launch: Vector3, from: Vector3) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	carrier_peer = 0
	_set_state(State.NORMAL)
	global_position = from
	velocity = Vector3.ZERO
	apply_knockback(launch, true)


## Carried Fuzzy breaks free (jump).
func wiggle_free() -> void:
	var c := carrier_node()
	carrier_peer = 0
	_set_state(State.NORMAL)
	velocity = Vector3.UP * stats.jump_velocity * 0.6
	if c:
		Net.send(1, self, &"_srv_wiggled_free", [c.owner_peer])


@rpc("any_peer", "reliable")
func _srv_wiggled_free(from_peer: int) -> void:
	if not multiplayer.is_server() or not _sender_owns_me():
		return
	var c := get_parent().get_node_or_null(str(from_peer)) as Fuzzy if get_parent() else null
	if c:
		Net.send(c.owner_peer, c, &"_own_release_held", [])


@rpc("any_peer", "call_remote", "reliable")
func _own_release_held() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	held = null


# --- Weapons & interaction ----------------------------------------------------------

## Host: put a weapon in this Fuzzy's paws (replaces the old one).
func equip_weapon(id: String) -> void:
	if not multiplayer.is_server():
		return
	var def := Tuning.weapon_def(id)
	if def == null or state == State.GHOST:
		return
	weapon_id = id
	weapon_uses = def.durability


func _refresh_weapon_visual() -> void:
	if _weapon_mesh:
		_weapon_mesh.queue_free()
		_weapon_mesh = null
	var def := Tuning.weapon_def(weapon_id) if weapon_id != "" else null
	if def == null or visual == null:
		return
	_weapon_mesh = WeaponVisual.build(def)
	_weapon_rest = Vector3(stats.radius + 0.1, 0.0, -0.15)
	if def.shape == WeaponDef.Shape.ROCKET_POD:
		_weapon_rest = Vector3(stats.radius * 0.7, stats.height * 0.45, 0.1)  # on the shoulder
	_weapon_mesh.position = _weapon_rest
	visual.add_child(_weapon_mesh)


## Grab button with nothing to pick up: open a chest, take a weapon, visit the shop.
func try_interact() -> Node3D:
	var front := global_position + forward() * 0.8
	var best: Node3D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group(Pickup.INTERACT_GROUP):
		var node := n as Node3D
		var limit: float = node.get("interact_range") if node.get("interact_range") != null else 2.0
		var d := node.global_position.distance_to(front)
		if d < limit and d < best_d:
			best_d = d
			best = node
	if best:
		Net.send(1, self, &"_srv_interact", [best.get_path()])
	return best


@rpc("any_peer", "reliable")
func _srv_interact(path: NodePath) -> void:
	if not multiplayer.is_server() or not _sender_owns_me():
		return
	var node := get_node_or_null(path) as Node3D
	if node and node.has_method("interact") and node.global_position.distance_to(global_position) < 6.0:
		node.interact(self)


# --- Noise (feeds Boss Sight) -------------------------------------------------------

## Owner side: tell the host this Fuzzy just did something loud (0..1).
func make_noise(loudness: float) -> void:
	if is_multiplayer_authority():
		Net.send(1, self, &"_srv_noise", [loudness])


@rpc("any_peer", "unreliable")
func _srv_noise(loudness: float) -> void:
	if multiplayer.is_server() and _sender_owns_me() and hush_t <= 0.0:
		Events.fuzzy_noise.emit(self, clampf(loudness, 0.0, 1.0))


## Host only: move this Fuzzy (respawns, trapdoors, campfire...).
func teleport_to(pos: Vector3, yaw: float) -> void:
	if multiplayer.is_server():
		Net.send(owner_peer, self, &"_own_debug", ["teleport", [pos, yaw]])


# --- Health & knockback -----------------------------------------------------------

## Push this Fuzzy. Big pushes send it tumbling. Routed to the owning peer.
func apply_knockback(impulse: Vector3, force_tumble: bool = false) -> void:
	if is_multiplayer_authority():
		_own_knockback(impulse, force_tumble)
	elif multiplayer.is_server() and Net.is_online():
		_own_knockback.rpc_id(owner_peer, impulse, force_tumble)


@rpc("any_peer", "call_remote", "reliable")
func _own_knockback(impulse: Vector3, force_tumble: bool = false) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if state == State.GHOST:
		return
	if state == State.CARRIED:
		carrier_peer = 0
		_set_state(State.NORMAL)
	velocity += impulse
	if is_on_floor() and velocity.y > 0.0:
		global_position.y += 0.05  # unstick from floor snap
	if (force_tumble or impulse.length() >= stats.tumble_threshold) and state != State.DOWNED:
		_enter_tumble()


## Host only: lose hearts and get knocked back. At 0 hearts the Fuzzy goes down
## (the Boss form doesn't go down: the match ends).
func take_damage(amount: int, impulse: Vector3 = Vector3.ZERO, cause: String = "") -> void:
	if not multiplayer.is_server() or state == State.GHOST:
		return
	if _invuln > 0.0 or state == State.DOWNED:
		apply_knockback(impulse)
		return
	set_hearts(hearts - amount)
	_invuln = stats.hurt_invuln_time
	last_damage_cause = cause
	hurt.emit(amount)
	apply_knockback(impulse)
	if hearts <= 0 and not is_boss_form:
		Events.hero_downed.emit(self, cause)
		Net.send(owner_peer, self, &"_own_go_downed", [])


func set_hearts(h: int) -> void:
	hearts = clampi(h, 0, stats.hearts)


@rpc("any_peer", "call_remote", "reliable")
func _own_go_downed() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	go_downed()


func go_downed() -> void:
	drop_held()
	if state != State.TUMBLE:
		_set_state(State.DOWNED)


## Host only.
func revive(to_hearts: int = 1) -> void:
	if not multiplayer.is_server():
		return
	set_hearts(to_hearts)
	_invuln = stats.hurt_invuln_time
	Net.send(owner_peer, self, &"_own_revived", [])


@rpc("any_peer", "call_remote", "reliable")
func _own_revived() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	_invuln = stats.hurt_invuln_time
	_set_state(State.NORMAL)


# --- Emotes -------------------------------------------------------------------------

const EMOTES := ["*waves*", "HAHAHA", "COME AT ME", "*dances*", "*sobs*", "<3"]

var _emote_label: Label3D
var _emote_t := 0.0


## Owner: show an emote bubble to everyone.
func emote(i: int) -> void:
	if not is_multiplayer_authority() or i < 0 or i >= EMOTES.size():
		return
	if Net.is_online():
		_cl_emote.rpc(i)
	else:
		_cl_emote(i)
	if i == 1:
		make_noise(0.9)  # laughing is loud


@rpc("any_peer", "call_local", "reliable")
func _cl_emote(i: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != owner_peer and sender != multiplayer.get_unique_id():
		return
	if i < 0 or i >= EMOTES.size() or visual == null:
		return
	if _emote_label == null:
		_emote_label = Label3D.new()
		_emote_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_emote_label.fixed_size = true
		_emote_label.pixel_size = 0.0014
		_emote_label.font_size = 40
		_emote_label.outline_size = 10
		_emote_label.position.y = stats.height * 0.5 + 0.75
		visual.add_child(_emote_label)
	_emote_label.text = EMOTES[i]
	_emote_label.modulate = Color.WHITE
	_emote_label.visible = true
	_emote_t = 2.2
	_squash = 1.25
	Events.emote.emit(self, i)


## Host: the Boss form throws a Tantrum (faster, angrier).
func start_tantrum(speed_mult: float) -> void:
	if multiplayer.is_server():
		Net.send(owner_peer, self, &"_own_tantrum", [speed_mult])


@rpc("any_peer", "call_remote", "reliable")
func _own_tantrum(speed_mult: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	stats = stats.duplicate()
	stats.walk_speed *= speed_mult
	stats.sprint_speed *= speed_mult


## Everyone: tint the Boss red for the Tantrum.
func tantrum_look() -> void:
	if _body_mat:
		_body_mat.albedo_color = fur_color.lerp(Color(1, 0.15, 0.1), 0.45)
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(0.6, 0.05, 0.0)


## Host only: bleed-out finished. Ghosts lose their items.
func make_ghost() -> void:
	if multiplayer.is_server():
		set_hearts(0)
		weapon_id = ""
		weapon_uses = 0
		gizmo_id = ""
		gizmo_uses = 0
		ghost_energy = 0
		Net.send(owner_peer, self, &"_own_ghost", [])


## Host: a ghost touched an energy orb.
func add_ghost_energy(amount: int) -> void:
	if multiplayer.is_server():
		ghost_energy = clampi(ghost_energy + amount, 0, Game.rules.ghost_energy_max)


## The living Hero a ghost's healing spell would land on: the closest one in range
## that is missing hearts, preferring whoever is in front.
func heal_target() -> Fuzzy:
	var best: Fuzzy = null
	var best_score := INF
	for n in get_tree().get_nodes_in_group(GROUP):
		var f := n as Fuzzy
		if f == self or f.is_boss_form or f.owner_peer == Game.boss_id or f.state == State.GHOST or f.state == State.DOWNED:
			continue
		if f.hearts >= f.stats.hearts:
			continue
		var to := f.global_position - global_position
		var d := to.length()
		if d > Game.rules.ghost_heal_range:
			continue
		var score := d - forward().dot(to.normalized())
		if score < best_score:
			best_score = score
			best = f
	return best


@rpc("any_peer", "reliable")
func _srv_ghost_heal() -> void:
	if not multiplayer.is_server() or not _sender_owns_me() or state != State.GHOST:
		return
	if _heal_cd > 0.0 or ghost_energy < Game.rules.ghost_heal_cost:
		return
	var t := heal_target()
	if t == null:
		return
	ghost_energy -= Game.rules.ghost_heal_cost
	_heal_cd = Game.rules.ghost_heal_cooldown
	t.set_hearts(t.hearts + 1)
	Events.ghost_healed.emit(self, t)
	Fx.puff(get_tree(), t.global_position + Vector3.UP, Color(0.6, 1, 0.8))


@rpc("any_peer", "call_remote", "reliable")
func _own_ghost() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	drop_held()
	carrier_peer = 0
	_set_state(State.GHOST)


func _apply_ghost_look(on: bool) -> void:
	if _body_mat == null:
		return
	_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED
	_body_mat.albedo_color = Color(fur_color, 0.35) if on else fur_color
	if look_parts:
		look_parts.set_ghost(on, fur_color)
	for s in fur_shells:
		s.visible = not on
	# ghosts drift through teammates and monsters but still walk on floors
	collision_layer = 0 if on else 1
	if _weapon_mesh:
		_weapon_mesh.visible = not on


# --- Gizmos -------------------------------------------------------------------------

## Everyone: a movement Gizmo kicks in (Brolly open, Pogo springs on).
@rpc("authority", "call_local", "reliable")
func _cl_buff(effect: int, duration: float, amount: float) -> void:
	match effect:
		GizmoDef.Effect.BROLLY:
			brolly_t = duration
			_show_brolly(true)
		GizmoDef.Effect.POGO:
			pogo_t = duration
			_pogo_mult = amount if amount > 1.0 else 1.8


## Host: an open Brolly stops spit coming at the front of this Fuzzy.
func brolly_blocks(shot_dir: Vector3) -> bool:
	return brolly_t > 0.0 and shot_dir.dot(forward()) < -0.2


## Host: slime and similar. The owner moves, so it applies the slow.
func apply_slow(mult: float, seconds: float) -> void:
	if not multiplayer.is_server():
		return
	if is_multiplayer_authority():
		_own_slow(mult, seconds)
	elif Net.is_online():
		_own_slow.rpc_id(owner_peer, mult, seconds)


@rpc("any_peer", "call_remote", "reliable")
func _own_slow(mult: float, seconds: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	_slow_mult = mult
	_slow_t = maxf(_slow_t, seconds)


func is_slowed() -> bool:
	return _slow_t > 0.0


func _show_brolly(on: bool) -> void:
	if on and _brolly_mesh == null and visual:
		_brolly_mesh = Node3D.new()
		var canopy := MeshInstance3D.new()
		var c := SphereMesh.new()
		c.radius = 0.75
		c.height = 0.5
		c.is_hemisphere = true
		canopy.mesh = c
		canopy.material_override = GrayBox.material(Color(0.95, 0.3, 0.4))
		canopy.position = Vector3(0, stats.height * 0.5 + 0.45, -0.25)
		canopy.rotation.x = -0.35
		_brolly_mesh.add_child(canopy)
		visual.add_child(_brolly_mesh)
	elif not on and _brolly_mesh:
		_brolly_mesh.queue_free()
		_brolly_mesh = null


## Host: give this Fuzzy a Gizmo from the rack.
func equip_gizmo(id: String) -> void:
	var def := Tuning.gizmo_def(id)
	if multiplayer.is_server() and def and state != State.GHOST:
		gizmo_id = id
		gizmo_uses = def.uses


@rpc("any_peer", "reliable")
func _srv_use_gizmo() -> void:
	if not multiplayer.is_server() or not _sender_owns_me() or gizmo_uses <= 0:
		return
	if state != State.NORMAL:
		return
	var def := Tuning.gizmo_def(gizmo_id)
	if def == null:
		return
	var used := false
	match def.effect:
		GizmoDef.Effect.CORK:
			var best: Egg = null
			var best_d := def.radius
			for e in get_tree().get_nodes_in_group(&"eggs"):
				var d := (e as Node3D).global_position.distance_to(global_position + forward() * 0.8)
				if d < best_d:
					best_d = d
					best = e
			if best:
				best.cork(def.duration)
				used = true
		GizmoDef.Effect.LANTERN:
			Pings.lantern(get_tree(), global_position, def.radius, def.duration)
			used = true
		GizmoDef.Effect.BROLLY, GizmoDef.Effect.POGO:
			NetUtil.broadcast(self, &"_cl_buff", [def.effect, def.duration, def.radius])
			used = true
		GizmoDef.Effect.HUSH:
			hush_t = def.duration
			Fx.puff(get_tree(), global_position + Vector3.UP * 1.4, def.color)
			used = true
		GizmoDef.Effect.SMOKE:
			var main := GameMain.find(get_tree())
			if main:
				main.boss_sight.add_smoke(global_position, def.radius, def.duration)
			used = true
	if used:
		gizmo_uses -= 1
		if gizmo_uses <= 0:
			gizmo_id = ""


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
	state = s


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

	var mesh := FuzzyLook.body_mesh(stats.radius, stats.height)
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
	_add_fur(mesh)
	look_parts = FuzzyLook.new()
	look_parts.build(body_mesh, _body_mat, fur_color, stats.radius, stats.height, is_boss_form)

	var look := Cosmetics.sanitize(cosmetics)
	Cosmetics.add_pattern(visual, look.pattern, stats.radius, stats.height, fur_color)
	var eye_r := stats.radius * 0.3
	for side in [-1.0, 1.0]:
		var eye := _add_googly_eye(Vector3(side * stats.radius * 0.36, stats.height * 0.24, -stats.radius * 0.8), eye_r)
		Cosmetics.add_eye_style(eye, look.eyes, side)
	if not is_boss_form:
		_hat = Cosmetics.add_hat(visual, look.hat, stats.height * 0.5 - 0.04, fur_color)

	if is_boss_form:
		visual.add_child(_boss_crown(stats.radius, stats.height * 0.5 - 0.02))

	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.text = display_name
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.no_depth_test = true
	name_tag.fixed_size = true
	name_tag.pixel_size = 0.0012
	name_tag.font_size = 28
	name_tag.outline_size = 8
	name_tag.position.y = stats.height + 0.45
	name_tag.visible = display_name != "" and not is_local()
	add_child(name_tag)


## A chunky gold crown with points and gems for the Boss form.
static func _boss_crown(r: float, top: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Crown"
	root.position.y = top
	var gold := Art.shiny(Art.GOLD, 0.25)
	Art.cyl(root, r * 0.62, r * 0.56, r * 0.3, Vector3(0, r * 0.12, 0), gold, Vector3.ZERO, 16)
	Art.torus(root, r * 0.52, r * 0.64, Vector3(0, 0.0, 0), gold)
	for k in 6:
		var a := TAU * k / 6.0
		var at := Vector3(cos(a) * r * 0.56, r * 0.42, sin(a) * r * 0.56)
		Art.cyl(root, 0.0, r * 0.14, r * 0.4, at, gold, Vector3.ZERO, 4)
		Art.ball(root, r * 0.07, at + Vector3(0, r * 0.22, 0), gold)
		var gem: Color = [Color(1.0, 0.2, 0.3), Color(0.3, 0.6, 1.0), Color(0.4, 1.0, 0.5)][k % 3]
		Art.ball(root, r * 0.08, Vector3(cos(a + 0.52) * r * 0.6, r * 0.12, sin(a + 0.52) * r * 0.6), Art.lit(gem, 1.2, 0.1))
	Art.ball(root, r * 0.5, Vector3(0, r * 0.15, 0), Art.mat(&"fabric", Color(0.6, 0.1, 0.2), false), Vector3(1, 0.7, 1))
	return root


func set_fur_color(c: Color) -> void:
	fur_color = c
	if look_parts:
		look_parts.set_color(c)
	if _body_mat:
		_body_mat.albedo_color = c
	for s in fur_shells:
		s.set_instance_shader_parameter(&"fur_color", c)


# --- Fur and juice (Phase 10 placeholders) --------------------------------------------

const FUR_SHELLS := 12
static var _fur_material: ShaderMaterial
## Off = flat bodies (cheaper). Phase 11 settings flip this.
static var fur_enabled := true
var fur_shells: Array[MeshInstance3D] = []
var look_parts: FuzzyLook
var _hitstop := 0.0
var _eye_r := 0.12
var _anim_t := 0.0


func _add_fur(mesh: Mesh) -> void:
	if not fur_enabled:
		return
	if _fur_material == null:
		_fur_material = ShaderMaterial.new()
		_fur_material.shader = load("res://shaders/fur_shell.gdshader")
	for i in FUR_SHELLS:
		var s := MeshInstance3D.new()
		s.name = "Fur%d" % i
		s.mesh = mesh
		s.material_override = _fur_material
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.set_instance_shader_parameter(&"fur_color", fur_color)
		s.set_instance_shader_parameter(&"shell_h", float(i + 1) / FUR_SHELLS)
		body_mesh.add_child(s)
		fur_shells.append(s)


## Everyone: a hit lands on this Fuzzy (hearts went down).
func _on_hurt_fx() -> void:
	if not is_inside_tree():
		return
	_hitstop = 0.08
	Sfx.play("hurt", global_position)
	Fx.stars_local(self, global_position + Vector3.UP * stats.height, Color(1, 0.9, 0.3), 5)
	if is_local():
		Events.camera_shake.emit(0.25)


func _add_googly_eye(pos: Vector3, r: float = 0.12) -> MeshInstance3D:
	_eye_r = r
	var white := Art.ball(visual, r, pos, Art.paint(Color.WHITE, 0.15))
	white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Art.torus(white, r * 0.86, r * 1.06, Vector3(0, 0, r * 0.2), Art.paint(fur_color.darkened(0.5), 0.8), Vector3(PI / 2, 0, 0))
	var pupil := Art.ball(white, r * 0.5, Vector3(0, 0, -r * 0.7), Art.paint(Color(0.05, 0.05, 0.07), 0.1), Vector3(1, 1, 0.5))
	Art.ball(pupil, r * 0.16, Vector3(r * 0.14, r * 0.16, -r * 0.42), Art.glow(Color.WHITE, 1.0))
	_pupils.append(pupil)
	_pupil_velocity.append(Vector3.ZERO)
	return white


func _process(delta: float) -> void:
	if brolly_t > 0.0:
		brolly_t -= delta
		if brolly_t <= 0.0:
			_show_brolly(false)
	pogo_t = maxf(pogo_t - delta, 0.0)
	hush_t = maxf(hush_t - delta, 0.0)
	if _emote_t > 0.0:
		_emote_t -= delta
		_emote_label.modulate.a = clampf(_emote_t * 2.0, 0.0, 1.0)
		if _emote_t <= 0.0:
			_emote_label.visible = false
	if _hat and _hat.has_node("Propeller"):
		(_hat.get_node("Propeller") as Node3D).rotation.y += delta * (6.0 + velocity.length() * 3.0)
	_wobble_eyes(delta)
	_animate_body(delta)


## The new Boss leaves the Crowning: up, up and away (visual only).
func fly_off(duration: float = 1.4) -> void:
	_flying_off = true
	if name_tag:
		name_tag.visible = false
	var tw := create_tween()
	tw.tween_property(visual, "position:y", visual.position.y - 0.25, 0.25)
	tw.tween_property(visual, "position:y", visual.position.y + 16.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(visual, "rotation:y", TAU * 3, duration)


func _animate_body(delta: float) -> void:
	if visual == null or _flying_off:
		return
	# hit-stop: hold the pose for a beat so hits read
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	_anim_t += delta
	match state:
		State.TUMBLE:
			visual.rotate(_spin_axis, stats.tumble_spin_speed * delta)
		State.DOWNED:
			visual.rotation = visual.rotation.lerp(Vector3(-1.25, 0, 0), 1.0 - exp(-10 * delta))
			visual.position.y = lerpf(visual.position.y, stats.radius, 1.0 - exp(-10 * delta))
		_:
			visual.quaternion = visual.quaternion.slerp(_pose_rotation(), 1.0 - exp(-12 * delta))
			visual.position.y = lerpf(visual.position.y, stats.height * 0.5 + _pose_lift(), 1.0 - exp(-12 * delta))
	if look_parts:
		var v := velocity if is_multiplayer_authority() else net_vel
		var ground_speed := Vector2(v.x, v.z).length()
		var grounded := is_on_floor() if is_multiplayer_authority() else absf(v.y) < 1.0
		look_parts.animate(delta, _anim_t, ground_speed, clampf(ground_speed / maxf(stats.sprint_speed, 0.1), 0.0, 1.0),
				grounded or state == State.GHOST, v.y, _emote_t > 0.0, state == State.DOWNED or state == State.TUMBLE or state == State.CARRIED)
	# squash & stretch, get-up shake
	_squash = lerpf(_squash, 0.0, 1.0 - exp(-10 * delta))
	_shake = maxf(_shake - delta * 2.5, 0.0)
	var wob := sin(Time.get_ticks_msec() * 0.06) * 0.12 * _shake
	# stretch in the air, breathe when idle
	var vy := velocity.y if is_multiplayer_authority() else net_vel.y
	var air := clampf(absf(vy) * 0.015, 0.0, 0.1) if state == State.NORMAL and absf(vy) > 1.0 else 0.0
	var breathe := sin(_anim_t * 2.2) * 0.015
	visual.scale = Vector3(1.0 + _squash * 0.2 + wob - air, 1.0 - _squash * 0.2 - wob + air + breathe, 1.0 + _squash * 0.2 + wob - air)
	# hurt flash, plus blink while invulnerable
	_flash = maxf(_flash - delta * 4.0, 0.0)
	if _body_mat:
		_body_mat.emission = Color(1, 0.2, 0.2) * _flash * (1.0 if Settings.flashing() else 0.35)
	if body_mesh:
		body_mesh.visible = state == State.GHOST or _invuln <= 0.0 or not Settings.flashing() or int(Time.get_ticks_msec() / 80) % 2 == 0


## Procedural pose: lean into running, waddle side to side, wiggle while dancing.
func _pose_rotation() -> Quaternion:
	var v := velocity if is_multiplayer_authority() else net_vel
	var local := global_transform.basis.inverse() * Vector3(v.x, 0, v.z)
	var speed := local.length()
	var run := clampf(speed / maxf(stats.sprint_speed, 0.1), 0.0, 1.0)
	var lean := clampf(local.z * 0.05, -0.3, 0.3)
	var waddle := sin(_anim_t * (6.0 + speed * 1.5)) * 0.18 * run
	if _emote_t > 0.0:
		waddle += sin(_anim_t * 14.0) * 0.25
	if state == State.GHOST:
		waddle = sin(_anim_t * 1.6) * 0.12
	return Quaternion.from_euler(Vector3(lean, 0, waddle))


## Idle breathing, run hop, ghost float.
func _pose_lift() -> float:
	if state == State.GHOST:
		return 0.25 + sin(_anim_t * 2.0) * 0.12
	var v := velocity if is_multiplayer_authority() else net_vel
	var speed := Vector2(v.x, v.z).length()
	if speed > 0.5 and is_on_floor():
		return absf(sin(_anim_t * (6.0 + speed * 1.5))) * 0.06
	return sin(_anim_t * 2.2) * 0.012


## Googly pupils lag behind body motion and swing back, like a spring.
func _wobble_eyes(delta: float) -> void:
	var local_vel := global_transform.basis.inverse() * velocity
	for i in _pupils.size():
		var rest := Vector3(0, -_eye_r * 0.15, -_eye_r * 0.7)
		var p := _pupils[i].position
		var accel := (rest - p) * 120.0 - _pupil_velocity[i] * 8.0 - local_vel * 0.6
		_pupil_velocity[i] += accel * delta
		p += _pupil_velocity[i] * delta
		var flat := Vector2(p.x, p.y).limit_length(_eye_r * 0.42)
		_pupils[i].position = Vector3(flat.x, flat.y, -_eye_r * 0.7)


# --- Debug / cheats (host -> owner) ------------------------------------------------

## Host-only remote control used by the cheat console and automated net tests.
func debug_command(cmd: String, arg: Variant = null) -> void:
	if multiplayer.is_server():
		Net.send(owner_peer, self, &"_own_debug", [cmd, arg])


@rpc("any_peer", "call_remote", "reliable")
func _own_debug(cmd: String, arg: Variant) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	match cmd:
		"teleport":
			global_position = arg[0]
			rotation.y = arg[1]
			velocity = Vector3.ZERO
		"grab":
			var got := try_grab()
			if OS.is_debug_build() and LaunchArgs.has("scenario"):
				var center := global_position + Vector3.UP * stats.height * 0.5 + forward() * stats.grab_reach
				var near := []
				for c in _overlap_sphere(center, stats.grab_radius):
					near.append("%s@%s" % [c.name, (c as Node3D).global_position])
				print("NETSMOKE debug grab by %s at %s fwd %s got %s near %s" % [name, global_position, forward(), got, near])
		"throw":
			throw_held()
		"bonk":
			var hits := bonk()
			if LaunchArgs.has("scenario"):
				print("NETSMOKE debug bonk by %s at %s hits %s" % [name, global_position, hits])
		"heal":
			pass

