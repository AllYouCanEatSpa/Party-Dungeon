class_name RoomKit
## The gray-box room kit (GDD §9). One spec per room type; build() makes the room
## scene tree and its RoomDef from the same data. tools/build_room_kit.gd saves them
## to scenes/dungeon/rooms/*.tscn and data/rooms/*.tres.

const CELL := 4.0
const WALL_H := 4.0
const WALL_T := 0.5
const DOOR_W := 2.6
const DOOR_H := 3.0
const EGG_ZONE_LAYER := 1 << 9
## Tint for coping stones, plinths and pillar caps (a little darker than the walls)
const TRIM := Color(0.8, 0.78, 0.86)

const SPECS := [
	{"id": "start", "tags": ["start"], "cells": Vector2i(3, 3), "doors": [["N", 1], ["E", 1], ["W", 1]], "budget": 0, "floor_sockets": false, "features": ["spawns"], "color": Color(0.5, 0.6, 0.55)},
	{"id": "corridor", "tags": ["corridor"], "weight": 3.0, "cells": Vector2i(1, 3), "doors": [["N", 0], ["S", 0]], "budget": 1, "swing": true},
	{"id": "corridor_bend", "tags": ["corridor"], "weight": 2.0, "cells": Vector2i(2, 2), "doors": [["S", 0], ["E", 1]], "budget": 1},
	{"id": "hall", "tags": ["hall"], "weight": 2.0, "cells": Vector2i(3, 4), "doors": [["N", 1], ["S", 1], ["E", 2], ["W", 1]], "budget": 2, "features": ["pillars"], "wall_sockets": true, "chest": "corner"},
	{"id": "junction", "tags": ["junction"], "weight": 1.5, "cells": Vector2i(3, 3), "doors": [["N", 1], ["E", 1], ["S", 1], ["W", 1]], "budget": 1, "chest": "corner"},
	{"id": "gauntlet", "tags": ["gauntlet"], "weight": 1.5, "cells": Vector2i(2, 5), "doors": [["N", 1], ["S", 0]], "budget": 4, "wall_sockets": true, "chest": "corner", "color": Color(0.6, 0.5, 0.5)},
	{"id": "puzzle_room", "tags": ["puzzle"], "weight": 1.0, "cells": Vector2i(3, 3), "doors": [["N", 1], ["S", 1]], "budget": 1, "features": ["puzzle"], "chest": "corner", "color": Color(0.5, 0.55, 0.65)},
	{"id": "treasure_nook", "tags": ["nook"], "weight": 1.0, "cells": Vector2i(2, 2), "doors": [["S", 0]], "budget": 1, "features": ["loot"], "chest": "back", "color": Color(0.7, 0.62, 0.4)},
	# Phase 9 variants (3+ per combat room type)
	{"id": "corridor_zig", "tags": ["corridor"], "weight": 2.0, "cells": Vector2i(2, 3), "doors": [["S", 0], ["N", 1]], "budget": 2, "features": ["crates"]},
	{"id": "hall_b", "tags": ["hall"], "weight": 1.5, "cells": Vector2i(3, 4), "doors": [["N", 1], ["S", 1], ["E", 1], ["W", 2]], "budget": 2, "features": ["pillars_diag"], "wall_sockets": true, "chest": "corner"},
	{"id": "hall_c", "tags": ["hall"], "weight": 1.5, "cells": Vector2i(4, 3), "doors": [["N", 2], ["S", 1], ["E", 1], ["W", 1]], "budget": 3, "features": ["crates"], "wall_sockets": true, "chest": "corner"},
	{"id": "junction_b", "tags": ["junction"], "weight": 1.2, "cells": Vector2i(3, 3), "doors": [["N", 1], ["E", 1], ["S", 1], ["W", 1]], "budget": 2, "features": ["crates"], "chest": "corner"},
	{"id": "junction_c", "tags": ["junction"], "weight": 1.0, "cells": Vector2i(4, 4), "doors": [["N", 1], ["E", 2], ["S", 2], ["W", 1]], "budget": 2, "features": ["pillars_diag"], "chest": "corner"},
	{"id": "gauntlet_b", "tags": ["gauntlet"], "weight": 1.2, "cells": Vector2i(2, 6), "doors": [["N", 1], ["S", 0]], "budget": 5, "wall_sockets": true, "features": ["crates"], "chest": "corner", "color": Color(0.6, 0.5, 0.5)},
	{"id": "gauntlet_c", "tags": ["gauntlet"], "weight": 1.0, "cells": Vector2i(3, 5), "doors": [["N", 1], ["S", 1]], "budget": 4, "wall_sockets": true, "features": ["pillars"], "chest": "corner", "color": Color(0.6, 0.5, 0.5)},
	{"id": "puzzle_room_b", "tags": ["puzzle"], "weight": 1.0, "cells": Vector2i(3, 4), "doors": [["N", 1], ["S", 1]], "budget": 1, "features": ["puzzle"], "color": Color(0.5, 0.55, 0.65)},
	{"id": "puzzle_room_c", "tags": ["puzzle"], "weight": 1.0, "cells": Vector2i(4, 3), "doors": [["N", 2], ["S", 1]], "budget": 1, "features": ["puzzle"], "color": Color(0.5, 0.55, 0.65)},
	{"id": "treasure_nook_b", "tags": ["nook"], "weight": 1.0, "cells": Vector2i(3, 2), "doors": [["S", 1]], "budget": 1, "features": ["loot"], "chest": "back", "color": Color(0.7, 0.62, 0.4)},
	{"id": "treasure_nook_c", "tags": ["nook"], "weight": 1.0, "cells": Vector2i(2, 3), "doors": [["S", 0]], "budget": 2, "features": ["loot", "crates"], "chest": "back", "color": Color(0.7, 0.62, 0.4)},
	{"id": "campfire", "tags": ["campfire"], "cells": Vector2i(3, 3), "doors": [["N", 1], ["S", 1]], "budget": 0, "floor_sockets": false, "features": ["campfire"], "chest": "corner", "color": Color(0.6, 0.5, 0.4)},
	{"id": "throne_gate", "tags": ["throne_gate"], "cells": Vector2i(3, 2), "doors": [["N", 1], ["S", 1]], "budget": 1, "features": ["gate"], "color": Color(0.45, 0.4, 0.5)},
	{"id": "throne_room", "tags": ["throne"], "cells": Vector2i(5, 5), "doors": [["S", 2]], "budget": 0, "floor_sockets": false, "features": ["throne"], "color": Color(0.5, 0.42, 0.55)},
]

