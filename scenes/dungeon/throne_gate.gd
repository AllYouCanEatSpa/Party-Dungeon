class_name ThroneGate
extends Node3D
## The Throne Gate: a heavy gate across the Throne Gate room. It only opens when
## enough Heroes (MatchRules.gate_heroes_needed, or all the living ones if fewer)
## push on it together for MatchRules.gate_push_time seconds. Host decides.

var width := 11.0
var progress := 0.0
var opened := false
var pushers := 0
var needed := 2
var _body: StaticBody3D
var _mesh: MeshInstance3D
var _send_t := 0.0


func _ready() -> void:
	_body = GrayBox.box(self, "Gate", Vector3(width, 3.4, 0.5), Vector3(0, 1.7, 0), Color(0.55, 0.45, 0.25))
	_mesh = _body.get_child(1)
	for k in 5:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 3.4, 0.6)
		bar.mesh = bm
		bar.material_override = GrayBox.material(Color(0.3, 0.3, 0.32))
		bar.position = Vector3(-width / 2 + (k + 0.5) * width / 5.0, 0, 0)
		_body.add_child(bar)


func _physics_process(delta: float) -> void:
	if opened or not multiplayer.is_server() or not (Game.state in [&"RUN", &"SANDBOX"]):
		return
	var living := 0
	pushers = 0
	var inv := global_transform.affine_inverse()
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.owner_peer == Game.boss_id or f.is_boss_form or f.state == Fuzzy.State.GHOST or f.state == Fuzzy.State.DOWNED:
			continue
		living += 1
		var p := inv * f.global_position
		if absf(p.z) <= Game.rules.gate_push_range and absf(p.x) <= width / 2:
			pushers += 1
	needed = clampi(mini(Game.rules.gate_heroes_needed, living), 1, 99)
	if pushers >= needed:
		progress += delta / Game.rules.gate_push_time
	else:
		progress = maxf(progress - delta * 0.3, 0.0)
	_body.position.y = progress * 0.4  # creaks up a little as they push
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = 0.15
		NetUtil.broadcast(self, &"_cl_progress", [progress, pushers, needed])
	if progress >= 1.0:
		NetUtil.broadcast(self, &"_cl_open")


@rpc("authority", "call_local", "unreliable")
func _cl_progress(p: float, n: int, need: int) -> void:
	progress = p
	pushers = n
	needed = need
	if not multiplayer.is_server():
		_body.position.y = progress * 0.4
	# only while someone pushes or it's mid-push: the host broadcasts every tick, and
	# this used to flash "Push together! 0%" on everyone's HUD from the first second
	if n > 0 or p > 0.0:
		Events.gate_progress.emit(p)


@rpc("authority", "call_local", "reliable")
func _cl_open() -> void:
	if opened:
		return
	opened = true
	progress = 1.0
	var col := _body.get_child(0) as CollisionShape3D
	col.set_deferred("disabled", true)
	create_tween().tween_property(_body, "position:y", 3.6, 0.8).set_trans(Tween.TRANS_BACK)
	Events.gate_opened.emit()
