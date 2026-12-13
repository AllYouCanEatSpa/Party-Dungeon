class_name Egg
extends RigidBody3D
## A Boss egg. It wobbles harder as it gets close to hatching. Heroes can bonk it
## to smash it, grab and throw it, or Cork it to stop the timer for a while.
## The host simulates it; clients show a smoothed copy.

var def: EggDef
var hatch_left := 8.0
var hits_left := 1
var corked_left := 0.0
var holder: Fuzzy = null:
	set(v):
		holder = v
		if multiplayer.is_server():
			freeze = v != null
var net_pos := Vector3.ZERO
var net_rot := Vector3.ZERO
var hatch_frac := 0.0
var corked := false
var sight_radius := 3.0
## Host: the peer whose hit smashed it (0 = not a Hero), for the match log
var smashed_by := 0
var _shell: MeshInstance3D
var _cork_mesh: MeshInstance3D
var _wob := 0.0


func _ready() -> void:
	add_to_group(Fuzzy.GRAB_GROUP)
	add_to_group(Fuzzy.BONK_GROUP)
	add_to_group(BossSight.EYES_GROUP)
	add_to_group(&"eggs")
	hatch_left = def.hatch_time
	hits_left = def.hits_to_smash
	sight_radius = def.sight_radius
	mass = 1.5
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var s := SphereShape3D.new()
	s.radius = def.size * 0.5
	var c := CollisionShape3D.new()
	c.shape = s
	add_child(c)
	# a proper egg shape (fat bottom, narrow top), glossy, with painted spots
	_shell = MeshInstance3D.new()
	var r := def.size * 0.5
	_shell.mesh = Art.lathe_mesh(PackedVector2Array([
		Vector2(0.0, -r * 1.05), Vector2(r * 0.55, -r * 0.92), Vector2(r * 0.9, -r * 0.55), Vector2(r, -r * 0.1),
		Vector2(r * 0.92, r * 0.35), Vector2(r * 0.7, r * 0.8), Vector2(r * 0.38, r * 1.15), Vector2(0.0, r * 1.3)]), 20)
	var mat := Art.live_paint(def.color, 0.3)
	_shell.material_override = mat
	add_child(_shell)
	var spot_mat := Art.paint(def.spot_color, 0.3)
	for k in 7:
		var a := TAU * k / 7.0 * 2.4
		var y := -0.6 + 1.5 * (k / 6.0)
		var ring := r * sqrt(maxf(1.0 - pow((y - 0.1) / 1.25, 2.0), 0.05)) * 0.97
		var spot := Art.ball(_shell, r * (0.16 + 0.08 * (k % 3)), Vector3(cos(a) * ring, y * r, sin(a) * ring), spot_mat, Vector3(1, 1, 0.3))
		spot.look_at_from_position(spot.position, spot.position * 2.0 + Vector3(0, 0.001, 0), Vector3.UP)
	_cork_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = def.size * 0.22
	cm.bottom_radius = def.size * 0.18
	cm.height = def.size * 0.3
	_cork_mesh.mesh = cm
	_cork_mesh.material_override = Art.mat(&"bark", Color(1.0, 0.85, 0.65), false, "-", 0.3)
	_cork_mesh.position.y = def.size * 0.72
	_cork_mesh.visible = false
	add_child(_cork_mesh)
	net_pos = position
	NetUtil.add_host_sync(self, [":net_pos", ":net_rot", ":hatch_frac"], 0.05, [":corked"])
	if not multiplayer.is_server():
		freeze = true


func is_seeing() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if holder and is_instance_valid(holder):
			global_position = holder.hold_point()
		elif holder:
			holder = null
		if corked_left > 0.0:
			corked_left -= delta
		else:
			hatch_left -= delta
		corked = corked_left > 0.0
		hatch_frac = clampf(1.0 - hatch_left / maxf(def.hatch_time, 0.01), 0.0, 1.0)
		net_pos = global_position
		net_rot = global_rotation
		if hatch_left <= 0.0:
			hatch()
		elif global_position.y < -30.0:
			queue_free()
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-15.0 * delta))
		global_rotation = net_rot


func _process(delta: float) -> void:
	# wobble faster and harder as hatching nears
	_wob += delta * lerpf(3.0, 22.0, hatch_frac * hatch_frac)
	var amp := 0.0 if corked else lerpf(0.03, 0.35, hatch_frac * hatch_frac)
	_shell.rotation = Vector3(sin(_wob) * amp, 0, cos(_wob * 1.3) * amp)
	(_shell.material_override as StandardMaterial3D).emission = def.spot_color * (hatch_frac * 0.6 if hatch_frac > 0.7 and fmod(_wob, 1.0) > 0.5 else 0.0)
	_cork_mesh.visible = corked


## Host: bonks and weapon hits.
func on_bonked(_by: Node, impulse: Vector3, damage: int = 1) -> void:
	if not multiplayer.is_server():
		return
	hits_left -= maxi(damage, 1)
	if _by is Fuzzy:
		smashed_by = (_by as Fuzzy).owner_peer
	if hits_left <= 0:
		smash()
	else:
		apply_central_impulse(Vector3(impulse.x, 0, impulse.z).normalized() * 2.0 + Vector3.UP * 1.5)


## Host: Cork stops the hatch timer for `seconds`.
func cork(seconds: float) -> void:
	if multiplayer.is_server():
		corked_left = maxf(corked_left, seconds)
		corked = true


func smash() -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	Events.egg_smashed.emit(self)
	if def.smash_coins > 0:
		Pickup.drop_coins(get_tree(), global_position, def.smash_coins)
	Fx.puff(get_tree(), global_position, def.color)
	_release_holder()
	queue_free()


func hatch() -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	Events.egg_hatched.emit(self, def.monster_id, global_position)
	Fx.puff(get_tree(), global_position, def.spot_color)
	_release_holder()
	queue_free()


func _release_holder() -> void:
	if holder and is_instance_valid(holder):
		Net.send(holder.owner_peer, holder, &"_own_release_held", [])