const SIDES := {"N": RoomDef.Dir.N, "E": RoomDef.Dir.E, "S": RoomDef.Dir.S, "W": RoomDef.Dir.W}


static func spec(id: String) -> Dictionary:
	for s in SPECS:
		if s.id == id:
			return s
	return {}


## Door position (on the room's outer edge, floor level) for side + cell index.
static func door_local(cells: Vector2i, side: String, c: int) -> Vector3:
	var w := cells.x * CELL
	var d := cells.y * CELL
	match side:
		"N": return Vector3(-w / 2 + (c + 0.5) * CELL, 0, -d / 2)
		"S": return Vector3(-w / 2 + (c + 0.5) * CELL, 0, d / 2)
		"E": return Vector3(w / 2, 0, -d / 2 + (c + 0.5) * CELL)
		_: return Vector3(-w / 2, 0, -d / 2 + (c + 0.5) * CELL)


static func make_def(s: Dictionary) -> RoomDef:
	var def := RoomDef.new()
	def.id = s.id
	def.tags = PackedStringArray(s.tags)
	def.weight = s.get("weight", 1.0)
	def.zone = s.get("zone", 0)
	def.size_cells = s.cells
	def.cell_size = CELL
	def.trap_budget = s.get("budget", 1)
	for door in s.doors:
		def.door_positions.append(door_local(s.cells, door[0], door[1]))
		def.door_dirs.append(SIDES[door[0]])
	for sock in sockets(s):
		def.socket_positions.append(sock.pos)
		def.socket_kinds.append(sock.kind)
		def.socket_yaws.append(sock.yaw)
	for p in loot_points(s):
		def.loot_positions.append(p)
	var cs: Variant = chest_spot(s)
	if cs != null:
		def.chest_positions.append(cs)
	return def


