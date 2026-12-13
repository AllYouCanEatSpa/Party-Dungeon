class_name GameMain
extends Node
## Root of the game. Builds the scene tree from DEVELOPMENT_PHASES.md §2.7,
## shows the lobby, and loads a level on every peer when a session starts.

const FUZZY_SCENE := preload("res://scenes/fuzzy/fuzzy.tscn")

var world: Node3D
var dungeon: Node3D
var players: Node3D
var props: Node3D
var eggs: Node3D
var monsters: Node3D
var pickups: Node3D
var player_spawner: MultiplayerSpawner
var prop_spawner: MultiplayerSpawner
var egg_spawner: MultiplayerSpawner
var monster_spawner: MultiplayerSpawner
var pickup_spawner: MultiplayerSpawner
var boss_eggs: BossEggs
var natural_spawner: NaturalSpawner
var shop_ui: ShopUI
var _spawn_counter := 0
var hero_camera: HeroCamera
var ui: CanvasLayer
var hero_hud: HeroHUD
var lobby: LobbyUI
var pause_menu: PauseMenu
var level: Node3D
var overseer: OverseerCamera
var gaze: Gaze
var boss_sight: BossSight
var boss_hud: BossHUD
var crowning_ui: CrowningUI
var results_ui: ResultsUI
var boss_abilities: BossAbilities
var radial_menu: RadialMenu
var hero_life: HeroLife
var match_stats: MatchStats
var _downed_for := 0.0


const GROUP := &"game_main"


## The running Main node (works wherever it sits in the tree, e.g. under tests).
static func find(tree: SceneTree) -> GameMain:
	return tree.get_first_node_in_group(GROUP) as GameMain


func _ready() -> void:
	add_to_group(GROUP)
	world = _add(self, Node3D.new(), "World")
	dungeon = _add(world, Node3D.new(), "Dungeon")
	players = _add(world, Node3D.new(), "Players")
	monsters = _add(world, Node3D.new(), "Monsters")
	eggs = _add(world, Node3D.new(), "Eggs")
	props = _add(world, Node3D.new(), "Props")
	pickups = _add(world, Node3D.new(), "Pickups")
	_add(world, Fx.new(), "Fx")
	_add(self, Music.new(), "Music")
	UiTheme.install()  # before any UI is built; reaches Controls under CanvasLayers too
	_add(world, Pings.new(), "Pings")
	_add(world, Projectiles.new(), "Projectiles")
	boss_abilities = BossAbilities.new()
	boss_abilities.main = self
	_add(world, boss_abilities, "BossAbilities")
	hero_life = HeroLife.new()
	hero_life.main = self
	_add(world, hero_life, "HeroLife")
	match_stats = MatchStats.new()
	match_stats.main = self
	_add(world, match_stats, "MatchStats")
	player_spawner = _make_spawner("PlayerSpawner", players, _spawn_player)
	prop_spawner = _make_spawner("PropSpawner", props, _spawn_prop)
	egg_spawner = _make_spawner("EggSpawner", eggs, _spawn_egg_node)
	monster_spawner = _make_spawner("MonsterSpawner", monsters, _spawn_monster_node)
	pickup_spawner = _make_spawner("PickupSpawner", pickups, _spawn_pickup_node)
	boss_eggs = BossEggs.new()
	boss_eggs.main = self
	_add(world, boss_eggs, "BossEggs")
	natural_spawner = NaturalSpawner.new()
	natural_spawner.main = self
	_add(world, natural_spawner, "NaturalSpawner")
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
	hero_hud.visible = false
	crowning_ui = _add(ui, CrowningUI.new(), "Crowning")
	shop_ui = _add(ui, ShopUI.new(), "Shop")
	radial_menu = RadialMenu.new()
	radial_menu.main = self
	radial_menu.camera = hero_camera
	_add(ui, radial_menu, "RadialMenu")
	_add(ui, Banner.new(), "Banner")
	results_ui = _add(ui, ResultsUI.new(), "Results")
	Events.gate_opened.connect(func():
		Events.banner.emit("THE THRONE GATE OPENS!", Color(0.9, 0.8, 1.0), 2.5)
		Events.camera_shake.emit(0.4))
	overseer.boss_eggs = boss_eggs
	boss_hud.boss_eggs = boss_eggs
	Events.egg_hatched.connect(func(_egg, monster_id, pos): if multiplayer.is_server(): spawn_monster(monster_id, pos, false))
	var overlay := DebugOverlay.new()
	overlay.main = self
	_add(ui, overlay, "DebugOverlay")
	lobby = _add(ui, LobbyUI.new(), "Lobby")
	pause_menu = _add(ui, PauseMenu.new(), "Pause")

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
	if LaunchArgs.has("shots"):
		var shot := ShotCam.new()
		shot.main = self
		_add(self, shot, "ShotCam")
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
	hero_life.reset()
	match_stats.reset()
	boss_sight.reset()
	_use_hero_view()
	if multiplayer.is_server() and Game.state == &"CROWNING":
		_clear_world()  # a fresh match: everyone respawns, nothing carries over
	Art.variant = ""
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
		if level is DungeonLevel and not monsters.has_node("ShopBeast"):
			# off to the side, not right behind the Heroes where the camera sits
			var sp := (level as DungeonLevel).spawn_point(0) + Vector3(3.0, 0, 1.0)
			monster_spawner.spawn({"kind": "shop", "pos": sp, "name": "ShopBeast"})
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


