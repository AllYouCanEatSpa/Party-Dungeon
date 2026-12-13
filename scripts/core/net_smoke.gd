class_name NetSmoke
extends Node
## Automated multi-process network test, driven by the host. Every instance is
## launched with --scenario=<name>; see tools/net_smoke.sh.
##   throw: two Fuzzies are lined up, one grabs and throws the other, a third gets
##          bonked; then every client reports where it sees every Fuzzy and the host
##          checks they agree.

var main: Node
var _reports: Dictionary = {}
var _failures: PackedStringArray = []


func _ready() -> void:
	if multiplayer.is_server():
		_run_host.call_deferred()
	else:
		get_tree().create_timer(300.0 if LaunchArgs.get_str("scenario") == "full" else 60.0).timeout.connect(func(): print("NETSMOKE client timeout"); get_tree().quit(2))


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _run_host() -> void:
	var want := LaunchArgs.get_int("autostart", 2)
	var deadline := Time.get_ticks_msec() + 30000
	while (Net.players.size() < want or not Net.all_ready()) and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	if Net.players.size() < want:
		_finish(["only %d of %d players joined" % [Net.players.size(), want]])
		return
	if LaunchArgs.get_str("scenario") == "dungeon":
		await _run_dungeon(want)
		return
	if LaunchArgs.get_str("scenario") == "match":
		await _run_match(want)
		return
	if LaunchArgs.get_str("scenario") == "eggs":
		await _run_eggs(want)
		return
	if LaunchArgs.get_str("scenario") == "voice":
		await _run_voice(want)
		return
	if LaunchArgs.get_str("scenario") == "full":
		await _run_full(want)
		return
	Game.start_session("playground", 1234)
	await _wait(2.0)
	var fz: Array = main.players.get_children()
	if fz.size() != want:
		_failures.append("host sees %d Fuzzies, expected %d" % [fz.size(), want])
	var ids := Net.players.keys()
	ids.sort()
	ids.reverse()  # prefer client-owned Fuzzies so RPCs really cross the network
	var a := main.players.get_node(str(ids[0])) as Fuzzy
	var b := main.players.get_node(str(ids[1])) as Fuzzy
	# --- grab & throw a teammate
	a.debug_command("teleport", [Vector3(0, 0.3, 10), 0.0])
	b.debug_command("teleport", [Vector3(0, 0.3, 9.1), 0.0])
	await _wait(1.0)
	for f in fz:
		print("NETSMOKE pre-grab %s at %s state %s" % [f.name, (f as Fuzzy).net_pos, Fuzzy.State.keys()[(f as Fuzzy).state]])
	a.debug_command("grab")
	await _wait(0.6)
	if b.state != Fuzzy.State.CARRIED:
		_failures.append("grab: B state is %s, expected CARRIED" % Fuzzy.State.keys()[b.state])
	var before := b.net_pos
	a.debug_command("throw")
	await _wait(1.5)
	var thrown := before.z - b.net_pos.z
	print("NETSMOKE throw distance %.2f m" % thrown)
	if thrown < 3.0:
		_failures.append("throw: B only moved %.2f m" % thrown)
	# --- bonk
	if ids.size() >= 3:
		var c := main.players.get_node(str(ids[2])) as Fuzzy
		a.debug_command("teleport", [Vector3(-10, 0.3, 12), 0.0])
		c.debug_command("teleport", [Vector3(-10, 0.3, 11.1), 0.0])
		await _wait(1.0)
		var c_before := c.net_pos
		a.debug_command("bonk")
		await _wait(0.8)
		var pushed := c_before.distance_to(c.net_pos)
		print("NETSMOKE bonk push %.2f m, hearts %d" % [pushed, c.hearts])
		if pushed < 0.5:
			_failures.append("bonk: C only moved %.2f m" % pushed)
		if c.hearts != c.stats.hearts:
			_failures.append("bonk cost hearts")
	# --- everyone agrees on positions
	await _wait(1.0)
	_cl_report_request.rpc()
	await _wait(1.0)
	for peer in Net.players:
		if peer == 1:
			continue
		if not _reports.has(peer):
			_failures.append("no report from peer %d" % peer)
			continue
		var seen: Dictionary = _reports[peer]
		if seen.size() != want:
			_failures.append("peer %d sees %d Fuzzies" % [peer, seen.size()])
		for id in seen:
			var f := main.players.get_node_or_null(str(id)) as Fuzzy
			if f and f.global_position.distance_to(seen[id]) > 0.75:
				print("NETSMOKE mismatch %s host=%s peer=%s state=%s" % [id, f.global_position, seen[id], Fuzzy.State.keys()[f.state]])
				_failures.append("peer %d sees %s off by %.2f m" % [peer, id, f.global_position.distance_to(seen[id])])
	_finish(_failures)


