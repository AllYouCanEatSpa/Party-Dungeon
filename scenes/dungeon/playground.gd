class_name Playground
extends Node3D
## Phase 1 playground: ramps, gaps, a swinging log, a bounce pad and crates, set in a
## walled garden courtyard under a daytime sky. Gameplay geometry (sizes, positions,
## names) is unchanged from the gray box; only materials and dressing are new.

const SPAWN := Vector3(0, 0.2, 6)
const LAWN := Color(0.86, 0.8, 0.7)
const STONE := Color(0.82, 0.8, 0.78)
const BRICK := Color(0.78, 0.62, 0.52)
const WOOD := Color(0.72, 0.52, 0.34)
const DARK_WOOD := Color(0.5, 0.34, 0.22)
const LEAVES := [Color(0.3, 0.55, 0.22), Color(0.36, 0.62, 0.25), Color(0.26, 0.48, 0.2)]

var log_hazard: SwingingLog
var bounce_pad: BouncePad


func _ready() -> void:
	GrayBox.add_outdoor_lighting(self)
	# Main lawn and a lower pit floor (fall into a gap and climb back out)
	GrayBox.box(self, "Floor", Vector3(30, 0.5, 24), Vector3(0, -0.25, 4), LAWN, "grass")
	GrayBox.box(self, "PitFloor", Vector3(30, 0.5, 14), Vector3(0, -3.25, -15), Color.WHITE, "dirt")
	GrayBox.box(self, "PitStairs", Vector3(3, 3, 3), Vector3(-13, -1.5, -9.5), STONE, "rock")
	# Stepping stones across the gap, and the far ledge
	GrayBox.box(self, "Island1", Vector3(3, 0.5, 3), Vector3(0, -0.25, -10.5), STONE, "tiles")
	GrayBox.box(self, "Island2", Vector3(3, 0.5, 3), Vector3(0, -0.25, -15), STONE, "tiles")
	GrayBox.box(self, "FarLedge", Vector3(30, 0.5, 4), Vector3(0, -0.25, -20), LAWN, "grass")
	# Pit walls so the gap reads as a dug-out trench, not floating slabs
	GrayBox.box(self, "PitWallN", Vector3(30, 3, 0.4), Vector3(0, -1.5, -22.2), STONE, "rock")
	_visual_box("PitFaceS", Vector3(30, 3, 0.1), Vector3(0, -1.75, -8.05), STONE, "rock")
	_visual_box("PitFaceN", Vector3(30, 3, 0.1), Vector3(0, -1.75, -17.95), STONE, "rock")
	_visual_box("PitFaceW", Vector3(0.5, 3, 14.4), Vector3(-15, -1.5, -15), STONE, "rock")
	_visual_box("PitFaceE", Vector3(0.5, 3, 14.4), Vector3(15, -1.5, -15), STONE, "rock")
	# Ramps up to the ledges
	var ramp := GrayBox.box(self, "Ramp", Vector3(3, 0.4, 7), Vector3(9, 1.1, 2), WOOD, "planks")
	ramp.rotation_degrees.x = 20
	GrayBox.box(self, "Ledge", Vector3(6, 2.5, 5), Vector3(9, 1.25, -3.5), BRICK, "bricks")
	var steep := GrayBox.box(self, "SteepRamp", Vector3(3, 0.4, 5), Vector3(-9, 1.3, 2), WOOD, "planks")
	steep.rotation_degrees.x = 32
	GrayBox.box(self, "HighLedge", Vector3(6, 2.8, 4), Vector3(-9, 1.4, -2.3), BRICK, "bricks")
	_visual_box("LedgeTop", Vector3(6.1, 0.06, 5.1), Vector3(9, 2.52, -3.5), STONE, "tiles")
	_visual_box("HighLedgeTop", Vector3(6.1, 0.06, 4.1), Vector3(-9, 2.82, -2.3), STONE, "tiles")
	# Perimeter walls with a stone coping
	GrayBox.box(self, "WallS", Vector3(30, 3, 0.5), Vector3(0, 1.5, 16), BRICK, "bricks")
	GrayBox.box(self, "WallW", Vector3(0.5, 3, 40), Vector3(-15, 1.5, -2), BRICK, "bricks")
	GrayBox.box(self, "WallE", Vector3(0.5, 3, 40), Vector3(15, 1.5, -2), BRICK, "bricks")
	_visual_box("CopingS", Vector3(30.4, 0.2, 0.7), Vector3(0, 3.1, 16), STONE, "tiles")
	_visual_box("CopingW", Vector3(0.7, 0.2, 40.4), Vector3(-15, 3.1, -2), STONE, "tiles")
	_visual_box("CopingE", Vector3(0.7, 0.2, 40.4), Vector3(15, 3.1, -2), STONE, "tiles")
	# A stone path from the spawn to the swing
	_visual_box("Path", Vector3(2.2, 0.04, 8.5), Vector3(0, 0.02, 5.5), STONE, "tiles")
	# Hazards
	log_hazard = SwingingLog.new()
	log_hazard.name = "SwingingLog"
	log_hazard.position = Vector3(0, 4.6, 0)
	log_hazard.rotation_degrees.y = 90
	add_child(log_hazard)
	_swing_frame(log_hazard)
	bounce_pad = BouncePad.new()
	bounce_pad.name = "BouncePad"
	bounce_pad.position = Vector3(5, 0, 8)
	add_child(bounce_pad)
	_garden()


