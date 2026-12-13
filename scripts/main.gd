extends Node
## Root of the game. Builds the scene tree from DEVELOPMENT_PHASES.md §2.7,
## shows the lobby, and loads a level on every peer when a session starts.

const FUZZY_SCENE := preload("res://scenes/fuzzy/fuzzy.tscn")

var world: Node3D
var dungeon: Node3D
var players: Node3D
var props: Node3D
var player_spawner: MultiplayerSpawner
var prop_spawner: MultiplayerSpawner
var hero_camera: HeroCamera
var ui: CanvasLayer
var hero_hud: HeroHUD
var lobby: LobbyUI
var level: Node3D
var overseer: OverseerCamera
var gaze: Gaze
var boss_sight: BossSight
var boss_hud: BossHUD
var crowning_ui: CrowningUI
var _downed_for := 0.0


func _ready() -> void:
	world = _add(self, Node3D.new(), "World")
	dungeon = _add(world, Node3D.new(), "Dungeon")
	players = _add(world, Node3D.new(), "Players")
	_add(world, Node3D.new(), "Monsters")
	_add(world, Node3D.new(), "Eggs")
	props = _add(world, Node3D.new(), "Props")
	player_spawner = _make_spawner("PlayerSpawner", players, _spawn_player)
	prop_spawner = _make_spawner("PropSpawner", props, _spawn_prop)
	hero_camera = _add(self, HeroCamera.new(), "HeroCamera")
	overseer = _add(self, OverseerCamera.new(), "OverseerCamera")
	overseer.deactivate()
	gaze = _add(world, Gaze.new(), "Gaze")
	boss_sight = BossSight.new()
	boss_sight.main = self
	_add(world, boss_sight, "BossSight")
	ui = _add(self, CanvasLayer.new(), "UI")
	hero_hud = _add(ui, HeroHUD.new(), "HeroHUD")
	boss_hud = _add(ui, BossHUD.new(), "BossHUD")
	boss_hud.camera = overseer
	boss_hud.visible = false
	crowning_ui = _add(ui, CrowningUI.new(), "Crowning")
	var overlay := DebugOverlay.new()
	overlay.main = self
	_add(ui, overlay, "DebugOverlay")
	lobby = _add(ui, LobbyUI.new(), "Lobby")

	Game.session_started.connect(_on_session_started)
	Game.session_ended.connect(_on_session_ended)
	Game.state_entered.connect(_on_state_entered)
	Events.player_registered.connect(_on_player_registered)
	Events.player_unregistered.connect(_on_player_unregistered)
	Net.server_closed.connect(func(_r): _on_session_ended())
	_apply_launch_args()


func _make_spawner(spawner_name: String, target: Node, fn: Callable) -> MultiplayerSpawner:
	var s := MultiplayerSpawner.new()
	s.name = spawner_name
	world.add_child(s)
	s.spawn_path = s.get_path_to(target)
	s.spawn_function = fn
	return s


func _apply_launch_args() -> void:
	if LaunchArgs.has("name"):
		Net.set_local_name(LaunchArgs.get_str("name"))
	if LaunchArgs.has("color"):
		Net.set_local_color(Color.from_string(LaunchArgs.get_str("color"), Color.WHITE))
	if LaunchArgs.has("boss"):
		if LaunchArgs.has("host"):
			Game.request_forced_boss.call_deferred()
		else:
			Net.connection_succeeded.connect(func(): Game.request_forced_boss(), CONNECT_ONE_SHOT)
	if LaunchArgs.has("host"):
		lobby._on_host()
		if LaunchArgs.has("autostart") and not LaunchArgs.has("scenario"):
			_autostart(LaunchArgs.get_int("autostart", 3))
	elif LaunchArgs.has("join"):
		var addr := LaunchArgs.get_str("join", "127.0.0.1")
		Net.join("127.0.0.1" if addr == "" else addr, LaunchArgs.get_int("port", Net.DEFAULT_PORT))
		if LaunchArgs.has("autoready"):
			Net.connection_succeeded.connect(func(): Net.set_ready(true), CONNECT_ONE_SHOT)
	elif LaunchArgs.has("solo"):
		Game.start_session.call_deferred(LaunchArgs.get_str("level", "playground"))
	if LaunchArgs.has("scenario"):
		var smoke := NetSmoke.new()
		smoke.main = self
		_add(self, smoke, "NetSmoke")


func _autostart(n: int) -> void:
	while Net.players.size() < n or not Net.all_ready():
		await get_tree().create_timer(0.25).timeout
	Game.start_match()


# --- Sessions ---------------------------------------------------------------------

func _on_session_started(level_name: String, seed_value: int) -> void:
	lobby.visible = false
	if level:
		level.queue_free()
	match level_name:
		"dungeon":
			var d := DungeonLevel.new()
			d.seed = seed_value
			d.heroes = clampi(Net.players.size(), ScalingTable.MIN_HEROES, 5)
			level = d
		_:
			level = Playground.new()
	_add(dungeon, level, "Level")
	if level is DungeonLevel:
		Game.report_layout_hash((level as DungeonLevel).layout.layout_hash())
		gaze.level = level
	if multiplayer.is_server():
		var k := 0
		for id in Net.players:
			var existing := players.get_node_or_null(str(id)) as Fuzzy
			if existing:
				existing.debug_command("teleport", [_spawn_point_for(k), 0.0])
			else:
				spawn_player_for(id)
			k += 1
		for n in props.get_children():
			n.queue_free()
		if level.has_method("prop_spawns"):
			for d in level.prop_spawns():
				prop_spawner.spawn(d)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _spawn_point_for(i: int) -> Vector3:
	if level is DungeonLevel:
		return (level as DungeonLevel).spawn_point(i)
	return Playground.SPAWN + Vector3((i % 3 - 1) * 1.6, 0.3, (i / 3) * 1.6)


