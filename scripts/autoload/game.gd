extends Node
## Match state machine, roles, Crown rotation, Doom Clock, Party Points (plan §2.3).
## The host owns the match state and broadcasts every transition (plan §2.1):
##   LOBBY → CROWNING → BOSS_PREP → RUN → THRONE → RESULTS (→ rematch)
## plus SANDBOX for free play in the playground or a dungeon.

signal session_started(level: String, seed: int)
signal session_ended
signal state_entered(state_name: StringName, data: Dictionary)
signal crowning_started(boss_id: int, roulette: Array)
signal boss_took_over(boss_id: int)
signal run_started
signal throne_started
signal match_ended(result: Dictionary)
signal layout_desync(peer_id: int, seed: int, host_hash: int, peer_hash: int)

const STATE_SCRIPTS := {
	&"LOBBY": preload("res://scripts/states/lobby_state.gd"),
	&"SANDBOX": preload("res://scripts/states/sandbox_state.gd"),
	&"CROWNING": preload("res://scripts/states/crowning_state.gd"),
	&"BOSS_PREP": preload("res://scripts/states/boss_prep_state.gd"),
	&"RUN": preload("res://scripts/states/run_state.gd"),
	&"THRONE": preload("res://scripts/states/throne_state.gd"),
	&"RESULTS": preload("res://scripts/states/results_state.gd"),
}
const MATCH_STATES := [&"CROWNING", &"BOSS_PREP", &"RUN", &"THRONE", &"RESULTS"]

var rules: MatchRules
var state: StringName = &"LOBBY"
var state_node: MatchState
var level := ""
var session_seed := 0
var boss_id := 0
var crown_history: Array = []
var party_points: Dictionary = {}
## Seconds left on the Doom Clock (RUN and THRONE). Every peer counts it down locally
## from the value the host sends with each transition.
var doom_left := 0.0
## The last match result (RESULTS): winner, reason, awards, points
var last_result: Dictionary = {}
## The Boss's perk this match ("" until picked)
var boss_perk := ""
var volunteers: Dictionary = {}
## Host: a peer that launched with --boss (testing) is crowned next match
var forced_boss_peer := 0
## Host: our layout hash and every peer's reported hash for the current session
var layout_hash := 0
var peer_layout_hashes: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _doom_override := -1


## Doom Clock length for this many Heroes (ScalingTable), or the --doom override.
func doom_seconds() -> float:
	if _doom_override > 0:
		return float(_doom_override)
	return float(Tuning.scaling.pick(Tuning.scaling.doom_clock_seconds, hero_ids().size())) + BossPerks.extra_doom(boss_perk)


## Host: the match is over. winner is "heroes" or "boss".
func end_match(winner: String, reason: String) -> void:
	if not multiplayer.is_server() or state == &"RESULTS":
		return
	var stats := MatchStats.find(get_tree())
	var awards: Array = stats.awards() if stats else []
	var points := party_points.duplicate()
	var winners: Array = [boss_id] if winner == "boss" else hero_ids()
	for id in winners:
		points[id] = points.get(id, 0) + rules.win_party_points
	for a in awards:
		points[a.peer] = points.get(a.peer, 0) + rules.award_party_points
	var summary := stats.summary(winner, reason) if stats else {}
	if stats:
		stats.write_log(summary)
	transition(&"RESULTS", {"winner": winner, "reason": reason, "awards": awards, "points": points, "summary": summary})


func _ready() -> void:
	rules = Tuning.match_rules
	if LaunchArgs.has("quick"):
		rules = rules.duplicate()
		rules.crowning_time = 3.0
		rules.boss_prep_time = 3.0
		rules.results_time = 8.0
	if LaunchArgs.has("doom"):
		_doom_override = LaunchArgs.get_int("doom", 600)
	state_node = _make_state(&"LOBBY")
	Events.player_registered.connect(_on_player_registered)
	Events.player_unregistered.connect(_on_player_left)
	Net.server_closed.connect(func(_r): _cl_transition(&"LOBBY", {}))


## Anyone: leave the match and go back to the main menu. If we are the host, every
## client gets "The host left the game." and goes back to theirs.
func leave_match() -> void:
	Net.leave()
	Net.server_closed.emit("You left the match.")


## Host: someone dropped out mid-match.
func _on_player_left(id: int) -> void:
	if not multiplayer.is_server():
		return
	if id == boss_id:
		match state:
			&"CROWNING", &"BOSS_PREP":
				boss_id = 0
				transition(&"LOBBY")
			&"RUN":
				end_match("heroes", "boss_left")
		return
	if state in [&"RUN", &"THRONE"] and hero_ids().is_empty():
		end_match("boss", "heroes_left")


func _process(delta: float) -> void:
	if state_node == null:
		return
	state_node.elapsed += delta
	state_node.update(delta)
	if multiplayer.is_server():
		state_node.host_update(delta)


