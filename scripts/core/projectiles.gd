class_name Projectiles
extends Node3D
## Arrows, bolts, bullets, pellets and lock-on rockets. Lives at Main/World/Projectiles.
## The host decides every shot and every hit; each peer flies its own copy of the shot
## so it looks right, and the host tells everyone when a shot ends.
## Shots go through Heroes (no friendly fire) and hit eggs, monsters, crates and the
## Boss in person. Rockets explode: they hurt everything bad nearby and knock Heroes about.

const MAX_SHOTS := 400
const AIM_ASSIST_DEG := 12.0

## id -> shot dictionary
var _shots: Dictionary = {}
var _next_id := 1
var _lock_marker: Label3D


static func find(tree: SceneTree) -> Projectiles:
	var main := GameMain.find(tree)
	return main.get_node_or_null(^"World/Projectiles") as Projectiles if main else null


## Things a Hero's shot can lock onto or be aimed at.
static func targets(tree: SceneTree, shooter: Fuzzy) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g in [&"eggs", Monster.GROUP]:
		for n in tree.get_nodes_in_group(g):
			if not (n as Node).is_queued_for_deletion():
				out.append(n)
	for n in tree.get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.is_boss_form and f != shooter:
			out.append(f)
	return out


static func aim_point(t: Node3D) -> Vector3:
	if t is Fuzzy:
		return t.global_position + Vector3.UP * (t as Fuzzy).stats.height * 0.5
	if t is Monster:
		return t.global_position + Vector3.UP * 0.6
	return t.global_position


## The nearest target inside the cone in front of the shooter.
static func best_in_cone(tree: SceneTree, shooter: Fuzzy, origin: Vector3, fwd: Vector3, max_range: float, cone_deg: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_range
	var cos_cone := cos(deg_to_rad(cone_deg))
	for t in targets(tree, shooter):
		var to := aim_point(t) - origin
		var d := to.length()
		if d > best_d or d < 0.01:
			continue
		var flat := Vector3(to.x, 0, to.z).normalized()
		if flat.dot(Vector3(fwd.x, 0, fwd.z).normalized()) < cos_cone:
			continue
		best_d = d
		best = t
	return best


static func lock_target(tree: SceneTree, shooter: Fuzzy, def: WeaponDef) -> Node3D:
	if def.homing_turn <= 0.0:
		return null
	return best_in_cone(tree, shooter, shooter.global_position, shooter.forward(), def.lock_range, def.lock_cone_deg)


## Shooter side: where to aim. Third person has no pitch, so gently aim at whatever
## is straight ahead (eggs sit low, the Boss stands tall).
static func aim_dir(tree: SceneTree, shooter: Fuzzy, def: WeaponDef, origin: Vector3) -> Vector3:
	var fwd := shooter.forward()
	var t := best_in_cone(tree, shooter, origin, fwd, def.projectile_speed * def.projectile_life, AIM_ASSIST_DEG)
	if t:
		return (aim_point(t) - origin).normalized()
	return fwd


static func spread(dir: Vector3, deg: float, rng: RandomNumberGenerator) -> Vector3:
	if deg <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var a := deg_to_rad(deg)
	return (dir + side * tan(rng.randf_range(-a, a)) + up * tan(rng.randf_range(-a, a) * 0.5)).normalized()


## Host: a Hero pulled the trigger.
func host_fire(shooter: Fuzzy, def: WeaponDef, origin: Vector3, dir: Vector3, seed_value: int) -> void:
	if not multiplayer.is_server():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dirs: Array = []
	for i in def.pellets:
		dirs.append(spread(dir, def.spread_deg, rng))
	var lock := lock_target(get_tree(), shooter, def)
	var first := _next_id
	_next_id += def.pellets
	NetUtil.broadcast(self, &"_cl_fire", [first, shooter.get_path(), def.id, origin, dirs, lock.get_path() if lock else NodePath()])


@rpc("authority", "call_local", "reliable")
func _cl_fire(first: int, shooter_path: NodePath, weapon_id: String, origin: Vector3, dirs: Array, lock_path: NodePath) -> void:
	var def := Tuning.weapon_def(weapon_id)
	if def == null or not is_inside_tree():
		return
	_next_id = maxi(_next_id, first + dirs.size())
	Sfx.play("rocket" if def.blast_radius > 0.0 else ("twang" if def.shape in [WeaponDef.Shape.BOW, WeaponDef.Shape.CROSSBOW] else "shoot"), origin)
	var shooter := get_node_or_null(shooter_path) as Fuzzy
	var lock := get_node_or_null(lock_path) as Node3D if not lock_path.is_empty() else null
	for i in dirs.size():
		if _shots.size() >= MAX_SHOTS:
			return
		var mesh := _shot_mesh(def)
		add_child(mesh)
		mesh.global_position = origin
		var vel: Vector3 = (dirs[i] as Vector3) * def.projectile_speed
		_orient(mesh, vel)
		_shots[first + i] = {
			"node": mesh, "vel": vel, "life": def.projectile_life, "def": def,
			"shooter": weakref(shooter) if shooter else null,
			"peer": shooter.owner_peer if shooter else 0,
			"lock": weakref(lock) if lock else null,
		}


# --- hostile spit (Spitter monsters) -------------------------------------------------

## Host: a monster spits a glob at the Heroes. It hurts Fuzzies (not the Boss form),
## passes through monsters and eggs, and a Hero's open Brolly blocks it from the front.
func host_spit(monster: Node3D, origin: Vector3, vel: Vector3, damage: int, knockback: float) -> void:
	var id := _next_id
	_next_id += 1
	NetUtil.broadcast(self, &"_cl_spit", [id, origin, vel, damage, knockback, monster.get_path() if monster else NodePath()])


@rpc("authority", "call_local", "reliable")
func _cl_spit(id: int, origin: Vector3, vel: Vector3, damage: int, knockback: float, source: NodePath) -> void:
	_next_id = maxi(_next_id, id + 1)
	Sfx.play("spit", origin)
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.16
	s.height = 0.32
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.95, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.7, 0.1)
	m.material_override = mat
	add_child(m)
	m.global_position = origin
	var src := get_node_or_null(source) if not source.is_empty() else null
	_shots[id] = {"node": m, "vel": vel, "life": 2.5, "def": null, "hostile": true, "damage": damage,
		"knockback": knockback, "shooter": weakref(src) if src else null, "peer": 0, "lock": null}