## Every peer builds the same dungeon from the seed and reports a matching hash;
## every Fuzzy spawns in the Start room.
func _run_dungeon(want: int) -> void:
	for seed in [77, 4242]:
		Game.start_session("dungeon", seed)
		var deadline := Time.get_ticks_msec() + 15000
		while Game.peer_layout_hashes.size() < want and Time.get_ticks_msec() < deadline:
			await _wait(0.2)
		print("NETSMOKE dungeon seed %d hashes %s" % [seed, str(Game.peer_layout_hashes)])
		if not Game.layouts_verified():
			_failures.append("seed %d: layout hashes differ or missing: %s" % [seed, str(Game.peer_layout_hashes)])
		await _wait(1.5)
		var lvl: DungeonLevel = main.level
		for f in main.players.get_children():
			if lvl.room_at((f as Node3D).global_position) != lvl.start_room():
				_failures.append("seed %d: %s not in the Start room" % [seed, f.name])
	_finish(_failures)


## A full Phase 4 round trip: Crowning → Boss Prep → Run, Boss Sight, a Boss-fired
## trap hurting a Hero on another machine, the Gaze reaching Heroes, and a Hero
## being refused when they try to fire a trap.
func _run_match(want: int) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Game.forced_boss_peer == 0 and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	Game.start_match(99)
	var boss := Game.boss_id
	print("NETSMOKE boss is %d (forced %d)" % [boss, Game.forced_boss_peer])
	if boss == 1 or boss != Game.forced_boss_peer:
		_failures.append("expected the --boss client to be crowned")
	deadline = Time.get_ticks_msec() + 20000
	while Game.state != &"RUN" and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	if Game.state != &"RUN":
		_finish(["never reached RUN (stuck in %s)" % Game.state])
		return
	await _wait(1.0)
	if main.players.has_node(str(boss)):
		_failures.append("Boss Fuzzy still in the dungeon")
	var lvl: DungeonLevel = main.level
	var spike: Trap = null
	var other: Trap = null
	for t in lvl.traps:
		if t.def.id == "spike_floor" and spike == null:
			spike = t
		elif other == null:
			other = t
	var hero: Fuzzy = null
	for f in main.players.get_children():
		if (f as Fuzzy).owner_peer != 1:
			hero = f
			break
	if spike == null or hero == null:
		_finish(["no spike trap or no client hero"])
		return
	hero.teleport_to(spike.global_position + Vector3(0.2, 0.3, 0.2), 0.0)
	await _wait(1.2)
	_reports.clear()
	_cl_boss_report.rpc_id(boss)
	await _wait(0.6)
	var sight: Array = _reports.get(boss, {}).get("sight", [])
	print("NETSMOKE boss sees %s" % str(sight))
	if not sight.has(hero.owner_peer):
		_failures.append("Boss can't see the Hero standing on a ready trap")
	var hearts_before := hero.hearts
	_cl_boss_fire.rpc_id(boss, spike.get_path())
	await _wait(spike.def.telegraph_time + spike.def.active_time + 0.6)
	print("NETSMOKE hero hearts %d -> %d, trap phase %s" % [hearts_before, hero.hearts, Trap.Phase.keys()[spike.phase]])
	if hero.hearts != hearts_before - 1:
		_failures.append("Boss-fired spikes didn't cost the Hero a heart")
	# Gaze: the Boss looks at the throne room; a Hero sees the eye there
	_cl_boss_look.rpc_id(boss, lvl.throne_position())
	await _wait(1.0)
	_reports.clear()
	_cl_gaze_report.rpc_id(hero.owner_peer)
	await _wait(0.6)
	var gaze_room: int = _reports.get(hero.owner_peer, {}).get("gaze_room", -2)
	print("NETSMOKE hero sees the Gaze in room %d (throne %d)" % [gaze_room, lvl.layout.throne_index()])
	if gaze_room != lvl.layout.throne_index():
		_failures.append("Gaze didn't reach the Hero")
	# A Hero can't fire traps
	if other:
		_cl_try_fire.rpc_id(hero.owner_peer, other.get_path())
		await _wait(0.6)
		if not other.is_ready():
			_failures.append("a Hero managed to fire a trap")
	_finish(_failures)


