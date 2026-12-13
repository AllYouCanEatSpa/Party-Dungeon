class_name FuzzyLook
extends RefCounted
## Builds and animates a Fuzzy's body: a soft bean shape with ears, paws, feet, a
## tail puff, a muzzle and big googly eyes. Fuzzy owns the game state; this only
## moves the little parts around so it feels alive.

var radius := 0.42
var height := 1.32
var feet: Array[MeshInstance3D] = []
var paws: Array[MeshInstance3D] = []
var ears: Array[MeshInstance3D] = []
var tail: MeshInstance3D
var muzzle: MeshInstance3D
var dark_mat: StandardMaterial3D
var light_mat: StandardMaterial3D
var _foot_rest: Array[Vector3] = []
var _paw_rest: Array[Vector3] = []
var _punch := 0.0


## The bean: flat-ish bottom, fat hips, narrower shoulders, domed head.
static func body_mesh(r: float, h: float) -> ArrayMesh:
	var hh := h * 0.5
	return Art.lathe_mesh(PackedVector2Array([
		Vector2(0.0, -hh * 0.9), Vector2(r * 0.55, -hh * 0.88), Vector2(r * 0.9, -hh * 0.7), Vector2(r * 1.04, -hh * 0.38),
		Vector2(r * 1.02, -hh * 0.05), Vector2(r * 0.94, hh * 0.3), Vector2(r * 0.88, hh * 0.55), Vector2(r * 0.74, hh * 0.78),
		Vector2(r * 0.48, hh * 0.93), Vector2(r * 0.2, hh * 0.99), Vector2(0.0, hh)]), 28)


## How wide the bean is at height y (measured from its middle).
static func radius_at(r: float, h: float, y: float) -> float:
	var hh := h * 0.5
	var prof := [Vector2(0.55, -0.88), Vector2(0.9, -0.7), Vector2(1.04, -0.38), Vector2(1.02, -0.05), Vector2(0.94, 0.3), Vector2(0.88, 0.55), Vector2(0.74, 0.78), Vector2(0.48, 0.93), Vector2(0.2, 0.99)]
	var t := y / hh
	for i in prof.size() - 1:
		if t <= prof[i + 1].y:
			return r * lerpf(prof[i].x, prof[i + 1].x, clampf(inverse_lerp(prof[i].y, prof[i + 1].y, t), 0.0, 1.0))
	return r * 0.2


## Adds the parts to `body` (the fur-covered mesh instance). `fur_mat` is the body's
## own material, shared so hurt flashes and the ghost fade reach every part.
func build(body: MeshInstance3D, fur_mat: StandardMaterial3D, fur: Color, r: float, h: float, boss: bool) -> void:
	radius = r
	height = h
	var hh := h * 0.5
	dark_mat = Art.live_paint(fur.darkened(0.45), 0.8)
	light_mat = Art.live_paint(fur.lightened(0.6), 0.7)
	# feet
	for side in [-1.0, 1.0]:
		var rest := Vector3(side * r * 0.5, -hh * 0.92, -r * 0.18)
		var foot := Art.ball(body, r * 0.36, rest, dark_mat, Vector3(1.0, 0.5, 1.45))
		feet.append(foot)
		_foot_rest.append(rest)
		for k in 3:
			Art.ball(foot, r * 0.1, Vector3((k - 1) * r * 0.2, r * 0.06, -r * 0.3), light_mat, Vector3(1, 0.7, 1))
	# paws
	for side in [-1.0, 1.0]:
		var rest := Vector3(side * r * 1.08, -hh * 0.1, -r * 0.15)
		var paw := Art.ball(body, r * 0.3, rest, fur_mat, Vector3(0.9, 1.25, 0.9))
		Art.ball(paw, r * 0.17, Vector3(0, -r * 0.2, -r * 0.08), dark_mat)
		paws.append(paw)
		_paw_rest.append(rest)
	# ears
	for side in [-1.0, 1.0]:
		var ear := Art.ball(body, r * 0.3, Vector3(side * r * 0.62, hh * 0.92, r * 0.05), fur_mat, Vector3(1.0, 1.15, 0.55))
		Art.ball(ear, r * 0.19, Vector3(0, 0, -r * 0.1), light_mat, Vector3(1.0, 1.0, 0.4))
		ear.rotation.z = -side * 0.45
		ears.append(ear)
	# tail puff
	tail = Art.ball(body, r * 0.3, Vector3(0, -hh * 0.5, r * 1.0), light_mat)
	# muzzle with a nose and a little smile
	muzzle = Art.ball(body, r * 0.4, Vector3(0, hh * 0.08, -r * 0.92), light_mat, Vector3(1.25, 0.85, 0.7))
	Art.ball(muzzle, r * 0.11, Vector3(0, r * 0.12, -r * 0.36), Art.paint(Art.INK, 0.2), Vector3(1.3, 0.9, 0.8))
	var smile := Art.torus(muzzle, r * 0.11, r * 0.15, Vector3(0, -r * 0.04, -r * 0.33), Art.paint(Art.INK, 0.6), Vector3(PI / 2 + 0.3, 0, 0))
	smile.scale = Vector3(1.0, 0.5, 0.6)
	# rosy cheeks
	for side in [-1.0, 1.0]:
		Art.ball(body, r * 0.14, Vector3(side * r * 0.62, hh * 0.12, -r * 0.7), Art.paint(Color(1.0, 0.5, 0.6, 0.75), 0.9), Vector3(1.2, 0.8, 0.5))
	for n in body.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if boss:
		_boss_extras(body, r, hh)


