class_name MatchRules
extends Resource
## Match flow timings and rules (data/match_rules.tres).

enum CrownMode { ROTATE, RANDOM, VOLUNTEER, UNDERDOG }

@export var crown_mode: CrownMode = CrownMode.ROTATE
@export var crowning_time: float = 6.5
@export var roulette_spins: int = 14
@export var boss_prep_time: float = 30.0
@export_group("Boss Sight")
@export var sight_update_interval: float = 0.2
@export var last_known_fade_time: float = 6.0
@export var noise_reveal_time: float = 0.8
@export var gaze_sync_interval: float = 0.2
@export_group("Boss")
@export var boss_emote_time: float = 2.0
@export var overseer_pan_speed: float = 22.0
@export var overseer_min_height: float = 10.0
@export var overseer_max_height: float = 70.0
