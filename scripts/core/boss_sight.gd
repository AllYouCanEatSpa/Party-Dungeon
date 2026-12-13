class_name BossSight
extends Node
## Host-side Boss Sight (GDD §8.2). The Boss sees a Hero when the Hero is within the
## sight radius of a READY trap (or a monster / egg, from Phase 5), or while the Hero
## makes noise (bonk, jump, throw, sprint; voice from Phase 8). Only the Boss receives
## the result, a few times a second. The Boss's client shows visible Heroes and
## last-known-position markers for the rest.

const EYES_GROUP := &"boss_eyes"  ## nodes with a `sight_radius` and is_seeing() -> bool

var main: Node
## Host: peer -> time (s) until which the Hero counts as noisy
var _noisy: Dictionary = {}
var _t := 0.0
var _now := 0.0
## Boss client: peer -> position, from the last update
var visible_heroes: Dictionary = {}
## Boss client: peer -> [position, age]
var last_known: Dictionary = {}
var _markers: Dictionary = {}


func _ready() -> void:
	Events.fuzzy_noise.connect(_on_noise)


func _on_noise(f: Node, loudness: float) -> void:
	if loudness > 0.05:
		_noisy[(f as Fuzzy).owner_peer] = _now + Game.rules.noise_reveal_time * (0.5 + loudness)


func _process(delta: float) -> void:
	_now += delta
	# In the Throne Room the Boss is down there in person and sees everything.
	if Game.local_is_boss() and Game.state in [&"BOSS_PREP", &"RUN"]:
		_update_boss_view(delta)
	if not multiplayer.is_server() or Game.state != &"RUN":
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = Game.rules.sight_update_interval
	var seen := compute_visible(_hero_infos(), _eyes(), _noisy, _now)
	Net.send(Game.boss_id, self, &"_boss_sight", [seen])


func _hero_infos() -> Array:
	var out: Array = []
	if main == null:
		return out
	for n in main.players.get_children():
		var f := n as Fuzzy
		if f.owner_peer == Game.boss_id or f.state == Fuzzy.State.GHOST:
			continue
		var h := Vector2(f.net_vel.x, f.net_vel.z).length()
		out.append({"peer": f.owner_peer, "pos": f.global_position, "sprinting": h > f.stats.walk_speed + 0.5})
	return out


func _eyes() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group(Trap.GROUP):
		var t := n as Trap
		if t.is_ready():
			out.append({"pos": t.global_position, "radius": t.def.sight_radius})
	for n in get_tree().get_nodes_in_group(EYES_GROUP):
		if n.has_method("is_seeing") and n.is_seeing():
			out.append({"pos": (n as Node3D).global_position, "radius": n.sight_radius})
	return out


## Pure: which Heroes the Boss can see. Returns peer -> position.
static func compute_visible(heroes: Array, eyes: Array, noisy: Dictionary, now: float) -> Dictionary:
	var seen := {}
	for h in heroes:
		var p: Vector3 = h.pos
		var visible: bool = h.get("sprinting", false) or noisy.get(h.peer, -1.0) > now
		if not visible:
			for e in eyes:
				var d := Vector2(p.x - e.pos.x, p.z - e.pos.z).length()
				if d <= e.radius and absf(p.y - e.pos.y) < 3.0:
					visible = true
					break
		if visible:
			seen[h.peer] = p
	return seen


@rpc("authority", "unreliable_ordered")
func _boss_sight(seen: Dictionary) -> void:
	for peer in visible_heroes:
		if not seen.has(peer):
			last_known[peer] = [visible_heroes[peer], 0.0]
	for peer in seen:
		last_known.erase(peer)
	visible_heroes = seen


## Boss client: hide Heroes the Boss can't see, and fade last-known markers.
func _update_boss_view(delta: float) -> void:
	if main == null:
		return
	for n in main.players.get_children():
		var f := n as Fuzzy
		if f.owner_peer == Game.boss_id:
			continue
		f.visible = visible_heroes.has(f.owner_peer)
	for peer in last_known.keys():
		last_known[peer][1] += delta
		if last_known[peer][1] > Game.rules.last_known_fade_time:
			last_known.erase(peer)
	for peer in _markers.keys():
		if not last_known.has(peer):
			_markers[peer].queue_free()
			_markers.erase(peer)
	for peer in last_known:
		if not _markers.has(peer):
			_markers[peer] = _make_marker(Net.player_color(peer))
		var m: MeshInstance3D = _markers[peer]
		m.global_position = last_known[peer][0] + Vector3.UP * 0.7
		var mat := m.material_override as StandardMaterial3D
		mat.albedo_color.a = 0.6 * (1.0 - last_known[peer][1] / Game.rules.last_known_fade_time)


func _make_marker(color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.42
	mesh.height = 1.32
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	main.world.add_child(m)
	return m


func reset() -> void:
	visible_heroes.clear()
	last_known.clear()
	_noisy.clear()
	for peer in _markers:
		_markers[peer].queue_free()
	_markers.clear()
