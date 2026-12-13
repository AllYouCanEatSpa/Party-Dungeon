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
			"ambient": Color(0.74, 0.77, 0.84), "ambient_energy": 0.55, "sun": Color(0.9, 0.94, 1.0), "sun_energy": 0.75,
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


## Decorative dressing per theme along room walls: warm torches everywhere, plus
## crystals and icicles (Frost) or glowing mushrooms (Mushroom Hollow), and a few
## bones and rubble. No collision, so gameplay is untouched.
static func add_props(level: Node3D, rooms: Array, theme: Dictionary, seed_value: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "ThemeProps"
	level.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("props:%d" % seed_value)
	var id := str(theme.id)
	var glow: Color = theme.get("glow", Color(1.0, 0.6, 0.22))
	for r: Node3D in rooms:
		var size: Vector3 = r.get("size")
		var area := size.x * size.z
		# torches: spread over the walls, never over a doorway
		var torches := clampi(int(area / 45.0) + 1, 1, 4)
		var first := rng.randi() % 4
		for k in torches:
			var spot: Variant = _wall_spot(r, size, (first + k) % 4, rng)
			if spot == null:
				continue
			var t := Props.torch()
			holder.add_child(t)
			t.global_transform = r.global_transform * Transform3D(Basis(Vector3.UP, spot.yaw), spot.pos + Vector3.UP * 2.0)
		# theme pieces on the floor against the walls
		var extras := 0 if id == "keep" else clampi(int(area / 50.0) + 1, 1, 4)
		for k in extras:
			var spot: Variant = _wall_spot(r, size, rng.randi() % 4, rng)
			if spot == null:
				continue
			var prop: Node3D = Props.crystals(rng, glow, k < 2) if id == "frost" else Props.mushrooms(rng, glow, k < 2)
			holder.add_child(prop)
			var inward := Basis(Vector3.UP, spot.yaw) * Vector3(0, 0, 0.35)
			prop.global_transform = r.global_transform * Transform3D(Basis.IDENTITY, spot.pos + inward)
			if id == "frost" and rng.randf() < 0.7:
				var ice := Props.icicle(rng, glow)
				holder.add_child(ice)
				ice.global_transform = r.global_transform * Transform3D(Basis(Vector3.UP, spot.yaw), spot.pos + Vector3.UP * 4.0 + inward * 0.2)
		# clutter: bones and fallen stones tucked against the walls
		for k in 1 + rng.randi() % 2:
			var spot: Variant = _wall_spot(r, size, rng.randi() % 4, rng)
			if spot == null:
				continue
			var junk: Node3D = Props.bones(rng) if rng.randf() < 0.4 else Props.rubble(rng)
			holder.add_child(junk)
			junk.global_transform = r.global_transform * Transform3D(Basis(Vector3.UP, spot.yaw + rng.randf_range(-0.4, 0.4)), spot.pos + Basis(Vector3.UP, spot.yaw) * Vector3(0, 0, 0.3))
	return holder


## A point on the inside face of one wall (0 N, 1 S, 2 W, 3 E), in room space, clear of
## doors: {pos, yaw} where yaw turns +Z to face into the room. Null if none is free.
static func _wall_spot(room: Node3D, size: Vector3, side: int, rng: RandomNumberGenerator) -> Variant:
	var doors: Array = room.call("doors") if room.has_method("doors") else []
	var face := RoomKit.WALL_T
	for attempt in 8:
		var local := Vector3.ZERO
		var yaw := 0.0
		var t := rng.randf_range(-0.42, 0.42)
		match side:
			0:
				local = Vector3(t * size.x, 0, -size.z / 2 + face)
				yaw = 0.0
			1:
				local = Vector3(t * size.x, 0, size.z / 2 - face)
				yaw = PI
			2:
				local = Vector3(-size.x / 2 + face, 0, t * size.z)
				yaw = PI / 2
			_:
				local = Vector3(size.x / 2 - face, 0, t * size.z)
				yaw = -PI / 2
		var ok := true
		for d in doors:
			if (d as Node3D).position.distance_to(local) < 2.3:
				ok = false
		if ok:
			return {"pos": local, "yaw": yaw}
	return null
