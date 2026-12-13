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


## Adds the pattern to a body mesh (child of `visual`).
static func add_pattern(visual: Node3D, pattern: int, radius: float, height: float, fur: Color) -> void:
	var accent := fur.darkened(0.35) if fur.v > 0.5 else fur.lightened(0.4)
	match pattern:
		1:  # spots
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for k in 7:
				var a := rng.randf() * TAU
				var y := rng.randf_range(-0.3, 0.3) * height
				var p := Vector3(cos(a), 0, sin(a)) * radius * 0.93 + Vector3.UP * y
				if p.z < -radius * 0.6 and y > 0:
					continue  # keep the face clear
				_blob(visual, p, 0.1, accent)
		2:  # stripes
			for k in 3:
				var ring := MeshInstance3D.new()
				var t := TorusMesh.new()
				t.inner_radius = radius * 0.96
				t.outer_radius = radius * 1.04
				ring.mesh = t
				ring.material_override = GrayBox.material(accent)
				ring.position.y = (-0.3 + k * 0.17) * height
				visual.add_child(ring)
		3:  # belly
			var b := _blob(visual, Vector3(0, -0.12 * height, -radius * 0.55), radius * 0.62, fur.lightened(0.55))
			b.scale = Vector3(1, 1.3, 0.55)


## Eyelids / brows / sparkle on top of the googly eyes.
static func add_eye_style(eye: MeshInstance3D, style: int, side: float) -> void:
	match style:
		1:  # sleepy: half-closed lid
			var lid := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.13
			s.height = 0.13
			s.is_hemisphere = true
			lid.mesh = s
			lid.material_override = GrayBox.material(Color(0.55, 0.45, 0.5))
			lid.position = Vector3(0, 0.0, -0.01)
			eye.add_child(lid)
		2:  # angry: slanted brow
			var brow := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.22, 0.05, 0.05)
			brow.mesh = b
			brow.material_override = GrayBox.material(Color(0.1, 0.08, 0.08))
			brow.position = Vector3(0, 0.14, -0.06)
			brow.rotation.z = 0.45 * side
			eye.add_child(brow)
		3:  # starry: shiny gold pupil
			for c in eye.get_children():
				if c is MeshInstance3D:
					var m := StandardMaterial3D.new()
					m.albedo_color = Color(1, 0.8, 0.2)
					m.emission_enabled = true
					m.emission = Color(1, 0.7, 0.1)
					(c as MeshInstance3D).material_override = m


static func add_hat(visual: Node3D, hat: int, top: float, fur: Color) -> Node3D:
	if hat <= 0:
		return null
	var root := Node3D.new()
	root.name = "Hat"
	root.position.y = top
	visual.add_child(root)
	match hat:
		1:  # party hat
			_cone(root, 0.18, 0.42, Vector3(0, 0.2, 0), Color(0.95, 0.35, 0.7))
			_blob(root, Vector3(0, 0.43, 0), 0.05, Color(1, 1, 0.5))
		2:  # top hat
			_cyl(root, 0.26, 0.03, Vector3(0, 0.0, 0), Color(0.08, 0.08, 0.1))
			_cyl(root, 0.17, 0.34, Vector3(0, 0.18, 0), Color(0.1, 0.1, 0.12))
		3:  # beanie
			var b := _blob(root, Vector3(0, -0.02, 0), 0.24, fur.inverted().lerp(Color(0.8, 0.2, 0.2), 0.5))
			b.scale = Vector3(1, 0.7, 1)
			_blob(root, Vector3(0, 0.17, 0), 0.07, Color.WHITE)
		4:  # propeller cap
			var cap := _blob(root, Vector3(0, -0.03, 0), 0.22, Color(0.3, 0.5, 1.0))
			cap.scale = Vector3(1, 0.55, 1)
			_cyl(root, 0.015, 0.12, Vector3(0, 0.12, 0), Color(0.3, 0.3, 0.3))
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 0.015, 0.07)
			blade.mesh = bm
			blade.material_override = GrayBox.material(Color(1, 0.85, 0.2))
			blade.position.y = 0.18
			blade.name = "Propeller"
			root.add_child(blade)
		5:  # viking
			var helm := _blob(root, Vector3(0, -0.04, 0), 0.24, Color(0.6, 0.6, 0.65))
			helm.scale = Vector3(1, 0.7, 1)
			for side in [-1.0, 1.0]:
				var horn := _cone(root, 0.05, 0.25, Vector3(side * 0.24, 0.08, 0), Color(0.95, 0.92, 0.8))
				horn.rotation.z = -side * 0.9
		6:  # paper crown
			_cyl(root, 0.2, 0.16, Vector3(0, 0.05, 0), Color(1, 0.9, 0.4))
	return root


static func _blob(parent: Node3D, pos: Vector3, r: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	m.mesh = s
	m.position = pos
	m.material_override = GrayBox.material(color)
	parent.add_child(m)
	return m


static func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	m.mesh = c
	m.position = pos
	m.material_override = GrayBox.material(color)
	parent.add_child(m)
	return m


static func _cone(parent: Node3D, r: float, h: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	m.mesh = c
	m.position = pos
	m.material_override = GrayBox.material(color)
	parent.add_child(m)
	return m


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
