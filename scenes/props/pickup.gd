class_name Pickup
extends Node3D
## Coins (collected by touching), weapons and Gizmos (picked up with the grab button),
## and ghost energy orbs (only ghosts can see and collect them).
## Spawned by the host through Main's PickupSpawner.

const GROUP := &"pickups"
const INTERACT_GROUP := &"interactables"
const ORB_GROUP := &"ghost_orbs"

var kind := "coin"
var weapon_id := ""
var gizmo_id := ""
var value := 1
var _t := 0.0
var _mesh: MeshInstance3D
var _spawn_vel := Vector3.ZERO
var _resting := false


func _ready() -> void:
	add_to_group(GROUP)
	if kind == "weapon":
		add_to_group(INTERACT_GROUP)
		var def := Tuning.weapon_def(weapon_id)
		_mesh = WeaponVisual.build(def) if def else MeshInstance3D.new()
		add_child(_mesh)
		_spawn_vel = Vector3(0, 4.0, 0)
	elif kind == "orb":
		add_to_group(ORB_GROUP)
		_mesh = Art.ball(self, 0.14, Vector3.ZERO, Art.glow(Color(0.7, 1.0, 0.9), 2.5))
		Art.ball(_mesh, 0.24, Vector3.ZERO, Art.glow(Color(0.4, 1.0, 0.8), 1.2, 0.35))
		for k in 2:
			Art.torus(_mesh, 0.25, 0.28, Vector3.ZERO, Art.glow(Color(0.5, 1.0, 0.85), 1.6, 0.7), Vector3(PI / 2 * k + 0.4, 0, 0.5))
		_resting = true
		visible = false
	elif kind == "gizmo":
		add_to_group(INTERACT_GROUP)
		_mesh = _gizmo_mesh(Tuning.gizmo_def(gizmo_id))
		add_child(_mesh)
		_resting = true
	else:
		# a fat gold coin with a raised rim and a star stamped on each face
		var gold := Art.live_paint(Art.GOLD, 0.25, 0.9)
		gold.emission = Color(0.35, 0.25, 0.0)
		_mesh = Art.cyl(self, 0.17, 0.17, 0.045, Vector3.ZERO, gold, Vector3(PI / 2, 0, 0), 20)
		Art.torus(_mesh, 0.14, 0.19, Vector3.ZERO, gold)
		for side in [-1.0, 1.0]:
			var star := Art.cyl(_mesh, 0.085, 0.085, 0.012, Vector3(0, side * 0.026, 0), Art.shiny(Color(1.0, 0.93, 0.55), 0.2), Vector3.ZERO, 5)
			star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := hash(name)
		_spawn_vel = Vector3((h % 200 - 100) / 60.0, 4.5, ((h / 200) % 200 - 100) / 60.0)


func _process(delta: float) -> void:
	_t += delta
	if not _resting:
		_spawn_vel.y -= 14.0 * delta
		position += _spawn_vel * delta
		if _spawn_vel.y < 0.0 and position.y <= _rest_height():
			position.y = _rest_height()
			_resting = true
	if kind == "orb":
		visible = _local_is_ghost()
	_mesh.rotation.y += delta * 3.0
	_mesh.position.y = 0.35 + sin(_t * 3.0) * 0.08 if _resting else 0.35


func _rest_height() -> float:
	return get_meta("ground_y", 0.0)


func _local_is_ghost() -> bool:
	var main := GameMain.find(get_tree())
	var f := main.local_fuzzy() if main else null
	return f != null and f.state == Fuzzy.State.GHOST


func _physics_process(_delta: float) -> void:
	if kind == "orb":
		_collect_orb()
		return
	if kind != "coin" or not multiplayer.is_server() or _t < 0.4 or is_queued_for_deletion():
		return
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.owner_peer == Game.boss_id or f.state == Fuzzy.State.GHOST:
			continue
		if Vector2(f.global_position.x - global_position.x, f.global_position.z - global_position.z).length() < 1.0 and absf(f.global_position.y - global_position.y) < 2.0:
			Game.add_coins(f.owner_peer, value)
			queue_free()
			return


## Host: a ghost floats through an orb.
func _collect_orb() -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.state != Fuzzy.State.GHOST or f.ghost_energy >= Game.rules.ghost_energy_max:
			continue
		if f.global_position.distance_to(global_position) < 1.1:
			f.add_ghost_energy(value)
			queue_free()
			return


## Host: grab button near a weapon.
func interact(f: Fuzzy) -> void:
	if is_queued_for_deletion():
		return
	if kind == "weapon":
		f.equip_weapon(weapon_id)
		queue_free()
	elif kind == "gizmo" and f.gizmo_id == "":
		f.equip_gizmo(gizmo_id)
		queue_free()