## Where a weapon chest can stand in this room, or null.
static func chest_spot(s: Dictionary) -> Variant:
	var cells: Vector2i = s.cells
	var w := cells.x * CELL
	var d := cells.y * CELL
	match s.get("chest", ""):
		"corner":
			return Vector3(w / 2 - 1.4, 0, -d / 2 + 1.4)
		"back":
			return Vector3(0, 0, -d / 2 + 1.3)
	return null


static func sockets(s: Dictionary) -> Array:
	var out: Array = []
	var cells: Vector2i = s.cells
	var w := cells.x * CELL
	var d := cells.y * CELL
	if s.get("floor_sockets", true):
		for cx in cells.x:
			for cz in cells.y:
				out.append({"kind": "floor", "pos": Vector3(-w / 2 + (cx + 0.5) * CELL, 0, -d / 2 + (cz + 0.5) * CELL), "yaw": 0.0})
	if s.get("swing", false):
		for cz in cells.y:
			out.append({"kind": "swing", "pos": Vector3(0, 0, -d / 2 + (cz + 0.5) * CELL), "yaw": 0.0})
	if s.get("wall_sockets", false):
		for cz in cells.y:
			var z := -d / 2 + (cz + 0.5) * CELL
			out.append({"kind": "wall", "pos": Vector3(-w / 2 + WALL_T, 1.0, z), "yaw": -PI / 2})
			out.append({"kind": "wall", "pos": Vector3(w / 2 - WALL_T, 1.0, z), "yaw": PI / 2})
	return out


static func loot_points(s: Dictionary) -> Array:
	if s.get("features", []).has("loot"):
		return [Vector3(0, 0.5, -1.0), Vector3(-1.5, 0.5, 0.5), Vector3(1.5, 0.5, 0.5)]
	return []


## Builds the room's node tree. Every node is owned by the root so it can be packed.
static func build(s: Dictionary) -> DungeonRoom:
	var room := DungeonRoom.new()
	room.name = s.id.to_pascal_case()
	room.room_id = s.id
	var cells: Vector2i = s.cells
	var w := cells.x * CELL
	var d := cells.y * CELL
	room.size = Vector3(w, WALL_H, d)
	var color: Color = s.get("color", GrayBox.FLOOR)

	var geo := _child(room, room, Node3D.new(), "Geometry")
	_box(room, geo, "Floor", Vector3(w, 0.5, d), Vector3(0, -0.25, 0), color, &"stone_floor")
	var doors_by_side := {"N": [], "E": [], "S": [], "W": []}
	for door in s.doors:
		doors_by_side[door[0]].append(door[1])
	for side in ["N", "S", "E", "W"]:
		_wall_side(room, geo, side, cells, doors_by_side[side])

	var doors := _child(room, room, Node3D.new(), "Doors")
	var i := 0
	for door in s.doors:
		var m := Marker3D.new()
		m.position = door_local(cells, door[0], door[1])
		m.basis = Basis.looking_at(RoomDef.dir_vector(SIDES[door[0]]), Vector3.UP)
		m.set_meta("dir", SIDES[door[0]])
		_child(room, doors, m, "Door%d" % i)
		i += 1

	var socks := _child(room, room, Node3D.new(), "TrapSockets")
	i = 0
	for sock in sockets(s):
		var m := Marker3D.new()
		m.position = sock.pos
		m.rotation.y = sock.yaw
		m.set_meta("kind", sock.kind)
		_child(room, socks, m, "Socket%d" % i)
		i += 1

	var eggs := _child(room, room, Node3D.new(), "EggZones")
	var zone := Area3D.new()
	zone.collision_layer = EGG_ZONE_LAYER
	zone.collision_mask = 0
	zone.monitoring = false
	_child(room, eggs, zone, "Zone0")
	var zs := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(maxf(w - 2.0, 1.0), 1.0, maxf(d - 2.0, 1.0))
	zs.shape = zb
	zs.position.y = 0.5
	_child(room, zone, zs, "Shape")

	var loot := _child(room, room, Node3D.new(), "Loot")
	i = 0
	for p in loot_points(s):
		var m := Marker3D.new()
		m.position = p
		_child(room, loot, m, "Loot%d" % i)
		i += 1

	var cs: Variant = chest_spot(s)
	if cs != null:
		var cm := Marker3D.new()
		cm.position = cs
		var chests := _child(room, room, Node3D.new(), "Chests")
		_child(room, chests, cm, "Chest0")
	_features(room, geo, s)
	return room


