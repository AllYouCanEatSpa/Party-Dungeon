class_name BossBot
extends Node
## Boss bot (plan §2.9): springs ready traps when a visible Hero is on them and drops
## eggs on a timer a room ahead of the Heroes. Lets one developer test the Heroes alone.

@export var think_interval := 0.2
@export var egg_interval := 9.0

var main: Node
var _t := 0.0
var _egg_t := 4.0
var _picked := false


func _ready() -> void:
	main = GameMain.find(get_tree())


func _process(delta: float) -> void:
	if Game.state == &"BOSS_PREP" and Game.local_is_boss() and Game.boss_perk == "" and not _picked:
		_picked = true
		Game.pick_perk(randi() % 3)
	if main == null or not Game.local_is_boss() or not (Game.state in [&"RUN", &"THRONE"]):
		return
	var lvl := main.level as DungeonLevel
	if lvl == null:
		return
	_t -= delta
	_egg_t -= delta
	if _t > 0.0:
		return
	_t = think_interval
	var seen: Dictionary = main.boss_sight.visible_heroes
	for peer in seen:
		var p: Vector3 = seen[peer]
		for trap in lvl.traps:
			if trap.is_ready() and Vector2(trap.global_position.x - p.x, trap.global_position.z - p.z).length() < trigger_radius(trap):
				trap.request_fire()
	if _egg_t <= 0.0:
		_egg_t = egg_interval
		_drop_egg(lvl, seen)


static func trigger_radius(trap: Trap) -> float:
	return 2.0 if trap.def.socket_kinds.has("swing") else 1.3


func _drop_egg(lvl: DungeonLevel, seen: Dictionary) -> void:
	var be: BossEggs = main.boss_eggs
	var egg_id := ""
	for id in be.ids():
		if be.supply.get(id, 0) > 0:
			egg_id = id
			break
	if egg_id == "":
		return
	var known: Array = seen.values()
	for peer in main.boss_sight.last_known:
		known.append(main.boss_sight.last_known[peer][0])
	if known.is_empty():
		return
	var room := lvl.room_at(known[0])
	if room == null:
		return
	var path := lvl.main_path_rooms()
	var ahead := path[mini(maxi(room.main_path_index, 0) + 1, path.size() - 1)]
	be.request_drop(egg_id, ahead.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
