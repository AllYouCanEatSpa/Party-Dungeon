class_name ShopLook
extends RefCounted
## The Wandering Shop's model: a plodding biomechanical beast (scaly hide bolted
## into brass and iron, glowing coolant tanks, piston legs, a lantern on its tail)
## carrying a market stall where Hexa the witch sits among her wares. Faces -Z.

const TEAL := Color(0.25, 1.0, 0.8)

var legs: Array[Node3D] = []
var rider: Node3D
var head: Node3D
var jaw: Node3D
var tail: Array[Node3D] = []
var tanks: Array[MeshInstance3D] = []
var arm: Node3D
var stall: Node3D
var puffs: Array[MeshInstance3D] = []


func build(root: Node3D) -> void:
	var hide := Art.mat(&"scales", Color(0.62, 0.36, 0.55), false)
	var belly := Art.paint(Color(0.86, 0.66, 0.62), 0.6)
	var brass := Art.mat(&"metal", Art.BRASS, false)
	var iron := Art.mat(&"metal", Art.DARK_IRON, false)
	var dark := Art.paint(Art.DARK_IRON, 0.45, 0.8)
	var shiny := Art.shiny(Art.BRASS, 0.3)
	var glow := Art.glow(TEAL, 2.2)

	# --- torso: a fat scaly barrel lying along Z
	var torso := Art.lathe(root, PackedVector2Array([
		Vector2(0.0, -1.35), Vector2(0.5, -1.28), Vector2(0.85, -0.95), Vector2(1.0, -0.4), Vector2(1.02, 0.2),
		Vector2(0.92, 0.75), Vector2(0.68, 1.15), Vector2(0.35, 1.38), Vector2(0.0, 1.45)]), hide, Vector3(0, 1.62, 0), 22)
	torso.rotation.x = PI / 2  # lathe's +Y now points to -Z... (front is the narrow end)
	torso.scale = Vector3(0.9, 1.0, 0.72)
	Art.ball(root, 0.8, Vector3(0, 1.22, 0.05), belly, Vector3(0.85, 0.5, 1.5))
	# armour plates riveted along the back, like a pangolin in a boiler suit
	for k in 4:
		var z := -0.85 + k * 0.58
		var plate := Art.ball(root, 0.86 - absf(k - 1.6) * 0.07, Vector3(0, 1.98 - absf(k - 1.6) * 0.03, z), brass, Vector3(1.0, 0.5, 0.42))
		plate.rotation.x = -0.25
		for side in [-1.0, 1.0]:
			Art.ball(root, 0.06, Vector3(side * 0.62, 2.07, z + 0.05), shiny)
	# iron bands with bolts
	for z in [-0.55, 0.62]:
		var band := Art.torus(root, 0.86, 0.96, Vector3(0, 1.62, z), iron, Vector3(PI / 2, 0, 0))
		band.scale = Vector3(0.92, 0.75, 1.0)
	# coolant tanks on the flanks, with hoses into the hide
	for side in [-1.0, 1.0]:
		var tank := Art.capsule(root, 0.2, 0.95, Vector3(side * 0.98, 1.6, 0.05), Art.lit(TEAL, 1.1, 0.1, 0.8), Vector3(PI / 2, 0, 0))
		tank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tanks.append(tank)
		for z in [-0.36, 0.05, 0.46]:
			Art.torus(root, 0.19, 0.25, Vector3(side * 0.98, 1.6, z), dark, Vector3(PI / 2, 0, 0))
		for z in [-0.5, 0.6]:
			Art.cyl(root, 0.05, 0.05, 0.36, Vector3(side * 0.86, 1.82, z), shiny, Vector3(0, 0, side * 0.9), 8)
		var l := Art.flicker_light(root, Vector3(side * 1.3, 1.6, 0), TEAL, 0.8, 4.0)
		l.amount = 0.08
	# exhaust stacks puffing teal sparks
	for side in [-1.0, 1.0]:
		Art.cyl(root, 0.09, 0.11, 0.7, Vector3(side * 0.42, 2.5, 0.95), brass, Vector3(-0.2, 0, side * 0.1), 10)
		Art.torus(root, 0.07, 0.13, Vector3(side * 0.455, 2.84, 1.02), dark)
		var puff := Art.ball(root, 0.1, Vector3(side * 0.46, 2.95, 1.04), Art.glow(TEAL, 1.6, 0.5))
		puffs.append(puff)

	# --- head: armoured skull on a hose-ribbed neck
	head = Node3D.new()
	head.position = Vector3(0, 1.85, -1.3)
	root.add_child(head)
	for k in 3:
		Art.torus(root, 0.3 - k * 0.03, 0.44 - k * 0.03, Vector3(0, 1.72 + k * 0.05, -1.02 - k * 0.14), dark, Vector3(PI / 2 - 0.2, 0, 0))
	var skull := Art.lathe(head, PackedVector2Array([
		Vector2(0.0, -0.1), Vector2(0.4, 0.0), Vector2(0.5, 0.3), Vector2(0.42, 0.62), Vector2(0.27, 0.86), Vector2(0.14, 0.98), Vector2(0.0, 1.0)]), brass, Vector3(0, 0.05, 0.25), 14)
	skull.rotation.x = -PI / 2 - 0.12
	skull.scale = Vector3(1.0, 1.0, 0.8)
	Art.box(head, Vector3(0.12, 0.1, 0.9), Vector3(0, 0.44, -0.2), iron, Vector3(-0.12, 0, 0))
	# one living eye, one brass lens
	var eye := Art.ball(head, 0.14, Vector3(-0.3, 0.2, -0.3), Art.paint(Color(1.0, 0.95, 0.7), 0.15))
	Art.ball(eye, 0.085, Vector3(-0.04, 0, -0.08), Art.lit(Color(1.0, 0.75, 0.1), 0.7, 0.2), Vector3(1, 1, 0.6))
	Art.ball(eye, 0.04, Vector3(-0.06, 0, -0.125), Art.paint(Art.INK, 0.1), Vector3(0.5, 1.3, 0.5))
	Art.cyl(head, 0.15, 0.17, 0.22, Vector3(0.31, 0.2, -0.3), dark, Vector3(PI / 2, 0, -0.35), 12)
	Art.cyl(head, 0.11, 0.11, 0.02, Vector3(0.35, 0.2, -0.41), Art.glow(Color(1.0, 0.3, 0.2), 2.5), Vector3(PI / 2, 0, -0.35), 12)
	# antenna-horns with glowing tips
	for side in [-1.0, 1.0]:
		var horn := Art.lathe(head, PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.07, 0.25), Vector2(0.035, 0.5), Vector2(0.0, 0.62)]), Art.paint(Art.BONE, 0.4), Vector3(side * 0.32, 0.4, 0.12), 8)
		horn.rotation = Vector3(0.5, 0, -side * 0.6)
		Art.ball(horn, 0.05, Vector3(0, 0.64, 0), glow)
	# lower jaw of flesh with iron teeth
	jaw = Node3D.new()
	jaw.position = Vector3(0, -0.02, 0.05)
	head.add_child(jaw)
	Art.ball(jaw, 0.36, Vector3(0, -0.08, -0.38), hide, Vector3(0.95, 0.4, 1.35))
	for k in 5:
		var a := (k - 2) * 0.42
		Art.cyl(jaw, 0.0, 0.05, 0.16, Vector3(sin(a) * 0.27, 0.07, -0.42 - cos(a) * 0.38), Art.shiny(Art.STEEL), Vector3.ZERO, 5)
	Art.cyl(head, 0.035, 0.035, 0.5, Vector3(0, -0.02, 0.05), shiny, Vector3(0, 0, PI / 2), 6)

	# --- legs: fleshy haunch, brass piston, clawed iron foot (hinge at the hip)
	for x in [-0.62, 0.62]:
		for z in [-0.82, 0.86]:
			var leg := Node3D.new()
			leg.position = Vector3(x, 1.25, z)
			root.add_child(leg)
			Art.ball(leg, 0.42, Vector3(signf(x) * 0.06, 0.08, 0), hide, Vector3(0.8, 1.15, 1.0))
			Art.cyl(leg, 0.15, 0.13, 0.6, Vector3(0, -0.42, 0), brass, Vector3.ZERO, 10)
			Art.cyl(leg, 0.12, 0.12, 0.62, Vector3(0, -0.8, 0), Art.shiny(Art.STEEL), Vector3.ZERO, 8)
			Art.torus(leg, 0.12, 0.19, Vector3(0, -0.7, 0), dark)
			var foot := Art.ball(leg, 0.32, Vector3(0, -1.12, -0.06), iron, Vector3(1.0, 0.5, 1.25))
			for c in 3:
				Art.cyl(foot, 0.0, 0.07, 0.24, Vector3((c - 1) * 0.15, -0.04, -0.34), Art.paint(Art.BONE, 0.3), Vector3(-PI / 2 + 0.3, 0, 0), 5)
			legs.append(leg)

	# --- tail: iron segments ending in a shop lantern
	var parent: Node3D = root
	var at := Vector3(0, 1.75, 1.25)
	for k in 5:
		var seg := Node3D.new()
		seg.position = at
		parent.add_child(seg)
		Art.ball(seg, 0.2 - k * 0.025, Vector3(0, 0, 0.1), iron if k % 2 == 0 else brass, Vector3(1, 1, 1.3))
		tail.append(seg)
		parent = seg
		at = Vector3(0, 0.1, 0.27)
	var lantern := Node3D.new()
	lantern.position = Vector3(0, 0.05, 0.3)
	parent.add_child(lantern)
	Art.cyl(lantern, 0.012, 0.012, 0.3, Vector3(0, -0.15, 0), dark, Vector3.ZERO, 5)
	Art.cyl(lantern, 0.1, 0.12, 0.22, Vector3(0, -0.4, 0), Art.glow(Color(1.0, 0.75, 0.3), 2.4, 0.9), Vector3.ZERO, 8)
	Art.cyl(lantern, 0.04, 0.14, 0.09, Vector3(0, -0.25, 0), dark, Vector3.ZERO, 8)
	Art.cyl(lantern, 0.13, 0.13, 0.03, Vector3(0, -0.52, 0), dark, Vector3.ZERO, 8)
	Art.flicker_light(lantern, Vector3(0, -0.4, 0), Color(1.0, 0.75, 0.35), 1.4, 6.0)

	# --- the stall on its back, and Hexa
	rider = Node3D.new()
	rider.position = Vector3(0, 2.3, 0.2)
	root.add_child(rider)
	_stall(rider)
	_witch(rider)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh is SphereMesh and (mi.mesh as SphereMesh).radius < 0.09:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A wooden deck with a rug, corner posts, a striped awning and wares hanging off it.
