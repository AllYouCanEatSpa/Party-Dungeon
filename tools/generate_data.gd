extends SceneTree
## Writes default tuning Resources into res://data for any that don't exist yet.
## Existing files are left alone so hand-tuned numbers are never overwritten.
##   godot --headless --path . -s res://tools/generate_data.gd [-- --force]

func _init() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	var made := 0
	for entry in _defaults():
		var path: String = entry[0]
		if FileAccess.file_exists(path) and not force:
			continue
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var err := write_resource(entry[1], path)
		if err != OK:
			push_error("could not save %s: %s" % [path, error_string(err)])
			quit(1)
			return
		made += 1
		print("wrote ", path)
	print("generate_data: %d written" % made)
	quit(0)


func _defaults() -> Array:
	var out: Array = []
	out.append(["res://data/fuzzy_stats.tres", FuzzyStats.new()])
	out.append(["res://data/scaling_table.tres", ScalingTable.new()])
	out.append(["res://data/match_rules.tres", MatchRules.new()])
	for t in _trap_defaults():
		out.append(["res://data/traps/%s.tres" % t.id, t])
	for e in _phase5_defaults():
		out.append(e)
	return out


func _trap_defaults() -> Array:
	var out: Array = []
	var spike := TrapDef.new()
	spike.id = "spike_floor"
	spike.display_name = "Spike Floor"
	spike.socket_kinds = ["floor"]
	spike.weight = 3.0
	spike.script_path = "res://scenes/traps/spike_floor_trap.gd"
	spike.telegraph_time = 0.9
	spike.active_time = 0.7
	spike.cooldown = 5.0
	spike.damage = 1
	spike.knockback = 2.0
	spike.lift = 7.0
	spike.sight_radius = 4.0
	spike.icon_color = Color(0.95, 0.35, 0.3)
	out.append(spike)
	var log := TrapDef.new()
	log.id = "swinging_log"
	log.display_name = "Swinging Log"
	log.socket_kinds = ["swing"]
	log.weight = 3.0
	log.script_path = "res://scenes/traps/swinging_log_trap.gd"
	log.telegraph_time = 1.0
	log.active_time = 2.8
	log.cooldown = 7.0
	log.damage = 1
	log.knockback = 13.0
	log.lift = 6.0
	log.sight_radius = 5.0
	log.icon_color = Color(0.75, 0.5, 0.25)
	out.append(log)
	var door := TrapDef.new()
	door.id = "trapdoor"
	door.display_name = "Trapdoor"
	door.socket_kinds = ["floor"]
	door.weight = 1.5
	door.script_path = "res://scenes/traps/trapdoor_trap.gd"
	door.telegraph_time = 0.7
	door.active_time = 1.2
	door.cooldown = 9.0
	door.damage = 1
	door.knockback = 0.0
	door.lift = 0.0
	door.sight_radius = 3.5
	door.icon_color = Color(0.5, 0.4, 0.9)
	out.append(door)
	# Phase 9 traps: [id, name, kinds, weight, script, telegraph, active, cooldown, damage, knockback, lift, sight, color]
	for t in [
		["arrow_wall", "Arrow Wall", ["wall"], 2.0, "arrow_wall_trap", 0.8, 0.45, 6.0, 1, 7.0, 2.0, 5.0, Color(0.9, 0.75, 0.3)],
		["slime_spill", "Slime Spill", ["floor"], 1.2, "slime_spill_trap", 0.7, 5.0, 9.0, 0, 0.0, 0.0, 4.0, Color(0.45, 0.9, 0.25)],
		["bounce_pad", "Bounce Pad", ["floor"], 1.2, "bounce_pad_trap", 0.6, 0.25, 5.0, 0, 3.0, 17.0, 3.5, Color(0.3, 0.85, 0.5)],
		["cage_drop", "Cage Drop", ["floor"], 1.0, "cage_drop_trap", 1.0, 6.0, 12.0, 0, 0.0, 0.0, 3.5, Color(0.6, 0.6, 0.7)],
	]:
		var d := TrapDef.new()
		d.id = t[0]
		d.display_name = t[1]
		d.socket_kinds = PackedStringArray(t[2])
		d.weight = t[3]
		d.script_path = "res://scenes/traps/%s.gd" % t[4]
		d.telegraph_time = t[5]
		d.active_time = t[6]
		d.cooldown = t[7]
		d.damage = t[8]
		d.knockback = t[9]
		d.lift = t[10]
		d.sight_radius = t[11]
		d.icon_color = t[12]
		out.append(d)
	return out


