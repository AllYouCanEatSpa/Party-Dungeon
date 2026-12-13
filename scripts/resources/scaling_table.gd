class_name ScalingTable
extends Resource
## Per-Hero-count numbers (GDD §12). Index = number of Heroes (players minus the Boss).
## Arrays hold values for 2, 3, 4, 5 Heroes; other counts clamp to the nearest.

const MIN_HEROES := 2

@export var zone1_rooms: PackedInt32Array = [3, 4, 4, 5]
@export var zone2_rooms: PackedInt32Array = [3, 3, 4, 5]
@export var branches: PackedInt32Array = [1, 2, 2, 3]
## Weapon chests outside Treasure Nooks (every Nook always has one)
@export var extra_chests: PackedInt32Array = [2, 2, 3, 3]
## Most naturally spawned monsters alive at once
@export var natural_cap: PackedInt32Array = [3, 4, 5, 6]
@export var eggs: PackedInt32Array = [6, 8, 10, 12]
@export var boss_health: PackedInt32Array = [8, 10, 12, 14]
@export var doom_clock_seconds: PackedInt32Array = [600, 660, 720, 780]


func pick(arr: PackedInt32Array, heroes: int) -> int:
	var i := clampi(heroes - MIN_HEROES, 0, arr.size() - 1)
	return arr[i]
