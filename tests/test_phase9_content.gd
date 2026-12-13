extends TestCase
## Phase 9: new traps, Spitter and Golden eggs, new gizmos, Boss perks, puzzles, room
## variants, themes and the match log analyzer.

var main: GameMain


func _sandbox(seed: int = 12) -> Fuzzy:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("dungeon", seed)
	await physics_frames(10)
	var f: Fuzzy = main.players.get_node("1")
	f.get_node("PlayerInput").queue_free()
	var start: DungeonRoom = (main.level as DungeonLevel).start_room()
	f.debug_command("teleport", [start.global_position + Vector3(0, 0.3, 3.0), 0.0])
	await physics_frames(5)
	f.rotation.y = 0.0
	return f


func _teardown() -> void:
	Game.boss_id = 0
	Game.boss_perk = ""
	Game.end_session()
	await physics_frames(2)
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _trap(id: String) -> Trap:
	var t := Trap.create(Tuning.trap_def(id))
	root.add_child(t)
	return t


func _coins_on_floor() -> int:
	var total := 0
	for p in main.pickups.get_children():
		if p is Pickup and (p as Pickup).kind == "coin" and not p.is_queued_for_deletion():
			total += (p as Pickup).value
	return total


# --- traps ---------------------------------------------------------------------------

func test_arrow_wall_hits_the_lane_only() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("arrow_wall")
	check(t is ArrowWallTrap)
	var in_lane := TestHelpers.fuzzy(root, Vector3(0, 0.1, -6))
	var off_lane := TestHelpers.fuzzy(root, Vector3(3, 0.1, -6))
	await physics_frames(5)
	check(t.server_fire())
	await physics_frames(int((t.def.telegraph_time + t.def.active_time) * 60) + 5)
	check_eq(in_lane.hearts, in_lane.stats.hearts - 1, "arrows hit the lane")
	check_eq(off_lane.hearts, off_lane.stats.hearts, "arrows miss outside the lane")


func test_slime_spill_slows() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("slime_spill")
	var f := TestHelpers.fuzzy(root, Vector3(1.0, 0.1, 0))
	await physics_frames(5)
	t.server_fire()
	await physics_frames(int(t.def.telegraph_time * 60) + 20)
	check(f.is_slowed(), "slime slows")
	check_eq(f.hearts, f.stats.hearts, "slime doesn't hurt")


func test_bounce_pad_launches() -> void:
	TestHelpers.floor_box(root)
	var t := _trap("bounce_pad")
	var f := TestHelpers.fuzzy(root, Vector3(0.2, 0.1, 0.2))
	await physics_frames(10)
	var y0 := f.global_position.y
	t.server_fire()
	var top := y0
	for i in int((t.def.telegraph_time + t.def.active_time) * 60) + 40:
		await physics_frames(1)
		top = maxf(top, f.global_position.y)
	check(top > y0 + 1.5, "bounced up (%.2f -> %.2f)" % [y0, top])


func test_cage_closes_and_breaks_after_four_bonks() -> void:
	TestHelpers.floor_box(root)
	var cage := _trap("cage_drop") as CageDropTrap
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	await physics_frames(5)
	cage.server_fire()
	await physics_frames(int(cage.def.telegraph_time * 60) + 10)
	check(cage.is_closed(), "cage dropped")
	check_eq(f.hearts, f.stats.hearts, "a cage traps, it doesn't hurt")
	for i in CageDropTrap.BREAK_HITS - 1:
		cage.cage_bonked(1)
	await physics_frames(3)
	check(cage.is_closed(), "still closed after 3 bonks")
	cage.cage_bonked(1)
	await physics_frames(3)
	check(not cage.is_closed(), "4th bonk breaks it open")


# --- monsters and eggs ---------------------------------------------------------------

func test_spitter_spit_hurts_and_brolly_blocks() -> void:
	var f := await _sandbox()
	main.spawn_monster("spitter", f.global_position + Vector3(0, 0.3, -5), false)
	await physics_frames(2)
	var ms: Array = main.monsters.get_children().filter(func(n): return n is Monster)
	var m: Monster = ms[ms.size() - 1]
	m.set_physics_process(false)
	check(m.def.ranged, "spitters are ranged")
	m.target = f
	m._spit()
	await physics_frames(90)
	check_eq(f.hearts, f.stats.hearts - 1, "spit hits")
	f._invuln = 0.0
	f.debug_command("teleport", [m.global_position + Vector3(0, 0, 5), 0.0])
	await physics_frames(3)
	f.rotation.y = 0.0  # facing the spitter
	f.brolly_t = 5.0
	var before := f.hearts
	m._spit()
	await physics_frames(90)
	check_eq(f.hearts, before, "the Brolly blocks spit from the front")
	await _teardown()


