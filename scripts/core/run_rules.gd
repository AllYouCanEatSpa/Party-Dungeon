class_name RunRules
extends RefCounted
## Pure helpers the RUN and THRONE states share (and tests call directly).


## Hero Fuzzies (not the Boss, not the Boss form).
static func heroes(main: Node) -> Array[Fuzzy]:
	var out: Array[Fuzzy] = []
	for n in main.players.get_children():
		var f := n as Fuzzy
		if f and not f.is_boss_form and f.owner_peer != Game.boss_id and not f.is_queued_for_deletion():
			out.append(f)
	return out


static func is_up(f: Fuzzy) -> bool:
	return f.state != Fuzzy.State.DOWNED and f.state != Fuzzy.State.GHOST


## Every Hero is down or a ghost (and there is at least one Hero).
static func wiped(list: Array[Fuzzy]) -> bool:
	if list.is_empty():
		return false
	for f in list:
		if is_up(f):
			return false
	return true


static func someone_in_throne(list: Array[Fuzzy], lvl: DungeonLevel) -> bool:
	var throne := lvl.throne_room()
	if throne == null:
		return false
	for f in list:
		if is_up(f) and lvl.room_at(f.global_position) == throne:
			return true
	return false


static func boss_form(main: Node) -> Fuzzy:
	for n in main.players.get_children():
		var f := n as Fuzzy
		if f and f.is_boss_form and not f.is_queued_for_deletion():
			return f
	return null
