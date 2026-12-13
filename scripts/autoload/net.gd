extends Node
## Peers, connections and the player registry (plan §2.3).
## ENet for LAN / direct IP; Steam lobbies and relay through SteamBackend (GodotSteam).

signal connection_succeeded
signal connection_failed(reason: String)
signal server_closed(reason: String)
signal players_changed

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 6
const FUR_COLORS: Array[Color] = [
	Color(0.95, 0.55, 0.75), Color(0.45, 0.75, 1.0), Color(1.0, 0.8, 0.3),
	Color(0.55, 0.9, 0.5), Color(0.75, 0.55, 1.0), Color(1.0, 0.55, 0.35),
	Color(0.4, 0.9, 0.85), Color(0.95, 0.95, 0.95),
]

## peer_id -> { name: String, color: Color, ready: bool }
var players: Dictionary = {}
var steam: SteamBackend
var local_info := {"name": "Fuzzy", "color": FUR_COLORS[0], "ready": false, "pattern": 0, "eyes": 0, "hat": 0}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	steam = SteamBackend.new()
	steam.name = "Steam"
	add_child(steam)
	# Offline play: we are peer 1 with a registry of one.
	players = {1: local_info.duplicate()}


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.multiplayer_peer != null


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


func host(port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: local_info.duplicate()}
	players_changed.emit()
	Events.player_registered.emit(1)
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players.clear()
	return OK


## Use an already-created peer (the Steam backend). Host or client.
func use_peer(peer: MultiplayerPeer, as_host: bool) -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = peer
	if as_host:
		players = {1: local_info.duplicate()}
		players_changed.emit()
		Events.player_registered.emit(1)
	else:
		players.clear()


func leave() -> void:
	if steam:
		steam.leave_lobby()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {1: local_info.duplicate()}
	players_changed.emit()


func player_name(peer_id: int) -> String:
	return players.get(peer_id, {}).get("name", "Fuzzy %d" % peer_id)


func player_color(peer_id: int) -> Color:
	return players.get(peer_id, {}).get("color", Color.WHITE)


func player_cosmetics(peer_id: int) -> Dictionary:
	return Cosmetics.sanitize(players.get(peer_id, {}))


func set_local_cosmetics(c: Dictionary) -> void:
	var s := Cosmetics.sanitize(c)
	for k in s:
		local_info[k] = s[k]
	_push_local_info()


func all_ready() -> bool:
	for id in players:
		if id != 1 and not players[id].get("ready", false):
			return false
	return true


func set_local_name(n: String) -> void:
	local_info.name = n.strip_edges().left(16) if n.strip_edges() != "" else "Fuzzy"
	_push_local_info()


func set_local_color(c: Color) -> void:
	local_info.color = c
	_push_local_info()


func set_ready(r: bool) -> void:
	local_info.ready = r
	_push_local_info()


func _push_local_info() -> void:
	if is_host():
		players[1] = local_info.duplicate()
		_broadcast_players()
	elif is_online():
		_srv_register.rpc_id(1, local_info)


## Call `method` on `obj` at peer `peer_id`, locally if that's us.
func send(peer_id: int, obj: Node, method: StringName, args: Array = []) -> void:
	if peer_id == my_id():
		obj.callv(method, args)
	elif is_online():
		obj.callv("rpc_id", [peer_id, method] + args)


# --- registry sync ----------------------------------------------------------------

func _on_peer_connected(_id: int) -> void:
	pass  # wait for the peer to register itself


func _on_peer_disconnected(id: int) -> void:
	if players.erase(id):
		players_changed.emit()
		Events.player_unregistered.emit(id)
		if is_host():
			_broadcast_players()


func _on_connected_to_server() -> void:
	_srv_register.rpc_id(1, local_info)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit("Could not reach the host.")


func _on_server_disconnected() -> void:
	leave()
	server_closed.emit("The host left the game.")


@rpc("any_peer", "reliable")
func _srv_register(info: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) and players.size() >= MAX_PLAYERS:
		return
	var is_new := not players.has(id)
	players[id] = {
		"name": str(info.get("name", "Fuzzy")).left(16),
		"color": info.get("color", Color.WHITE) if info.get("color") is Color else Color.WHITE,
		"ready": bool(info.get("ready", false)),
	}
	players[id].merge(Cosmetics.sanitize(info))
	_broadcast_players()
	if is_new:
		Events.player_registered.emit(id)


func _broadcast_players() -> void:
	players_changed.emit()
	if is_online():
		_cl_players.rpc(players)


@rpc("authority", "reliable")
func _cl_players(all_players: Dictionary) -> void:
	var before := players.keys()
	players = all_players
	players_changed.emit()
	for id in players:
		if not before.has(id):
			Events.player_registered.emit(id)
