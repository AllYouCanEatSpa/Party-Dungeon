extends MatchState
## The Run: Heroes push through the dungeon while the Boss springs traps.
## Ends when a living Hero walks into the Throne Room (→ THRONE), when every Hero
## is down or a ghost (Boss wins), or when the Doom Clock runs out (Boss wins).

const WIPE_GRACE := 0.75  ## seconds everyone must stay down before it counts


var _wipe_t := 0.0


func enter(d: Dictionary) -> void:
	game.ensure_perk()
	if not d.has("doom"):
		game.doom_left = game.doom_seconds()
	game.run_started.emit()
	var main := GameMain.find(game.get_tree())
	if main and main.level is DungeonLevel and not (main.level as DungeonLevel).theme.is_empty():
		var th: Dictionary = (main.level as DungeonLevel).theme
		Events.banner.emit(str(th.name).to_upper(), th.banner, 2.0)


func update(delta: float) -> void:
	game.doom_left = maxf(game.doom_left - delta, 0.0)


func host_update(delta: float) -> void:
	if game.doom_left <= 0.0:
		game.end_match("boss", "doom")
		return
	var main := GameMain.find(game.get_tree())
	if main == null:
		return
	var heroes := RunRules.heroes(main)
	if RunRules.wiped(heroes):
		_wipe_t += delta
		if _wipe_t >= WIPE_GRACE:
			game.end_match("boss", "wipe")
		return
	_wipe_t = 0.0
	var lvl := main.level as DungeonLevel
	if lvl and RunRules.someone_in_throne(heroes, lvl):
		game.transition(&"THRONE", {"doom": game.doom_left})


func time_left() -> float:
	return game.doom_left
