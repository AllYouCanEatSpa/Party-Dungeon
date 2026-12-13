class_name BossAbilities
extends Node3D
## The Boss in person (Throne Room): Crown Toss, Royal Stomp, Decree, and the
## Tantrum at half health. Lives at Main/World/BossAbilities. The Boss's client asks,
## the host decides (cooldowns, hits, damage) and tells everyone what to show.

enum Ability { CROWN_TOSS, ROYAL_STOMP, DECREE }
enum DecreeKind { NO_JUMPING, NO_SPRINTING, KEEP_MOVING }

const DECREE_TEXT := {
	DecreeKind.NO_JUMPING: "NO JUMPING!",
	DecreeKind.NO_SPRINTING: "NO RUNNING IN THE THRONE ROOM!",
	DecreeKind.KEEP_MOVING: "DANCE FOR ME! (keep moving)",
}

var main: Node
## Host: ability -> seconds left. The Boss's client gets a copy for its HUD.
var cooldowns: Dictionary = {}
var tantrum := false
## Everyone: the decree in force (-1 = none) and its time left
var decree := -1
var decree_left := 0.0
var _decree_age := 0.0
## Host: peer -> seconds since they last moved / last got zapped
var _still: Dictionary = {}
var _zapped: Dictionary = {}
var _trap_t := 0.0
var _push_t := 0.0
var _crowns: Array = []  # [{node, origin, dir, t, back, hit:{}}]
var _rng := RandomNumberGenerator.new()


func reset() -> void:
	cooldowns.clear()
	tantrum = false
	decree = -1
	decree_left = 0.0
	_still.clear()
	_zapped.clear()
	for c in _crowns:
		(c.node as Node).queue_free()
	_crowns.clear()
	_rng.seed = hash("throne:%d" % Game.session_seed)


func cooldown_of(a: Ability) -> float:
	var base: float = [Game.rules.crown_toss_cooldown, Game.rules.stomp_cooldown, Game.rules.decree_cooldown][a]
	return base * (Game.rules.tantrum_cooldown_mult if tantrum else 1.0)


func ready_in(a: Ability) -> float:
	return cooldowns.get(a, 0.0)


# --- Boss client ----------------------------------------------------------------------

func request(a: Ability) -> void:
	Net.send(1, self, &"_srv_use", [a])


