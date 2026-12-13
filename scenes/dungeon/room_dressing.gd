class_name RoomDressing
## Set dressing that depends on what a room is for: the throne and its braziers,
## the campfire, treasure heaps, start-room banners and the ground outside the walls.
## Built when the level loads; none of it has collision.


static func dress(level: Node3D, rooms: Array, theme: Dictionary, seed_value: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Dressing"
	level.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dressing:%d" % seed_value)
	_ground(holder, rooms)
	for r: DungeonRoom in rooms:
		var room := Node3D.new()
		room.name = "Dress_%s" % r.name
		holder.add_child(room)
		room.global_transform = r.global_transform
		var w := r.size.x
		var d := r.size.z
		match r.room_id:
			"throne_room":
				var trim := Props.throne_trim()
				trim.position = Vector3(0, 0.6, -d / 2 + 2.45)
				room.add_child(trim)
				for x in [-1.0, 1.0]:
					for z in [-d / 2 + 3.4, d / 2 - 3.0]:
						var b := Props.brazier(Color(1.0, 0.5, 0.2), 1.3)
						b.position = Vector3(x * (w / 2 - 2.2), 0, z)
						room.add_child(b)
					var flag := Props.banner(Color(0.6, 0.1, 0.2), 1.3, 2.6)
					flag.position = Vector3(x * 3.6, 3.7, -d / 2 + RoomKit.WALL_T)
					room.add_child(flag)
				var carpet := Props.rug(Color(0.62, 0.1, 0.18), Vector2(2.6, d - 5.6))
				carpet.position = Vector3(0, 0, 1.6)
				room.add_child(carpet)
			"campfire":
				var fire := Props.campfire()
				room.add_child(fire)
				for k in 3:
					var a := TAU * k / 3.0 + 0.5
					var seat := Art.cyl(room, 0.28, 0.3, 1.5, Vector3(cos(a) * 2.3, 0.28, sin(a) * 2.3), Art.mat(&"bark", Color(0.85, 0.75, 0.7), false, "-", 0.8), Vector3(PI / 2, -a, 0), 10)
					seat.rotation = Vector3(0, -a, PI / 2)
			"start":
				for x in [-1.0, 1.0]:
					var flag := Props.banner(Color(0.2, 0.45, 0.5), 1.0, 2.0)
					flag.position = Vector3(x * 2.2, 3.5, d / 2 - RoomKit.WALL_T)
					flag.rotation.y = PI
					room.add_child(flag)
				var mat := Props.rug(Color(0.2, 0.42, 0.46), Vector2(5.4, 3.4))
				mat.position = Vector3(0, 0, 2.2)
				room.add_child(mat)
			"treasure_nook", "treasure_nook_b", "treasure_nook_c":
				for x in [-1.0, 1.0]:
					var pile := Props.gold_pile(rng, rng.randf_range(0.4, 0.6))
					pile.position = Vector3(x * (w / 2 - 1.2), 0.06, -d / 2 + 1.0)
					room.add_child(pile)
			"throne_gate":
				for x in [-1.0, 1.0]:
					var b := Props.brazier(Color(0.7, 0.4, 1.0), 1.2)
					b.position = Vector3(x * (w / 2 - 1.0), 0, d / 2 - 1.2)
					room.add_child(b)
		if r.room_id.begins_with("gauntlet"):
			for k in 4:
				var pile := Props.bones(rng)
				pile.position = Vector3((-1.0 if k % 2 == 0 else 1.0) * (w / 2 - 0.9), 0, rng.randf_range(-0.4, 0.4) * d)
				room.add_child(pile)
			for x in [-1.0, 1.0]:
				var ch := Props.chain(1.4)
				ch.position = Vector3(x * (w / 2 - RoomKit.WALL_T), 3.6, rng.randf_range(-0.3, 0.3) * d)
				ch.rotation.y = -x * PI / 2
				room.add_child(ch)
	return holder


## Dark bedrock under and around the dungeon, so the rooms don't float in a void
## when the Boss looks down from above.
static func _ground(holder: Node3D, rooms: Array) -> void:
	if rooms.is_empty():
		return
	var box: AABB = (rooms[0] as DungeonRoom).world_aabb()
	for r: DungeonRoom in rooms:
		box = box.merge(r.world_aabb())
	var mi := MeshInstance3D.new()
	mi.name = "Bedrock"
	var pm := PlaneMesh.new()
	pm.size = Vector2(box.size.x + 160.0, box.size.z + 160.0)
	mi.mesh = pm
	mi.position = Vector3(box.get_center().x, -0.45, box.get_center().z)
	mi.material_override = Art.mat(&"rock", Color(0.45, 0.42, 0.55))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
