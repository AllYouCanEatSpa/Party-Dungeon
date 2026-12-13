class_name Surfaces
## Textured materials for level geometry. Uses the tiling textures in assets/textures
## (made by tools/gen_textures.gd) with world-space triplanar mapping, so a box of any
## size gets evenly sized bricks or tiles without UVs. The textures are light gray, so
## albedo_color still tints them: rooms keep their colours and Dungeon themes still apply.

## Metres covered by one repeat of each texture.
const REPEAT := {
	"tiles": 4.0, "bricks": 2.0, "planks": 1.6, "grass": 5.0,
	"dirt": 4.0, "bark": 1.2, "rock": 3.0,
}
const ROUGHNESS := {
	"tiles": 0.8, "bricks": 0.9, "planks": 0.75, "grass": 0.95,
	"dirt": 0.95, "bark": 0.9, "rock": 0.85,
}
const NORMAL_SCALE := {
	"tiles": 1.0, "bricks": 1.2, "planks": 0.7, "grass": 0.6,
	"dirt": 0.8, "bark": 1.2, "rock": 1.0,
}

static var _cache: Dictionary = {}
static var _tex: Dictionary = {}


static func _texture(file: String) -> Texture2D:
	if not _tex.has(file):
		var path := "res://assets/textures/%s.png" % file
		_tex[file] = load(path) if ResourceLoader.exists(path) else null
	return _tex[file]


## A textured material for `kind` (see REPEAT), tinted by `color`. Cached and shared.
## `world` maps the texture in world space (static level pieces); things that move use
## object space instead so the texture sticks to them. `repeat` overrides REPEAT.
static func material(kind: String, color: Color = Color.WHITE, world: bool = true, repeat: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [kind, color.to_html(), world, repeat]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = ROUGHNESS.get(kind, 0.9)
	var albedo := _texture(kind)
	if albedo:
		m.albedo_texture = albedo
		m.uv1_triplanar = true
		m.uv1_world_triplanar = world
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE / (repeat if repeat > 0.0 else float(REPEAT.get(kind, 2.0)))
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var normal := _texture(kind + "_n")
		if normal:
			m.normal_enabled = true
			m.normal_texture = normal
			m.normal_scale = NORMAL_SCALE.get(kind, 1.0)
	_cache[key] = m
	return m


## Which surface a gray-box body gets, from its name. "" keeps the plain material.
static func kind_for(body_name: String) -> String:
	var n := body_name.to_lower()
	for prefix in ["floor", "pitfloor", "island", "farledge", "dais", "path"]:
		if n.begins_with(prefix):
			return "tiles"
	for prefix in ["wall", "seal", "pillar", "ledge", "highledge", "pitstairs", "firepit", "throneseat"]:
		if n.begins_with(prefix):
			return "bricks"
	for prefix in ["ramp", "steepramp", "cover", "log", "plank", "bridge"]:
		if n.begins_with(prefix):
			return "planks"
	return ""


## Gives every gray-box StaticBody3D under `root` a textured material by its name,
## keeping its colour. Bodies with names we don't know keep their plain material.
static func dress(root: Node) -> void:
	for body in root.find_children("*", "StaticBody3D", true, false):
		var kind := kind_for(String(body.name))
		if kind == "":
			continue
		for mi in body.get_children():
			if not mi is MeshInstance3D:
				continue
			var old := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if old == null or old.albedo_texture != null:
				continue
			(mi as MeshInstance3D).material_override = material(kind, old.albedo_color.lightened(0.15))
