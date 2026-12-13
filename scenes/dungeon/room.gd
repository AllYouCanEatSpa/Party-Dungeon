class_name DungeonRoom
extends Node3D
## Root script of every room scene. The generator places rooms; this gives access to
## their markers: Doors/DoorN, TrapSockets/SocketN (meta "kind"), EggZones/*, Loot/*.

@export var room_id: String = ""
@export var size := Vector3(12, 4, 12)

## Set by the dungeon builder
var index := -1
var zone := 0
var main_path_index := -1


func doors() -> Array[Marker3D]:
	return _markers("Doors")


func trap_sockets() -> Array[Marker3D]:
	return _markers("TrapSockets")


func loot_points() -> Array[Marker3D]:
	return _markers("Loot")


func egg_zones() -> Array[Area3D]:
	var out: Array[Area3D] = []
	var n := get_node_or_null("EggZones")
	if n:
		for c in n.get_children():
			if c is Area3D:
				out.append(c)
	return out


func world_aabb() -> AABB:
	var corners := []
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			corners.append(global_transform * Vector3(size.x * x, 0, size.z * z))
	var a := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		a = a.expand(c)
	a.size.y = size.y
	return a


func contains_point(p: Vector3) -> bool:
	var local := global_transform.affine_inverse() * p
	return absf(local.x) <= size.x / 2 and absf(local.z) <= size.z / 2 and local.y > -1.0 and local.y < size.y + 2.0


func _markers(group_name: String) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	var n := get_node_or_null(group_name)
	if n:
		for c in n.get_children():
			if c is Marker3D:
				out.append(c)
	return out
