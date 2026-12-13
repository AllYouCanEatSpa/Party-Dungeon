class_name SpikeFloorTrap
extends Trap
## A plate of hidden spikes. Telegraph: plate glows and spikes peek. Active: spikes
## shoot up, hurting and popping up anyone standing on it.

const HALF := 1.3
var _plate: MeshInstance3D
var _plate_mat: StandardMaterial3D
var _spikes: Node3D


func _build() -> void:
	_plate = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(HALF * 2, 0.06, HALF * 2)
	_plate.mesh = pm
	_plate.position.y = 0.03
	_plate_mat = StandardMaterial3D.new()
	_plate_mat.albedo_color = Color(0.42, 0.4, 0.44)
	_plate_mat.emission_enabled = true
	_plate_mat.emission = Color.BLACK
	_plate.material_override = _plate_mat
	add_child(_plate)
	_spikes = Node3D.new()
	_spikes.name = "Spikes"
	_spikes.position.y = -0.45
	add_child(_spikes)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.14
	cone.height = 0.5
	for x in 4:
		for z in 4:
			var s := MeshInstance3D.new()
			s.mesh = cone
			s.material_override = GrayBox.material(Color(0.8, 0.8, 0.85))
			s.position = Vector3(-HALF + 0.33 + x * 0.65, 0.25, -HALF + 0.33 + z * 0.65)
			_spikes.add_child(s)


func _telegraph_tick(p: float) -> void:
	_plate_mat.emission = def.icon_color * (0.3 + 0.7 * absf(sin(p * PI * 4.0)))
	_spikes.position.y = lerpf(-0.45, -0.32, p)


func _on_active() -> void:
	_spikes.position.y = 0.0
	_plate_mat.emission = Color.BLACK


func _host_active(_delta: float) -> void:
	for f in fuzzies_in_box(Vector3(HALF, 0, HALF)):
		var out := f.global_position - global_position
		out.y = 0
		var push := out.normalized() * def.knockback if out.length() > 0.05 else Vector3.ZERO
		hit_once(f, push + Vector3.UP * def.lift)


func _on_cooldown() -> void:
	_spikes.position.y = -0.45
