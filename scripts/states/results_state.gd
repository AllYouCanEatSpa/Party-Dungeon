extends MatchState
## Results: who won and why, the awards, and Party Points. The host picks Rematch
## (a new match, next Boss in the rotation) or Lobby; after results_time it goes
## back to the lobby on its own.


func enter(d: Dictionary) -> void:
	game.last_result = d.duplicate()
	game.match_ended.emit(d)


func host_update(_delta: float) -> void:
	if elapsed >= game.rules.results_time:
		if LaunchArgs.has("autorematch"):
			game.start_match()
		else:
			game.end_session()


func time_left() -> float:
	return maxf(game.rules.results_time - elapsed, 0.0)
