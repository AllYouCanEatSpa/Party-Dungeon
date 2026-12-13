class_name DungeonTheme
## Visual themes for the dungeon. Picked from the session seed so every peer agrees, and
## applied as a recolour after the level is built (layout and gameplay don't change).

const THEMES := [
	{
		"id": "keep", "name": "The Old Keep", "flavour": "",
		"tint": Color(1, 1, 1), "sky": Color(0.16, 0.1, 0.24),
		"ambient": Color(0.5, 0.5, 0.75), "sun": Color(0.62, 0.7, 1.0), "banner": Color(0.9, 0.8, 0.6),
		"glow": Color(1.0, 0.6, 0.22),
		"look": {
			"sky_top": Color(0.03, 0.03, 0.08), "sky_horizon": Color(0.16, 0.1, 0.24), "ground": Color(0.04, 0.03, 0.06),
			"ambient": Color(0.62, 0.6, 0.78), "ambient_energy": 0.5, "sun": Color(0.78, 0.82, 1.0), "sun_energy": 0.6,
			"sun_angle": Vector3(-62, 35, 0), "fog": Color(0.2, 0.15, 0.3), "fog_density": 0.012,
		},
	},
	{
		"id": "frost", "name": "Frost Caverns", "flavour": "snow",
		"tint": Color(0.96, 1.0, 1.0), "sky": Color(0.14, 0.24, 0.36),
		"ambient": Color(0.55, 0.7, 0.9), "sun": Color(0.75, 0.88, 1.0), "banner": Color(0.6, 0.85, 1.0),
		"glow": Color(0.45, 0.8, 1.0),
		"look": {
			"sky_top": Color(0.02, 0.05, 0.12), "sky_horizon": Color(0.14, 0.24, 0.36), "ground": Color(0.03, 0.05, 0.08),
			"ambient": Color(0.68, 0.74, 0.86), "ambient_energy": 0.55, "sun": Color(0.86, 0.92, 1.0), "sun_energy": 0.75,
			"sun_angle": Vector3(-62, 35, 0), "fog": Color(0.3, 0.42, 0.55), "fog_density": 0.016,
		},
	},
	{
		"id": "mushroom", "name": "Mushroom Hollow", "flavour": "moss",
		"tint": Color(1.0, 0.98, 1.0), "sky": Color(0.2, 0.1, 0.22),
		"ambient": Color(0.6, 0.5, 0.7), "sun": Color(0.8, 0.75, 1.0), "banner": Color(0.95, 0.6, 0.9),
		"glow": Color(0.95, 0.4, 0.85),
		"look": {
			"sky_top": Color(0.04, 0.02, 0.07), "sky_horizon": Color(0.2, 0.1, 0.22), "ground": Color(0.04, 0.03, 0.05),
			"ambient": Color(0.68, 0.6, 0.76), "ambient_energy": 0.5, "sun": Color(0.86, 0.8, 1.0), "sun_energy": 0.55,
			"sun_angle": Vector3(-62, 35, 0), "fog": Color(0.26, 0.14, 0.3), "fog_density": 0.014,
		},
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


## Re-skins the level's stone for the theme (mossy, snowy or plain) and sets its
## light and sky. Layout and gameplay don't change.
static func apply(root: Node, theme: Dictionary) -> void:
	Art.variant = str(theme.get("flavour", ""))
	Art.reskin(root, theme.tint)
	GrayBox.apply_look(root, theme.get("look", GrayBox.NIGHT))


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
