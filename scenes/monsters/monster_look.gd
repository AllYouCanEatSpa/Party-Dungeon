class_name MonsterLook
extends RefCounted
## Builds and animates the monsters. Each kind has its own silhouette so players can
## tell them apart at a glance: the Biter is a snapping ball of teeth, the Spitter a
## bulgy-eyed slug with a snout, the Brute a horned bruiser with big fists, and the
## Chonk a huge spotted lump. All are built facing -Z.

var root: Node3D
var skin: StandardMaterial3D      ## flashes when hurt / winding up
var jaw: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var extras: Array[Node3D] = []   ## things that jiggle (eye stalks, spikes, belly)
var kind := ""
var r := 0.3
var h := 0.6
var _t := 0.0
var _attack := 0.0


func build(parent: Node3D, def: MonsterDef) -> Node3D:
	kind = def.id
	r = def.radius
	h = maxf(def.height, def.radius * 2.0)
	root = Node3D.new()
	root.name = "Look"
	parent.add_child(root)
	skin = Art.live_paint(def.color, 0.45)
	match kind:
		"biter":
			_biter(def.color)
		"spitter":
			_spitter(def.color)
		"brute":
			_brute(def.color)
		"chonk":
			_chonk(def.color)
		_:
			_generic(def.color)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_parent() != root:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _eye(parent: Node3D, pos: Vector3, size: float, iris: Color = Color(1.0, 0.85, 0.2), angry: float = 0.0) -> MeshInstance3D:
	var white := Art.ball(parent, size, pos, Art.paint(Color(1.0, 0.98, 0.9), 0.15))
	var ir := Art.ball(white, size * 0.62, Vector3(0, 0, -size * 0.55), Art.lit(iris, 0.6, 0.2), Vector3(1, 1, 0.5))
	Art.ball(ir, size * 0.3, Vector3(0, 0, -size * 0.25), Art.paint(Art.INK, 0.1), Vector3(0.6, 1.2, 0.5))
	Art.ball(white, size * 0.14, Vector3(size * 0.25, size * 0.3, -size * 0.85), Art.glow(Color.WHITE, 1.0))
	if angry != 0.0:
		var lid := Art.box(white, Vector3(size * 2.2, size * 0.7, size * 1.4), Vector3(0, size * 0.75, -size * 0.3), skin)
		lid.rotation.z = angry
	return white


func _teeth(parent: Node3D, width: float, y: float, z: float, count: int, size: float, up: bool) -> void:
	var bone := Art.paint(Art.BONE, 0.25)
	for k in count:
		var t := (k + 0.5) / count - 0.5
		var a := t * 2.2
		var tooth := Art.cyl(parent, 0.0 if up else size * 0.5, size * 0.5 if up else 0.0, size * 1.3, Vector3(sin(a) * width, y, z * cos(a)), bone, Vector3.ZERO, 5)
		tooth.rotation.y = -a


## Biter: a ball that is mostly mouth, on two stubby legs, with a mohawk of spikes.
func _biter(color: Color) -> void:
	var cy := h * 0.55
	var dark := Art.paint(color.darkened(0.5), 0.6)
	var body := Art.ball(root, r * 1.05, Vector3(0, cy, 0), skin, Vector3(1.0, 0.95, 1.05))
	# gaping mouth: dark hollow on the front, upper teeth fixed, lower jaw hinged
	Art.ball(body, r * 0.78, Vector3(0, -r * 0.1, -r * 0.5), Art.paint(Color(0.35, 0.05, 0.1), 0.6), Vector3(1.0, 0.62, 0.8))
	_teeth(body, r * 0.72, r * 0.2, -r * 0.92, 6, r * 0.2, false)
	jaw = Node3D.new()
	jaw.position = Vector3(0, -r * 0.3, 0)
	body.add_child(jaw)
	var chin := Art.ball(jaw, r * 0.9, Vector3(0, -r * 0.1, -r * 0.12), skin, Vector3(1.0, 0.42, 1.0))
	_teeth(chin, r * 0.66, r * 0.34, -r * 0.82, 5, r * 0.2, true)
	Art.ball(jaw, r * 0.32, Vector3(0, r * 0.05, -r * 0.35), Art.paint(Color(0.95, 0.4, 0.5), 0.4), Vector3(1.2, 0.4, 1.6))
	for side in [-1.0, 1.0]:
		_eye(body, Vector3(side * r * 0.42, r * 0.62, -r * 0.62), r * 0.3, Color(1.0, 0.85, 0.2), side * 0.5)
		var leg := Art.capsule(root, r * 0.2, r * 0.7, Vector3(side * r * 0.5, r * 0.3, 0), dark)
		Art.ball(leg, r * 0.3, Vector3(0, -r * 0.28, -r * 0.14), dark, Vector3(1, 0.5, 1.5))
		legs.append(leg)
	for k in 4:
		var spike := Art.cyl(body, 0.0, r * 0.16, r * (0.5 - k * 0.07), Vector3(0, r * (0.98 - k * 0.1), r * (-0.2 + k * 0.33)), dark, Vector3(0.3 + k * 0.35, 0, 0), 6)
		extras.append(spike)


