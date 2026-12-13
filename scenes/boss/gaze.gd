class_name Gaze
extends Node3D
## The Boss's Gaze: where the Overseer camera is looking. The Boss sends it to every
## peer about 5 times a second; Heroes see a ghostly eye floating in that room.

var gaze_pos := Vector3.ZERO
var level: DungeonLevel
var _eye: Node3D
var _pupil: MeshInstance3D
var _send_t := 0.0
var _room: DungeonRoom
var _bob := 0.0


func _ready() -> void:
	_eye = Node3D.new()
	_eye.name = "Eye"
	add_child(_eye)
	var white := MeshInstance3D.new()
	var wm := SphereMesh.new()
	wm.radius = 0.55
	wm.height = 1.1
	white.mesh = wm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.9, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.5, 0.9)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.material_override = mat
	_eye.add_child(white)
	_pupil = MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.24
	pm.height = 0.48
	_pupil.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.1, 0.05, 0.2, 0.8)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pupil.material_override = pmat
	_eye.add_child(_pupil)
	_eye.visible = false


func _process(delta: float) -> void:
	if not Game.in_match() or Game.state == &"CROWNING":
		_eye.visible = false
		return
	if Game.local_is_boss():
		_eye.visible = false
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = Game.rules.gaze_sync_interval
			var cam := get_viewport().get_camera_3d()
			if cam is OverseerCamera:
				gaze_pos = (cam as OverseerCamera).focus
				if Net.is_online():
					_cl_gaze.rpc(gaze_pos)
		return
	_room = level.room_at(gaze_pos) if level else null
	_eye.visible = _room != null
	if _room:
		_bob += delta
		var target := _room.global_position + Vector3(0, 3.3 + sin(_bob * 2.0) * 0.15, 0)
		_eye.global_position = _eye.global_position.lerp(target, 1.0 - exp(-6.0 * delta)) if _eye.global_position.distance_to(target) < 20.0 else target
		var look := (gaze_pos - _eye.global_position)
		var flat := Vector3(look.x, 0, look.z).limit_length(1.0)
		_pupil.position = Vector3(flat.x * 0.32, -0.25, flat.z * 0.32)


## Room index the Gaze is on, or -1 (used by tests and the debug overlay).
func gaze_room_index() -> int:
	var r := level.room_at(gaze_pos) if level else null
	return r.index if r else -1


@rpc("any_peer", "unreliable_ordered")
func _cl_gaze(pos: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == Game.boss_id:
		gaze_pos = pos
