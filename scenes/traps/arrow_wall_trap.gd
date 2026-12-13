class_name ArrowWallTrap
extends Trap
## Arrow slits in a wall. Telegraph: the slits glow and rattle. Active: a volley flies
## straight across the room; anyone in the lane gets hit and shoved along it.

const LANE_HALF := 0.9
const LANE_LEN := 12.0
var _slits: Array[MeshInstance3D] = []
var _slit_mat: StandardMaterial3D
var _arrows: Node3D


func _build() -> void:
	_slit_mat = StandardMaterial3D.new()
	_slit_mat.albedo_color = Color(0.15, 0.12, 0.1)
	_slit_mat.emission_enabled = true
	_slit_mat.emission = Color.BLACK
	for k in 3:
		var s := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 0.35, 0.06)
		s.mesh = b
		s.material_override = _slit_mat
		s.position = Vector3((k - 1) * 0.5, 0.0, -0.02)
		add_child(s)
		_slits.append(s)
	_arrows = Node3D.new()
	_arrows.visible = false
	add_child(_arrows)
	for k in 3:
		var a := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.05, 0.05, 0.7)
		a.mesh = am
		a.material_override = GrayBox.material(Color(0.6, 0.45, 0.25))
		a.position = Vector3((k - 1) * 0.5, 0.0, -0.4)
		_arrows.add_child(a)


func pick_size() -> Vector3:
	return Vector3(1.8, 1.2, 1.0)


func _telegraph_tick(p: float) -> void:
	_slit_mat.emission = def.icon_color * (0.3 + 0.7 * absf(sin(p * PI * 5.0)))


func _on_active() -> void:
	_slit_mat.emission = Color.BLACK
	_arrows.visible = true
	_arrows.position.z = 0.0
	create_tween().tween_property(_arrows, "position:z", -LANE_LEN, def.active_time)


func _host_active(_delta: float) -> void:
	# the volley sweeps out over the active time
	var reach := LANE_LEN * (1.0 - timer / maxf(def.active_time, 0.01))
	var inv := global_transform.affine_inverse()
	var fwd := -global_transform.basis.z
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.state == Fuzzy.State.GHOST or f.is_boss_form:
			continue
		var p := inv * (f.global_position + Vector3.UP * 0.6)
		if absf(p.x) <= LANE_HALF and p.z <= 0.0 and p.z >= -reach and absf(p.y) < 1.4:
			hit_once(f, Vector3(fwd.x, 0, fwd.z).normalized() * def.knockback + Vector3.UP * def.lift)


func _on_cooldown() -> void:
	_arrows.visible = false
