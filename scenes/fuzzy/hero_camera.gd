class_name HeroCamera
extends Node3D
## Third-person orbit camera with wall collision.
##
## The boom is a sphere cast from the pivot (above the target's head) back along the
## view direction. It only collides with static level geometry: crates, pickups,
## monsters and other Fuzzies walking behind you used to snap the camera in and out
## every frame, which looked like the view bobbing up and down. When something does
## block the boom the camera pulls in at once (so it never clips through a wall) and
## eases back out smoothly once the way is clear.

@export var distance := 4.5
@export var height_offset := 1.1
@export var mouse_sensitivity := 0.003
@export var stick_sensitivity := 3.0
@export var follow_sharpness := 14.0
## How fast the boom grows back after a wall stops blocking it (1/s, exponential)
@export var extend_sharpness := 5.0
@export var probe_radius := 0.25
@export var wall_margin := 0.15
@export var min_pitch := deg_to_rad(-70)
@export var max_pitch := deg_to_rad(35)
## Look-stick dead zone on top of the action dead zone, so a drifting pad doesn't creep
@export var stick_deadzone := 0.15

var target: Node3D: set = set_target
var yaw := 0.0
var pitch := deg_to_rad(-18)
## Kept for code that reaches for it; the boom itself is cast by hand (see above).
var spring: Node3D
var camera: Camera3D
## While true the mouse doesn't turn the camera (the Boss's radial trap menu uses it)
var frozen := false
## Current boom length after collision, smoothed
var boom := 4.5
var _shake := 0.0
var _probe: SphereShape3D
var _query: PhysicsShapeQueryParameters3D
var _exclude: Array[RID] = []


func _ready() -> void:
	top_level = true
	spring = Node3D.new()
	spring.name = "Boom"
	add_child(spring)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 70
	camera.position = Vector3(0, 0, distance)
	spring.add_child(camera)
	camera.current = true
	_probe = SphereShape3D.new()
	_probe.radius = probe_radius
	_query = PhysicsShapeQueryParameters3D.new()
	_query.shape = _probe
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	boom = distance
	set_target(target)
	Events.camera_shake.connect(shake)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * Settings.shake_mult())


func set_target(t: Node3D) -> void:
	target = t
	if target:
		global_position = target.global_position + Vector3.UP * height_offset
		boom = distance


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
	if look.length() < stick_deadzone:
		look = Vector2.ZERO
	if not frozen:
		yaw -= look.x * stick_sensitivity * delta
		pitch = clampf(pitch - look.y * stick_sensitivity * delta * (-1.0 if Settings.invert_y() else 1.0), min_pitch, max_pitch)
	if target and is_instance_valid(target):
		var goal := target.global_position + Vector3.UP * height_offset
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
	rotation = Vector3(pitch, yaw, 0)
	var want := _clear_length()
	if want < boom:
		boom = want  # pull in at once so we never see through a wall
	else:
		boom = lerpf(boom, want, 1.0 - exp(-extend_sharpness * delta))
	_shake = maxf(_shake - delta * 1.5, 0.0)
	if camera:
		camera.position = Vector3(0, 0, boom)
		camera.h_offset = randf_range(-1, 1) * _shake * 0.3
		camera.v_offset = randf_range(-1, 1) * _shake * 0.3


## How far back the camera can sit before the probe touches level geometry.
func _clear_length() -> float:
	if not is_inside_tree():
		return distance
	var space := get_world_3d().direct_space_state
	if space == null:
		return distance
	var from := global_position
	var motion := global_transform.basis.z * distance
	_exclude.clear()
	if is_instance_valid(target) and target is CollisionObject3D:
		_exclude.append((target as CollisionObject3D).get_rid())
	# Skip anything that moves (players, monsters, crates, pickups): only walls and floors
	# should push the camera in. A few retries cover several movers in a row.
	for _i in 4:
		_query.transform = Transform3D(Basis.IDENTITY, from)
		_query.motion = motion
		_query.exclude = _exclude
		var res := space.cast_motion(_query)
		if res.is_empty() or res[0] >= 1.0:
			return distance
		var safe: float = res[0]
		var unsafe: float = res[1]
		_query.transform = Transform3D(Basis.IDENTITY, from + motion * unsafe)
		_query.motion = Vector3.ZERO
		var info := space.get_rest_info(_query)
		if info.is_empty():
			return distance
		var hit := instance_from_id(int(info.get("collider_id", 0)))
		if hit != null and hit is StaticBody3D and not hit is AnimatableBody3D:
			return maxf(distance * safe - wall_margin, 0.3)
		_exclude.append(info.get("rid"))
	return distance
