class_name MonsterDef
extends Resource
## A monster (data/monsters/*.tres).

@export var id: String = ""
@export var display_name: String = ""
@export var hp: int = 2
@export var speed: float = 4.0
@export var radius: float = 0.35
@export var height: float = 0.7
@export var color: Color = Color(0.4, 0.8, 0.3)
@export_group("Senses")
@export var aggro_range: float = 9.0
@export var give_up_range: float = 16.0
@export var sight_radius: float = 5.0
@export_group("Attack")
@export var attack_range: float = 1.2
@export var attack_windup: float = 0.45
@export var attack_cooldown: float = 1.2
@export var damage: int = 1
@export var knockback: float = 5.0
@export var lift: float = 3.0
## Spitters: lob globs from range instead of biting, and back off when crowded
@export var ranged: bool = false
@export var spit_speed: float = 11.0
@export var keep_away: float = 0.0
@export_group("Stagger")
@export var stagger_time: float = 0.6
@export var knockback_taken_mult: float = 1.0
@export_group("Drops")
@export var coins_min: int = 1
@export var coins_max: int = 3