## The swing's A-frame. The log hangs from a top beam that runs along the log, with a
## pair of splayed legs at each end, outside the log's reach, so the ropes meet the
## beam and the log swings clear between the legs.
func _swing_frame(log: SwingingLog) -> void:
	var pivot := log.position
	var axis := log.global_basis.x if log.is_inside_tree() else Basis.from_euler(log.rotation) * Vector3.RIGHT
	var swing_dir := axis.cross(Vector3.UP).normalized()
	var half := log.log_length * 0.5 + 0.55  # legs stand past the log's ends
	var beam_y := pivot.y + 0.15
	var beam := GrayBox.box(self, "LogFrameTop", Vector3(0.3, 0.3, half * 2.0 + 0.5), Vector3(pivot.x, beam_y, pivot.z), DARK_WOOD, "planks")
	beam.basis = Basis.looking_at(axis, Vector3.UP)
	var splay := 1.5
	for end: float in [-1.0, 1.0]:
		var top := pivot + axis * end * half + Vector3.UP * 0.15
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(top.x, 0.0, top.z) + swing_dir * side * splay
			_beam("LogFrameLeg", foot, top, 0.24, DARK_WOOD)
		# a cross brace between the two legs, up high so Fuzzies walk under it
		var brace_y := 3.0
		var t := brace_y / top.y
		var a := Vector3(top.x, 0.0, top.z) - swing_dir * splay
		var b := Vector3(top.x, 0.0, top.z) + swing_dir * splay
		_beam("LogFrameBrace", a.lerp(top, t), b.lerp(top, t), 0.16, DARK_WOOD)


## A wooden beam with collision from `a` to `b`.
func _beam(beam_name: String, a: Vector3, b: Vector3, thickness: float, color: Color) -> StaticBody3D:
	var length := a.distance_to(b)
	var body := GrayBox.box(self, beam_name, Vector3(thickness, thickness, length), (a + b) * 0.5, color, "planks")
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	body.basis = Basis.looking_at(dir, up)
	return body


