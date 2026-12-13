class_name CageDropTrap
extends Trap
## A cage hidden in the ceiling. Telegraph: a shadow and rattling chains. Active: it
## slams down and locks in whoever is under it until it lifts (active_time) or their
## friends bonk it open (BREAK_HITS bonks or shots).

const HALF := 1.15
const HEIGHT := 2.2
const BREAK_HITS := 4
var _cage: Node3D
var _bars: Array[CollisionShape3D] = []
var _shadow: MeshInstance3D
var hits_left := BREAK_HITS


class CageBody extends StaticBody3D:
	var trap: CageDropTrap

	func on_bonked(_by: Node, _impulse: Vector3, damage: int = 1) -> void:
		if trap:
			trap.cage_bonked(damage)


func _build() -> void:
	_shadow = MeshInstance3D.new()
	var s := BoxMesh.new()
	s.size = Vector3(HALF * 2, 0.02, HALF * 2)
	_shadow.mesh = s
	_shadow.position.y = 0.02
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.0)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow.material_override = sm
	add_child(_shadow)
	_cage = Node3D.new()
	_cage.position.y = 3.6
	_cage.visible = false
	add_child(_cage)
	var body := CageBody.new()
	body.trap = self
	body.add_to_group(Fuzzy.BONK_GROUP)
	_cage.add_child(body)
	for side in [[Vector3(HALF, 0, 0), Vector3(0.1, HEIGHT, HALF * 2)], [Vector3(-HALF, 0, 0), Vector3(0.1, HEIGHT, HALF * 2)],
			[Vector3(0, 0, HALF), Vector3(HALF * 2, HEIGHT, 0.1)], [Vector3(0, 0, -HALF), Vector3(HALF * 2, HEIGHT, 0.1)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = side[1]
		cs.shape = bs
		cs.position = side[0] + Vector3.UP * HEIGHT / 2
		cs.disabled = true
		body.add_child(cs)
		_bars.append(cs)
		var along_x: bool = (side[1] as Vector3).x > 1.0
		var iron := Art.paint(Art.IRON, 0.4, 0.85)
		for k in 5:
			var t := -HALF + k * HALF / 2.0
			Art.cyl(_cage, 0.045, 0.045, HEIGHT, side[0] + Vector3(t if along_x else 0.0, HEIGHT / 2, 0.0 if along_x else t), iron, Vector3.ZERO, 8)
		# rails along the bottom and middle
		for y in [0.06, HEIGHT * 0.55]:
			Art.box(_cage, Vector3(HALF * 2 + 0.1, 0.09, 0.09) if along_x else Vector3(0.09, 0.09, HALF * 2 + 0.1), side[0] + Vector3.UP * y, iron)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(HALF * 2, 0.08, HALF * 2)
	roof.mesh = rm
	roof.position.y = HEIGHT
	roof.material_override = Art.mat(&"metal", Art.DARK_IRON, false)
	_cage.add_child(roof)
	Art.torus(_cage, 0.07, 0.12, Vector3(0, HEIGHT + 0.14, 0), Art.paint(Art.IRON, 0.4, 0.85))
	var chain := Props.chain(1.6)
	chain.position = Vector3(0, HEIGHT + 1.8, -0.04)
	_cage.add_child(chain)


func _telegraph_tick(p: float) -> void:
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.6 * p


func _on_active() -> void:
	hits_left = BREAK_HITS
	_cage.visible = true
	_cage.position.y = 3.6
	create_tween().tween_property(_cage, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for b in _bars:
		b.set_deferred("disabled", false)


func _host_active(_delta: float) -> void:
	if timer > def.active_time - 0.15:
		for f in fuzzies_in_box(Vector3(HALF - 0.1, 0, HALF - 0.1)):
			if not _hit_this_activation.has(f) and not f.is_boss_form:
				_hit_this_activation[f] = true
				Events.trap_hit.emit(self, f)


## Host: a bonk or a shot hit the cage.
func cage_bonked(damage: int) -> void:
	if not multiplayer.is_server() or phase != Phase.ACTIVE:
		return
	hits_left -= maxi(damage, 1)
	if hits_left <= 0:
		NetUtil.broadcast(self, &"_cl_break")


@rpc("authority", "call_local", "reliable")
func _cl_break() -> void:
	if phase == Phase.ACTIVE:
		timer = 0.0  # lifts next frame


func is_closed() -> bool:
	return phase == Phase.ACTIVE


func _on_cooldown() -> void:
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.0
	for b in _bars:
		b.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(_cage, "position:y", 3.6, 0.5)
	tw.tween_callback(func(): _cage.visible = false)
