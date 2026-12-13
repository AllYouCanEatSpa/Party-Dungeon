class_name Cosmetics
## Fur pattern, eyes and hat for a Fuzzy (plan Phase 8). Purely visual: picked in
## the lobby, saved in the local profile, sent with the player registry.

const PATTERNS := ["Plain", "Spots", "Stripes", "Belly"]
const EYES := ["Googly", "Sleepy", "Angry", "Starry"]
const HATS := ["None", "Party Hat", "Top Hat", "Beanie", "Propeller", "Viking", "Paper Crown"]
const PROFILE := "user://profile.cfg"


static func sanitize(d: Variant) -> Dictionary:
	var src: Dictionary = d if d is Dictionary else {}
	return {
		"pattern": clampi(int(src.get("pattern", 0)), 0, PATTERNS.size() - 1),
		"eyes": clampi(int(src.get("eyes", 0)), 0, EYES.size() - 1),
		"hat": clampi(int(src.get("hat", 0)), 0, HATS.size() - 1),
	}


## Adds the pattern to a body mesh (child of `visual`). Pieces sit just proud of the
## fur so they read as markings.
static func add_pattern(visual: Node3D, pattern: int, radius: float, height: float, fur: Color) -> void:
	var accent := fur.darkened(0.6) if fur.v > 0.5 else fur.lightened(0.5)
	var mat := Art.paint(accent, 0.95)
	match pattern:
		1:  # spots
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for k in 11:
				var a := rng.randf() * TAU
				var y := rng.randf_range(-0.36, 0.36) * height
				var ring := FuzzyLook.radius_at(radius, height, y)
				var p := Vector3(cos(a) * ring, y, sin(a) * ring)
				if p.z < -radius * 0.45 and y > -0.05 * height:
					continue  # keep the face clear
				var spot := Art.ball(visual, rng.randf_range(0.08, 0.14), p, mat, Vector3(1, 1, 0.75))
				spot.look_at_from_position(p, p * 2.0 + Vector3(0, 0.001, 0), Vector3.UP)
				spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		2:  # stripes
			for k in 4:
				var y := (-0.34 + k * 0.15) * height
				var ring := FuzzyLook.radius_at(radius, height, y)
				var band := Art.torus(visual, ring * 0.9, ring + 0.09, Vector3(0, y, 0), mat)
				band.scale.y = 0.75
				band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		3:  # belly
			var b := Art.ball(visual, radius * 0.66, Vector3(0, -0.14 * height, -radius * 0.58), Art.paint(fur.lightened(0.6), 0.95), Vector3(1, 1.25, 0.6))
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Eyelids / brows / sparkle on top of the googly eyes.
static func add_eye_style(eye: MeshInstance3D, style: int, side: float) -> void:
	var r := (eye.mesh as SphereMesh).radius if eye.mesh is SphereMesh else 0.12
	match style:
		1:  # sleepy: half-closed lid
			var lid := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = r * 1.08
			s.height = r * 1.08
			s.is_hemisphere = true
			lid.mesh = s
			lid.material_override = Art.paint(Color(0.55, 0.45, 0.5), 0.8)
			lid.position = Vector3(0, r * 0.08, -r * 0.05)
			lid.rotation.x = 0.25
			eye.add_child(lid)
		2:  # angry: slanted brow
			var brow := Art.box(eye, Vector3(r * 2.0, r * 0.4, r * 0.5), Vector3(0, r * 1.05, -r * 0.6), Art.paint(Art.INK, 0.8))
			brow.rotation.z = 0.5 * side
		3:  # starry: shiny gold pupil
			for c in eye.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh:
					(c as MeshInstance3D).material_override = Art.lit(Color(1.0, 0.75, 0.15), 1.4, 0.15)


