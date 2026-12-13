extends TestCase
## Phase 3: procedural dungeon.

const SEEDS := 500


func _gen() -> DungeonGenerator:
	return DungeonGenerator.new(DungeonGenerator.load_room_defs(), Tuning.scaling, Tuning.trap_pool())


func test_room_defs_sorted_and_complete() -> void:
	var g := _gen()
	var tags := {}
	for d in g.defs:
		for t in d.tags:
			tags[t] = true
	for t in ["start", "corridor", "hall", "junction", "gauntlet", "puzzle", "nook", "campfire", "throne_gate", "throne"]:
		check(tags.has(t), "room kit missing " + t)
	for i in range(1, g.defs.size()):
		check(g.defs[i - 1].resource_path < g.defs[i].resource_path, "pool sorted by path")


func test_room_scenes_match_defs() -> void:
	for d in DungeonGenerator.load_room_defs():
		var room: DungeonRoom = d.scene.instantiate()
		var doors := room.doors()
		check_eq(doors.size(), d.door_positions.size(), d.id + " door count")
		for i in doors.size():
			check(doors[i].position.distance_to(d.door_positions[i]) < 0.01, "%s door %d position" % [d.id, i])
			check_eq(int(doors[i].get_meta("dir")), d.door_dirs[i], "%s door %d dir" % [d.id, i])
		check_eq(room.trap_sockets().size(), d.socket_positions.size(), d.id + " sockets")
		check(room.egg_zones().size() >= 1, d.id + " has an egg zone")
		room.free()


func test_same_seed_same_layout() -> void:
	var a := _gen().generate(42, 4)
	var b := _gen().generate(42, 4)
	check_eq(a.layout_hash(), b.layout_hash(), "hash")
	check_eq(a.canonical_string(), b.canonical_string())


func test_global_rng_does_not_affect_generator() -> void:
	seed(1)
	var a := _gen().generate(7, 3)
	seed(999)
	randf()
	var b := _gen().generate(7, 3)
	check_eq(a.layout_hash(), b.layout_hash())


func test_500_seeds_valid_and_connected() -> void:
	var g := _gen()
	var bad: PackedStringArray = []
	var hashes := {}
	for s in SEEDS:
		var heroes := 2 + s % 4
		var l := g.generate(s, heroes)
		if l == null:
			bad.append("seed %d: no layout" % s)
			continue
		hashes[l.layout_hash()] = true
		var problems := _validate(l)
		if not problems.is_empty():
			bad.append("seed %d: %s" % [s, ", ".join(problems)])
	check(bad.is_empty(), "%d bad seeds. First: %s" % [bad.size(), bad[0] if bad.size() > 0 else ""])
	check(hashes.size() > SEEDS * 0.95, "seeds should give distinct layouts (%d unique)" % hashes.size())


func _validate(l: DungeonLayout) -> PackedStringArray:
	var p: PackedStringArray = []
	# every room reachable from the start
	var seen := l.reachable_from_start()
	if seen.size() != l.rooms.size():
		p.append("%d/%d rooms reachable" % [seen.size(), l.rooms.size()])
	# main path order
	var tags: Array = []
	for i in l.main_path:
		tags.append(l.rooms[i].def.tags[0])
	if tags[0] != "start" or tags[-1] != "throne" or tags[-2] != "throne_gate" or not tags.has("campfire"):
		p.append("main path order " + str(tags))
	var campfire_at := tags.find("campfire")
	for k in l.main_path.size():
		var r := l.rooms[l.main_path[k]]
		if k > 0 and k < campfire_at and r.zone != 1:
			p.append("zone 1 room after campfire")
		if k > campfire_at and r.zone != 2:
			p.append("zone 2 room before campfire")
	# no overlaps
	for i in l.rooms.size():
		for j in range(i + 1, l.rooms.size()):
			if l.rooms[i].aabb.grow(-0.05).intersects(l.rooms[j].aabb.grow(-0.05)):
				p.append("rooms %d and %d overlap" % [i, j])
	# connected doors line up and face each other
	for i in l.rooms.size():
		var r := l.rooms[i]
		for d in r.used_doors:
			var j: int = r.used_doors[d]
			var o := l.rooms[j]
			var back := -1
			for od in o.used_doors:
				if o.used_doors[od] == i:
					back = od
			if back < 0:
				p.append("one-way connection %d->%d" % [i, j])
				continue
			if r.door_world(d).distance_to(o.door_world(back)) > 0.02:
				p.append("doors %d/%d misaligned" % [i, j])
			if RoomDef.dir_vector(r.door_dir_world(d)) != -RoomDef.dir_vector(o.door_dir_world(back)):
				p.append("doors %d/%d not facing" % [i, j])
	# every free door is sealed
	var free := 0
	for r in l.rooms:
		free += r.free_doors().size()
	if free != l.sealed.size():
		p.append("unsealed doors")
	# traps within budget and on matching sockets
	var per_room := {}
	for t in l.traps:
		per_room[t.room] = per_room.get(t.room, 0) + 1
	for i in per_room:
		if per_room[i] > l.rooms[i].def.trap_budget:
			p.append("room %d over trap budget" % i)
	# nooks end branches
	for r in l.rooms:
		if r.def.has_tag("nook") and r.main_index >= 0:
			p.append("nook on main path")
	return p


func test_scaling_more_heroes_more_rooms() -> void:
	var g := _gen()
	var small := 0
	var big := 0
	for s in 20:
		small += g.generate(s, 2).main_path.size()
		big += g.generate(s, 5).main_path.size()
	check(big > small, "5 heroes should get longer dungeons than 2")


func test_built_dungeon_navmesh_reaches_throne() -> void:
	for s in [3, 11, 27]:
		var level := DungeonLevel.new()
		level.seed = s
		level.heroes = 4
		root.add_child(level)
		await physics_frames(3)
		var start := level.spawn_point(0)
		var throne := level.throne_position()
		var map := level.get_world_3d().navigation_map
		await TestHelpers.wait_nav_ready(self, map, start)
		var path := NavigationServer3D.map_get_path(map, start, throne, true)
		var end := path[path.size() - 1] if path.size() > 0 else Vector3.INF
		check(path.size() > 1 and end.distance_to(throne) < 1.5, "seed %d: navmesh path from start to throne (end %s, throne %s)" % [s, end, throne])
		level.queue_free()
		await physics_frames(1)