static func _features(room: Node3D, geo: Node3D, s: Dictionary) -> void:
	var feats: Array = s.get("features", [])
	var cells: Vector2i = s.cells
	if feats.has("pillars"):
		for x in [-1.0, 1.0]:
			var pp := Vector3(x * cells.x * CELL * 0.2, WALL_H / 2, 0)
			_box(room, geo, "Pillar%d" % int(x), Vector3(0.9, WALL_H, 0.9), pp, GrayBox.WALL)
			_pillar_trim(room, geo, "Pillar%d" % int(x), pp, 0.9)
	if feats.has("pillars_diag"):
		var k := 0
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				var pp := Vector3(x * cells.x * CELL * 0.25, WALL_H / 2, z * cells.y * CELL * 0.25)
				_box(room, geo, "PillarD%d" % k, Vector3(0.8, WALL_H, 0.8), pp, GrayBox.WALL)
				_pillar_trim(room, geo, "PillarD%d" % k, pp, 0.8)
				k += 1
	if feats.has("crates"):
		# low cover you can hop over (stays off the middle so paths stay open)
		var spots := [Vector2(-0.3, -0.2), Vector2(0.3, 0.15), Vector2(-0.25, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.05)]
		var k := 0
		for sp in spots:
			var p := Vector3(sp.x * cells.x * CELL, 0, sp.y * cells.y * CELL)
			var blocked := false
			for door in s.doors:
				if door_local(cells, door[0], door[1]).distance_to(p) < 3.6:
					blocked = true  # keep doorways clear for walking and the navmesh
			if blocked or k >= 3:
				continue
			var cp := Vector3(sp.x * cells.x * CELL, 0.45, sp.y * cells.y * CELL)
			_box(room, geo, "Cover%d" % k, Vector3(1.1, 0.9, 1.1), cp, Color.WHITE, &"wood")
			# iron-bound lid and base so it reads as a heavy crate
			_deco(room, geo, "Cover%dLid" % k, Vector3(1.18, 0.1, 1.18), cp + Vector3(0, 0.43, 0), &"wood", Art.DARK_WOOD)
			_deco(room, geo, "Cover%dBase" % k, Vector3(1.18, 0.1, 1.18), cp + Vector3(0, -0.4, 0), &"wood", Art.DARK_WOOD)
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					_deco(room, geo, "Cover%dPost%d%d" % [k, int(cx), int(cz)], Vector3(0.14, 0.9, 0.14), cp + Vector3(cx * 0.52, 0, cz * 0.52), &"metal", Art.DARK_IRON)
			k += 1
	if feats.has("spawns"):
		var spawns := _child(room, room, Node3D.new(), "Spawns")
		for k in 6:
			var m := Marker3D.new()
			m.position = Vector3((k % 3 - 1) * 1.8, 0.2, 1.5 + (k / 3) * 1.8)
			_child(room, spawns, m, "Spawn%d" % k)
	if feats.has("campfire"):
		var m := Marker3D.new()
		_child(room, room, m, "Campfire")
		_box(room, geo, "FirePit", Vector3(1.4, 0.3, 1.4), Vector3(0, 0.15, 0), Color.WHITE, &"cobble")
	if feats.has("gate"):
		var m := Marker3D.new()
		m.position = Vector3(0, 0, -cells.y * CELL / 2 + 0.6)
		_child(room, room, m, "Gate")
	if feats.has("throne"):
		var t := Marker3D.new()
		t.position = Vector3(0, 0.6, -cells.y * CELL / 2 + 3.0)
		_child(room, room, t, "Throne")
		_box(room, geo, "Dais", Vector3(5, 0.6, 3), Vector3(0, 0.3, -cells.y * CELL / 2 + 2.5), Color(0.55, 0.45, 0.6), &"stone_floor")
		_deco(room, geo, "DaisStep", Vector3(5.8, 0.3, 3.4), Vector3(0, 0.15, -cells.y * CELL / 2 + 2.7), &"stone_floor", Art.hue_tint(Color(0.55, 0.45, 0.6)))
		_deco(room, geo, "DaisTrim", Vector3(5.06, 0.1, 3.06), Vector3(0, 0.5, -cells.y * CELL / 2 + 2.5), &"metal", Art.GOLD)
		_box(room, geo, "ThroneSeat", Vector3(1.4, 2.2, 1.0), Vector3(0, 1.7, -cells.y * CELL / 2 + 1.6), Art.GOLD, &"metal")
		var arena := _child(room, room, Node3D.new(), "ArenaSockets")
		for k in 8:
			var m := Marker3D.new()
			var a := TAU * k / 8.0
			m.position = Vector3(cos(a) * 6.0, 0, sin(a) * 6.0 + 1.0)
			m.set_meta("kind", "floor")
			_child(room, arena, m, "Arena%d" % k)
	if feats.has("puzzle"):
		var m := Marker3D.new()
		m.position = Vector3(0, 0, 0)
		_child(room, room, m, "Puzzle")


