class_name GrayBox
## Helpers for building gray-box geometry from code: static boxes, lights, environment.

const FLOOR := Color(0.55, 0.55, 0.6)
const WALL := Color(0.4, 0.4, 0.46)
const PROP := Color(0.75, 0.6, 0.35)
const HAZARD := Color(0.85, 0.3, 0.25)

static var _mat_cache: Dictionary = {}


static func material(color: Color) -> StandardMaterial3D:
	if not _mat_cache.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		_mat_cache[color] = m
	return _mat_cache[color]


## Adds a StaticBody3D box. Returns the body.
static func box(parent: Node, box_name: String, size: Vector3, pos: Vector3, color: Color = WALL) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = material(color)
	body.add_child(mi)
	parent.add_child(body)
	return body


static func add_default_lighting(parent: Node) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = bool(Settings.value("graphics", "shadows"))
	sun.add_to_group(&"shadow_lights")
	parent.add_child(sun)
	var env := WorldEnvironment.new()
	env.name = "Environment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.18, 0.16, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	env.environment = e
	parent.add_child(env)
