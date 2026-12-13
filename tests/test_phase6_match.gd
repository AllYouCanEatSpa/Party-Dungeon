extends TestCase
## Phase 6: the match loop. Downed → revive → bleed-out → ghost → Campfire,
## the Throne Gate, Gizmos, the Doom Clock, the Throne Room fight, Results, rematch.

var main: GameMain


func _sandbox(seed: int = 8) -> Fuzzy:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("dungeon", seed)
	await physics_frames(10)
	return main.players.get_node("1")


func _teardown() -> void:
	Game.boss_id = 0
	Game.end_session()
	await physics_frames(2)
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## A second Hero that this test moves by hand (another peer owns it, so it doesn't simulate).
func _puppet(peer: int, pos: Vector3) -> Fuzzy:
	var g: Fuzzy = TestHelpers.FUZZY_SCENE.instantiate()
	g.owner_peer = peer
	g.name = str(peer)
	g.position = pos
	main.players.add_child(g)
	g.net_pos = pos
	return g


func _put(g: Fuzzy, pos: Vector3) -> void:
	g.global_position = pos
	g.net_pos = pos


func _fast_rules() -> MatchRules:
	var r: MatchRules = Tuning.match_rules.duplicate()
	r.crowning_time = 0.3
	r.boss_prep_time = 0.3
	r.results_time = 30.0
	return r


func test_run_rules_wipe_and_throne() -> void:
	var f := await _sandbox(12)
	var lvl: DungeonLevel = main.level
	Game.boss_id = 99
	var heroes := RunRules.heroes(main)
	check_eq(heroes.size(), 1)
	check(not RunRules.wiped(heroes), "standing Hero is no wipe")
	check(not RunRules.someone_in_throne(heroes, lvl))
	f.debug_command("teleport", [lvl.throne_room().global_position + Vector3(0, 0.5, 0), 0.0])
	await physics_frames(3)
	check(RunRules.someone_in_throne(heroes, lvl), "Hero in the throne room")
	f.state = Fuzzy.State.DOWNED
	check(RunRules.wiped(heroes), "all down is a wipe")
	check(not RunRules.someone_in_throne(heroes, lvl), "a downed Hero doesn't count")
	f.state = Fuzzy.State.GHOST
	check(RunRules.wiped(heroes), "ghosts count as down")
	check(not RunRules.wiped([] as Array[Fuzzy]), "no Heroes is no wipe")
	f.state = Fuzzy.State.NORMAL
	await _teardown()


func test_revive_bleed_out_ghost_and_campfire() -> void:
	var f := await _sandbox(12)
	var lvl: DungeonLevel = main.level
	f.stats = f.stats.duplicate()
	f.stats.bleed_out_time = 1.0
	f.stats.revive_time = 0.4
	Game.boss_id = 99
	Game.state = &"RUN"
	var helper := _puppet(2, f.global_position + Vector3(8, 0, 0))
	# Downed, then a teammate holding Grab next to them brings them back
	f.take_damage(99)
	await physics_frames(2)
	check_eq(f.state, Fuzzy.State.DOWNED, "0 hearts goes down")
	_put(helper, f.global_position + Vector3(1.0, 0, 0))
	helper.wants_revive = true
	await physics_frames(40)
	check_eq(f.state, Fuzzy.State.NORMAL, "revived by a teammate")
	check_eq(f.hearts, Game.rules.revive_hearts)
	# Downed with nobody around: bleeds out into a ghost
	helper.wants_revive = false
	_put(helper, f.global_position + Vector3(10, 0, 0))
	f._invuln = 0.0
	f.take_damage(99)
	await physics_frames(80)
	check_eq(f.state, Fuzzy.State.GHOST, "bled out")
	check_eq(f.collision_layer, 0, "ghosts don't block anyone")
	# A living Hero reaches the Campfire: the ghost comes back there
	var fire := lvl.campfire_room()
	check(fire != null, "dungeon has a campfire")
	_put(helper, fire.global_position + Vector3(0, 0.5, 0))
	await physics_frames(4)
	check_eq(f.state, Fuzzy.State.NORMAL, "Campfire revives the ghost")
	check_eq(f.hearts, Game.rules.campfire_hearts)
	await physics_frames(4)
	check(lvl.room_at(f.global_position) == fire, "ghost respawns at the Campfire")
	check_eq(f.collision_layer, 1)
	Game.state = &"SANDBOX"
	await _teardown()