## Spitter: a pear-shaped slug with a long snout, eyes on stalks and a glowing belly.
func _spitter(color: Color) -> void:
	var dark := Art.paint(color.darkened(0.45), 0.5)
	var body := Art.lathe(root, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(r * 1.05, h * 0.04), Vector2(r * 1.15, h * 0.25), Vector2(r * 0.95, h * 0.5),
		Vector2(r * 0.7, h * 0.75), Vector2(r * 0.55, h * 0.92), Vector2(0.0, h * 1.02)]), skin, Vector3.ZERO, 18)
	var belly := Art.ball(body, r * 0.7, Vector3(0, h * 0.3, -r * 0.55), Art.lit(Color(0.75, 1.0, 0.3), 0.9, 0.2), Vector3(1.0, 1.0, 0.6))
	extras.append(belly)
	# snout: a tube it spits from
	jaw = Node3D.new()
	jaw.position = Vector3(0, h * 0.72, -r * 0.5)
	body.add_child(jaw)
	Art.cyl(jaw, r * 0.24, r * 0.34, r * 0.9, Vector3(0, 0, -r * 0.35), skin, Vector3(PI / 2, 0, 0), 12)
	Art.torus(jaw, r * 0.16, r * 0.34, Vector3(0, 0, -r * 0.8), dark, Vector3(PI / 2, 0, 0))
	Art.cyl(jaw, r * 0.17, r * 0.17, 0.02, Vector3(0, 0, -r * 0.81), Art.paint(Color(0.2, 0.05, 0.1), 0.8), Vector3(PI / 2, 0, 0), 12)
	for side in [-1.0, 1.0]:
		var stalk := Node3D.new()
		stalk.position = Vector3(side * r * 0.34, h * 0.92, -r * 0.1)
		stalk.rotation.z = -side * 0.4
		body.add_child(stalk)
		Art.cyl(stalk, r * 0.09, r * 0.12, r * 0.6, Vector3(0, r * 0.3, 0), skin, Vector3.ZERO, 8)
		_eye(stalk, Vector3(0, r * 0.68, -r * 0.05), r * 0.3, Color(1.0, 0.5, 0.2))
		extras.append(stalk)
	for k in 5:
		var a := -0.9 + k * 0.45
		Art.ball(body, r * (0.14 + 0.03 * (k % 2)), Vector3(sin(a) * r * 0.75, h * (0.55 - 0.04 * (k % 2)), cos(a) * r * 0.72), dark, Vector3(1, 1, 0.6))