## Phase 5 round trip: egg fizzle and refund, egg drop seen by everyone, a Hero on
## another machine smashing it, a monster killed for coins, buying at the shop, and
## opening a chest.
func _run_eggs(want: int) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Game.forced_boss_peer == 0 and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	Game.start_match(1234)
	var boss := Game.boss_id
	deadline = Time.get_ticks_msec() + 20000
	while Game.state != &"RUN" and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	await _wait(1.0)
	var lvl: DungeonLevel = main.level
	var hero: Fuzzy = null
	for f in main.players.get_children():
		if (f as Fuzzy).owner_peer != 1:
			hero = f
	var start := lvl.rooms[0].global_position
	hero.teleport_to(start + Vector3(0, 0.3, 0), 0.0)
	await _wait(0.8)
	var before: Dictionary = main.boss_eggs.supply.duplicate()
	# 1. too close: fizzle, refunded
	_cl_boss_drop.rpc_id(boss, "biter_egg", hero.global_position + Vector3(1.0, 0, 0))
	await _wait(0.8)
	if main.boss_eggs.supply != before or main.eggs.get_child_count() != 0:
		_failures.append("close drop should fizzle and refund: %s -> %s" % [before, main.boss_eggs.supply])
	# 2. a valid drop three metres... further away, in the Start room corner
	var drop := start + Vector3(4.0, 0, -3.5)
	_cl_boss_drop.rpc_id(boss, "biter_egg", drop)
	await _wait(1.0)
	if main.eggs.get_child_count() != 1:
		_failures.append("valid drop: host has %d eggs" % main.eggs.get_child_count())
	_reports.clear()
	_cl_count_report.rpc()
	await _wait(0.6)
	for peer in _reports:
		if _reports[peer].eggs != 1:
			_failures.append("peer %d sees %d eggs" % [peer, _reports[peer].eggs])
	# 3. the Hero smashes it
	if main.eggs.get_child_count() == 1:
		var egg: Egg = main.eggs.get_child(0)
		var e := egg.global_position
		hero.teleport_to(Vector3(e.x, start.y + 0.3, e.z + 1.0), 0.0)
		await _wait(0.8)
		hero.debug_command("bonk")
		await _wait(0.8)
		if main.eggs.get_child_count() != 0:
			_failures.append("Hero bonk didn't smash the egg")
	# 4. a Biter, killed for coins, coins collected
	main.spawn_monster("biter", hero.global_position + Vector3(0, 0.3, -1.2), false)
	await _wait(0.3)
	for k in 3:
		var mons: Array = main.monsters.get_children().filter(func(n): return n is Monster)
		if mons.is_empty():
			break
		var m: Monster = mons[0]
		hero.teleport_to(m.global_position - Vector3(0, 0, -1.0) + Vector3(0, 0.3, 0), 0.0)
		await _wait(0.5)
		hero.debug_command("bonk")
		await _wait(0.9)
	var coins: Array = main.pickups.get_children().filter(func(p): return p.kind == "coin")
	print("NETSMOKE biter dropped %d coins still on the floor" % coins.size())
	if coins.is_empty() and Game.coins_of(hero.owner_peer) == 0:
		_failures.append("no coins from the Biter")
	await _wait(0.8)
	for c in coins:
		if is_instance_valid(c):
			hero.teleport_to((c as Node3D).global_position + Vector3(0, 0.3, 0), 0.0)
			await _wait(0.35)
	await _wait(0.5)
	print("NETSMOKE hero coins %d" % Game.coins_of(hero.owner_peer))
	if Game.coins_of(hero.owner_peer) < 1:
		_failures.append("coins weren't collected")
	# 5. shop
	Game.add_coins(hero.owner_peer, 20)
	var shop: ShopBeast = main.monsters.get_node("ShopBeast")
	hero.teleport_to(shop.global_position + Vector3(2.0, 0.3, 0), 0.0)
	await _wait(0.8)
	_cl_buy.rpc_id(hero.owner_peer, "sword")
	await _wait(0.8)
	if hero.weapon_id != "sword":
		_failures.append("shop purchase failed (weapon '%s')" % hero.weapon_id)
	# 6. chest
	if not lvl.chests.is_empty():
		var chest := lvl.chests[0]
		var front := chest.global_transform.basis.z
		hero.teleport_to(chest.global_position + front * 1.3 + Vector3(0, 0.3, 0), atan2(front.x, front.z))
		await _wait(0.8)
		_cl_interact.rpc_id(hero.owner_peer)
		await _wait(0.8)
		if not chest.opened:
			_failures.append("chest didn't open")
	_reports.clear()
	_cl_count_report.rpc()
	await _wait(0.6)
	for peer in _reports:
		if _reports[peer].weapon != "sword" or not _reports[peer].chest_open:
			_failures.append("peer %d out of sync: %s" % [peer, str(_reports[peer])])
	_finish(_failures)


