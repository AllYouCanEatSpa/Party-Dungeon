class_name LogAnalyzer
## Reads match logs (MatchStats.summary dictionaries) and reports win rates per hero
## count, plus simple tuning suggestions. Target: Heroes win about half their matches.

const TARGET := 0.5
const SLACK := 0.15
const MIN_MATCHES := 5


static func load_dir(dir_path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string(dir_path.path_join(f))
		var data: Variant = JSON.parse_string(text)
		if data is Dictionary:
			out.append(data)
	return out


## Returns {by_heroes: {n: {matches, hero_wins, win_rate, avg_duration, doom_losses, wipes}},
##          by_perk: {perk: {matches, boss_wins}}, suggestions: [String]}
static func analyze(logs: Array) -> Dictionary:
	var by_heroes := {}
	var by_perk := {}
	for l: Dictionary in logs:
		var n := int(l.get("heroes", 0))
		if not by_heroes.has(n):
			by_heroes[n] = {"matches": 0, "hero_wins": 0, "duration": 0.0, "doom_losses": 0, "wipes": 0}
		var b: Dictionary = by_heroes[n]
		b.matches += 1
		b.duration += float(l.get("duration", 0.0))
		var heroes_won := str(l.get("winner", "")) == "heroes"
		if heroes_won:
			b.hero_wins += 1
		elif str(l.get("reason", "")) == "doom":
			b.doom_losses += 1
		elif str(l.get("reason", "")) == "wipe":
			b.wipes += 1
		var perk := str(l.get("perk", ""))
		if perk != "":
			if not by_perk.has(perk):
				by_perk[perk] = {"matches": 0, "boss_wins": 0}
			by_perk[perk].matches += 1
			if not heroes_won:
				by_perk[perk].boss_wins += 1
	var suggestions: Array[String] = []
	for n in by_heroes:
		var b: Dictionary = by_heroes[n]
		b.win_rate = float(b.hero_wins) / maxf(b.matches, 1)
		b.avg_duration = b.duration / maxf(b.matches, 1)
		b.erase("duration")
		if b.matches < MIN_MATCHES:
			suggestions.append("%d heroes: only %d matches, need %d before tuning." % [n, b.matches, MIN_MATCHES])
			continue
		if b.win_rate < TARGET - SLACK:
			var why := "doom clock runs out" if b.doom_losses >= b.wipes else "heroes get wiped"
			var fix := "raise doom_seconds or lower room count" if b.doom_losses >= b.wipes else "lower egg_supply or trap_budget"
			suggestions.append("%d heroes win %d%% (mostly %s): %s in ScalingTable." % [n, roundi(b.win_rate * 100), why, fix])
		elif b.win_rate > TARGET + SLACK:
			suggestions.append("%d heroes win %d%%: raise egg_supply or trap_budget in ScalingTable." % [n, roundi(b.win_rate * 100)])
		else:
			suggestions.append("%d heroes win %d%%: balanced, leave it." % [n, roundi(b.win_rate * 100)])
	for p in by_perk:
		var pk: Dictionary = by_perk[p]
		if pk.matches >= MIN_MATCHES and float(pk.boss_wins) / pk.matches > TARGET + SLACK + 0.1:
			suggestions.append("Perk %s wins %d%% for the Boss: tone it down." % [p, roundi(100.0 * pk.boss_wins / pk.matches)])
	return {"by_heroes": by_heroes, "by_perk": by_perk, "suggestions": suggestions}


static func report(result: Dictionary) -> String:
	var lines: Array[String] = ["Party Dungeon match log report", ""]
	var keys: Array = result.by_heroes.keys()
	keys.sort()
	for n in keys:
		var b: Dictionary = result.by_heroes[n]
		lines.append("%d heroes: %d matches, heroes win %d%%, avg %ds, doom losses %d, wipes %d" % [
			n, b.matches, roundi(b.win_rate * 100), roundi(b.avg_duration), b.doom_losses, b.wipes])
	lines.append("")
	for s in result.suggestions:
		lines.append("- " + s)
	return "\n".join(lines)
