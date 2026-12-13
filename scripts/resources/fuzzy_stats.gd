class_name FuzzyStats
extends Resource
## Every number that drives a Fuzzy. Edit data/fuzzy_stats.tres, never the code.

@export_group("Body")
@export var height: float = 1.32
@export var radius: float = 0.42

@export_group("Movement")
@export var walk_speed: float = 4.5
@export var sprint_speed: float = 7.5
@export var ground_accel: float = 32.0
@export var air_accel: float = 9.0
@export var turn_speed: float = 14.0
@export var gravity: float = 22.0
@export var jump_velocity: float = 7.2
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var carry_speed_mult: float = 0.75

@export_group("Stamina")
@export var stamina_max: float = 3.0
@export var stamina_drain_per_sec: float = 1.0
@export var stamina_regen_per_sec: float = 0.9
@export var stamina_regen_delay: float = 0.6
## After running dry, sprint is locked until stamina refills to this fraction.
@export_range(0.0, 1.0) var stamina_unlock_fraction: float = 0.35

@export_group("Bonk")
@export var bonk_cooldown: float = 0.45
@export var bonk_reach: float = 0.9
@export var bonk_radius: float = 0.65
@export var bonk_knockback: float = 6.0
@export var bonk_lift: float = 3.0
@export var bonk_prop_impulse: float = 4.0

@export_group("Grab & Throw")
@export var grab_reach: float = 0.9
@export var grab_radius: float = 0.7
@export var hold_height: float = 0.45
@export var throw_speed: float = 10.0
@export var throw_lift: float = 4.5
@export var drop_speed: float = 2.0

@export_group("Health")
@export var hearts: int = 3
@export var hurt_invuln_time: float = 0.8
## Knockback impulses at or above this strength send the Fuzzy tumbling.
@export var tumble_threshold: float = 8.5
@export var tumble_min_time: float = 0.6
@export var tumble_spin_speed: float = 14.0
@export var tumble_ground_friction: float = 10.0
@export var getup_time: float = 0.45

@export_group("Downed")
@export var downed_crawl_speed: float = 1.1
@export var revive_time: float = 3.0
@export var bleed_out_time: float = 25.0
