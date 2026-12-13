extends TestCase
## Phase 8: voice (codec, routing, loudness → Boss Sight), emotes, cosmetics, awards.


func test_voice_codec_round_trip() -> void:
	var s := PackedFloat32Array()
	for i in 320:
		s.append(sin(i * 0.2) * 0.5)
	var back := Voice.decode(Voice.encode(s))
	check_eq(back.size(), s.size())
	var worst := 0.0
	for i in s.size():
		worst = maxf(worst, absf(back[i] - s[i]))
	check(worst < 0.03, "µ-law error small (%.4f)" % worst)
	check_eq(Voice.encode(s).size(), 320, "one byte per sample")
	check_near(Voice.rms(s), 0.5 / sqrt(2.0), 0.02)


func test_voice_resamples_to_16k_mono() -> void:
	var frames := PackedVector2Array()
	for i in 960:
		frames.append(Vector2(0.25, 0.75))
	Voice._resample_pos = 0.0
	var mono := Voice.resample(frames, 48000.0)
	check(absi(mono.size() - 320) <= 1, "20 ms at 48 kHz -> 320 samples (%d)" % mono.size())
	check_near(mono[10], 0.5, 0.001, "downmixed")


func test_voice_routing() -> void:
	var hero: Fuzzy = TestHelpers.fuzzy(root, Vector3(0, -80, 0))
	hero.owner_peer = 3
	var R := func(speaker, f, st, boss, me, sees): return Voice.decide_route(speaker, f, st, boss, me, sees)
	check_eq(R.call(3, hero, &"LOBBY", 0, 1, {}), "proximity", "lobby/sandbox: 3D")
	check_eq(R.call(3, null, &"LOBBY", 0, 1, {}), "lobby")
	check_eq(R.call(3, hero, &"RUN", 2, 1, {}), "proximity", "Heroes hear Heroes in 3D")
	check_eq(R.call(2, null, &"RUN", 2, 1, {}), "pa", "the overseeing Boss talks over the PA")
	check_eq(R.call(3, hero, &"RUN", 2, 2, {}), "", "the Boss can't hear unseen Heroes")
	check_eq(R.call(3, hero, &"RUN", 2, 2, {3: Vector3.ZERO}), "overseer", "...but hears the ones it sees")
	check_eq(R.call(2, hero, &"THRONE", 2, 1, {}), "proximity", "Boss in person: 3D")
	check_eq(R.call(3, hero, &"THRONE", 2, 2, {}), "proximity", "in the throne room the Boss hears everyone")
	hero.state = Fuzzy.State.GHOST
	check_eq(R.call(3, hero, &"RUN", 2, 1, {}), "ghost", "ghosts whisper")
	check_eq(R.call(3, hero, &"RUN", 2, 2, {}), "", "the Boss doesn't hear ghosts")
	hero.queue_free()


func test_loud_voice_gives_away_position() -> void:
	var main: GameMain = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("playground", 1)
	await physics_frames(5)
	var f: Fuzzy = main.players.get_node("1")
	var heard: Array = []
	var cb := func(n, l): heard.append([n, l])
	Events.fuzzy_noise.connect(cb)
	var saved_rule := Game.rules.voice_reveals
	Game.rules.voice_reveals = true
	Voice.host_loudness(1, 0.01)
	check(heard.is_empty(), "quiet talking is fine")
	Voice.host_loudness(1, 0.3)
	check_eq(heard.size(), 1, "loud laugh counts as noise")
	if heard.size() == 1:
		check(heard[0][0] == f and heard[0][1] > 0.5)
	Game.rules.voice_reveals = false
	Voice.host_loudness(1, 0.5)
	check_eq(heard.size(), 1, "lobby toggle off: voice never reveals")
	Game.rules.voice_reveals = saved_rule
	Events.fuzzy_noise.disconnect(cb)
	Game.end_session()
	await physics_frames(2)
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func test_emote_bubble_and_laugh_noise() -> void:
	var f: Fuzzy = TestHelpers.fuzzy(root, Vector3(0, -60, 0))
	await physics_frames(1)
	var got: Array = []
	var cb := func(_f, i): got.append(i)
	Events.emote.connect(cb)
	f.emote(3)
	check_eq(got, [3])
	check(f._emote_label != null and f._emote_label.visible, "bubble shows")
	check_eq(f._emote_label.text, Fuzzy.EMOTES[3])
	f.emote(99)
	check_eq(got.size(), 1, "bad emote ignored")
	Events.emote.disconnect(cb)
	f.queue_free()


func test_cosmetics() -> void:
	var s := Cosmetics.sanitize({"pattern": 99, "eyes": -4, "hat": 2})
	check_eq(s, {"pattern": Cosmetics.PATTERNS.size() - 1, "eyes": 0, "hat": 2})
	var f: Fuzzy = TestHelpers.FUZZY_SCENE.instantiate()
	f.cosmetics = {"pattern": 2, "eyes": 2, "hat": 4}
	f.position = Vector3(0, -70, 0)
	root.add_child(f)
	check(f.visual.has_node("Hat/Propeller"), "propeller hat on")
	f.queue_free()
	var boss: Fuzzy = TestHelpers.FUZZY_SCENE.instantiate()
	boss.cosmetics = {"hat": 1}
	boss.is_boss_form = true
	boss.position = Vector3(5, -70, 0)
	root.add_child(boss)
	check(not boss.visual.has_node("Hat"), "the crown replaces hats")
	boss.queue_free()
	Net.set_local_cosmetics({"pattern": 1, "eyes": 3, "hat": 5})
	check_eq(Net.player_cosmetics(1), {"pattern": 1, "eyes": 3, "hat": 5}, "registry carries the look")
	Net.set_local_cosmetics({})


func test_more_awards() -> void:
	var s := MatchStats.new()
	root.add_child(s)
	var g: Fuzzy = TestHelpers.fuzzy(s, Vector3(0, -50, 0))
	g.owner_peer = 4
	Events.ghost_healed.emit(g, g)
	Events.ghost_healed.emit(g, g)
	check_eq(s.stat_of(4, "ghost_heals"), 2)
	Events.boss_hit.emit(4, 2)
	check_eq(s.last_boss_hitter, 4)
	s.queue_free()
