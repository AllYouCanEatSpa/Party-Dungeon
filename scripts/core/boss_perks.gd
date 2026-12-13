class_name BossPerks
## Boss Perks (plan Phase 9): during Boss Prep the Boss is offered three and picks one
## (keys 7 8 9). No pick by the time the Heroes are released = a random one.

const ALL := {
	"quick_traps": {"name": "Hair Trigger", "text": "Traps recharge 25% faster"},
	"eagle_eye": {"name": "Eagle Eye", "text": "Traps see 35% further"},
	"egg_hoarder": {"name": "Egg Hoarder", "text": "+2 Biter eggs, +1 Spitter egg"},
	"golden_touch": {"name": "Golden Touch", "text": "+1 Golden Egg (hatches a Chonk)"},
	"thick_skull": {"name": "Thick Skull", "text": "+3 hearts in the Throne Room"},
	"long_night": {"name": "Long Night", "text": "+90 s on the Doom Clock"},
}


## The three on offer this match (same on every machine).
static func offer(seed_value: int) -> Array:
	var ids := ALL.keys()
	ids.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("perks:%d" % seed_value)
	var out: Array = []
	while out.size() < 3:
		var id: String = ids[rng.randi_range(0, ids.size() - 1)]
		if not out.has(id):
			out.append(id)
	return out


static func trap_cooldown_mult(perk: String) -> float:
	return 0.75 if perk == "quick_traps" else 1.0


static func trap_sight_mult(perk: String) -> float:
	return 1.35 if perk == "eagle_eye" else 1.0


static func extra_boss_hearts(perk: String) -> int:
	return 3 if perk == "thick_skull" else 0


static func extra_doom(perk: String) -> float:
	return 90.0 if perk == "long_night" else 0.0


## Host: eggs a perk adds to the supply.
static func extra_eggs(perk: String) -> Dictionary:
	match perk:
		"egg_hoarder":
			return {"biter_egg": 2, "spitter_egg": 1}
		"golden_touch":
			return {"golden_egg": 1}
	return {}
