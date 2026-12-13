class_name HeroCamera
extends Node3D
## Third-person orbit camera with wall collision (SpringArm3D).

@export var distance := 4.5
@export var height_offset := 1.1
@export var mouse_sensitivity := 0.003
@export var stick_sensitivity := 3.0
@export var follow_sharpness := 14.0
@export var min_pitch := deg_to_rad(-70)
@export var max_pitch := deg_to_rad(35)

var target: Node3D: set = set_target
var yaw := 0.0
var pitch := deg_to_rad(-18)
var spring: SpringArm3D
var camera: Camera3D
## While true the mouse doesn't turn the camera (the Boss's radial trap menu uses it)
var frozen := false
var _shake := 0.0


func _ready() -> void:
	top_level = true
	spring = SpringArm3D.new()
	spring.name = "SpringArm"
	spring.spring_length = distance
	spring.margin = 0.2
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	add_child(spring)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 70
	spring.add_child(camera)
	camera.current = true
	set_target(target)
	Events.camera_shake.connect(shake)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * Settings.shake_mult())


func set_target(t: Node3D) -> void:
	target = t
	if spring and target is CollisionObject3D:
		spring.clear_excluded_objects()
		spring.add_excluded_object((target as CollisionObject3D).get_rid())
	if target:
		global_position = target.global_position + Vector3.UP * height_offset


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not frozen:
		var sens := mouse_sensitivity * Settings.mouse_mult()
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens * (-1.0 if Settings.invert_y() else 1.0), min_pitch, max_pitch)
	elif event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	yaw -= look.x * stick_sensitivity * delta
	pitch = clampf(pitch - look.y * stick_sensitivity * delta, min_pitch, max_pitch)
	if target and is_instance_valid(target):
		var goal := target.global_position + Vector3.UP * height_offset
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
	rotation = Vector3(pitch, yaw, 0)
	_shake = maxf(_shake - delta * 1.5, 0.0)
	if camera:
		camera.h_offset = randf_range(-1, 1) * _shake * 0.3
		camera.v_offset = randf_range(-1, 1) * _shake * 0.3
