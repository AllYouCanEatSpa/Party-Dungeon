class_name SwingingLog
extends Node3D
## A log on ropes that swings back and forth. Anything it sweeps gets launched along
## its swing. Used as a playground hazard now and wrapped as a Boss trap in Phase 4.
## Origin = pivot point at the top. The log swings in the local Z/Y plane.

signal hit_fuzzy(fuzzy: Fuzzy, impulse: Vector3)

@export var rope_length := 3.6
@export var log_length := 3.2
@export var log_radius := 0.38
@export var amplitude_deg := 70.0
@export var period := 2.8
@export var knockback := 13.0
@export var lift := 6.0
@export var damage := 1
@export var hit_cooldown := 0.8
## When false the log hangs still (used by the trap version until it fires).
@export var swinging := true
## When false the log can't hurt anyone (trap version between swings).
@export var armed := true

var angle := 0.0
var angular_velocity := 0.0
var _t := 0.0
var _arm: Node3D
var _body: AnimatableBody3D
var _area: Area3D
var _recent: Dictionary = {}  # Fuzzy -> cooldown


func _ready() -> void:
	_arm = Node3D.new()
	_arm.name = "Arm"
	add_child(_arm)
	for side in [-1.0, 1.0]:
		var rope := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.05
		rm.bottom_radius = 0.05
		rm.height = rope_length
		rm.radial_segments = 8
		rope.mesh = rm
		rope.material_override = Surfaces.material("bark", Color(0.85, 0.72, 0.5), false, 0.4)
		rope.position = Vector3(side * log_length * 0.4, -rope_length * 0.5, 0)
		_arm.add_child(rope)
		# a rope wrap where it holds the log, and an iron ring round the beam above
		for top in [false, true]:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.17 if top else log_radius - 0.01
			tm.outer_radius = 0.25 if top else log_radius + 0.09
			ring.mesh = tm
			ring.position = Vector3(side * log_length * 0.4, 0.15 if top else -rope_length, 0)
			ring.rotation_degrees.z = 90
			ring.material_override = GrayBox.material(Color(0.3, 0.3, 0.33)) if top else Surfaces.material("bark", Color(0.85, 0.72, 0.5), false, 0.4)
			_arm.add_child(ring)

	_body = AnimatableBody3D.new()
	_body.name = "Log"
	_body.position = Vector3(0, -rope_length, 0)
	# Follow the swinging arm directly. With sync_to_physics on, the body's transform
	# was driven by the physics server and drifted away from the ropes (the log hung
	# in the wrong place, not under its ropes).
	_body.sync_to_physics = false
	_arm.add_child(_body)
	var shape := CylinderShape3D.new()
	shape.radius = log_radius
	shape.height = log_length
	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation_degrees.z = 90
	_body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = log_radius
	mesh.bottom_radius = log_radius
	mesh.height = log_length
	mi.mesh = mesh
	mi.rotation_degrees.z = 90
	mi.material_override = Surfaces.material("bark", Color(0.62, 0.42, 0.28), false, 1.0)
	_body.add_child(mi)

	_area = Area3D.new()
	_area.name = "HitArea"
	var ashape := CylinderShape3D.new()
	ashape.radius = log_radius + 0.25
	ashape.height = log_length + 0.2
	var acol := CollisionShape3D.new()
	acol.shape = ashape
	acol.rotation_degrees.z = 90
	_area.add_child(acol)
	_body.add_child(_area)


func _physics_process(delta: float) -> void:
	for f in _recent.keys():
		_recent[f] -= delta
		if _recent[f] <= 0.0 or not is_instance_valid(f):
			_recent.erase(f)
	var prev := _arm.rotation.x
	if swinging:
		_t += delta
		angle = deg_to_rad(amplitude_deg) * sin(TAU * _t / period)
	angular_velocity = (angle - prev) / delta
	_arm.rotation.x = angle
	if absf(angular_velocity) < 0.2:
		return
	for body in _area.get_overlapping_bodies():
		if body is Fuzzy and not _recent.has(body) and _should_hit(body):
			var f := body as Fuzzy
			_recent[f] = hit_cooldown
			var dir := global_transform.basis * (Vector3(0, 0, -1) * signf(angular_velocity))
			dir.y = 0
			var impulse := dir.normalized() * knockback + Vector3.UP * lift
			hit_fuzzy.emit(f, impulse)
			_apply_hit(f, impulse)
		elif body is RigidBody3D and multiplayer.is_server() and armed:
			var dir2 := global_transform.basis * (Vector3(0, 0, -1) * signf(angular_velocity))
			(body as RigidBody3D).apply_central_impulse(dir2 * knockback * 0.2 * (body as RigidBody3D).mass)


## Overridable hooks so the networked trap can route hits through the host.
func _should_hit(_f: Fuzzy) -> bool:
	return armed and multiplayer.is_server()  # the host decides every hit (plan §2.2)


func set_phase_time(t: float) -> void:
	_t = t
	angle = deg_to_rad(amplitude_deg) * sin(TAU * _t / period)


func _apply_hit(f: Fuzzy, impulse: Vector3) -> void:
	f.take_damage(damage, impulse, "swinging_log")
