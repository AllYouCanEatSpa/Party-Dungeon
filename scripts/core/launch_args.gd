class_name LaunchArgs
## Command-line flags for multi-instance testing (plan §2.9). Pass them after `--`:
##   godot --path . -- --host --name=Ana --autostart=3
##   godot --path . -- --join=127.0.0.1 --name=Bo --autoready
## Flags: --host, --join[=addr], --port=N, --name=X, --color=#hex, --seed=N, --boss,
##        --autostart=N (host starts once N players are in), --autoready,
##        --bot (a bot drives this player's Fuzzy), --scenario=name, --quit-after-session=sec

static var _cache: Dictionary = {}
static var _parsed := false


static func all() -> Dictionary:
	if not _parsed:
		_cache = parse(OS.get_cmdline_user_args())
		_parsed = true
	return _cache


static func parse(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if not a.begins_with("--"):
			continue
		var kv := a.substr(2).split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


static func has(flag: String) -> bool:
	return all().has(flag)


static func get_str(flag: String, default: String = "") -> String:
	var v: Variant = all().get(flag, default)
	return default if v is bool else str(v)


static func get_int(flag: String, default: int = 0) -> int:
	var v: Variant = all().get(flag, null)
	return default if v == null or v is bool else int(v)


## For tests: override the parsed flags.
static func set_for_test(flags: Dictionary) -> void:
	_cache = flags
	_parsed = true
