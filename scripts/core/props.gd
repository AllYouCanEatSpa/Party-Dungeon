class_name Props
## Decorative models built from code: torches, braziers, crystals, mushrooms,
## banners, bones and so on. None of them have collision; they only dress the world.
## Everything pulls its materials from Art so the pieces match.

static var _flame_shader: Shader
static var _flame_mesh: ArrayMesh
static var _flame_mats: Dictionary = {}


## A teardrop of fire. `size` is its height in metres.
static func flame(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.55, 0.15), size: float = 0.4) -> MeshInstance3D:
	if _flame_shader == null:
		_flame_shader = load("res://shaders/flame.gdshader")
		_flame_mesh = Art.lathe_mesh(PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(0.22, 0.06), Vector2(0.34, 0.2), Vector2(0.36, 0.34),
			Vector2(0.28, 0.52), Vector2(0.16, 0.72), Vector2(0.06, 0.9), Vector2(0.0, 1.0)]), 12)
	if not _flame_mats.has(color):
		var m := ShaderMaterial.new()
		m.shader = _flame_shader
		m.set_shader_parameter(&"tint", color)
		m.set_shader_parameter(&"core", color.lerp(Color(1, 1, 0.9), 0.75))
		_flame_mats[color] = m
	var mi := Art.mesh(parent, _flame_mesh, _flame_mats[color], pos)
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# an inner, brighter flame
	var inner := Art.mesh(mi, _flame_mesh, _flame_mats[color], Vector3(0, 0.02, 0))
	inner.scale = Vector3(0.55, 0.7, 0.55)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A wall torch. Built facing +Z (out of the wall it hangs on), origin at the wall.
static func torch(color: Color = Color(1.0, 0.6, 0.22), lit: bool = true) -> Node3D:
	var root := Node3D.new()
	var iron := Art.paint(Art.DARK_IRON, 0.5, 0.7)
	Art.box(root, Vector3(0.14, 0.3, 0.05), Vector3(0, 0, 0.025), iron)
	Art.box(root, Vector3(0.05, 0.05, 0.26), Vector3(0, -0.06, 0.15), iron)
	Art.cyl(root, 0.05, 0.035, 0.5, Vector3(0, 0.08, 0.3), Art.mat(&"wood", Art.DARK_WOOD, false), Vector3(0.25, 0, 0), 8)
	Art.cyl(root, 0.085, 0.06, 0.12, Vector3(0, 0.33, 0.365), iron, Vector3(0.25, 0, 0), 8)
	if lit:
		flame(root, Vector3(0, 0.36, 0.37), color, 0.42)
		Art.flicker_light(root, Vector3(0, 0.6, 0.55), color, 1.7, 7.5)
	return root


## A standing brazier with a bowl of fire.
static func brazier(color: Color = Color(1.0, 0.6, 0.22), height: float = 1.1) -> Node3D:
	var root := Node3D.new()
	var iron := Art.paint(Art.DARK_IRON, 0.5, 0.7)
	for k in 3:
		var a := TAU * k / 3.0
		var leg := Art.cyl(root, 0.03, 0.04, height, Vector3(cos(a) * 0.14, height / 2, sin(a) * 0.14), iron, Vector3.ZERO, 6)
		leg.rotation = Vector3(sin(a) * 0.22, 0, -cos(a) * 0.22)
	Art.lathe(root, PackedVector2Array([Vector2(0.08, 0.0), Vector2(0.3, 0.1), Vector2(0.38, 0.26), Vector2(0.34, 0.3), Vector2(0.26, 0.16), Vector2(0.0, 0.12)]), iron, Vector3(0, height - 0.08, 0), 14)
	Art.ball(root, 0.24, Vector3(0, height + 0.1, 0), Art.glow(color.darkened(0.2), 1.5), Vector3(1, 0.35, 1))
	flame(root, Vector3(0, height + 0.1, 0), color, 0.7)
	Art.flicker_light(root, Vector3(0, height + 0.7, 0), color, 2.4, 9.0)
	return root


