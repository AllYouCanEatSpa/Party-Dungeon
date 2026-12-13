class_name Trap
extends Node3D
## Base class for Boss traps: READY → TELEGRAPH → ACTIVE → COOLDOWN → READY.
## The Boss asks the host to fire; the host validates and broadcasts "fire"; every
## peer plays the same telegraph; only the host checks hits (plan §2.2).

signal fired
signal phase_changed(phase: Phase)

enum Phase { READY, TELEGRAPH, ACTIVE, COOLDOWN }

const GROUP := &"traps"
const PICK_LAYER := 1 << 10

var def: TrapDef
var room_index := -1
var socket_index := -1
var level: Node  ## DungeonLevel (untyped to avoid a cyclic class reference)
var phase: Phase = Phase.READY
var timer := 0.0
var _hit_this_activation: Dictionary = {}
var pick_area: Area3D


func _ready() -> void:
	add_to_group(GROUP)
	_build()
	pick_area = Area3D.new()
	pick_area.name = "Pick"
	pick_area.collision_layer = PICK_LAYER
	pick_area.collision_mask = 0
	pick_area.monitoring = false
	pick_area.monitorable = true
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = pick_size()
	cs.shape = box
	cs.position.y = box.size.y / 2
	pick_area.add_child(cs)
	add_child(pick_area)


## Subclasses build their visuals here.
func _build() -> void:
	pass


func pick_size() -> Vector3:
	return Vector3(2.6, 1.0, 2.6)


func is_ready() -> bool:
	return phase == Phase.READY


## 0 = just fired, 1 = ready
func readiness() -> float:
	match phase:
		Phase.READY:
			return 1.0
		Phase.COOLDOWN:
			return 1.0 - timer / maxf(def.cooldown * BossPerks.trap_cooldown_mult(Game.boss_perk), 0.01)
	return 0.0


# --- firing -----------------------------------------------------------------------

## Called on the Boss's machine when they click this trap.
func request_fire() -> void:
	Net.send(1, self, &"_srv_request_fire", [])


@rpc("any_peer", "reliable")
func _srv_request_fire() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = Net.my_id()
	if not Game.can_fire_traps(sender):
		return
	server_fire()


## Host only. Returns true if the trap fired.
func server_fire() -> bool:
	if not multiplayer.is_server() or phase != Phase.READY:
		return false
	if Net.is_online():
		_cl_fire.rpc()
	else:
		_cl_fire()
	return true


@rpc("authority", "call_local", "reliable")
func _cl_fire() -> void:
	_hit_this_activation.clear()
	_set_phase(Phase.TELEGRAPH, def.telegraph_time)
	Sfx.play("tele_" + def.id, global_position, 0.0)
	_on_telegraph()
	fired.emit()


func _physics_process(delta: float) -> void:
	if phase == Phase.READY:
		return
	timer -= delta
	if phase == Phase.ACTIVE and multiplayer.is_server():
		_host_active(delta)
	if phase == Phase.TELEGRAPH:
		_telegraph_tick(1.0 - timer / maxf(def.telegraph_time, 0.01))
	if timer > 0.0:
		return
	match phase:
		Phase.TELEGRAPH:
			_set_phase(Phase.ACTIVE, def.active_time)
			Sfx.play("snap", global_position)
			_on_active()
		Phase.ACTIVE:
			_set_phase(Phase.COOLDOWN, def.cooldown * BossPerks.trap_cooldown_mult(Game.boss_perk))
			_on_cooldown()
		Phase.COOLDOWN:
			_set_phase(Phase.READY, 0.0)
			_on_ready()


func _set_phase(p: Phase, t: float) -> void:
	phase = p
	timer = t
	phase_changed.emit(p)


# --- hooks for subclasses ----------------------------------------------------------

func _on_telegraph() -> void:
	pass


func _telegraph_tick(_progress: float) -> void:
	pass


func _on_active() -> void:
	pass


## Host only, every physics frame while ACTIVE.
func _host_active(_delta: float) -> void:
	pass


func _on_cooldown() -> void:
	pass


func _on_ready() -> void:
	pass


# --- helpers ----------------------------------------------------------------------

## Fuzzies whose feet are inside a local-space box around the trap.
func fuzzies_in_box(half_extents: Vector3, height: float = 1.5) -> Array[Fuzzy]:
	var out: Array[Fuzzy] = []
	var inv := global_transform.affine_inverse()
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := n as Fuzzy
		if f.state == Fuzzy.State.GHOST or f.state == Fuzzy.State.CARRIED:
			continue
		var p := inv * f.global_position
		if absf(p.x) <= half_extents.x and absf(p.z) <= half_extents.z and p.y >= -0.3 and p.y <= height:
			out.append(f)
	return out


## Host only: hit a Fuzzy at most once per activation.
func hit_once(f: Fuzzy, impulse: Vector3) -> void:
	if _hit_this_activation.has(f):
		return
	_hit_this_activation[f] = true
	f.take_damage(def.damage, impulse, def.id)
	Events.trap_hit.emit(self, f)


static func create(trap_def: TrapDef) -> Trap:
	var script: Script = load(trap_def.script_path)
	var t: Trap = script.new()
	t.def = trap_def
	return t
