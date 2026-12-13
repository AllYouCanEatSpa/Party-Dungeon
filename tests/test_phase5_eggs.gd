extends TestCase
## Phase 5: eggs, monsters, coins, chests, weapons, the shop, natural spawns, bots.

var main: Node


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


func _pretend_run_with_boss() -> void:
	Game.state = &"RUN"
	Game.boss_id = 99


func test_egg_supply_split() -> void:
	var s := BossEggs.split_supply(10, Tuning.egg_defs)
	var total := 0
	for k in s:
		total += s[k]
	check_eq(total, 10)
	check(s["biter_egg"] > s["brute_egg"], "biters are the most common egg")
	check(s["golden_egg"] <= 1, "golden eggs are rare")
	var two := BossEggs.split_supply(10, [Tuning.egg_def("biter_egg"), Tuning.egg_def("brute_egg")])
	check_eq(two["biter_egg"], 6)
	check_eq(two["brute_egg"], 4)


func test_egg_drop_rules() -> void:
	var f := await _sandbox()
	_pretend_run_with_boss()
	var be: BossEggs = main.boss_eggs
	be.supply = {"biter_egg": 2, "brute_egg": 0}
	var lvl: DungeonLevel = main.level
	var far_room := lvl.rooms[lvl.layout.main_path[2]]
	check_eq(be.server_drop(1, "biter_egg", far_room.global_position), "not allowed", "only the Boss drops eggs")
	check_eq(be.server_drop(99, "brute_egg", far_room.global_position), "none left")
	check_eq(be.server_drop(99, "biter_egg", far_room.global_position + Vector3(0, -20, 0)), "not an egg zone")
	check_eq(be.server_drop(99, "biter_egg", f.global_position + Vector3(1.5, 0, 0)), "fizzled", "too close to a Hero")
	check_eq(be.supply["biter_egg"], 2, "fizzle refunds the egg")
	check_eq(be.server_drop(99, "biter_egg", far_room.global_position), "", "valid drop")
	check_eq(be.supply["biter_egg"], 1)
	await physics_frames(2)
	check_eq(main.eggs.get_child_count(), 1, "egg spawned")
	await _teardown()


func test_egg_hatches_into_monster_and_cork_pauses() -> void:
	var _f := await _sandbox()
	_pretend_run_with_boss()
	var lvl: DungeonLevel = main.level
	var room := lvl.rooms[lvl.layout.main_path[3]]
	main.spawn_egg("biter_egg", room.global_position + Vector3.UP * 0.5)
	await physics_frames(2)
	var egg: Egg = main.eggs.get_child(0)
	egg.cork(100.0)
	await physics_frames(int(egg.def.hatch_time * 60) + 30)
	check(is_instance_valid(egg) and not egg.is_queued_for_deletion(), "corked egg doesn't hatch")
	egg.corked_left = 0.0
	await physics_frames(int(egg.def.hatch_time * 60) + 30)
	check_eq(main.eggs.get_child_count(), 0, "egg hatched")
	var mons: Array = main.monsters.get_children().filter(func(m): return m is Monster and not m.natural)
	check_eq(mons.size(), 1, "a Biter came out of the egg")
	await _teardown()


func test_bonk_smashes_eggs() -> void:
	var f := await _sandbox()
	f.global_position = main.level.rooms[0].global_position
	await physics_frames(3)
	main.spawn_egg("brute_egg", f.global_position + f.forward() * 1.0 + Vector3.UP * 0.4)
	await physics_frames(5)
	var egg: Egg = main.eggs.get_child(0)
	for i in 3:
		f._bonk_cd = 0.0
		var hit := f.bonk()
		check(hit.has(egg), "bonk %d reaches the egg" % i)
		await physics_frames(2)
		if is_instance_valid(egg):
			egg.global_position = f.global_position + f.forward() * 1.0 + Vector3.UP * 0.4
			egg.linear_velocity = Vector3.ZERO
	await physics_frames(2)
	check_eq(main.eggs.get_child_count(), 0, "brute egg smashed in 3 bonks")
	await _teardown()


func test_monster_chases_attacks_and_drops_coins() -> void:
	var f := await _sandbox()
	var start: Vector3 = main.level.rooms[0].global_position
	f.global_position = start
	main.spawn_monster("biter", start + Vector3(4, 0.3, 0), false)
	await physics_frames(3)
	var m: Monster = main.monsters.get_children().filter(func(n): return n is Monster)[0]
	var hit := false
	for i in 300:
		await tree.physics_frame
		if f.hearts < f.stats.hearts:
			hit = true
			break
	check(hit, "the Biter reached the Hero and bit")
	# kill it
	m.on_bonked(f, Vector3.ZERO, 1)
	check_eq(m.state, Monster.State.STAGGER, "bonk staggers")
	m.on_bonked(f, Vector3.ZERO, 1)
	await physics_frames(3)
	var coins: Array = main.pickups.get_children()
	check(coins.size() >= m.def.coins_min if is_instance_valid(m) else coins.size() >= 1, "coins dropped")
	var before := Game.coins_of(1)
	await physics_frames(60)
	for c in coins:
		if is_instance_valid(c):
			f.global_position = (c as Node3D).global_position
			await physics_frames(3)
	check(Game.coins_of(1) > before, "coins collected (%d -> %d)" % [before, Game.coins_of(1)])
	await _teardown()


