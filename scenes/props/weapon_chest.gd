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
	# iron-bound wooden chest with a domed lid, a gold lock and a warm glow inside
	var wood := Art.mat(&"wood", Color(0.85, 0.7, 0.6), false, "-", 0.9)
	var iron := Art.paint(Art.DARK_IRON, 0.45, 0.8)
	var gold := Art.shiny(Art.GOLD, 0.25)
	Art.box(self, Vector3(1.1, 0.55, 0.7), Vector3(0, 0.275, 0), wood)
	for x in [-0.42, 0.0, 0.42]:
		Art.box(self, Vector3(0.1, 0.57, 0.73), Vector3(x, 0.28, 0), iron)
	for x in [-0.56, 0.56]:
		for z in [-0.36, 0.36]:
			Art.box(self, Vector3(0.08, 0.6, 0.08), Vector3(x, 0.3, z), gold)
	Art.box(self, Vector3(0.9, 0.04, 0.55), Vector3(0, 0.53, 0), Art.glow(Color(1.0, 0.8, 0.3), 2.0))
	# the lid hinges at the back edge; _lid is the node the open tween moves
	_lid = MeshInstance3D.new()
	_lid.position = Vector3(0, 0.55, -0.35)
	add_child(_lid)
	var dome := Art.cyl(_lid, 0.36, 0.36, 1.12, Vector3(0, 0.03, 0.35), wood, Vector3(0, 0, PI / 2), 16)
	dome.scale = Vector3(0.75, 1, 1)
	for x in [-0.42, 0.0, 0.42]:
		var band := Art.cyl(_lid, 0.375, 0.375, 0.1, Vector3(x, 0.03, 0.35), iron, Vector3(0, 0, PI / 2), 16)
		band.scale = Vector3(0.75, 1, 1)
	Art.box(_lid, Vector3(0.2, 0.26, 0.08), Vector3(0, 0.03, 0.71), gold)
	Art.ball(_lid, 0.045, Vector3(0, 0.01, 0.76), Art.paint(Art.INK))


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
	tw.tween_property(_lid, "rotation:x", -1.25, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
