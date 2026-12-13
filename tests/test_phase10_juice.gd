extends TestCase
## Phase 10: placeholder audio, music, fur, procedural animation, hit juice, UI theme,
## theme dressing.


func _peak(s: PackedFloat32Array) -> float:
	var m := 0.0
	for v in s:
		m = maxf(m, absf(v))
	return m


func test_synth_renders_sound() -> void:
	var s := Synth.render([{"wave": Synth.Wave.SQUARE, "f0": 440.0, "dur": 0.1, "vol": 0.5}])
	check_eq(s.size(), int(0.1 * Synth.RATE) + 1)
	check(_peak(s) > 0.2, "not silent")
	var w := Synth.to_stream(s)
	check_eq(w.data.size(), s.size() * 2, "16-bit mono")
	check(Synth.to_stream(s, Synth.RATE, true).loop_mode == AudioStreamWAV.LOOP_FORWARD)


func test_every_sound_renders() -> void:
	for id in Sfx.RECIPES:
		var w := Sfx.stream(id)
		check(w != null and w.data.size() > 100, "%s renders" % id)
	check(Sfx.stream("nope") == null)


func test_each_trap_has_its_own_telegraph() -> void:
	var seen := {}
	for def in Tuning.trap_defs:
		var w := Sfx.stream("tele_" + def.id)
		check(w != null, "%s has a telegraph sound" % def.id)
		seen[w.data] = def.id
	check_eq(seen.size(), Tuning.trap_defs.size(), "all telegraphs sound different")


func test_sfx_play_is_safe_anywhere() -> void:
	Sfx.play("coin")
	Sfx.play("bonk", Vector3(1, 2, 3))
	Sfx.play("tele_spike_floor", Vector3.ZERO)
	Sfx.play("does_not_exist")
	await physics_frames(2)
	check(true)


func test_music_layers_follow_the_doom_clock() -> void:
	var calm := Music.layer_targets(&"RUN", 0.0)
	var late := Music.layer_targets(&"RUN", 0.9)
	check_eq(calm.drums, 0.0, "no drums at the start")
	check(late.drums > 0.9 and late.lead > 0.5, "drums and lead near the end")
	check(late.arp >= calm.arp)
	var throne := Music.layer_targets(&"THRONE", 0.5)
	check_eq(throne.anthem, 1.0, "Boss Anthem in the Throne Room")
	check_eq(Music.layer_targets(&"LOBBY", 0.0).anthem, 0.0)


func test_music_layers_loop_in_step_and_anthems_differ() -> void:
	var n := int(Music.loop_len() * Music.RATE)
	for layer in ["bass", "drums"]:
		check_eq(Music.render_layer(layer).size(), n, "%s is one loop long" % layer)
	var a := Music.render_layer("anthem", 2)
	var b := Music.render_layer("anthem", 3)
	check_eq(a.size(), n)
	check(a != b, "each Boss gets their own anthem")
	check(_peak(a) > 0.05, "anthem has notes")


func test_fuzzy_fur_pose_and_hit_juice() -> void:
	TestHelpers.floor_box(root)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	await physics_frames(5)
	check_eq(f.fur_shells.size(), Fuzzy.FUR_SHELLS, "shell fur")
	f.hearts -= 1
	check(f._hitstop > 0.0, "hit-stop on a hit")
	await physics_frames(10)
	check(f._hitstop <= 0.0, "hit-stop is short")
	f.state = Fuzzy.State.GHOST
	check(not f.fur_shells[0].visible, "ghosts have no fur")
	f.state = Fuzzy.State.NORMAL
	check(f.fur_shells[0].visible)
	f.velocity = Vector3(0, 0, -6)
	var q := f._pose_rotation()
	check(absf(q.get_euler().x) > 0.05, "leans into a run")


func test_ui_theme() -> void:
	var t := UiTheme.make()
	check(t.has_stylebox("normal", "Button"))
	check(t.has_stylebox("panel", "PanelContainer"))
	check(UiTheme.make() == t, "one shared theme")
	UiTheme.install()
	check(ThemeDB.get_default_theme().has_stylebox("panel", "PanelContainer"), "installed into the default theme")
	var c := Control.new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(c)
	UiTheme.fill(c)
	await tree.process_frame
	check(c.size.is_equal_approx(c.get_viewport_rect().size), "fill() covers the screen (got %s)" % c.size)


func test_theme_props_dress_rooms() -> void:
	var level := DungeonLevel.new()
	level.seed = 41
	root.add_child(level)
	await physics_frames(2)
	var props := level.get_node_or_null("ThemeProps")
	check(props != null and props.get_child_count() >= level.rooms.size() * 2, "every room gets props")
	var bodies := props.find_children("*", "CollisionObject3D", true, false)
	check(bodies.is_empty(), "props don't block anything")
