class_name DungeonLevel
extends Node3D
## Builds a generated dungeon on this machine from (seed, heroes): rooms, seals,
## trap socket markers and a runtime-baked navigation mesh.

signal built(layout: DungeonLayout)

const NAV_GROUP := &"dungeon_nav_source"

var seed := 0
var heroes := 4
var layout: DungeonLayout
var rooms: Array[DungeonRoom] = []
var chests: Array[WeaponChest] = []
var traps: Array[Trap] = []
var gate: ThroneGate
## Throne Room traps the Boss fires from the radial menu
var arena_traps: Array[Trap] = []
var puzzles: Array[Puzzle] = []
var theme: Dictionary = {}
var _barriers: Array[Node] = []
var _decor: Node3D
var nav_region: NavigationRegion3D
var geometry: Node3D


func _ready() -> void:
	build()


func build() -> void:
	var gen := DungeonGenerator.new(Tuning.room_defs, Tuning.scaling, Tuning.trap_pool())
	layout = gen.generate(seed, heroes)
	if layout == null:
		return
	GrayBox.add_default_lighting(self, GrayBox.NIGHT)
	geometry = Node3D.new()
	geometry.name = "Rooms"
	geometry.add_to_group(NAV_GROUP)
	add_child(geometry)
	for i in layout.rooms.size():
		var pr := layout.rooms[i]
		var room: DungeonRoom = pr.def.scene.instantiate()
		room.name = "Room%02d_%s" % [i, pr.def.id]
		room.transform = pr.xform()
		room.index = i
		room.zone = pr.zone
		room.main_path_index = pr.main_index
		geometry.add_child(room)
		rooms.append(room)
	for s in layout.sealed:
		var pr := layout.rooms[s[0]]
		RoomKit.seal(geometry, pr.door_world(s[1]), pr.door_dir_world(s[1]))
	for c in layout.chests:
		var chest := WeaponChest.new()
		chest.name = "Chest_%d_%d" % [c.room, c.point]
		chest.room_index = c.room
		var pr := layout.rooms[c.room]
		chest.transform = pr.xform() * Transform3D(Basis.IDENTITY, pr.def.chest_positions[c.point])
		geometry.add_child(chest)
		chests.append(chest)
	for t in layout.traps:
		var def := Tuning.trap_def(t.trap)
		if def == null:
			continue
		var trap := Trap.create(def)
		trap.name = "Trap_%d_%d" % [t.room, t.socket]
		trap.room_index = t.room
		trap.socket_index = t.socket
		trap.level = self
		var pr := layout.rooms[t.room]
		var local := Transform3D(Basis(Vector3.UP, pr.def.socket_yaws[t.socket]), pr.def.socket_positions[t.socket])
		trap.transform = pr.xform() * local
		add_child(trap)
		traps.append(trap)
	_build_arena_traps()
	_build_puzzles()
	for r in rooms:
		if r.room_id == "throne_gate":
			gate = ThroneGate.new()
			gate.name = "ThroneGate"
			gate.width = r.size.x - 1.0
			gate.transform = r.global_transform
			add_child(gate)
	theme = DungeonTheme.for_seed(seed)
	if LaunchArgs.has("theme"):  # dev flag for screenshots; every peer must pass the same one
		theme = DungeonTheme.by_id(LaunchArgs.get_str("theme"))
	DungeonTheme.apply(self, theme)
	DungeonTheme.add_props(self, rooms, theme, seed)
	_bake_navigation()
	built.emit(layout)


func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = NAV_GROUP
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.5
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	nav_region.bake_navigation_mesh(false)


func room_at(p: Vector3) -> DungeonRoom:
	for r in rooms:
		if r.contains_point(p):
			return r
	return null


func start_room() -> DungeonRoom:
	return rooms[0] if not rooms.is_empty() else null


func throne_room() -> DungeonRoom:
	return rooms[layout.throne_index()] if layout else null


func main_path_rooms() -> Array[DungeonRoom]:
	var out: Array[DungeonRoom] = []
	for i in layout.main_path:
		out.append(rooms[i])
	return out


func spawn_point(i: int) -> Vector3:
	var start := start_room()
	var spawns := start.get_node_or_null("Spawns")
	if spawns and spawns.get_child_count() > 0:
		return (spawns.get_child(i % spawns.get_child_count()) as Node3D).global_position
	return start.global_position + Vector3(0, 0.3, 0)


