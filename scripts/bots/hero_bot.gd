class_name HeroBot
extends Node
## Hero bot (plan §2.9): walks the main path on the navmesh toward the Throne Room,
## bonks eggs in range, fights monsters that get close, opens chests on the way.
## Lets one developer test the Boss alone. Revive behaviour arrives with Phase 6.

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
	var lvl := main.level as DungeonLevel if main else null
	if lvl == null or Game.state in [&"CROWNING", &"BOSS_PREP", &"LOBBY"] or f.state == Fuzzy.State.CARRIED:
		f.input.move = Vector2.ZERO
		return
	if f.state == Fuzzy.State.TUMBLE or f.state == Fuzzy.State.GETUP:
		return
	# 1. eggs and monsters close by: go hit them
	var threat := _nearest_threat(f, 6.0)
	if threat:
		var d := _flat(threat.global_position - f.global_position)
		_steer(f, d)
		if d.length() < 1.4 and f.state == Fuzzy.State.NORMAL:
			_face(f, d)
			f.input.bonk = true
		return
	# 2. a closed chest within a few metres
	for c in get_tree().get_nodes_in_group(WeaponChest.INTERACT_GROUP):
		if c is WeaponChest and not c.opened and f.global_position.distance_to(c.global_position) < 4.0:
			var d := _flat(c.global_position - f.global_position)
			_steer(f, d)
			if d.length() < 1.6:
				_face(f, d)
				f.input.grab = true
			return
	# 3. weapon lying around
	for p in get_tree().get_nodes_in_group(Pickup.INTERACT_GROUP):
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
	return best


func _steer(f: Fuzzy, world_dir: Vector3) -> void:
	var d := world_dir.normalized()
	f.input.move = Vector2(d.x, -d.z)


func _face(f: Fuzzy, world_dir: Vector3) -> void:
	f.rotation.y = atan2(-world_dir.x, -world_dir.z)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
