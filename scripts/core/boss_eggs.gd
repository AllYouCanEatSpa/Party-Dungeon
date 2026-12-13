class_name BossEggs
extends Node
## The Boss's limited eggs. The host holds the supply (from ScalingTable by Hero
## count, split by EggDef.supply_share) and validates every drop: inside an egg zone
## and at least EggDef.min_hero_distance from every Hero. A drop that's too close
## fizzles and the egg is refunded (nothing is spent).

var main: Node
## egg id -> count. Host is the source of truth; the Boss gets a copy.
var supply: Dictionary = {}
## Boss client: which hotbar slot is selected (-1 = none)
var selected := 0


## Host: fill the supply at the start of Boss Prep.
func reset_supply(heroes: int) -> void:
	supply = split_supply(Tuning.scaling.pick(Tuning.scaling.eggs, heroes), Tuning.egg_defs)
	_push_supply()


static func split_supply(total: int, defs: Array) -> Dictionary:
	var out := {}
	var share := 0.0
	for d in defs:
		share += d.supply_share
	var given := 0
	for d in defs:
		var n := int(floor(total * d.supply_share / maxf(share, 0.001)))
		out[d.id] = n
		given += n
	# hand out rounding leftovers in data order
	var i := 0
	while given < total and not defs.is_empty():
		out[defs[i % defs.size()].id] += 1
		given += 1
		i += 1
	return out


func ids() -> Array:
	var out: Array = []
	for d in Tuning.egg_defs:
		out.append(d.id)
	return out


func _push_supply() -> void:
	if Game.boss_id != 0:
		Net.send(Game.boss_id, self, &"_cl_supply", [supply])
	Events.egg_supply_changed.emit(supply)


@rpc("authority", "reliable")
func _cl_supply(s: Dictionary) -> void:
	supply = s
	Events.egg_supply_changed.emit(supply)


## Boss client: try to drop the selected egg at a floor point.
func request_drop(egg_id: String, pos: Vector3) -> void:
	Net.send(1, self, &"_srv_drop", [egg_id, pos])


@rpc("any_peer", "reliable")
func _srv_drop(egg_id: String, pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = Net.my_id()
	server_drop(sender, egg_id, pos)


## Host: returns "" if the egg was placed, else why not ("fizzled" refunds the egg).
func server_drop(sender: int, egg_id: String, pos: Vector3) -> String:
	if not Game.is_boss(sender) or not (Game.state in [&"BOSS_PREP", &"RUN", &"THRONE"]):
		return "not allowed"
	var def := Tuning.egg_def(egg_id)
	if def == null or supply.get(egg_id, 0) <= 0:
		return "none left"
	if Game.state == &"THRONE":
		# saved eggs come out in the Throne Room
		var lvl := main.level as DungeonLevel if main else null
		if lvl == null or lvl.room_at(pos) != lvl.throne_room():
			return "not in the throne room"
	elif not in_egg_zone(pos):
		return "not an egg zone"
	var heroes: Array = []
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.owner_peer != Game.boss_id and f.state != Fuzzy.State.GHOST:
			heroes.append(f.global_position)
	if too_close(pos, heroes, def.min_hero_distance):
		Events.egg_fizzled.emit(pos)
		Fx.puff(get_tree(), pos + Vector3.UP * 0.3, Color(0.6, 0.6, 0.6))
		Net.send(sender, self, &"_cl_fizzled", [pos])
		return "fizzled"
	supply[egg_id] -= 1
	_push_supply()
	if main:
		main.spawn_egg(egg_id, pos + Vector3.UP * 0.45)
	return ""


@rpc("authority", "reliable")
func _cl_fizzled(pos: Vector3) -> void:
	Events.egg_fizzled.emit(pos)


static func too_close(pos: Vector3, heroes: Array, min_dist: float) -> bool:
	for h in heroes:
		if Vector2(h.x - pos.x, h.z - pos.z).length() < min_dist:
			return true
	return false


func in_egg_zone(pos: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = pos + Vector3.UP * 0.4
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.collision_mask = RoomKit.EGG_ZONE_LAYER
	var world := get_viewport().world_3d if is_inside_tree() else null
	if world == null:
		return false
	return not world.direct_space_state.intersect_point(q, 1).is_empty()
