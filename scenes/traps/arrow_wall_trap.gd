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
	# a carved stone plaque bolted to the wall, with three dark slits
	Art.box(self, Vector3(1.7, 0.8, 0.1), Vector3(0, 0.0, -0.03), Art.mat(&"stone_floor", Color(0.75, 0.72, 0.8), false, "-", 2.0))
	var iron := Art.mat(&"metal", Art.DARK_IRON, false)
	for y in [-0.42, 0.42]:
		Art.box(self, Vector3(1.8, 0.08, 0.14), Vector3(0, y, -0.03), iron)
	for x in [-0.86, 0.86]:
		Art.box(self, Vector3(0.08, 0.92, 0.14), Vector3(x, 0, -0.03), iron)
	_slit_mat = Art.live_paint(Color(0.05, 0.04, 0.05), 1.0)
	for k in 3:
		var s := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 0.4, 0.06)
		s.mesh = b
		s.material_override = _slit_mat
		s.position = Vector3((k - 1) * 0.5, 0.0, -0.07)
		add_child(s)
		_slits.append(s)
	_arrows = Node3D.new()
	_arrows.visible = false
	add_child(_arrows)
	var shaft := Art.mat(&"wood", Color(1, 0.9, 0.75), false, "-", 0.5)
	for k in 3:
		var a := Art.cyl(_arrows, 0.022, 0.022, 0.7, Vector3((k - 1) * 0.5, 0.0, -0.4), shaft, Vector3(PI / 2, 0, 0), 6)
		Art.cyl(a, 0.0, 0.06, 0.16, Vector3(0, -0.42, 0), Art.shiny(Art.STEEL), Vector3(PI, 0, 0), 6)
		for f in 2:
			Art.box(a, Vector3(0.12, 0.16, 0.008), Vector3(0, 0.3, 0), Art.paint(Color(0.9, 0.25, 0.25)), Vector3(0, f * PI / 2, 0))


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