func test_throne_gate_needs_heroes_together() -> void:
	var f := await _sandbox(12)
	var lvl: DungeonLevel = main.level
	var gate := lvl.gate
	check(gate != null, "throne gate built")
	var front := gate.global_transform * Vector3(0, 0.5, 1.2)
	f.debug_command("teleport", [front, 0.0])
	var other := _puppet(2, lvl.start_room().global_position + Vector3(0, 0.5, 0))
	await physics_frames(60)
	check_eq(gate.needed, 2, "two living Heroes: both must push")
	check(gate.progress < 0.05, "one Hero alone can't open it")
	_put(other, gate.global_transform * Vector3(1.0, 0.5, 1.2))
	await physics_frames(int(Game.rules.gate_push_time * 60) + 20)
	check(gate.opened, "two Heroes pushing open the gate")
	await _teardown()


func test_gizmo_rack_pickup_and_cork() -> void:
	var f := await _sandbox(12)
	Pickup.spawn(tree, {"kind": "gizmo", "gizmo": "cork", "pos": f.global_position + f.forward() * 0.8})
	await physics_frames(3)
	var picked := f.try_interact()
	check(picked is Pickup, "gizmo is an interactable")
	await physics_frames(3)
	check_eq(f.gizmo_id, "cork")
	var def := Tuning.gizmo_def("cork")
	check_eq(f.gizmo_uses, def.uses)
	main.spawn_egg("biter_egg", f.global_position + f.forward() * 1.0 + Vector3.UP * 0.4)
	await physics_frames(3)
	var egg := tree.get_nodes_in_group(&"eggs")[0] as Egg
	f._srv_use_gizmo()
	check(egg.corked_left > 0.0, "Cork stops the egg")
	check_eq(f.gizmo_uses, def.uses - 1)
	f.equip_gizmo("lantern")
	var lit: Array = []
	var cb := func(pos, _r, _d): lit.append(pos)
	Events.lantern.connect(cb)
	f._srv_use_gizmo()
	await physics_frames(2)
	Events.lantern.disconnect(cb)
	check_eq(lit.size(), 1, "Lantern lights up")
	await _teardown()


func test_match_stats_awards_and_log() -> void:
	var s := MatchStats.new()
	root.add_child(s)
	var saved_boss := Game.boss_id
	Game.boss_id = 5
	s._add(2, "eggs_smashed", 3)
	s._add(3, "eggs_smashed", 1)
	s._add(3, "revives", 2)
	s._add(5, "downs_caused", 4)
	s._on_downed(TestHelpers.fuzzy(s, Vector3(0, -50, 0)), "spike_floor")
	check_eq(s.downs_by_cause.get("spike_floor", 0), 1)
	var by_id := {}
	for a in s.awards():
		by_id[a.id] = a
	# hero_ids() is empty offline, so only the Boss award is scored here
	check(by_id.has("tyrant"), "Boss gets Tyrant for downs")
	check_eq(by_id.tyrant.peer, 5)
	var path := s.write_log(s.summary("boss", "wipe"))
	check(path != "" and FileAccess.file_exists(path), "match log written")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(parsed is Dictionary and parsed.reason == "wipe", "log is JSON")
	DirAccess.remove_absolute(path)
	Game.boss_id = saved_boss
	s.queue_free()


