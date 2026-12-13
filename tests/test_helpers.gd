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
