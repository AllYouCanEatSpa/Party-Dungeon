class_name BouncePadTrap
extends Trap
## A spring panel hidden in the floor. Telegraph: it creaks and wobbles. Active: it
## fires everyone on it high into the air, tumbling. No damage, lots of yelling.

const HALF := 1.1
var _panel: MeshInstance3D
var _mat: StandardMaterial3D


func _build() -> void:
	# a copper spring plate with arrows pointing up
	_panel = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(HALF * 2, 0.08, HALF * 2)
	_panel.mesh = b
	_panel.position.y = 0.04
	_mat = Art.live(&"metal", Art.COPPER)
	_panel.material_override = _mat
	add_child(_panel)
	var mark := Art.paint(Color(0.25, 0.14, 0.1), 0.8)
	for k in 2:
		for side in [-1.0, 1.0]:
			Art.box(_panel, Vector3(0.7, 0.02, 0.14), Vector3(side * 0.24, 0.045, -0.3 + k * 0.6), mark, Vector3(0, side * 0.6, 0))
	var coil := Art.paint(Art.DARK_IRON, 0.4, 0.8)
	for k in 3:
		Art.torus(_panel, 0.28, 0.36, Vector3(0, -0.1 - k * 0.14, 0), coil)


func _telegraph_tick(p: float) -> void:
	_mat.emission = def.icon_color * (0.3 + 0.7 * absf(sin(p * PI * 4.0)))
	_panel.rotation.x = sin(p * PI * 12.0) * 0.04


func _on_active() -> void:
	_mat.emission = Color.BLACK
	_panel.rotation.x = 0.0
	var tw := create_tween()
	tw.tween_property(_panel, "position:y", 0.6, 0.06)
	tw.tween_property(_panel, "position:y", 0.04, 0.3)


func _host_active(_delta: float) -> void:
	for f in fuzzies_in_box(Vector3(HALF, 0, HALF)):
		if f.is_boss_form or _hit_this_activation.has(f):
			continue
		_hit_this_activation[f] = true
		var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * def.knockback
		f.apply_knockback(side + Vector3.UP * def.lift, true)
		Events.trap_hit.emit(self, f)
