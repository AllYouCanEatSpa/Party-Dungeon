class_name Puzzle
extends Node3D
## Co-op puzzle in a Puzzle Room (plan Phase 9). Solving it unlocks a vault chest
## (tier 3 weapon) and bursts out some coins. The type comes from the seed, so every
## machine builds the same puzzle; the host decides when it's solved.
##   LEVERS  two levers far apart, pulled (grab) within LEVER_WINDOW of each other
##   PLATES  a plate per Hero (2-3), all stood on at once
##   SCALE   two pans that must hold the same number of Fuzzies for SCALE_HOLD seconds
##   LEDGE   the vault sits on a high ledge: throw a friend up there (or Pogo)

enum Kind { LEVERS, PLATES, SCALE, LEDGE }

const LEVER_WINDOW := 1.5
const SCALE_HOLD := 2.0
const LEDGE_HEIGHT := 2.6
const REWARD_COINS := 5

var kind: Kind = Kind.LEVERS
var room: DungeonRoom
var heroes := 3
var solved := false
var vault: WeaponChest
var levers: Array[Node3D] = []
var plates: Array[Node3D] = []
var _lever_t: Array[float] = []
var _scale_t := 0.0
var _plate_mats: Array[StandardMaterial3D] = []


static func kind_for(seed_value: int, room_index: int) -> Kind:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("puzzle:%d:%d" % [seed_value, room_index])
	return rng.randi_range(0, Kind.size() - 1) as Kind


class Lever extends StaticBody3D:
	var puzzle: Puzzle
	var index := 0
	var interact_range := 2.2
	var handle: Node3D

	func interact(_f: Fuzzy) -> void:
		if puzzle:
			puzzle.pull(index)


func _ready() -> void:
	var w := room.size.x
	var d := room.size.z
	vault = WeaponChest.new()
	vault.name = "Vault"
	vault.locked = true
	vault.room_index = room.index
	match kind:
		Kind.LEVERS:
			for k in 2:
				var lv := Lever.new()
				lv.name = "Lever%d" % k
				lv.puzzle = self
				lv.index = k
				lv.position = Vector3((k * 2 - 1) * (w / 2 - 1.2), 0, 0)
				lv.add_to_group(Pickup.INTERACT_GROUP)
				GrayBox.box(lv, "Post", Vector3(0.3, 1.0, 0.3), Vector3(0, 0.5, 0), Color.WHITE, &"stone_wall")
				Art.box(lv, Vector3(0.44, 0.14, 0.44), Vector3(0, 0.07, 0), Art.mat(&"stone_floor", RoomKit.TRIM))
				Art.box(lv, Vector3(0.4, 0.12, 0.4), Vector3(0, 1.0, 0), Art.mat(&"metal", Art.BRASS, false))
				lv.handle = Node3D.new()
				lv.handle.position.y = 1.0
				lv.add_child(lv.handle)
				Art.cyl(lv.handle, 0.035, 0.045, 0.7, Vector3(0, 0.35, 0), Art.shiny(Art.STEEL), Vector3.ZERO, 8)
				Art.ball(lv.handle, 0.11, Vector3(0, 0.72, 0), Art.paint(Color(0.9, 0.2, 0.2), 0.25))
				lv.handle.rotation.x = -0.6
				add_child(lv)
				levers.append(lv)
				_lever_t.append(-100.0)
			vault.position = Vector3(0, 0, -d / 2 + 1.4)
		Kind.PLATES, Kind.SCALE:
			var n := clampi(heroes, 2, 3) if kind == Kind.PLATES else 2
			for k in n:
				var p := Node3D.new()
				p.name = "Plate%d" % k
				var x := (k - (n - 1) / 2.0) * (w / maxf(n, 2) * 0.9)
				p.position = Vector3(x, 0, 1.0)
				var mi := MeshInstance3D.new()
				var bm: Mesh = BoxMesh.new() if kind == Kind.PLATES else CylinderMesh.new()
				if bm is BoxMesh:
					(bm as BoxMesh).size = Vector3(1.5, 0.08, 1.5)
				else:
					(bm as CylinderMesh).top_radius = 0.9
					(bm as CylinderMesh).bottom_radius = 0.9
					(bm as CylinderMesh).height = 0.08
				mi.mesh = bm
				mi.position.y = 0.04
				var mat := Art.live(&"metal", Color(0.45, 0.65, 0.95) if kind == Kind.PLATES else Art.BRASS)
				mi.material_override = mat
				p.add_child(mi)
				_plate_mats.append(mat)
				add_child(p)
				plates.append(p)
			vault.position = Vector3(0, 0, -d / 2 + 1.4)
		Kind.LEDGE:
			var ledge := GrayBox.box(self, "Ledge", Vector3(2.4, LEDGE_HEIGHT, 2.0), Vector3(0, LEDGE_HEIGHT / 2, -d / 2 + 1.5), GrayBox.WALL)
			Art.box(ledge, Vector3(2.56, 0.16, 2.16), Vector3(0, LEDGE_HEIGHT / 2 - 0.06, 0), Art.mat(&"stone_floor", RoomKit.TRIM))
			ledge.name = "Ledge"
			vault.position = Vector3(0, LEDGE_HEIGHT, -d / 2 + 1.5)
			vault.locked = false  # getting up there is the puzzle
			solved = true
	add_child(vault)