func in_session() -> bool:
	return state != &"LOBBY"


func in_match() -> bool:
	return MATCH_STATES.has(state)


func is_boss(peer_id: int) -> bool:
	return boss_id != 0 and peer_id == boss_id


func local_is_boss() -> bool:
	return is_boss(multiplayer.get_unique_id())


func hero_ids() -> Array:
	var out: Array = []
	for id in Net.players:
		if id != boss_id:
			out.append(id)
	out.sort()
	return out


func time_left() -> float:
	return state_node.time_left() if state_node else -1.0


## Who may spring traps right now.
func can_fire_traps(peer_id: int) -> bool:
	match state:
		&"SANDBOX":
			return true
		&"RUN", &"THRONE":
			return is_boss(peer_id)
	return false


# --- host API ---------------------------------------------------------------------

## Free play (playground / dungeon sandbox). Host only.
func start_session(level_name: String = "playground", seed: int = -1) -> void:
	if not multiplayer.is_server():
		return
	if seed < 0:
		seed = LaunchArgs.get_int("seed", randi() % 1000000)
	transition(&"SANDBOX", {"level": level_name, "seed": seed})


## A real match: pick the Boss, then the Crowning. Host only.
func start_match(seed: int = -1, forced_boss: int = 0) -> void:
	if not multiplayer.is_server():
		return
	if seed < 0:
		seed = LaunchArgs.get_int("seed", randi() % 1000000)
	_rng.seed = hash("crown:%d" % seed)
	var ids := Net.players.keys()
	if forced_boss == 0 and Net.players.has(forced_boss_peer):
		forced_boss = forced_boss_peer
	var boss := forced_boss if Net.players.has(forced_boss) else CrownPicker.pick(rules.crown_mode, ids, crown_history, volunteers, party_points, _rng)
	var roulette := CrownPicker.roulette(ids, boss, rules.roulette_spins, _rng)
	crown_history.append(boss)
	for id in coins.keys():
		add_coins(id, -coins_of(id))  # coins don't carry between matches
	transition(&"CROWNING", {"level": "dungeon", "seed": seed, "boss": boss, "roulette": roulette})


## Back to the lobby. Host only.
func end_session() -> void:
	if multiplayer.is_server():
		transition(&"LOBBY")


func transition(state_name: StringName, d: Dictionary = {}) -> void:
	if not multiplayer.is_server():
		return
	if Net.is_online():
		_cl_transition.rpc(state_name, d)
	else:
		_cl_transition(state_name, d)


@rpc("authority", "call_local", "reliable")
func _cl_transition(state_name: StringName, d: Dictionary) -> void:
	if not STATE_SCRIPTS.has(state_name):
		push_error("Game: unknown state %s" % state_name)
		return
	if state_node:
		state_node.exit()
	var old := state
	if d.has("level"):
		level = d.level
	if d.has("seed"):
		session_seed = d.seed
		layout_hash = 0
		peer_layout_hashes = {}
	if d.has("boss"):
		boss_id = d.boss
	if state_name in [&"CROWNING", &"LOBBY", &"SANDBOX"]:
		boss_perk = ""
	if d.has("perk"):
		boss_perk = d.perk
	if d.has("doom"):
		doom_left = d.doom
	if d.has("points"):
		party_points = d.points.duplicate()
	state = state_name
	state_node = _make_state(state_name)
	state_node.data = d
	state_node.enter(d)
	Events.match_state_changed.emit(old, state)
	state_entered.emit(state, d)


func _make_state(state_name: StringName) -> MatchState:
	var s: MatchState = STATE_SCRIPTS[state_name].new()
	s.game = self
	return s


func _on_player_registered(id: int) -> void:
	# Late joiner: bring them into the running session as it stands.
	if multiplayer.is_server() and in_session() and id != 1:
		_cl_transition.rpc_id(id, state, {"level": level, "seed": session_seed, "boss": boss_id, "doom": doom_left, "perk": boss_perk})


# --- volunteering and cheats -------------------------------------------------------

func set_volunteer(on: bool) -> void:
	if multiplayer.is_server():
		volunteers[1] = on
	else:
		_srv_volunteer.rpc_id(1, on)


@rpc("any_peer", "reliable")
func _srv_volunteer(on: bool) -> void:
	if multiplayer.is_server():
		volunteers[multiplayer.get_remote_sender_id()] = on


## Testing: crown this machine's player next match (--boss flag).
func request_forced_boss() -> void:
	if multiplayer.is_server():
		forced_boss_peer = 1
	else:
		_srv_force_boss.rpc_id(1)


@rpc("any_peer", "reliable")
func _srv_force_boss() -> void:
	if multiplayer.is_server() and OS.is_debug_build():
		forced_boss_peer = multiplayer.get_remote_sender_id()