func _stall(parent: Node3D) -> void:
	stall = Node3D.new()
	stall.position = Vector3(0, -0.12, 0.05)
	parent.add_child(stall)
	var wood := Art.mat(&"wood", Color(0.85, 0.72, 0.62), false, "-", 0.9)
	var dark_wood := Art.mat(&"wood", Art.DARK_WOOD, false, "-", 0.9)
	var gold := Art.shiny(Art.GOLD, 0.25)
	Art.box(stall, Vector3(1.7, 0.1, 1.9), Vector3(0, 0, 0), wood)
	Art.box(stall, Vector3(1.8, 0.06, 2.0), Vector3(0, -0.07, 0), dark_wood)
	var rug := Props.rug(Color(0.55, 0.15, 0.5), Vector2(1.3, 1.5))
	rug.position.y = 0.05
	stall.add_child(rug)
	# saddle straps down the flanks
	for z in [-0.6, 0.6]:
		for side in [-1.0, 1.0]:
			Art.box(stall, Vector3(0.05, 0.9, 0.14), Vector3(side * 0.82, -0.45, z), Art.mat(&"fabric", Color(0.45, 0.25, 0.2), false), Vector3(0, 0, side * 0.2))
	# posts and awning
	for x in [-0.78, 0.78]:
		for z in [-0.88, 0.88]:
			Art.cyl(stall, 0.04, 0.05, 1.75, Vector3(x, 0.9, z), dark_wood, Vector3.ZERO, 8)
			Art.ball(stall, 0.075, Vector3(x, 1.8, z), gold)
	for k in 7:
		var x := -0.81 + k * 0.27
		var stripe := Art.box(stall, Vector3(0.27, 0.04, 2.05), Vector3(x, 1.82 + (0.16 - absf(x) * 0.2), 0), Art.mat(&"fabric", Color(0.5, 0.2, 0.65) if k % 2 == 0 else Color(1.0, 0.85, 0.4), false))
		stripe.rotation.z = -signf(x) * 0.2 if absf(x) > 0.05 else 0.0
		# scalloped valance front and back
		for z in [-1.03, 1.03]:
			Art.ball(stall, 0.135, Vector3(x, 1.72 + (0.16 - absf(x) * 0.2), z), Art.mat(&"fabric", Color(1.0, 0.85, 0.4) if k % 2 == 0 else Color(0.5, 0.2, 0.65), false), Vector3(1.0, 1.0, 0.25))
	# low railings with wares hung on the outside
	for side in [-1.0, 1.0]:
		Art.box(stall, Vector3(0.05, 0.05, 1.76), Vector3(side * 0.78, 0.5, 0), dark_wood)
		# potion bottles
		var hues := [Color(1.0, 0.3, 0.4), Color(0.3, 0.9, 0.5), Color(0.4, 0.6, 1.0), Color(1.0, 0.8, 0.2)]
		for k in 4:
			var z := -0.6 + k * 0.4
			var c: Color = hues[(k + (0 if side < 0 else 2)) % 4]
			var bottle := Art.ball(stall, 0.09, Vector3(side * 0.86, 0.28, z), Art.lit(c, 0.9, 0.1, 0.85))
			Art.cyl(bottle, 0.03, 0.035, 0.1, Vector3(0, 0.11, 0), Art.lit(c, 0.9, 0.1, 0.85), Vector3.ZERO, 8)
			Art.cyl(bottle, 0.035, 0.03, 0.04, Vector3(0, 0.17, 0), Art.mat(&"bark", Color(1.0, 0.85, 0.65), false, "-", 0.3), Vector3.ZERO, 8)
			Art.cyl(stall, 0.006, 0.006, 0.12, Vector3(side * 0.83, 0.45, z), Art.paint(Art.BONE, 0.9), Vector3.ZERO, 4)
	# a weapon rack across the back and a hanging sign up front
	Art.box(stall, Vector3(1.5, 0.05, 0.05), Vector3(0, 1.1, 0.88), dark_wood)
	var sword := Art.box(stall, Vector3(0.07, 0.6, 0.02), Vector3(-0.4, 0.78, 0.9), Art.shiny(Art.STEEL))
	Art.box(sword, Vector3(0.24, 0.05, 0.05), Vector3(0, 0.3, 0), gold)
	var bow := Art.torus(stall, 0.26, 0.3, Vector3(0.1, 0.8, 0.9), dark_wood, Vector3(PI / 2, 0, 0))
	bow.scale = Vector3(0.55, 1.0, 1.0)
	Art.box(stall, Vector3(0.05, 0.5, 0.05), Vector3(0.5, 0.82, 0.9), dark_wood)
	Art.box(stall, Vector3(0.28, 0.2, 0.09), Vector3(0.5, 0.62, 0.9), Art.shiny(Art.STEEL))
	var board := Art.box(stall, Vector3(0.9, 0.34, 0.05), Vector3(0, 1.5, -0.9), wood)
	for x in [-0.36, 0.36]:
		Art.cyl(stall, 0.01, 0.01, 0.2, Vector3(x, 1.72, -0.9), Art.paint(Art.DARK_IRON, 0.5, 0.8), Vector3.ZERO, 4)
	var coin := Art.cyl(board, 0.11, 0.11, 0.03, Vector3(0, 0, -0.03), gold, Vector3(PI / 2, 0, 0), 16)
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [-0.28, 0.28]:
		Art.ball(board, 0.05, Vector3(x, 0, -0.03), Art.lit(Color(1.0, 0.3, 0.5), 1.0, 0.1))


