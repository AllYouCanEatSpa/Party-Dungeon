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
		"tint": Color(0.78, 0.92, 1.15), "sky": Color(0.1, 0.16, 0.24),
		"ambient": Color(0.55, 0.7, 0.9), "sun": Color(0.8, 0.9, 1.0), "banner": Color(0.6, 0.85, 1.0),
	},
	{
		"id": "mushroom", "name": "Mushroom Hollow",
		"tint": Color(1.05, 0.85, 1.1), "sky": Color(0.16, 0.1, 0.18),
		"ambient": Color(0.75, 0.55, 0.8), "sun": Color(1.0, 0.85, 0.95), "banner": Color(0.95, 0.6, 0.9),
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