## Host cheat: skip ahead to a state.
func force_state(state_name: StringName) -> void:
	if multiplayer.is_server() and STATE_SCRIPTS.has(state_name):
		transition(state_name)


# --- layout verification (plan §2.5 step 8) ---------------------------------------

## Every peer calls this once its dungeon is built.
func report_layout_hash(h: int) -> void:
	layout_hash = h
	if multiplayer.is_server():
		peer_layout_hashes[1] = h
		for peer in peer_layout_hashes:
			if peer_layout_hashes[peer] != h:
				_desync(peer, peer_layout_hashes[peer])
	else:
		_srv_layout_hash.rpc_id(1, session_seed, h)


@rpc("any_peer", "reliable")
func _srv_layout_hash(seed: int, h: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	peer_layout_hashes[peer] = h
	if seed != session_seed or (layout_hash != 0 and h != layout_hash):
		_desync(peer, h)


func _desync(peer: int, h: int) -> void:
	push_error("DESYNC: peer %d built a different dungeon. seed=%d generator=v%d host_hash=%d peer_hash=%d" % [peer, session_seed, DungeonGenerator.VERSION, layout_hash, h])
	layout_desync.emit(peer, session_seed, layout_hash, h)


func layouts_verified() -> bool:
	for id in Net.players:
		if peer_layout_hashes.get(id, 0) != layout_hash or layout_hash == 0:
			return false
	return true


# --- Boss reaction emotes (shown on every Hero's Boss Portrait) ----------------------

const BOSS_EMOTES := [">:D", "XD", ":O", ">:(", "zzz", "<3"]


func send_boss_emote(i: int) -> void:
	if local_is_boss():
		Net.send(1, self, &"_srv_boss_emote", [i])


@rpc("any_peer", "reliable")
func _srv_boss_emote(i: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if is_boss(sender) and i >= 0 and i < BOSS_EMOTES.size():
		if Net.is_online():
			_cl_boss_emote.rpc(i)
		else:
			_cl_boss_emote(i)


@rpc("authority", "call_local", "reliable")
func _cl_boss_emote(i: int) -> void:
	Events.boss_emote.emit(i)


# --- Boss Perks --------------------------------------------------------------------

## Boss client: pick perk 0, 1 or 2 from the offer (Boss Prep only).
func pick_perk(i: int) -> void:
	if local_is_boss():
		Net.send(1, self, &"_srv_pick_perk", [i])


@rpc("any_peer", "reliable")
func _srv_pick_perk(i: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	server_pick_perk(sender, i)


## Host. Returns the perk id, or "" if not allowed.
func server_pick_perk(sender: int, i: int) -> String:
	var offer := BossPerks.offer(session_seed)
	if not is_boss(sender) or state != &"BOSS_PREP" or boss_perk != "" or i < 0 or i >= offer.size():
		return ""
	_apply_perk(offer[i])
	return offer[i]


## Host: lock in a perk and tell everyone.
func _apply_perk(id: String) -> void:
	var main := GameMain.find(get_tree())
	if main:
		var extra := BossPerks.extra_eggs(id)
		for egg in extra:
			main.boss_eggs.supply[egg] = main.boss_eggs.supply.get(egg, 0) + extra[egg]
		if not extra.is_empty():
			main.boss_eggs._push_supply()
	NetUtil.broadcast(self, &"_cl_perk", [id])


@rpc("authority", "call_local", "reliable")
func _cl_perk(id: String) -> void:
	boss_perk = id
	Events.boss_perk_chosen.emit(id)


## Host, start of the Run: a Boss who didn't choose gets a random one.
func ensure_perk() -> void:
	if multiplayer.is_server() and boss_perk == "" and boss_id != 0:
		var offer := BossPerks.offer(session_seed)
		_apply_perk(offer[posmod(hash("pick:%d" % session_seed), offer.size())])


# --- Coins (spent at the Wandering Shop) ---------------------------------------------

## peer -> coins. Host-owned, broadcast on change.
var coins: Dictionary = {}


func coins_of(peer_id: int) -> int:
	return coins.get(peer_id, 0)


## Host only.
func add_coins(peer_id: int, amount: int) -> void:
	if not multiplayer.is_server():
		return
	coins[peer_id] = maxi(coins_of(peer_id) + amount, 0)
	if Net.is_online():
		_cl_coins.rpc(peer_id, coins[peer_id])
	else:
		_cl_coins(peer_id, coins[peer_id])


## Host only. Returns false if they can't afford it.
func spend_coins(peer_id: int, amount: int) -> bool:
	if not multiplayer.is_server() or coins_of(peer_id) < amount:
		return false
	add_coins(peer_id, -amount)
	return true


@rpc("authority", "call_local", "reliable")
func _cl_coins(peer_id: int, value: int) -> void:
	coins[peer_id] = value
	Events.coins_changed.emit(peer_id, value)