func _phase5_defaults() -> Array:
	var out: Array = []
	var biter_egg := EggDef.new()
	biter_egg.id = "biter_egg"
	biter_egg.display_name = "Biter Egg"
	biter_egg.monster_id = "biter"
	biter_egg.supply_share = 0.6
	biter_egg.hatch_time = 7.0
	biter_egg.hits_to_smash = 1
	biter_egg.spot_color = Color(0.4, 0.75, 0.3)
	out.append(["res://data/eggs/biter_egg.tres", biter_egg])
	var brute_egg := EggDef.new()
	brute_egg.id = "brute_egg"
	brute_egg.display_name = "Brute Egg"
	brute_egg.monster_id = "brute"
	brute_egg.supply_share = 0.4
	brute_egg.hatch_time = 10.0
	brute_egg.hits_to_smash = 3
	brute_egg.size = 0.75
	brute_egg.spot_color = Color(0.8, 0.35, 0.3)
	out.append(["res://data/eggs/brute_egg.tres", brute_egg])
	var spitter_egg := EggDef.new()
	spitter_egg.id = "spitter_egg"
	spitter_egg.display_name = "Spitter Egg"
	spitter_egg.monster_id = "spitter"
	spitter_egg.supply_share = 0.3
	spitter_egg.hatch_time = 8.0
	spitter_egg.hits_to_smash = 2
	spitter_egg.size = 0.6
	spitter_egg.color = Color(0.85, 0.9, 0.7)
	spitter_egg.spot_color = Color(0.6, 0.95, 0.2)
	out.append(["res://data/eggs/spitter_egg.tres", spitter_egg])
	var golden := EggDef.new()
	golden.id = "golden_egg"
	golden.display_name = "Golden Egg"
	golden.monster_id = "chonk"
	golden.supply_share = 0.12
	golden.hatch_time = 14.0
	golden.hits_to_smash = 5
	golden.size = 0.95
	golden.color = Color(1.0, 0.82, 0.25)
	golden.spot_color = Color(1.0, 0.95, 0.6)
	golden.smash_coins = 8
	golden.sight_radius = 4.0
	out.append(["res://data/eggs/golden_egg.tres", golden])
	var spitter := MonsterDef.new()
	spitter.id = "spitter"
	spitter.display_name = "Spitter"
	spitter.hp = 2
	spitter.speed = 3.6
	spitter.radius = 0.32
	spitter.height = 0.8
	spitter.color = Color(0.6, 0.9, 0.3)
	spitter.aggro_range = 11.0
	spitter.give_up_range = 18.0
	spitter.attack_range = 9.0
	spitter.attack_windup = 0.6
	spitter.attack_cooldown = 2.2
	spitter.damage = 1
	spitter.knockback = 4.0
	spitter.ranged = true
	spitter.spit_speed = 11.0
	spitter.keep_away = 4.0
	spitter.coins_min = 1
	spitter.coins_max = 3
	out.append(["res://data/monsters/spitter.tres", spitter])
	var chonk := MonsterDef.new()
	chonk.id = "chonk"
	chonk.display_name = "Chonk"
	chonk.hp = 14
	chonk.speed = 2.2
	chonk.radius = 0.95
	chonk.height = 2.0
	chonk.color = Color(0.95, 0.75, 0.25)
	chonk.aggro_range = 9.0
	chonk.attack_range = 2.2
	chonk.attack_windup = 1.0
	chonk.attack_cooldown = 2.4
	chonk.damage = 2
	chonk.knockback = 15.0
	chonk.lift = 7.0
	chonk.stagger_time = 0.2
	chonk.knockback_taken_mult = 0.1
	chonk.coins_min = 8
	chonk.coins_max = 12
	out.append(["res://data/monsters/chonk.tres", chonk])

	var biter := MonsterDef.new()
	biter.id = "biter"
	biter.display_name = "Biter"
	biter.hp = 2
	biter.speed = 5.0
	biter.radius = 0.3
	biter.height = 0.6
	biter.color = Color(0.4, 0.75, 0.3)
	biter.attack_range = 1.0
	biter.attack_windup = 0.35
	biter.attack_cooldown = 1.0
	biter.damage = 1
	biter.knockback = 4.0
	biter.coins_min = 1
	biter.coins_max = 2
	out.append(["res://data/monsters/biter.tres", biter])
	var brute := MonsterDef.new()
	brute.id = "brute"
	brute.display_name = "Brute"
	brute.hp = 6
	brute.speed = 2.6
	brute.radius = 0.6
	brute.height = 1.6
	brute.color = Color(0.8, 0.35, 0.3)
	brute.aggro_range = 8.0
	brute.attack_range = 1.6
	brute.attack_windup = 0.8
	brute.attack_cooldown = 2.0
	brute.damage = 1
	brute.knockback = 11.0
	brute.lift = 5.0
	brute.stagger_time = 0.35
	brute.knockback_taken_mult = 0.35
	brute.coins_min = 3
	brute.coins_max = 6
	out.append(["res://data/monsters/brute.tres", brute])

	var weapons := [
		# id, name, shape, color, tier, price, damage, reach, radius, cooldown, knockback, lift, durability, chest_weight
		["sword", "Sword", WeaponDef.Shape.SWORD, Color(0.75, 0.8, 0.9), 1, 5, 1, 1.3, 0.85, 0.32, 7.0, 3.0, 16, 0.0],
		["dagger", "Dagger", WeaponDef.Shape.DAGGER, Color(0.85, 0.85, 0.95), 1, 4, 1, 0.9, 0.6, 0.16, 4.5, 2.0, 22, 0.0],
		["bow", "Bow", WeaponDef.Shape.BOW, Color(0.65, 0.45, 0.25), 1, 6, 1, 0.0, 0.0, 0.55, 5.0, 1.5, 16, 0.0],
		["heavy_crossbow", "Heavy Crossbow", WeaponDef.Shape.CROSSBOW, Color(0.45, 0.35, 0.3), 2, 14, 3, 0.0, 0.0, 1.1, 14.0, 4.0, 10, 0.0],
		["repeater_crossbow", "Repeater Crossbow", WeaponDef.Shape.CROSSBOW, Color(0.55, 0.5, 0.45), 2, 12, 2, 0.0, 0.0, 0.42, 8.0, 2.5, 16, 0.0],
		["rocket_pods", "Rocket Pods", WeaponDef.Shape.ROCKET_POD, Color(0.4, 0.5, 0.35), 3, 0, 4, 0.0, 0.0, 0.9, 16.0, 7.0, 8, 1.0],
		["machine_gun", "Machine Gun", WeaponDef.Shape.MACHINE_GUN, Color(0.3, 0.3, 0.32), 3, 0, 1, 0.0, 0.0, 0.1, 3.0, 0.5, 90, 1.0],
		["shotgun", "Shotgun", WeaponDef.Shape.SHOTGUN, Color(0.4, 0.3, 0.25), 3, 0, 1, 0.0, 0.0, 0.85, 4.0, 1.0, 12, 1.0],
		["minigun", "Minigun", WeaponDef.Shape.MINIGUN, Color(0.35, 0.35, 0.4), 3, 0, 1, 0.0, 0.0, 0.05, 2.0, 0.3, 200, 0.7],
	]
	# id: attack, speed, gravity, life, pellets, spread, auto, homing_turn, lock_range, blast, size
	var ranged := {
		"bow": [22.0, 7.0, 1.6, 1, 1.0, false, 0.0, 0.0, 0.0, 0.07],
		"heavy_crossbow": [40.0, 2.0, 1.2, 1, 0.0, false, 0.0, 0.0, 0.0, 0.09],
		"repeater_crossbow": [32.0, 3.0, 1.2, 1, 2.0, false, 0.0, 0.0, 0.0, 0.07],
		"rocket_pods": [15.0, 0.0, 3.0, 2, 8.0, false, 5.0, 22.0, 2.8, 0.14],
		"machine_gun": [48.0, 0.0, 0.8, 1, 3.0, true, 0.0, 0.0, 0.0, 0.05],
		"shotgun": [36.0, 0.0, 0.32, 7, 13.0, false, 0.0, 0.0, 0.0, 0.05],
		"minigun": [50.0, 0.0, 0.8, 1, 6.0, true, 0.0, 0.0, 0.0, 0.05],
	}
	for w in weapons:
		var d := WeaponDef.new()
		d.id = w[0]
		d.display_name = w[1]
		d.shape = w[2]
		d.color = w[3]
		d.tier = w[4]
		d.price = w[5]
		d.damage = w[6]
		d.reach = w[7]
		d.radius = w[8]
		d.cooldown = w[9]
		d.knockback = w[10]
		d.lift = w[11]
		d.durability = w[12]
		d.chest_weight = w[13]
		if ranged.has(d.id):
			var r: Array = ranged[d.id]
			d.attack = WeaponDef.Attack.PROJECTILE
			d.projectile_speed = r[0]
			d.projectile_gravity = r[1]
			d.projectile_life = r[2]
			d.pellets = r[3]
			d.spread_deg = r[4]
			d.auto_fire = r[5]
			d.homing_turn = r[6]
			d.lock_range = r[7]
			d.blast_radius = r[8]
			d.projectile_size = r[9]
		out.append(["res://data/weapons/%s.tres" % d.id, d])
	out.append(["res://data/shop.tres", ShopDef.new()])
	var cork := GizmoDef.new()
	cork.id = "cork"
	cork.display_name = "Cork"
	cork.effect = GizmoDef.Effect.CORK
	cork.uses = 3
	cork.duration = 15.0
	cork.radius = 2.2
	cork.color = Color(0.75, 0.55, 0.3)
	out.append(["res://data/gizmos/cork.tres", cork])
	var lantern := GizmoDef.new()
	lantern.id = "lantern"
	lantern.display_name = "Lantern"
	lantern.effect = GizmoDef.Effect.LANTERN
	lantern.uses = 2
	lantern.duration = 10.0
	lantern.radius = 18.0
	lantern.color = Color(1.0, 0.85, 0.4)
	out.append(["res://data/gizmos/lantern.tres", lantern])
	# [id, name, effect, uses, duration, radius, color]
	for g in [
		["brolly", "Brolly", GizmoDef.Effect.BROLLY, 3, 6.0, 0.0, Color(0.95, 0.3, 0.4)],
		["pogo", "Pogo", GizmoDef.Effect.POGO, 3, 6.0, 1.8, Color(0.4, 0.8, 1.0)],
		["hush_hat", "Hush Hat", GizmoDef.Effect.HUSH, 2, 12.0, 0.0, Color(0.35, 0.3, 0.5)],
		["smoke_puff", "Smoke Puff", GizmoDef.Effect.SMOKE, 2, 8.0, 3.2, Color(0.75, 0.75, 0.8)],
	]:
		var gd := GizmoDef.new()
		gd.id = g[0]
		gd.display_name = g[1]
		gd.effect = g[2]
		gd.uses = g[3]
		gd.duration = g[4]
		gd.radius = g[5]
		gd.color = g[6]
		out.append(["res://data/gizmos/%s.tres" % gd.id, gd])

	var z1 := SpawnTable.new()
	z1.zone = 1
	z1.monster_ids = ["biter"]
	z1.weights = [1.0]
	z1.interval = 16.0
	out.append(["res://data/spawns/zone_1.tres", z1])
	var z2 := SpawnTable.new()
	z2.zone = 2
	z2.monster_ids = ["biter", "brute", "spitter"]
	z2.weights = [3.0, 1.0, 1.5]
	z2.interval = 12.0
	out.append(["res://data/spawns/zone_2.tres", z2])
	return out


## Like ResourceSaver.save, but writes every exported value (even defaults) so the
## .tres file shows all tunable numbers. Nested sub-resources fall back to ResourceSaver.
static func write_resource(res: Resource, path: String) -> Error:
	var script: Script = res.get_script()
	var lines: PackedStringArray = []
	var has_subresource := false
	for p in res.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (p.usage & PROPERTY_USAGE_STORAGE):
			continue
		var v: Variant = res.get(p.name)
		if v is Object or (v is Array and _array_has_objects(v)) or v is Dictionary:
			has_subresource = true
			break
		lines.append("%s = %s" % [p.name, var_to_str(v)])
	if has_subresource:
		return ResourceSaver.save(res, path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_line('[gd_resource type="Resource" script_class="%s" format=3]' % script.get_global_name())
	f.store_line("")
	f.store_line('[ext_resource type="Script" path="%s" id="1"]' % script.resource_path)
	f.store_line("")
	f.store_line("[resource]")
	f.store_line('script = ExtResource("1")')
	for l in lines:
		f.store_line(l)
	return OK


static func _array_has_objects(a: Array) -> bool:
	for x in a:
		if x is Object:
			return true
	return false