## Brute: top-heavy, tiny horned head sunk between huge shoulders, fists like boulders.
func _brute(color: Color) -> void:
	var dark := Art.paint(color.darkened(0.45), 0.6)
	var hide := Art.paint(color.lightened(0.25), 0.6)
	var torso := Art.lathe(root, PackedVector2Array([
		Vector2(0.0, h * 0.22), Vector2(r * 0.7, h * 0.24), Vector2(r * 0.85, h * 0.45), Vector2(r * 1.08, h * 0.68),
		Vector2(r * 1.0, h * 0.86), Vector2(r * 0.6, h * 0.96), Vector2(0.0, h * 0.98)]), skin, Vector3.ZERO, 18)
	Art.ball(torso, r * 0.7, Vector3(0, h * 0.52, -r * 0.5), hide, Vector3(1.0, 1.25, 0.55))
	var head := Art.ball(torso, r * 0.48, Vector3(0, h * 0.9, -r * 0.45), skin, Vector3(1.0, 0.9, 1.0))
	jaw = Node3D.new()
	jaw.position = Vector3(0, -r * 0.2, 0)
	head.add_child(jaw)
	var chin := Art.box(jaw, Vector3(r * 0.7, r * 0.22, r * 0.5), Vector3(0, -r * 0.08, -r * 0.3), skin)
	for side in [-1.0, 1.0]:
		Art.cyl(chin, 0.0, r * 0.07, r * 0.3, Vector3(side * r * 0.26, r * 0.22, -r * 0.2), Art.paint(Art.BONE, 0.25), Vector3.ZERO, 6)
		_eye(head, Vector3(side * r * 0.2, r * 0.1, -r * 0.4), r * 0.13, Color(1.0, 0.9, 0.3), side * 0.55)
		var horn := Art.lathe(head, PackedVector2Array([Vector2(r * 0.14, 0.0), Vector2(r * 0.11, r * 0.2), Vector2(r * 0.05, r * 0.42), Vector2(0.0, r * 0.55)]), Art.paint(Art.BONE, 0.35), Vector3(side * r * 0.36, r * 0.22, -r * 0.05), 8)
		horn.rotation = Vector3(-0.25, 0, -side * 0.85)
		# arm: shoulder, forearm, fist
		var arm := Node3D.new()
		arm.position = Vector3(side * r * 1.05, h * 0.8, -r * 0.05)
		root.add_child(arm)
		Art.ball(arm, r * 0.42, Vector3.ZERO, skin)
		Art.capsule(arm, r * 0.26, h * 0.42, Vector3(side * r * 0.12, -h * 0.2, -r * 0.1), skin)
		Art.ball(arm, r * 0.46, Vector3(side * r * 0.16, -h * 0.44, -r * 0.18), dark, Vector3(1.0, 0.9, 1.1))
		Art.torus(arm, r * 0.22, r * 0.34, Vector3(side * r * 0.14, -h * 0.3, -r * 0.14), Art.paint(Art.DARK_IRON, 0.4, 0.8))
		arms.append(arm)
		var leg := Art.capsule(root, r * 0.3, h * 0.3, Vector3(side * r * 0.45, h * 0.14, 0), dark)
		Art.ball(leg, r * 0.36, Vector3(0, -h * 0.11, -r * 0.14), dark, Vector3(1, 0.5, 1.4))
		legs.append(leg)
	# loincloth and belt
	Art.torus(torso, r * 0.62, r * 0.8, Vector3(0, h * 0.3, 0), Art.mat(&"wood", Art.DARK_WOOD, false, "-", 0.4))
	Art.box(torso, Vector3(r * 0.34, r * 0.3, 0.06), Vector3(0, h * 0.3, -r * 0.74), Art.shiny(Art.BRASS))


