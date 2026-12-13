class_name BossFormBot
extends Node
## The Boss in person (Throne Room) for --bot tests: walk at the nearest standing
## Hero and bonk them.

var main: Node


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
	var to := best.global_position - f.global_position
	to.y = 0
	var dir := to.normalized()
	f.input.move = Vector2(dir.x, -dir.z) * 0.7
	if best_d < f.stats.bonk_reach + 0.8:
		f.rotation.y = atan2(-dir.x, -dir.z)
		f.input.bonk = true
