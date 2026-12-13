class_name WeaponDef
extends Resource
## A weapon (data/weapons/*.tres). While held it replaces the Bonk.
## Against other Fuzzies a weapon still only knocks back.
## Tier 1 and 2 are sold by the shop for coins; tier 3 only comes from chests.
##   Tier 1: swords, daggers, bows.  Tier 2: heavy crossbows.
##   Tier 3: lock-on rocket pods, machine guns, shotguns, the minigun.

enum Shape { SWORD, HAMMER, SPEAR, DAGGER, BOW, CROSSBOW, ROCKET_POD, MACHINE_GUN, SHOTGUN, MINIGUN }
enum Attack { MELEE, PROJECTILE }

@export var id: String = ""
@export var display_name: String = ""
@export var shape: Shape = Shape.SWORD
@export var color: Color = Color(0.4, 0.7, 1.0)
@export var damage: int = 1
@export var reach: float = 1.1
@export var radius: float = 0.8
@export var cooldown: float = 0.4
@export var knockback: float = 7.0
@export var lift: float = 3.0
## Melee: swings that hit something before the weapon breaks. Ranged: ammo (shots).
@export var durability: int = 12
@export_group("Ranged")
@export var attack: Attack = Attack.MELEE
@export var projectile_speed: float = 25.0
## Downward pull (arrows drop, bullets don't)
@export var projectile_gravity: float = 0.0
## Seconds before a shot fizzles
@export var projectile_life: float = 1.5
## Shots per trigger pull (shotgun pellets)
@export var pellets: int = 1
@export var spread_deg: float = 0.0
## Hold the button to keep firing
@export var auto_fire: bool = false
## Lock-on: radians per second the shot can turn toward its target (0 = no homing)
@export var homing_turn: float = 0.0
@export var lock_range: float = 0.0
@export var lock_cone_deg: float = 45.0
## Explodes on impact, hurting everything bad in this radius (0 = single hit)
@export var blast_radius: float = 0.0
@export var projectile_size: float = 0.08


func is_ranged() -> bool:
	return attack == Attack.PROJECTILE
@export_range(1, 3) var tier: int = 1
## Shop price in coins (tiers 1 and 2)
@export var price: int = 5
## Weight among tier 3 weapons when a chest is opened
@export var chest_weight: float = 1.0