## A cluster of glowing crystals growing from the floor (Frost Caverns).
static func crystals(rng: RandomNumberGenerator, color: Color = Color(0.45, 0.8, 1.0), lit: bool = true) -> Node3D:
	var root := Node3D.new()
	var body := Art.lit(color.lerp(Color.WHITE, 0.2), 0.9, 0.12)
	var n := 3 + rng.randi() % 3
	for k in n:
		var h := rng.randf_range(0.35, 1.0) * (1.3 if k == 0 else 0.8)
		var r := h * rng.randf_range(0.14, 0.2)
		var a := rng.randf() * TAU
		var d := 0.0 if k == 0 else rng.randf_range(0.12, 0.3)
		var shard := Art.lathe(root, PackedVector2Array([Vector2(r * 0.7, 0.0), Vector2(r, h * 0.25), Vector2(r * 0.85, h * 0.75), Vector2(0.0, h)]), body, Vector3(cos(a) * d, 0, sin(a) * d), 6)
		shard.rotation = Vector3(rng.randf_range(-0.35, 0.35) * signf(d), rng.randf() * TAU, rng.randf_range(-0.35, 0.35) * signf(d))
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lit:
		Art.flicker_light(root, Vector3(0, 0.9, 0), color, 1.3, 6.5).amount = 0.05
	return root


## An icicle hanging from the top of a wall.
static func icicle(rng: RandomNumberGenerator, color: Color = Color(0.45, 0.8, 1.0)) -> Node3D:
	var root := Node3D.new()
	var body := Art.lit(color.lerp(Color.WHITE, 0.4), 0.6, 0.12)
	for k in 2 + rng.randi() % 3:
		var h := rng.randf_range(0.35, 1.0)
		var shard := Art.cyl(root, 0.09, 0.0, h, Vector3(rng.randf_range(-0.35, 0.35), -h / 2, rng.randf_range(0.0, 0.1)), body, Vector3.ZERO, 6)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A little family of glowing mushrooms (Mushroom Hollow).
static func mushrooms(rng: RandomNumberGenerator, color: Color = Color(0.95, 0.4, 0.85), lit: bool = true) -> Node3D:
	var root := Node3D.new()
	var stem_mat := Art.paint(Color(0.93, 0.88, 0.78), 0.8)
	var n := 2 + rng.randi() % 3
	for k in n:
		var h := rng.randf_range(0.25, 0.7) * (1.25 if k == 0 else 0.75)
		var cap_r := h * rng.randf_range(0.4, 0.55)
		var a := rng.randf() * TAU
		var d := 0.0 if k == 0 else rng.randf_range(0.2, 0.42)
		var m := Node3D.new()
		m.position = Vector3(cos(a) * d, 0, sin(a) * d)
		m.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15))
		root.add_child(m)
		Art.lathe(m, PackedVector2Array([Vector2(h * 0.13, 0.0), Vector2(h * 0.09, h * 0.5), Vector2(h * 0.11, h)]), stem_mat, Vector3.ZERO, 8)
		var tint := color if k % 2 == 0 else color.lerp(Color(0.4, 0.9, 0.9), 0.5)
		var cap := Art.lathe(m, PackedVector2Array([Vector2(cap_r * 0.3, -cap_r * 0.05), Vector2(cap_r, 0.0), Vector2(cap_r * 0.92, cap_r * 0.3), Vector2(cap_r * 0.6, cap_r * 0.58), Vector2(0.0, cap_r * 0.7)]), Art.lit(tint, 0.7, 0.35), Vector3(0, h * 0.95, 0), 12)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# pale spots
		for s in 4:
			var sa := TAU * s / 4.0 + k
			Art.ball(cap, cap_r * 0.13, Vector3(cos(sa) * cap_r * 0.55, cap_r * 0.48, sin(sa) * cap_r * 0.55), Art.glow(Color(1, 0.95, 0.9), 1.4), Vector3(1, 0.5, 1))
	if lit:
		Art.flicker_light(root, Vector3(0, 0.8, 0), color, 1.2, 6.0).amount = 0.06
	return root


## A cloth banner hanging from a rod. Faces +Z, origin at the rod (top centre).
static func banner(color: Color, width: float = 0.8, length: float = 1.5, emblem: Color = Art.GOLD) -> Node3D:
	var root := Node3D.new()
	Art.cyl(root, 0.03, 0.03, width + 0.3, Vector3(0, 0, 0.06), Art.shiny(Art.BRASS), Vector3(0, 0, PI / 2), 8)
	for side in [-1.0, 1.0]:
		Art.ball(root, 0.05, Vector3(side * (width / 2 + 0.15), 0, 0.06), Art.shiny(Art.BRASS))
	var cloth := Art.mat(&"fabric", color, false)
	Art.box(root, Vector3(width, length * 0.8, 0.03), Vector3(0, -length * 0.4, 0.06), cloth)
	# swallow-tail bottom
	for side in [-1.0, 1.0]:
		var tail := Art.box(root, Vector3(width * 0.5, length * 0.28, 0.03), Vector3(side * width * 0.25, -length * 0.86, 0.06), cloth)
		tail.rotation.z = side * 0.35
	Art.box(root, Vector3(width, 0.08, 0.035), Vector3(0, -0.06, 0.062), Art.mat(&"fabric", emblem, false))
	var gem := Art.box(root, Vector3(width * 0.34, width * 0.34, 0.035), Vector3(0, -length * 0.42, 0.065), Art.mat(&"fabric", emblem, false))
	gem.rotation.z = PI / 4
	return root