## Hexa: green-skinned, long-nosed, in a starry purple robe and a bent hat, sat
## cross-legged with a wand in one hand.
func _witch(parent: Node3D) -> void:
	var robe := Art.mat(&"fabric", Color(0.42, 0.18, 0.62), false, "-", 0.4)
	var trim := Art.shiny(Art.GOLD, 0.3)
	var skin := Art.paint(Color(0.55, 0.8, 0.45), 0.5)
	var hair := Art.paint(Color(0.9, 0.9, 0.95), 0.9)
	var w := Node3D.new()
	w.name = "Witch"
	w.position = Vector3(0, 0.0, 0.1)
	parent.add_child(w)
	Art.lathe(w, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.46, 0.0), Vector2(0.44, 0.1), Vector2(0.3, 0.34), Vector2(0.21, 0.62), Vector2(0.17, 0.8), Vector2(0.0, 0.84)]), robe, Vector3.ZERO, 16)
	Art.torus(w, 0.4, 0.47, Vector3(0, 0.04, 0), trim)
	Art.torus(w, 0.17, 0.22, Vector3(0, 0.44, 0), trim)
	for k in 5:
		var a := -1.0 + k * 0.5
		Art.ball(w, 0.03, Vector3(sin(a) * 0.36, 0.2, -cos(a) * 0.36), Art.glow(Color(1.0, 0.9, 0.5), 1.5))
	# head
	var head_n := Node3D.new()
	head_n.position = Vector3(0, 1.0, -0.02)
	w.add_child(head_n)
	Art.ball(head_n, 0.21, Vector3.ZERO, skin, Vector3(1.0, 1.05, 1.0))
	Art.cyl(head_n, 0.0, 0.05, 0.26, Vector3(0, -0.02, -0.28), skin, Vector3(-PI / 2 - 0.25, 0, 0), 8)
	Art.ball(head_n, 0.025, Vector3(0.03, 0.0, -0.3), Art.paint(Color(0.4, 0.6, 0.3), 0.5))
	Art.ball(head_n, 0.06, Vector3(0, -0.15, -0.12), skin, Vector3(1.0, 1.2, 1.0))
	for side in [-1.0, 1.0]:
		var e := Art.ball(head_n, 0.05, Vector3(side * 0.09, 0.05, -0.17), Art.paint(Color.WHITE, 0.15))
		Art.ball(e, 0.026, Vector3(0, 0, -0.035), Art.lit(Color(1.0, 0.8, 0.2), 1.0, 0.2))
		var brow := Art.box(head_n, Vector3(0.1, 0.022, 0.03), Vector3(side * 0.09, 0.115, -0.18), hair)
		brow.rotation.z = side * 0.35
		Art.capsule(head_n, 0.06, 0.5, Vector3(side * 0.2, -0.18, 0.06), hair, Vector3(0.15, 0, side * 0.2))
	var grin := Art.torus(head_n, 0.05, 0.065, Vector3(0, -0.09, -0.17), Art.paint(Art.INK, 0.6), Vector3(PI / 2 + 0.5, 0, 0))
	grin.scale = Vector3(1.0, 0.5, 0.5)
	# hat: wide brim, tall crooked cone, gold buckle
	Art.cyl(head_n, 0.44, 0.46, 0.03, Vector3(0, 0.15, 0), robe, Vector3.ZERO, 20)
	Art.cyl(head_n, 0.13, 0.22, 0.3, Vector3(0, 0.3, 0), robe, Vector3.ZERO, 14)
	var tip := Art.cyl(head_n, 0.0, 0.13, 0.42, Vector3(0.04, 0.62, 0.08), robe, Vector3(0.45, 0, -0.2), 12)
	Art.ball(tip, 0.04, Vector3(0, 0.22, 0), Art.glow(Color(1.0, 0.9, 0.5), 2.0))
	Art.cyl(head_n, 0.225, 0.23, 0.07, Vector3(0, 0.2, 0), Art.paint(Art.INK, 0.6), Vector3.ZERO, 14)
	Art.box(head_n, Vector3(0.1, 0.09, 0.03), Vector3(0, 0.2, -0.225), trim)
	# arms: one resting, one waving a wand (animated)
	Art.capsule(w, 0.07, 0.42, Vector3(-0.26, 0.5, -0.08), robe, Vector3(0.6, 0, -0.5))
	Art.ball(w, 0.06, Vector3(-0.33, 0.36, -0.22), skin)
	arm = Node3D.new()
	arm.position = Vector3(0.24, 0.66, -0.02)
	w.add_child(arm)
	Art.capsule(arm, 0.07, 0.42, Vector3(0.08, 0.02, -0.14), robe, Vector3(1.2, 0, 0.4))
	Art.ball(arm, 0.06, Vector3(0.15, 0.1, -0.32), skin)
	Art.cyl(arm, 0.012, 0.016, 0.5, Vector3(0.15, 0.3, -0.4), Art.mat(&"wood", Art.DARK_WOOD, false), Vector3(-0.35, 0, 0), 6)
	var star := Art.ball(arm, 0.06, Vector3(0.15, 0.55, -0.49), Art.glow(Color(1.0, 0.9, 0.4), 3.0))
	Art.ball(star, 0.11, Vector3.ZERO, Art.glow(Color(1.0, 0.85, 0.3), 1.0, 0.3))
	Art.flicker_light(arm, Vector3(0.15, 0.6, -0.5), Color(1.0, 0.85, 0.5), 0.9, 4.5)


