class_name Art
## The game's material library. Every surface gets its look from here, so the art
## direction lives in one place: chunky hand-painted stone and wood for the world,
## smooth toy-like "paint" for characters and props, and glowing unshaded bits for
## fire and magic. Textures come from tools/gen_textures.py (assets/textures).

const TEX_DIR := "res://assets/textures/"

## kind -> texture name, metres one tile covers, roughness, metallic, normal strength
const KINDS := {
	&"stone_wall": {"tex": "stone_wall", "tile": 4.0, "rough": 0.92, "normal": 1.0, "variants": true},
	&"stone_floor": {"tex": "stone_floor", "tile": 5.0, "rough": 0.88, "normal": 1.0, "variants": true},
	&"cobble": {"tex": "cobble", "tile": 3.0, "rough": 0.9, "normal": 1.0},
	&"rock": {"tex": "rock", "tile": 6.0, "rough": 0.95, "normal": 1.2},
	&"wood": {"tex": "wood", "tile": 2.0, "rough": 0.75, "normal": 0.8},
	&"bark": {"tex": "bark", "tile": 1.5, "rough": 0.9, "normal": 1.2},
	&"metal": {"tex": "metal", "tile": 1.5, "rough": 0.42, "metallic": 0.85, "normal": 0.8},
	&"fabric": {"tex": "fabric", "tile": 0.6, "rough": 1.0, "normal": 0.5},
	&"ice": {"tex": "ice", "tile": 3.0, "rough": 0.12, "normal": 0.5},
	&"grass": {"tex": "grass", "tile": 4.0, "rough": 1.0, "normal": 0.6},
	&"dirt": {"tex": "dirt", "tile": 3.0, "rough": 1.0, "normal": 0.8},
	&"scales": {"tex": "scales", "tile": 0.9, "rough": 0.5, "metallic": 0.25, "normal": 1.0},
}

## Named tints so the same few colours show up everywhere.
const IRON := Color(0.42, 0.43, 0.5)
const DARK_IRON := Color(0.24, 0.24, 0.3)
const STEEL := Color(0.8, 0.83, 0.9)
const BRASS := Color(0.95, 0.72, 0.32)
const GOLD := Color(1.0, 0.8, 0.25)
const COPPER := Color(0.9, 0.5, 0.32)
const DARK_WOOD := Color(0.6, 0.5, 0.45)
const BONE := Color(0.93, 0.9, 0.8)
const INK := Color(0.07, 0.06, 0.09)

## "", "moss" or "snow": the dungeon theme's flavour of stone (set by DungeonTheme)
static var variant := ""

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func texture(tex_name: String) -> Texture2D:
	if not _tex_cache.has(tex_name):
		var path := TEX_DIR + tex_name
		_tex_cache[tex_name] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[tex_name]


## A textured world material. `world` maps the texture in world space, so any box
## of any size tiles without stretching; pass false for things that move.
static func mat(kind: StringName, tint: Color = Color.WHITE, world: bool = true, flavour: String = "-", tile: float = 0.0) -> StandardMaterial3D:
	if flavour == "-":
		flavour = variant
	var info: Dictionary = KINDS.get(kind, {})
	if info.is_empty():
		return paint(tint)
	var tex_name: String = info.tex
	if info.get("variants", false) and flavour != "":
		tex_name += "_" + flavour
	var key := [kind, tint, world, tex_name, tile]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = texture(tex_name + "_albedo.jpg")
	var n := texture(tex_name + "_normal.png")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = info.get("normal", 1.0)
	m.roughness = info.get("rough", 0.9)
	m.metallic = info.get("metallic", 0.0)
	m.metallic_specular = 0.4
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_triplanar_sharpness = 8.0
	var s: float = 1.0 / (tile if tile > 0.0 else float(info.tile))
	m.uv1_scale = Vector3(s, s, s)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


## A private copy of a textured material with emission switched on, for things that
## flash or glow while they animate (trap telegraphs, hurt flashes).
static func live(kind: StringName, tint: Color = Color.WHITE, world: bool = false) -> StandardMaterial3D:
	var m := mat(kind, tint, world).duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Color.BLACK
	return m


## Same for plain paint.
static func live_paint(color: Color, rough: float = 0.55, metallic: float = 0.0) -> StandardMaterial3D:
	var m := paint(color, rough, metallic).duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Color.BLACK
	return m


