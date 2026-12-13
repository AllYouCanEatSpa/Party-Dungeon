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
@export_group("Run")
## Seconds a revive takes is FuzzyStats.revive_time; this is how close the helper must be
@export var revive_range: float = 1.8
## Hearts a revived Hero gets back
@export var revive_hearts: int = 1
## Hearts a ghost gets when the Campfire brings it back
@export var campfire_hearts: int = 2
@export var gate_push_time: float = 3.0
@export var gate_push_range: float = 2.2
@export var gate_heroes_needed: int = 2
@export var ping_time: float = 4.0
@export_group("Ghosts")
## Energy orbs only ghosts can see, scattered per main-path room at the start of the Run
@export var ghost_orbs_per_room: int = 3
## Energy one orb gives
@export var ghost_orb_energy: int = 1
## Energy a healing spell costs (heals one heart on a living Hero)
@export var ghost_heal_cost: int = 2
@export var ghost_heal_range: float = 4.0
@export var ghost_heal_cooldown: float = 1.0
@export var ghost_energy_max: int = 10
@export_group("Voice")
## Lobby toggle: loud voices count as noise for Boss Sight
@export var voice_reveals: bool = true
## Mic RMS above this counts as noise
@export var voice_noise_threshold: float = 0.08
@export var voice_noise_scale: float = 2.5
@export_group("Throne")
@export var boss_form_scale: float = 1.6
@export var boss_bonk_damage: int = 1
@export var boss_hurt_invuln: float = 0.35
## Crown Toss: the crown flies out like a boomerang and comes back
@export var crown_toss_cooldown: float = 5.0
@export var crown_toss_range: float = 11.0
@export var crown_toss_speed: float = 15.0
@export var crown_toss_damage: int = 1
@export var crown_toss_knockback: float = 9.0
## Royal Stomp: a telegraphed shockwave around the Boss
@export var stomp_cooldown: float = 7.0
@export var stomp_windup: float = 0.7
@export var stomp_radius: float = 4.5
@export var stomp_damage: int = 1
@export var stomp_launch: float = 9.0
## Decree: a royal rule for a few seconds; Heroes who break it get zapped
@export var decree_cooldown: float = 16.0
@export var decree_time: float = 7.0
@export var decree_grace: float = 1.0
@export var decree_damage: int = 1
@export var decree_zap_interval: float = 1.5
## Tantrum at half health: faster Boss, faster abilities, arena traps go off on their own
@export var tantrum_speed_mult: float = 1.35
@export var tantrum_cooldown_mult: float = 0.6
@export var tantrum_trap_interval: float = 3.5
## Arena trap kind on the Throne Room sockets (socket 6 faces the dais and stays empty)
@export var arena_trap_id: String = "spike_floor"
## Eggs thrown in the Throne Room land this far in front of the Boss
@export var throne_egg_throw: float = 4.0
## Seconds of victory/defeat moment before the Results card
@export var finale_moment_time: float = 2.5
@export_group("Results")
@export var results_time: float = 25.0
@export var win_party_points: int = 3
@export var award_party_points: int = 1
@export_group("Boss")
@export var boss_emote_time: float = 2.0
@export var overseer_pan_speed: float = 22.0
@export var overseer_min_height: float = 10.0
@export var overseer_max_height: float = 70.0
