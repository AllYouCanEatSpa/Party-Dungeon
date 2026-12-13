extends MatchState
## The Throne Room: the Boss leaves the Overseer view and fights in person as a big
## crowned Fuzzy. Heroes win by bonking the Boss down to 0 hearts; the Boss wins if
## every Hero is down or a ghost, or if the Doom Clock runs out.
## Phase 7 adds the Boss abilities, arena traps and the Tantrum.

var _spawned := false
var _wipe_t := 0.0


func enter(_d: Dictionary) -> void:
	game.throne_started.emit()


func update(delta: float) -> void:
	game.doom_left = maxf(game.doom_left - delta, 0.0)


func host_update(delta: float) -> void:
	var main := GameMain.find(game.get_tree())
	if main == null:
		return
	if not _spawned:
		_spawned = true
		main.spawn_boss_form()
		return
	if game.doom_left <= 0.0:
		game.end_match("boss", "doom")
		return
	var boss := RunRules.boss_form(main)
	if boss and boss.hearts <= 0:
		game.end_match("heroes", "boss_bonked")
		return
	if boss == null and elapsed > 2.0:
		game.end_match("heroes", "boss_left")
		return
	if RunRules.wiped(RunRules.heroes(main)):
		_wipe_t += delta
		if _wipe_t >= 0.75:
			game.end_match("boss", "wipe")
	else:
		_wipe_t = 0.0


func time_left() -> float:
	return game.doom_left
