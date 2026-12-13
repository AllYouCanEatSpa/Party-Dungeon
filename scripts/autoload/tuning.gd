extends Node
## Loads the tuning Resources from res://data so every system reads numbers from one place.

const FUZZY_STATS_PATH := "res://data/fuzzy_stats.tres"

var fuzzy: FuzzyStats


func _ready() -> void:
	reload()


func reload() -> void:
	fuzzy = _load_or_default(FUZZY_STATS_PATH, FuzzyStats) as FuzzyStats


static func _load_or_default(path: String, script: Script) -> Resource:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res != null:
			return res
	push_warning("Tuning: %s missing, using defaults" % path)
	return script.new()
