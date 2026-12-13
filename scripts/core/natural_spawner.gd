class_name NaturalSpawner
extends Node
## Host: monsters that rooms spawn on their own, separate from the Boss's eggs.
## Each zone has a SpawnTable; ScalingTable.natural_cap limits how many are alive.
## Spawns go a room or two ahead of the leading Hero, never into a room with Heroes.

var main: Node
var _timers: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func reset() -> void:
	_timers.clear()
	for t in Tuning.spawn_tables:
		_timers[t.zone] = t.first_spawn_delay


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or Game.state != &"RUN" or main == null or not (main.level is DungeonLevel):
		return
	for t in Tuning.spawn_tables:
		_timers[t.zone] = _timers.get(t.zone, t.first_spawn_delay) - delta
		if _timers[t.zone] > 0.0:
			continue
		_timers[t.zone] = t.interval
		try_spawn(t)


func alive_natural() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group(Monster.GROUP):
		if (m as Monster).natural and not m.is_queued_for_deletion():
			n += 1
	return n


func cap() -> int:
	return Tuning.scaling.pick(Tuning.scaling.natural_cap, Game.hero_ids().size())


## Returns the spawned position or Vector3.INF.
func try_spawn(t: SpawnTable) -> Vector3:
	if alive_natural() >= cap():
		return Vector3.INF
	var lvl: DungeonLevel = main.level
	var room := pick_room(lvl, t)
	if room == null:
		return Vector3.INF
	var half := Vector2(room.size.x / 2 - 1.5, room.size.z / 2 - 1.5)
	var local := Vector3(_rng.randf_range(-half.x, half.x), 0.3, _rng.randf_range(-half.y, half.y))
	var pos := room.global_transform * local
	main.spawn_monster(_weighted(t), pos, true)
	return pos


func pick_room(lvl: DungeonLevel, t: SpawnTable) -> DungeonRoom:
	var hero_rooms := {}
	var lead := 0
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.owner_peer == Game.boss_id:
			continue
		var r := lvl.room_at(f.global_position)
		if r:
			hero_rooms[r] = true
			lead = maxi(lead, r.main_path_index)
	var options: Array = []
	for r in lvl.main_path_rooms():
		if r.zone == t.zone and r.main_path_index > lead and r.main_path_index <= lead + t.rooms_ahead and not hero_rooms.has(r):
			if not (r.room_id in ["campfire", "throne_room", "throne_gate", "start"]):
				options.append(r)
	if options.is_empty():
		return null
	return options[_rng.randi_range(0, options.size() - 1)]


func _weighted(t: SpawnTable) -> String:
	var total := 0.0
	for w in t.weights:
		total += w
	var roll := _rng.randf() * total
	for i in t.monster_ids.size():
		roll -= t.weights[i]
		if roll <= 0.0:
			return t.monster_ids[i]
	return t.monster_ids[t.monster_ids.size() - 1]
