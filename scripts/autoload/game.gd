extends Node
## Match state machine, roles, Crown rotation, Doom Clock, Party Points (plan §2.3).
## Phase 2: just LOBBY <-> SANDBOX sessions. The full state machine lands in Phase 4.

signal session_started(level: String, seed: int)
signal session_ended

var state: StringName = &"LOBBY"
var level := ""
var session_seed := 0


func _ready() -> void:
	Events.player_registered.connect(_on_player_registered)
	Net.server_closed.connect(func(_r): _end_locally())


func in_session() -> bool:
	return state != &"LOBBY"


## Host only.
func start_session(level_name: String = "playground", seed: int = -1) -> void:
	if not multiplayer.is_server():
		return
	if seed < 0:
		seed = LaunchArgs.get_int("seed", randi() % 1000000)
	if Net.is_online():
		_cl_begin.rpc(level_name, seed)
	else:
		_cl_begin(level_name, seed)


## Host only.
func end_session() -> void:
	if not multiplayer.is_server():
		return
	if Net.is_online():
		_cl_end.rpc()
	else:
		_cl_end()


@rpc("authority", "call_local", "reliable")
func _cl_begin(level_name: String, seed: int) -> void:
	level = level_name
	session_seed = seed
	var old := state
	state = &"SANDBOX"
	Events.match_state_changed.emit(old, state)
	session_started.emit(level_name, seed)


@rpc("authority", "call_local", "reliable")
func _cl_end() -> void:
	_end_locally()


func _end_locally() -> void:
	var old := state
	state = &"LOBBY"
	if old != state:
		Events.match_state_changed.emit(old, state)
		session_ended.emit()


func _on_player_registered(id: int) -> void:
	# Late joiner: bring them into the running session.
	if multiplayer.is_server() and in_session() and id != 1:
		_cl_begin.rpc_id(id, level, session_seed)
