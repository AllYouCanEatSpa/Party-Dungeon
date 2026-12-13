class_name MatchStats
extends Node
## Host: counts what happened in a match (plan Phase 6 "match log") and hands out the
## awards on the Results screen. Writes one JSON file per match to
## user://match_logs/ so tuning can look at real numbers.

const LOG_DIR := "user://match_logs"
const GROUP := &"match_stats"

var main: Node
var eggs_dropped := 0
var eggs_smashed := 0
var eggs_hatched := 0
var monsters_killed := 0
var revives := 0
var ghosts := 0
var gate_opened_at := -1.0
var throne_reached_at := -1.0
## cause -> count
var downs_by_cause: Dictionary = {}
## peer -> {stat: value}
var per_peer: Dictionary = {}
var started_at := 0.0
var furthest_room := 0
var last_boss_hitter := 0
var _t := 0.0


static func find(tree: SceneTree) -> MatchStats:
	return tree.get_first_node_in_group(GROUP) as MatchStats


func _ready() -> void:
	add_to_group(GROUP)
	Events.egg_smashed.connect(_on_egg_smashed)
	Events.egg_hatched.connect(func(_e, _m, _p): eggs_hatched += 1)
	Events.monster_killed.connect(_on_monster_killed)
	Events.hero_downed.connect(_on_downed)
	Events.hero_revived.connect(_on_revived)
	Events.hero_ghosted.connect(func(_f): ghosts += 1)
	Events.boss_hit.connect(func(peer, dmg): _add(peer, "boss_damage", dmg); last_boss_hitter = peer)
	Events.ghost_healed.connect(func(g, _t): _add((g as Fuzzy).owner_peer, "ghost_heals", 1))
	Events.voice_loudness.connect(func(peer, level): if level >= Game.rules.voice_noise_threshold and Game.in_match(): _add(peer, "loud_ticks", 1))
	Events.emote.connect(func(f, _i): if Game.in_match(): _add((f as Fuzzy).owner_peer, "emotes", 1))
	Events.coins_changed.connect(_on_coins)
	Events.gate_opened.connect(func(): gate_opened_at = _t)
	Events.trap_hit.connect(func(_trap, f): _add(Game.boss_id, "trap_hits", 1); _add((f as Fuzzy).owner_peer, "trap_hits_taken", 1))
	Game.throne_started.connect(func(): throne_reached_at = _t)


func reset() -> void:
	eggs_dropped = 0
	eggs_smashed = 0
	eggs_hatched = 0
	monsters_killed = 0
	revives = 0
	ghosts = 0
	gate_opened_at = -1.0
	throne_reached_at = -1.0
	downs_by_cause.clear()
	per_peer.clear()
	furthest_room = 0
	last_boss_hitter = 0
	_last_coins.clear()
	_t = 0.0


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not (Game.state in [&"RUN", &"THRONE"]):
		return
	_t += delta
	var lvl := main.level as DungeonLevel if main else null
	if lvl:
		var pos: Array = []
		for f in RunRules.heroes(main):
			pos.append(f.global_position)
		furthest_room = maxi(furthest_room, lvl.furthest_room(pos))


func _add(peer: int, key: String, amount: int) -> void:
	if not multiplayer.is_server():
		return
	if not per_peer.has(peer):
		per_peer[peer] = {}
	per_peer[peer][key] = per_peer[peer].get(key, 0) + amount


func note_egg_dropped() -> void:
	eggs_dropped += 1


func _on_egg_smashed(egg: Node) -> void:
	eggs_smashed += 1
	var by: int = egg.get("smashed_by") if egg.get("smashed_by") != null else 0
	if by != 0:
		_add(by, "eggs_smashed", 1)


func _on_monster_killed(monster: Node, by_peer: int) -> void:
	monsters_killed += 1
	if by_peer != 0:
		_add(by_peer, "kills", 1)
	if monster and monster.get("natural") == false:
		_add(Game.boss_id, "egg_monsters_lost", 1)


