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
