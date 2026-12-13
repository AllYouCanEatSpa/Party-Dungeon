class_name BossFormBot
extends Node
## The Boss in person (Throne Room) for --bot tests: walk at the nearest standing
## Hero and bonk them, stomp when they crowd in, toss the crown at runners, issue
## Decrees, throw saved eggs and spring arena traps under Heroes.

var main: Node
var _egg_t := 3.0


func _ready() -> void:
	process_physics_priority = -10
	main = GameMain.find(get_tree())


func _physics_process(_delta: float) -> void:
	var f := get_parent() as Fuzzy
	if f == null or main == null or not f.is_multiplayer_authority():
		return
	f.input.move = Vector2.ZERO
	if Game.state != &"THRONE" or f.state != Fuzzy.State.NORMAL:
		return
	var best: Fuzzy = null
	var best_d := INF
	for h in RunRules.heroes(main):
		if RunRules.is_up(h):
			var d := h.global_position.distance_to(f.global_position)
			if d < best_d:
				best_d = d
				best = h
	if best == null:
		return
	_use_abilities(f, best, best_d, _delta)
	var to := best.global_position - f.global_position
	to.y = 0
	var dir := to.normalized()
	f.input.move = Vector2(dir.x, -dir.z) * 0.7
	if best_d < f.stats.bonk_reach + 0.8:
		f.rotation.y = atan2(-dir.x, -dir.z)
		f.input.bonk = true


func _use_abilities(f: Fuzzy, nearest: Fuzzy, dist: float, delta: float) -> void:
	var ab: BossAbilities = main.boss_abilities
	if dist < Game.rules.stomp_radius * 0.8 and ab.ready_in(BossAbilities.Ability.ROYAL_STOMP) <= 0.0:
		ab.request(BossAbilities.Ability.ROYAL_STOMP)
	elif dist > 4.0 and dist < Game.rules.crown_toss_range and ab.ready_in(BossAbilities.Ability.CROWN_TOSS) <= 0.0:
		var to := nearest.global_position - f.global_position
		f.rotation.y = atan2(-to.x, -to.z)
		ab.request(BossAbilities.Ability.CROWN_TOSS)
	elif ab.ready_in(BossAbilities.Ability.DECREE) <= 0.0:
		ab.request(BossAbilities.Ability.DECREE)
	_egg_t -= delta
	if _egg_t <= 0.0:
		_egg_t = 6.0
		for id in main.boss_eggs.ids():
			if main.boss_eggs.supply.get(id, 0) > 0:
				main.boss_eggs.request_drop(id, f.global_position + f.forward() * Game.rules.throne_egg_throw + Vector3.UP * 0.2)
				break
	var lvl := main.level as DungeonLevel
	for t in lvl.arena_traps:
		if t.is_ready() and t.global_position.distance_to(nearest.global_position) < 1.5:
			t.request_fire()
			break
