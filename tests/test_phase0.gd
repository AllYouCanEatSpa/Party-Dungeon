extends TestCase


func test_jolt_is_the_physics_engine() -> void:
	check_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")


func test_autoloads_exist() -> void:
	for n in ["Events", "Tuning", "Net", "Game", "Voice"]:
		check(tree.root.has_node(n), "missing autoload " + n)


func test_tuning_loads_fuzzy_stats_from_data() -> void:
	check(Tuning.fuzzy != null, "fuzzy stats null")
	check(Tuning.fuzzy.resource_path == "res://data/fuzzy_stats.tres", "fuzzy stats not loaded from data/")
	check_near(Tuning.fuzzy.height, 1.32)


func test_input_map_has_hero_and_boss_actions() -> void:
	for a in ["move_forward", "jump", "bonk", "grab", "boss_fire", "boss_gaze", "egg_slot_1"]:
		check(InputMap.has_action(a), "missing action " + a)


func test_placeholder_fuzzy_stands_in_test_room() -> void:
	var room := Node3D.new()
	room.set_script(load("res://scenes/dungeon/test_room.gd"))
	root.add_child(room)
	var fuzzy := TestHelpers.fuzzy(root, Vector3(0, 0.5, 0))
	await physics_frames(60)
	check(fuzzy.is_on_floor(), "fuzzy should be standing on the floor")
	check_near(fuzzy.global_position.y, 0.0, 0.05, "fuzzy y")