func _is_hero(f: Fuzzy) -> bool:
	return f.state != Fuzzy.State.GHOST and f.state != Fuzzy.State.CARRIED and not f.is_boss_form


## Host: a Hero pulled a lever.
func pull(i: int) -> void:
	if not multiplayer.is_server() or solved or kind != Kind.LEVERS:
		return
	NetUtil.broadcast(self, &"_cl_lever", [i])
	_lever_t[i] = Time.get_ticks_msec() / 1000.0
	if absf(_lever_t[0] - _lever_t[1]) <= LEVER_WINDOW:
		_solve()


@rpc("authority", "call_local", "reliable")
func _cl_lever(i: int) -> void:
	var lv := levers[i] as Lever
	var tw := create_tween()
	tw.tween_property(lv.handle, "rotation:x", 0.6, 0.12)
	tw.tween_interval(LEVER_WINDOW)
	tw.tween_property(lv.handle, "rotation:x", -0.6, 0.3)


## Fuzzies standing on each plate (everyone runs this for the glow).
func plate_counts() -> Array[int]:
	var out: Array[int] = []
	for p in plates:
		var c := 0
		for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
			var f := n as Fuzzy
			if not _is_hero(f):
				continue
			var d := f.global_position - p.global_position
			if Vector2(d.x, d.z).length() < 0.95 and absf(d.y) < 0.8:
				c += 1
		out.append(c)
	return out


func _physics_process(delta: float) -> void:
	if plates.is_empty():
		return
	var counts := plate_counts()
	for k in counts.size():
		_plate_mats[k].emission = Color(0.3, 0.6, 1.0) * 0.6 if counts[k] > 0 else Color.BLACK
	if solved or not multiplayer.is_server():
		return
	match kind:
		Kind.PLATES:
			if counts.min() > 0:
				_solve()
		Kind.SCALE:
			if counts[0] > 0 and counts[0] == counts[1]:
				_scale_t += delta
				if _scale_t >= SCALE_HOLD:
					_solve()
			else:
				_scale_t = 0.0


func _solve() -> void:
	if solved:
		return
	NetUtil.broadcast(self, &"_cl_solved")
	Pickup.drop_coins(get_tree(), vault.global_position + Vector3.UP, REWARD_COINS)


@rpc("authority", "call_local", "reliable")
func _cl_solved() -> void:
	solved = true
	vault.locked = false
	for m in _plate_mats:
		m.emission = Color(0.4, 1.0, 0.5)
	Events.puzzle_solved.emit(self)
	Events.banner.emit("PUZZLE SOLVED!", Color(0.5, 1, 0.7), 2.0)
