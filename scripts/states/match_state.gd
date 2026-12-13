class_name MatchState
extends RefCounted
## One state of the match state machine (plan §2.1). Each state lives in its own
## script so adding a phase later doesn't touch the others.
## enter/exit/update run on every peer; host_update runs on the host only and is
## where timed transitions happen.

var game: Node  ## the Game autoload
var data: Dictionary = {}
var elapsed := 0.0


func enter(_data: Dictionary) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func host_update(_delta: float) -> void:
	pass


## Seconds left if this state is timed, or -1.
func time_left() -> float:
	return -1.0