@rpc("any_peer", "reliable")
func _srv_use(a: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = Net.my_id()
	server_use(sender, a)


## Host: returns "" if the ability went off, else why not.
func server_use(sender: int, a: int) -> String:
	if Game.state != &"THRONE" or not Game.is_boss(sender):
		return "not now"
	var boss := RunRules.boss_form(main)
	if boss == null or boss.state != Fuzzy.State.NORMAL:
		return "no boss"
	if ready_in(a) > 0.0:
		return "cooldown"
	cooldowns[a] = cooldown_of(a)
	match a:
		Ability.CROWN_TOSS:
			var origin := boss.global_position + Vector3.UP * boss.stats.height * 0.6
			NetUtil.broadcast(self, &"_cl_crown", [origin, boss.forward()])
		Ability.ROYAL_STOMP:
			_stomp(boss)
		Ability.DECREE:
			var kind := _rng.randi_range(0, DECREE_TEXT.size() - 1)
			_still.clear()
			_zapped.clear()
			NetUtil.broadcast(self, &"_cl_decree", [kind, Game.rules.decree_time])
		_:
			return "unknown"
	_push_cooldowns()
	return ""


func _stomp(boss: Fuzzy) -> void:
	var pos := boss.global_position
	NetUtil.broadcast(self, &"_cl_stomp_warn", [pos, Game.rules.stomp_radius, Game.rules.stomp_windup])
	await get_tree().create_timer(Game.rules.stomp_windup, false).timeout
	if Game.state != &"THRONE" or not is_instance_valid(boss):
		return
	pos = boss.global_position
	for f in RunRules.heroes(main):
		if not RunRules.is_up(f):
			continue
		var d := f.global_position - pos
		if Vector2(d.x, d.z).length() <= Game.rules.stomp_radius and absf(d.y) < 1.3:
			var away := Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.05 else Vector3.FORWARD
			f.take_damage(Game.rules.stomp_damage, away * 4.0 + Vector3.UP * Game.rules.stomp_launch, "royal_stomp")
	NetUtil.broadcast(self, &"_cl_stomp_boom", [pos, Game.rules.stomp_radius])


func _push_cooldowns() -> void:
	if Game.boss_id != 0:
		Net.send(Game.boss_id, self, &"_cl_cooldowns", [cooldowns, tantrum])


@rpc("authority", "reliable")
func _cl_cooldowns(c: Dictionary, t: bool) -> void:
	cooldowns = c
	tantrum = t


# --- host tick --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for a in cooldowns.keys():
		cooldowns[a] = maxf(cooldowns[a] - delta, 0.0)
	if decree >= 0:
		decree_left -= delta
		_decree_age += delta
		if decree_left <= 0.0:
			decree = -1
	_move_crowns(delta)
	if not multiplayer.is_server() or Game.state != &"THRONE" or main == null:
		return
	var boss := RunRules.boss_form(main)
	if boss == null:
		return
	if not tantrum and boss.hearts > 0 and boss.hearts <= boss.stats.hearts / 2:
		_start_tantrum(boss)
	if decree >= 0 and _decree_age >= Game.rules.decree_grace:
		_police_decree(delta)
	if tantrum:
		_trap_t -= delta
		if _trap_t <= 0.0:
			_trap_t = Game.rules.tantrum_trap_interval
			var lvl := main.level as DungeonLevel
			if lvl and not lvl.arena_traps.is_empty():
				var t: Trap = lvl.arena_traps[_rng.randi_range(0, lvl.arena_traps.size() - 1)]
				if t.is_ready():
					t.server_fire()
	_push_t -= delta
	if _push_t <= 0.0:
		_push_t = 0.5
		_push_cooldowns()


func _start_tantrum(boss: Fuzzy) -> void:
	tantrum = true
	_trap_t = 1.0
	for a in cooldowns:
		cooldowns[a] *= Game.rules.tantrum_cooldown_mult
	boss.start_tantrum(Game.rules.tantrum_speed_mult)
	NetUtil.broadcast(self, &"_cl_tantrum")
	_push_cooldowns()
	_stomp(boss)


@rpc("authority", "call_local", "reliable")
func _cl_tantrum() -> void:
	tantrum = true
	var boss := RunRules.boss_form(main) if main else null
	if boss:
		boss.tantrum_look()
	Events.banner.emit("TANTRUM!", Color(1, 0.3, 0.25), 2.0)
	Events.camera_shake.emit(0.6)


func _police_decree(delta: float) -> void:
	for f in RunRules.heroes(main):
		if not RunRules.is_up(f):
			continue
		var peer := f.owner_peer
		var speed := Vector2(f.net_vel.x, f.net_vel.z).length()
		if f.is_multiplayer_authority():
			speed = Vector2(f.velocity.x, f.velocity.z).length()
		var broke := false
		match decree:
			DecreeKind.NO_JUMPING:
				broke = f.net_vel.y > 2.5 or (f.is_multiplayer_authority() and f.velocity.y > 2.5)
			DecreeKind.NO_SPRINTING:
				broke = speed > f.stats.walk_speed + 0.6
			DecreeKind.KEEP_MOVING:
				_still[peer] = (_still.get(peer, 0.0) + delta) if speed < 0.5 else 0.0
				broke = _still[peer] > 1.5
		var now := Time.get_ticks_msec() / 1000.0
		if broke and now - _zapped.get(peer, -100.0) >= Game.rules.decree_zap_interval:
			_zapped[peer] = now
			_still[peer] = 0.0
			f.take_damage(Game.rules.decree_damage, Vector3.UP * 4.0, "decree")
			Fx.puff(get_tree(), f.global_position + Vector3.UP * 1.2, Color(1, 0.95, 0.3))


@rpc("authority", "call_local", "reliable")
func _cl_decree(kind: int, time: float) -> void:
	decree = kind
	decree_left = time
	_decree_age = 0.0
	Events.banner.emit("DECREE: " + DECREE_TEXT.get(kind, "?"), Color(1, 0.85, 0.3), 2.5)


# --- Crown Toss (everyone animates, host hits) --------------------------------------

@rpc("authority", "call_local", "reliable")
func _cl_crown(origin: Vector3, dir: Vector3) -> void:
	var m := MeshInstance3D.new()
	var c := TorusMesh.new()
	c.inner_radius = 0.22
	c.outer_radius = 0.4
	m.mesh = c
	m.material_override = GrayBox.material(Color(1, 0.82, 0.2))
	add_child(m)
	m.global_position = origin
	_crowns.append({"node": m, "origin": origin, "dir": Vector3(dir.x, 0, dir.z).normalized(), "t": 0.0, "hit": {}})


func _move_crowns(delta: float) -> void:
	var out_time := Game.rules.crown_toss_range / Game.rules.crown_toss_speed
	var boss := RunRules.boss_form(main) if main else null
	for c in _crowns.duplicate():
		c.t += delta
		var node := c.node as Node3D
		var pos: Vector3
		if c.t <= out_time:
			pos = c.origin + c.dir * Game.rules.crown_toss_speed * c.t
		else:
			# on its way back to the Boss's head
			var home: Vector3 = boss.global_position + Vector3.UP * boss.stats.height * 0.6 if boss and is_instance_valid(boss) else c.origin
			var to := home - node.global_position
			if to.length() < 0.6 or c.t > out_time * 3.0:
				node.queue_free()
				_crowns.erase(c)
				continue
			pos = node.global_position + to.normalized() * minf(Game.rules.crown_toss_speed * 1.2 * delta, to.length())
			if c.hit.size() > 0 and not c.has("cleared"):
				c.hit = {}  # it can hit each Hero once on the way out and once on the way back
				c.cleared = true
		node.global_position = pos
		node.rotation.y += delta * 18.0
		if multiplayer.is_server() and main and Game.state == &"THRONE":
			for f in RunRules.heroes(main):
				if RunRules.is_up(f) and not c.hit.has(f.owner_peer) and f.global_position.distance_to(pos - Vector3.UP * 0.6) < 1.1:
					c.hit[f.owner_peer] = true
					var away := (f.global_position - pos)
					away.y = 0
					f.take_damage(Game.rules.crown_toss_damage, away.normalized() * Game.rules.crown_toss_knockback + Vector3.UP * 3.0, "crown_toss")


func crown_count() -> int:
	return _crowns.size()


# --- Stomp visuals ------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _cl_stomp_warn(pos: Vector3, radius: float, windup: float) -> void:
	var ring := _ring(pos, radius, Color(1, 0.3, 0.2, 0.35))
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(1, 1, 1), windup).from(Vector3(0.2, 1, 0.2))
	tw.tween_callback(ring.queue_free)


@rpc("authority", "call_local", "reliable")
func _cl_stomp_boom(pos: Vector3, radius: float) -> void:
	Sfx.play("stomp", pos)
	var ring := _ring(pos, radius, Color(1, 0.8, 0.4, 0.8))
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(1.3, 1, 1.3), 0.25)
	tw.parallel().tween_property(ring.material_override, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(ring.queue_free)
	Events.camera_shake.emit(0.35)


func _ring(pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.05
	m.mesh = c
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	add_child(m)
	m.global_position = pos + Vector3.UP * 0.05
	return m