func _move_spit(id: int, s: Dictionary, delta: float, host: bool) -> void:
	var node := s.node as Node3D
	var vel: Vector3 = s.vel
	vel.y -= 6.0 * delta
	s.vel = vel
	var from := node.global_position
	var to := from + vel * delta
	s.life -= delta
	if host:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var exclude: Array[RID] = []
		for i in 6:
			q.exclude = exclude
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			var c: Object = hit.collider
			if c is Monster or c is Egg or c is ShopBeast or (c is Fuzzy and ((c as Fuzzy).is_boss_form or (c as Fuzzy).state == Fuzzy.State.GHOST)):
				exclude.append((c as CollisionObject3D).get_rid())
				continue
			if c is Fuzzy:
				var f := c as Fuzzy
				var flat := Vector3(vel.x, 0, vel.z).normalized()
				if f.brolly_blocks(flat):
					Fx.puff(get_tree(), hit.position, Color(0.55, 0.95, 0.2))
				else:
					f.take_damage(s.damage, flat * s.knockback + Vector3.UP * 2.0, "spitter")
			NetUtil.broadcast(self, &"_cl_end", [id, hit.position, false])
			return
		if s.life <= 0.0:
			NetUtil.broadcast(self, &"_cl_end", [id, to, false])
			return
	elif s.life <= -0.5:
		_remove(id)
		return
	node.global_position = to


func _physics_process(delta: float) -> void:
	var host := multiplayer.is_server()
	for id in _shots.keys():
		var s: Dictionary = _shots[id]
		if s.get("hostile", false):
			_move_spit(id, s, delta, host)
			continue
		var node := s.node as Node3D
		var def: WeaponDef = s.def
		var vel: Vector3 = s.vel
		vel.y -= def.projectile_gravity * delta
		var lock: Node3D = s.lock.get_ref() if s.lock else null
		if lock and is_instance_valid(lock) and lock.is_inside_tree():
			var want := (aim_point(lock) - node.global_position).normalized() * vel.length()
			var ang := vel.angle_to(want)
			if ang > 0.0001:
				vel = vel.slerp(want, minf(1.0, def.homing_turn * delta / ang))
		s.vel = vel
		var from := node.global_position
		var to := from + vel * delta
		s.life -= delta
		if host:
			var hit := _cast(from, to, s)
			if not hit.is_empty():
				_host_impact(id, hit.position, hit.collider)
				continue
			if s.life <= 0.0:
				if def.blast_radius > 0.0:
					_host_impact(id, to, null)
				else:
					NetUtil.broadcast(self, &"_cl_end", [id, to, false])
				continue
		elif s.life <= -0.5:
			_remove(id)  # host's end message got lost
			continue
		node.global_position = to
		_orient(node, vel)
	_update_lock_marker()


func _cast(from: Vector3, to: Vector3, s: Dictionary) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var exclude: Array[RID] = []
	var shooter: Fuzzy = s.shooter.get_ref() if s.shooter else null
	if shooter and is_instance_valid(shooter):
		exclude.append(shooter.get_rid())
	for i in 6:
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return hit
		var c: Object = hit.collider
		# shots fly through Heroes, the Shop beast, and pickups
		if (c is Fuzzy and not (c as Fuzzy).is_boss_form) or c is ShopBeast:
			exclude.append((c as CollisionObject3D).get_rid())
			continue
		return hit
	return {}


