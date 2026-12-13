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
		["foam_sword", "Foam Sword", WeaponDef.Shape.SWORD, Color(0.4, 0.7, 1.0), 1, 5, 1, 1.2, 0.8, 0.3, 7.0, 3.0, 16, 0.0],
		["noodle_spear", "Noodle Spear", WeaponDef.Shape.SPEAR, Color(0.5, 1.0, 0.5), 1, 6, 1, 2.0, 0.6, 0.45, 6.0, 3.0, 14, 0.0],
		["squeaky_hammer", "Squeaky Hammer", WeaponDef.Shape.HAMMER, Color(1.0, 0.5, 0.6), 2, 12, 2, 1.0, 1.0, 0.75, 12.0, 6.0, 12, 0.0],
		["bonk_mace", "Bonk Mace", WeaponDef.Shape.HAMMER, Color(0.75, 0.55, 1.0), 2, 14, 2, 1.3, 0.9, 0.55, 9.0, 4.0, 14, 0.0],
		["thunder_mallet", "Thunder Mallet", WeaponDef.Shape.HAMMER, Color(1.0, 0.9, 0.2), 3, 0, 4, 1.2, 1.3, 0.8, 16.0, 7.0, 10, 1.0],
		["glitter_glaive", "Glitter Glaive", WeaponDef.Shape.SPEAR, Color(1.0, 0.6, 1.0), 3, 0, 3, 2.4, 0.9, 0.4, 9.0, 4.0, 18, 1.0],
	]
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

	var z1 := SpawnTable.new()
	z1.zone = 1
	z1.monster_ids = ["biter"]
	z1.weights = [1.0]
	z1.interval = 16.0
	out.append(["res://data/spawns/zone_1.tres", z1])
	var z2 := SpawnTable.new()
	z2.zone = 2
	z2.monster_ids = ["biter", "brute"]
	z2.weights = [3.0, 1.0]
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
