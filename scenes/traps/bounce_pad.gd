class_name BouncePad
extends Node3D
## Springy pad that launches anything that lands on it straight up.

signal launched(body: Node3D)

@export var size := Vector2(2.0, 2.0)
@export var launch_speed := 14.0
@export var cooldown := 0.4

var _area: Area3D
var _recent: Dictionary = {}
var _pad: MeshInstance3D
var _boing := 0.0


func _ready() -> void:
	GrayBox.box(self, "Base", Vector3(size.x, 0.2, size.y), Vector3(0, 0.1, 0), Color(0.3, 0.3, 0.35))
	_pad = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(size.x * 0.85, 0.08, size.y * 0.85)
	_pad.mesh = m
	_pad.position.y = 0.24
	_pad.material_override = GrayBox.material(Color(0.3, 0.85, 0.5))
	add_child(_pad)
	_area = Area3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(size.x * 0.85, 0.5, size.y * 0.85)
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.45
	_area.add_child(c)
	add_child(_area)


func _physics_process(delta: float) -> void:
	for b in _recent.keys():
		_recent[b] -= delta
		if _recent[b] <= 0.0 or not is_instance_valid(b):
			_recent.erase(b)
	if not multiplayer.is_server():
		return  # the host decides launches (plan §2.2)
	for body in _area.get_overlapping_bodies():
		if _recent.has(body):
			continue
		if body is Fuzzy:
			var f := body as Fuzzy
			if f.velocity.y > 1.0:
				continue
			_recent[body] = cooldown
			_launch_fuzzy(f, Vector3.UP * (launch_speed - f.velocity.y))
		elif body is RigidBody3D and not (body as RigidBody3D).freeze:
			_recent[body] = cooldown
			(body as RigidBody3D).linear_velocity.y = launch_speed
		else:
			continue
		_play_boing.rpc()
		launched.emit(body)


@rpc("authority", "call_local", "unreliable")
func _play_boing() -> void:
	_boing = 1.0


func _launch_fuzzy(f: Fuzzy, impulse: Vector3) -> void:
	f.apply_knockback(impulse)


func _process(delta: float) -> void:
	_boing = maxf(_boing - delta * 3.0, 0.0)
	_pad.position.y = 0.24 + sin(_boing * PI * 3.0) * 0.15 * _boing
