class_name EggDef
extends Resource
## A Boss egg (data/eggs/*.tres).

@export var id: String = ""
@export var display_name: String = ""
@export var monster_id: String = ""
## Share of the Boss's egg supply (normalized across all EggDefs)
@export var supply_share: float = 1.0
@export var hatch_time: float = 8.0
@export var hits_to_smash: int = 1
@export var size: float = 0.55
## Coins that burst out when Heroes smash it (the Golden Egg)
@export var smash_coins: int = 0
@export var color: Color = Color(0.9, 0.85, 0.7)
@export var spot_color: Color = Color(0.5, 0.3, 0.6)
## Boss sees Heroes within this radius of an unhatched egg
@export var sight_radius: float = 3.0
## Minimum distance from every Hero when the Boss drops it
@export var min_hero_distance: float = 3.0