func _on_downed(f: Node, cause: String) -> void:
	var key := cause if cause != "" else "unknown"
	if key.begins_with("hero:"):
		key = "friendly_bonk"
	downs_by_cause[key] = downs_by_cause.get(key, 0) + 1
	_add((f as Fuzzy).owner_peer, "downs", 1)
	if Game.in_match() and not cause.begins_with("hero:"):
		_add(Game.boss_id, "downs_caused", 1)


func _on_revived(_f: Node, by_peer: int) -> void:
	if by_peer != 0:
		revives += 1
		_add(by_peer, "revives", 1)


var _last_coins: Dictionary = {}


func _on_coins(peer: int, value: int) -> void:
	var gained: int = value - _last_coins.get(peer, 0)
	_last_coins[peer] = value
	if gained > 0 and Game.in_match():
		_add(peer, "coins", gained)


func stat_of(peer: int, key: String) -> int:
	return per_peer.get(peer, {}).get(key, 0)


## The Results awards: [{id, title, peer, value}]. Ties go to the lower peer id.
func awards() -> Array:
	var out: Array = []
	var defs := [
		["egg_smasher", "Egg Smasher", "eggs_smashed"],
		["medic", "Field Medic", "revives"],
		["monster_masher", "Monster Masher", "kills"],
		["boss_bonker", "Royal Pain", "boss_damage"],
		["piggy_bank", "Piggy Bank", "coins"],
		["butterfingers", "Faceplant Champion", "downs"],
		["ghost_doctor", "Ghost Doctor", "ghost_heals"],
		["loudmouth", "Loudmouth", "loud_ticks"],
		["pin_cushion", "Pin Cushion", "trap_hits_taken"],
		["show_off", "Show-Off", "emotes"],
	]
	var heroes := Game.hero_ids()
	for d in defs:
		var best := 0
		var best_v := 0
		for peer in heroes:
			var v := stat_of(peer, d[2])
			if v > best_v:
				best_v = v
				best = peer
		if best != 0:
			out.append({"id": d[0], "title": d[1], "peer": best, "value": best_v})
	if Game.state == &"THRONE" and last_boss_hitter != 0 and heroes.has(last_boss_hitter):
		out.append({"id": "kingslayer", "title": "Kingslayer", "peer": last_boss_hitter, "value": 1})
	if Game.boss_id != 0 and stat_of(Game.boss_id, "downs_caused") > 0:
		out.append({"id": "tyrant", "title": "Tyrant", "peer": Game.boss_id, "value": stat_of(Game.boss_id, "downs_caused")})
	return out


func summary(winner: String, reason: String) -> Dictionary:
	var peers := {}
	for peer in per_peer:
		peers[str(peer)] = per_peer[peer]
	return {
		"winner": winner,
		"reason": reason,
		"seed": Game.session_seed,
		"generator": DungeonGenerator.VERSION,
		"heroes": Game.hero_ids().size(),
		"boss": Game.boss_id,
		"perk": Game.boss_perk,
		"theme": str(main.level.theme.get("id", "")) if main and main.level is DungeonLevel else "",
		"duration": snappedf(_t, 0.1),
		"doom_left": snappedf(Game.doom_left, 0.1),
		"furthest_room": furthest_room,
		"gate_opened_at": snappedf(gate_opened_at, 0.1),
		"throne_reached_at": snappedf(throne_reached_at, 0.1),
		"eggs_dropped": eggs_dropped,
		"eggs_smashed": eggs_smashed,
		"eggs_hatched": eggs_hatched,
		"monsters_killed": monsters_killed,
		"revives": revives,
		"ghosts": ghosts,
		"downs_by_cause": downs_by_cause,
		"peers": peers,
	}


## Returns the path written, or "" on failure.
func write_log(s: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	var path := "%s/match_%s_%d.json" % [LOG_DIR, Time.get_datetime_string_from_system().replace(":", "-"), Game.session_seed]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("MatchStats: can't write %s" % path)
		return ""
	file.store_string(JSON.stringify(s, "  "))
	return path
