extends Node
## Root of the game. Builds the scene tree from DEVELOPMENT_PHASES.md §2.7.

const FUZZY_SCENE := preload("res://scenes/fuzzy/fuzzy.tscn")

var world: Node3D
var dungeon: Node3D
var players: Node3D
var hero_camera: HeroCamera
var ui: CanvasLayer
var hero_hud: HeroHUD
var local_fuzzy: Fuzzy
var _downed_for := 0.0


func _ready() -> void:
	world = _add(self, Node3D.new(), "World")
	dungeon = _add(world, Node3D.new(), "Dungeon")
	players = _add(world, Node3D.new(), "Players")
	_add(world, Node3D.new(), "Monsters")
	_add(world, Node3D.new(), "Eggs")
	ui = _add(self, CanvasLayer.new(), "UI")

	var playground := Playground.new()
	_add(dungeon, playground, "Playground")

	local_fuzzy = FUZZY_SCENE.instantiate()
	local_fuzzy.position = Playground.SPAWN
	_add(players, local_fuzzy, "Fuzzy")
	hero_camera = _add(self, HeroCamera.new(), "HeroCamera")
	hero_camera.target = local_fuzzy
	var pi := PlayerInput.new()
	pi.camera = hero_camera
	_add(local_fuzzy, pi, "PlayerInput")

	hero_hud = _add(ui, HeroHUD.new(), "HeroHUD")
	hero_hud.fuzzy = local_fuzzy


## Sandbox rule for the playground: a downed Fuzzy pops back up after a moment.
func _physics_process(delta: float) -> void:
	if local_fuzzy == null:
		return
	if local_fuzzy.state == Fuzzy.State.DOWNED:
		_downed_for += delta
		if _downed_for > 3.0:
			local_fuzzy.revive(local_fuzzy.stats.hearts)
	else:
		_downed_for = 0.0
	if local_fuzzy.global_position.y < -20:
		local_fuzzy.global_position = Playground.SPAWN
		local_fuzzy.velocity = Vector3.ZERO


func _add(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node
