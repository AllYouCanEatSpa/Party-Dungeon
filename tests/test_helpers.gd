class_name TestHelpers
## Shared builders for tests.

const FUZZY_SCENE := preload("res://scenes/fuzzy/fuzzy.tscn")


static func floor_box(parent: Node, size: Vector3 = Vector3(40, 1, 40)) -> StaticBody3D:
	return GrayBox.box(parent, "Floor", size, Vector3(0, -size.y / 2, 0), GrayBox.FLOOR)


static func fuzzy(parent: Node, pos: Vector3 = Vector3.ZERO, stats: FuzzyStats = null) -> Fuzzy:
	var f: Fuzzy = FUZZY_SCENE.instantiate()
	if stats:
		f.stats = stats
	f.position = pos
	parent.add_child(f)
	return f


static func settle(t: TestCase, frames: int = 20) -> void:
	await t.physics_frames(frames)


## Navigation maps sync asynchronously; wait until the map has polygons under `probe`.
static func wait_nav_ready(t: TestCase, map: RID, probe: Vector3, max_frames: int = 240) -> void:
	for i in max_frames:
		await t.tree.physics_frame
		var c := NavigationServer3D.map_get_closest_point(map, probe)
		if c != Vector3.ZERO and c.distance_to(probe) < 2.0:
			return
