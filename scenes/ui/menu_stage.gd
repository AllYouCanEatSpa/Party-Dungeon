class_name MenuStage
extends SubViewportContainer
## The main menu's backdrop: a torch-lit dungeon hall with your Fuzzy on a dais, wearing
## whatever you pick in the menu. It has its own little 3D world, so it never touches
## the level.

var _view: SubViewport
var _stage: Node3D
var _spot: Node3D
var _fuzzy: Fuzzy
var _look := {}
var _t := 0.0


func _ready() -> void:
	name = "MenuStage"
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.fill(self)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	_stage = Node3D.new()
	_view.add_child(_stage)
	_build_hall()
	Net.players_changed.connect(refresh)
	refresh()


func _build_hall() -> void:
	var stone := Art.mat(&"stone_wall", Color(0.6, 0.56, 0.74), true, "")
	var floor_mat := Art.mat(&"stone_floor", Color(0.8, 0.76, 0.9), true, "")
	var dark := Art.mat(&"stone_wall", Color(0.5, 0.46, 0.6), true, "")
	Art.box(_stage, Vector3(30, 0.4, 22), Vector3(0, -0.2, -5), floor_mat)
	Art.box(_stage, Vector3(30, 9, 0.6), Vector3(0, 4.5, -9.3), stone)
	for side in [-1.0, 1.0]:
		Art.box(_stage, Vector3(0.6, 9, 22), Vector3(side * 11.0, 4.5, -5), stone)
	# pillars along the back wall, torches on the two that frame the dais
	for x in [-6.6, -2.2, 2.2, 6.6]:
		Art.box(_stage, Vector3(1.0, 6.4, 1.0), Vector3(x, 3.2, -8.6), dark)
		Art.box(_stage, Vector3(1.3, 0.3, 1.3), Vector3(x, 0.15, -8.6), dark)
		Art.box(_stage, Vector3(1.3, 0.3, 1.3), Vector3(x, 5.2, -8.6), dark)
		var torch := Props.torch()
		torch.position = Vector3(x, 2.7, -8.08)
		_stage.add_child(torch)
	Art.box(_stage, Vector3(24, 0.9, 1.1), Vector3(0, 6.6, -8.6), dark)
	for x in [-4.4, 0.0, 4.4]:
		var banner := Props.banner(Color(0.7, 0.14, 0.24) if x == 0.0 else Color(0.3, 0.2, 0.6), 1.5 if x == 0.0 else 1.1, 3.2 if x == 0.0 else 2.4)
		banner.position = Vector3(x, 5.9, -8.9)
		_stage.add_child(banner)
	# the dais your Fuzzy stands on
	_spot = Node3D.new()
	_spot.position = Vector3(0, 0, -1.2)
	_stage.add_child(_spot)
	var trim := Art.shiny(Art.GOLD, 0.3)
	Art.cyl(_spot, 1.5, 1.65, 0.22, Vector3(0, 0.11, 0), dark, Vector3.ZERO, 32)
	Art.cyl(_spot, 1.15, 1.25, 0.2, Vector3(0, 0.32, 0), stone, Vector3.ZERO, 32)
	Art.torus(_spot, 1.1, 1.2, Vector3(0, 0.42, 0), trim)
	Art.cyl(_spot, 1.05, 1.05, 0.02, Vector3(0, 0.43, 0), Art.mat(&"fabric", Color(0.62, 0.12, 0.22), false), Vector3.ZERO, 32)
	for side in [-1.0, 1.0]:
		var brazier := Props.brazier()
		brazier.position = Vector3(side * 2.6, 0, -2.4)
		_stage.add_child(brazier)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + int(side)
		var gold := Props.gold_pile(rng, 0.7)
		gold.position = Vector3(side * 4.6, 0, -6.6)
		_stage.add_child(gold)
		var barrel := Props.barrel()
		barrel.position = Vector3(side * 6.2, 0, -7.4)
		_stage.add_child(barrel)
	# light: moonlight from a high window plus a warm key on the dais
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.32, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.1, 0.26)
	env.fog_density = 0.028
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var key := SpotLight3D.new()
	key.position = Vector3(1.6, 6.5, 3.2)
	key.light_color = Color(1.0, 0.9, 0.76)
	key.light_energy = 9.0
	key.spot_range = 16.0
	key.spot_angle = 24.0
	key.shadow_enabled = true
	_stage.add_child(key)
	key.look_at_from_position(key.position, _spot.position + Vector3(0, 1.0, 0))
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, 150, 0)
	moon.light_color = Color(0.5, 0.6, 1.0)
	moon.light_energy = 0.5
	_stage.add_child(moon)
	var cam := Camera3D.new()
	cam.fov = 34.0
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.75, 6.6), Vector3(0, 1.45, -1.2))
	cam.current = true


## Rebuilds the Fuzzy when the local look changed.
func refresh() -> void:
	var info: Dictionary = Net.local_info
	var look := {"color": info.get("color", Color.WHITE), "pattern": info.get("pattern", 0), "eyes": info.get("eyes", 0), "hat": info.get("hat", 0)}
	if look == _look and _fuzzy:
		return
	_look = look
	var yaw := PI + 0.35
	if _fuzzy:
		yaw = _fuzzy.rotation.y
		_fuzzy.queue_free()
	_fuzzy = GameMain.FUZZY_SCENE.instantiate()
	_fuzzy.preview = true
	_fuzzy.owner_peer = 0
	_fuzzy.fur_color = look.color
	_fuzzy.cosmetics = look
	_fuzzy.position.y = 0.44
	_fuzzy.rotation.y = yaw
	_spot.add_child(_fuzzy)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _fuzzy == null:
		return
	_t += delta
	# a slow look-around so you can see the hat from every side
	_fuzzy.rotation.y = PI + sin(_t * 0.55) * 0.6