static func _wall_side(room: Node3D, geo: Node3D, side: String, cells: Vector2i, door_cells: Array) -> void:
	var w := cells.x * CELL
	var d := cells.y * CELL
	var along := w if side in ["N", "S"] else d
	var count := cells.x if side in ["N", "S"] else cells.y
	# Intervals along the wall that are solid (from -along/2 to +along/2)
	var gaps: Array = []
	for c in door_cells:
		var mid: float = -along / 2 + (c + 0.5) * CELL
		gaps.append([mid - DOOR_W / 2, mid + DOOR_W / 2])
	gaps.sort_custom(func(a, b): return a[0] < b[0])
	var segments: Array = []
	var cursor := -along / 2
	for g in gaps:
		if g[0] > cursor:
			segments.append([cursor, g[0], 0.0, WALL_H])
		segments.append([g[0], g[1], DOOR_H, WALL_H])  # lintel
		cursor = g[1]
	if cursor < along / 2:
		segments.append([cursor, along / 2, 0.0, WALL_H])
	var k := 0
	for seg in segments:
		var length: float = seg[1] - seg[0]
		var mid_a: float = (seg[0] + seg[1]) / 2.0
		var h: float = seg[3] - seg[2]
		var y: float = seg[2] + h / 2.0
		var size: Vector3
		var pos: Vector3
		match side:
			"N":
				size = Vector3(length, h, WALL_T)
				pos = Vector3(mid_a, y, -d / 2 + WALL_T / 2)
			"S":
				size = Vector3(length, h, WALL_T)
				pos = Vector3(mid_a, y, d / 2 - WALL_T / 2)
			"E":
				size = Vector3(WALL_T, h, length)
				pos = Vector3(w / 2 - WALL_T / 2, y, mid_a)
			_:
				size = Vector3(WALL_T, h, length)
				pos = Vector3(-w / 2 + WALL_T / 2, y, mid_a)
		_box(room, geo, "Wall%s%d" % [side, k], size, pos, GrayBox.WALL)
		# dressing (no collision): a coping stone on top and a plinth at the foot,
		# both only on the room's own side so neighbouring rooms never overlap
		var inward := Vector3(0, 0, 1) if side == "N" else (Vector3(0, 0, -1) if side == "S" else (Vector3(-1, 0, 0) if side == "E" else Vector3(1, 0, 0)))
		var run := Vector3(length, 0, 0) if side in ["N", "S"] else Vector3(0, 0, length)
		var thick := inward.abs()
		_deco(room, geo, "Cap%s%d" % [side, k], run + thick * (WALL_T + 0.12) + Vector3(0, 0.22, 0), Vector3(pos.x, WALL_H + 0.11, pos.z) + inward * 0.06, &"stone_floor", TRIM)
		if seg[2] == 0.0:
			_deco(room, geo, "Plinth%s%d" % [side, k], run + thick * 0.14 + Vector3(0, 0.34, 0), Vector3(pos.x, 0.17, pos.z) + inward * (WALL_T / 2 + 0.07), &"stone_floor", TRIM)
		else:
			# a timber door frame around the opening
			_deco(room, geo, "Lintel%s%d" % [side, k], run * ((length + 0.7) / length) + thick * 0.18 + Vector3(0, 0.36, 0), Vector3(pos.x, DOOR_H + 0.18, pos.z) + inward * (WALL_T / 2 + 0.09), &"wood", Art.DARK_WOOD)
			for e in [-1.0, 1.0]:
				_deco(room, geo, "Post%s%d%d" % [side, k, int(e)], run.normalized() * 0.3 + thick * 0.16 + Vector3(0, DOOR_H, 0), Vector3(pos.x, DOOR_H / 2, pos.z) + run.normalized() * e * (length / 2 + 0.15) + inward * (WALL_T / 2 + 0.08), &"wood", Art.DARK_WOOD)
		k += 1
	var _unused := count


