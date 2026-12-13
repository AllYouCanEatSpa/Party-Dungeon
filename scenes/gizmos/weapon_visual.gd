class_name WeaponVisual
## Gray-box weapon meshes built from a WeaponDef.


static func build(def: WeaponDef) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var handle := CylinderMesh.new()
	handle.top_radius = 0.04
	handle.bottom_radius = 0.04
	handle.height = 0.4
	root.mesh = handle
	root.material_override = GrayBox.material(Color(0.4, 0.3, 0.2))
	var head := MeshInstance3D.new()
	match def.shape:
		WeaponDef.Shape.HAMMER:
			var b := BoxMesh.new()
			b.size = Vector3(0.45, 0.28, 0.28)
			head.mesh = b
			head.position.y = 0.3
		WeaponDef.Shape.SPEAR:
			var c := CylinderMesh.new()
			c.top_radius = 0.07
			c.bottom_radius = 0.07
			c.height = 1.4
			head.mesh = c
			head.position.y = 0.85
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.12, 0.8, 0.05)
			head.mesh = b
			head.position.y = 0.6
	head.material_override = GrayBox.material(def.color)
	root.add_child(head)
	return root