func test_golden_egg_smashes_into_coins() -> void:
	var f := await _sandbox()
	main.spawn_egg("golden_egg", f.global_position + Vector3(0, 0.4, -2))
	await physics_frames(3)
	var egg: Egg = main.eggs.get_child(main.eggs.get_child_count() - 1)
	var before := _coins_on_floor()
	egg.smash()
	await physics_frames(3)
	check(_coins_on_floor() - before >= Tuning.egg_def("golden_egg").smash_coins, "golden egg pays out")
	await _teardown()


# --- gizmos --------------------------------------------------------------------------

func test_pogo_brolly_hush_and_smoke() -> void:
	var f := await _sandbox()
	f.equip_gizmo("pogo")
	f._srv_use_gizmo()
	await physics_frames(2)
	check(f.pogo_t > 0.0, "pogo active")
	f.equip_gizmo("brolly")
	f._srv_use_gizmo()
	await physics_frames(2)
	check(f.brolly_t > 0.0, "brolly open")
	check(f.brolly_blocks(-f.forward()), "blocks shots from the front")
	check(not f.brolly_blocks(f.forward()), "not from behind")
	var heard := [0]
	var on_noise := func(_n: Node, _l: float) -> void: heard[0] += 1
	Events.fuzzy_noise.connect(on_noise)
	f._srv_noise(1.0)
	check_eq(heard[0], 1, "noise is heard normally")
	f.equip_gizmo("hush_hat")
	f._srv_use_gizmo()
	f._srv_noise(1.0)
	check_eq(heard[0], 1, "Hush Hat silences")
	Events.fuzzy_noise.disconnect(on_noise)
	f.equip_gizmo("smoke_puff")
	f._srv_use_gizmo()
	await physics_frames(2)
	check(main.boss_sight.in_smoke(f.global_position), "standing in smoke")
	check(not main.boss_sight.in_smoke(f.global_position + Vector3(20, 0, 0)), "smoke is local")
	for id in ["pogo", "brolly", "hush_hat", "smoke_puff", "cork", "lantern"]:
		check(Tuning.gizmo_def(id).hint() != "", "%s has a HUD hint" % id)
	await _teardown()


func test_gizmo_rack_order_is_seeded_and_distinct() -> void:
	var ids := ["a", "b", "c", "d", "e", "f"]
	var a := GameMain.rack_order(ids, 5)
	check_eq(a, GameMain.rack_order(ids, 5), "same seed, same rack")
	var differs := false
	for s in 10:
		if GameMain.rack_order(ids, s) != a:
			differs = true
	check(differs, "different seeds shuffle differently")
	var seen := {}
	for id in a.slice(0, 4):
		seen[id] = true
	check_eq(seen.size(), 4, "four heroes get four different gizmos")


# --- Boss perks ----------------------------------------------------------------------

func test_boss_perks() -> void:
	var o := BossPerks.offer(77)
	check_eq(o.size(), 3)
	check_eq(o, BossPerks.offer(77), "offer is the same on every machine")
	check_eq(BossPerks.trap_cooldown_mult("quick_traps"), 0.75)
	check_eq(BossPerks.extra_boss_hearts("thick_skull"), 3)
	check_eq(BossPerks.extra_doom("long_night"), 90.0)
	check_eq(BossPerks.extra_eggs("golden_touch"), {"golden_egg": 1})
	var _f := await _sandbox(77)
	Game.boss_id = 1
	Game.state = &"RUN"
	check_eq(Game.server_pick_perk(1, 0), "", "only during Boss Prep")
	Game.state = &"BOSS_PREP"
	check_eq(Game.server_pick_perk(2, 0), "", "only the Boss picks")
	var picked := Game.server_pick_perk(1, 1)
	check_eq(picked, str(BossPerks.offer(Game.session_seed)[1]))
	check_eq(Game.boss_perk, picked)
	check_eq(Game.server_pick_perk(1, 0), "", "one pick per match")
	Game.boss_perk = ""
	Game.ensure_perk()
	check(BossPerks.offer(Game.session_seed).has(Game.boss_perk), "no pick = a random perk from the offer")
	Game.boss_perk = ""
	var biters: int = main.boss_eggs.supply.get("biter_egg", 0)
	Game._apply_perk("egg_hoarder")
	check_eq(main.boss_eggs.supply.get("biter_egg", 0), biters + 2, "egg hoarder adds biters")
	await _teardown()


