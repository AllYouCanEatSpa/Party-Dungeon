extends Node
## Loads the tuning Resources from res://data so every system reads numbers from one place.

const FUZZY_STATS_PATH := "res://data/fuzzy_stats.tres"
const SCALING_PATH := "res://data/scaling_table.tres"
const ROOMS_DIR := "res://data/rooms"

var fuzzy: FuzzyStats
var scaling: ScalingTable
## Sorted by resource path so every machine iterates them in the same order.
var room_defs: Array[RoomDef] = []


func _ready() -> void:
	reload()


func reload() -> void:
	fuzzy = _load_or_default(FUZZY_STATS_PATH, FuzzyStats) as FuzzyStats
	scaling = _load_or_default(SCALING_PATH, ScalingTable) as ScalingTable
	room_defs = DungeonGenerator.load_room_defs(ROOMS_DIR)


static func _load_or_default(path: String, script: Script) -> Resource:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res != null:
			return res
	push_warning("Tuning: %s missing, using defaults" % path)
	return script.new()
