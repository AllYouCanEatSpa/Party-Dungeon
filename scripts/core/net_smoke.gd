class_name NetSmoke
extends Node
## Automated multi-process network test, driven by the host. Every instance is
## launched with --scenario=<name>; see tools/net_smoke.sh.
##   throw: two Fuzzies are lined up, one grabs and throws the other, a third gets
##          bonked; then every client reports where it sees every Fuzzy and the host
##          checks they agree.

var main: Node
var _reports: Dictionary = {}
var _failures: PackedStringArray = []


func _ready() -> void:
	if multiplayer.is_server():
		_run_host.call_deferred()
	else:
		get_tree().create_timer(60.0).timeout.connect(func(): print("NETSMOKE client timeout"); get_tree().quit(2))


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _run_host() -> void:
	var want := LaunchArgs.get_int("autostart", 2)
	var deadline := Time.get_ticks_msec() + 30000
	while (Net.players.size() < want or not Net.all_ready()) and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	if Net.players.size() < want:
		_finish(["only %d of %d players joined" % [Net.players.size(), want]])
		return
	if LaunchArgs.get_str("scenario") == "dungeon":
		await _run_dungeon(want)
		return
	Game.start_session("playground", 1234)
	await _wait(2.0)
	var fz: Array = main.players.get_children()
	if fz.size() != want:
		_failures.append("host sees %d Fuzzies, expected %d" % [fz.size(), want])
	var ids := Net.players.keys()
	ids.sort()
	ids.reverse()  # prefer client-owned Fuzzies so RPCs really cross the network
	var a := main.players.get_node(str(ids[0])) as Fuzzy
	var b := main.players.get_node(str(ids[1])) as Fuzzy
	# --- grab & throw a teammate
	a.debug_command("teleport", [Vector3(0, 0.3, 10), 0.0])
	b.debug_command("teleport", [Vector3(0, 0.3, 9.1), 0.0])
	await _wait(1.0)
	for f in fz:
		print("NETSMOKE pre-grab %s at %s state %s" % [f.name, (f as Fuzzy).net_pos, Fuzzy.State.keys()[(f as Fuzzy).state]])
	a.debug_command("grab")
	await _wait(0.6)
	if b.state != Fuzzy.State.CARRIED:
		_failures.append("grab: B state is %s, expected CARRIED" % Fuzzy.State.keys()[b.state])
	var before := b.net_pos
	a.debug_command("throw")
	await _wait(1.5)
	var thrown := before.z - b.net_pos.z
	print("NETSMOKE throw distance %.2f m" % thrown)
	if thrown < 3.0:
		_failures.append("throw: B only moved %.2f m" % thrown)
	# --- bonk
	if ids.size() >= 3:
		var c := main.players.get_node(str(ids[2])) as Fuzzy
		a.debug_command("teleport", [Vector3(-10, 0.3, 12), 0.0])
		c.debug_command("teleport", [Vector3(-10, 0.3, 11.1), 0.0])
		await _wait(1.0)
		var c_before := c.net_pos
		a.debug_command("bonk")
		await _wait(0.8)
		var pushed := c_before.distance_to(c.net_pos)
		print("NETSMOKE bonk push %.2f m, hearts %d" % [pushed, c.hearts])
		if pushed < 0.5:
			_failures.append("bonk: C only moved %.2f m" % pushed)
		if c.hearts != c.stats.hearts:
			_failures.append("bonk cost hearts")
	# --- everyone agrees on positions
	await _wait(1.0)
	_cl_report_request.rpc()
	await _wait(1.0)
	for peer in Net.players:
		if peer == 1:
			continue
		if not _reports.has(peer):
			_failures.append("no report from peer %d" % peer)
			continue
		var seen: Dictionary = _reports[peer]
		if seen.size() != want:
			_failures.append("peer %d sees %d Fuzzies" % [peer, seen.size()])
		for id in seen:
			var f := main.players.get_node_or_null(str(id)) as Fuzzy
			if f and f.global_position.distance_to(seen[id]) > 0.75:
				print("NETSMOKE mismatch %s host=%s peer=%s state=%s" % [id, f.global_position, seen[id], Fuzzy.State.keys()[f.state]])
				_failures.append("peer %d sees %s off by %.2f m" % [peer, id, f.global_position.distance_to(seen[id])])
	_finish(_failures)


## Every peer builds the same dungeon from the seed and reports a matching hash;
## every Fuzzy spawns in the Start room.
func _run_dungeon(want: int) -> void:
	for seed in [77, 4242]:
		Game.start_session("dungeon", seed)
		var deadline := Time.get_ticks_msec() + 15000
		while Game.peer_layout_hashes.size() < want and Time.get_ticks_msec() < deadline:
			await _wait(0.2)
		print("NETSMOKE dungeon seed %d hashes %s" % [seed, str(Game.peer_layout_hashes)])
		if not Game.layouts_verified():
			_failures.append("seed %d: layout hashes differ or missing: %s" % [seed, str(Game.peer_layout_hashes)])
		await _wait(1.5)
		var lvl: DungeonLevel = main.level
		for f in main.players.get_children():
			if lvl.room_at((f as Node3D).global_position) != lvl.start_room():
				_failures.append("seed %d: %s not in the Start room" % [seed, f.name])
	_finish(_failures)


@rpc("authority", "reliable")
func _cl_report_request() -> void:
	var seen := {}
	for f in main.players.get_children():
		seen[f.name] = (f as Node3D).global_position
	print("NETSMOKE client %d sees %d Fuzzies" % [multiplayer.get_unique_id(), seen.size()])
	_srv_report.rpc_id(1, seen)


@rpc("any_peer", "reliable")
func _srv_report(seen: Dictionary) -> void:
	_reports[multiplayer.get_remote_sender_id()] = seen


@rpc("authority", "reliable")
func _cl_quit(code: int) -> void:
	get_tree().quit(code)


func _finish(failures: Array) -> void:
	if failures.is_empty():
		print("NETSMOKE PASS")
	else:
		print("NETSMOKE FAIL")
		for f in failures:
			print("  - ", f)
	if Net.is_online():
		_cl_quit.rpc(0)
	await _wait(0.5)
	get_tree().quit(0 if failures.is_empty() else 1)