## Host: a shot hit something (or a rocket ran out of fuel).
func _host_impact(id: int, pos: Vector3, collider: Object) -> void:
	var s: Dictionary = _shots[id]
	var def: WeaponDef = s.def
	var shooter: Fuzzy = s.shooter.get_ref() if s.shooter else null
	if shooter and not is_instance_valid(shooter):
		shooter = null
	var dir: Vector3 = (s.vel as Vector3).normalized()
	if def.blast_radius > 0.0:
		_explode(pos, def, shooter, s.peer)
	elif collider is Node3D:
		_damage(collider as Node3D, def, shooter, s.peer, dir)
	NetUtil.broadcast(self, &"_cl_end", [id, pos, def.blast_radius > 0.0])


func _damage(target: Node3D, def: WeaponDef, shooter: Fuzzy, peer: int, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var impulse := flat * def.knockback + Vector3.UP * def.lift
	if target is Fuzzy:
		var f := target as Fuzzy
		if f.is_boss_form:
			f.take_damage(def.damage, impulse * 0.2, "hero:%d" % peer)
			Events.boss_hit.emit(peer, def.damage)
		else:
			f.apply_knockback(impulse)  # rockets only shove Heroes
	elif target.is_in_group(Fuzzy.BONK_GROUP) and target.has_method("on_bonked"):
		target.on_bonked(shooter, impulse, def.damage)
	elif target is RigidBody3D:
		var rb := target as RigidBody3D
		rb.apply_central_impulse((flat + Vector3.UP * 0.3) * def.knockback * 0.4 * rb.mass)


func _explode(pos: Vector3, def: WeaponDef, shooter: Fuzzy, peer: int) -> void:
	Sfx.play("boom", pos)
	Fx.stars_local(self, pos, Color(1, 0.6, 0.2), 10)
	Events.camera_shake.emit(0.3)
	var hit: Array = []
	for t in targets(get_tree(), shooter):
		if aim_point(t).distance_to(pos) <= def.blast_radius + 0.4:
			hit.append(t)
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if not f.is_boss_form and f.state != Fuzzy.State.GHOST and f.global_position.distance_to(pos) <= def.blast_radius:
			hit.append(f)
	for t in hit:
		var away := (t as Node3D).global_position - pos
		_damage(t, def, shooter, peer, away if away.length() > 0.05 else Vector3.FORWARD)


@rpc("authority", "call_local", "unreliable")
func _cl_end(id: int, pos: Vector3, boom: bool) -> void:
	if boom:
		_boom(pos)
	_remove(id)


func _remove(id: int) -> void:
	if _shots.has(id):
		(_shots[id].node as Node).queue_free()
		_shots.erase(id)


func shot_count() -> int:
	return _shots.size()


func _boom(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.55, 0.15, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1, 0.5, 0.1)
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	add_child(m)
	m.global_position = pos
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 5.0, 0.25)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(m.queue_free)


static func _orient(node: Node3D, vel: Vector3) -> void:
	if vel.length() > 0.01 and absf(vel.normalized().dot(Vector3.UP)) < 0.99:
		node.look_at(node.global_position + vel, Vector3.UP)


func _shot_mesh(def: WeaponDef) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if def.shape == WeaponDef.Shape.BOW or def.shape == WeaponDef.Shape.CROSSBOW:
		var b := BoxMesh.new()
		b.size = Vector3(def.projectile_size * 0.6, def.projectile_size * 0.6, 0.7 if def.shape == WeaponDef.Shape.BOW else 0.55)
		m.mesh = b
		mat.albedo_color = Color(0.55, 0.4, 0.25)
	elif def.shape == WeaponDef.Shape.ROCKET_POD:
		var c := BoxMesh.new()
		c.size = Vector3(def.projectile_size, def.projectile_size, 0.45)
		m.mesh = c
		mat.albedo_color = Color(0.85, 0.85, 0.8)
		mat.emission_enabled = true
		mat.emission = Color(1, 0.45, 0.1)
		mat.emission_energy_multiplier = 1.5
	else:
		var b := BoxMesh.new()
		b.size = Vector3(def.projectile_size, def.projectile_size, 0.35)
		m.mesh = b
		mat.albedo_color = Color(1, 0.9, 0.5)
		mat.emission_enabled = true
		mat.emission = Color(1, 0.8, 0.3)
		mat.emission_energy_multiplier = 2.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	return m


## Local Hero holding a lock-on weapon: show what the rockets would chase.
func _update_lock_marker() -> void:
	var main := GameMain.find(get_tree())
	var me: Fuzzy = main.local_fuzzy() if main else null
	var w: WeaponDef = me.weapon() if me else null
	var t: Node3D = lock_target(get_tree(), me, w) if w and w.homing_turn > 0.0 and me.state == Fuzzy.State.NORMAL else null
	if t == null:
		if _lock_marker:
			_lock_marker.visible = false
		return
	if _lock_marker == null:
		_lock_marker = Label3D.new()
		_lock_marker.text = "[ ◎ ]"
		_lock_marker.modulate = Color(1, 0.25, 0.2)
		_lock_marker.font_size = 64
		_lock_marker.outline_size = 12
		_lock_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_lock_marker.no_depth_test = true
		_lock_marker.fixed_size = true
		_lock_marker.pixel_size = 0.0015
		add_child(_lock_marker)
	_lock_marker.visible = true
	_lock_marker.global_position = aim_point(t)
