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
	GrayBox.box(self, "Base", Vector3(size.x, 0.2, size.y), Vector3(0, 0.1, 0), Color.WHITE, &"cobble")
	# a fat rubbery mushroom cap on a spring
	_pad = MeshInstance3D.new()
	var r := minf(size.x, size.y) * 0.44
	_pad.mesh = Art.lathe_mesh(PackedVector2Array([Vector2(0.0, -0.06), Vector2(r * 0.9, -0.06), Vector2(r, 0.0), Vector2(r * 0.94, 0.08), Vector2(r * 0.6, 0.16), Vector2(0.0, 0.19)]), 24)
	_pad.position.y = 0.26
	_pad.material_override = Art.paint(Color(0.25, 0.85, 0.5), 0.25)
	add_child(_pad)
	for k in 6:
		var a := TAU * k / 6.0
		Art.ball(_pad, r * 0.14, Vector3(cos(a) * r * 0.6, 0.13, sin(a) * r * 0.6), Art.paint(Color(0.95, 1.0, 0.9), 0.3), Vector3(1, 0.35, 1))
	Art.ball(_pad, r * 0.2, Vector3(0, 0.18, 0), Art.paint(Color(0.95, 1.0, 0.9), 0.3), Vector3(1, 0.3, 1))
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
