class_name HeroBot
extends Node
## Hero bot (plan §2.9): walks the main path on the navmesh toward the Throne Room,
## bonks eggs in range, fights monsters that get close, opens chests on the way.
## Lets one developer test the Boss alone. Revives downed teammates, pushes the
## Throne Gate with the others, uses its Gizmo, and fights the Boss in the Throne Room.

const REPATH := 0.5

var main: Node
var _path: PackedVector3Array = []
var _wp := 0
var _repath := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var goal_room := -1


func _ready() -> void:
	process_physics_priority = -10
	main = GameMain.find(get_tree())


func _physics_process(delta: float) -> void:
	var f := get_parent() as Fuzzy
	if f == null or not f.is_multiplayer_authority():
		return
	f.input.aim_yaw = 0.0
	f.input.sprint = false
	f.input.grab_held = false
	var lvl := main.level as DungeonLevel if main else null
	if lvl == null or Game.state in [&"CROWNING", &"BOSS_PREP", &"LOBBY"] or f.state == Fuzzy.State.CARRIED:
		f.input.move = Vector2.ZERO
		return
	if f.state == Fuzzy.State.TUMBLE or f.state == Fuzzy.State.GETUP or f.state == Fuzzy.State.DOWNED:
		f.input.move = Vector2.ZERO
		return
	var ghost := f.state == Fuzzy.State.GHOST
	if ghost and _ghost_duties(f):
		return
	# 0. a downed teammate nearby: stand next to them and hold Grab
	var downed := null if ghost else _nearest_downed(f, 10.0)
	if downed:
		var d := _flat(downed.global_position - f.global_position)
		if d.length() > Game.rules.revive_range * 0.6:
			_steer(f, d)
		else:
			f.input.move = Vector2.ZERO
			f.input.grab_held = true
		return
	# Gizmos: Cork an egg about to hatch, Lantern when entering a new room
	if not ghost and f.gizmo_id != "":
		_use_gizmo(f, lvl)
	# 1. eggs and monsters close by (and the Boss in person): go hit them
	var threat: Node3D = null if ghost else _nearest_threat(f, 30.0 if Game.state == &"THRONE" else 6.0)
	var w := f.weapon()
	if threat and w and w.is_ranged():
		var d := _flat(threat.global_position - f.global_position)
		if d.length() < minf(14.0, w.projectile_speed * w.projectile_life * 0.8):
			_face(f, d)
			f.input.move = Vector2.ZERO
			f.input.bonk = true
			f.input.bonk_held = w.auto_fire
			return
	f.input.bonk_held = false
	if threat:
		var d := _flat(threat.global_position - f.global_position)
		_steer(f, d)
		if d.length() < 1.4 and f.state == Fuzzy.State.NORMAL:
			_face(f, d)
			f.input.bonk = true
		return
	# 2. a closed chest within a few metres
	for c in get_tree().get_nodes_in_group(WeaponChest.INTERACT_GROUP):
		if not ghost and c is WeaponChest and not c.opened and f.global_position.distance_to(c.global_position) < 4.0:
			var d := _flat(c.global_position - f.global_position)
			_steer(f, d)
			if d.length() < 1.6:
				_face(f, d)
				f.input.grab = true
			return
	# 3. weapon lying around
	for p in get_tree().get_nodes_in_group(Pickup.INTERACT_GROUP):
		# the group also holds chests and the shop beast; only walk to actual pickups
		if not p is Pickup:
			continue
		if ghost or (p is Pickup and (p as Pickup).kind == "gizmo" and f.gizmo_id != ""):
			continue
		if f.global_position.distance_to(p.global_position) < 4.0:
			var d := _flat(p.global_position - f.global_position)
			_steer(f, d)
			if d.length() < 1.4:
				f.input.grab = true
			return
	# 4. follow the main path
	_repath -= delta
	if _repath <= 0.0 or _wp >= _path.size():
		_repath = REPATH
		_plan(f, lvl)
	if _wp < _path.size():
		var to := _flat(_path[_wp] - f.global_position)
		if to.length() < 0.6:
			_wp += 1
		_steer(f, to)
	else:
		f.input.move = Vector2.ZERO
	# unstick
	_stuck_t += delta
	if _stuck_t > 1.2:
		if f.global_position.distance_to(_last_pos) < 0.4 and f.input.move.length() > 0.1:
			f.input.jump = true
			_repath = 0.0
		_last_pos = f.global_position
		_stuck_t = 0.0


