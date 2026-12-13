class_name GizmoDef
extends Resource
## A Hero gadget (data/gizmos/*.tres). Picked from the Gizmo rack in the Start room.

enum Effect { CORK, LANTERN }

@export var id: String = ""
@export var display_name: String = ""
@export var effect: Effect = Effect.CORK
@export var uses: int = 2
## Cork: seconds an egg's timer stops. Lantern: seconds of reveal.
@export var duration: float = 12.0
## Cork: reach. Lantern: reveal radius.
@export var radius: float = 2.0
@export var color: Color = Color(0.7, 0.5, 0.3)