## The Boss form: a heavy brow and a pair of horns under the crown.
func _boss_extras(body: MeshInstance3D, r: float, hh: float) -> void:
	for side in [-1.0, 1.0]:
		var horn := Art.lathe(body, PackedVector2Array([Vector2(r * 0.16, 0.0), Vector2(r * 0.13, r * 0.25), Vector2(r * 0.07, r * 0.5), Vector2(0.0, r * 0.68)]), Art.paint(Art.BONE, 0.4), Vector3(side * r * 0.5, hh * 0.8, -r * 0.2), 8)
		horn.rotation = Vector3(-0.3, 0, -side * 0.75)
		var brow := Art.box(body, Vector3(r * 0.5, r * 0.11, r * 0.14), Vector3(side * r * 0.4, hh * 0.44 + r * 0.26, -r * 0.82), dark_mat)
		brow.rotation.z = side * 0.4


func set_color(fur: Color) -> void:
	if dark_mat:
		dark_mat.albedo_color = fur.darkened(0.45)
		light_mat.albedo_color = fur.lightened(0.6)


func set_ghost(on: bool, fur: Color) -> void:
	for m: StandardMaterial3D in [dark_mat, light_mat]:
		if m == null:
			continue
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color.a = 0.35 if on else 1.0


func punch() -> void:
	_punch = 1.0


## t: the Fuzzy's animation clock. speed: ground speed (m/s). run: 0..1 of sprint.
func animate(delta: float, t: float, speed: float, run: float, on_floor: bool, vertical: float, dancing: bool, limp: bool) -> void:
	_punch = maxf(_punch - delta * 5.0, 0.0)
	var step := t * (6.0 + speed * 1.5)
	var r := radius
	for i in feet.size():
		var side := -1.0 if i == 0 else 1.0
		var p := _foot_rest[i]
		var target := p
		if limp:
			target = p + Vector3(side * r * 0.2, r * 0.1, -r * 0.3)
		elif not on_floor:
			# legs dangle and kick in the air
			target = p + Vector3(0, -r * 0.12, sin(t * 14.0 + side) * r * 0.22)
		elif speed > 0.4:
			var ph := step + (0.0 if i == 0 else PI)
			target = p + Vector3(0, maxf(sin(ph), 0.0) * r * 0.38 * (0.5 + run), -cos(ph) * r * 0.5 * (0.5 + run))
		elif dancing:
			target = p + Vector3(0, maxf(sin(t * 14.0 + i * PI), 0.0) * r * 0.3, 0)
		feet[i].position = feet[i].position.lerp(target, 1.0 - exp(-25.0 * delta))
	for i in paws.size():
		var side := -1.0 if i == 0 else 1.0
		var p := _paw_rest[i]
		var target := p
		if limp:
			target = p + Vector3(side * r * 0.25, r * 0.5, 0)
		elif not on_floor:
			# arms fly up when rising, flail when falling
			target = p + Vector3(side * r * 0.2, r * (0.8 if vertical > 0.0 else 0.5) + sin(t * 18.0 + i * 2.0) * r * 0.2, 0)
		elif dancing:
			target = p + Vector3(side * r * 0.15, r * 1.0 + sin(t * 14.0 + i * PI) * r * 0.35, 0)
		elif speed > 0.4:
			var ph := step + (PI if i == 0 else 0.0)
			target = p + Vector3(0, 0, -cos(ph) * r * 0.55 * (0.4 + run))
		else:
			target = p + Vector3(0, sin(t * 2.2) * r * 0.04, 0)
		if i == 1 and _punch > 0.0:
			target += Vector3(-r * 0.3, r * 0.3, -r * 1.1) * sin(_punch * PI)
		paws[i].position = paws[i].position.lerp(target, 1.0 - exp(-22.0 * delta))
	# ears and tail bounce with motion
	for i in ears.size():
		var side := -1.0 if i == 0 else 1.0
		ears[i].rotation.x = lerpf(ears[i].rotation.x, clampf(speed * 0.06, 0.0, 0.5) + clampf(vertical * 0.05, -0.5, 0.5), 1.0 - exp(-10.0 * delta))
		ears[i].rotation.z = -side * (0.45 + sin(t * 3.0 + i) * 0.04)
	if tail:
		tail.position.x = sin(step * 0.5) * radius * 0.25 * clampf(run + (1.0 if dancing else 0.0), 0.0, 1.0) + sin(t * 2.0) * radius * 0.04
