extends Node3D
## Gray-box test room: a floor, four walls and a light. Used by Phase 0 and as a fallback level.

@export var size := Vector2(16, 16)
@export var wall_height := 3.0


func _ready() -> void:
	GrayBox.box(self, "Floor", Vector3(size.x, 0.5, size.y), Vector3(0, -0.25, 0), GrayBox.FLOOR)
	var h := wall_height
	GrayBox.box(self, "WallN", Vector3(size.x, h, 0.5), Vector3(0, h / 2, -size.y / 2), GrayBox.WALL)
	GrayBox.box(self, "WallS", Vector3(size.x, h, 0.5), Vector3(0, h / 2, size.y / 2), GrayBox.WALL)
	GrayBox.box(self, "WallW", Vector3(0.5, h, size.y), Vector3(-size.x / 2, h / 2, 0), GrayBox.WALL)
	GrayBox.box(self, "WallE", Vector3(0.5, h, size.y), Vector3(size.x / 2, h / 2, 0), GrayBox.WALL)
	GrayBox.add_default_lighting(self)
