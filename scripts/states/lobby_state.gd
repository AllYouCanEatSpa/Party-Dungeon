extends MatchState
## In the lobby: no dungeon, no Fuzzies.


func enter(_data: Dictionary) -> void:
	game.boss_id = 0
	game.session_ended.emit()
