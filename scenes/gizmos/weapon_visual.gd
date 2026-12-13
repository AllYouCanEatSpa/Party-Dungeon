class_name WeaponVisual
## Weapon models built from a WeaponDef. Melee weapons point up from the grip (they
## swing forward); ranged weapons point forward (-Z). Tier 1 is honest wood and steel,
## tier 2 is iron-bound crossbows, tier 3 is ridiculous chunky firepower.


static func build(def: WeaponDef) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var wood := Art.mat(&"wood", Color(0.9, 0.75, 0.62), false, "-", 0.5)
	var dark_wood := Art.mat(&"wood", Art.DARK_WOOD, false, "-", 0.5)
	var steel := Art.shiny(Art.STEEL, 0.22)
	var iron := Art.paint(Art.DARK_IRON, 0.4, 0.85)
	var brass := Art.shiny(Art.BRASS, 0.3)
	var body := Art.paint(def.color, 0.4, 0.6)
	match def.shape:
		WeaponDef.Shape.HAMMER:
			Art.cyl(root, 0.035, 0.04, 0.75, Vector3(0, 0.2, 0), wood, Vector3.ZERO, 8)
			Art.box(root, Vector3(0.5, 0.3, 0.3), Vector3(0, 0.6, 0), Art.mat(&"metal", def.color.lightened(0.3), false, "-", 0.5))
			for side in [-1.0, 1.0]:
				Art.box(root, Vector3(0.06, 0.34, 0.34), Vector3(side * 0.24, 0.6, 0), brass)
		WeaponDef.Shape.SPEAR:
			Art.cyl(root, 0.03, 0.035, 1.6, Vector3(0, 0.6, 0), wood, Vector3.ZERO, 8)
			Art.cyl(root, 0.0, 0.08, 0.34, Vector3(0, 1.56, 0), steel, Vector3.ZERO, 4)
			Art.torus(root, 0.03, 0.06, Vector3(0, 1.38, 0), brass)
			Art.box(root, Vector3(0.03, 0.26, 0.1), Vector3(0.04, 1.26, 0), Art.mat(&"fabric", Color(0.8, 0.15, 0.2), false))
		WeaponDef.Shape.DAGGER:
			Art.cyl(root, 0.03, 0.035, 0.17, Vector3.ZERO, Art.mat(&"fabric", Color(0.3, 0.2, 0.2), false, "-", 0.1), Vector3.ZERO, 8)
			Art.ball(root, 0.045, Vector3(0, -0.1, 0), brass)
			Art.box(root, Vector3(0.2, 0.04, 0.06), Vector3(0, 0.1, 0), brass)
			_blade(root, 0.42, 0.085, Vector3(0, 0.12, 0), Art.shiny(def.color, 0.2))
		WeaponDef.Shape.BOW:
			Art.cyl(root, 0.03, 0.03, 0.18, Vector3.ZERO, Art.mat(&"fabric", Color(0.3, 0.2, 0.2), false, "-", 0.1), Vector3.ZERO, 8)
			# two curved limbs made of short segments
			var limb := Art.mat(&"wood", def.color.lightened(0.25), false, "-", 0.5)
			for side: float in [-1.0, 1.0]:
				var prev := Vector3(0, side * 0.07, 0)
				for k in 6:
					var t := (k + 1) / 6.0
					var next := Vector3(0, side * (0.07 + t * 0.47), pow(t, 1.6) * 0.2 - sin(t * PI) * 0.03)
					var d := next - prev
					var seg := Art.box(root, Vector3(0.05 - t * 0.02, d.length() + 0.012, 0.045 - t * 0.02), (prev + next) * 0.5, limb)
					seg.rotation.x = atan2(d.z, d.y)
					prev = next
				Art.ball(root, 0.022, prev, brass)
			Art.cyl(root, 0.005, 0.005, 1.08, Vector3(0, 0, 0.2), Art.paint(Color(0.95, 0.93, 0.85), 0.9), Vector3.ZERO, 4)
			_arrow(root, Vector3(0, 0, -0.1), 0.6)
		WeaponDef.Shape.CROSSBOW:
			var heavy := def.id.begins_with("heavy")
			Art.cyl(root, 0.035, 0.04, 0.18, Vector3(0, -0.02, 0.06), wood, Vector3(0.3, 0, 0), 8)
			Art.box(root, Vector3(0.09, 0.1, 0.8), Vector3(0, 0.1, -0.22), Art.mat(&"wood", def.color.lightened(0.35), false, "-", 0.5))
			Art.box(root, Vector3(0.1, 0.14, 0.22), Vector3(0, 0.07, 0.18), dark_wood)
			# steel prod, bent back at the tips
			for side: float in [-1.0, 1.0]:
				var arm := Art.box(root, Vector3(0.5 if heavy else 0.4, 0.045, 0.06), Vector3(side * (0.25 if heavy else 0.2), 0.12, -0.56), iron)
				arm.rotation.y = side * 0.28
				Art.ball(root, 0.03, Vector3(side * (0.48 if heavy else 0.38), 0.12, -0.44), brass)
			Art.box(root, Vector3(0.12, 0.08, 0.1), Vector3(0, 0.12, -0.6), brass)
			Art.cyl(root, 0.006, 0.006, 0.96 if heavy else 0.76, Vector3(0, 0.13, -0.42), Art.paint(Color(0.95, 0.93, 0.85), 0.9), Vector3(0, 0, PI / 2), 4)
			_arrow(root, Vector3(0, 0.16, -0.36), 0.5, true)
			if heavy:
				# a winding crank and a brass sight
				Art.cyl(root, 0.06, 0.06, 0.04, Vector3(0.08, 0.1, 0.08), brass, Vector3(0, 0, PI / 2), 10)
				Art.cyl(root, 0.012, 0.012, 0.12, Vector3(0.12, 0.14, 0.08), iron, Vector3.ZERO, 5)
				Art.torus(root, 0.025, 0.04, Vector3(0, 0.22, -0.05), brass, Vector3(PI / 2, 0, 0))
			else:
				# a box magazine of bolts on top
				Art.box(root, Vector3(0.11, 0.2, 0.3), Vector3(0, 0.27, -0.2), dark_wood)
				Art.box(root, Vector3(0.12, 0.03, 0.31), Vector3(0, 0.37, -0.2), brass)
				Art.cyl(root, 0.012, 0.012, 0.16, Vector3(0.1, 0.2, -0.05), iron, Vector3(0, 0, 0.6), 5)
		WeaponDef.Shape.ROCKET_POD:
			var green := Art.paint(def.color.lightened(0.15), 0.45, 0.3)
			Art.box(root, Vector3(0.44, 0.34, 0.58), Vector3(0, 0, -0.1), green)
			Art.box(root, Vector3(0.48, 0.06, 0.62), Vector3(0, 0.0, -0.1), iron)
			Art.box(root, Vector3(0.46, 0.36, 0.05), Vector3(0, 0, -0.38), iron)
			for x in [-0.11, 0.11]:
				for y in [-0.08, 0.08]:
					Art.cyl(root, 0.075, 0.075, 0.06, Vector3(x, y, -0.4), brass, Vector3(PI / 2, 0, 0), 12)
					Art.cyl(root, 0.06, 0.06, 0.07, Vector3(x, y, -0.4), Art.paint(Art.INK, 0.9), Vector3(PI / 2, 0, 0), 12)
					Art.cyl(root, 0.0, 0.045, 0.08, Vector3(x, y, -0.4), Art.paint(Color(0.9, 0.2, 0.2), 0.4), Vector3(-PI / 2, 0, 0), 10)
			# hazard stripes and a little targeting dish
			for k in 3:
				Art.box(root, Vector3(0.445, 0.05, 0.06), Vector3(0, 0.15, 0.0 + k * 0.08), Art.paint(Color(1.0, 0.8, 0.1), 0.5), Vector3(0, 0.0, 0))
			Art.cyl(root, 0.01, 0.01, 0.16, Vector3(0.14, 0.25, 0.08), iron, Vector3.ZERO, 5)
			Art.ball(root, 0.035, Vector3(0.14, 0.34, 0.08), Art.glow(Color(1.0, 0.25, 0.2), 2.5))
		WeaponDef.Shape.MACHINE_GUN:
			Art.cyl(root, 0.035, 0.04, 0.18, Vector3(0, -0.02, 0.06), wood, Vector3(0.3, 0, 0), 8)
			Art.box(root, Vector3(0.12, 0.17, 0.5), Vector3(0, 0.13, -0.15), body)
			Art.box(root, Vector3(0.1, 0.12, 0.26), Vector3(0, 0.12, 0.22), wood)
			Art.cyl(root, 0.045, 0.045, 0.42, Vector3(0, 0.15, -0.6), iron, Vector3(PI / 2, 0, 0), 10)
			for k in 4:
				Art.torus(root, 0.04, 0.062, Vector3(0, 0.15, -0.46 - k * 0.09), brass, Vector3(PI / 2, 0, 0))
			Art.cyl(root, 0.03, 0.045, 0.08, Vector3(0, 0.15, -0.84), iron, Vector3(PI / 2, 0, 0), 10)
			# drum magazine and sights
			Art.cyl(root, 0.13, 0.13, 0.09, Vector3(0, -0.01, -0.2), brass, Vector3(0, 0, PI / 2), 16)
			Art.cyl(root, 0.05, 0.05, 0.1, Vector3(0, -0.01, -0.2), iron, Vector3(0, 0, PI / 2), 10)
			Art.box(root, Vector3(0.02, 0.06, 0.02), Vector3(0, 0.25, -0.36), iron)
			Art.box(root, Vector3(0.06, 0.05, 0.02), Vector3(0, 0.24, 0.05), iron)
		WeaponDef.Shape.SHOTGUN:
			Art.cyl(root, 0.035, 0.04, 0.18, Vector3(0, -0.02, 0.06), wood, Vector3(0.3, 0, 0), 8)
			Art.box(root, Vector3(0.1, 0.13, 0.36), Vector3(0, 0.1, 0.14), wood, Vector3(-0.12, 0, 0))
			Art.box(root, Vector3(0.11, 0.12, 0.2), Vector3(0, 0.12, -0.1), brass)
			for x in [-0.042, 0.042]:
				Art.cyl(root, 0.042, 0.042, 0.66, Vector3(x, 0.14, -0.52), iron, Vector3(PI / 2, 0, 0), 10)
				Art.cyl(root, 0.03, 0.03, 0.02, Vector3(x, 0.14, -0.855), Art.paint(Art.INK, 0.9), Vector3(PI / 2, 0, 0), 10)
			Art.box(root, Vector3(0.14, 0.08, 0.22), Vector3(0, 0.08, -0.42), wood)
			Art.box(root, Vector3(0.18, 0.03, 0.04), Vector3(0, 0.14, -0.8), brass)
		WeaponDef.Shape.MINIGUN:
			Art.cyl(root, 0.035, 0.04, 0.18, Vector3(0, -0.02, 0.06), Art.paint(Art.DARK_IRON, 0.6), Vector3(0.3, 0, 0), 8)
			Art.cyl(root, 0.14, 0.14, 0.34, Vector3(0, 0.13, -0.04), body, Vector3(PI / 2, 0, 0), 14)
			Art.cyl(root, 0.15, 0.15, 0.05, Vector3(0, 0.13, -0.2), brass, Vector3(PI / 2, 0, 0), 14)
			Art.cyl(root, 0.15, 0.15, 0.05, Vector3(0, 0.13, 0.1), brass, Vector3(PI / 2, 0, 0), 14)
			var spin := Node3D.new()
			spin.name = "Barrels"
			spin.position = Vector3(0, 0.13, -0.55)
			root.add_child(spin)
			for k in 6:
				var a := TAU * k / 6.0
				Art.cyl(spin, 0.026, 0.026, 0.7, Vector3(cos(a) * 0.075, sin(a) * 0.075, 0), iron, Vector3(PI / 2, 0, 0), 8)
			for z in [-0.28, 0.0, 0.3]:
				Art.cyl(spin, 0.115, 0.115, 0.03, Vector3(0, 0, z), brass, Vector3(PI / 2, 0, 0), 14)
			# top handle and ammo box with a belt
			Art.box(root, Vector3(0.03, 0.09, 0.03), Vector3(0, 0.31, -0.12), iron)
			Art.box(root, Vector3(0.03, 0.09, 0.03), Vector3(0, 0.31, 0.06), iron)
			Art.box(root, Vector3(0.04, 0.035, 0.24), Vector3(0, 0.36, -0.03), iron)
			Art.box(root, Vector3(0.14, 0.18, 0.2), Vector3(0.2, 0.06, 0.0), Art.paint(Color(0.35, 0.45, 0.3), 0.6))
			for k in 4:
				Art.cyl(root, 0.015, 0.015, 0.06, Vector3(0.15 - k * 0.012, 0.17 + k * 0.012, -0.06 + k * 0.03), brass, Vector3(0, 0, PI / 2), 6)
		_:
			# sword: leather grip, brass guard and pommel, tapered steel blade
			Art.cyl(root, 0.03, 0.035, 0.24, Vector3(0, 0.04, 0), Art.mat(&"fabric", Color(0.35, 0.2, 0.18), false, "-", 0.1), Vector3.ZERO, 8)
			Art.ball(root, 0.055, Vector3(0, -0.1, 0), brass)
			Art.box(root, Vector3(0.34, 0.05, 0.07), Vector3(0, 0.18, 0), brass)
			for side in [-1.0, 1.0]:
				Art.ball(root, 0.04, Vector3(side * 0.17, 0.18, 0), brass)
			_blade(root, 0.86, 0.12, Vector3(0, 0.2, 0), Art.shiny(def.color, 0.18))
			Art.box(root, Vector3(0.02, 0.6, 0.035), Vector3(0, 0.52, 0), Art.shiny(def.color.darkened(0.25), 0.3))
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A flat double-edged blade tapering to a point, standing up from `base`.
static func _blade(root: Node3D, length: float, width: float, base: Vector3, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width / 2.0
	var t := width * 0.16
	var shoulder := length * 0.8
	# cross-section diamond: (±w, 0) edges and (0, ±t) spine, from y=0 to the shoulder, then a tip
	var ring := [Vector3(-w, 0, 0), Vector3(0, 0, t), Vector3(w, 0, 0), Vector3(0, 0, -t)]
	var tip := Vector3(0, length, 0)
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var a2 := Vector3(a.x * 0.85, shoulder, a.z)
		var b2 := Vector3(b.x * 0.85, shoulder, b.z)
		for tri in [[a, a2, b], [b, a2, b2], [a2, tip, b2]]:
			for v: Vector3 in tri:
				st.add_vertex(v)
	st.generate_normals()
	Art.mesh(root, st.commit(), mat, base)


## An arrow or bolt lying along -Z with its point forward.
static func _arrow(root: Node3D, pos: Vector3, length: float, bolt: bool = false) -> Node3D:
	var a := Node3D.new()
	a.position = pos
	root.add_child(a)
	Art.cyl(a, 0.012, 0.012, length, Vector3.ZERO, Art.mat(&"wood", Color(1.0, 0.9, 0.75), false, "-", 0.3), Vector3(PI / 2, 0, 0), 6)
	Art.cyl(a, 0.0, 0.035 if not bolt else 0.045, 0.1, Vector3(0, 0, -length / 2 - 0.04), Art.shiny(Art.STEEL), Vector3(-PI / 2, 0, 0), 4)
	for k in 3:
		var f := Art.box(a, Vector3(0.002, 0.06, 0.12), Vector3(0, 0, length / 2 - 0.07), Art.paint(Color(0.9, 0.25, 0.25) if not bolt else Color(0.95, 0.85, 0.3), 0.9))
		f.rotation.z = TAU * k / 3.0
		f.position += Basis(Vector3(0, 0, 1), TAU * k / 3.0) * Vector3(0, 0.03, 0)
	return a