@rpc("authority", "reliable")
func _cl_boss_drop(id: String, pos: Vector3) -> void:
	main.boss_eggs.request_drop(id, pos)


@rpc("authority", "reliable")
func _cl_buy(id: String) -> void:
	(main.monsters.get_node("ShopBeast") as ShopBeast).buy(id)


@rpc("authority", "reliable")
func _cl_interact() -> void:
	var f := main.local_fuzzy() as Fuzzy
	if f:
		f.try_interact()


@rpc("authority", "reliable")
func _cl_count_report() -> void:
	var weapon := ""
	for f in main.players.get_children():
		if (f as Fuzzy).owner_peer != 1:
			weapon = (f as Fuzzy).weapon_id
	var lvl := main.level as DungeonLevel
	var opened: bool = lvl != null and not lvl.chests.is_empty() and lvl.chests[0].opened
	_srv_report_dict.rpc_id(1, {"eggs": main.eggs.get_child_count(), "weapon": weapon, "chest_open": opened})


@rpc("authority", "reliable")
func _cl_boss_report() -> void:
	_srv_report_dict.rpc_id(1, {"sight": main.boss_sight.visible_heroes.keys()})


@rpc("authority", "reliable")
func _cl_boss_fire(path: NodePath) -> void:
	var t := get_node_or_null(path) as Trap
	if t:
		t.request_fire()


@rpc("authority", "reliable")
func _cl_boss_look(pos: Vector3) -> void:
	main.overseer.focus = pos


@rpc("authority", "reliable")
func _cl_gaze_report() -> void:
	_srv_report_dict.rpc_id(1, {"gaze_room": main.gaze.gaze_room_index()})


@rpc("authority", "reliable")
func _cl_try_fire(path: NodePath) -> void:
	var t := get_node_or_null(path) as Trap
	if t:
		t.request_fire()


