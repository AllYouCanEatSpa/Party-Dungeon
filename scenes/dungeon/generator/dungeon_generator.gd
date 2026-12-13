class_name DungeonGenerator
extends RefCounted
## Seeded dungeon generator (plan §2.5). Pure data: no scenes, no physics.
##
## Determinism rules:
##  - only the seeded RandomNumberGenerator below, never randf()/randi()
##  - room pools are sorted by resource path before use
##  - overlap tests are bounding-box math only
##  - bump VERSION whenever output for a given seed changes

const VERSION := 3
const MAX_ROOM_TRIES := 40
const MAX_LAYOUT_TRIES := 30
const OVERLAP_EPS := 0.05

## Fallback trap pool for tests without data; the game passes Tuning.trap_pool()
## (built from data/traps/*.tres, sorted by path).
const DEFAULT_TRAPS := [
	{"id": "spike_floor", "kinds": ["floor"], "weight": 3.0},
	{"id": "swinging_log", "kinds": ["swing"], "weight": 3.0},
	{"id": "trapdoor", "kinds": ["floor"], "weight": 1.5},
]

var defs: Array[RoomDef] = []
var scaling: ScalingTable
var trap_pool: Array = DEFAULT_TRAPS
var rng := RandomNumberGenerator.new()


func _init(room_defs: Array = [], scaling_table: ScalingTable = null, traps: Array = []) -> void:
	if not traps.is_empty():
		trap_pool = traps
	for d in room_defs:
		defs.append(d)
	defs.sort_custom(func(a: RoomDef, b: RoomDef): return a.resource_path < b.resource_path)
	scaling = scaling_table if scaling_table else ScalingTable.new()


static func load_room_defs(dir: String = "res://data/rooms") -> Array[RoomDef]:
	var out: Array[RoomDef] = []
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for f in files:
		var name := f.trim_suffix(".remap")
		if name.ends_with(".tres"):
			var d := load(dir + "/" + name) as RoomDef
			if d:
				out.append(d)
	return out


func generate(seed: int, heroes: int = 4) -> DungeonLayout:
	rng.seed = hash("party-dungeon:%d:%d" % [VERSION, seed])
	var layout: DungeonLayout
	for attempt in MAX_LAYOUT_TRIES:
		layout = DungeonLayout.new()
		layout.seed = seed
		layout.version = VERSION
		layout.heroes = heroes
		layout.attempts = attempt + 1
		if _build_main_path(layout, heroes):
			_add_branches(layout, scaling.pick(scaling.branches, heroes))
			_seal(layout)
			_populate(layout)
			_place_chests(layout, scaling.pick(scaling.extra_chests, heroes))
			return layout
	push_error("DungeonGenerator: no valid layout for seed %d" % seed)
	return null


# --- main path --------------------------------------------------------------------

func _plan_sequence(heroes: int) -> Array:
	var seq: Array = []
	seq.append({"tag": "start", "zone": 1})
	var z1 := scaling.pick(scaling.zone1_rooms, heroes)
	var z2 := scaling.pick(scaling.zone2_rooms, heroes)
	for zone_info in [[1, z1], [2, z2]]:
		var zone: int = zone_info[0]
		var n: int = zone_info[1]
		var zone_defs := _pool_for_zone(zone)
		var picks: Array = []
		for i in n:
			picks.append(_weighted(zone_defs))
		# Every zone gets at least one Junction so branches have somewhere to start.
		var has_junction := picks.any(func(d): return d.has_tag("junction"))
		if not has_junction and n > 1:
			var junctions := zone_defs.filter(func(d): return d.has_tag("junction"))
			if not junctions.is_empty():
				picks[rng.randi_range(1, n - 1) if n > 1 else 0] = junctions[0]
		for d in picks:
			seq.append({"def": d, "zone": zone})
		seq.append({"tag": "campfire" if zone == 1 else "throne_gate", "zone": zone})
	seq.append({"tag": "throne", "zone": 2})
	return seq


