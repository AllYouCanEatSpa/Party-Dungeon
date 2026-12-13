class_name Fx
extends Node
## Tiny gray-box effects that every peer plays (puffs, coin sparkles). Phase 10 makes
## them pretty. Lives at Main/World/Fx so its RPCs have the same path everywhere.


static func puff(tree: SceneTree, pos: Vector3, color: Color) -> void:
	var main := GameMain.find(tree)
	var fx := main.get_node_or_null(^"World/Fx") as Fx if main else null
	if fx:
		NetUtil.broadcast(fx, &"_cl_puff", [pos, color])
	elif tree.current_scene:
		_spawn_puff(tree.current_scene, pos, color)


@rpc("authority", "call_local", "unreliable")
func _cl_puff(pos: Vector3, color: Color) -> void:
	_spawn_puff(self, pos, color)


static func _spawn_puff(parent: Node, pos: Vector3, color: Color) -> void:
	if not parent.is_inside_tree():
		return
	for k in 6:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.18
		s.height = 0.36
		m.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_override = mat
		parent.add_child(m)
		m.global_position = pos
		var dir := Vector3(cos(TAU * k / 6.0), 0.6, sin(TAU * k / 6.0))
		var tw := m.create_tween()
		tw.set_parallel(true)
		tw.tween_property(m, "global_position", pos + dir * 0.9, 0.35)
		tw.tween_property(m, "scale", Vector3.ONE * 0.1, 0.45)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
		tw.chain().tween_callback(m.queue_free)