## full: a whole match across the network. Host is an idle Hero, P2 is the Boss
## (bots), the other clients are Hero bots. Downed → revived by a teammate, ghost →
## Campfire, the Throne Gate, the Throne Room, Results, then a rematch.
func _run_full(want: int) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Game.forced_boss_peer == 0 and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	Game.start_match(77)
	if not await _wait_state(&"RUN", 20.0):
		_finish(["never reached RUN (stuck in %s)" % Game.state])
		return
	await _wait(1.0)
	var lvl: DungeonLevel = main.level
	var heroes := RunRules.heroes(main)
	print("NETSMOKE full: %d heroes, doom %.0f s" % [heroes.size(), Game.doom_left])
	if heroes.size() != want - 1:
		_failures.append("expected %d Heroes, got %d" % [want - 1, heroes.size()])
	var gizmos := 0
	for p in main.pickups.get_children():
		if (p as Pickup).kind == "gizmo":
			gizmos += 1
	if gizmos != heroes.size():
		_failures.append("gizmo rack has %d gizmos for %d heroes" % [gizmos, heroes.size()])
	var me := main.players.get_node("1") as Fuzzy
	var mate: Fuzzy = null
	for f in heroes:
		if f.owner_peer != 1:
			mate = f
			break
	# --- a client bot shoots a monster with a bow (client fires, host hits)
	_stamp("shooting")
	var start0 := lvl.start_room().global_position
	mate.debug_command("teleport", [start0 + Vector3(-1, 0.3, 0), 0.0])
	await _wait(0.5)
	mate.equip_weapon("bow")
	main.spawn_monster("brute", start0 + Vector3(-1, 0.3, -5), false)
	await _wait(0.3)
	var brute: Monster = null
	for n in main.monsters.get_children():
		if n is Monster and (n as Monster).def.id == "brute":
			brute = n
	var brute_hp := brute.hp if brute else 0
	await _wait(3.0)
	var shots := Tuning.weapon_def("bow").durability - mate.weapon_uses
	var hurt_brute := brute == null or not is_instance_valid(brute) or brute.hp < brute_hp
	print("NETSMOKE bow: %d arrows, brute hurt %s" % [shots, hurt_brute])
	if shots < 1 or not hurt_brute:
		_failures.append("client bot's arrows didn't hurt the brute (%d shots)" % shots)
	for n in main.monsters.get_children():
		if n is Monster:
			n.queue_free()
	mate.equip_weapon("sword")
	_stamp("downed")
	# --- downed, revived by a bot teammate across the network
	var start := lvl.start_room().global_position
	me.debug_command("teleport", [start + Vector3(2, 0.3, 0), 0.0])
	mate.debug_command("teleport", [start + Vector3(-1, 0.3, 0), 0.0])
	await _wait(0.8)
	me.take_damage(99, Vector3.ZERO, "netsmoke")
	await _wait(0.3)
	if me.state != Fuzzy.State.DOWNED:
		_failures.append("host Hero didn't go down")
	if not await _until(func(): return me.state == Fuzzy.State.NORMAL, 10.0):
		_failures.append("bot teammate never revived the downed Hero")
	else:
		print("NETSMOKE revived by peer %d" % mate.owner_peer)
	_stamp("ghost")
	# --- ghost, then a living Hero at the Campfire brings it back
	me.make_ghost()
	await _wait(0.6)
	var r := await _ask(mate.owner_peer)
	if r.get("states", {}).get("1", -1) != Fuzzy.State.GHOST:
		_failures.append("client doesn't see the ghost (%s)" % str(r.get("states")))
	# the ghost heals a hurt teammate with orb energy
	mate.take_damage(1, Vector3.ZERO, "netsmoke")
	mate.debug_command("teleport", [me.global_position + me.forward() * 1.2, 0.0])
	me.ghost_energy = Game.rules.ghost_heal_cost
	await _wait(0.5)
	var hurt := mate.hearts
	me._srv_ghost_heal()
	print("NETSMOKE ghost heal: %d -> %d" % [hurt, mate.hearts])
	if mate.hearts != hurt + 1:
		_failures.append("ghost healing spell didn't heal the teammate")
	var fire := lvl.campfire_room()
	mate.debug_command("teleport", [fire.global_position + Vector3(0, 0.3, 0), 0.0])
	if not await _until(func(): return me.state == Fuzzy.State.NORMAL, 4.0):
		_failures.append("Campfire didn't revive the ghost")
	elif lvl.room_at(me.global_position) != fire:
		_failures.append("ghost didn't come back at the Campfire")
	_stamp("the Throne Gate")
	# --- the Throne Gate: everyone pushes together
	var gate := lvl.gate
	# stand on the near side (away from the throne) so the bots walk into the gate
	var side := -signf((gate.global_transform.affine_inverse() * lvl.throne_position()).z)
	for f in heroes:
		var k := heroes.find(f)
		f.debug_command("teleport", [gate.global_transform * Vector3((k - 0.5) * 1.4, 0.3, 1.3 * side), 0.0])
	if not await _until(func(): return gate.opened, Game.rules.gate_push_time + 8.0):
		_failures.append("Throne Gate never opened (progress %.2f, pushers %d of %d)" % [gate.progress, gate.pushers, gate.needed])
	print("NETSMOKE gate opened=%s progress %.2f pushers %d of %d" % [gate.opened, gate.progress, gate.pushers, gate.needed])
	await _wait(0.5)
	r = await _ask(mate.owner_peer)
	if not r.get("gate_open", false):
		_failures.append("client's gate still shut")
	_stamp("into the Throne Room")
	# --- into the Throne Room
	me.debug_command("teleport", [lvl.throne_room().global_position + Vector3(0, 0.3, 3), 0.0])
	if not await _wait_state(&"THRONE", 6.0):
		_failures.append("walking into the throne room didn't start THRONE")
		_finish(_failures)
		return
	await _wait(1.5)
	var boss := RunRules.boss_form(main)
	r = await _ask(Game.boss_id)
	print("NETSMOKE throne: boss form %s, boss client sees %s" % [boss != null, str(r)])
	if boss == null or boss.owner_peer != Game.boss_id:
		_failures.append("no Boss form owned by the Boss")
		_finish(_failures)
		return
	if not r.get("boss_form", false):
		_failures.append("Boss client doesn't control the Boss form")
	if not r.get("hero_cam", false):
		_failures.append("Boss client isn't in third person")
	# the Boss's client stomps; the host hurts the Hero standing next to it
	me.debug_command("teleport", [boss.global_position + Vector3(1.8, 0.3, 0), 0.0])
	await _wait(0.6)
	var me_hearts := me.hearts
	_cl_boss_ability.rpc_id(Game.boss_id, BossAbilities.Ability.ROYAL_STOMP)
	await _wait(Game.rules.stomp_windup + 0.6)
	print("NETSMOKE stomp: host Hero hearts %d -> %d" % [me_hearts, me.hearts])
	if me.hearts >= me_hearts and me.state == Fuzzy.State.NORMAL:
		_failures.append("Royal Stomp from the Boss client didn't hurt the Hero")
	me.revive(me.stats.hearts)
	while is_instance_valid(boss) and boss.hearts > 0 and Game.state == &"THRONE":
		boss.take_damage(2, Vector3.ZERO, "hero:1")
		await _wait(Game.rules.boss_hurt_invuln + 0.05)
	if not await _wait_state(&"RESULTS", 3.0):
		_failures.append("no RESULTS after the Boss hit 0 hearts (%s)" % Game.state)
	r = await _ask(mate.owner_peer)
	print("NETSMOKE results: %s; client says %s" % [str(Game.last_result.get("winner")), str(r.get("winner"))])
	if r.get("winner", "") != "heroes":
		_failures.append("client results don't say heroes won")
	_stamp("rematch")
	# --- rematch: everyone respawns cleanly
	var mate_peer := mate.owner_peer
	Game.start_match(78)
	if not await _wait_state(&"RUN", 20.0):
		_failures.append("rematch never reached RUN")
	else:
		await _wait(1.0)
		r = await _ask(mate_peer)
		var states: Dictionary = r.get("states", {})
		print("NETSMOKE rematch: client sees %s" % str(states))
		if states.size() != want - 1 or RunRules.boss_form(main) != null:
			_failures.append("rematch: wrong Fuzzies (%s)" % str(states))
	_finish(_failures)