## A rug: a flat slab of cloth with a border and tassel stripes.
static func rug(color: Color, size: Vector2, trim: Color = Art.GOLD) -> Node3D:
	var root := Node3D.new()
	Art.box(root, Vector3(size.x, 0.03, size.y), Vector3(0, 0.015, 0), Art.mat(&"fabric", trim.darkened(0.15), false))
	Art.box(root, Vector3(size.x - 0.3, 0.035, size.y - 0.3), Vector3(0, 0.018, 0), Art.mat(&"fabric", color, false))
	Art.box(root, Vector3(maxf(size.x - 0.9, 0.2), 0.04, maxf(size.y - 0.9, 0.2)), Vector3(0, 0.02, 0), Art.mat(&"fabric", color.darkened(0.25), false))
	for n in root.get_children():
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Skull and a few bones.
static func bones(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var bone := Art.paint(Art.BONE, 0.7)
	var skull := Art.ball(root, 0.13, Vector3(0, 0.11, 0), bone, Vector3(1, 0.9, 1.1))
	Art.box(skull, Vector3(0.14, 0.08, 0.1), Vector3(0, -0.1, -0.07), bone)
	for side in [-1.0, 1.0]:
		Art.ball(skull, 0.035, Vector3(side * 0.05, 0.0, -0.11), Art.paint(Art.INK))
	skull.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
	for k in 2 + rng.randi() % 3:
		var b := Art.capsule(root, 0.03, rng.randf_range(0.25, 0.4), Vector3(rng.randf_range(-0.4, 0.4), 0.03, rng.randf_range(-0.4, 0.4)), bone, Vector3(PI / 2, rng.randf() * TAU, 0))
		for e in [-1.0, 1.0]:
			Art.ball(b, 0.045, Vector3(0, e * (b.mesh as CapsuleMesh).height * 0.5, 0), bone)
	return root


## Loose stones fallen from a wall.
static func rubble(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	for k in 3 + rng.randi() % 4:
		var s := rng.randf_range(0.12, 0.34)
		var stone := Art.box(root, Vector3(s * 1.4, s * 0.7, s), Vector3(rng.randf_range(-0.5, 0.5), s * 0.3, rng.randf_range(-0.3, 0.3)), Art.mat(&"stone_wall", Color(0.9, 0.9, 0.95), false, "-", 1.2))
		stone.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
	return root


## A heap of gold coins with a couple of gems.
static func gold_pile(rng: RandomNumberGenerator, radius: float = 0.5) -> Node3D:
	var root := Node3D.new()
	var gold := Art.shiny(Art.GOLD, 0.25)
	Art.lathe(root, PackedVector2Array([Vector2(radius, 0.0), Vector2(radius * 0.8, radius * 0.22), Vector2(radius * 0.45, radius * 0.5), Vector2(radius * 0.15, radius * 0.66), Vector2(0.0, radius * 0.7)]), gold, Vector3.ZERO, 10)
	for k in 14:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, radius * 1.05)
		var y := maxf(radius * 0.7 * (1.0 - d / radius), 0.0) + 0.02
		var coin := Art.cyl(root, 0.07, 0.07, 0.02, Vector3(cos(a) * d, y, sin(a) * d), gold, Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), 10)
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 3:
		var a := rng.randf() * TAU
		var c: Color = [Color(1.0, 0.2, 0.3), Color(0.3, 0.9, 0.5), Color(0.4, 0.6, 1.0)][k]
		var gem := Art.lathe(root, PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.07, 0.0), Vector2(0.045, 0.045), Vector2(0.0, 0.05)]), Art.lit(c, 0.8, 0.1), Vector3(cos(a) * radius * 0.45, radius * 0.42, sin(a) * radius * 0.45), 6)
		gem.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, 0)
	return root


