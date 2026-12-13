extends MatchState
## Boss Prep: the Boss takes over the Overseer view while the Heroes wait in the
## Start room behind barriers.


func enter(_d: Dictionary) -> void:
	game.boss_took_over.emit(game.boss_id)


func host_update(_delta: float) -> void:
	if elapsed >= game.rules.boss_prep_time:
		game.transition(&"RUN")


func time_left() -> float:
	return maxf(game.rules.boss_prep_time - elapsed, 0.0)
