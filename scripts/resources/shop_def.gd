class_name ShopDef
extends Resource
## The shop: an invincible biomechanical beast that follows the Hero group, with the
## witch shopkeeper riding on top (data/shop.tres).

@export var display_name: String = "The Wandering Shop"
@export var keeper_name: String = "Hexa"
## Tiers the shop sells
@export var sells_tiers: PackedInt32Array = [1, 2]
@export_group("Following")
@export var follow_distance: float = 6.0
@export var speed: float = 5.5
## If the group gets this far ahead, the beast catches up through a shortcut (teleport)
@export var catch_up_distance: float = 30.0
@export var interact_range: float = 3.2
@export var stride_bob: float = 0.15
