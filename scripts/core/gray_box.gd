class_name GrayBox
## Helpers for building level geometry from code: static boxes, lights, environment.
## (The name is historical: boxes now come out textured, see Art.)

const FLOOR := Color(0.55, 0.55, 0.6)
const WALL := Color(0.4, 0.4, 0.46)
const PROP := Color(0.75, 0.6, 0.35)
const HAZARD := Color(0.85, 0.3, 0.25)


## A smooth painted material in this colour (characters, props, small parts).
static func material(color: Color) -> StandardMaterial3D:
	return Art.paint(color)


## Which texture a box gets when the caller only gave a colour.
static func kind_for(size: Vector3, color: Color) -> StringName:
	if color == PROP:
		return &"wood"
	if color == WALL:
		return &"stone_wall"
	if color == FLOOR:
		return &"stone_floor"
	return &"stone_floor" if size.y <= 0.7 and maxf(size.x, size.z) >= 2.0 else &"stone_wall"


## Adds a StaticBody3D box. Returns the body (children: 0 = collision, 1 = mesh).
## `kind` is an Art texture kind; left empty it is picked from the colour and shape.
static func box(parent: Node, box_name: String, size: Vector3, pos: Vector3, color: Color = WALL, kind: StringName = &"") -> StaticBody3D:
	kind = Surfaces.ALIAS.get(String(kind), kind)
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
	if kind == &"":
		kind = kind_for(size, color)
	var tint := Color.WHITE if color in [FLOOR, WALL, PROP] else Art.hue_tint(color)
	Art.tag(mi, kind, tint)
	body.add_child(mi)
	parent.add_child(body)
	return body


## Looks for add_default_lighting(): a bright courtyard day, and the moody dungeon night.
const DAY := {
	"sky_top": Color(0.25, 0.45, 0.85), "sky_horizon": Color(0.75, 0.85, 0.95), "ground": Color(0.3, 0.28, 0.33),
	"ambient": Color(0.75, 0.8, 0.95), "ambient_energy": 0.55, "sun": Color(1.0, 0.95, 0.85), "sun_energy": 1.25,
	"sun_angle": Vector3(-50, 35, 0), "fog": Color(0.7, 0.8, 0.95), "fog_density": 0.004,
}
const NIGHT := {
	"sky_top": Color(0.03, 0.03, 0.08), "sky_horizon": Color(0.16, 0.1, 0.24), "ground": Color(0.04, 0.03, 0.06),
	"ambient": Color(0.62, 0.6, 0.78), "ambient_energy": 0.5, "sun": Color(0.78, 0.82, 1.0), "sun_energy": 0.6,
	"sun_angle": Vector3(-62, 35, 0), "fog": Color(0.2, 0.15, 0.3), "fog_density": 0.012,
}


static func add_default_lighting(parent: Node, look: Dictionary = DAY) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	var settings := parent.get_node_or_null(^"/root/Settings") if parent.is_inside_tree() else null
	sun.shadow_enabled = settings == null or bool(settings.call("value", "graphics", "shadows"))
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.add_to_group(&"shadow_lights")
	parent.add_child(sun)
	var env := WorldEnvironment.new()
	env.name = "Environment"
	var e := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 0.0
	sky_mat.sun_curve = 0.01
	var sky := Sky.new()
	sky.sky_material = sky_mat
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_strength = 1.0
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.2
	e.ssao_power = 1.6
	e.fog_enabled = true
	e.fog_sky_affect = 0.35
	e.fog_aerial_perspective = 0.2
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 1.12
	env.environment = e
	parent.add_child(env)
	apply_look(parent, look)


## Re-colours the Sun and Environment made by add_default_lighting().
static func apply_look(parent: Node, look: Dictionary) -> void:
	var sun := parent.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_color = look.get("sun", DAY.sun)
		sun.light_energy = look.get("sun_energy", DAY.sun_energy)
		sun.rotation_degrees = look.get("sun_angle", DAY.sun_angle)
	var env := parent.get_node_or_null("Environment") as WorldEnvironment
	if env == null or env.environment == null:
		return
	var e := env.environment
	e.background_color = look.get("sky_horizon", DAY.sky_horizon)
	if e.sky and e.sky.sky_material is ProceduralSkyMaterial:
		var sm := e.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = look.get("sky_top", DAY.sky_top)
		sm.sky_horizon_color = look.get("sky_horizon", DAY.sky_horizon)
		sm.ground_horizon_color = look.get("sky_horizon", DAY.sky_horizon)
		sm.ground_bottom_color = look.get("ground", DAY.ground)
	e.ambient_light_color = look.get("ambient", DAY.ambient)
	e.ambient_light_energy = look.get("ambient_energy", DAY.ambient_energy)
	e.fog_light_color = look.get("fog", DAY.fog)
	e.fog_density = look.get("fog_density", DAY.fog_density)


## Daylight for outdoor levels (the playground).
static func add_outdoor_lighting(parent: Node) -> void:
	add_default_lighting(parent, DAY)
