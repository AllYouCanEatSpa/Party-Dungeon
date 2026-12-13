class_name WeaponChest
extends StaticBody3D
## A chest in a dungeon room. A Hero opens it with the grab button and a tier 3
## weapon pops out (picked by WeaponDef.chest_weight). Tier 3 weapons only come from chests. Chests are level nodes with the same name on
## every peer, so opening is one broadcast RPC.

const INTERACT_GROUP := &"interactables"

var room_index := -1
var opened := false
## Puzzle vaults stay shut until their puzzle is solved
var locked := false
var _lid: MeshInstance3D


func _ready() -> void:
	add_to_group(INTERACT_GROUP)
	var s := BoxShape3D.new()
	s.size = Vector3(1.1, 0.8, 0.7)
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.4
	add_child(c)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.6, 0.7)
	base.mesh = bm
	base.position.y = 0.3
	base.material_override = GrayBox.material(Color(0.55, 0.35, 0.18))
	add_child(base)
	_lid = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.15, 0.2, 0.75)
	_lid.mesh = lm
	_lid.position = Vector3(0, 0.7, 0)
	_lid.material_override = GrayBox.material(Color(0.85, 0.7, 0.25))
	add_child(_lid)


## Host: a Hero pressed grab at the chest.
func interact(_f: Fuzzy) -> void:
	if opened or locked or not multiplayer.is_server():
		return
	var weapon := pick_weapon(Tuning.weapon_defs, RandomNumberGenerator.new())
	NetUtil.broadcast(self, &"_cl_open")
	if weapon:
		Pickup.spawn(get_tree(), {"kind": "weapon", "weapon": weapon.id, "pos": global_position + global_transform.basis.z * 0.9 + Vector3.UP * 0.6})


@rpc("authority", "call_local", "reliable")
func _cl_open() -> void:
	opened = true
	remove_from_group(INTERACT_GROUP)
	var tw := create_tween()
	tw.tween_property(_lid, "rotation:x", -1.9, 0.3).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(_lid, "position", Vector3(0, 0.9, 0.35), 0.3)


static func pick_weapon(defs: Array, rng: RandomNumberGenerator) -> WeaponDef:
	defs = defs.filter(func(d): return d.tier == 3)
	var total := 0.0
	for d in defs:
		total += d.chest_weight
	var roll := rng.randf() * total
	for d in defs:
		roll -= d.chest_weight
		if roll <= 0.0:
			return d
	return defs[-1] if not defs.is_empty() else null
