extends MatchState
## The Run: Heroes push through the dungeon while the Boss springs traps.
## The Doom Clock and win/loss checks arrive in Phase 6.


func enter(_d: Dictionary) -> void:
	game.run_started.emit()