func spawn_position() -> Vector3:
	if level is DungeonLevel:
		return (level as DungeonLevel).spawn_point(0)
	return Playground.SPAWN


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_regenerate") and multiplayer.is_server() and Game.level == "dungeon":
		Game.start_session("dungeon", (Game.session_seed + 1) % 1000000)


func _on_session_ended() -> void:
	for n in players.get_children() + props.get_children():
		n.queue_free()
	if level:
		level.queue_free()
		level = null
	hero_hud.fuzzy = null
	_use_hero_view()
	boss_sight.reset()
	lobby.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_state_entered(state_name: StringName, _d: Dictionary) -> void:
	# Late joiners arrive mid-match: build the dungeon they missed.
	if level == null and state_name != &"LOBBY" and state_name != &"CROWNING" and state_name != &"SANDBOX":
		_on_session_started(Game.level, Game.session_seed)
	var dl := level as DungeonLevel
	match state_name:
		&"CROWNING":
			_fly_off_later()
		&"BOSS_PREP":
			if multiplayer.is_server():
				var boss_fuzzy := players.get_node_or_null(str(Game.boss_id))
				if boss_fuzzy:
					boss_fuzzy.queue_free()
			if dl:
				dl.apply_boss_decor(Net.player_color(Game.boss_id))
				dl.set_start_barriers(true)
			if Game.local_is_boss():
				_use_boss_view()
		&"RUN":
			if dl:
				dl.set_start_barriers(false)


func _fly_off_later() -> void:
	await get_tree().create_timer(Game.rules.crowning_time * 0.72).timeout
	var f := players.get_node_or_null(str(Game.boss_id)) as Fuzzy
	if f and Game.state == &"CROWNING":
		f.fly_off(Game.rules.crowning_time * 0.25)


func _use_boss_view() -> void:
	var dl := level as DungeonLevel
	var bounds := AABB(Vector3(-40, 0, -40), Vector3(80, 4, 80))
	if dl:
		bounds = dl.layout.rooms[0].aabb
		for r in dl.layout.rooms:
			bounds = bounds.merge(r.aabb)
	overseer.activate(bounds, dl.start_room().global_position if dl else Vector3.ZERO)
	boss_hud.visible = true
	hero_hud.visible = false


func _use_hero_view() -> void:
	overseer.deactivate()
	if hero_camera.camera:
		hero_camera.camera.current = true
	boss_hud.visible = false
	hero_hud.visible = true
	for f in players.get_children():
		(f as Node3D).visible = true


func spawn_player_for(id: int) -> void:
	if players.has_node(str(id)):
		return
	var pos := _spawn_point_for(players.get_child_count())
	player_spawner.spawn({"id": id, "name": Net.player_name(id), "color": Net.player_color(id), "pos": pos})


func _spawn_player(d: Dictionary) -> Node:
	var f: Fuzzy = FUZZY_SCENE.instantiate()
	f.name = str(d.id)
	f.owner_peer = d.id
	f.display_name = d.name
	f.fur_color = d.color
	f.position = d.pos
	if d.id == multiplayer.get_unique_id():
		_attach_local_controls.call_deferred(f)
	return f


func _attach_local_controls(f: Fuzzy) -> void:
	if LaunchArgs.has("bot"):
		_add(f, WanderBot.new(), "Bot")
	else:
		var pi := PlayerInput.new()
		pi.camera = hero_camera
		_add(f, pi, "PlayerInput")
	hero_camera.target = f
	hero_hud.fuzzy = f


func _spawn_prop(d: Dictionary) -> Node:
	var c := Crate.new()
	c.name = d.name
	c.position = d.pos
	return c


func _on_player_registered(id: int) -> void:
	if multiplayer.is_server() and Game.in_session():
		spawn_player_for.call_deferred(id)


func _on_player_unregistered(id: int) -> void:
	if not multiplayer.is_server():
		return
	var f := players.get_node_or_null(str(id)) as Fuzzy
	if f:
		if f.held:
			f.drop_held()
		f.queue_free()


func local_fuzzy() -> Fuzzy:
	return players.get_node_or_null(str(multiplayer.get_unique_id())) as Fuzzy


## Playground sandbox rules: downed Fuzzies pop back up, fallers respawn.
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not Game.in_session():
		return
	for n in players.get_children():
		var f := n as Fuzzy
		if f.state == Fuzzy.State.DOWNED:
			f.set_meta("downed_for", f.get_meta("downed_for", 0.0) + delta)
			if f.get_meta("downed_for") > 3.0:
				f.set_meta("downed_for", 0.0)
				f.revive(f.stats.hearts)
		if f.net_pos.y < -20:
			f.debug_command("teleport", [spawn_position(), 0.0])
	for n in props.get_children():
		if (n as Node3D).global_position.y < -20:
			(n as RigidBody3D).linear_velocity = Vector3.ZERO
			(n as Node3D).global_position = spawn_position() + Vector3(0, 2, 0)


func _add(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node
