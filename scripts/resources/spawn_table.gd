class_name SpawnTable
extends Resource
## Natural monster spawns for one zone (data/spawns/zone_N.tres). These are separate
## from the Boss's eggs. The cap per Hero count lives in ScalingTable.natural_cap.

@export var zone: int = 1
@export var monster_ids: PackedStringArray = ["biter"]
@export var weights: PackedFloat32Array = [1.0]
## Seconds between spawn attempts
@export var interval: float = 14.0
## Spawn only this many rooms ahead of the leading Hero (and never in a room with Heroes)
@export var rooms_ahead: int = 2
@export var first_spawn_delay: float = 10.0
