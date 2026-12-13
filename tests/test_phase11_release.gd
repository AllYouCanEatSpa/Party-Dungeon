extends TestCase
## Phase 11: settings, the settings and pause menus, people leaving mid-match, release
## build pieces.

var main: GameMain


func _sandbox(seed: int = 5) -> Fuzzy:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Game.start_session("dungeon", seed)
	await physics_frames(10)
	return main.players.get_node("1")


func _teardown() -> void:
	Game.boss_id = 0
	Game.boss_perk = ""
	Game.party_points = {}
	Game.end_session()
	await physics_frames(2)
	main.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func test_settings_values_and_audio() -> void:
	check_eq(Settings.value("audio", "music"), Settings.DEFAULTS.audio.music if not FileAccess.file_exists(Settings.PATH) else Settings.value("audio", "music"))
	Settings.set_value("audio", "sfx", 0.5, false)
	var i := AudioServer.get_bus_index(Sfx.BUS)
	check(i != -1, "SFX bus exists")
	check(absf(AudioServer.get_bus_volume_db(i) - linear_to_db(0.5)) < 0.01, "SFX volume applied")
	Settings.set_value("audio", "music", 0.0, false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Music.BUS)), "zero mutes")
	Settings.set_value("controls", "mouse_sensitivity", 2.0, false)
	check_eq(Settings.mouse_mult(), 2.0)
	Settings.set_value("access", "screen_shake", 0.0, false)
	var cam := HeroCamera.new()
	root.add_child(cam)
	cam.shake(1.0)
	check_eq(cam._shake, 0.0, "screen shake off")
	Settings.set_value("access", "text_scale", 1.5, false)
	check_near(tree.root.content_scale_factor, 1.5, 0.001, "bigger UI")
	Settings.set_value("graphics", "fur", false, false)
	check(not Fuzzy.fur_enabled)
	Settings.reload()
	check(Fuzzy.fur_enabled == bool(Settings.value("graphics", "fur")), "reload restores")


func test_keybinds_rebind_and_reset() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	var d := Settings.event_to_dict(key)
	check_eq(d, {"type": "key", "code": KEY_K})
	check((Settings.dict_to_event(d) as InputEventKey).physical_keycode == KEY_K, "round trip")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_MIDDLE
	check_eq(Settings.event_label(mb), "Middle Mouse")
	var pads_before := InputMap.action_get_events("jump").filter(func(e): return e is InputEventJoypadButton).size()
	var saved_binds: Dictionary = Settings.value("controls", "binds")
	Settings.rebind("jump", key)
	var prim := Settings.primary_event("jump") as InputEventKey
	check(prim != null and prim.physical_keycode == KEY_K, "jump is now K")
	var pads_after := InputMap.action_get_events("jump").filter(func(e): return e is InputEventJoypadButton).size()
	check_eq(pads_after, pads_before, "gamepad binding kept")
	Settings.set_value("controls", "binds", {}, false)
	prim = Settings.primary_event("jump") as InputEventKey
	check(prim != null and (prim.physical_keycode == KEY_SPACE or prim.keycode == KEY_SPACE), "back to Space")
	Settings.set_value("controls", "binds", saved_binds)  # leave the player's binds as they were


func test_settings_menu_builds() -> void:
	var m := SettingsMenu.new()
	root.add_child(m)
	await physics_frames(1)
	var tabs := m.find_child("Tabs", true, false) as TabContainer
	check(tabs != null and tabs.get_tab_count() == 5, "five tabs")
	for k in ["fullscreen", "fur", "music", "MicMode", "jump", "screen_shake", "text_scale"]:
		check(m.find_child(k, true, false) != null, "%s control" % k)
	m.close()
	await physics_frames(1)
	check(not is_instance_valid(m))


func test_pause_menu_and_leaving() -> void:
	var _f := await _sandbox()
	var pm: PauseMenu = main.pause_menu
	check(not pm.visible)
	pm.open()
	check(pm.visible)
	pm.open_settings()
	await physics_frames(1)
	check(pm._settings != null, "settings from the pause menu")
	pm.close()
	await physics_frames(1)
	check(not pm.visible and pm._settings == null)
	pm.leave()
	await physics_frames(3)
	check_eq(Game.state, &"LOBBY", "leaving goes back to the menu")
	check(main.lobby.visible)
	check_eq(main.lobby._status.text, "You left the match.")
	await _teardown()


func test_boss_leaving() -> void:
	var _f := await _sandbox()
	Game.boss_id = 77
	Game.state = &"BOSS_PREP"
	Events.player_unregistered.emit(77)
	await physics_frames(2)
	check_eq(Game.state, &"LOBBY", "Boss left before the Run: back to the lobby")
	Game.start_session("dungeon", 5)
	await physics_frames(5)
	Game.boss_id = 77
	Game.state = &"RUN"
	Events.player_unregistered.emit(77)
	await physics_frames(2)
	check_eq(Game.state, &"RESULTS")
	check_eq(Game.state_node.data.get("reason", ""), "boss_left", "Heroes win when the Boss quits")
	await _teardown()


func test_release_pieces() -> void:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	check(v.split(".").size() == 3, "semver version: %s" % v)
	var presets := ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK)
	var names: Array = []
	for s in presets.get_sections():
		if presets.has_section_key(s, "name"):
			names.append(presets.get_value(s, "name"))
	check(names.has("Windows Desktop") and names.has("Linux"), "Windows and Linux presets")
	check(not DirAccess.dir_exists_absolute("res://.github/workflows"), "no GitHub Actions workflows")
	check(ProjectSettings.get_setting("editor/export/convert_text_resources_to_binary") == false, "data exports as text (binary drops room tags)")
