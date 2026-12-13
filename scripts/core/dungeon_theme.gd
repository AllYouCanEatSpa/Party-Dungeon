class_name DungeonTheme
## Visual themes for the dungeon. Picked from the session seed so every peer agrees, and
## applied as a recolour after the level is built (layout and gameplay don't change).

const THEMES := [
	{
		"id": "keep", "name": "The Old Keep",
		"tint": Color(1, 1, 1), "sky": Color(0.18, 0.16, 0.22),
		"ambient": Color(0.6, 0.6, 0.7), "sun": Color(1, 0.96, 0.9), "banner": Color(0.9, 0.8, 0.6),
	},
	{
		"id": "frost", "name": "Frost Caverns",
		"tint": Color(0.9, 0.96, 1.06), "sky": Color(0.1, 0.16, 0.24),
		"ambient": Color(0.6, 0.65, 0.75), "sun": Color(0.8, 0.9, 1.0), "banner": Color(0.6, 0.85, 1.0),
	},
	{
		"id": "mushroom", "name": "Mushroom Hollow",
		"tint": Color(1.0, 0.92, 1.02), "sky": Color(0.16, 0.1, 0.18),
		"ambient": Color(0.66, 0.58, 0.68), "sun": Color(1.0, 0.85, 0.95), "banner": Color(0.95, 0.6, 0.9),
	},
]


static func for_seed(seed_value: int) -> Dictionary:
	var i := posmod(hash("theme:%d" % seed_value), THEMES.size())
	return THEMES[i]


static func by_id(id: String) -> Dictionary:
	for t in THEMES:
		if t.id == id:
			return t
	return THEMES[0]


## Recolours every mesh under `root` and the level's light and environment.
static func apply(root: Node, theme: Dictionary) -> void:
	var tint: Color = theme.tint
	var cache := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m == null:
			continue
		if not cache.has(m):
			var c := m.duplicate() as StandardMaterial3D
			c.albedo_color = Color(m.albedo_color.r * tint.r, m.albedo_color.g * tint.g, m.albedo_color.b * tint.b, m.albedo_color.a).clamp()
			cache[m] = c
		(mi as MeshInstance3D).material_override = cache[m]
	var env := root.get_node_or_null("Environment") as WorldEnvironment
	if env and env.environment:
		env.environment.background_color = theme.sky
		env.environment.ambient_light_color = theme.ambient
	var sun := root.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_color = theme.sun


## Decorative dressing per theme along room walls: torches (Keep), icicles (Frost),
## glowing mushrooms (Mushroom Hollow). No collision, so gameplay is untouched.
static func add_props(level: Node3D, rooms: Array, theme: Dictionary, seed_value: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "ThemeProps"
	level.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("props:%d" % seed_value)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match str(theme.id):
		"frost":
			glow.albedo_color = Color(0.75, 0.9, 1.0, 0.85)
			glow.emission = Color(0.4, 0.6, 0.9)
			glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"mushroom":
			glow.albedo_color = Color(0.95, 0.5, 0.9)
			glow.emission = Color(0.9, 0.35, 0.8)
		_:
			glow.albedo_color = Color(1.0, 0.65, 0.25)
			glow.emission = Color(1.0, 0.55, 0.15) * 1.5
	for r: Node3D in rooms:
		var size: Vector3 = r.get("size")
		var n := 2 + rng.randi() % 3
		for k in n:
			# a spot along one of the four walls, away from the middle where doors sit
			var side := rng.randi() % 4
			var along := rng.randf_range(0.15, 0.35) * (1.0 if rng.randf() < 0.5 else -1.0)
			var local := Vector3.ZERO
			match side:
				0: local = Vector3(along * size.x, 0, -size.z / 2 + 0.35)
				1: local = Vector3(along * size.x, 0, size.z / 2 - 0.35)
				2: local = Vector3(-size.x / 2 + 0.35, 0, along * size.z)
				3: local = Vector3(size.x / 2 - 0.35, 0, along * size.z)
			var prop := _prop(str(theme.id), glow, rng)
			holder.add_child(prop)
			prop.global_transform = r.global_transform * Transform3D(Basis.IDENTITY, local)
	return holder


static func _prop(id: String, glow: StandardMaterial3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	match id:
		"frost":
			var ice := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.18
			cone.bottom_radius = 0.0
			cone.height = rng.randf_range(0.6, 1.2)
			ice.mesh = cone
			ice.material_override = glow
			ice.position.y = 3.6 - cone.height / 2
			root.add_child(ice)
		"mushroom":
			var stem := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.07
			sm.bottom_radius = 0.1
			sm.height = 0.4
			stem.mesh = sm
			stem.material_override = GrayBox.material(Color(0.9, 0.85, 0.75))
			stem.position.y = 0.2
			root.add_child(stem)
			var cap := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = rng.randf_range(0.2, 0.32)
			cm.height = cm.radius
			cm.is_hemisphere = true
			cap.mesh = cm
			cap.material_override = glow
			cap.position.y = 0.4
			root.add_child(cap)
		_:
			var stick := MeshInstance3D.new()
			var st := BoxMesh.new()
			st.size = Vector3(0.08, 0.5, 0.08)
			stick.mesh = st
			stick.material_override = GrayBox.material(Color(0.35, 0.25, 0.18))
			stick.position.y = 1.8
			root.add_child(stick)
			var flame := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.1
			fm.height = 0.26
			flame.mesh = fm
			flame.material_override = glow
			flame.position.y = 2.12
			root.add_child(flame)
	return root
