extends TestCase
## Phase 2: networking pieces that can be tested in one process.
## The real multi-process test is tools/net_smoke.sh.


func test_launch_args_parse() -> void:
	var a := LaunchArgs.parse(PackedStringArray(["--host", "--seed=1234", "--join=10.0.0.2", "--name=Bo", "stray"]))
	check(a.has("host"))
	check_eq(a.get("seed"), "1234")
	check_eq(a.get("join"), "10.0.0.2")
	check_eq(a.get("name"), "Bo")
	check(not a.has("stray"))


func test_offline_registry_has_local_player() -> void:
	check(Net.players.has(1), "offline registry should hold peer 1")
	check(Net.is_host(), "offline we are the host")
	check(not Net.is_online())


func test_host_and_leave() -> void:
	var err := Net.host(30000 + randi() % 20000)
	check_eq(err, OK, "host")
	check(Net.is_online())
	Net.leave()
	check(not Net.is_online(), "back offline")
	check(Net.players.has(1))


func test_solo_session_spawns_player_and_props() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("playground", 1)
	await physics_frames(5)
	check(main.players.has_node("1"), "local Fuzzy spawned as node '1'")
	check_eq(main.props.get_child_count(), 6, "crates spawned")
	var f: Fuzzy = main.players.get_node("1")
	check(f.has_node("PlayerInput"), "local controls attached")
	check(f.has_node("MoveSync") and f.has_node("StatusSync"), "synchronizers present")
	check_eq(f.get_node("StatusSync").get_multiplayer_authority(), 1, "hearts owned by host")
	Game.end_session()
	await physics_frames(2)
	check_eq(main.players.get_child_count(), 0, "players cleared on session end")
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func test_knockback_applies_locally_for_own_fuzzy() -> void:
	TestHelpers.floor_box(root)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	await physics_frames(5)
	f.apply_knockback(Vector3(3, 2, 0))
	check(f.velocity.x > 2.5, "impulse applied")
