class_name DungeonLayout
extends RefCounted
## Result of the generator: plain data, identical on every machine for the same seed.

class PlacedRoom:
	var def: RoomDef
	var origin := Vector3.ZERO
	var quarter_turns := 0          ## rotation about +Y in 90° steps
	var zone := 0
	var main_index := -1            ## position on the main path, -1 for branch rooms
	var parent := -1                ## room this one was attached to
	var used_doors: Dictionary = {} ## door index -> connected room index
	var aabb: AABB

	func basis() -> Basis:
		return Basis(Vector3.UP, quarter_turns * PI / 2)

	func xform() -> Transform3D:
		return Transform3D(basis(), origin)

	func door_world(i: int) -> Vector3:
		return DungeonLayout.snap(xform() * def.door_positions[i])

	func door_dir_world(i: int) -> int:
		return RoomDef.vector_dir(basis() * RoomDef.dir_vector(def.door_dirs[i]))

	func free_doors() -> Array:
		var out: Array = []
		for i in def.door_positions.size():
			if not used_doors.has(i):
				out.append(i)
		return out

var seed := 0
var version := 0
var heroes := 0
var rooms: Array[PlacedRoom] = []
var main_path: PackedInt32Array = []
## [room_index, door_index] for every doorway that must be walled up
var sealed: Array = []
## { room, socket, trap } trap assignments
var traps: Array = []
## { room, point } loot placements
var loot: Array = []
## { room, point } weapon chest placements
var chests: Array = []
var attempts := 0


static func snap(v: Vector3) -> Vector3:
	return v.snapped(Vector3(0.01, 0.01, 0.01))


func room_count() -> int:
	return rooms.size()


func throne_index() -> int:
	return main_path[main_path.size() - 1] if main_path.size() > 0 else -1


## Order-stable text form of everything the builder uses. Its hash is compared across peers.
func canonical_string() -> String:
	var parts: PackedStringArray = ["v%d s%d h%d" % [version, seed, heroes]]
	for r in rooms:
		var used := r.used_doors.keys()
		used.sort()
		parts.append("%s@%s r%d z%d m%d p%d d%s" % [r.def.id, r.origin, r.quarter_turns, r.zone, r.main_index, r.parent, str(used)])
	parts.append("seal%s" % str(sealed))
	for t in traps:
		parts.append("t%d.%d=%s" % [t.room, t.socket, t.trap])
	for l in loot:
		parts.append("l%d.%d" % [l.room, l.point])
	for c in chests:
		parts.append("c%d.%d" % [c.room, c.point])
	return "|".join(parts)


func layout_hash() -> int:
	return hash(canonical_string())


## Breadth-first search over door connections from the Start room.
func reachable_from_start() -> Dictionary:
	var seen := {0: true}
	var queue := [0]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for d in rooms[i].used_doors:
			var j: int = rooms[i].used_doors[d]
			if not seen.has(j):
				seen[j] = true
				queue.append(j)
	return seen
