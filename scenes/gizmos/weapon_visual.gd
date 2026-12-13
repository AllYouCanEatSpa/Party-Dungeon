class_name WeaponVisual
## Gray-box weapon meshes built from a WeaponDef. Melee weapons point up from the
## grip (they swing forward); ranged weapons point forward (-Z).


static func build(def: WeaponDef) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var wood := Color(0.4, 0.3, 0.2)
	var metal := Color(0.3, 0.3, 0.33)
	match def.shape:
		WeaponDef.Shape.HAMMER:
			_grip(root, wood, 0.4)
			_box(root, Vector3(0.45, 0.28, 0.28), Vector3(0, 0.3, 0), def.color)
		WeaponDef.Shape.SPEAR:
			_grip(root, wood, 0.4)
			_cyl(root, 0.07, 1.4, Vector3(0, 0.85, 0), Vector3.ZERO, def.color)
		WeaponDef.Shape.DAGGER:
			_grip(root, wood, 0.18)
			_box(root, Vector3(0.18, 0.04, 0.05), Vector3(0, 0.1, 0), metal)
			_box(root, Vector3(0.07, 0.38, 0.03), Vector3(0, 0.3, 0), def.color)
		WeaponDef.Shape.BOW:
			_grip(root, wood, 0.16)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.05, 0.45, 0.05), Vector3(0, side * 0.3, -0.12), def.color, Vector3(side * 0.5, 0, 0))
			_box(root, Vector3(0.01, 0.85, 0.01), Vector3(0, 0, 0.0), Color(0.9, 0.9, 0.85))
		WeaponDef.Shape.CROSSBOW:
			_grip(root, wood, 0.16)
			_box(root, Vector3(0.1, 0.1, 0.75), Vector3(0, 0.08, -0.25), def.color)
			_box(root, Vector3(0.8, 0.06, 0.08), Vector3(0, 0.1, -0.55), metal)
		WeaponDef.Shape.ROCKET_POD:
			_box(root, Vector3(0.42, 0.32, 0.55), Vector3(0, 0, -0.1), def.color)
			for x in [-0.1, 0.1]:
				for y in [-0.07, 0.07]:
					_cyl(root, 0.06, 0.04, Vector3(x, y, -0.39), Vector3(PI / 2, 0, 0), Color(0.1, 0.1, 0.1))
		WeaponDef.Shape.MACHINE_GUN:
			_grip(root, metal, 0.16)
			_box(root, Vector3(0.12, 0.16, 0.6), Vector3(0, 0.12, -0.2), def.color)
			_cyl(root, 0.03, 0.45, Vector3(0, 0.14, -0.7), Vector3(PI / 2, 0, 0), metal)
			_box(root, Vector3(0.07, 0.22, 0.1), Vector3(0, -0.02, -0.3), metal)
		WeaponDef.Shape.SHOTGUN:
			_grip(root, wood, 0.16)
			_box(root, Vector3(0.1, 0.12, 0.35), Vector3(0, 0.1, 0.05), wood)
			for x in [-0.035, 0.035]:
				_cyl(root, 0.035, 0.7, Vector3(x, 0.13, -0.45), Vector3(PI / 2, 0, 0), def.color)
		WeaponDef.Shape.MINIGUN:
			_grip(root, metal, 0.16)
			_box(root, Vector3(0.22, 0.22, 0.3), Vector3(0, 0.12, -0.05), def.color)
			for k in 6:
				var a := TAU * k / 6.0
				_cyl(root, 0.025, 0.7, Vector3(cos(a) * 0.07, 0.12 + sin(a) * 0.07, -0.55), Vector3(PI / 2, 0, 0), metal)
		_:
			_grip(root, wood, 0.4)
			_box(root, Vector3(0.12, 0.8, 0.05), Vector3(0, 0.6, 0), def.color)
	return root


static func _grip(root: MeshInstance3D, color: Color, length: float) -> void:
	var handle := CylinderMesh.new()
	handle.top_radius = 0.04
	handle.bottom_radius = 0.04
	handle.height = length
	root.mesh = handle
	root.material_override = GrayBox.material(color)


static func _box(root: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation = rot
	m.material_override = GrayBox.material(color)
	root.add_child(m)
	return m


static func _cyl(root: Node3D, radius: float, length: float, pos: Vector3, rot: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	m.mesh = c
	m.position = pos
	m.rotation = rot
	m.material_override = GrayBox.material(color)
	root.add_child(m)
	return m
