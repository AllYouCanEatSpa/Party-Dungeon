extends TestCase
## Phase 4: Crowning, state machine, traps, Boss Sight, Gaze.


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_crown_rotate_passes_the_crown() -> void:
	var ids := [1, 5, 9]
	check_eq(CrownPicker.pick(MatchRules.CrownMode.ROTATE, ids, [1], {}, {}, _rng(1)), 5)
	check_eq(CrownPicker.pick(MatchRules.CrownMode.ROTATE, ids, [1, 5], {}, {}, _rng(1)), 9)
	check_eq(CrownPicker.pick(MatchRules.CrownMode.ROTATE, ids, [9], {}, {}, _rng(1)), 1)


func test_crown_random_never_repeats_last_boss() -> void:
	for s in 50:
		check(CrownPicker.pick(MatchRules.CrownMode.RANDOM, [1, 2, 3], [2], {}, {}, _rng(s)) != 2, "repeat boss")


func test_crown_volunteer_and_underdog() -> void:
	check_eq(CrownPicker.pick(MatchRules.CrownMode.VOLUNTEER, [1, 2, 3], [], {3: true}, {}, _rng(4)), 3)
	check_eq(CrownPicker.pick(MatchRules.CrownMode.UNDERDOG, [1, 2, 3], [], {}, {1: 5, 2: 1, 3: 9}, _rng(4)), 2)


func test_roulette_ends_on_boss() -> void:
	for s in 20:
		var seq := CrownPicker.roulette([1, 2, 3, 4], 3, 10, _rng(s))
		check_eq(seq[-1], 3, "ends on boss")
		check(seq.size() >= 11, "spins at least 10 steps")


func _fast_rules() -> MatchRules:
	var r: MatchRules = Tuning.match_rules.duplicate()
	r.crowning_time = 0.3
	r.boss_prep_time = 0.3
	return r


func test_state_machine_runs_crowning_to_run() -> void:
	var saved := Game.rules
	Game.rules = _fast_rules()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var seen: Array = []
	var cb := func(s, _d): seen.append(s)
	Game.state_entered.connect(cb)
	Game.start_match(5, 1)
	check_eq(Game.state, &"CROWNING")
	check_eq(Game.boss_id, 1)
	await physics_frames(60)
	check_eq(seen, [&"CROWNING", &"BOSS_PREP", &"RUN"], "states in order")
	check(main.level is DungeonLevel, "dungeon built")
	check(not main.players.has_node("1"), "the Boss's Fuzzy flew off")
	check(main.overseer.current, "Boss uses the Overseer camera")
	Game.state_entered.disconnect(cb)
	Game.end_session()
	await physics_frames(2)
	check_eq(Game.state, &"LOBBY")
	Game.rules = saved
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func test_only_boss_fires_traps_in_run() -> void:
	var saved_state := Game.state
	var saved_boss := Game.boss_id
	Game.state = &"RUN"
	Game.boss_id = 7
	check(Game.can_fire_traps(7))
	check(not Game.can_fire_traps(3))
	Game.state = &"BOSS_PREP"
	check(not Game.can_fire_traps(7), "no traps during prep")
	Game.state = saved_state
	Game.boss_id = saved_boss


func _trap(id: String) -> Trap:
	var t := Trap.create(Tuning.trap_def(id))
	root.add_child(t)
	return t


func test_spike_trap_cycle_and_damage() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("spike_floor")
	var f := TestHelpers.fuzzy(root, Vector3(0.3, 0.1, 0.2))
	await physics_frames(5)
	check(t.server_fire(), "fires when ready")
	check(not t.server_fire(), "can't fire again mid-cycle")
	check_eq(t.phase, Trap.Phase.TELEGRAPH)
	await physics_frames(int((t.def.telegraph_time + 0.1) * 60))
	check_eq(t.phase, Trap.Phase.ACTIVE)
	await physics_frames(3)
	check_eq(f.hearts, f.stats.hearts - 1, "spikes cost a heart")
	check(f.velocity.y > 1.0 or f.global_position.y > 0.2, "popped up")
	await physics_frames(int(t.def.active_time * 60) + 2)
	check_eq(t.phase, Trap.Phase.COOLDOWN)
	check(t.readiness() < 0.2)
	await physics_frames(int(t.def.cooldown * 60) + 2)
	check(t.is_ready(), "ready again after cooldown")


func test_spike_trap_misses_fuzzy_off_the_plate() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("spike_floor")
	var f := TestHelpers.fuzzy(root, Vector3(3.0, 0.1, 0))
	await physics_frames(5)
	t.server_fire()
	await physics_frames(int((t.def.telegraph_time + t.def.active_time) * 60) + 5)
	check_eq(f.hearts, f.stats.hearts)


func test_log_trap_swings_through() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("swinging_log")
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	await physics_frames(5)
	await physics_frames(60)
	check_eq(f.hearts, f.stats.hearts, "a hanging log doesn't hurt")
	t.server_fire()
	await physics_frames(int((t.def.telegraph_time + t.def.active_time) * 60))
	check(f.hearts < f.stats.hearts, "the swing hits")


func test_trapdoor_drops_and_returns() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("trapdoor")
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	await physics_frames(5)
	t.server_fire()
	await physics_frames(int((t.def.telegraph_time + 0.2) * 60))
	check_eq(f.hearts, f.stats.hearts - 1, "fall costs a heart")


func test_boss_sight_rules() -> void:
	var heroes := [
		{"peer": 2, "pos": Vector3(1, 0, 1), "sprinting": false},
		{"peer": 3, "pos": Vector3(20, 0, 0), "sprinting": false},
		{"peer": 4, "pos": Vector3(40, 0, 0), "sprinting": true},
		{"peer": 5, "pos": Vector3(60, 0, 0), "sprinting": false},
	]
	var eyes := [{"pos": Vector3.ZERO, "radius": 4.0}]
	var seen := BossSight.compute_visible(heroes, eyes, {5: 10.0}, 5.0)
	check(seen.has(2), "near a ready trap")
	check(not seen.has(3), "sneaking far away")
	check(seen.has(4), "sprinting is loud")
	check(seen.has(5), "recent noise")
	seen = BossSight.compute_visible(heroes, eyes, {5: 10.0}, 11.0)
	check(not seen.has(5), "noise fades")


func test_level_spawns_traps_and_gaze_finds_room() -> void:
	var level := DungeonLevel.new()
	level.seed = 21
	root.add_child(level)
	await physics_frames(2)
	check_eq(level.traps.size() - level.arena_traps.size(), level.layout.traps.size(), "every assigned trap spawned")
	check_eq(level.arena_traps.size(), 7, "Throne Room arena traps on 7 of 8 sockets")
	var g := Gaze.new()
	g.level = level
	root.add_child(g)
	g.gaze_pos = level.throne_position()
	check_eq(g.gaze_room_index(), level.layout.throne_index())
	level.set_start_barriers(true)
	await physics_frames(1)
	var blocked := 0
	for c in level.get_children():
		if String(c.name).begins_with("StartBarrier"):
			blocked += 1
	check(blocked >= 1, "start exits barred during prep")