## A barrel (decor only).
static func barrel(height: float = 0.9) -> Node3D:
	var root := Node3D.new()
	var r := height * 0.36
	Art.lathe(root, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.82, 0.0), Vector2(r, height * 0.3), Vector2(r * 1.03, height * 0.5), Vector2(r, height * 0.7), Vector2(r * 0.82, height), Vector2(0.0, height)]), Art.mat(&"wood", Color(0.9, 0.8, 0.7), false, "-", 0.7), Vector3.ZERO, 14)
	for y in [0.2, 0.8]:
		Art.cyl(root, r * 0.97, r * 0.97, 0.06, Vector3(0, height * y, 0), Art.paint(Art.DARK_IRON, 0.45, 0.8), Vector3.ZERO, 14)
	return root


## The dressing around a throne's stone/gold seat block: cushion, arms, crown and
## spikes. Origin at the floor of the dais top, in front of the seat block, facing +Z.
static func throne_trim(color: Color = Color(0.7, 0.12, 0.2)) -> Node3D:
	var root := Node3D.new()
	var gold := Art.shiny(Art.GOLD, 0.28)
	var velvet := Art.mat(&"fabric", color, false)
	# seat and back cushion
	Art.box(root, Vector3(1.5, 0.55, 0.9), Vector3(0, 0.28, 0.25), Art.mat(&"metal", Art.GOLD, false))
	Art.box(root, Vector3(1.2, 0.16, 0.75), Vector3(0, 0.62, 0.28), velvet)
	Art.box(root, Vector3(1.0, 1.3, 0.1), Vector3(0, 1.35, -0.16), velvet)
	# arms with ball ends
	for side in [-1.0, 1.0]:
		Art.box(root, Vector3(0.22, 0.5, 0.9), Vector3(side * 0.72, 0.8, 0.25), Art.mat(&"metal", Art.GOLD, false))
		Art.ball(root, 0.16, Vector3(side * 0.72, 1.08, 0.66), gold)
		# back posts with spikes
		Art.cyl(root, 0.11, 0.13, 2.7, Vector3(side * 0.76, 1.35, -0.3), gold, Vector3.ZERO, 8)
		Art.cyl(root, 0.0, 0.14, 0.45, Vector3(side * 0.76, 2.92, -0.3), gold, Vector3.ZERO, 8)
	# crown crest on top of the back
	for k in 5:
		var x := (k - 2) * 0.24
		var h := 0.5 if k == 2 else (0.36 if k % 2 == 1 else 0.42)
		Art.cyl(root, 0.0, 0.11, h, Vector3(x, 2.25 + h / 2, -0.3), gold, Vector3.ZERO, 4)
	var gem := Art.ball(root, 0.14, Vector3(0, 2.05, -0.12), Art.glow(Color(1.0, 0.2, 0.35), 1.6))
	gem.scale = Vector3(1, 1.2, 0.6)
	return root


## Logs and fire for a camp. Origin on the floor.
static func campfire(color: Color = Color(1.0, 0.6, 0.22)) -> Node3D:
	var root := Node3D.new()
	var stone := Art.mat(&"stone_wall", Color(0.85, 0.85, 0.9), false, "-", 1.0)
	for k in 9:
		var a := TAU * k / 9.0
		var s := Art.ball(root, 0.17, Vector3(cos(a) * 0.62, 0.36, sin(a) * 0.62), stone, Vector3(1.1, 0.75, 0.9))
		s.rotation.y = -a
	var log_mat := Art.mat(&"bark", Color(0.8, 0.7, 0.65), false, "-", 0.6)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var l := Art.cyl(root, 0.07, 0.08, 0.8, Vector3(cos(a) * 0.16, 0.58, sin(a) * 0.16), log_mat, Vector3.ZERO, 8)
		l.rotation = Vector3(sin(a) * 0.75, 0, -cos(a) * 0.75)
	Art.ball(root, 0.3, Vector3(0, 0.34, 0), Art.glow(Color(1.0, 0.35, 0.1), 1.6), Vector3(1, 0.3, 1))
	flame(root, Vector3(0, 0.36, 0), color, 1.0)
	Art.flicker_light(root, Vector3(0, 1.3, 0), color, 3.2, 11.0).shadow_enabled = true
	return root


## Drooping chains for walls.
static func chain(length: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var iron := Art.paint(Art.DARK_IRON, 0.45, 0.8)
	var n := int(length / 0.11)
	for k in n:
		var link := Art.torus(root, 0.025, 0.05, Vector3(0, -k * 0.1, 0.04), iron, Vector3(PI / 2, (PI / 2) * (k % 2), 0))
		link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