func _build_main_path(layout: DungeonLayout, heroes: int) -> bool:
	var seq := _plan_sequence(heroes)
	var start_def := _first_with_tag("start")
	var start := DungeonLayout.PlacedRoom.new()
	start.def = start_def
	start.zone = 1
	start.main_index = 0
	start.aabb = _aabb_for(start_def, Vector3.ZERO, 0)
	layout.rooms.append(start)
	layout.main_path.append(0)
	var i := 1
	var backtracks := 0
	while i < seq.size():
		var step: Dictionary = seq[i]
		var prev_index: int = layout.main_path[layout.main_path.size() - 1]
		var placed := -1
		for t in MAX_ROOM_TRIES:
			var def: RoomDef = step.def if step.has("def") else _first_with_tag(step.tag)
			if not step.has("def") and t > 0 and step.tag in ["corridor"]:
				def = _weighted(_pool_for_zone(step.zone))
			placed = _try_attach(layout, prev_index, def, step.zone, i < seq.size() - 1)
			if placed >= 0:
				break
			# A fixed room that won't fit: try a different zone room before it next time
			if step.has("def") and t > MAX_ROOM_TRIES / 2:
				step.def = _weighted(_pool_for_zone(step.zone))
		if placed < 0:
			# back up one room and retry
			backtracks += 1
			if layout.main_path.size() <= 1 or backtracks > 12:
				return false
			_remove_last(layout)
			i -= 1
			continue
		layout.rooms[placed].main_index = i
		layout.main_path.append(placed)
		i += 1
	return true


## Attach `def` to a free door of room `parent`. Returns the new room index or -1.
func _try_attach(layout: DungeonLayout, parent: int, def: RoomDef, zone: int, needs_exit: bool) -> int:
	var p: DungeonLayout.PlacedRoom = layout.rooms[parent]
	var parent_doors := p.free_doors()
	_shuffle(parent_doors)
	var my_doors: Array = range(def.door_positions.size())
	_shuffle(my_doors)
	if needs_exit and my_doors.size() < 2:
		return -1
	for pd in parent_doors:
		var at := p.door_world(pd)
		var out_dir := RoomDef.dir_vector(p.door_dir_world(pd))
		for md in my_doors:
			var q := _turns_to_face(def.door_dirs[md], -out_dir)
			var b := Basis(Vector3.UP, q * PI / 2)
			var origin := DungeonLayout.snap(at - b * def.door_positions[md])
			var box := _aabb_for(def, origin, q)
			if _overlaps(layout, box):
				continue
			var r := DungeonLayout.PlacedRoom.new()
			r.def = def
			r.origin = origin
			r.quarter_turns = q
			r.zone = zone
			r.parent = parent
			r.aabb = box
			var idx := layout.rooms.size()
			layout.rooms.append(r)
			p.used_doors[pd] = idx
			r.used_doors[md] = parent
			return idx
	return -1


func _remove_last(layout: DungeonLayout) -> void:
	var idx: int = layout.main_path[layout.main_path.size() - 1]
	layout.main_path.resize(layout.main_path.size() - 1)
	var r: DungeonLayout.PlacedRoom = layout.rooms[idx]
	for d in r.used_doors:
		var other: DungeonLayout.PlacedRoom = layout.rooms[r.used_doors[d]]
		for od in other.used_doors.keys():
			if other.used_doors[od] == idx:
				other.used_doors.erase(od)
	layout.rooms.remove_at(idx)


# --- branches ---------------------------------------------------------------------

func _add_branches(layout: DungeonLayout, count: int) -> void:
	var junctions: Array = []
	for idx in layout.main_path:
		if layout.rooms[idx].def.has_tag("junction"):
			junctions.append(idx)
	if junctions.is_empty():
		return
	var nook := _first_with_tag("nook")
	var made := 0
	var tries := 0
	while made < count and tries < count * 6:
		tries += 1
		var from: int = junctions[rng.randi_range(0, junctions.size() - 1)]
		if layout.rooms[from].free_doors().is_empty():
			continue
		var length := rng.randi_range(1, 3)
		var zone: int = layout.rooms[from].zone
		var chain: Array = []
		var cursor := from
		var ok := true
		for k in length:
			var is_last := k == length - 1
			var def: RoomDef = nook if is_last else _weighted(_pool_for_zone(zone).filter(func(d): return d.has_tag("corridor") or d.has_tag("hall")))
			var placed := _try_attach(layout, cursor, def, zone, not is_last)
			if placed < 0:
				ok = false
				break
			chain.append(placed)
			cursor = placed
		if ok:
			made += 1
		else:
			# undo this partial branch (newest first; indices are always the last ones)
			for k in range(chain.size() - 1, -1, -1):
				var idx: int = chain[k]
				var r: DungeonLayout.PlacedRoom = layout.rooms[idx]
				for d in r.used_doors:
					var other: DungeonLayout.PlacedRoom = layout.rooms[r.used_doors[d]]
					for od in other.used_doors.keys():
						if other.used_doors[od] == idx:
							other.used_doors.erase(od)
				layout.rooms.remove_at(idx)


