extends MatchState
## The Crowning (GDD §4): everyone stands in the Start room, the crown roulette spins
## and lands on the new Boss, the banner drops, and the Boss flies off.


func enter(d: Dictionary) -> void:
	game.session_started.emit(game.level, game.session_seed)
	game.crowning_started.emit(game.boss_id, d.get("roulette", []))


func host_update(_delta: float) -> void:
	if elapsed >= game.rules.crowning_time:
		game.transition(&"BOSS_PREP")


func time_left() -> float:
	return maxf(game.rules.crowning_time - elapsed, 0.0)
