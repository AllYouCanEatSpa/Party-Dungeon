class_name WeaponDef
extends Resource
## A weapon (data/weapons/*.tres). While held it replaces the Bonk.
## Against other Fuzzies a weapon still only knocks back.
## Tier 1 and 2 are sold by the shop for coins; tier 3 only comes from chests.

enum Shape { SWORD, HAMMER, SPEAR }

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
## Swings that hit something before the weapon breaks
@export var durability: int = 12
@export_range(1, 3) var tier: int = 1
## Shop price in coins (tiers 1 and 2)
@export var price: int = 5
## Weight among tier 3 weapons when a chest is opened
@export var chest_weight: float = 1.0