# --- sealing and population -------------------------------------------------------

func _seal(layout: DungeonLayout) -> void:
	for i in layout.rooms.size():
		for d in layout.rooms[i].free_doors():
			layout.sealed.append([i, d])


func _populate(layout: DungeonLayout) -> void:
	for i in layout.rooms.size():
		var def := layout.rooms[i].def
		var budget := def.trap_budget
		if budget <= 0 or def.socket_positions.is_empty():
			continue
		var order: Array = range(def.socket_positions.size())
		_shuffle(order)
		var placed := 0
		for s in order:
			if placed >= budget:
				break
			var kind := def.socket_kinds[s]
			var options := trap_pool.filter(func(t): return (t.kinds as Array).has(kind))
			if options.is_empty():
				continue
			var trap: Dictionary = _weighted_dict(options)
			layout.traps.append({"room": i, "socket": s, "trap": trap.id})
			placed += 1
		for p in def.loot_positions.size():
			layout.loot.append({"room": i, "point": p})


## Weapon chests: one in every Treasure Nook, plus `extra` in other rooms with a chest spot.
func _place_chests(layout: DungeonLayout, extra: int) -> void:
	var candidates: Array = []
	for i in layout.rooms.size():
		var def := layout.rooms[i].def
		if def.chest_positions.is_empty() or def.has_tag("start") or def.has_tag("throne"):
			continue
		if def.has_tag("nook"):
			layout.chests.append({"room": i, "point": 0})
		else:
			candidates.append(i)
	_shuffle(candidates)
	for k in mini(extra, candidates.size()):
		layout.chests.append({"room": candidates[k], "point": 0})


# --- helpers ----------------------------------------------------------------------

func _pool_for_zone(zone: int) -> Array:
	return defs.filter(func(d: RoomDef):
		return (d.zone == 0 or d.zone == zone) and (d.has_tag("corridor") or d.has_tag("hall") or d.has_tag("junction") or d.has_tag("gauntlet") or d.has_tag("puzzle")))


func _first_with_tag(tag: String) -> RoomDef:
	for d in defs:
		if d.has_tag(tag):
			return d
	push_error("DungeonGenerator: no room tagged " + tag)
	return null


func _weighted(pool: Array) -> RoomDef:
	var total := 0.0
	for d in pool:
		total += d.weight
	var roll := rng.randf() * total
	for d in pool:
		roll -= d.weight
		if roll <= 0.0:
			return d
	return pool[pool.size() - 1]


func _weighted_dict(pool: Array) -> Dictionary:
	var total := 0.0
	for d in pool:
		total += d.weight
	var roll := rng.randf() * total
	for d in pool:
		roll -= d.weight
		if roll <= 0.0:
			return d
	return pool[pool.size() - 1]


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Quarter turns that rotate local door direction `dir` to point along `want`.
static func _turns_to_face(dir: int, want: Vector3) -> int:
	for q in 4:
		var v := Basis(Vector3.UP, q * PI / 2) * RoomDef.dir_vector(dir)
		if v.distance_to(want) < 0.01:
			return q
	return 0


static func _aabb_for(def: RoomDef, origin: Vector3, q: int) -> AABB:
	var s := def.size()
	var b := Basis(Vector3.UP, q * PI / 2)
	var c1 := DungeonLayout.snap(origin + b * Vector3(-s.x / 2, 0, -s.z / 2))
	var c2 := DungeonLayout.snap(origin + b * Vector3(s.x / 2, 0, s.z / 2))
	var a := AABB(c1, Vector3.ZERO).expand(c2)
	a.size.y = s.y
	return a


func _overlaps(layout: DungeonLayout, box: AABB) -> bool:
	var shrunk := box.grow(-OVERLAP_EPS)
	for r in layout.rooms:
		if r.aabb.grow(-OVERLAP_EPS).intersects(shrunk):
			return true
	return false