## k: 0 standing .. 1 full stride
func animate(t: float, k: float, stride_bob: float) -> void:
	for i in legs.size():
		var ph := t * 6.0 + (PI if i % 3 == 0 else 0.0)
		legs[i].rotation.x = sin(ph) * 0.5 * k
	if rider:
		rider.position.y = 2.3 + absf(sin(t * 6.0)) * stride_bob * k
		rider.rotation.z = sin(t * 6.0) * 0.03 * k
	if head:
		head.rotation.x = sin(t * 1.3) * 0.05 + sin(t * 6.0) * 0.06 * k
		head.rotation.y = sin(t * 0.7) * 0.18
	if jaw:
		jaw.rotation.x = -0.1 - maxf(sin(t * 0.9), 0.0) * 0.18
	for i in tail.size():
		tail[i].rotation.y = sin(t * 1.6 - i * 0.6) * 0.16
		tail[i].rotation.x = sin(t * 1.1 - i * 0.4) * 0.05 + 0.08
	for i in tanks.size():
		tanks[i].scale = Vector3.ONE * (1.0 + sin(t * 2.5 + i) * 0.03)
	for i in puffs.size():
		var f := fmod(t * 0.9 + i * 0.5, 1.0)
		puffs[i].position.y = 2.95 + f * 0.6
		puffs[i].scale = Vector3.ONE * (0.6 + f * 1.4) * (1.0 - f * 0.6)
	if arm:
		arm.rotation.z = sin(t * 2.2) * 0.25
		arm.rotation.x = sin(t * 1.7) * 0.15