func _routes() -> Dictionary:
	var out := {}
	for k in Voice.last_route:
		out[str(k)] = Voice.last_route[k]
	return out


func _stamp(what: String) -> void:
	print("NETSMOKE t=%.1f %s" % [Time.get_ticks_msec() / 1000.0, what])


func _wait_state(st: StringName, timeout: float) -> bool:
	return await _until(func(): return Game.state == st, timeout)


func _until(cond: Callable, timeout: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await _wait(0.1)
	return cond.call()


func _ask(peer: int) -> Dictionary:
	_reports.erase(peer)
	if peer == 1:
		_cl_full_report()
		return _reports.get(0, {})
	_cl_full_report.rpc_id(peer)
	await _until(func(): return _reports.has(peer), 3.0)
	return _reports.get(peer, {})


## voice: a Hero laughs into the mic (a synthetic tone); other Heroes hear it in 3D,
## the host counts it as noise, and the Boss spots them and then hears them too.
## The Boss's PA reaches everyone.
func _run_voice(_want: int) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Game.forced_boss_peer == 0 and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	Game.start_match(55)
	if not await _wait_state(&"RUN", 20.0):
		_finish(["never reached RUN"])
		return
	await _wait(1.0)
	var boss := Game.boss_id
	var talker := 0
	for id in Net.players:
		if id != 1 and id != boss:
			talker = id
	_cl_voice_tone.rpc_id(boss, 0.5, 1.0)  # quiet Boss first: the PA
	await _wait(1.0)
	print("NETSMOKE PA: host got %d packets from the Boss, route %s" % [Voice.packets_received, Voice.last_route.get(boss, "?")])
	if Voice.last_route.get(boss, "") != "pa":
		_failures.append("Boss voice didn't come through the PA")
	var before := Voice.packets_received
	var seen_noise := [false]
	Events.fuzzy_noise.connect(func(f, _l): if (f as Fuzzy).owner_peer == talker: seen_noise[0] = true)
	_cl_voice_tone.rpc_id(talker, 0.6, 2.0)
	await _wait(0.8)
	var r := await _ask(boss)
	await _wait(1.6)
	var r2 := await _ask(boss)
	print("NETSMOKE laugh: host got %d packets, route %s, noise %s; boss sight %s, boss route %s" % [Voice.packets_received - before, Voice.last_route.get(talker, "?"), seen_noise[0], str(r.get("sight")), str(r2.get("routes"))])
	if Voice.packets_received - before < 20:
		_failures.append("host barely heard the Hero (%d packets)" % (Voice.packets_received - before))
	if Voice.last_route.get(talker, "") != "proximity":
		_failures.append("Hero voice isn't 3D for other Heroes")
	if not seen_noise[0]:
		_failures.append("loud voice didn't count as noise")
	if not r.get("sight", []).has(talker):
		_failures.append("Boss didn't spot the loud Hero")
	if str(r2.get("routes", {}).get(str(talker), "")) != "overseer":
		_failures.append("Boss doesn't hear the Hero it can see")
	_finish(_failures)


@rpc("authority", "reliable")
func _cl_voice_tone(amplitude: float, seconds: float) -> void:
	var t := 0.0
	var phase := 0.0
	while t < seconds:
		var frames := PackedVector2Array()
		for i in 800:  # 1/60 s at 48 kHz
			phase += TAU * 220.0 / 48000.0
			var v := sin(phase) * amplitude
			frames.append(Vector2(v, v))
		Voice.submit_frames(frames, 48000.0)
		await get_tree().process_frame
		t += 1.0 / 60.0


@rpc("authority", "reliable")
func _cl_boss_ability(a: int) -> void:
	main.boss_abilities.request(a)


@rpc("authority", "reliable")
func _cl_full_report() -> void:
	var states := {}
	var boss_form := false
	for f in main.players.get_children():
		states[str(f.name)] = (f as Fuzzy).state
		if (f as Fuzzy).is_boss_form and (f as Fuzzy).owner_peer == multiplayer.get_unique_id():
			boss_form = true
	var lvl := main.level as DungeonLevel
	var d := {
		"states": states,
		"boss_form": boss_form,
		"hero_cam": main.hero_camera.camera != null and main.hero_camera.camera.current,
		"gate_open": lvl != null and lvl.gate != null and lvl.gate.opened,
		"winner": Game.last_result.get("winner", ""),
		"sight": main.boss_sight.visible_heroes.keys(),
		"routes": _routes(),
	}
	if multiplayer.is_server():
		_reports[0] = d
	else:
		_srv_report_dict.rpc_id(1, d)


@rpc("any_peer", "reliable")
func _srv_report_dict(d: Dictionary) -> void:
	_reports[multiplayer.get_remote_sender_id()] = d


@rpc("authority", "reliable")
func _cl_report_request() -> void:
	var seen := {}
	for f in main.players.get_children():
		seen[f.name] = (f as Node3D).global_position
	print("NETSMOKE client %d sees %d Fuzzies" % [multiplayer.get_unique_id(), seen.size()])
	_srv_report.rpc_id(1, seen)


@rpc("any_peer", "reliable")
func _srv_report(seen: Dictionary) -> void:
	_reports[multiplayer.get_remote_sender_id()] = seen


@rpc("authority", "reliable")
func _cl_quit(code: int) -> void:
	get_tree().quit(code)


func _finish(failures: Array) -> void:
	if failures.is_empty():
		print("NETSMOKE PASS")
	else:
		print("NETSMOKE FAIL")
		for f in failures:
			print("  - ", f)
	if Net.is_online():
		_cl_quit.rpc(0)
	await _wait(0.5)
	get_tree().quit(0 if failures.is_empty() else 1)