## Wall piece that seals an unused doorway (placed by the dungeon builder).
static func seal(parent: Node3D, door_pos: Vector3, dir: int) -> StaticBody3D:
	var v := RoomDef.dir_vector(dir)
	var size := Vector3(DOOR_W + 0.2, DOOR_H, WALL_T) if absf(v.z) > 0.5 else Vector3(WALL_T, DOOR_H, DOOR_W + 0.2)
	return GrayBox.box(parent, "Seal", size, door_pos - v * (WALL_T / 2) + Vector3.UP * DOOR_H / 2, GrayBox.WALL)


static func _pillar_trim(room: Node, geo: Node, base_name: String, pos: Vector3, width: float) -> void:
	_deco(room, geo, base_name + "Base", Vector3(width + 0.3, 0.4, width + 0.3), Vector3(pos.x, 0.2, pos.z), &"stone_floor", TRIM)
	_deco(room, geo, base_name + "Foot", Vector3(width + 0.14, 0.18, width + 0.14), Vector3(pos.x, 0.49, pos.z), &"stone_floor", TRIM)
	_deco(room, geo, base_name + "Neck", Vector3(width + 0.14, 0.18, width + 0.14), Vector3(pos.x, WALL_H - 0.47, pos.z), &"stone_floor", TRIM)
	_deco(room, geo, base_name + "Cap", Vector3(width + 0.34, 0.4, width + 0.34), Vector3(pos.x, WALL_H - 0.18, pos.z), &"stone_floor", TRIM)


## A mesh with no collision (trim and dressing), saved with the room.
static func _deco(room: Node, parent: Node, deco_name: String, size: Vector3, pos: Vector3, kind: StringName, tint: Color = Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = deco_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	Art.tag(mi, kind, tint)
	parent.add_child(mi)
	mi.owner = room
	return mi


static func _box(room: Node, parent: Node, box_name: String, size: Vector3, pos: Vector3, color: Color, kind: StringName = &"") -> void:
	var body := GrayBox.box(parent, box_name, size, pos, color, kind)
	body.owner = room
	for c in body.get_children():
		c.owner = room


static func _child(room: Node, parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	node.owner = room
	return node