## Mesh only, no collision: trims, path stones and faces that don't change gameplay.
func _visual_box(box_name: String, size: Vector3, pos: Vector3, color: Color, surface: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = Surfaces.material(surface, color)
	add_child(mi)
	return mi


## Lawn outside the walls with trees and bushes, so the courtyard isn't floating in a void.
func _garden() -> void:
	var holder := Node3D.new()
	holder.name = "Garden"
	add_child(holder)
	var lawn_mat := Surfaces.material("grass", LAWN)
	# four strips around the walls (not one big plane, which would cover the pit)
	for r in [
			[Vector3(-47.5, -0.02, 0), Vector2(65, 160)], [Vector3(47.5, -0.02, 0), Vector2(65, 160)],
			[Vector3(0, -0.02, 48.0), Vector2(30, 64)], [Vector3(0, -0.02, -52.2), Vector2(30, 60)]]:
		var part := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = r[1]
		part.mesh = pm
		part.position = r[0]
		part.material_override = lawn_mat
		holder.add_child(part)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_meadow(holder)
	var spots: Array[Vector3] = []
	for i in 26:
		var p := Vector3.ZERO
		for _try in 20:
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(22.0, 48.0)
			p = Vector3(cos(ang) * dist, 0, sin(ang) * dist - 2.0)
			if absf(p.x) > 19.0 or absf(p.z + 2.0) > 24.0:
				break
		spots.append(p)
	for p in spots:
		_tree(holder, p, rng)
	# bushes hugging the inside of the walls, clear of the ramps and the gap
	for i in 10:
		var z := rng.randf_range(7.0, 14.5)
		var x := (-1.0 if i % 2 == 0 else 1.0) * 14.1
		_bush(holder, Vector3(x, 0, z), rng)
	for i in 6:
		_bush(holder, Vector3(rng.randf_range(-13.5, 13.5), 0, 15.1), rng)


## Grass tufts and wildflowers on the lawn (two MultiMeshes, no collision).
func _meadow(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.035
	blade.height = 0.26
	blade.radial_segments = 3
	blade.rings = 1
	var blade_mat := Art.paint(Color(0.3, 0.5, 0.17), 1.0)
	blade_mat.vertex_color_use_as_albedo = true
	blade.material = blade_mat
	var flower := SphereMesh.new()
	flower.radius = 0.08
	flower.height = 0.11
	flower.radial_segments = 6
	flower.rings = 3
	var flower_mat := Art.paint(Color.WHITE, 0.7)
	flower_mat.vertex_color_use_as_albedo = true
	flower.material = flower_mat
	var blades: Array[Transform3D] = []
	var blade_cols: Array[Color] = []
	var flowers: Array[Transform3D] = []
	var flower_cols: Array[Color] = []
	var petals := [Color(1.0, 0.95, 0.8), Color(1.0, 0.8, 0.3), Color(1.0, 0.6, 0.75), Color(0.75, 0.7, 1.0)]
	for i in 900:
		# clumps: inside the courtyard (clear of the path) and scattered outside it
		var c := Vector3(rng.randf_range(-14.2, 14.2), 0, rng.randf_range(-7.4, 15.4))
		if i % 3 == 0:
			c = Vector3(rng.randf_range(-40.0, 40.0), 0, rng.randf_range(-40.0, 40.0))
			if absf(c.x) < 16.5 and c.z > -24.0 and c.z < 17.5:
				continue
		elif absf(c.x) < 1.6:
			continue
		var shade := Color(1, 1, 1).darkened(rng.randf_range(0.0, 0.3))
		for k in rng.randi_range(3, 6):
			var at := c + Vector3(rng.randf_range(-0.14, 0.14), 0, rng.randf_range(-0.14, 0.14))
			var s := rng.randf_range(0.7, 1.5)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3(1, s, 1))
			blades.append(Transform3D(b, at + Vector3(0, 0.12 * s, 0)))
			blade_cols.append(shade)
		if i % 3 == 1:
			flowers.append(Transform3D(Basis.IDENTITY, c + Vector3(rng.randf_range(-0.2, 0.2), 0.2, rng.randf_range(-0.2, 0.2))))
			flower_cols.append(petals[rng.randi() % petals.size()])
	for set_ in [[blade, blades, blade_cols, "Tufts"], [flower, flowers, flower_cols, "Flowers"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = set_[0]
		mm.instance_count = (set_[1] as Array).size()
		for j in mm.instance_count:
			mm.set_instance_transform(j, set_[1][j])
			mm.set_instance_color(j, set_[2][j])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = set_[3]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


func _tree(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	var s := rng.randf_range(0.8, 1.4)
	t.scale = Vector3.ONE * s
	parent.add_child(t)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.22
	tm.bottom_radius = 0.35
	tm.height = 3.2
	trunk.mesh = tm
	trunk.position.y = 1.6
	trunk.material_override = Surfaces.material("bark", Color(0.55, 0.4, 0.3), false, 1.0)
	t.add_child(trunk)
	for k in 3:
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(1.1, 1.6)
		sm.height = sm.radius * 1.8
		leaf.mesh = sm
		leaf.position = Vector3(rng.randf_range(-0.6, 0.6), 3.4 + k * 0.7, rng.randf_range(-0.6, 0.6))
		leaf.material_override = Surfaces.material("grass", LEAVES[rng.randi() % LEAVES.size()].lightened(0.35), false, 2.5)
		t.add_child(leaf)


func _bush(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	for k in 3:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.35, 0.6)
		sm.height = sm.radius * 1.6
		b.mesh = sm
		b.position = pos + Vector3(rng.randf_range(-0.5, 0.5), sm.radius * 0.6, rng.randf_range(-0.4, 0.4))
		b.material_override = Surfaces.material("grass", LEAVES[rng.randi() % LEAVES.size()].lightened(0.4), false, 1.5)
		parent.add_child(b)


## Props are spawned by the host through Main's PropSpawner so they exist on every peer.
func prop_spawns() -> Array:
	var out: Array = []
	for i in 6:
		out.append({"name": "Crate%d" % i, "pos": Vector3(-6 + (i % 3) * 1.2, 0.5 + (i / 3) * 0.7, 9)})
	return out
