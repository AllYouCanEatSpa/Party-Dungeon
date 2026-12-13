extends TestCase
## Weapon tiers (Kyle): tier 1 swords, daggers, bows; tier 2 heavy crossbows;
## tier 3 (chests only) lock-on rocket pods, machine guns, shotguns, the minigun.

var main: GameMain


func _sandbox(seed: int = 12) -> Fuzzy:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("dungeon", seed)
	await physics_frames(10)
	var f: Fuzzy = main.players.get_node("1")
	f.get_node("PlayerInput").queue_free()
	# stand in the middle of the start room facing -Z with room to shoot
	var start: DungeonRoom = (main.level as DungeonLevel).start_room()
	f.debug_command("teleport", [start.global_position + Vector3(0, 0.3, 3.0), 0.0])
	await physics_frames(5)
	f.rotation.y = 0.0
	return f


func _teardown() -> void:
	Game.end_session()
	await physics_frames(2)
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _monster(id: String, pos: Vector3) -> Monster:
	main.spawn_monster(id, pos, false)
	await physics_frames(2)
	var ms: Array = main.monsters.get_children().filter(func(n): return n is Monster)
	var m: Monster = ms[ms.size() - 1]
	m.set_physics_process(false)  # hold still for the test
	return m


func test_weapon_tiers_match_the_design() -> void:
	var tiers := {}
	for w in Tuning.weapon_defs:
		tiers[w.id] = w.tier
		if w.tier == 3:
			check_eq(w.price, 0, "%s: tier 3 isn't sold" % w.id)
			check(w.chest_weight > 0.0, "%s: tier 3 comes from chests" % w.id)
		else:
			check(w.price > 0 and w.chest_weight == 0.0, "%s: tier %d is sold, not in chests" % [w.id, w.tier])
	for id in ["sword", "dagger", "bow"]:
		check_eq(tiers.get(id), 1, id)
	for id in ["heavy_crossbow", "repeater_crossbow"]:
		check_eq(tiers.get(id), 2, id)
	for id in ["rocket_pods", "machine_gun", "shotgun", "minigun"]:
		check_eq(tiers.get(id), 3, id)
	check(Tuning.weapon_def("rocket_pods").homing_turn > 0.0, "rocket pods lock on")
	check(Tuning.weapon_def("minigun").auto_fire and Tuning.weapon_def("machine_gun").auto_fire, "guns are automatic")
	check(Tuning.weapon_def("shotgun").pellets > 3, "shotgun fires pellets")
	check(not Tuning.weapon_def("sword").is_ranged() and Tuning.weapon_def("bow").is_ranged())


func test_bow_shot_hits_monster_through_a_teammate() -> void:
	var f := await _sandbox()
	f.equip_weapon("bow")
	var m := await _monster("brute", f.global_position + Vector3(0, 0, -7))
	var mate: Fuzzy = TestHelpers.FUZZY_SCENE.instantiate()
	mate.owner_peer = 2
	mate.name = "2"
	main.players.add_child(mate)
	mate.global_position = f.global_position + Vector3(0, 0, -3)
	mate.net_pos = mate.global_position
	await physics_frames(2)
	var hp := m.hp
	var mate_hearts := mate.hearts
	f.input.bonk = true
	await physics_frames(2)
	check_eq(f.weapon_uses, Tuning.weapon_def("bow").durability - 1, "one arrow used")
	await physics_frames(40)
	check_eq(m.hp, hp - 1, "arrow hit the monster")
	check_eq(mate.hearts, mate_hearts, "no friendly fire")
	check_eq(main.get_node("World/Projectiles").shot_count(), 0, "arrow gone after the hit")
	await _teardown()


func test_shotgun_pellets_and_machine_gun_auto_fire() -> void:
	var f := await _sandbox()
	var p: Projectiles = main.get_node("World/Projectiles")
	f.equip_weapon("shotgun")
	f.input.bonk = true
	await physics_frames(2)
	check_eq(p.shot_count(), Tuning.weapon_def("shotgun").pellets, "one trigger pull, many pellets")
	await physics_frames(40)
	check_eq(p.shot_count(), 0, "pellets don't fly forever")
	f.equip_weapon("machine_gun")
	await physics_frames(20)
	var full := f.weapon_uses
	f.input.bonk_held = true
	await physics_frames(60)
	f.input.bonk_held = false
	var fired := full - f.weapon_uses
	check(fired >= 6, "holding the trigger keeps firing (%d shots in 1 s)" % fired)
	await _teardown()


func test_rocket_pods_lock_on_and_explode() -> void:
	var f := await _sandbox()
	f.equip_weapon("rocket_pods")
	# off to the side: a straight shot would miss, the lock-on doesn't
	var m := await _monster("brute", f.global_position + Vector3(3.5, 0, -9))
	var def := Tuning.weapon_def("rocket_pods")
	check(Projectiles.lock_target(tree, f, def) == m, "rockets lock onto the monster")
	var hp := m.hp
	f.fire()
	await physics_frames(70)
	check(not is_instance_valid(m) or m.hp < hp, "rocket curved in and hit")
	await _teardown()


func test_aim_assist_finds_low_eggs() -> void:
	var f := await _sandbox()
	main.spawn_egg("biter_egg", f.global_position + Vector3(0.3, 0.2, -5))
	await physics_frames(5)
	var egg := tree.get_nodes_in_group(&"eggs")[0] as Egg
	egg.freeze = true
	var def := Tuning.weapon_def("heavy_crossbow")
	var origin := f.global_position + Vector3.UP * f.stats.height * 0.55
	var dir := Projectiles.aim_dir(tree, f, def, origin)
	check(dir.y < -0.02, "aims down at the egg")
	f.equip_weapon("heavy_crossbow")
	f.fire()
	await physics_frames(30)
	check(not is_instance_valid(egg) or egg.is_queued_for_deletion() or egg.hits_left < egg.def.hits_to_smash, "bolt smashed the egg")
	await _teardown()
