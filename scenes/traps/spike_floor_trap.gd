class_name SpikeFloorTrap
extends Trap
## A plate of hidden spikes. Telegraph: plate glows and spikes peek. Active: spikes
## shoot up, hurting and popping up anyone standing on it.

const HALF := 1.3
var _plate: MeshInstance3D
var _plate_mat: StandardMaterial3D
var _spikes: Node3D


func _build() -> void:
	# an iron plate in a stone frame, drilled with a hole for every spike
	_plate = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(HALF * 2, 0.06, HALF * 2)
	_plate.mesh = pm
	_plate.position.y = 0.03
	_plate_mat = Art.live(&"metal", Art.IRON)
	_plate.material_override = _plate_mat
	add_child(_plate)
	var frame := Art.mat(&"metal", Art.DARK_IRON, false)
	for side in [-1.0, 1.0]:
		Art.box(self, Vector3(HALF * 2 + 0.24, 0.1, 0.12), Vector3(0, 0.05, side * (HALF + 0.06)), frame)
		Art.box(self, Vector3(0.12, 0.1, HALF * 2 + 0.24), Vector3(side * (HALF + 0.06), 0.05, 0), frame)
	_spikes = Node3D.new()
	_spikes.name = "Spikes"
	_spikes.position.y = -0.45
	add_child(_spikes)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.13
	cone.height = 0.5
	cone.radial_segments = 8
	var hole := CylinderMesh.new()
	hole.top_radius = 0.15
	hole.bottom_radius = 0.15
	hole.height = 0.01
	hole.radial_segments = 10
	var steel := Art.shiny(Art.STEEL, 0.22)
	var dark := Art.paint(Art.INK, 1.0)
	for x in 4:
		for z in 4:
			var at := Vector3(-HALF + 0.33 + x * 0.65, 0.25, -HALF + 0.33 + z * 0.65)
			var s := Art.mesh(_spikes, cone, steel, at)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Art.mesh(self, hole, dark, Vector3(at.x, 0.063, at.z)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
