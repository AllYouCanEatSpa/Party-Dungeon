class_name Playground
extends Node3D
## Phase 1 gray-box playground: ramps, gaps, a swinging log, a bounce pad and crates.

const SPAWN := Vector3(0, 0.2, 6)

var log_hazard: SwingingLog
var bounce_pad: BouncePad


func _ready() -> void:
	GrayBox.add_default_lighting(self)
	# Main floor and a lower pit floor (fall into a gap and climb back out)
	GrayBox.box(self, "Floor", Vector3(30, 0.5, 24), Vector3(0, -0.25, 4), GrayBox.FLOOR)
	GrayBox.box(self, "PitFloor", Vector3(30, 0.5, 14), Vector3(0, -3.25, -15), Color(0.35, 0.33, 0.4))
	GrayBox.box(self, "PitStairs", Vector3(3, 3, 3), Vector3(-13, -1.5, -9.5), GrayBox.FLOOR)
	# Islands across the gap
	GrayBox.box(self, "Island1", Vector3(3, 0.5, 3), Vector3(0, -0.25, -10.5), GrayBox.FLOOR)
	GrayBox.box(self, "Island2", Vector3(3, 0.5, 3), Vector3(0, -0.25, -15), GrayBox.FLOOR)
	GrayBox.box(self, "FarLedge", Vector3(30, 0.5, 4), Vector3(0, -0.25, -20), GrayBox.FLOOR)
	# Ramps up to a ledge
	var ramp := GrayBox.box(self, "Ramp", Vector3(3, 0.4, 7), Vector3(9, 1.1, 2), GrayBox.FLOOR)
	ramp.rotation_degrees.x = 20
	GrayBox.box(self, "Ledge", Vector3(6, 2.5, 5), Vector3(9, 1.25, -3.5), GrayBox.WALL)
	var steep := GrayBox.box(self, "SteepRamp", Vector3(3, 0.4, 5), Vector3(-9, 1.3, 2), GrayBox.FLOOR)
	steep.rotation_degrees.x = 32
	GrayBox.box(self, "HighLedge", Vector3(6, 2.8, 4), Vector3(-9, 1.4, -2.3), GrayBox.WALL)
	# Perimeter walls
	GrayBox.box(self, "WallS", Vector3(30, 3, 0.5), Vector3(0, 1.5, 16), GrayBox.WALL)
	GrayBox.box(self, "WallW", Vector3(0.5, 3, 40), Vector3(-15, 1.5, -2), GrayBox.WALL)
	GrayBox.box(self, "WallE", Vector3(0.5, 3, 40), Vector3(15, 1.5, -2), GrayBox.WALL)
	# Hazards
	log_hazard = SwingingLog.new()
	log_hazard.name = "SwingingLog"
	log_hazard.position = Vector3(0, 4.6, 0)
	log_hazard.rotation_degrees.y = 90
	add_child(log_hazard)
	GrayBox.box(self, "LogFrameL", Vector3(0.3, 4.6, 0.3), Vector3(-2, 2.3, 0), GrayBox.WALL)
	GrayBox.box(self, "LogFrameR", Vector3(0.3, 4.6, 0.3), Vector3(2, 2.3, 0), GrayBox.WALL)
	GrayBox.box(self, "LogFrameTop", Vector3(4.3, 0.3, 0.3), Vector3(0, 4.75, 0), GrayBox.WALL)
	bounce_pad = BouncePad.new()
	bounce_pad.name = "BouncePad"
	bounce_pad.position = Vector3(5, 0, 8)
	add_child(bounce_pad)


## Props are spawned by the host through Main's PropSpawner so they exist on every peer.
func prop_spawns() -> Array:
	var out: Array = []
	for i in 6:
		out.append({"name": "Crate%d" % i, "pos": Vector3(-6 + (i % 3) * 1.2, 0.5 + (i / 3) * 0.7, 9)})
	return out
