class_name GizmoDef
extends Resource
## A Hero gadget (data/gizmos/*.tres). Picked from the Gizmo rack in the Start room.

enum Effect { CORK, LANTERN, BROLLY, POGO, HUSH, SMOKE }

@export var id: String = ""
@export var display_name: String = ""
@export var effect: Effect = Effect.CORK
@export var uses: int = 2
## Cork: seconds an egg's timer stops. Lantern: seconds of reveal. Brolly, Pogo,
## Hush Hat, Smoke Puff: seconds the effect lasts.
@export var duration: float = 12.0
## Cork: reach. Lantern: reveal radius. Smoke Puff: cloud radius. Pogo: jump multiplier.
@export var radius: float = 2.0
@export var color: Color = Color(0.7, 0.5, 0.3)


const HINTS := {
	Effect.CORK: "stops a nearby egg's timer",
	Effect.LANTERN: "reveals eggs and traps nearby",
	Effect.BROLLY: "blocks spit, slows falls",
	Effect.POGO: "super jumps",
	Effect.HUSH: "no noise for the Boss to hear",
	Effect.SMOKE: "hide from the Boss's sight",
}


func hint() -> String:
	return HINTS.get(effect, "")
