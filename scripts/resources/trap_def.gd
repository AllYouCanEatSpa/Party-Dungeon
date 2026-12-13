class_name TrapDef
extends Resource
## One Boss trap type. Every number a trap uses lives here (data/traps/*.tres).

@export var id: String = ""
@export var display_name: String = ""
## Socket kinds this trap can sit on: floor, swing, wall
@export var socket_kinds: PackedStringArray = ["floor"]
## Generator weight when assigning traps to sockets
@export var weight: float = 1.0
@export var script_path: String = ""
@export_group("Timing")
@export var telegraph_time: float = 0.8
@export var active_time: float = 0.6
@export var cooldown: float = 6.0
@export_group("Hit")
@export var damage: int = 1
@export var knockback: float = 4.0
@export var lift: float = 6.0
@export_group("Boss")
## A READY trap lets the Boss see Heroes within this radius
@export var sight_radius: float = 4.0
@export var icon_color: Color = Color(1, 0.4, 0.3)