## Host: remove every spawned thing right away (the spawners replicate it), so the
## same names can be spawned again in the same frame.
func _clear_world() -> void:
	for n in players.get_children() + props.get_children() + eggs.get_children() + monsters.get_children() + pickups.get_children():
		n.get_parent().remove_child(n)
		n.queue_free()
	if has_node("BossBot"):
		get_node("BossBot").queue_free()


func _on_session_ended() -> void:
	for n in players.get_children() + props.get_children() + eggs.get_children() + monsters.get_children() + pickups.get_children():
		n.queue_free()
	if has_node("BossBot"):
		get_node("BossBot").queue_free()
	if level:
		level.queue_free()
		level = null
	hero_hud.fuzzy = null
	_use_hero_view()
	boss_sight.reset()
	hero_hud.visible = false  # no hearts or stamina bar over the main menu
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
				boss_eggs.reset_supply(Game.hero_ids().size())
				natural_spawner.reset()
				_spawn_gizmo_rack()
			if dl:
				dl.apply_boss_decor(Net.player_color(Game.boss_id))
				dl.set_start_barriers(true)
			if Game.local_is_boss():
				_use_boss_view()
				if LaunchArgs.has("bot") and not has_node("BossBot"):
					_add(self, BossBot.new(), "BossBot")
		&"RUN":
			if dl:
				dl.set_start_barriers(false)
				if multiplayer.is_server():
					_spawn_ghost_orbs(dl)
		&"THRONE":
			boss_abilities.reset()
			Events.banner.emit("KING %s DESCENDS!" % Net.player_name(Game.boss_id).to_upper(), Net.player_color(Game.boss_id).lightened(0.3), 3.0)
			if Game.local_is_boss():
				if has_node("BossBot"):
					get_node("BossBot").queue_free()
				boss_sight.reset()
				_use_hero_view()
		&"RESULTS":
			_finale_moment(_d)


## Victory / defeat moment before the Results card.
func _finale_moment(d: Dictionary) -> void:
	var heroes_won: bool = d.get("winner", "") == "heroes"
	var text := "THE CROWN FALLS!" if heroes_won else "LONG LIVE THE KING!"
	if d.get("reason", "") == "doom":
		text = "DOOM! THE DUNGEON COLLAPSES!"
	Events.banner.emit(text, Color(0.6, 1, 0.6) if heroes_won else Color(1, 0.5, 0.4), Game.rules.finale_moment_time)
	Events.camera_shake.emit(0.5)
	var boss := RunRules.boss_form(self)
	if boss:
		for k in 3:
			Fx._spawn_puff(world, boss.global_position + Vector3.UP * (boss.stats.height + 0.3 * k), Color(1, 0.82, 0.2))
	await get_tree().create_timer(Game.rules.finale_moment_time).timeout
	if Game.state == &"RESULTS":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## Host: the Gizmo rack in the Start room, one Gizmo per Hero, alternating kinds.
func _spawn_gizmo_rack() -> void:
	var dl := level as DungeonLevel
	if dl == null:
		return
	var ids: Array = []
	for def in Tuning.gizmo_defs:
		ids.append(def.id)
	if ids.is_empty():
		return
	ids = rack_order(ids, Game.session_seed)
	var start := dl.start_room()
	var n := Game.hero_ids().size()
	for i in n:
		var x := (i - (n - 1) / 2.0) * 1.2
		var pos := start.global_transform * Vector3(x, 0.3, -start.size.z * 0.5 + 1.6)
		spawn_pickup({"kind": "gizmo", "gizmo": ids[i % ids.size()], "pos": pos})