func _build_arena_traps() -> void:
	var throne := throne_room()
	var def := Tuning.trap_def(Game.rules.arena_trap_id) if Game.rules else null
	var sockets := throne.get_node_or_null("ArenaSockets") if throne else null
	if def == null or sockets == null:
		return
	for k in sockets.get_child_count():
		if k == 6:
			continue  # right in front of the dais
		var m := sockets.get_child(k) as Node3D
		var trap := Trap.create(def)
		trap.name = "Arena_%d" % k
		trap.room_index = throne.index
		trap.socket_index = 100 + k
		trap.level = self
		trap.transform = throne.transform * m.transform
		add_child(trap)
		traps.append(trap)
		arena_traps.append(trap)


func _build_puzzles() -> void:
	for r in rooms:
		if r.has_node("Puzzle"):
			var p := Puzzle.new()
			p.name = "Puzzle_%d" % r.index
			p.room = r
			p.heroes = heroes
			p.kind = Puzzle.kind_for(seed, r.index)
			p.transform = r.transform
			add_child(p)
			puzzles.append(p)


func campfire_room() -> DungeonRoom:
	for r in main_path_rooms():
		if r.room_id == "campfire":
			return r
	return null


## Furthest main path index any of these positions has reached.
func furthest_room(positions: Array) -> int:
	var best := 0
	for p in positions:
		var r := room_at(p)
		if r:
			best = maxi(best, r.main_path_index)
	return best


func throne_seat() -> Vector3:
	var t := throne_room()
	var m := t.get_node_or_null("Throne") as Node3D if t else null
	return m.global_position + t.global_transform.basis.z * 2.0 if m else throne_position()


func throne_position() -> Vector3:
	var t := throne_room()
	return t.global_position if t else Vector3.ZERO


func feature(room: DungeonRoom, node_name: String) -> Node3D:
	return room.get_node_or_null(node_name) as Node3D


## World transform of a trap socket.
func socket_transform(room_index: int, socket_index: int) -> Transform3D:
	return (rooms[room_index].trap_sockets()[socket_index] as Node3D).global_transform


## Just inside the doorway a room was entered from (trapdoors spit Fuzzies out here).
func entrance_point(room_index: int) -> Vector3:
	var pr := layout.rooms[room_index]
	for d in pr.used_doors:
		if pr.used_doors[d] == pr.parent:
			return pr.door_world(d) - RoomDef.dir_vector(pr.door_dir_world(d)) * 1.5 + Vector3.UP * 0.3
	return rooms[room_index].global_position + Vector3.UP * 0.3


## Block the Start room's exits during Boss Prep.
func set_start_barriers(on: bool) -> void:
	for b in _barriers:
		b.queue_free()
	_barriers.clear()
	if not on:
		return
	var pr := layout.rooms[0]
	for d in pr.used_doors:
		var dir := RoomDef.dir_vector(pr.door_dir_world(d))
		var b := RoomKit.seal(self, pr.door_world(d) - dir * 0.8, pr.door_dir_world(d))
		b.name = "StartBarrier%d" % d
		(b.get_child(1) as MeshInstance3D).material_override = GrayBox.material(Color(0.9, 0.8, 0.3, 1.0))
		_barriers.append(b)


## Rugs and pennants in the Boss's fur color in every room.
func apply_boss_decor(color: Color) -> void:
	if _decor:
		_decor.queue_free()
	_decor = Node3D.new()
	_decor.name = "BossDecor"
	add_child(_decor)
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_color = color.darkened(0.15)
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = color
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for r in rooms:
		var rug := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(minf(r.size.x * 0.35, 3.0), minf(r.size.z * 0.35, 4.0))
		rug.mesh = pm
		rug.material_override = rug_mat
		rug.position = Vector3(0, 0.015, 0)
		var holder := Node3D.new()
		holder.transform = r.global_transform
		_decor.add_child(holder)
		holder.add_child(rug)
		for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1)]:
			var flag := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.7, 1.2)
			flag.mesh = q
			flag.material_override = flag_mat
			flag.position = Vector3(corner.x * (r.size.x / 2 - 0.6), 2.8, corner.z * (r.size.z / 2 - 0.3))
			holder.add_child(flag)