## Smooth, slightly glossy colour for characters and small props (the "vinyl toy" look).
static func paint(color: Color, rough: float = 0.55, metallic: float = 0.0) -> StandardMaterial3D:
	var key := [&"paint", color, rough, metallic]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.45
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m


## Polished metal without the plate texture, for small parts (blades, rivets, buckles).
static func shiny(color: Color, rough: float = 0.3) -> StandardMaterial3D:
	return paint(color, rough, 0.9)


## Unshaded and emissive: flames, magic, eyes that glow. Blooms with the glow pass.
static func glow(color: Color, energy: float = 2.0, alpha: float = 1.0) -> StandardMaterial3D:
	var key := [&"glow", color, energy, alpha]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = m
	return m


## Shaded and softly self-lit: things that glow but should still show their shape
## (mushroom caps, crystals, gems).
static func lit(color: Color, energy: float = 0.8, rough: float = 0.3, alpha: float = 1.0) -> StandardMaterial3D:
	var key := [&"lit", color, energy, rough, alpha]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = rough
	m.metallic_specular = 0.6
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.rim_enabled = true
	m.rim = 0.5
	m.rim_tint = 0.3
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m


## Keeps a colour's hue as a gentle tint, so old gray-box colours can sit on top of
## a texture without turning it to mud.
static func hue_tint(color: Color, strength: float = 0.55) -> Color:
	var v := maxf(maxf(color.r, color.g), maxf(color.b, 0.001))
	var pure := Color(color.r / v, color.g / v, color.b / v)
	return Color.WHITE.lerp(pure, strength)


## Tags a mesh so DungeonTheme can re-skin it later.
static func tag(mi: MeshInstance3D, kind: StringName, tint: Color = Color.WHITE, world: bool = true) -> void:
	mi.set_meta(&"art", kind)
	mi.set_meta(&"art_tint", tint)
	mi.set_meta(&"art_world", world)
	mi.material_override = mat(kind, tint, world)


## Re-applies tagged materials under `root` (after the theme flavour or tint changed).
static func reskin(root: Node, tint: Color = Color.WHITE) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.has_meta(&"art"):
			continue
		var t: Color = mi.get_meta(&"art_tint", Color.WHITE)
		mi.material_override = mat(mi.get_meta(&"art"), Color(t.r * tint.r, t.g * tint.g, t.b * tint.b, t.a), mi.get_meta(&"art_world", true))


# --- Mesh helpers -----------------------------------------------------------------

static func mesh(parent: Node, m: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, material, pos, rot)


static func ball(parent: Node, radius: float, pos: Vector3, material: Material, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	return mesh(parent, s, material, pos, Vector3.ZERO, squash)


static func cyl(parent: Node, top: float, bottom: float, height: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, sides: int = 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return mesh(parent, c, material, pos, rot)


static func capsule(parent: Node, radius: float, height: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = maxf(height, radius * 2.0)
	c.radial_segments = 20
	c.rings = 6
	return mesh(parent, c, material, pos, rot)


static func torus(parent: Node, inner: float, outer: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 10
	return mesh(parent, t, material, pos, rot)


## A solid of revolution: `profile` is a list of Vector2(radius, y) from bottom to top.
static func lathe(parent: Node, profile: PackedVector2Array, material: Material, pos: Vector3 = Vector3.ZERO, sides: int = 20) -> MeshInstance3D:
	return mesh(parent, lathe_mesh(profile, sides), material, pos)


static func lathe_mesh(profile: PackedVector2Array, sides: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := profile.size()
	for i in rows:
		for s in sides + 1:
			var a := TAU * s / sides
			var p := profile[i]
			st.set_uv(Vector2(float(s) / sides, 1.0 - float(i) / maxf(rows - 1, 1)))
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	for i in rows - 1:
		for s in sides:
			var a := i * (sides + 1) + s
			var b := a + sides + 1
			# clockwise as seen from outside (Godot's front face)
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## A warm (or any colour) point light that gently flickers.
static func flicker_light(parent: Node, pos: Vector3, color: Color, energy: float = 1.6, radius: float = 7.0) -> OmniLight3D:
	var l := FlickerLight.new()
	l.position = pos
	l.light_color = color
	l.base_energy = energy
	l.light_energy = energy
	l.omni_range = radius
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.light_specular = 0.3
	parent.add_child(l)
	return l