func _plan(f: Fuzzy, lvl: DungeonLevel) -> void:
	var here := lvl.room_at(f.global_position)
	var target: DungeonRoom = lvl.throne_room()
	if here:
		if here.main_path_index >= 0:
			var path := lvl.main_path_rooms()
			target = path[mini(here.main_path_index + 1, path.size() - 1)]
		else:
			target = lvl.rooms[lvl.layout.rooms[here.index].parent]
	goal_room = target.index
	var map := lvl.get_world_3d().navigation_map
	_path = NavigationServer3D.map_get_path(map, f.global_position, target.global_position, true)
	_wp = 1 if _path.size() > 1 else 0


func _nearest_threat(f: Fuzzy, radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for group in [&"eggs", Monster.GROUP]:
		for n in get_tree().get_nodes_in_group(group):
			var d := (n as Node3D).global_position.distance_to(f.global_position)
			if d < best_d:
				best_d = d
				best = n
	if main:
		var boss := RunRules.boss_form(main)
		if boss and boss.global_position.distance_to(f.global_position) < radius:
			return boss
	return best


## Ghost: heal a hurt teammate if there's energy, else go grab orbs nearby.
func _ghost_duties(f: Fuzzy) -> bool:
	if f.ghost_energy >= Game.rules.ghost_heal_cost:
		var t := f.heal_target()
		if t:
			_face(f, _flat(t.global_position - f.global_position))
			f.input.move = Vector2.ZERO
			f.input.bonk = true
			return true
	var best: Node3D = null
	var best_d := 12.0
	for o in get_tree().get_nodes_in_group(Pickup.ORB_GROUP):
		var d := (o as Node3D).global_position.distance_to(f.global_position)
		if d < best_d:
			best_d = d
			best = o
	if best and f.ghost_energy < Game.rules.ghost_energy_max:
		_steer(f, _flat(best.global_position - f.global_position))
		return true
	return false


func _nearest_downed(f: Fuzzy, radius: float) -> Fuzzy:
	if main == null:
		return null
	var best: Fuzzy = null
	var best_d := radius
	for h in RunRules.heroes(main):
		if h != f and h.state == Fuzzy.State.DOWNED:
			var d := h.global_position.distance_to(f.global_position)
			if d < best_d:
				best_d = d
				best = h
	return best


var _lantern_room := -1


func _use_gizmo(f: Fuzzy, lvl: DungeonLevel) -> void:
	var def := Tuning.gizmo_def(f.gizmo_id)
	if def == null:
		return
	match def.effect:
		GizmoDef.Effect.CORK:
			for e in get_tree().get_nodes_in_group(&"eggs"):
				var egg := e as Egg
				if egg.hatch_frac > 0.6 and not egg.corked and egg.global_position.distance_to(f.global_position + f.forward() * 0.8) < def.radius:
					f.input.use_gizmo = true
					return
		GizmoDef.Effect.LANTERN:
			var r := lvl.room_at(f.global_position)
			if r and r.main_path_index > 0 and r.index != _lantern_room and r.main_path_index % 2 == 0:
				_lantern_room = r.index
				f.input.use_gizmo = true


func _steer(f: Fuzzy, world_dir: Vector3) -> void:
	var d := world_dir.normalized()
	f.input.move = Vector2(d.x, -d.z)


func _face(f: Fuzzy, world_dir: Vector3) -> void:
	f.rotation.y = atan2(-world_dir.x, -world_dir.z)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