func test_full_match_loop_offline() -> void:
	var saved := Game.rules
	Game.rules = _fast_rules()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var seen: Array = []
	var cb := func(st, _d): seen.append(st)
	Game.state_entered.connect(cb)
	# Match 1: the Doom Clock runs out → Boss wins
	Game.start_match(21, 1)
	await physics_frames(60)
	check_eq(Game.state, &"RUN")
	check(Game.doom_left > 60.0, "Doom Clock started")
	check(main.pickups.get_children().filter(func(p): return p.kind == "gizmo").is_empty(), "offline: no Heroes, no gizmos")
	check(main.pickups.get_children().filter(func(p): return p.kind == "orb").size() > 3, "ghost orbs scattered")
	Game.doom_left = 0.05
	await physics_frames(10)
	check_eq(Game.state, &"RESULTS")
	check_eq(Game.last_result.get("winner"), "boss")
	check_eq(Game.last_result.get("reason"), "doom")
	check_eq(Game.party_points.get(1, 0), Game.rules.win_party_points, "winner gets Party Points")
	await physics_frames(int(Game.rules.finale_moment_time * 60) + 5)
	check(main.results_ui.visible, "results screen up after the finale moment")
	# Rematch → into the Throne Room → the Boss is bonked → Heroes win
	Game.start_match(22, 1)
	await physics_frames(2)
	check_eq(Game.state, &"CROWNING")
	check(not main.results_ui.visible, "results hidden on rematch")
	await physics_frames(60)
	check_eq(Game.state, &"RUN")
	Game.transition(&"THRONE", {"doom": 100.0})
	await physics_frames(10)
	var boss := RunRules.boss_form(main)
	check(boss != null, "Boss form spawned")
	if boss:
		check_eq(boss.name, &"1")
		check(boss.stats.hearts >= 8, "Boss has lots of hearts")
		check(boss.stats.height > Tuning.fuzzy.height, "Boss form is bigger")
		check(main.hero_camera.camera.current, "Boss plays in third person in the throne room")
		check(main.level.room_at(boss.global_position) == main.level.throne_room(), "Boss sits in the throne room")
		boss.set_hearts(0)
	await physics_frames(5)
	check_eq(Game.state, &"RESULTS")
	check_eq(Game.last_result.get("winner"), "heroes")
	check_eq(Game.last_result.get("reason"), "boss_bonked")
	Game.state_entered.disconnect(cb)
	check(seen.count(&"RESULTS") == 2, "two results screens")
	Game.end_session()
	await physics_frames(2)
	check_eq(Game.state, &"LOBBY")
	Game.party_points.clear()
	Game.rules = saved
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func test_ghost_orbs_and_healing_spell() -> void:
	var f := await _sandbox(12)
	Game.boss_id = 99
	Game.state = &"RUN"
	f.equip_weapon("sword")
	f.equip_gizmo("cork")
	f.make_ghost()
	await physics_frames(3)
	check_eq(f.state, Fuzzy.State.GHOST)
	check_eq(f.weapon_id, "", "ghosts lose their weapon")
	check_eq(f.gizmo_id, "", "ghosts lose their gizmo")
	f.equip_weapon("sword")
	check_eq(f.weapon_id, "", "ghosts can't pick up weapons")
	# Orbs: only ghosts see them, touching one gives energy
	Pickup.spawn(tree, {"kind": "orb", "pos": f.global_position + Vector3(0, 0.5, 0), "value": 1})
	Pickup.spawn(tree, {"kind": "orb", "pos": f.global_position + Vector3(0, 0.5, 0), "value": 1})
	await physics_frames(4)
	check_eq(f.ghost_energy, 2, "ghost collected two orbs")
	Pickup.spawn(tree, {"kind": "orb", "pos": f.global_position + Vector3(6, 0.5, 0), "value": 1})
	await physics_frames(3)
	var orb := tree.get_nodes_in_group(Pickup.ORB_GROUP)[0] as Pickup
	check(orb.visible, "the local ghost sees orbs")
	# Heal a hurt teammate one heart
	var mate := _puppet(2, f.global_position + f.forward() * 1.5)
	await physics_frames(2)
	mate.set_hearts(1)
	f.ghost_energy = Game.rules.ghost_heal_cost
	f._srv_ghost_heal()
	check_eq(mate.hearts, 2, "healing spell gives one heart")
	check_eq(f.ghost_energy, 0, "spell costs energy")
	f._srv_ghost_heal()
	check_eq(mate.hearts, 2, "no energy, no heal")
	f.revive(3)
	await physics_frames(3)
	check(not orb.visible, "living Heroes can't see orbs")
	Game.state = &"SANDBOX"
	await _teardown()