static func add_hat(visual: Node3D, hat: int, top: float, fur: Color) -> Node3D:
	if hat <= 0:
		return null
	var root := Node3D.new()
	root.name = "Hat"
	root.position.y = top
	visual.add_child(root)
	match hat:
		1:  # party hat: striped cone with a pom-pom
			Art.cyl(root, 0.0, 0.2, 0.46, Vector3(0, 0.22, 0), Art.paint(Color(0.95, 0.3, 0.65), 0.5), Vector3.ZERO, 16)
			for k in 3:
				var y := 0.06 + k * 0.12
				var rr := 0.2 * (1.0 - y / 0.46)
				Art.cyl(root, rr - 0.012, rr + 0.012, 0.045, Vector3(0, y, 0), Art.paint(Color(0.3, 0.9, 1.0), 0.5), Vector3.ZERO, 16)
			Art.ball(root, 0.07, Vector3(0, 0.47, 0), Art.paint(Color(1, 1, 0.5), 0.9))
			Art.torus(root, 0.17, 0.22, Vector3(0, 0.0, 0), Art.paint(Color(1, 1, 0.5), 0.9))
		2:  # top hat
			var felt := Art.paint(Color(0.08, 0.08, 0.11), 0.7)
			Art.cyl(root, 0.3, 0.3, 0.03, Vector3(0, 0.0, 0), felt, Vector3.ZERO, 20)
			Art.cyl(root, 0.2, 0.18, 0.36, Vector3(0, 0.19, 0), felt, Vector3.ZERO, 20)
			Art.cyl(root, 0.19, 0.185, 0.07, Vector3(0, 0.06, 0), Art.paint(Color(0.75, 0.1, 0.2), 0.5), Vector3.ZERO, 20)
		3:  # beanie
			var wool := Art.mat(&"fabric", fur.inverted().lerp(Color(0.85, 0.2, 0.2), 0.5), false, "-", 0.25)
			Art.ball(root, 0.27, Vector3(0, -0.04, 0), wool, Vector3(1, 0.75, 1))
			Art.torus(root, 0.2, 0.29, Vector3(0, -0.08, 0), Art.mat(&"fabric", Color(0.95, 0.95, 0.9), false, "-", 0.25))
			Art.ball(root, 0.085, Vector3(0, 0.18, 0), Art.paint(Color.WHITE, 1.0))
		4:  # propeller cap
			var cap := Art.ball(root, 0.24, Vector3(0, -0.03, 0), Art.paint(Color(0.25, 0.45, 1.0), 0.5), Vector3(1, 0.6, 1))
			Art.ball(cap, 0.243, Vector3.ZERO, Art.paint(Color(1.0, 0.3, 0.3), 0.5), Vector3(0.5, 1.0, 1.0))
			Art.cyl(root, 0.19, 0.2, 0.02, Vector3(0, -0.02, -0.14), Art.paint(Color(1.0, 0.85, 0.2), 0.5), Vector3.ZERO, 16)
			Art.cyl(root, 0.015, 0.015, 0.12, Vector3(0, 0.14, 0), Art.shiny(Art.STEEL), Vector3.ZERO, 6)
			var blade := Art.box(root, Vector3(0.52, 0.015, 0.08), Vector3(0, 0.2, 0), Art.paint(Color(1, 0.85, 0.2), 0.4))
			blade.name = "Propeller"
			Art.ball(root, 0.03, Vector3(0, 0.21, 0), Art.paint(Color(1.0, 0.3, 0.3), 0.4))
		5:  # viking
			Art.ball(root, 0.26, Vector3(0, -0.05, 0), Art.shiny(Art.STEEL, 0.35), Vector3(1, 0.75, 1))
			Art.torus(root, 0.21, 0.27, Vector3(0, -0.07, 0), Art.shiny(Art.BRASS, 0.3))
			Art.box(root, Vector3(0.05, 0.2, 0.52), Vector3(0, 0.02, 0), Art.shiny(Art.BRASS, 0.3))
			for side in [-1.0, 1.0]:
				var horn := Art.lathe(root, PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.05, 0.1), Vector2(0.03, 0.2), Vector2(0.0, 0.28)]), Art.paint(Art.BONE, 0.4), Vector3(side * 0.24, 0.02, 0), 8)
				horn.rotation.z = -side * 0.9
		6:  # paper crown: a ring of zig-zag points
			var paper := Art.paint(Color(1, 0.88, 0.35), 0.9)
			Art.cyl(root, 0.21, 0.2, 0.1, Vector3(0, 0.03, 0), paper, Vector3.ZERO, 16)
			for k in 8:
				var a := TAU * k / 8.0
				Art.cyl(root, 0.0, 0.085, 0.14, Vector3(cos(a) * 0.19, 0.14, sin(a) * 0.19), paper, Vector3.ZERO, 4)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# --- local profile ----------------------------------------------------------------

static func load_profile() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE) != OK:
		return {}
	var out := sanitize({
		"pattern": cfg.get_value("look", "pattern", 0),
		"eyes": cfg.get_value("look", "eyes", 0),
		"hat": cfg.get_value("look", "hat", 0),
	})
	out["name"] = cfg.get_value("player", "name", "")
	out["color"] = cfg.get_value("player", "color", Color.WHITE)
	return out


static func save_profile(info: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", info.get("name", "Fuzzy"))
	cfg.set_value("player", "color", info.get("color", Color.WHITE))
	for k in ["pattern", "eyes", "hat"]:
		cfg.set_value("look", k, info.get(k, 0))
	cfg.save(PROFILE)
