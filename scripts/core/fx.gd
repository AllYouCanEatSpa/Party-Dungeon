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
	Sfx.play("poof", pos)
	# fluff: soft pastel balls that drift up, plus a couple of darker tufts
	for k in 4:
		var tuft := MeshInstance3D.new()
		var ts := SphereMesh.new()
		ts.radius = 0.1
		ts.height = 0.2
		tuft.mesh = ts
		var tm := StandardMaterial3D.new()
		tm.albedo_color = color.lightened(0.45)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tuft.material_override = tm
		parent.add_child(tuft)
		tuft.global_position = pos
		var up := pos + Vector3(randf_range(-0.5, 0.5), randf_range(0.6, 1.1), randf_range(-0.5, 0.5))
		var tt := tuft.create_tween().set_parallel(true)
		tt.tween_property(tuft, "global_position", up, 0.7).set_ease(Tween.EASE_OUT)
		tt.tween_property(tm, "albedo_color:a", 0.0, 0.7)
		tt.chain().tween_callback(tuft.queue_free)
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


## Local only: cartoon stars bursting out of a hit (every peer calls this itself from
## code that already runs everywhere, like the hearts setter).
static func stars_local(near: Node, pos: Vector3, color: Color = Color(1, 0.9, 0.3), count: int = 5) -> void:
	if near == null or not near.is_inside_tree():
		return
	# never parent effects under gameplay containers (Players, Monsters...)
	var main := GameMain.find(near.get_tree())
	var parent: Node = main.get_node_or_null(^"World/Fx") if main else null
	if parent == null:
		parent = near.get_tree().current_scene if near.get_tree().current_scene else near
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color * 0.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in count:
		var m := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.22, 0.22, 0.05)
		m.mesh = pm
		m.material_override = mat
		parent.add_child(m)
		m.global_position = pos
		var a := TAU * k / count + randf() * 0.4
		var to := pos + Vector3(cos(a) * 0.8, 0.5 + randf() * 0.4, sin(a) * 0.8)
		var tw := m.create_tween().set_parallel(true)
		tw.tween_property(m, "global_position", to, 0.4).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "rotation:z", TAU * 1.5, 0.5)
		tw.tween_property(m, "scale", Vector3.ONE * 0.2, 0.5).set_delay(0.15)
		tw.chain().tween_callback(m.queue_free)
	var fade := parent.create_tween()
	fade.tween_property(mat, "albedo_color:a", 0.0, 0.5)
