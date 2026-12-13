class_name Pickup
extends Node3D
## Coins (collected by touching) and weapons (picked up with the grab button).
## Spawned by the host through Main's PickupSpawner.

const GROUP := &"pickups"
const INTERACT_GROUP := &"interactables"

var kind := "coin"
var weapon_id := ""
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
	_mesh.rotation.y += delta * 3.0
	_mesh.position.y = 0.35 + sin(_t * 3.0) * 0.08 if _resting else 0.35


func _rest_height() -> float:
	return get_meta("ground_y", 0.0)


func _physics_process(_delta: float) -> void:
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


## Host: grab button near a weapon.
func interact(f: Fuzzy) -> void:
	if kind == "weapon" and not is_queued_for_deletion():
		f.equip_weapon(weapon_id)
		queue_free()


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
	p.value = d.get("value", 1)
	p.position = d.pos
	p.set_meta("ground_y", d.pos.y - 0.3)
	return p
