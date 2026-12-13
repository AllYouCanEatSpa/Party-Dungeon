class_name Surfaces
## Older name for textured level materials, kept so existing level code keeps working.
## Everything goes through Art now (one texture set, one look); new code should call
## Art.mat() directly.

## Surface names used by level code -> Art kinds.
const ALIAS := {
	"tiles": &"stone_floor", "bricks": &"stone_wall", "planks": &"wood", "grass": &"grass",
	"dirt": &"dirt", "bark": &"bark", "rock": &"rock",
}


## A textured material for `kind`, tinted by `color`. `world` maps the texture in world
## space (static level pieces); things that move use object space. `repeat` overrides
## how many metres one tile of the texture covers.
static func material(kind: String, color: Color = Color.WHITE, world: bool = true, repeat: float = 0.0) -> StandardMaterial3D:
	return Art.mat(ALIAS.get(kind, StringName(kind)), Art.hue_tint(color, 0.5), world, "-", repeat)


## Which surface a level body gets, from its name. "" keeps what it has.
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


## Textures any plain-coloured level body under `root` by its name. Bodies built with
## GrayBox.box are already textured and are left alone.
static func dress(root: Node) -> void:
	for body in root.find_children("*", "StaticBody3D", true, false):
		var kind := kind_for(String(body.name))
		if kind == "":
			continue
		for mi in body.get_children():
			if mi is MeshInstance3D and not mi.has_meta(&"art"):
				Art.tag(mi, ALIAS[kind])
