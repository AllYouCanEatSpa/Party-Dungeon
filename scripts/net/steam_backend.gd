class_name SteamBackend
extends Node
## Steam lobbies, friend invites, join-from-friends-list and relay networking
## (no port forwarding) through GodotSteam (plan Phase 8). Child of the Net autoload.
##
## The GodotSteam GDExtension is NOT committed: it needs Steamworks and an App ID.
## Install it into addons/ (see docs/STEAM.md). Every Steam call here is made
## dynamically, so the project runs and tests without it; `available()` is false
## and the lobby hides the Steam buttons.

signal lobby_ready(lobby_id: int)
signal lobby_failed(reason: String)

const LOBBY_FRIENDS_ONLY := 1
const VIRTUAL_PORT := 0
## Spacewar (480) is Valve's public test App ID; set steam/app_id for the real one.
const DEV_APP_ID := 480

var steam: Object = null
var lobby_id := 0
var initialized := false


func _ready() -> void:
	if not Engine.has_singleton("Steam") or LaunchArgs.has("nosteam"):
		return
	steam = Engine.get_singleton("Steam")
	var app_id: int = ProjectSettings.get_setting("steam/app_id", DEV_APP_ID)
	var res: Variant = steam.call("steamInitEx", true, app_id)
	initialized = res is Dictionary and int(res.get("status", 1)) == 0
	if not initialized:
		push_warning("Steam: init failed (%s); playing over ENet only." % str(res))
		return
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	steam.connect("join_requested", _on_join_requested)
	# launched from a friend's invite: +connect_lobby <id>
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	if i >= 0 and i + 1 < args.size():
		join_lobby(int(args[i + 1]))


func available() -> bool:
	return initialized and ClassDB.class_exists("SteamMultiplayerPeer")


func _process(_delta: float) -> void:
	if initialized:
		steam.call("run_callbacks")


func my_name() -> String:
	return str(steam.call("getPersonaName")) if initialized else ""


## Host a friends-only lobby; the multiplayer peer is created once Steam answers.
func host_lobby() -> void:
	if not available():
		lobby_failed.emit("Steam isn't running.")
		return
	steam.call("createLobby", LOBBY_FRIENDS_ONLY, Net.MAX_PLAYERS)


func _on_lobby_created(result: int, id: int) -> void:
	if result != 1:
		lobby_failed.emit("Steam couldn't create a lobby (%d)." % result)
		return
	lobby_id = id
	steam.call("setLobbyData", id, "game", "party_dungeon")
	steam.call("setLobbyJoinable", id, true)
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("create_host", VIRTUAL_PORT)
	if err != OK:
		lobby_failed.emit("Steam host failed (%s)." % error_string(err))
		return
	Net.use_peer(peer, true)
	lobby_ready.emit(id)


## Opens the Steam overlay's invite dialog for the current lobby.
func invite_friends() -> void:
	if initialized and lobby_id != 0:
		steam.call("activateGameOverlayInviteDialog", lobby_id)


func join_lobby(id: int) -> void:
	if available():
		steam.call("joinLobby", id)


## Friend list → "Join game", or accepting an invite while already running.
func _on_join_requested(id: int, _friend_id: int) -> void:
	join_lobby(id)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response != 1:
		lobby_failed.emit("Couldn't join that lobby (%d)." % response)
		return
	lobby_id = id
	var owner_id: int = steam.call("getLobbyOwner", id)
	if owner_id == int(steam.call("getSteamID")):
		return  # our own lobby
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("create_client", owner_id, VIRTUAL_PORT)
	if err != OK:
		lobby_failed.emit("Steam join failed (%s)." % error_string(err))
		return
	Net.use_peer(peer, false)


func leave_lobby() -> void:
	if initialized and lobby_id != 0:
		steam.call("leaveLobby", lobby_id)
	lobby_id = 0
