class_name RoomDef
extends Resource
## One room type the generator can place. Door and socket data mirror the room
## scene's Marker3D nodes so the generator never has to instance scenes
## (tools/build_room_kit.gd writes both from one spec; a test keeps them in sync).

enum Dir { N, E, S, W }

@export var id: String = ""
@export var scene: PackedScene
## Tags: start, corridor, hall, junction, gauntlet, puzzle, nook, campfire, throne_gate, throne
@export var tags: PackedStringArray = []
@export var weight: float = 1.0
## 0 = any zone, 1 = Zone 1 only, 2 = Zone 2 only
@export var zone: int = 0
@export var size_cells: Vector2i = Vector2i(3, 3)
@export var cell_size: float = 4.0
@export var door_positions: PackedVector3Array = []
@export var door_dirs: PackedInt32Array = []
@export var socket_positions: PackedVector3Array = []
@export var socket_kinds: PackedStringArray = []
@export var socket_yaws: PackedFloat32Array = []
@export var loot_positions: PackedVector3Array = []
## Spots where a weapon chest can be placed
@export var chest_positions: PackedVector3Array = []
@export var trap_budget: int = 1


func size() -> Vector3:
	return Vector3(size_cells.x * cell_size, 4.0, size_cells.y * cell_size)


func has_tag(t: String) -> bool:
	return tags.has(t)


static func dir_vector(d: int) -> Vector3:
	match d:
		Dir.N: return Vector3(0, 0, -1)
		Dir.E: return Vector3(1, 0, 0)
		Dir.S: return Vector3(0, 0, 1)
		_: return Vector3(-1, 0, 0)


static func vector_dir(v: Vector3) -> int:
	if absf(v.x) > absf(v.z):
		return Dir.E if v.x > 0 else Dir.W
	return Dir.S if v.z > 0 else Dir.N
