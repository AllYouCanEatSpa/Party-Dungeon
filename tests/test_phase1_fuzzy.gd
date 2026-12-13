extends TestCase
## Phase 1: the Fuzzy controller.


func _setup(stats: FuzzyStats = null) -> Fuzzy:
	TestHelpers.floor_box(root)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0), stats)
	await physics_frames(10)
	return f


func test_walks_at_walk_speed() -> void:
	var f := await _setup()
	f.input.move = Vector2(0, 1)
	await physics_frames(40)
	var h := Vector2(f.velocity.x, f.velocity.z).length()
	check_near(h, f.stats.walk_speed, 0.05, "walk speed")
	check(f.global_position.z < -1.0, "moved forward (-Z)")


func test_stats_resource_drives_speed() -> void:
	var s: FuzzyStats = Tuning.fuzzy.duplicate()
	s.walk_speed = 2.0
	var f := await _setup(s)
	f.input.move = Vector2(1, 0)
	await physics_frames(40)
	check_near(Vector2(f.velocity.x, f.velocity.z).length(), 2.0, 0.05, "custom walk speed")


func test_sprint_drains_stamina_then_locks_out() -> void:
	var s: FuzzyStats = Tuning.fuzzy.duplicate()
	s.stamina_max = 0.5
	var f := await _setup(s)
	f.input.move = Vector2(0, 1)
	f.input.sprint = true
	await physics_frames(18)
	check_near(Vector2(f.velocity.x, f.velocity.z).length(), s.sprint_speed, 0.5, "sprinting")
	await physics_frames(40)
	check(f.exhausted, "should be exhausted after draining stamina")
	check_near(Vector2(f.velocity.x, f.velocity.z).length(), s.walk_speed, 0.1, "back to walking")


func test_jump_leaves_ground_and_lands() -> void:
	var f := await _setup()
	check(f.is_on_floor(), "starts grounded")
	f.input.jump = true
	await physics_frames(5)
	check(not f.is_on_floor(), "airborne after jump")
	check(f.global_position.y > 0.2, "rose")
	await physics_frames(70)
	check(f.is_on_floor(), "landed again")


func test_bonk_knocks_back_another_fuzzy_without_damage() -> void:
	var a := await _setup()
	var b := TestHelpers.fuzzy(root, Vector3(0, 0.1, -1.0))
	await physics_frames(5)
	var hits := a.bonk()
	check(hits.has(b), "bonk should hit the Fuzzy in front")
	await physics_frames(3)
	check(b.velocity.z < -1.0 or b.global_position.z < -1.05, "b pushed away")
	check_eq(b.hearts, b.stats.hearts, "bonks don't cost hearts")


func test_bonk_has_cooldown() -> void:
	var f := await _setup()
	f.input.bonk = true
	await physics_frames(2)
	f.input.bonk = true
	await physics_frames(2)
	check(f._bonk_cd > 0.0, "cooldown running")


func test_damage_hearts_and_downed() -> void:
	var f := await _setup()
	f.take_damage(1)
	check_eq(f.hearts, 2)
	f.take_damage(1)
	check_eq(f.hearts, 2, "invulnerable right after a hit")
	f._invuln = 0.0
	f.take_damage(1)
	f._invuln = 0.0
	f.take_damage(1)
	check_eq(f.hearts, 0)
	check_eq(f.state, Fuzzy.State.DOWNED)
	f.input.move = Vector2(0, 1)
	await physics_frames(40)
	check_near(Vector2(f.velocity.x, f.velocity.z).length(), f.stats.downed_crawl_speed, 0.05, "slow crawl")


func test_big_hit_tumbles_then_gets_up() -> void:
	var f := await _setup()
	f.apply_knockback(Vector3(0, 6, 9))
	check_eq(f.state, Fuzzy.State.TUMBLE)
	await physics_frames(150)
	check_eq(f.state, Fuzzy.State.NORMAL, "recovered")


func test_grab_and_throw_prop() -> void:
	var f := await _setup()
	var crate := Crate.new()
	crate.position = Vector3(0, 0.3, -0.9)
	root.add_child(crate)
	await physics_frames(10)
	var got := f.try_grab()
	check(got == crate, "grabbed the crate")
	await physics_frames(2)
	check(crate.global_position.y > f.stats.height, "held overhead")
	f.throw_held()
	await physics_frames(20)
	check(f.held == null, "hands empty")
	check(crate.global_position.z < -3.0, "crate flew forward, z=%s" % crate.global_position.z)


func test_bounce_pad_launches() -> void:
	TestHelpers.floor_box(root)
	var pad := BouncePad.new()
	root.add_child(pad)
	var f := TestHelpers.fuzzy(root, Vector3(0, 1.5, 0))
	var top := 0.0
	for i in 90:
		await tree.physics_frame
		top = maxf(top, f.global_position.y)
	check(top > 3.0, "bounced high (peak %s)" % top)


func test_swinging_log_launches_and_hurts() -> void:
	TestHelpers.floor_box(root)
	var log := SwingingLog.new()
	log.position = Vector3(0, 4.4, 0)
	root.add_child(log)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	var hit := false
	for i in 200:
		await tree.physics_frame
		if f.hearts < f.stats.hearts:
			hit = true
			break
	check(hit, "log should hit the Fuzzy standing under it")
	await physics_frames(3)
	check(f.state == Fuzzy.State.TUMBLE, "big log hit tumbles")


func test_swinging_log_stays_on_its_ropes() -> void:
	var log := SwingingLog.new()
	log.position = Vector3(0, 4.6, 0)
	root.add_child(log)
	var body := log.get_node("Arm/Log") as Node3D
	for i in 50:
		await physics_frames(3)
		var expected := (log.get_node("Arm") as Node3D).global_transform * Vector3(0, -log.rope_length, 0)
		if body.global_position.distance_to(expected) > 0.05:
			check(false, "log drifted %.2f m off its ropes at frame %d" % [body.global_position.distance_to(expected), i * 3])
			return
	check(absf(log.angle) > 0.01, "log is swinging")
