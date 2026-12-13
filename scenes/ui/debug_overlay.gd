class_name DebugOverlay
extends Label
## F3: seed, layout hash, match state, ping, and who owns what (plan §2.9).

var main: Node
var _t := 0.0


func _ready() -> void:
	visible = OS.is_debug_build() and LaunchArgs.has("debug")
	position = Vector2(12, 120)
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 4)
	Game.layout_desync.connect(func(p, s, a, b): modulate = Color(1, 0.4, 0.4))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible


func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var lines: PackedStringArray = []
	lines.append("peer %d %s  state %s  level %s" % [Net.my_id(), "HOST" if Net.is_host() else "client", Game.state, Game.level])
	lines.append("seed %d  generator v%d  layout %d" % [Game.session_seed, DungeonGenerator.VERSION, Game.layout_hash])
	if Net.is_host() and Game.level == "dungeon":
		lines.append("layouts verified: %s %s" % [Game.layouts_verified(), str(Game.peer_layout_hashes)])
	lines.append("ping %s" % _ping())
	if main and main.get("level") is DungeonLevel:
		var lvl: DungeonLevel = main.level
		lines.append("rooms %d  main path %d  traps %d  chests %d" % [lvl.layout.rooms.size(), lvl.layout.main_path.size(), lvl.layout.traps.size(), lvl.layout.chests.size()])
	if main:
		for f in main.players.get_children():
			var fz := f as Fuzzy
			var room := ""
			if main.get("level") is DungeonLevel:
				var r: DungeonRoom = main.level.room_at(fz.global_position)
				room = r.name if r else "-"
			lines.append("  %s owner=%d %s hearts=%d %s" % [fz.display_name, fz.owner_peer, Fuzzy.State.keys()[fz.state], fz.hearts, room])
	text = "\n".join(lines)


func _ping() -> String:
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer and not Net.is_host():
		var p := (peer as ENetMultiplayerPeer).get_peer(1)
		if p:
			return "%d ms" % int(p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	return "-"
