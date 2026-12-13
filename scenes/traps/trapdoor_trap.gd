class_name TrapdoorTrap
extends Trap
## A hatch in the floor. Telegraph: it rattles. Active: it drops open and anyone on
## it falls to the cellar, losing a heart and climbing back out at the room entrance.

const HALF := 1.2
var _hatch: Node3D
var _mat: StandardMaterial3D


func _build() -> void:
	_hatch = Node3D.new()
	_hatch.name = "Hatch"
	_hatch.position = Vector3(-HALF, 0.04, 0)
	add_child(_hatch)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(HALF * 2, 0.08, HALF * 2)
	mi.mesh = m
	mi.position.x = HALF
	_mat = Art.live(&"wood", Color(0.8, 0.68, 0.6))
	mi.material_override = _mat
	_hatch.add_child(mi)
	# iron straps, hinges and a ring to pull
	var iron := Art.paint(Art.DARK_IRON, 0.45, 0.8)
	for z in [-0.7, 0.7]:
		Art.box(mi, Vector3(HALF * 2, 0.03, 0.16), Vector3(0, 0.05, z), iron)
		Art.cyl(mi, 0.07, 0.07, 0.3, Vector3(-HALF, 0.04, z), iron, Vector3(PI / 2, 0, 0), 8)
	Art.torus(mi, 0.08, 0.13, Vector3(HALF - 0.35, 0.06, 0), iron)


func _telegraph_tick(p: float) -> void:
	_hatch.rotation.z = sin(p * PI * 10.0) * 0.04
	_mat.emission = def.icon_color * 0.6 * p


func _on_active() -> void:
	_hatch.rotation.z = -1.4
	_mat.emission = Color.BLACK


func _host_active(_delta: float) -> void:
	for f in fuzzies_in_box(Vector3(HALF, 0, HALF), 1.0):
		if _hit_this_activation.has(f):
			continue
		hit_once(f, Vector3.ZERO)
		var dest: Vector3 = global_position + Vector3(0, 0.3, 0)
		if level and level.has_method("entrance_point"):
			dest = level.entrance_point(room_index)
		f.teleport_to(dest, f.rotation.y)


func _on_cooldown() -> void:
	_hatch.rotation.z = 0.0
