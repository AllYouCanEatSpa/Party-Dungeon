class_name Pings
extends Node
## Pings (anyone, ghosts especially) and Lantern reveals, shown to every Hero.
## Lives at Main/World/Pings.

var _markers: Array = []  # [node, time_left]


static func _node(tree: SceneTree) -> Pings:
	var main := GameMain.find(tree)
	return main.get_node_or_null(^"World/Pings") as Pings if main else null


static func ping(tree: SceneTree, pos: Vector3, peer: int) -> void:
	var n := _node(tree)
	if n:
		NetUtil.broadcast(n, &"_cl_ping", [pos, peer])


## Host: light up every egg and monster within `radius` for `duration` seconds.
static func lantern(tree: SceneTree, pos: Vector3, radius: float, duration: float) -> void:
	var n := _node(tree)
	if n == null:
		Events.lantern.emit(pos, radius, duration)
		return
	var spots: Array = []
	for g in [&"eggs", Monster.GROUP]:
		for e in tree.get_nodes_in_group(g):
			if (e as Node3D).global_position.distance_to(pos) <= radius:
				spots.append((e as Node3D).global_position)
	NetUtil.broadcast(n, &"_cl_lantern", [pos, radius, duration, spots])


@rpc("any_peer", "call_local", "unreliable")
func _cl_ping(pos: Vector3, peer: int) -> void:
	Events.ping.emit(pos, peer)
	if Game.local_is_boss() and Game.state != &"THRONE":
		return  # pings are for Heroes
	_add_marker(pos, Net.player_color(peer), "!", Game.rules.ping_time)


@rpc("authority", "call_local", "reliable")
func _cl_lantern(pos: Vector3, radius: float, duration: float, spots: Array) -> void:
	Events.lantern.emit(pos, radius, duration)
	if Game.local_is_boss():
		return
	for sp in spots:
		_add_marker(sp, Color(1, 0.85, 0.4), "◆", duration)


func _add_marker(pos: Vector3, color: Color, text: String, time: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = 96
	l.outline_size = 16
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0015
	add_child(l)
	l.global_position = pos + Vector3.UP * 1.6
	_markers.append([l, time])


func _process(delta: float) -> void:
	for m in _markers.duplicate():
		m[1] -= delta
		(m[0] as Label3D).modulate.a = clampf(m[1], 0.0, 1.0)
		if m[1] <= 0.0:
			(m[0] as Node).queue_free()
			_markers.erase(m)
