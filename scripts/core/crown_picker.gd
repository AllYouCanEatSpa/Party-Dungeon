class_name CrownPicker
## Picks the next Boss for each crown mode (GDD §4). Pure and seeded so tests can pin it.


static func pick(mode: int, players: Array, history: Array, volunteers: Dictionary, points: Dictionary, rng: RandomNumberGenerator) -> int:
	var ids := players.duplicate()
	ids.sort()
	if ids.is_empty():
		return 0
	if ids.size() == 1:
		return ids[0]
	var last: int = history[history.size() - 1] if not history.is_empty() else 0
	match mode:
		MatchRules.CrownMode.ROTATE:
			if last == 0 or not ids.has(last):
				return ids[rng.randi_range(0, ids.size() - 1)]
			return ids[(ids.find(last) + 1) % ids.size()]
		MatchRules.CrownMode.VOLUNTEER:
			var vols := ids.filter(func(i): return volunteers.get(i, false))
			if not vols.is_empty():
				return vols[rng.randi_range(0, vols.size() - 1)]
		MatchRules.CrownMode.UNDERDOG:
			var low := INF
			for i in ids:
				low = minf(low, points.get(i, 0))
			var lows := ids.filter(func(i): return points.get(i, 0) == low and i != last)
			if lows.is_empty():
				lows = ids.filter(func(i): return points.get(i, 0) == low)
			return lows[rng.randi_range(0, lows.size() - 1)]
	# RANDOM, or VOLUNTEER with no volunteers: anyone but last match's Boss
	var pool := ids.filter(func(i): return i != last)
	return pool[rng.randi_range(0, pool.size() - 1)]


## The names the roulette highlights, one per tick, ending on the Boss.
static func roulette(players: Array, boss: int, spins: int, rng: RandomNumberGenerator) -> Array:
	var ids := players.duplicate()
	ids.sort()
	var seq: Array = []
	if ids.is_empty():
		return seq
	var start := rng.randi_range(0, ids.size() - 1)
	var end_index := ids.find(boss)
	# walk round the circle at least `spins` steps and stop on the Boss
	var steps := spins + posmod(end_index - (start + spins), ids.size())
	for k in steps + 1:
		seq.append(ids[(start + k) % ids.size()])
	return seq