func test_chest_gives_tier3_weapon_and_weapon_breaks() -> void:
	var f := await _sandbox()
	var lvl: DungeonLevel = main.level
	check(lvl.chests.size() >= 1, "dungeon has chests")
	var chest := lvl.chests[0]
	chest.interact(f)
	await physics_frames(3)
	check(chest.opened, "chest opened")
	var weapons: Array = main.pickups.get_children().filter(func(p): return p.kind == "weapon")
	check_eq(weapons.size(), 1, "a weapon popped out")
	var w: WeaponDef = Tuning.weapon_def(weapons[0].weapon_id)
	check_eq(w.tier, 3, "chests only hold tier 3")
	weapons[0].interact(f)
	await physics_frames(2)
	check_eq(f.weapon_id, w.id)
	check_eq(f.weapon_uses, w.durability)
	# weapon damage on a monster, and durability
	main.spawn_monster("brute", f.global_position + f.forward() * 1.2 + Vector3.UP * 0.3, false)
	await physics_frames(2)
	var m: Monster = main.monsters.get_children().filter(func(n): return n is Monster)[0]
	var hp := m.hp
	f._srv_bonk(m.get_path(), Vector3.ZERO)
	check_eq(m.hp, hp - w.damage, "weapon damage")
	check_eq(f.weapon_uses, w.durability - 1, "durability used")
	f.weapon_uses = 1
	f._srv_bonk(m.get_path(), Vector3.ZERO)
	check_eq(f.weapon_id, "", "weapon broke")
	await _teardown()


func test_shop_sells_tier1_and_2_for_coins() -> void:
	var f := await _sandbox()
	await physics_frames(5)
	var shop: ShopBeast = main.monsters.get_node("ShopBeast")
	check(shop != null, "the Wandering Shop is in the dungeon")
	f.global_position = shop.global_position + Vector3(1.5, 0, 0)
	await physics_frames(2)
	for w in shop.stock():
		check(w.tier <= 2, "shop stock tier")
	Game.coins[1] = 0
	check_eq(shop.server_buy(1, "sword"), "not enough coins")
	Game.add_coins(1, 20)
	check_eq(shop.server_buy(1, "minigun"), "not for sale", "tier 3 only from chests")
	check_eq(shop.server_buy(1, "heavy_crossbow"), "")
	check_eq(f.weapon_id, "heavy_crossbow")
	check_eq(Game.coins_of(1), 20 - Tuning.weapon_def("heavy_crossbow").price)
	await _teardown()


func test_shop_follows_the_group() -> void:
	var f := await _sandbox(12)
	var lvl: DungeonLevel = main.level
	var shop: ShopBeast = main.monsters.get_node("ShopBeast")
	var target := lvl.rooms[lvl.layout.main_path[2]].global_position + Vector3.UP * 0.3
	f.global_position = target
	await TestHelpers.wait_nav_ready(self, lvl.get_world_3d().navigation_map, target)
	await physics_frames(600)
	var d := shop.global_position.distance_to(f.global_position)
	check(d < shop.def.follow_distance + 6.0, "shop caught up with the group (%.1f m away)" % d)
	await _teardown()


func test_natural_spawns_ahead_and_capped() -> void:
	var f := await _sandbox(5)
	Game.state = &"RUN"
	Game.boss_id = 99
	var lvl: DungeonLevel = main.level
	f.global_position = lvl.rooms[0].global_position
	await physics_frames(2)
	var table := Tuning.spawn_table(1)
	var cap: int = main.natural_spawner.cap()
	var spawned := 0
	for i in cap + 3:
		var p: Vector3 = main.natural_spawner.try_spawn(table)
		await physics_frames(1)
		if p != Vector3.INF:
			spawned += 1
			var r := lvl.room_at(p)
			check(r != null and r.main_path_index > 0, "spawned ahead on the main path")
			check(r != lvl.room_at(f.global_position), "not in the Hero's room")
	check(spawned >= 1, "natural spawns happen")
	check(main.natural_spawner.alive_natural() <= cap, "capped at %d" % cap)
	await _teardown()


func test_hero_bot_walks_the_main_path() -> void:
	var f := await _sandbox(31)
	var lvl: DungeonLevel = main.level
	f.get_node("PlayerInput").queue_free()
	var bot := HeroBot.new()
	f.add_child(bot)
	await TestHelpers.wait_nav_ready(self, lvl.get_world_3d().navigation_map, f.global_position)
	var best := 0
	for i in 60 * 40:
		await tree.physics_frame
		if i % 30 == 0:
			var r := lvl.room_at(f.global_position)
			if r:
				best = maxi(best, r.main_path_index)
			if best >= 3:
				break
	check(best >= 3, "bot reached main path room %d" % best)
	await _teardown()