static func _gizmo_mesh(def: GizmoDef) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var color := def.color if def else Color.WHITE
	var effect := def.effect if def else -1
	match effect:
		GizmoDef.Effect.LANTERN:
			var iron := Art.paint(Art.DARK_IRON, 0.45, 0.8)
			Art.cyl(root, 0.11, 0.13, 0.24, Vector3.ZERO, Art.glow(color, 2.2, 0.9), Vector3.ZERO, 8)
			Art.cyl(root, 0.15, 0.15, 0.04, Vector3(0, -0.14, 0), iron, Vector3.ZERO, 8)
			Art.cyl(root, 0.04, 0.15, 0.1, Vector3(0, 0.17, 0), iron, Vector3.ZERO, 8)
			Art.torus(root, 0.05, 0.07, Vector3(0, 0.27, 0), iron, Vector3(PI / 2, 0, 0))
		GizmoDef.Effect.CORK:
			Art.cyl(root, 0.14, 0.1, 0.24, Vector3.ZERO, Art.mat(&"bark", Color(1.0, 0.85, 0.65), false, "-", 0.3), Vector3.ZERO, 12)
		GizmoDef.Effect.BROLLY:
			Art.lathe(root, PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.2, 0.1), Vector2(0.1, 0.17), Vector2(0.0, 0.2)]), Art.paint(color, 0.4), Vector3(0, 0.02, 0), 8)
			Art.cyl(root, 0.012, 0.012, 0.4, Vector3(0, -0.1, 0), Art.mat(&"wood", Art.DARK_WOOD, false), Vector3.ZERO, 6)
			Art.torus(root, 0.025, 0.045, Vector3(0.035, -0.3, 0), Art.mat(&"wood", Art.DARK_WOOD, false), Vector3(PI / 2, 0, 0))
		GizmoDef.Effect.POGO:
			var steel := Art.shiny(Art.STEEL)
			Art.cyl(root, 0.02, 0.02, 0.5, Vector3.ZERO, steel, Vector3.ZERO, 6)
			Art.cyl(root, 0.015, 0.015, 0.26, Vector3(0, 0.22, 0), Art.paint(color, 0.4), Vector3(0, 0, PI / 2), 6)
			Art.cyl(root, 0.015, 0.015, 0.2, Vector3(0, -0.08, 0), Art.paint(color, 0.4), Vector3(0, 0, PI / 2), 6)
			for k in 3:
				Art.torus(root, 0.035, 0.055, Vector3(0, -0.14 - k * 0.04, 0), steel)
			Art.ball(root, 0.045, Vector3(0, -0.27, 0), Art.paint(Art.INK, 0.9))
		GizmoDef.Effect.HUSH:
			Art.cyl(root, 0.22, 0.22, 0.02, Vector3(0, -0.08, 0), Art.mat(&"fabric", color, false), Vector3.ZERO, 16)
			Art.lathe(root, PackedVector2Array([Vector2(0.14, -0.08), Vector2(0.13, 0.04), Vector2(0.08, 0.12), Vector2(0.0, 0.14)]), Art.mat(&"fabric", color, false), Vector3.ZERO, 14)
			Art.cyl(root, 0.142, 0.142, 0.04, Vector3(0, -0.05, 0), Art.paint(Art.GOLD, 0.4), Vector3.ZERO, 14)
		GizmoDef.Effect.SMOKE:
			Art.ball(root, 0.14, Vector3.ZERO, Art.paint(Art.DARK_IRON, 0.5, 0.6))
			Art.cyl(root, 0.04, 0.04, 0.06, Vector3(0, 0.15, 0), Art.shiny(Art.BRASS), Vector3.ZERO, 8)
			Art.ball(root, 0.03, Vector3(0.03, 0.22, 0), Art.glow(Color(1.0, 0.7, 0.3), 2.5))
			for k in 3:
				Art.ball(root, 0.06 - k * 0.012, Vector3(0.05 + k * 0.03, 0.26 + k * 0.07, 0), Art.paint(Color(color.r, color.g, color.b, 0.6)))
		_:
			Art.cyl(root, 0.14, 0.1, 0.22, Vector3.ZERO, Art.paint(color), Vector3.ZERO, 12)
	return root


## Static helpers (host) ------------------------------------------------------------

static func drop_coins(tree: SceneTree, pos: Vector3, count: int) -> void:
	for i in count:
		spawn(tree, {"kind": "coin", "pos": pos, "value": 1})


static func spawn(tree: SceneTree, d: Dictionary) -> void:
	var main := GameMain.find(tree)
	if main and main.has_method("spawn_pickup"):
		main.spawn_pickup(d)
	elif tree.current_scene:
		var p := from_data(d, "Pickup%d" % randi())
		tree.current_scene.add_child(p)


static func from_data(d: Dictionary, node_name: String) -> Pickup:
	var p := Pickup.new()
	p.name = node_name
	p.kind = d.get("kind", "coin")
	p.weapon_id = d.get("weapon", "")
	p.gizmo_id = d.get("gizmo", "")
	p.value = d.get("value", 1)
	p.position = d.pos
	p.set_meta("ground_y", d.pos.y - 0.3)
	return p
