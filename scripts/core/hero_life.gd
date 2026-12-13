class_name HeroLife
extends Node
## Host: downed → revive → bleed-out → ghost, and the Campfire bringing ghosts back.
## Sends a compact status to everyone a few times a second for the HUD.

var main: Node
## peer -> seconds downed
var downed_time: Dictionary = {}
## peer -> seconds of revive progress
var revive_progress: Dictionary = {}
## Everyone: peer -> [bleed_out_left, revive_fraction]
var status: Dictionary = {}
var _send_t := 0.0


func reset() -> void:
	downed_time.clear()
	revive_progress.clear()
	status.clear()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not (Game.state in [&"RUN", &"THRONE"]) or main == null:
		return
	var heroes := _heroes()
	var out := {}
	for f in heroes:
		var peer := f.owner_peer
		if f.state != Fuzzy.State.DOWNED:
			downed_time.erase(peer)
			revive_progress.erase(peer)
			continue
		downed_time[peer] = downed_time.get(peer, 0.0) + delta
		var helper := _helper_for(f, heroes)
		if helper:
			revive_progress[peer] = revive_progress.get(peer, 0.0) + delta
		else:
			revive_progress[peer] = maxf(revive_progress.get(peer, 0.0) - delta * 0.5, 0.0)
		if helper and revive_progress[peer] >= f.stats.revive_time:
			f.revive(Game.rules.revive_hearts)
			Events.hero_revived.emit(f, helper.owner_peer)
			downed_time.erase(peer)
			revive_progress.erase(peer)
			continue
		if downed_time[peer] >= f.stats.bleed_out_time:
			f.make_ghost()
			Events.hero_ghosted.emit(f)
			downed_time.erase(peer)
			revive_progress.erase(peer)
			continue
		out[peer] = [f.stats.bleed_out_time - downed_time[peer], revive_progress[peer] / f.stats.revive_time]
	_campfire(heroes)
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = 0.2
		NetUtil.broadcast(self, &"_cl_status", [out])


func _heroes() -> Array[Fuzzy]:
	var out: Array[Fuzzy] = []
	for n in main.players.get_children():
		var f := n as Fuzzy
		if not f.is_boss_form and f.owner_peer != Game.boss_id:
			out.append(f)
	return out


func _helper_for(f: Fuzzy, heroes: Array[Fuzzy]) -> Fuzzy:
	for h in heroes:
		if h != f and h.state == Fuzzy.State.NORMAL and h.wants_revive and h.global_position.distance_to(f.global_position) <= Game.rules.revive_range:
			return h
	return null


## Ghosts come back at the Campfire once a living Hero reaches it.
func _campfire(heroes: Array[Fuzzy]) -> void:
	var lvl := main.level as DungeonLevel
	if lvl == null:
		return
	var fire := lvl.campfire_room()
	if fire == null:
		return
	var someone_there := false
	for h in heroes:
		if h.state == Fuzzy.State.NORMAL and lvl.room_at(h.global_position) == fire:
			someone_there = true
	if not someone_there:
		return
	var k := 0
	for h in heroes:
		if h.state == Fuzzy.State.GHOST:
			h.revive(Game.rules.campfire_hearts)
			h.teleport_to(fire.global_position + Vector3(cos(k) * 1.6, 0.3, sin(k) * 1.6), 0.0)
			Events.hero_revived.emit(h, 0)
			k += 1


@rpc("authority", "call_local", "unreliable")
func _cl_status(s: Dictionary) -> void:
	status = s
