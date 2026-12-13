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
var nav_region: NavigationRegion3D
var geometry: Node3D


func _ready() -> void:
	build()


func build() -> void:
	var gen := DungeonGenerator.new(Tuning.room_defs, Tuning.scaling)
	layout = gen.generate(seed, heroes)
	if layout == null:
		return
	GrayBox.add_default_lighting(self)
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


func throne_position() -> Vector3:
	var t := throne_room()
	return t.global_position if t else Vector3.ZERO


func feature(room: DungeonRoom, node_name: String) -> Node3D:
	return room.get_node_or_null(node_name) as Node3D


## World transform of a trap socket.
func socket_transform(room_index: int, socket_index: int) -> Transform3D:
	return (rooms[room_index].trap_sockets()[socket_index] as Node3D).global_transform
