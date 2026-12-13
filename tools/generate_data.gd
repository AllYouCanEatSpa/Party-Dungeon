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
