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


## Adds a StaticBody3D box. Returns the body. `surface` picks a texture from Surfaces
## ("tiles", "bricks", "planks", "grass", ...); empty keeps a plain colour.
static func box(parent: Node, box_name: String, size: Vector3, pos: Vector3, color: Color = WALL, surface: String = "") -> StaticBody3D:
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
	mi.material_override = Surfaces.material(surface, color) if surface != "" else material(color)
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
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.glow_hdr_threshold = 1.2
	env.environment = e
	parent.add_child(env)


## Daylight for outdoor levels (the playground): a soft blue sky with a warm sun,
## sky-tinted ambient light and a little distance haze.
static func add_outdoor_lighting(parent: Node) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.15
	sun.shadow_enabled = bool(Settings.value("graphics", "shadows"))
	sun.directional_shadow_max_distance = 60.0
	sun.add_to_group(&"shadow_lights")
	parent.add_child(sun)
	var env := WorldEnvironment.new()
	env.name = "Environment"
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.55, 0.9)
	sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.93)
	sky_mat.ground_horizon_color = Color(0.6, 0.66, 0.6)
	sky_mat.ground_bottom_color = Color(0.25, 0.3, 0.22)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	# a neutral fill so walls in shade read as brick, not blue-gray
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.78, 0.8)
	e.ambient_light_energy = 0.75
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.7, 0.8, 0.92)
	e.fog_density = 0.004
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.3
	env.environment = e
	parent.add_child(env)
