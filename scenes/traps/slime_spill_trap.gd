class_name SlimeSpillTrap
extends Trap
## A grate that gushes slime. Telegraph: it bubbles. Active (a few seconds): a puddle
## that slows anyone wading through it and makes their jumps feeble. No damage.

const RADIUS := 2.3
var _grate: MeshInstance3D
var _puddle: MeshInstance3D
var _mat: StandardMaterial3D
var _tick := 0.0
var _counted: Dictionary = {}


func _build() -> void:
	# a round iron drain with bars
	_grate = MeshInstance3D.new()
	var g := CylinderMesh.new()
	g.top_radius = 0.45
	g.bottom_radius = 0.45
	g.height = 0.05
	_grate.mesh = g
	_grate.position.y = 0.03
	_grate.material_override = Art.paint(Color(0.03, 0.06, 0.03), 1.0)
	add_child(_grate)
	var iron := Art.paint(Art.DARK_IRON, 0.45, 0.8)
	Art.torus(_grate, 0.4, 0.5, Vector3(0, 0.02, 0), iron)
	for k in 5:
		var x := (k - 2) * 0.17
		Art.box(_grate, Vector3(0.05, 0.04, sqrt(maxf(0.2 - x * x, 0.01)) * 2.0), Vector3(x, 0.03, 0), iron)
	_puddle = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = RADIUS
	c.bottom_radius = RADIUS
	c.height = 0.04
	c.radial_segments = 32
	_puddle.mesh = c
	_puddle.position.y = 0.04
	var slime := ShaderMaterial.new()
	slime.shader = load("res://shaders/slime.gdshader")
	slime.set_shader_parameter(&"noise_tex", Art.texture("noise.png"))
	_puddle.material_override = slime
	_puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puddle.visible = false
	add_child(_puddle)


func pick_size() -> Vector3:
	return Vector3(RADIUS * 2, 0.6, RADIUS * 2)


func _telegraph_tick(p: float) -> void:
	_grate.scale = Vector3.ONE * (1.0 + 0.15 * absf(sin(p * PI * 6.0)))


func _on_active() -> void:
	_counted.clear()
	_puddle.visible = true
	_puddle.scale = Vector3(0.1, 1, 0.1)
	create_tween().tween_property(_puddle, "scale", Vector3.ONE, 0.5)


func _host_active(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.state == Fuzzy.State.GHOST or f.is_boss_form:
			continue
		var d := f.global_position - global_position
		if Vector2(d.x, d.z).length() <= RADIUS and absf(d.y) < 1.0:
			f.apply_slow(0.4, 0.6)
			if not _counted.has(f):
				_counted[f] = true
				Events.trap_hit.emit(self, f)


func _on_cooldown() -> void:
	var tw := create_tween()
	tw.tween_property(_puddle, "scale", Vector3(0.05, 1, 0.05), 0.6)
	tw.tween_callback(func(): _puddle.visible = false)