## Chonk: an enormous spotted lump with a tiny face, a wide mouth and stubby limbs.
func _chonk(color: Color) -> void:
	var dark := Art.paint(color.darkened(0.45), 0.6)
	var belly_mat := Art.paint(color.lightened(0.45), 0.6)
	var body := Art.lathe(root, PackedVector2Array([
		Vector2(0.0, h * 0.04), Vector2(r * 0.8, h * 0.06), Vector2(r * 1.05, h * 0.25), Vector2(r * 1.08, h * 0.45),
		Vector2(r * 0.92, h * 0.68), Vector2(r * 0.66, h * 0.86), Vector2(r * 0.3, h * 0.97), Vector2(0.0, h)]), skin, Vector3.ZERO, 24)
	var belly := Art.ball(body, r * 0.78, Vector3(0, h * 0.34, -r * 0.42), belly_mat, Vector3(1.0, 1.0, 0.7))
	extras.append(belly)
	# wide mouth with a hinged lower lip and blunt teeth
	Art.ball(body, r * 0.5, Vector3(0, h * 0.64, -r * 0.6), Art.paint(Color(0.35, 0.05, 0.1), 0.6), Vector3(1.4, 0.5, 0.8))
	_teeth(body, r * 0.56, h * 0.69, -r * 0.98, 6, r * 0.13, false)
	jaw = Node3D.new()
	jaw.position = Vector3(0, h * 0.6, -r * 0.5)
	body.add_child(jaw)
	var lip := Art.ball(jaw, r * 0.6, Vector3(0, -r * 0.08, -r * 0.2), skin, Vector3(1.3, 0.34, 0.9))
	for side in [-1.0, 1.0]:
		Art.cyl(lip, 0.0, r * 0.1, r * 0.36, Vector3(side * r * 0.42, r * 0.2, -r * 0.3), Art.paint(Art.BONE, 0.25), Vector3.ZERO, 6)
		_eye(body, Vector3(side * r * 0.3, h * 0.82, -r * 0.62), r * 0.2, Color(1.0, 0.4, 0.3), side * 0.4)
		var arm := Node3D.new()
		arm.position = Vector3(side * r * 0.98, h * 0.52, -r * 0.1)
		root.add_child(arm)
		Art.capsule(arm, r * 0.2, r * 0.75, Vector3(side * r * 0.1, -r * 0.2, -r * 0.1), skin, Vector3(0, 0, side * 0.5))
		Art.ball(arm, r * 0.26, Vector3(side * r * 0.24, -r * 0.5, -r * 0.14), dark)
		arms.append(arm)
		var leg := Art.ball(root, r * 0.34, Vector3(side * r * 0.5, r * 0.16, -r * 0.1), dark, Vector3(1.0, 0.55, 1.4))
		legs.append(leg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 12:
		var a := rng.randf_range(0.9, TAU - 0.9) + PI / 2  # keep the front clear
		var y := rng.randf_range(0.2, 0.8)
		var ring := r * lerpf(1.06, 0.7, absf(y - 0.35) * 1.6)
		var p := Vector3(cos(a) * ring, y * h, sin(a) * ring)
		var spot := Art.ball(body, r * rng.randf_range(0.1, 0.2), p, dark, Vector3(1, 1, 0.3))
		spot.look_at_from_position(p, Vector3(p.x * 2.0, p.y + 0.001, p.z * 2.0), Vector3.UP)
	# a tiny crown of warts
	for k in 3:
		Art.ball(body, r * 0.1, Vector3((k - 1) * r * 0.2, h * 0.97, 0), dark)


func _generic(color: Color) -> void:
	var body := Art.capsule(root, r, h, Vector3(0, h / 2, 0), skin)
	for side in [-1.0, 1.0]:
		_eye(body, Vector3(side * r * 0.4, h * 0.25, -r * 0.85), r * 0.28)
	jaw = Node3D.new()
	body.add_child(jaw)


## state: Monster.State as int (0 idle, 1 chase, 2 attack, 3 stagger)
func animate(delta: float, speed: float, state: int) -> void:
	_t += delta * (1.0 + speed * 0.6)
	var attacking := state == 2
	_attack = lerpf(_attack, 1.0 if attacking else 0.0, 1.0 - exp(-12.0 * delta))
	var moving := clampf(speed / 2.0, 0.0, 1.0)
	var step := _t * 7.0
	# body: bob while moving, breathe at rest, rear back before a hit
	root.position.y = absf(sin(step)) * r * 0.16 * moving + sin(_t * 2.0) * r * 0.02
	root.rotation.z = sin(step) * 0.1 * moving + (sin(_t * 40.0) * 0.08 if state == 3 else 0.0)
	root.rotation.x = _attack * (0.3 if kind == "spitter" else -0.22)
	root.scale = Vector3.ONE * (1.0 + _attack * 0.12)
	if jaw:
		var open := _attack * 0.9 + (0.12 + sin(_t * 9.0) * 0.12) * moving + 0.05
		if kind == "spitter":
			jaw.scale = Vector3.ONE * (1.0 + _attack * 0.5)
			jaw.rotation.x = _attack * 0.4
		else:
			jaw.rotation.x = -open
	for i in legs.size():
		var ph := step + i * PI
		legs[i].rotation.x = sin(ph) * 0.7 * moving
		legs[i].position.y = legs[i].position.y  # hinge only
	for i in arms.size():
		var side := -1.0 if i == 0 else 1.0
		arms[i].rotation.x = sin(step + i * PI) * 0.5 * moving + _attack * 2.3
		arms[i].rotation.z = side * _attack * 0.35
	for i in extras.size():
		var e := extras[i]
		if kind == "spitter" and i == 0:
			e.scale = Vector3(1.0, 1.0, 0.6) * (1.0 + sin(_t * 3.0) * 0.06 + _attack * 0.35)
		elif kind == "chonk":
			e.scale = Vector3(1.0, 1.0, 0.7) * (1.0 + sin(_t * 2.2) * 0.04)
		else:
			e.rotation.z = sin(_t * 5.0 + i) * 0.12
