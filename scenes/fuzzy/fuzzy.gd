class_name Fuzzy
extends CharacterBody3D
## A Fuzzy: the round little creature every player controls.
## Phase 0: placeholder body (capsule + googly eyes). Movement arrives in Phase 1.

@export var fur_color: Color = Color(0.95, 0.55, 0.75)

var stats: FuzzyStats
var body_mesh: MeshInstance3D
var _pupils: Array[MeshInstance3D] = []
var _pupil_offsets: Array[Vector3] = []
var _pupil_velocity: Array[Vector3] = []


func _ready() -> void:
	stats = Tuning.fuzzy
	_build_body()


func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = stats.radius
	shape.height = stats.height
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	col.position.y = stats.height * 0.5
	add_child(col)

	var mesh := CapsuleMesh.new()
	mesh.radius = stats.radius
	mesh.height = stats.height
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	body_mesh.mesh = mesh
	body_mesh.position.y = stats.height * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = fur_color
	mat.roughness = 1.0
	body_mesh.material_override = mat
	add_child(body_mesh)

	for side in [-1.0, 1.0]:
		_add_googly_eye(Vector3(side * stats.radius * 0.42, stats.height * 0.72, -stats.radius * 0.88))


func set_fur_color(c: Color) -> void:
	fur_color = c
	if body_mesh and body_mesh.material_override:
		(body_mesh.material_override as StandardMaterial3D).albedo_color = c


func _add_googly_eye(pos: Vector3) -> void:
	var white := MeshInstance3D.new()
	var white_mesh := SphereMesh.new()
	white_mesh.radius = 0.12
	white_mesh.height = 0.24
	white.mesh = white_mesh
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color.WHITE
	white.material_override = wm
	white.position = pos
	add_child(white)

	var pupil := MeshInstance3D.new()
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.055
	pupil_mesh.height = 0.11
	pupil.mesh = pupil_mesh
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.05, 0.05, 0.05)
	pupil.material_override = pm
	var rest := Vector3(0, 0, -0.085)
	pupil.position = rest
	white.add_child(pupil)
	_pupils.append(pupil)
	_pupil_offsets.append(rest)
	_pupil_velocity.append(Vector3.ZERO)


func _process(delta: float) -> void:
	_wobble_eyes(delta)


## Googly pupils lag behind body motion and swing back, like a spring.
func _wobble_eyes(delta: float) -> void:
	var local_vel := global_transform.basis.inverse() * velocity
	for i in _pupils.size():
		var rest := Vector3(0, -0.02, -0.085)
		var p := _pupils[i].position
		var accel := (rest - p) * 120.0 - _pupil_velocity[i] * 8.0 - local_vel * 0.6
		_pupil_velocity[i] += accel * delta
		p += _pupil_velocity[i] * delta
		var flat := Vector2(p.x, p.y).limit_length(0.05)
		_pupils[i].position = Vector3(flat.x, flat.y, -0.085)
