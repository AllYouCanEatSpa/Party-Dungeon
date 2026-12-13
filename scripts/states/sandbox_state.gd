extends MatchState
## Free play in the playground or a generated dungeon. No Boss, no clock.


func enter(d: Dictionary) -> void:
	game.boss_id = 0
	game.session_started.emit(game.level, game.session_seed)
