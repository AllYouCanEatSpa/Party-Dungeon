extends Node
## Root of the game. Builds the scene tree from DEVELOPMENT_PHASES.md §2.7.

const FUZZY_SCENE := preload("res://scenes/fuzzy/fuzzy.tscn")
const TEST_ROOM := preload("res://scenes/dungeon/test_room.gd")

var world: Node3D
var dungeon: Node3D
var players: Node3D
var hero_camera: Camera3D


func _ready() -> void:
	world = _add(self, Node3D.new(), "World")
	dungeon = _add(world, Node3D.new(), "Dungeon")
	players = _add(world, Node3D.new(), "Players")
	_add(world, Node3D.new(), "Monsters")
	_add(world, Node3D.new(), "Eggs")
	_add(self, CanvasLayer.new(), "UI")

	var room := Node3D.new()
	room.set_script(TEST_ROOM)
	_add(dungeon, room, "TestRoom")

	var fuzzy := FUZZY_SCENE.instantiate()
	_add(players, fuzzy, "Fuzzy")

	hero_camera = _add(self, Camera3D.new(), "HeroCamera")
	hero_camera.position = Vector3(0, 2.4, 4.5)
	hero_camera.look_at_from_position(hero_camera.position, Vector3(0, 0.8, 0))


func _add(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node
