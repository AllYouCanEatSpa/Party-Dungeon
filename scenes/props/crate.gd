class_name Crate
extends RigidBody3D
## A grabbable, throwable, bonkable gray-box prop. The host simulates it;
## clients show a smoothed copy of the host's position.

@export var size := 0.6

## Fuzzy holding this crate (host side), or null.
var holder: Fuzzy = null:
	set(v):
		holder = v
		if multiplayer.is_server():
			freeze = v != null
var net_pos := Vector3.ZERO
var net_rot := Vector3.ZERO


func _ready() -> void:
	add_to_group(Fuzzy.GRAB_GROUP)
	mass = 2.0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var s := BoxShape3D.new()
	s.size = Vector3.ONE * size
	var c := CollisionShape3D.new()
	c.shape = s
	add_child(c)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	mi.mesh = m
	mi.material_override = Surfaces.material("planks", Color(0.95, 0.75, 0.5), false, size)
	add_child(mi)
	net_pos = position
	net_rot = rotation
	var cfg := SceneReplicationConfig.new()
	for prop in [":net_pos", ":net_rot"]:
		cfg.add_property(NodePath(prop))
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.05
	add_child(sync)
	if not multiplayer.is_server():
		freeze = true


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if holder and is_instance_valid(holder):
			global_position = holder.hold_point()
			global_rotation = Vector3(0, holder.rotation.y, 0)
		elif holder:
			holder = null
		net_pos = global_position
		net_rot = global_rotation
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-15.0 * delta))
		global_rotation = net_rot