## Seeded shuffle so each match offers a different spread of gizmos (all distinct when
## there are enough to go round).
static func rack_order(ids: Array, seed_value: int) -> Array:
	var out := ids.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rack:%d" % seed_value)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Host: energy orbs (only ghosts see them) scattered through the main path rooms.
func _spawn_ghost_orbs(dl: DungeonLevel) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("orbs:%d" % Game.session_seed)
	for r in dl.main_path_rooms():
		if r == dl.start_room() or r == dl.throne_room():
			continue
		for i in Game.rules.ghost_orbs_per_room:
			var local := Vector3(rng.randf_range(-0.35, 0.35) * r.size.x, 1.1, rng.randf_range(-0.35, 0.35) * r.size.z)
			spawn_pickup({"kind": "orb", "pos": r.global_transform * local, "value": Game.rules.ghost_orb_energy})


## Host: the Boss enters the Throne Room in person.
func spawn_boss_form() -> void:
	var dl := level as DungeonLevel
	if dl == null or players.has_node(str(Game.boss_id)):
		return
	var id := Game.boss_id
	player_spawner.spawn({"id": id, "name": Net.player_name(id), "color": Net.player_color(id), "pos": dl.throne_seat() + Vector3.UP * 5.0, "boss_form": true})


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
	player_spawner.spawn({"id": id, "name": Net.player_name(id), "color": Net.player_color(id), "pos": pos, "look": Net.player_cosmetics(id)})


func _spawn_player(d: Dictionary) -> Node:
	var f: Fuzzy = FUZZY_SCENE.instantiate()
	f.name = str(d.id)
	f.owner_peer = d.id
	f.display_name = d.name
	f.fur_color = d.color
	f.position = d.pos
	f.is_boss_form = d.get("boss_form", false)
	f.cosmetics = d.get("look", {})
	if d.id == multiplayer.get_unique_id():
		_attach_local_controls.call_deferred(f)
	return f


func _attach_local_controls(f: Fuzzy) -> void:
	if LaunchArgs.has("bot"):
		var bot: Node = WanderBot.new()
		if f.is_boss_form:
			bot = BossFormBot.new()
		elif Game.level == "dungeon":
			bot = HeroBot.new()
		_add(f, bot, "Bot")
	else:
		var pi := PlayerInput.new()
		pi.camera = hero_camera
		_add(f, pi, "PlayerInput")
		if f.is_boss_form:
			_add(f, BossFormInput.new(), "BossFormInput")
	hero_camera.target = f
	hero_hud.fuzzy = f


# --- Eggs, monsters, pickups (host calls these; spawners replicate) ------------------

func _next_name(prefix: String) -> String:
	_spawn_counter += 1
	return "%s%d" % [prefix, _spawn_counter]


func spawn_egg(egg_id: String, pos: Vector3) -> void:
	match_stats.note_egg_dropped()
	egg_spawner.spawn({"id": egg_id, "pos": pos, "name": _next_name("Egg")})


func spawn_monster(monster_id: String, pos: Vector3, natural: bool) -> void:
	monster_spawner.spawn({"kind": "monster", "id": monster_id, "pos": pos, "natural": natural, "name": _next_name("Monster")})


func spawn_pickup(d: Dictionary) -> void:
	var data := d.duplicate()
	data["name"] = _next_name(String(d.get("kind", "coin")).capitalize())
	pickup_spawner.spawn(data)


func _spawn_egg_node(d: Dictionary) -> Node:
	var e := Egg.new()
	e.def = Tuning.egg_def(d.id)
	e.name = d.name
	e.position = d.pos
	return e


func _spawn_monster_node(d: Dictionary) -> Node:
	if d.get("kind", "monster") == "shop":
		var s := ShopBeast.new()
		s.name = d.name
		s.position = d.pos
		return s
	var m := Monster.new()
	m.def = Tuning.monster_def(d.id)
	m.natural = d.natural
	m.name = d.name
	m.position = d.pos
	return m


func _spawn_pickup_node(d: Dictionary) -> Node:
	return Pickup.from_data(d, d.name)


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
		if f.state == Fuzzy.State.DOWNED and Game.state == &"SANDBOX":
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
