extends Node
## Loads the tuning Resources from res://data so every system reads numbers from one place.

const FUZZY_STATS_PATH := "res://data/fuzzy_stats.tres"
const SCALING_PATH := "res://data/scaling_table.tres"
const ROOMS_DIR := "res://data/rooms"
const TRAPS_DIR := "res://data/traps"
const MATCH_RULES_PATH := "res://data/match_rules.tres"

var fuzzy: FuzzyStats
var scaling: ScalingTable
## Sorted by resource path so every machine iterates them in the same order.
var room_defs: Array[RoomDef] = []
var match_rules: MatchRules
## Sorted by resource path
var trap_defs: Array[TrapDef] = []


func _ready() -> void:
	reload()


func reload() -> void:
	fuzzy = _load_or_default(FUZZY_STATS_PATH, FuzzyStats) as FuzzyStats
	scaling = _load_or_default(SCALING_PATH, ScalingTable) as ScalingTable
	room_defs = DungeonGenerator.load_room_defs(ROOMS_DIR)
	match_rules = _load_or_default(MATCH_RULES_PATH, MatchRules) as MatchRules
	trap_defs.clear()
	for r in load_dir(TRAPS_DIR):
		if r is TrapDef:
			trap_defs.append(r)


func trap_def(id: String) -> TrapDef:
	for t in trap_defs:
		if t.id == id:
			return t
	return null


## Generator trap pool built from the TrapDefs.
func trap_pool() -> Array:
	var out: Array = []
	for t in trap_defs:
		out.append({"id": t.id, "kinds": Array(t.socket_kinds), "weight": t.weight})
	return out


## Every .tres in a folder, sorted by path (export-safe: handles .remap).
static func load_dir(dir: String) -> Array:
	var out: Array = []
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for f in files:
		var n := f.trim_suffix(".remap")
		if n.ends_with(".tres"):
			var r := load(dir + "/" + n)
			if r:
				out.append(r)
	return out


static func _load_or_default(path: String, script: Script) -> Resource:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res != null:
			return res
	push_warning("Tuning: %s missing, using defaults" % path)
	return script.new()
