class_name Crate
extends RigidBody3D
## A grabbable, throwable, bonkable gray-box prop.

@export var size := 0.6


func _ready() -> void:
	add_to_group(Fuzzy.GRAB_GROUP)
	mass = 2.0
	var s := BoxShape3D.new()
	s.size = Vector3.ONE * size
	var c := CollisionShape3D.new()
	c.shape = s
	add_child(c)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	mi.mesh = m
	mi.material_override = GrayBox.material(GrayBox.PROP)
	add_child(mi)
