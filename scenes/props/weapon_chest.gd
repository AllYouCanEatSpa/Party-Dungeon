class_name WeaponChest
extends StaticBody3D
## A chest standing in a dungeon room. Placed by the generator; opening it and the
## weapons inside arrive in Phase 5.

var room_index := -1
var opened := false
var _lid: MeshInstance3D


func _ready() -> void:
	var s := BoxShape3D.new()
	s.size = Vector3(1.1, 0.8, 0.7)
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.4
	add_child(c)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.6, 0.7)
	base.mesh = bm
	base.position.y = 0.3
	base.material_override = GrayBox.material(Color(0.55, 0.35, 0.18))
	add_child(base)
	_lid = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.15, 0.2, 0.75)
	_lid.mesh = lm
	_lid.position.y = 0.7
	_lid.material_override = GrayBox.material(Color(0.85, 0.7, 0.25))
	add_child(_lid)
