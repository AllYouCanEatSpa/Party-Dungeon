extends TestCase
## Phase 7: the Throne Room. Crown Toss, Royal Stomp, Decree, Tantrum at half health,
## saved eggs in the arena, arena traps and the radial menu.

var main: GameMain
var _saved: MatchRules


func _throne() -> Fuzzy:
	_saved = Game.rules
	var r: MatchRules = Tuning.match_rules.duplicate()
	r.crowning_time = 0.2
	r.boss_prep_time = 0.2
	r.results_time = 30.0
	Game.rules = r
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_match(31, 1)
	await physics_frames(45)
	Game.transition(&"THRONE", {"doom": 300.0})
	await physics_frames(60)  # spawn and drop onto the floor
	var boss := RunRules.boss_form(main)
	boss.rotation.y = 0.0
	return boss


func _teardown() -> void:
	Game.end_session()
	await physics_frames(2)
	Game.rules = _saved
	Game.party_points.clear()
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _puppet(peer: int, pos: Vector3) -> Fuzzy:
	var g: Fuzzy = TestHelpers.FUZZY_SCENE.instantiate()
	g.owner_peer = peer
	g.name = str(peer)
	g.position = pos
	main.players.add_child(g)
	g.net_pos = pos
	return g


func test_boss_lands_in_the_throne_room_with_arena_traps() -> void:
	var boss := await _throne()
	var lvl: DungeonLevel = main.level
	check(boss != null and boss.is_boss_form)
	check(lvl.room_at(boss.global_position) == lvl.throne_room(), "Boss dropped into the throne room")
	check(boss.is_on_floor(), "and landed")
	check_eq(lvl.arena_traps.size(), 7)
	check(Game.can_fire_traps(1), "the Boss can spring arena traps")
	check(main.has_node("RadialMenu") or main.radial_menu != null)
	# radial ring direction: a trap straight ahead of the camera is at the top of the ring
	var ahead := lvl.arena_traps[0]
	var dir := main.radial_menu.trap_dir(ahead, ahead.global_position + Vector3(0, 0, 5), 0.0)
	check(dir.y < -0.9, "trap ahead shows at the top (%s)" % dir)
	await _teardown()


func test_royal_stomp_hits_close_heroes_only() -> void:
	var boss := await _throne()
	var near := _puppet(2, boss.global_position + Vector3(2.0, 0, 0))
	var far := _puppet(3, boss.global_position + Vector3(9.0, 0, 0))
	await physics_frames(2)
	var ab := main.boss_abilities
	check_eq(ab.server_use(1, BossAbilities.Ability.ROYAL_STOMP), "")
	check_eq(ab.server_use(1, BossAbilities.Ability.ROYAL_STOMP), "cooldown")
	check_eq(ab.server_use(2, BossAbilities.Ability.ROYAL_STOMP), "not now", "Heroes can't stomp")
	await physics_frames(int(Game.rules.stomp_windup * 60) + 5)
	check_eq(near.hearts, near.stats.hearts - Game.rules.stomp_damage, "stomp hit the close Hero")
	check_eq(far.hearts, far.stats.hearts, "far Hero untouched")
	await _teardown()


func test_crown_toss_goes_out_and_comes_back() -> void:
	var boss := await _throne()
	var target := _puppet(2, boss.global_position + boss.forward() * 5.0)
	await physics_frames(2)
	var ab := main.boss_abilities
	check_eq(ab.server_use(1, BossAbilities.Ability.CROWN_TOSS), "")
	await physics_frames(2)
	check_eq(ab.crown_count(), 1, "crown in the air")
	await physics_frames(60)
	check(target.hearts < target.stats.hearts, "crown hit the Hero in front")
	await physics_frames(150)
	check_eq(ab.crown_count(), 0, "crown came back")
	await _teardown()


func test_decree_zaps_rule_breakers() -> void:
	var boss := await _throne()
	var runner := _puppet(2, boss.global_position + Vector3(6, 0, 0))
	var walker := _puppet(3, boss.global_position + Vector3(-6, 0, 0))
	await physics_frames(2)
	var ab := main.boss_abilities
	ab._cl_decree(BossAbilities.DecreeKind.NO_SPRINTING, 5.0)
	runner.net_vel = Vector3(runner.stats.sprint_speed, 0, 0)
	walker.net_vel = Vector3(1.0, 0, 0)
	await physics_frames(int(Game.rules.decree_grace * 60) + 10)
	runner.net_vel = Vector3.ZERO
	walker.net_vel = Vector3.ZERO
	check_eq(runner.hearts, runner.stats.hearts - Game.rules.decree_damage, "sprinter zapped")
	check_eq(walker.hearts, walker.stats.hearts, "walker fine")
	await _teardown()


func test_tantrum_at_half_health() -> void:
	var boss := await _throne()
	var ab := main.boss_abilities
	var speed := boss.stats.walk_speed
	var banners: Array = []
	var cb := func(t, _c, _d): banners.append(t)
	Events.banner.connect(cb)
	boss.set_hearts(boss.stats.hearts / 2)
	await physics_frames(3)
	Events.banner.disconnect(cb)
	check(ab.tantrum, "Tantrum started")
	check(banners.has("TANTRUM!"), "everyone sees the banner")
	check(boss.stats.walk_speed > speed, "Boss got faster")
	check(ab.cooldown_of(BossAbilities.Ability.ROYAL_STOMP) < Game.rules.stomp_cooldown, "abilities recharge faster")
	await _teardown()


func test_saved_eggs_come_out_in_the_arena() -> void:
	var boss := await _throne()
	var lvl: DungeonLevel = main.level
	main.boss_eggs.supply = {"biter_egg": 1}
	var pos := boss.global_position + boss.forward() * Game.rules.throne_egg_throw
	check_eq(main.boss_eggs.server_drop(1, "biter_egg", lvl.start_room().global_position), "not in the throne room")
	check_eq(main.boss_eggs.server_drop(1, "biter_egg", pos), "", "egg thrown in the arena")
	await physics_frames(2)
	check_eq(tree.get_nodes_in_group(&"eggs").size(), 1)
	check_eq(main.boss_eggs.supply.biter_egg, 0)
	await _teardown()