# --- puzzles -------------------------------------------------------------------------

func _puzzle(kind: Puzzle.Kind) -> Puzzle:
	TestHelpers.floor_box(root)
	var room := DungeonRoom.new()
	room.size = Vector3(12, 4, 12)
	room.index = 3
	root.add_child(room)
	var p := Puzzle.new()
	p.room = room
	p.kind = kind
	p.heroes = 2
	root.add_child(p)
	return p


func test_lever_puzzle() -> void:
	var p := _puzzle(Puzzle.Kind.LEVERS)
	await physics_frames(2)
	check(p.vault.locked, "vault starts locked")
	p.pull(0)
	await physics_frames(2)
	check(not p.solved, "one lever isn't enough")
	p.pull(1)
	await physics_frames(2)
	check(p.solved, "both levers together")
	check(not p.vault.locked, "vault unlocked")


func test_plate_puzzle() -> void:
	var p := _puzzle(Puzzle.Kind.PLATES)
	await physics_frames(2)
	var fs: Array[Fuzzy] = []
	for pl in p.plates:
		fs.append(TestHelpers.fuzzy(root, (pl as Node3D).global_position + Vector3(0, 0.1, 0)))
	await physics_frames(10)
	check(p.solved, "a Hero on every plate")
	check(not p.vault.locked)


func test_scale_puzzle_needs_balance() -> void:
	var p := _puzzle(Puzzle.Kind.SCALE)
	await physics_frames(2)
	var a := TestHelpers.fuzzy(root, (p.plates[0] as Node3D).global_position + Vector3(0, 0.1, 0))
	await physics_frames(int(Puzzle.SCALE_HOLD * 60) + 10)
	check(not p.solved, "lopsided scale")
	var _b := TestHelpers.fuzzy(root, (p.plates[1] as Node3D).global_position + Vector3(0, 0.1, 0))
	await physics_frames(int(Puzzle.SCALE_HOLD * 60) + 10)
	check(p.solved, "balanced long enough")
	check(a != null)


func test_ledge_puzzle_vault_is_open_but_high() -> void:
	var p := _puzzle(Puzzle.Kind.LEDGE)
	await physics_frames(2)
	check(not p.vault.locked)
	check(p.vault.position.y >= Puzzle.LEDGE_HEIGHT - 0.01, "vault sits up on the ledge")


# --- rooms, themes, logs -------------------------------------------------------------

func test_room_variants_and_reachability() -> void:
	check(Tuning.room_defs.size() >= 22, "room variants loaded")
	var themes := {}
	for s in 15:
		var level := DungeonLevel.new()
		level.seed = 300 + s
		level.heroes = 2 + s % 3
		root.add_child(level)
		await physics_frames(2)
		themes[level.theme.id] = true
		var map := level.nav_region.get_navigation_map()
		await TestHelpers.wait_nav_ready(self, map, level.start_room().global_position)
		var from := NavigationServer3D.map_get_closest_point(map, level.start_room().global_position)
		var to := NavigationServer3D.map_get_closest_point(map, level.throne_room().global_position)
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		check(path.size() > 1 and path[path.size() - 1].distance_to(to) < 1.0, "seed %d: throne reachable" % level.seed)
		level.queue_free()
		await physics_frames(1)
	check(themes.size() >= 2, "more than one theme shows up")


func test_log_analyzer() -> void:
	var logs: Array = []
	for i in 6:
		logs.append({"heroes": 2, "winner": "boss", "reason": "doom", "duration": 400.0, "perk": "long_night"})
	for i in 6:
		logs.append({"heroes": 3, "winner": "heroes" if i % 2 == 0 else "boss", "reason": "wipe", "duration": 300.0})
	logs.append({"heroes": 4, "winner": "heroes", "reason": "boss_bonked", "duration": 280.0})
	var r := LogAnalyzer.analyze(logs)
	check_eq(r.by_heroes[2].win_rate, 0.0)
	check_eq(r.by_heroes[3].win_rate, 0.5)
	var text := "\n".join(r.suggestions)
	check("doom_seconds" in text, "2 heroes keep losing to the clock: more time")
	check("balanced" in text, "3 heroes at 50%")
	check("need 5" in text, "too few 4 hero matches")
	check("long_night" in text, "overpowered perk flagged")
	check(LogAnalyzer.report(r).begins_with("Party Dungeon"))
