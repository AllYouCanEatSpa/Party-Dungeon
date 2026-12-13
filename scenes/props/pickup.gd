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
		_mesh = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		_mesh.mesh = sm
		var om := StandardMaterial3D.new()
		om.albedo_color = Color(0.55, 1.0, 0.85, 0.8)
		om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		om.emission_enabled = true
		om.emission = Color(0.4, 1.0, 0.8)
		om.emission_energy_multiplier = 2.0
		_mesh.material_override = om
		add_child(_mesh)
		_resting = true
		visible = false
	elif kind == "gizmo":
		add_to_group(INTERACT_GROUP)
		_mesh = _gizmo_mesh(Tuning.gizmo_def(gizmo_id))
		add_child(_mesh)
		_resting = true
	else:
		_mesh = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.18
		c.bottom_radius = 0.18
		c.height = 0.05
		_mesh.mesh = c
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.82, 0.2)
		mat.metallic = 0.7
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.3, 0.0)
		_mesh.material_override = mat
		_mesh.rotation_degrees.x = 90
		add_child(_mesh)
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
	var m := MeshInstance3D.new()
	var color := def.color if def else Color.WHITE
	if def and def.effect == GizmoDef.Effect.LANTERN:
		var c := CylinderMesh.new()
		c.top_radius = 0.12
		c.bottom_radius = 0.16
		c.height = 0.32
		m.mesh = c
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.5
		m.material_override = mat
	else:
		var c := CylinderMesh.new()
		c.top_radius = 0.14
		c.bottom_radius = 0.1
		c.height = 0.22
		m.mesh = c
		m.material_override = GrayBox.material(color)
	return m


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
